"""Validate the Git index or a clean CI checkout without remote state."""

import argparse
import os
import subprocess
from collections import defaultdict
from pathlib import Path
from tempfile import TemporaryDirectory

from scripts.harness.check import read_tf, stack_directories, terraform_paths
from scripts.harness.quality import check_quality


ROOT = Path(__file__).resolve().parents[2]


def terraform(directory, *args):
    subprocess.run(["terraform", *args], cwd=directory, check=True)


def is_mocked_plan(config):
    # 별칭이 있는 모의 공급자는 기본 AWS 공급자를 대체하지 않는다.
    default_mock = any(
        "aws" in block and "alias" not in block["aws"]
        for block in config.get("mock_provider", [])
    )
    if not default_mock or config.get("provider"):
        return False
    runs = [run for group in config.get("run", []) for run in group.values()]
    return bool(runs) and all(run.get("command") == "${plan}" for run in runs)


def mocked_tests(directory):
    for path in sorted((directory / "tests").glob("*.tftest.hcl")):
        config = read_tf(path)
        if not is_mocked_plan(config):
            raise ValueError(f"Only mocked plan tests are allowed in CI: {path}")
        yield f"-filter=tests/{path.name}"


def staged_changes():
    # Include both sides of moves and deletions, even when pre-commit passes no files.
    output = subprocess.check_output(
        ["git", "diff", "--cached", "--no-renames", "--name-only", "-z"], cwd=ROOT
    )
    return {Path(os.fsdecode(name)) for name in output.split(b"\0") if name}


def relevant_changes(paths):
    return {
        path for path in paths
        if path == Path(".terraform-version") or (
            path.parts[0] in {"environments", "modules"}
            and path.name != ".gitkeep" and path.suffix != ".md"
        )
    }


def module_callers(root, files):
    callers = defaultdict(set)
    for path in files:
        for block in read_tf(root / path).get("module", []):
            for spec in block.values():
                source = spec.get("source", "")
                if source.startswith("."):
                    module = (root / path.parent / source).resolve().relative_to(root)
                    callers[module].add(path.parent)
    return callers


def affected_targets(root, targets, files, changes):
    if changes is None or Path(".terraform-version") in changes:
        return targets

    selected = set()
    for path in changes:
        owner = next((parent for parent in path.parents if parent in targets), None)
        if owner is None:
            # A removed directory or shared input may affect any remaining stack.
            return targets
        selected.add(owner)

    if any(path.parts[0] == "modules" for path in selected):
        callers = module_callers(root, files)
        pending = list(selected)
        while pending:
            for caller in callers[pending.pop()] - selected:
                selected.add(caller)
                pending.append(caller)
    return selected


def validation_targets(root, changes):
    files = list(terraform_paths(root))
    stacks = stack_directories(root)
    modules = {path.parent for path in files if path.parts[:2] == ("modules", "aws")}
    targets = affected_targets(root, stacks | modules, files, changes)
    return sorted(targets), stacks


def validate_directory(directory, *, is_stack, run_tests):
    options = ["-lockfile=readonly"] if is_stack else []
    terraform(directory, "init", "-backend=false", "-input=false", *options)
    terraform(directory, "validate")
    if run_tests:
        filters = list(mocked_tests(directory))
        if filters:
            terraform(directory, "test", *filters)


def validate(root, changes=None):
    # 로컬에서는 terraform-tfvars 훅이 변경된 입력을 먼저 검사한다. PR은 전체를 검사한다.
    full_check = changes is None
    errors = list(check_quality(root, include_tfvars=full_check))
    if errors:
        raise SystemExit("\n".join(errors))

    targets, stacks = validation_targets(root, changes)
    if full_check:
        for base in ("environments", "modules"):
            terraform(root / base, "fmt", "-check", "-recursive", "-diff")

    for relative in targets:
        print(f"Checking {relative}", flush=True)
        validate_directory(root / relative, is_stack=relative in stacks, run_tests=full_check)


def validate_index():
    changes = relevant_changes(staged_changes())
    if not changes:
        print("No Terraform inputs changed.")
        return

    if not os.environ.get("TF_PLUGIN_CACHE_DIR"):
        git_dir = subprocess.check_output(["git", "rev-parse", "--absolute-git-dir"], cwd=ROOT, text=True)
        cache = Path(git_dir.strip()) / "terraform-provider-cache"
        cache.mkdir(exist_ok=True)
        os.environ["TF_PLUGIN_CACHE_DIR"] = str(cache)
    with TemporaryDirectory() as directory:
        snapshot = Path(directory).resolve()
        subprocess.run(
            ["git", "checkout-index", "--all", f"--prefix={snapshot}/"], cwd=ROOT, check=True
        )
        validate(snapshot, changes)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staged", action="store_true", help="validate affected targets in the Git index")
    if parser.parse_args().staged:
        validate_index()
    else:
        validate(ROOT)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        raise SystemExit(error.returncode) from None
