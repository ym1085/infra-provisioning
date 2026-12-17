import json
import tempfile
import unittest
from pathlib import Path

from scripts.harness.check import check_networks, check_repo, parse_inventory


class NetworkTests(unittest.TestCase):
    def setUp(self):
        self.dev = {
            "eks": True,
            "vpc": "10.180.0.0/16",
            "service": "172.25.0.0/16",
            "subnets": {"a": "10.180.0.0/24", "b": "10.180.1.0/24"},
        }
        self.inventory = {"reserved": ["10.181.0.0/16"], "environments": {"dev": self.dev}}

    def test_adjacent(self):
        self.assertEqual(check_networks(self.inventory), [])

    def test_invalid_cidrs(self):
        for value in (False, 0, None, "172.25.0.0", "172.25.0.1/16", "::/0", "172.25.0.0/33"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.dev["service"] = value
                check_networks(self.inventory)

    def test_service_cidr_must_be_wholly_private_and_valid_for_eks(self):
        for cidr in ["192.168.0.0/15", "10.0.0.0/11", "172.25.0.0/25", "203.0.113.0/24"]:
            with self.subTest(cidr=cidr):
                self.dev["service"] = cidr
                self.assertTrue(any("RFC 1918" in issue for issue in check_networks(self.inventory)))
        for cidr in ["192.168.0.0/16", "172.16.0.0/12", "10.11.12.0/24"]:
            with self.subTest(cidr=cidr):
                self.dev["service"] = cidr
                self.assertEqual(check_networks(self.inventory), [])

    def test_duplicate_network_keys(self):
        for text in (
            '{"environments": {"dev": {}, "dev": {}}}',
            '{"subnets": {"a": "10.180.0.0/24", "a": "10.180.1.0/24"}}',
        ):
            with self.subTest(text=text), self.assertRaisesRegex(ValueError, "duplicate key"):
                parse_inventory(text)

    def test_duplicate_reservations(self):
        self.inventory["reserved"] *= 2
        with self.assertRaisesRegex(ValueError, "duplicate reserved"):
            check_networks(self.inventory)

    def test_no_kubernetes_network_required_for_ecs(self):
        self.dev["eks"] = False
        del self.dev["service"]
        self.assertEqual(check_networks(self.inventory), [])

    def test_eks_requires_service_network(self):
        del self.dev["service"]
        with self.assertRaises(KeyError):
            check_networks(self.inventory)

    def test_inconsistent_cluster_inventory(self):
        self.dev["eks"] = False
        with self.assertRaises(ValueError):
            check_networks(self.inventory)

    def test_nested_subnet(self):
        self.dev["subnets"]["b"] = "10.180.0.128/25"
        self.assertIn("dev subnet overlap: a, b", check_networks(self.inventory))

    def test_outside(self):
        self.dev["subnets"]["b"] = "10.179.0.0/24"
        self.assertIn("dev.b must be inside its VPC", check_networks(self.inventory))

    def test_reserved_overlap(self):
        self.inventory["reserved"] = ["10.180.9.0/24"]
        self.assertIn("dev.vpc overlaps a reserved network", check_networks(self.inventory))

    def test_cross_environment_service(self):
        self.inventory["environments"]["prod"] = {
            "eks": True, "vpc": "172.25.0.0/17", "service": "172.26.0.0/16",
            "subnets": {"a": "172.25.1.0/24"},
        }
        self.assertIn("allocation overlap: dev.service, prod.vpc", check_networks(self.inventory))

    def test_incomplete(self):
        self.inventory["reserved"] = []
        with self.assertRaises(ValueError):
            check_networks(self.inventory)


class RepositoryTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.write("CLAUDE.md", "@AGENTS.md")
        self.write("AGENTS.md", "test")
        for name in ["terraform", "harness", "commit"]:
            self.write(f".agents/skills/{name}/SKILL.md", name)
        (self.root / ".claude").mkdir()
        (self.root / ".claude/skills").symlink_to("../.agents/skills")
        self.stack = Path("environments/farm-market/dev/apnortheast2/network")
        self.write(".terraform-version", "1.17.3\n")
        self.cidrs = self.stack / "terraform.tfvars"
        self.eks = self.stack.parent / "compute/eks"
        self.network = {
            "eks": True,
            "vpc": "10.200.0.0/16",
            "service": "172.24.0.0/16",
            "zones": ["a", "c"],
            "subnets": {
                "public-a": "10.200.1.0/24",
                "private-a": "10.200.16.0/20",
                "public-c": "10.200.2.0/24",
                "private-c": "10.200.32.0/20",
            },
        }
        self.write_inputs()
        self.write(
            self.stack / "main.tf",
            'module "vpc" { source = "../../../../../modules/aws/network" }',
        )
        self.write(self.stack / "backend.tf", """
terraform {
  backend "s3" {
    bucket = "example"
    key    = "dev/apnortheast2/farm-market/network/terraform.tfstate"
  }
}
""")
        self.write("modules/aws/network/main.tf", 'resource "aws_vpc" "default" {}')
        provider = 'terraform { required_version = "= 1.17.3" }'
        self.write(self.stack.parent / "shared/provider.tf", provider)
        self.write(self.eks / "provider.tf", provider)
        for stack in (self.stack, self.eks):
            self.write(stack / ".terraform.lock.hcl", "")
        (self.root / self.stack / "provider.tf").symlink_to("../shared/provider.tf")

    def write_inputs(self):
        for stack in (self.stack, self.eks):
            self.write(stack / "common.auto.tfvars", 'project_name = "farm-market"\nenv = "dev"')
        self.write(self.cidrs, (
            f'vpc_cidr = "{self.network["vpc"]}"\n'
            f'zones = {json.dumps(self.network["zones"])}\n'
            f'subnets = {json.dumps(self.network["subnets"])}\n'
            'enable_single_nat_gateway = true'
        ))
        self.write(self.eks / "terraform.tfvars", (
            f'service_ipv4_cidr = "{self.network["service"]}"\n'
            'kubernetes_version = "1.36"'
        ))
        self.write(self.eks / "main.tf", "locals {}")
        self.write(self.eks / "backend.tf", """
terraform {
  backend "s3" {
    bucket = "example"
    key    = "dev/apnortheast2/farm-market/compute/eks/terraform.tfstate"
  }
}
""")

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def assert_issue(self, message):
        issues = check_repo(self.root)
        self.assertTrue(any(message in issue for issue in issues), issues)

    def test_internal_provider_link(self):
        self.assertEqual(check_repo(self.root), [])

    def test_external_link(self):
        (self.root / self.stack / "link.tf").symlink_to("../../../../../../outside.tf")
        self.assert_issue("unexpected source link")

    def test_missing_backend_without_consumers(self):
        (self.root / self.stack / "backend.tf").unlink()
        self.assertEqual(check_repo(self.root), [f"{self.stack}: missing S3 backend"])

    def test_unregistered_backend_in_custom_file(self):
        path = self.stack.parent / "other/state.tf"
        backend = (self.root / self.stack / "backend.tf").read_text()
        self.write(path, backend.replace("/network/", "/other/"))
        self.assert_issue(f"{path}: missing stack main.tf")

    def test_version_mismatch(self):
        self.write(".terraform-version", "1.0.0")
        self.assert_issue("required_version")

    def test_missing_provider_lock(self):
        (self.root / self.stack / ".terraform.lock.hcl").unlink()
        self.assert_issue("missing provider lock")

    def test_resource_and_state_boundaries(self):
        self.write(self.stack / "extra.tf", 'resource "aws_vpc" "direct" {}')
        self.write("modules/aws/network/data.tf", 'data "terraform_remote_state" "other" {}')
        issues = check_repo(self.root)
        self.assertTrue(any("resources belong" in x for x in issues))
        self.assertTrue(any("read remote state" in x for x in issues))

    def test_duplicate_state(self):
        backend = (self.root / self.stack / "backend.tf").read_text()
        self.write(self.stack.parent / "other/backend.tf", backend)
        issues = check_repo(self.root)
        self.assertTrue(any("duplicate state" in x for x in issues))
        self.assertTrue(any("missing stack main.tf" in x for x in issues))

    def test_missing_module_source(self):
        (self.root / "modules/aws/network/main.tf").unlink()
        (self.root / "modules/aws/network").rmdir()
        self.assert_issue("invalid local module source")

    def test_check_cidrs_used_by_terraform(self):
        self.network["service"] = self.network["vpc"]
        self.write_inputs()
        self.assert_issue("allocation overlap")

    def test_reject_wrong_common_environment(self):
        self.write(self.eks / "common.auto.tfvars", 'project_name = "farm-market"\nenv = "prod"')
        self.assert_issue("common inputs must match")

    def test_reject_account_in_public_inputs(self):
        with (self.root / self.cidrs).open("a") as inputs:
            inputs.write('\ndev_aws_account_id = "000000000000"')
        self.assert_issue("unexpected or missing public stack inputs")

    def test_no_missing_cidr_file(self):
        (self.root / self.cidrs).unlink()
        self.assert_issue("missing or invalid")

    def test_check_project_against_external_inventory(self):
        self.assertFalse(check_repo(self.root, {"reserved": ["10.201.0.0/16"]}))
        for value in ("10.200.1.0/24", "172.24.0.0/17"):
            with self.subTest(value=value):
                issues = check_repo(self.root, {"reserved": [value]})
                self.assertTrue(any("reserved network" in issue for issue in issues))

    def test_each_zone_needs_both_subnets(self):
        del self.network["subnets"]["private-c"]
        self.write_inputs()
        self.assert_issue("public and private subnets")

    def test_eks_needs_two_distinct_zones(self):
        for zones in (["a"], ["a", "a"]):
            with self.subTest(zones=zones):
                self.network["zones"] = zones
                self.write_inputs()
                self.assert_issue("EKS requires at least two")
