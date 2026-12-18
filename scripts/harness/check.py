"""Read local Terraform configuration and an optional, explicit IPv4 inventory only."""

import argparse
import json
import re
import subprocess
from graphlib import CycleError, TopologicalSorter
from ipaddress import IPv4Network
from itertools import combinations
from pathlib import Path
from tempfile import TemporaryDirectory

import hcl2
from lark.exceptions import LarkError

if __package__:
    from .state_policy import reference_error
else:
    from state_policy import reference_error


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


def check_networks(document, *, networks=None, services=None):
    """Check allocations, never route tables or ingress allow lists."""
    if not isinstance(document["reserved"], list) or not document["reserved"]:
        raise ValueError("supply the reserved ranges for existing networks")
    reserved = [parse_cidr(cidr) for cidr in document["reserved"]]
    if len(set(reserved)) != len(reserved):
        raise ValueError("duplicate reserved CIDR")
    extra = document.get("environments", {})
    networks = dict(networks or {})
    services = dict(services or {})
    if not isinstance(extra, dict) or extra.keys() & (networks.keys() | services.keys()):
        raise ValueError("invalid or duplicated network inventory")

    # Preserve the external inventory format of one optional service range per VPC.
    for env, data in extra.items():
        networks[env] = data
        if not isinstance(data.get("eks"), bool):
            raise ValueError("specify whether this environment uses EKS")
        if data["eks"]:
            services[env] = data["service"]
        elif "service" in data:
            raise ValueError("unexpected Kubernetes Service CIDR without EKS")
    return check_allocations(networks, services, reserved)


def subnet_errors(env, vpc, subnets):
    if not isinstance(subnets, dict) or not subnets:
        raise ValueError("subnets must be a nonempty map")
    parsed = {name: parse_cidr(cidr) for name, cidr in subnets.items()}
    for name, subnet in parsed.items():
        if not subnet.subnet_of(vpc) or subnet == vpc:
            yield f"{env}.{name} must be inside its VPC"
    for a, b in combinations(parsed, 2):
        if parsed[a].overlaps(parsed[b]):
            yield f"{env} subnet overlap: {a}, {b}"


def check_allocations(networks, services, reserved):
    if not networks:
        raise ValueError("environments must be a nonempty map")
    issues = []
    allocated = {}
    for env, data in networks.items():
        vpc = parse_cidr(data["vpc"])
        allocated[f"{env}.vpc"] = vpc
        issues.extend(subnet_errors(env, vpc, data["subnets"]))

    # Several clusters may share one VPC. Allocate each VPC only once.
    for label, value in services.items():
        service = parse_cidr(value)
        if not 12 <= service.prefixlen <= 24 or not any(service.subnet_of(network) for network in PRIVATE_IPV4):
            issues.append(f"{label}.service must be an RFC 1918 network with prefix /12 to /24")
        allocated[f"{label}.service"] = service

    for name, network in allocated.items():
        if any(network.overlaps(other) for other in reserved):
            issues.append(f"{name} overlaps a reserved network")
    for a, b in combinations(allocated, 2):
        if allocated[a].overlaps(allocated[b]):
            issues.append("allocation overlap: " + ", ".join(sorted((a, b))))
    return issues


def read_tf(path, *, with_meta=False):
    try:
        if path.name.endswith(".tf.json"):
            raise ValueError("unsupported .tf.json")
        with path.open(encoding="utf-8") as source:
            return hcl2.load(source, with_meta=with_meta)
    except (LarkError, ValueError, UnicodeError) as error:
        raise ValueError(f"cannot inspect {path.name} ({type(error).__name__})") from None


def resolve_state_address(reference):
    """Only accept explicit S3 addresses in the default workspace."""
    config = reference.get("config")
    if reference.get("backend") != "s3" or not isinstance(config, dict):
        return None
    if reference.get("workspace", "default") != "default":
        return None

    bucket = config.get("bucket")
    key = config.get("key")
    if not isinstance(key, str) or not isinstance(bucket, str):
        return None

    if not bucket or not key or "${" in bucket or "${" in key:
        return None
    return bucket, key


