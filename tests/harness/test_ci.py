import tempfile
import unittest
from pathlib import Path
from unittest.mock import call, patch

import yaml

from scripts.harness.check import read_tf, stack_directories
from scripts.harness.validate import mocked_tests, validate, validate_directory


ROOT = Path(__file__).resolve().parents[2]


class TerraformCITests(unittest.TestCase):
    def directory_with_mock_test(self, relative):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name).resolve()
        directory = root / relative
        tests = directory / "tests"
        tests.mkdir(parents=True)
        (directory / "main.tf").touch()
        (tests / "example.tftest.hcl").write_text('mock_provider "aws" {}\nrun "example" { command = plan }')
        return root

    @patch("scripts.harness.validate.terraform")
    def test_staged_stack_preserves_lock_and_skips_tests(self, terraform):
        relative = Path("environments/sample/dev/region/network")
        root = self.directory_with_mock_test(relative)
        stack = root / relative
        self.assertEqual(list(mocked_tests(stack)), ["-filter=tests/example.tftest.hcl"])
        validate(root, changes={relative / "main.tf"})
        self.assertEqual(terraform.call_args_list, [
            call(stack, "init", "-backend=false", "-input=false", "-lockfile=readonly"),
            call(stack, "validate"),
        ])

    @patch("scripts.harness.validate.terraform")
    def test_full_module_check_runs_filtered_mock_tests(self, terraform):
        relative = Path("modules/aws/example")
        root = self.directory_with_mock_test(relative)
        module = root / relative
        validate_directory(module, is_stack=False, run_tests=True)
        self.assertEqual(terraform.call_args_list, [
            call(module, "init", "-backend=false", "-input=false"),
            call(module, "validate"),
            call(module, "test", "-filter=tests/example.tftest.hcl"),
        ])

    def test_pr_checks_only(self):
        workflow = yaml.safe_load((ROOT / ".github/workflows/terraform.yml").read_text())
        self.assertEqual(workflow["on"], {"pull_request": {"branches": ["dev", "master"]}})
        self.assertEqual(workflow["permissions"], {"contents": "read"})
        steps = workflow["jobs"]["validate"]["steps"]
        self.assertTrue(any("scripts.harness.validate" in step.get("run", "") for step in steps))
        for step in steps:
            if "uses" in step:
                self.assertRegex(step["uses"], r"@[a-f0-9]{40}$")

    def test_reject_unmocked_or_apply_runs(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            tests = directory / "tests"
            tests.mkdir()
            for config in (
                'mock_provider "aws" { alias = "secondary" }\nrun "real" { command = plan }',
                'mock_provider "aws" {}\nprovider "aws" { alias = "real" }\nrun "mixed" { command = plan }',
                'run "real" { command = plan }',
                'mock_provider "aws" {}\nrun "write" { command = apply }',
                'mock_provider "aws" {}\nrun "implicit" {}',
            ):
                (tests / "unsafe.tftest.hcl").write_text(config)
                with self.subTest(config=config), self.assertRaises(ValueError):
                    list(mocked_tests(directory))

    def test_discover_all_backends(self):
        owners = {
            path.parent.relative_to(ROOT)
            for path in (ROOT / "environments").rglob("backend.tf")
            if ".terraform" not in path.parts
        }
        self.assertEqual(stack_directories(ROOT), owners)

    def test_eks_only_reads_its_own_network(self):
        for stack in stack_directories(ROOT):
            if stack.parts[4:] != ("compute", "eks"):
                continue
            with self.subTest(stack=stack):
                self.assert_eks_backend(ROOT / stack)

    def assert_eks_backend(self, eks):
        network = eks.parent.parent / "network"
        common = read_tf(eks / "common.auto.tfvars")
        backend = read_tf(network / "backend.tf")["terraform"][0]["backend"][0]["s3"]
        sources = read_tf(eks / "remote_state.tf")["data"]
        self.assertEqual(len(sources), 1)
        reference = sources[0]["terraform_remote_state"]["network"]
        self.assertEqual(reference["backend"], "s3")
        for key in ("bucket", "key"):
            self.assertEqual(reference["config"][key], backend[key])
        self.assertEqual(reference["config"]["region"], "${var.aws_region}")
        self.assertEqual(reference["config"]["profile"], "${var.project_name}-${var.env}")
        for stack in (network, eks):
            config = read_tf(stack / "backend.tf")["terraform"][0]["backend"][0]["s3"]
            self.assertEqual(config["profile"], f'{common["project_name"]}-{common["env"]}')
            self.assertEqual(config["region"], common["aws_region"])
            self.assertTrue(config["use_lockfile"])
            self.assertTrue(config["encrypt"])
