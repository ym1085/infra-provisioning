"""Read local Terraform configuration and an optional, explicit IPv4 inventory only."""

import argparse
import json
import re
import subprocess
from graphlib import CycleError, TopologicalSorter
from ipaddress import IPv4Network
from itertools import combinations
from os.path import normpath
from pathlib import Path
from tempfile import TemporaryDirectory

import hcl2
import yaml
from lark.exceptions import LarkError


PRIVATE_IPV4 = (
    IPv4Network("10.0.0.0/8"),
    IPv4Network("172.16.0.0/12"),
    IPv4Network("192.168.0.0/16"),
)


def parse_inventory(text):
    """Reject duplicate JSON keys before an allocation can be overwritten."""

    def unique_keys(pairs):
        values = dict(pairs)
        if len(values) != len(pairs):
            raise ValueError("duplicate key in network inventory")
        return values

    return json.loads(text, object_pairs_hook=unique_keys)


def parse_cidr(value):
    if not isinstance(value, str) or not value.partition("/")[2].isdecimal():
        raise ValueError("expected an IPv4 CIDR with a numeric prefix")
    return IPv4Network(value)


def check_networks(document):
    """Check allocations, never route tables or ingress allow lists."""
    if not isinstance(document["reserved"], list) or not document["reserved"]:
        raise ValueError("supply the reserved ranges for existing networks")
    reserved = [parse_cidr(cidr) for cidr in document["reserved"]]
    if len(set(reserved)) != len(reserved):
        raise ValueError("duplicate reserved CIDR")
    return check_allocations(document["environments"], reserved)


def check_allocations(proposed, reserved):
    if not isinstance(proposed, dict) or not proposed:
        raise ValueError("environments must be a nonempty map")
    issues = []
    allocated = {}
    for env, data in proposed.items():
        vpc = parse_cidr(data["vpc"])
        allocated[f"{env}.vpc"] = vpc
        if not isinstance(data.get("eks"), bool):
            raise ValueError("specify whether this environment uses EKS")
        if data["eks"]:
            service = parse_cidr(data["service"])
            if not 12 <= service.prefixlen <= 24 or not any(
                service.subnet_of(network) for network in PRIVATE_IPV4
            ):
                issues.append(f"{env}.service must be an RFC 1918 network with prefix /12 to /24")
            allocated[f"{env}.service"] = service
        elif "service" in data:
            raise ValueError("unexpected Kubernetes Service CIDR without EKS")
        subnets = data["subnets"]
        if not isinstance(subnets, dict) or not subnets:
            raise ValueError("subnets must be a nonempty map")
        parsed = {name: parse_cidr(cidr) for name, cidr in subnets.items()}
        for name, subnet in parsed.items():
            if not subnet.subnet_of(vpc) or subnet == vpc:
                issues.append(f"{env}.{name} must be inside its VPC")
        for a, b in combinations(parsed, 2):
            if parsed[a].overlaps(parsed[b]):
                issues.append(f"{env} subnet overlap: {a}, {b}")
    for name, network in allocated.items():
        if any(network.overlaps(other) for other in reserved):
            issues.append(f"{name} overlaps a reserved network")
    for a, b in combinations(allocated, 2):
        if allocated[a].overlaps(allocated[b]):
            issues.append(f"allocation overlap: {a}, {b}")
    return issues


def read_tf(path):
    try:
        if path.name.endswith(".tf.json"):
            raise ValueError("unsupported .tf.json")
        with path.open(encoding="utf-8") as source:
            return hcl2.load(source)
    except (LarkError, ValueError, UnicodeError) as error:
        raise ValueError(f"cannot inspect {path.name} ({type(error).__name__})") from None


def resolve_state_address(stack, reference, owner_bucket):
    """Only expand the legacy commerce templates, never evaluate arbitrary HCL."""
    config = reference.get("config")
    if reference.get("backend") != "s3" or not isinstance(config, dict):
        return None
    if reference.get("workspace", "default") != "default":
        return None

    bucket = config.get("bucket")
    key = config.get("key")
    if not isinstance(key, str) or not isinstance(bucket, str):
        return None

    if stack.parts[:4] == ("env", "stg", "apnortheast2", "commerce"):
        if bucket == "${var.terraform_state_bucket_name}-${var.env}":
            bucket = owner_bucket
        key = key.replace("${var.env}", "stg").replace("${var.project_name}", "commerce")

    if not bucket or not key or "${" in bucket or "${" in key:
        return None
    return bucket, key