def backend_graph(states, issues):
    graph = {}
    for (bucket, key), source in states.items():
        stack = source.parent
        if stack in graph:
            issues.append(f"{source}: multiple backend declarations")
        graph[stack] = set()

        if len(stack.parts) < 5 or stack.parts[0] != "environments":
            issues.append(f"{source}: expected environments/<project>/<environment>/<region>/<stack>")
            continue
        # Preserve the original environment-first S3 key across directory moves.
        _, project, environment, region, *name = stack.parts
        expected = Path(environment, region, project, *name, "terraform.tfstate")
        if key != expected.as_posix() or "${" in bucket:
            issues.append(f"{source}: backend does not match stack path")

    return graph


def add_state_references(graph, states, references, issues):
    for source, name, reference in references:
        consumer = source.parent
        label = f"{source} ({name})"
        if consumer not in graph or len(consumer.parts) < 5:
            issues.append(f"{label}: missing S3 backend")
            continue

        address = resolve_state_address(reference)
        if not address:
            issues.append(f"{label}: cannot verify remote state address")
            continue
        if address[1].split("/")[0] != consumer.parts[2]:
            issues.append(f"{label}: cross-environment state reference")
            continue

        target = states.get(address)
        if not target:
            issues.append(f"{label}: unknown state owner")
        elif target.parent == consumer:
            issues.append(f"{label}: self reference")
        elif len(target.parent.parts) < 5 or target.parent.parts[2] != consumer.parts[2]:
            issues.append(f"{label}: cross-environment state reference")
        else:
            graph[consumer].add(target.parent)


def check_state_graph(states, references):
    """Edges point from a consumer to the stack that owns its remote state."""
    issues = []
    graph = backend_graph(states, issues)
    add_state_references(graph, states, references, issues)

    # 순환과 허용되지 않은 단방향 참조를 각각 보고한다.
    try:
        TopologicalSorter(graph).prepare()
    except CycleError as error:
        cycle = " -> ".join(str(stack) for stack in error.args[1])
        issues.append(f"state cycle: {cycle}")
    for consumer, producers in graph.items():
        for producer in sorted(producers):
            error = reference_error(consumer, producer)
            if error:
                issues.append(f"{consumer}/remote_state.tf: {error} ({producer})")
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


def stack_directories(root):
    return {
        path.parent.relative_to(root)
        for path in (root / "environments").rglob("main.tf")
        if ".terraform" not in path.parts
    }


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


def check_module_sources(root, rel, hcl):
    issues = []
    directory = root / rel.parent
    for call in hcl.get("module", []):
        for spec in call.values():
            source = spec.get("source", "")
            if not source.startswith("."):
                continue

            target = (directory / source).resolve()
            if not target.is_relative_to(root / "modules/aws") or not target.is_dir():
                issues.append(f"{rel}: invalid local module source")
    return issues


def terraform_paths(root):
    for base in ("environments", "modules"):
        for path in sorted((root / base).rglob("*.tf*")):
            rel = path.relative_to(root)
            if ".terraform" not in rel.parts and rel.name.endswith((".tf", ".tf.json")):
                yield rel


def keyed_map(value):
    return isinstance(value, dict) and bool(value) and all(
        isinstance(key, str) and re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_-]*", key)
        and isinstance(item, dict)
        for key, item in value.items()
    )


def network_inputs_valid(network, region):
    required = {
        "tags", "vpc_cidr", "enable_dns_support", "enable_dns_hostnames", "availability_zones",
        "public_subnet_cidrs", "private_subnet_cidrs", "public_subnet_tags", "private_subnet_tags",
        "nat_gateway_count",
    }
    if network.keys() != required or not isinstance(region, str):
        return False
    zones = network["availability_zones"]
    return (
        isinstance(zones, list) and bool(zones)
        and all(isinstance(zone, str) and re.fullmatch(re.escape(region) + "[a-z]", zone) for zone in zones)
        and len(set(zones)) == len(zones)
        and all(isinstance(network[key], list) and len(network[key]) == len(zones)
                for key in ("public_subnet_cidrs", "private_subnet_cidrs"))
        and type(network["nat_gateway_count"]) is int and network["nat_gateway_count"] in (0, 1)
        and all(isinstance(network[key], bool) for key in ("enable_dns_support", "enable_dns_hostnames"))
        and (not network["enable_dns_hostnames"] or network["enable_dns_support"])
        and all(isinstance(network[key], dict) and all(isinstance(v, str) for v in network[key].values())
                for key in ("tags", "public_subnet_tags", "private_subnet_tags"))
    )


