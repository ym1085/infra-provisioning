"""Check the server settings and the project configuration together."""

import os
import subprocess
import unittest
from pathlib import Path

import yaml

from scripts.harness.check import read_tf


ROOT = Path(__file__).resolve().parents[2]


class AtlantisTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.config = yaml.safe_load((ROOT / "atlantis.yaml").read_text())
        cls.server = yaml.safe_load((ROOT / "atlantis/server.yaml").read_text())
        cls.policy = yaml.safe_load((ROOT / "atlantis/repos.yaml").read_text())
        cls.repo = cls.policy["repos"][0]

    def test_version_and_provider_lock(self):
        version = (ROOT / ".terraform-version").read_text().strip()
        for project in self.config["projects"]:
            directory = ROOT / project["dir"]
            with self.subTest(project=project["name"]):
                provider = read_tf(directory / "provider.tf")
                required = provider["terraform"][0]["required_version"]
                self.assertEqual(required, f"= {version}")
                self.assertEqual(project["terraform_version"], version)
                self.assertTrue((directory / ".terraform.lock.hcl").is_file())

    def test_server_owns_workflows(self):
        self.assertNotIn("workflows", self.config)
        self.assertFalse(self.repo["allow_custom_workflows"])
        self.assertEqual(self.repo["allowed_overrides"], ["workflow"])
        self.assertEqual(self.server["repo-allowlist"], self.repo["id"])
        self.assertFalse(self.server["allow-fork-prs"])
        self.assertEqual(self.server["allow-commands"], "version,plan,apply")
        self.assertTrue(self.server["disable-apply-all"])
        self.assertEqual(self.server["checkout-strategy"], "merge")
        self.assertEqual(set(self.repo["apply_requirements"]), {"mergeable", "undiverged"})

        for project in self.config["projects"]:
            self.assertEqual(project["branch"], "/^dev$/")
            self.assertIn(project["workflow"], self.repo["allowed_workflows"])
            self.assertIn(project["workflow"], self.policy["workflows"])

    def test_staging_uses_reviewed_plan_and_owner_check(self):
        workflow = self.policy["workflows"]["commerce-stg-owner"]
        steps = workflow["apply"]["steps"]
        self.assertEqual(steps[-1], "apply")
        self.assertIn({"run": 'test "$USER_NAME" = ym1085'}, steps[:-1])
        self.assertEqual(workflow["plan"]["steps"][-1], {"plan": {"extra_args": ["-lock=true"]}})

    def run_guards(self, project, command, **overrides):
        """Run only the server checks preceding init or apply with fixture identities."""
        workflow = self.policy["workflows"][project["workflow"]]
        steps = workflow[command]["steps"]
        self.assertTrue("init" in steps[3] if command == "plan" else steps[3] == "apply")
        env = {
            "PATH": os.environ["PATH"],
            "BASE_BRANCH_NAME": "dev",
            "HEAD_REPO_OWNER": "ym1085",
            "HEAD_REPO_NAME": "infra-provisioning",
            "PULL_AUTHOR": "ym1085",
            "WORKSPACE": "default",
            "REPO_REL_DIR": project["dir"],
            "USER_NAME": "ym1085",
            "AUTOPLAN_USER": "test-bot",
            **overrides,
        }
        for step in steps[:3]:
            result = subprocess.run(
                ["/bin/sh", "-c", step["run"]],
                cwd=ROOT / project["dir"],
                env=env,
                capture_output=True,
            )
            if result.returncode:
                return False
        return True

    def test_registered_stacks_accept_owner(self):
        for project in self.config["projects"]:
            for command in ("plan", "apply"):
                with self.subTest(project=project["name"], command=command):
                    self.assertTrue(self.run_guards(project, command))

    def test_bot_can_only_plan(self):
        project = self.config["projects"][0]
        self.assertTrue(self.run_guards(project, "plan", USER_NAME="test-bot"))
        self.assertFalse(self.run_guards(project, "apply", USER_NAME="test-bot"))
        self.assertFalse(self.run_guards(project, "plan", USER_NAME="test-bot", AUTOPLAN_USER=""))

    def test_reject_untrusted_requests_before_terraform(self):
        project = self.config["projects"][0]
        for command in ("plan", "apply"):
            for key, value in {
                "USER_NAME": "other",
                "BASE_BRANCH_NAME": "master",
                "HEAD_REPO_OWNER": "fork",
                "HEAD_REPO_NAME": "other",
                "PULL_AUTHOR": "other",
                "WORKSPACE": "prod",
                "COMMENT_ARGS": "-lock=false",
                "REPO_REL_DIR": "env/prod/apnortheast2/commerce/global",
            }.items():
                with self.subTest(command=command, field=key):
                    self.assertFalse(self.run_guards(project, command, **{key: value}))

    def test_unregistered_directory_is_not_a_stack(self):
        project = dict(self.config["projects"][0], dir="env/stg/apnortheast2/commerce/_common")
        for command in ("plan", "apply"):
            self.assertFalse(self.run_guards(project, command))

    def test_cannot_exchange_environment_workflows(self):
        for project in self.config["projects"]:
            for workflow in self.repo["allowed_workflows"]:
                if workflow == project["workflow"]:
                    continue
                with self.subTest(project=project["name"], workflow=workflow):
                    other = dict(project, workflow=workflow)
                    self.assertFalse(self.run_guards(other, "plan"))
                    self.assertFalse(self.run_guards(other, "apply"))

    def test_farm_market_eks_only_reads_its_dev_network(self):
        projects = {project["name"]: project for project in self.config["projects"]}
        network = projects["farm-market-dev-network"]
        eks = projects["farm-market-dev-compute-eks"]
        self.assertEqual(eks["depends_on"], [network["name"]])
        backend = read_tf(ROOT / network["dir"] / "backend.tf")["terraform"][0]["backend"][0]["s3"]
        sources = read_tf(ROOT / eks["dir"] / "remote_state.tf")["data"]
        self.assertEqual(len(sources), 1)
        reference = sources[0]["terraform_remote_state"]["network"]
        self.assertEqual(reference["backend"], "s3")
        for key in ("bucket", "key", "region", "profile"):
            self.assertEqual(reference["config"][key], backend[key])
        for stack in (network, eks):
            config = read_tf(ROOT / stack["dir"] / "backend.tf")["terraform"][0]["backend"][0]["s3"]
            self.assertEqual(config["profile"], "farm-market-dev")
            self.assertTrue(config["use_lockfile"])
            self.assertTrue(config["encrypt"])