def check_state_graph(states, references):
    """Edges point from a consumer to the stack that owns its remote state."""
    issues = []
    owners = {}
    graph = {}
    for (bucket, key), source in states.items():
        stack = source.parent
        if stack in owners:
            issues.append(f"{source}: multiple backend declarations")
        owners[stack] = bucket
        graph[stack] = set()

        if len(stack.parts) < 5 or stack.parts[0] != "env":
            issues.append(f"{source}: expected env/<environment>/<region>/<project>/<stack>")
            continue
        expected = stack.relative_to("env") / "terraform.tfstate"
        if key != expected.as_posix() or "${" in bucket:
            issues.append(f"{source}: backend does not match stack path")

    for source, name, reference in references:
        consumer = source.parent
        label = f"{source} ({name})"
        if consumer not in owners or len(consumer.parts) < 5:
            issues.append(f"{label}: missing S3 backend")
            continue

        address = resolve_state_address(consumer, reference, owners[consumer])
        if not address:
            issues.append(f"{label}: cannot verify remote state address")
            continue
        if address[1].split("/")[0] != consumer.parts[1]:
            issues.append(f"{label}: cross-environment state reference")
            continue

        target = states.get(address)
        if not target:
            issues.append(f"{label}: unknown state owner")
        elif target.parent == consumer:
            issues.append(f"{label}: self reference")
        elif len(target.parent.parts) < 5 or target.parent.parts[1] != consumer.parts[1]:
            issues.append(f"{label}: cross-environment state reference")
        else:
            graph[consumer].add(target.parent)

    try:
        TopologicalSorter(graph).prepare()
    except CycleError as error:
        cycle = " -> ".join(str(stack) for stack in error.args[1])
        issues.append(f"state cycle: {cycle}")
    return issues


def check_skill_links(root):
    issues = []
    claude = root / "CLAUDE.md"
    if not (root / "AGENTS.md").is_file() or not claude.is_file():
        issues.append("missing AGENTS.md or CLAUDE.md")
    elif "@AGENTS.md" not in claude.read_text().splitlines():
        issues.append("CLAUDE.md must import AGENTS.md")

    for name in ("terraform", "harness", "commit"):
        skill = Path("skills") / name / "SKILL.md"
        source = (root / ".agents" / skill).resolve()
        alias = (root / ".claude" / skill).resolve()
        if not source.is_file() or not source.is_relative_to(root) or source != alias:
            issues.append(f"missing or divergent skill: {name}")
    return issues


def load_projects(root, issues):
    config = yaml.safe_load((root / "atlantis.yaml").read_text())
    version_file = Path(".terraform-version")
    version = (root / version_file).read_text().strip()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError("expected an exact Terraform release")

    projects = {}
    for project in config["projects"]:
        directory = Path(project["dir"])
        if directory.is_absolute() or ".." in directory.parts:
            raise ValueError("expected a relative Atlantis directory")
        if directory in projects:
            issues.append(f"{directory}: duplicate Atlantis project")
        if project.get("workspace", "default") != "default":
            issues.append(f"{directory}: only the default Atlantis workspace is supported")
        if project.get("terraform_version") != version:
            issues.append(f"{directory}: terraform_version must match {version_file}")
        if not (root / directory / "main.tf").is_file():
            issues.append(f"{directory}: missing main.tf")

        autoplan = project.get("autoplan", {})
        if autoplan.get("enabled", True) is not True:
            issues.append(f"{directory}: Atlantis autoplan must be enabled")
        # Git reports the changed source path, not the symlink that points at it.
        patterns = {Path(normpath(directory / p)) for p in autoplan.get("when_modified", [])}
        if version_file not in patterns:
            issues.append(f"{directory}: missing Atlantis trigger for {version_file}")
        projects[directory] = patterns
    if not projects:
        issues.append("no Atlantis projects")
    return projects


def collect_backends(rel, hcl, states, issues):
    for terraform in hcl.get("terraform", []):
        for backend in terraform.get("backend", []):
            if "s3" not in backend:
                issues.append(f"{rel}: unsupported backend for state verification")
                continue

            s3 = backend["s3"]
            identity = (s3.get("bucket"), s3.get("key"))
            if not all(isinstance(value, str) and value for value in identity):
                issues.append(f"{rel}: cannot verify S3 state identity")
            elif identity in states:
                issues.append(f"{rel}: duplicate state with {states[identity]}")
            else:
                states[identity] = rel


def collect_references(rel, hcl, references, issues):
    for block in hcl.get("data", []):
        for name, ref in block.get("terraform_remote_state", {}).items():
            if rel.parts[0] == "modules" or rel.name != "remote_state.tf":
                issues.append(f"{rel}: read remote state only in root remote_state.tf")
            else:
                references.append((rel, name, ref))

    if rel.name == "remote_state.tf":
        other_data = any(set(block) != {"terraform_remote_state"} for block in hcl.get("data", []))
        if set(hcl) - {"data"} or other_data:
            issues.append(f"{rel}: only terraform_remote_state is allowed")


def check_triggers(root, rel, hcl, patterns):
    issues = []
    directory = root / rel.parent
    path = root / rel
    if path.is_symlink():
        source = path.resolve().relative_to(root)
        if source not in patterns:
            issues.append(f"{rel}: missing Atlantis trigger for {source}")

    for call in hcl.get("module", []):
        for spec in call.values():
            source = spec.get("source", "")
            if not source.startswith("."):
                continue

            target = (directory / source).resolve()
            if not target.is_relative_to(root / "modules/aws") or not target.is_dir():
                issues.append(f"{rel}: invalid local module source")
            elif target.relative_to(root) / "**/*.tf" not in patterns:
                issues.append(f"{rel}: missing Atlantis trigger for {target.relative_to(root)}")
    return issues


