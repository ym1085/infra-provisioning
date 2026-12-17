import tempfile
import unittest
from pathlib import Path

import yaml

from scripts.harness.check import read_tf, stack_directories
from scripts.harness.validate import mocked_tests


ROOT = Path(__file__).resolve().parents[2]


class TerraformCITests(unittest.TestCase):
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
                'run "real" { command = plan }',
                'mock_provider "aws" {}\nrun "write" { command = apply }',
                'mock_provider "aws" {}\nrun "implicit" {}',
            ):
                (tests / "unsafe.tftest.hcl").write_text(config)
                with self.assertRaises(ValueError):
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