def taints_valid(taints):
    if not isinstance(taints, dict):
        return False
    for key, taint in taints.items():
        if not key.strip() or not isinstance(taint, dict) or taint.keys() - {"value", "effect"}:
            return False
        if taint.get("effect") not in ("NO_SCHEDULE", "NO_EXECUTE", "PREFER_NO_SCHEDULE"):
            return False
        if taint.get("value") is not None and not isinstance(taint["value"], str):
            return False
    return True


def node_group_valid(group):
    fields = {"instance_types", "capacity_type", "ami_type", "min_size", "desired_size", "max_size"}
    if not fields <= group.keys() <= fields | {"taints"}:
        return False
    minimum, desired, maximum = group["min_size"], group["desired_size"], group["max_size"]
    types = group["instance_types"]
    return (
        isinstance(types, list) and bool(types)
        and all(isinstance(value, str) and value.strip() for value in types)
        and len(types) == len(set(types))
        and group["capacity_type"] in ("ON_DEMAND", "SPOT", "CAPACITY_BLOCK")
        and isinstance(group["ami_type"], str) and bool(group["ami_type"].strip())
        and all(type(size) is int for size in (minimum, desired, maximum))
        and 0 <= minimum <= desired <= maximum and maximum > 0
        and taints_valid(group.get("taints", {}))
    )


def cluster_inputs_valid(cluster):
    required = {"cluster_name", "service_ipv4_cidr", "kubernetes_version", "node_groups"}
    if cluster.keys() != required:
        return False
    groups = cluster["node_groups"]
    return (
        isinstance(cluster["cluster_name"], str) and re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_-]{0,54}", cluster["cluster_name"])
        and isinstance(cluster["kubernetes_version"], str) and re.fullmatch(r"1[.][0-9]+", cluster["kubernetes_version"])
        and keyed_map(groups)
        and all(len(f'{cluster["cluster_name"]}-{key}') <= 63 for key in groups)
        and all(node_group_valid(group) for group in groups.values())
    )


def read_stack_inputs(root, stack, issues):
    """Read only the two public input files Terraform loads for this stack."""
    values = {}
    for name in ("common.auto.tfvars", "terraform.tfvars"):
        source = stack / name
        path = root / source
        if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(root):
            issues.append(f"{stack}: missing or invalid {source}")
            return {}
        values[name] = read_tf(path)

    common = values["common.auto.tfvars"]
    region = common.get("aws_region")
    if (
        not isinstance(region, str) or not re.fullmatch(r"[a-z]{2}(-[a-z]+)+-[0-9]+", region)
        or region.replace("-", "") != stack.parts[3]
        or common != {"project_name": stack.parts[1], "env": stack.parts[2], "aws_region": region}
    ):
        issues.append(f"{stack}: common inputs must match project, environment and region")

    inputs = values["terraform.tfvars"]
    if stack.name == "network":
        if network_inputs_valid(inputs, region):
            return inputs
        issues.append(f"{stack}: unexpected or missing public stack inputs in network")
        return {}

    key = "clusters"
    entries = inputs.get(key)
    if inputs.keys() != {key} or not keyed_map(entries) or not all(cluster_inputs_valid(item) for item in entries.values()):
        issues.append(f"{stack}: unexpected or missing public stack inputs in {key}")
        return {}
    return entries


