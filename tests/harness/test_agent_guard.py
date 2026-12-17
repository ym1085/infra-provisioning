"""Send tool events to the hook as data. Never execute the example commands."""

import json
import os
import re
import subprocess
import sys
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
GUARD = ROOT / "scripts/harness/agent_guard.py"
MARKER = "private-input-must-not-appear"


class AgentGuardTests(unittest.TestCase):
    def run_guard(self, payload):
        return subprocess.run(
            [sys.executable, "-B", str(GUARD)],
            input=payload,
            cwd=ROOT,
            capture_output=True,
            text=True,
            timeout=5,
        )

    def event(self, tool_input, name="Bash", cwd=ROOT):
        return json.dumps({
            "hook_event_name": "PreToolUse",
            "tool_name": name,
            "tool_input": tool_input,
            "cwd": str(cwd),
            "session_id": MARKER,
        })

    def assert_denied(self, payload):
        result = self.run_guard(payload)
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertTrue(result.stderr.strip())
        self.assertNotIn(MARKER, result.stdout + result.stderr)

    def test_live_commands_are_denied_without_echoing_input(self):
        for command in (
            "terraform apply -auto-approve",
            "tofu apply saved.tfplan",
            "terraform destroy",
            "terraform init -backend=false -backend=true",
            "terraform test",
            "terraform init -migrate-state",
            "terraform workspace delete staging",
            "terraform state replace-provider a b",
            "python3 -c 'import subprocess'",
            "command terraform -chdir=env apply",
            "bash -c 'cd ../example && terraform destroy'",
            "tofu destroy -target=module.network",
            "terraform state mv module.old module.new",
            "terraform state rm module.old",
            "terraform state push local.tfstate",
            "terraform import aws_vpc.main vpc-example",
            "terraform refresh",
            "terraform force-unlock example",
            "terraform plan -out=preview.tfplan",
            "env TF_INPUT=0 /usr/local/bin/terraform -chdir=infra apply",
            "TF_WORKSPACE=dev tofu -chdir=infra plan",
            "bash -lc 'terraform destroy'",
            "cd infra && terraform apply",
            "terraform apply | tee output.log",
            "printf yes | terraform destroy",
            "aws --region us-east-1 s3 mb s3://example",
            "kubectl apply -f workload.yaml",
            "helm upgrade api ./chart",
        ):
            with self.subTest(command=command):
                self.assert_denied(self.event({"command": f"{command} # {MARKER}"}))

    def test_external_paths_are_denied(self):
        for command in (
            "rm ../outside",
            "git -C .. rm outside",
            "echo hello > ../outside",
            "mv --target-directory=.. tmp",
            "rm $HOME/Documents/private",
            "python3 -c 'from pathlib import Path; Path().unlink()'",
            "rm ~/Documents/file",
            "cd .. && rm example",
            "/bin/rm -f /tmp/example",
            "mv ../outside ./inside",
            "rm ../outside 2>/dev/null",
            "cp file ../",
            "rm .",
            "xargs -I {} terraform apply",
            "find .. -delete",
        ):
            with self.subTest(command=command):
                self.assert_denied(self.event({"command": command}))
        self.assert_denied(self.event({"command": "rm example"}, cwd="/tmp/another workspace"))
        self.assert_denied(self.event({"file_path": "../outside", "content": MARKER}, "Write"))
        self.assert_denied(self.delete_patch("../outside"))

    def test_tool_workdir_and_patch_destinations(self):
        self.assert_denied(self.event({"cmd": "rm file", "workdir": ".."}, "exec_command"))
        self.assert_denied(self.event({"command": "rm file", "cwd": ".."}, "shell_command"))
        self.assert_denied(self.event({"input": "*** Update File: file\n*** Move to: ../external"}, "apply_patch"))
        self.assert_denied(self.event({"path": "../external"}, "mcp__filesystem__delete_file"))
        self.assert_denied(self.event({"command": "terraform apply"}, "mcp__terraform__run"))

    def delete_patch(self, path):
        patch = f"*** Begin Patch\n*** Delete File: {path}\n*** End Patch"
        return self.event({"command": patch}, "apply_patch")

    def test_bad_input_fails_closed(self):
        self.assert_denied("{" + MARKER)
        for bad_input in ({}, {"command": None}, {"command": ["terraform", "apply"]}):
            with self.subTest(tool_input=bad_input):
                self.assert_denied(self.event(bad_input))

    def test_passive_tools_have_no_decision(self):
        events = [
            self.event({"command": command}) for command in (
                "terraform fmt -check -recursive",
                "terraform validate",
                "terraform init -backend=false -input=false",
                "git diff --cached",
                "rm ./temporary.txt",
                "rm ./temporary.txt 2>/dev/null",
                "mv nested/temporary.txt .",
                "cp nested/temporary.txt .",
                "cd modules && rm ./temporary.txt",
                "python3 -c 'print(s.replace(a, b))'",
                "rg 'terraform apply' README.md",
                "echo 'Do not run terraform destroy' >> README.md",
                "git commit -m 'docs: terraform apply 실행 제한 안내'",
            )
        ]
        events.append(self.event({"file_path": "README.md"}, "Read"))
        events.append(self.delete_patch("temporary.txt"))
        for event in events:
            with self.subTest(event=event):
                result = self.run_guard(event)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout.strip(), "")

    def test_both_agents_register_guard_before_tool_use(self):
        for path in (".codex/hooks.json", ".claude/settings.json"):
            with self.subTest(path=path):
                config = json.loads((ROOT / path).read_text(encoding="utf-8"))
                groups = config["hooks"]["PreToolUse"]
                group, = groups
                hook, = group["hooks"]
                self.assertEqual(hook["type"], "command")
                root = "$(git rev-parse --show-toplevel)" if path.startswith(".codex/") else "$" + "{CLAUDE_PROJECT_DIR}"
                expected_command = f'python3 -IB "{root}/scripts/harness/agent_guard.py" || exit 2'
                self.assertEqual(hook["command"], expected_command)
                for name in ("Bash", "apply_patch", "Edit", "Write", "exec_command", "mcp__aws__invoke"):
                    self.assertRegex(name, group["matcher"])
                self.assertIsNone(re.fullmatch(group["matcher"], "Read"))
                # Invoke only the registered Python hook. The example stays on stdin.
                for sample, expected in (("terraform validate", 0), ("terraform destroy", 2)):
                    result = subprocess.run(
                        ["sh", "-c", hook["command"]],
                        cwd=ROOT / "modules",
                        env={**os.environ, "CLAUDE_PROJECT_DIR": str(ROOT)},
                        input=self.event({"command": sample}),
                        text=True, capture_output=True, timeout=5,
                    )
                    self.assertEqual(result.returncode, expected, result.stderr)
