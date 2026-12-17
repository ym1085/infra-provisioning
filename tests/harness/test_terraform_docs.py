import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
HOOK = ROOT / "scripts/terraform_docs.py"
BEGIN = "<!-- BEGIN_TF_DOCS -->"
END = "<!-- END_TF_DOCS -->"


class TerraformDocsTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.repo = Path(temp.name)
        self.module = self.repo / "modules/aws/compute/demo"
        self.module.mkdir(parents=True)
        self.source = self.module / "variables.tf"
        self.readme = self.module / "README.md"
        self.config = self.repo / ".terraform-docs.yml"
        self.config.write_bytes((ROOT / self.config.name).read_bytes())
        self.source.write_text('variable "indexed" { default = "staged" }\n')
        self.execute("git", "init", "-q")
        self.stage(self.config, self.source)

    def execute(self, *args, expected=0):
        # A parent Git hook may have selected its own repository and index.
        env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        result = subprocess.run(args, cwd=self.repo, env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
        return result.stdout

    def stage(self, *paths):
        self.execute("git", "add", "--", *paths)

    def hook(self, expected=1):
        return self.execute(sys.executable, "-B", HOOK, expected=expected)

    def test_only_staged_sources_and_config_are_used(self):
        self.readme.write_text("모듈 사용 조건\n")
        self.stage(self.readme)
        self.config.write_text("invalid: [")
        self.source.write_text('variable "edited" {}')
        (self.module / "other.tf").write_text('variable "extra" {}')
        untracked = self.module.parent / "untracked"
        untracked.mkdir()
        (untracked / "main.tf").write_text('variable "ignored" {}')

        self.hook()
        generated = self.readme.read_text()
        self.assertTrue(generated.startswith("모듈 사용 조건\n"))
        self.assertIn("staged", generated)
        self.assertNotIn("edited", generated)
        self.assertNotIn("extra", generated)
        self.assertFalse((untracked / "README.md").exists())
        staged_readme = self.execute("git", "show", ":modules/aws/compute/demo/README.md")
        self.assertEqual(staged_readme, "모듈 사용 조건\n")
        self.stage(self.readme)
        self.hook(expected=0)

    def test_new_module_needs_a_staged_manual_description(self):
        self.hook()
        table = self.readme.read_text()
        self.assertIn(BEGIN, table)
        self.stage(self.readme)
        self.assertIn("Describe the module", self.hook())
        self.readme.write_text(table + "\n\n사용 전 확인할 사항\n")
        self.stage(self.readme)
        self.hook(expected=0)

    def test_untracked_and_partially_staged_docs_are_preserved(self):
        for text in ("untracked", "edited"):
            self.readme.write_text(text)
            self.assertIn("Preserved unstaged", self.hook())
            self.assertEqual(self.readme.read_text(), text)
            self.stage(self.readme)

    def test_staged_source_deletion_keeps_text_around_the_table(self):
        extra = self.module / "extra.tf"
        extra.write_text('variable "removed" {}')
        self.readme.write_text(f"Before\n{BEGIN}\n{END}\nAfter\n")
        self.stage(self.readme, extra)
        self.hook()
        self.assertIn("removed", self.readme.read_text())
        self.stage(self.readme)
        self.execute("git", "rm", "-q", "--cached", "--", extra)
        self.hook()
        text = self.readme.read_text()
        self.assertTrue(text.startswith("Before\n"))
        self.assertTrue(text.endswith("\nAfter\n"))
        self.assertNotIn("removed", text)

    def test_malformed_markers_are_rejected(self):
        for text in (BEGIN, END, f"{END}\n{BEGIN}", f"{BEGIN}\n{END}\n{BEGIN}", BEGIN + END):
            with self.subTest(text=text):
                self.readme.write_text(text)
                self.stage(self.readme)
                self.assertIn("Fix terraform-docs markers", self.hook())
                self.assertEqual(self.readme.read_text(), text)

    def test_readme_symlinks_are_rejected_in_worktree_and_index(self):
        self.readme.symlink_to(self.source)
        original = self.source.read_bytes()
        self.assertIn("linked README", self.hook())
        self.stage(self.readme)
        self.assertIn("regular staged file", self.hook())
        self.assertEqual(self.source.read_bytes(), original)

    def test_redirected_module_directory_is_not_written(self):
        moved = self.module.rename(self.repo / "redirected")
        self.module.symlink_to(moved, target_is_directory=True)
        self.assertIn("linked README", self.hook())
        self.assertFalse((moved / "README.md").exists())
