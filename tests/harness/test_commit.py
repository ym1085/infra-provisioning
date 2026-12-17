import re
import unittest
from pathlib import Path

import yaml

from scripts.harness.commit_message import check_message


class CommitTests(unittest.TestCase):
    def test_scoped_and_unscoped_messages(self):
        for subject in ("fix(network): 대역 중첩 차단", "docs: 네트워크 요구사항 설명"):
            text = f"{subject}\n\n기존 CIDR과의 충돌을 예방한다.\n테스트 통과\n# Git 안내"
            self.assertIsNone(check_message(text))

    def test_invalid_messages(self):
        for message in (
            "대역 수정\n\n테스트 통과",
            "fix: network\n\n테스트 통과",
            "fix: 대역 수정\n검사 통과",
            "fix: 대역 수정\n\n# Git 안내",
            "fix: 대역 수정\n\n테스트 통과\nCo-authored-by: example",
            "docs: 문서 수정\n\nGenerated with test",
            "docs: 문서 수정\n\n설계\u00b7테스트",
        ):
            with self.subTest(message=message):
                self.assertIsNotNone(check_message(message))

    def test_file_protection(self):
        config = Path(__file__).resolve().parents[2] / ".pre-commit-config.yaml"
        hooks = yaml.safe_load(config.read_text())["repos"][0]["hooks"]
        protection = next(h for h in hooks if h["id"] == "protect-local-files")
        self.assertEqual(protection["language"], "fail")
        pattern = re.compile(protection["files"])
        for path in (
            "tfplan", "env/dev/tfplan.json", "env/run.tfplan", "run.tfplan.json",
            "terraform.tfvars", "env/prod.auto.tfvars.json", "backup.tfstate.1",
            "env/.terraform/terraform.tfstate", "modules/aws/compute/ec2/keypair/id",
            "keys/test.pem", "local.key", ".env",
        ):
            self.assertRegex(path, pattern)
        for path in ("network/main.tf", ".terraform.lock.hcl", "README.md", "config.tfvars.example"):
            self.assertNotRegex(path, pattern)