def terraform_paths(root):
    for base in ("env", "environments", "modules"):
        for path in sorted((root / base).rglob("*.tf*")):
            rel = path.relative_to(root)
            if ".terraform" not in rel.parts and rel.name.endswith((".tf", ".tf.json")):
                yield rel


def check_subnet_pairs(project, data):
    """Each zone index creates one public and one private subnet."""
    zones = data.get("zones")
    if not isinstance(zones, list) or not zones or any(
        not isinstance(zone, str) or not re.fullmatch("[a-z]", zone) for zone in zones
    ):
        return [f"{project}: expected a list of zone suffixes"]
    if len(set(zones)) != len(zones) or (data.get("eks") and len(zones) < 2):
        return [f"{project}: zones must be unique and EKS requires at least two"]
    expected = {f"{role}-{zone}" for zone in zones for role in ("public", "private")}
    if set(data["subnets"]) != expected:
        return [f"{project}: expected public and private subnets for each zone"]
    return []


def check_project_networks(root, projects, inventory):
    """Use the same CIDR documents as Terraform, including in staged checks."""
    issues = []
    allocations = {}
    for stack, patterns in projects.items():
        if stack.parts[3:4] != ("farm-market",) or stack.parts[4:] not in {
            ("network",), ("compute", "eks"),
        }:
            continue
        project = Path(*stack.parts[:4])
        source = project / "_common/cidrs.json"
        if source not in patterns:
            issues.append(f"{stack}: missing Atlantis trigger for {source}")
        path = root / source
        if not path.is_file() or not path.resolve().is_relative_to(root):
            issues.append(f"{stack}: missing or invalid {source}")
            continue
        if str(project) not in allocations:
            data = parse_inventory(path.read_text())
            issues.extend(check_subnet_pairs(project, data))
            allocations[str(project)] = data
        data = allocations[str(project)]
        if stack.name == "eks" and data.get("eks") is not True:
            issues.append(f"{stack}: EKS requires a Service CIDR")

    if inventory is None:
        if allocations:
            issues.extend(check_allocations(allocations, []))
    else:
        extra = inventory.get("environments", {})
        if not isinstance(extra, dict) or allocations.keys() & extra.keys():
            raise ValueError("invalid or duplicated network inventory")
        issues.extend(check_networks({**inventory, "environments": {**allocations, **extra}}))
    return issues


def check_repo(root, inventory=None):
    issues = check_skill_links(root)
    projects = load_projects(root, issues)
    states = {}
    references = []

    for rel in terraform_paths(root):
        path = root / rel
        if not path.resolve().is_relative_to(root) or not path.is_file():
            issues.append(f"{rel}: unexpected source link")
            continue

        hcl = read_tf(path)
        if hcl.get("resource") and rel.parts[:2] != ("modules", "aws"):
            issues.append(f"{rel}: resources belong in modules/aws")
        collect_references(rel, hcl, references, issues)

        if rel.parts[0] == "modules":
            continue
        collect_backends(rel, hcl, states, issues)
        if rel.parent in projects:
            issues.extend(check_triggers(root, rel, hcl, projects[rel.parent]))
        elif rel.name in {"main.tf", "backend.tf"} or hcl.get("module") or rel in states.values():
            issues.append(f"{rel}: missing Atlantis project")

    backend_dirs = {source.parent for source in states.values()}
    for directory in sorted(projects.keys() - backend_dirs):
        issues.append(f"{directory}: missing S3 backend")
    issues.extend(check_state_graph(states, references))
    issues.extend(check_project_networks(root, projects, inventory))
    return issues


def check_index(inventory=None):
    """Check the same Git snapshot the commit will publish."""
    with TemporaryDirectory() as directory:
        subprocess.run(
            ["git", "checkout-index", "--all", f"--prefix={directory}/"],
            check=True,
        )
        return check_repo(Path(directory).resolve(), inventory)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--networks", type=Path, help="local JSON allocation inventory")
    parser.add_argument("--staged", action="store_true", help="inspect the Git index only")
    args = parser.parse_args()
    try:
        inventory = parse_inventory(args.networks.read_text()) if args.networks else None
        if args.networks and not isinstance(inventory, dict):
            raise ValueError("expected a network inventory")
        if args.staged:
            issues = check_index(inventory)
        else:
            issues = check_repo(Path(__file__).resolve().parents[2], inventory)
        if inventory is None:
            print("SKIP: external CIDR inventory not supplied")
    except (
        OSError, ValueError, KeyError, TypeError, AttributeError,
        yaml.YAMLError, subprocess.CalledProcessError,
    ) as error:
        print(f"ERROR: cannot verify input ({type(error).__name__})")
        return 2
    for issue in issues:
        print(f"FAIL: {issue}")
    if issues:
        return 1
    print("PASS: local configuration checks" + (" and supplied CIDRs" if args.networks else ""))
    print("REVIEW: resolved runtime state addresses, actual allocations, IAM isolation, service impact and plan were not verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