def cluster_services(eks_stack, clusters, network, issues):
    services = {}
    names = set()
    for key, cluster in clusters.items():
        label = str(eks_stack / key)
        if not network:
            issues.append(f"{label}: missing network")
        elif len(network["availability_zones"]) < 2:
            issues.append(f"{label}: EKS requires at least two zones")
        # IAM 역할 이름은 대소문자만 다른 두 클러스터를 구분하지 못한다.
        name = cluster["cluster_name"].lower()
        if name in names:
            issues.append(f"{label}: duplicate cluster name")
        names.add(name)
        if not any(group["desired_size"] > 0 for group in cluster["node_groups"].values()):
            issues.append(f"{label}: CoreDNS requires at least one worker")
        services[label] = cluster["service_ipv4_cidr"]
    return services


def check_project_networks(root, projects, inventory):
    """Resolve each cluster against its own project, environment and region."""
    issues = []
    networks = {}
    services = {}
    regions = {
        Path(*stack.parts[:4]) for stack in projects
        if stack.parts[4:] in {("network",), ("compute", "eks")}
    }
    for region in sorted(regions):
        network_stack = region / "network"
        eks_stack = region / "compute/eks"
        network = read_stack_inputs(root, network_stack, issues) if network_stack in projects else {}
        if network:
            subnets = {
                f"{tier}-{zone}": cidr
                for tier in ("public", "private")
                for zone, cidr in zip(network["availability_zones"], network[f"{tier}_subnet_cidrs"], strict=True)
            }
            networks[str(network_stack)] = {"vpc": network["vpc_cidr"], "subnets": subnets}

        if eks_stack not in projects:
            continue
        clusters = read_stack_inputs(root, eks_stack, issues)
        services.update(cluster_services(eks_stack, clusters, network, issues))

    if inventory is not None:
        issues.extend(check_networks(inventory, networks=networks, services=services))
    elif networks:
        issues.extend(check_allocations(networks, services, []))
    return issues


def terraform_version(root):
    version = (root / ".terraform-version").read_text().strip()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError("expected an exact Terraform release")
    return version


def stack_file_errors(root, stacks):
    if not stacks:
        yield "no Terraform stacks"
    for stack in sorted(stacks):
        if not (root / stack / ".terraform.lock.hcl").is_file():
            yield f"{stack}: missing provider lock"
        provider = root / stack / "provider.tf"
        if not provider.is_file() or not provider.resolve().is_relative_to(root):
            yield f"{stack}: missing or invalid provider.tf"


def check_terraform_sources(root, stacks, version):
    issues = []
    states = {}
    references = []

    for rel in terraform_paths(root):
        path = root / rel
        if not path.resolve().is_relative_to(root) or not path.is_file():
            issues.append(f"{rel}: unexpected source link")
            continue

        hcl = read_tf(path)
        if rel.name == "provider.tf" and rel.parent in stacks and not any(
            block.get("required_version") == f"= {version}"
            for block in hcl.get("terraform", [])
        ):
            issues.append(f"{rel.parent}: required_version must match .terraform-version")
        if "moved" in hcl:
            issues.append(f"{rel}: state migration blocks are not allowed")
        if hcl.get("resource") and rel.parts[:2] != ("modules", "aws"):
            issues.append(f"{rel}: resources belong in modules/aws")
        collect_references(rel, hcl, references, issues)

        if rel.parts[0] == "modules":
            continue
        collect_backends(rel, hcl, states, issues)
        if rel.parent in stacks:
            issues.extend(check_module_sources(root, rel, hcl))
        elif rel.name == "backend.tf" or hcl.get("module") or rel in states.values():
            issues.append(f"{rel}: missing stack main.tf")

    backend_dirs = {source.parent for source in states.values()}
    for directory in sorted(stacks - backend_dirs):
        issues.append(f"{directory}: missing S3 backend")
    issues.extend(check_state_graph(states, references))
    return issues


def check_repo(root, inventory=None):
    issues = check_skill_links(root)
    stacks = stack_directories(root)
    version = terraform_version(root)
    issues.extend(stack_file_errors(root, stacks))
    issues.extend(check_terraform_sources(root, stacks, version))
    issues.extend(check_project_networks(root, stacks, inventory))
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
        subprocess.CalledProcessError,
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
