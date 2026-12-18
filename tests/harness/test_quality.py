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

    def header(self, title, link):
        line = "#---------------------------------------"
        return f"{line}\n# {title}\n# Docs: {link}\n{line}\n"

    def test_aws_docs_must_match_type_and_kind(self):
        base = "https://registry.terraform.io/providers/hashicorp/aws/latest/docs"
        source = self.header("배포용 AMI 조회", f"{base}/data-sources/ami") + 'data "aws_ami" "server" {}'
        self.assertFalse(self.errors(source))
        self.assertIn("문서 링크", self.errors(source.replace("data-sources", "resources")))
        self.assertIn("한국어", self.errors(source.replace("배포용 AMI 조회", "AMI")))
        self.assertIn("구분선", self.errors(source.split("\n", 1)[1]))

    def test_resource_docs_require_both_borders_and_exact_url(self):
        link = "https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster"
        block = 'resource "aws_eks_cluster" "this" {}'
        source = self.header("프라이빗 EKS 제어 영역", link) + block
        self.assertFalse(self.errors(source))
        self.assertIn("문서 링크", self.errors(block))
        self.assertIn("문서 링크", self.errors(source.replace(link, link + "_wrong")))
        self.assertIn("구분선", self.errors(source.replace("#---------------------------------------", "")))
        self.assertIn("구분선", self.errors(source.replace(block, "\n" + block)))

    def test_remote_state_comment_names_source(self):
        source = 'data "terraform_remote_state" "network" {}'
        self.assertIn("사용 목적", self.errors(source))
        header = self.header(
            "network의 VPC ID로 보안 그룹을 만든다.",
            "https://developer.hashicorp.com/terraform/language/state/remote-state-data",
        )
        self.assertFalse(self.errors(header + source))

    def test_missing_resource_label_has_a_line_number(self):
        self.assertIn("main.tf:1: resource 선언에 타입과 이름", self.errors('resource "aws_vpc" {}'))

    def test_other_provider_cannot_omit_header(self):
        self.assertIn("문서 링크", self.errors('resource "random_id" "bucket" {}'))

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

    def test_nested_dynamic_block_cannot_be_constant(self):
        source = """resource "example" "this" {
  settings {
    dynamic "option" {
      for_each = [1]
      content {}
    }
  }
}"""
        self.assertIn("main.tf:3: 고정된 단건", self.errors(source))
        self.assertNotIn("고정된 단건", self.errors(source.replace("[1]", "var.options")))

    def test_dynamic_blocks_depend_on_input(self):
        source = 'resource "example" "this" {\n  dynamic "taint" {\n    for_each = [1]\n    content {}\n  }\n}'
        self.assertIn("dynamic", self.errors(source))
        header = self.header(
            "클러스터의 노드 그룹",
            "https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group",
        )
        valid = source.replace('"example"', '"aws_eks_node_group"').replace("[1]", "each.value.taints")
        self.assertFalse(self.errors(header + valid))

    def test_resource_name_scope_is_the_module(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            first = root / "modules/aws/sample/main.tf"
            first.parent.mkdir(parents=True)
            header = self.header("VPC 생성", "https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc")
            first.write_text(header + 'resource "aws_vpc" "main" {}')
            self.assertIn("this", " ".join(check_quality(root)))
            first.write_text(header + 'resource "aws_vpc" "this" {}')
            self.assertFalse(list(check_quality(root)))
            second = first.with_name("private.tf")
            second.write_text(header + 'resource "aws_vpc" "private" {}')
            self.assertIn("역할", " ".join(check_quality(root)))
            first.write_text(header + 'resource "aws_vpc" "public" {}')
            self.assertFalse(list(check_quality(root)))

    def test_nesting_depth_is_not_sibling_count(self):
        nested = "locals { rules = [for app in var.apps : [for group in app : {for key in group : key => key}]] }"
        self.assertIn("3중", self.errors(nested))
        self.assertFalse(self.errors("locals { rules = [for app in var.apps : [for group in app : group]] }"))
        self.assertFalse(self.errors("locals { rules = [[for k in var.a:k], [for k in var.b:k], [for k in var.c:k]] }"))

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
