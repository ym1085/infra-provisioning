import tempfile
import unittest
from pathlib import Path

from scripts.harness.quality import check_quality
from scripts.harness.validate import affected_targets, relevant_changes


class QualityTests(unittest.TestCase):
    def errors(self, source, name="main.tf"):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp).resolve()
            path = root / "modules/aws/example" / name
            path.parent.mkdir(parents=True)
            path.write_text(source)
            return "\n".join(check_quality(root))

    def test_aws_docs_must_match_type_and_kind(self):
        source = (
            "# 배포용 AMI 조회\n"
            "# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami\n"
            'data "aws_ami" "server" {}'
        )
        self.assertFalse(self.errors(source))
        self.assertIn("문서 링크", self.errors(source.replace("data-sources", "resources")))
        self.assertIn("한국어", self.errors(source.split("\n", 1)[1]))

    def test_remote_state_comment_names_source(self):
        source = 'data "terraform_remote_state" "network" {}'
        self.assertIn("사용 목적", self.errors(source))
        self.assertFalse(self.errors("# network의 VPC ID로 보안 그룹을 만든다.\n" + source))

    def test_variable_contract(self):
        errors = self.errors('variable "BadName" {}')
        for part in ("snake_case", "variables.tf", "description", "type"):
            self.assertIn(part, errors)

    def test_output_contract_and_spacing(self):
        source = 'output "cluster_id" {}\noutput "vpc_id" {}'
        errors = self.errors(source, "outputs.tf")
        self.assertIn("빈 줄", errors)
        self.assertIn("description", errors)

    def test_readability(self):
        for text in ("# " + "x" * 127, "#\t탭", "########", "# 제목\n\n\n# 추가"):
            with self.subTest(text=text):
                self.assertTrue(self.errors(text))

    def test_count_is_only_for_optional_singletons(self):
        self.assertFalse(self.errors('module "policy" { count = length(var.sites) > 0 ? 1 : 0 }'))
        self.assertFalse(self.errors('module "policy" {}'))
        for value in ("2", "length(var.sites)", "var.nodes"):
            self.assertIn("count", self.errors('module "policy" { count = ' + value + ' }'))

    def test_reject_positional_iteration_not_named_keys(self):
        source = 'module "site" { for_each = { for i, item in var.sites : i => item } }'
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp).resolve()
            directory = root / "modules/aws/sample"
            directory.mkdir(parents=True)
            (directory / "main.tf").write_text(source)
            for kind in ("list", "map"):
                (directory / "variables.tf").write_text(
                    'variable "sites" {\n  description = "사이트 설정"\n  type = ' + kind + '(string)\n}'
                )
                errors = list(check_quality(root))
                self.assertEqual(bool(errors), kind == "list", errors)
        self.assertIn("목록 위치", self.errors('module "site" { for_each = toset(range(3)) }'))
        self.assertFalse(self.errors('module "site" { for_each = toset(var.names) }'))

    def test_dynamic_blocks_depend_on_input(self):
        source = 'resource "example" "node" {\n  dynamic "taint" {\n    for_each = [1]\n    content {}\n  }\n}'
        self.assertIn("dynamic", self.errors(source))
        self.assertFalse(self.errors(source.replace("[1]", "each.value.taints")))

    def test_tfvars_heading(self):
        self.assertTrue(self.errors('env = "dev"', "terraform.tfvars"))
        self.assertFalse(self.errors('# 배포 환경\nenv = "dev"', "terraform.tfvars"))


class ScopeTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.child = Path("modules/aws/child")
        self.parent = Path("modules/aws/parent")
        self.stack = Path("environments/app/dev/region/network")
        self.other = self.stack.parent / "other"
        self.targets = {self.child, self.parent, self.stack, self.other}
        self.files = []
        for target, source in (
            (self.child, ""),
            (self.parent, 'module "child" { source = "../child" }'),
            (self.stack, 'module "parent" { source = "../../../../../modules/aws/parent" }'),
            (self.other, ""),
        ):
            path = target / "main.tf"
            self.files.append(path)
            (self.root / target).mkdir(parents=True)
            (self.root / path).write_text(source)

    def select(self, *changes):
        return affected_targets(self.root, self.targets, self.files, relevant_changes(changes))

    def test_nested_callers_only(self):
        self.assertEqual(self.select(self.child / "variables.tf"), {self.child, self.parent, self.stack})

    def test_input_and_mock_changes(self):
        for name in ("terraform.tfvars", "tests/basic.tftest.hcl", ".terraform.lock.hcl"):
            self.assertEqual(self.select(self.stack / name), {self.stack})

    def test_move_and_deletion(self):
        self.assertEqual(self.select(self.stack / "old.tf", self.other / "new.tf"), {self.stack, self.other})
        self.assertEqual(self.select(Path("modules/aws/deleted/main.tf")), self.targets)

    def test_version_or_global_check(self):
        self.assertEqual(self.select(Path(".terraform-version")), self.targets)
        self.assertEqual(affected_targets(self.root, self.targets, self.files, None), self.targets)

    def test_docs_do_not_trigger_init(self):
        self.assertFalse(self.select(self.child / "README.md", Path("README.md"), self.other / ".gitkeep"))
