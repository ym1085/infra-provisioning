import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from scripts.harness.quality import check_quality, check_staged_tfvars, input_errors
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

    def section(self, title, body):
        border = "#" * 40
        return f"{border}\n# {title}\n{border}\n{body}"

    def test_tfvars_heading_depends_on_file(self):
        simple = '# 배포 환경\nenv = "dev"'
        self.assertFalse(self.errors(simple, "common.auto.tfvars"))
        self.assertTrue(self.errors('env = "dev"', "common.auto.tfvars"))
        section = self.section("배포 환경", 'env = "dev"')
        self.assertFalse(self.errors(section, "terraform.tfvars"))
        self.assertTrue(self.errors(self.section("설정", "locals {}")))
        for source in (
            simple,
            section[1:],
            section.replace("배포 환경", "Environment"),
            section.replace("env =", "badName ="),
        ):
            with self.subTest(source=source):
                self.assertTrue(self.errors(source, "terraform.tfvars"))

    def test_tfvars_blank_line_between_sections(self):
        vpc = self.section("VPC 설정", "enable_dns_support = true")
        for gap in ("\n", "\n\n"):
            subnets = self.section("서브넷 설정", f"availability_zones = []{gap}public_subnet_cidrs = []")
            rules = self.section(
                "보안 그룹 규칙 설정",
                f"security_group_rules = {{\n  api_ingress = {{}}{gap}  api_egress = {{}}\n}}",
            )
            self.assertFalse(self.errors("\n\n".join((vpc, subnets, rules)), "terraform.tfvars"))
        nat = self.section("NAT Gateway 설정", "nat_gateway_count = 1")
        for gap in ("\n", "\n\n\n"):
            self.assertTrue(self.errors(vpc + gap + nat, "terraform.tfvars"))

    def test_tfvars_separate_functions_and_leading_tags(self):
        sections = [
            ("공통 태그 설정", 'tags = { main = "default", a = "1" }'),
            ("VPC 설정", "enable_dns_support = true"),
            ("서브넷 설정", "availability_zones = []"),
            ("NAT Gateway 설정", "nat_gateway_count = 1"),
            ("보안 그룹 설정\n# 공용 그룹만 둔다.\n# 규칙은 별도로 관리한다.", "security_groups = {}"),
            ("보안 그룹 규칙 설정", "security_group_rules = {}"),
        ]
        blocks = [self.section(title, body) for title, body in sections]
        self.assertFalse(self.errors("\n\n".join(blocks), "terraform.tfvars"))
        self.assertTrue(self.errors(blocks[1] + "\n\n" + blocks[0], "terraform.tfvars"))
        for (title, body), (_, other) in zip(sections, sections[1:]):
            with self.subTest(title=title):
                self.assertTrue(self.errors(self.section(title, body + "\n" + other), "terraform.tfvars"))

    def test_tfvars_role_keys_in_nested_maps(self):
        body = 'clusters = { shared = { node_groups = { "api-workers" = { name = "main" } } } }'
        source = self.section("클러스터 설정", body)
        self.assertFalse(self.errors(source, "terraform.tfvars"))
        for key in ("main", '"default"', "item", "a", '"12"'):
            for original in ("shared", '"api-workers"'):
                with self.subTest(key=key, original=original):
                    self.assertTrue(self.errors(source.replace(original, key), "terraform.tfvars"))

    def test_tfvars_invalid_hcl_does_not_echo_values(self):
        source = self.section("배포 환경", 'env = "unprinted-input" ]')
        errors = self.errors(source, "terraform.tfvars")
        self.assertTrue(errors)
        self.assertNotIn("unprinted-input", errors)

    def test_tfvars_subnet_lists(self):
        zones = 'availability_zones = ["ap-northeast-2a", "ap-northeast-2c"]'
        subnets = 'public_subnet_cidrs = ["10.200.1.0/24", "10.200.2.0/24"]'
        block = self.section("서브넷 설정", zones + "\n" + subnets)
        self.assertFalse(self.errors(block, "terraform.tfvars"))
        for invalid in (
            block.replace("ap-northeast-2a", "a"),
            block.replace("2c", "2a"),
            block.replace(', "10.200.2.0/24"', ""),
            block + "\n" + zones,
            block + "\n\n" + self.section("VPC 설정", "enable_dns_support = true"),
        ):
            with self.subTest(source=invalid):
                self.assertTrue(self.errors(invalid, "terraform.tfvars"))

    def test_tfvars_reject_legacy_keys_and_duplicate_objects(self):
        path = Path("environments/farm-market/dev/apnortheast2/compute/eks/terraform.tfvars")
        source = self.section("클러스터 설정", "clusters = { main = {} }")
        self.assertIn("자원 맵 키", list(input_errors(path, source.splitlines()))[0][1])
        self.assertTrue(list(input_errors(Path("terraform.tfvars"), source.splitlines())))
        nested = source.replace("main = {}", "shared = { node_groups = { main = {} } }")
        self.assertTrue(list(input_errors(path, nested.splitlines())))
        wrapper = self.section("VPC 설정", "networks = { shared = {} }")
        self.assertTrue(self.errors(wrapper, "terraform.tfvars"))
        duplicate = self.section("그룹 설정", 'groups = { shared = {}, "shared" = {} }')
        self.assertTrue(self.errors(duplicate, "terraform.tfvars"))

    @patch("builtins.print")
    @patch("scripts.harness.quality.subprocess.check_output")
    def test_staged_tfvars_checks_only_index_and_reports_key_line(self, read, report):
        path = "environments/sample/terraform.tfvars"
        read.return_value = self.section("서비스 설정", 'services = {\n  main = { name = "unprinted" }\n}').encode()
        self.assertEqual(check_staged_tfvars([path]), 1)
        read.assert_called_once_with(["git", "show", f":{path}"])
        report.assert_called_once()
        self.assertIn(f"{path}:5:", report.call_args.args[0])
        self.assertNotIn("unprinted", report.call_args.args[0])
        report.reset_mock()
        read.return_value = self.section("서비스 설정", "services = { a = {}, b = {}, c = {}, d = {} }").encode()
        self.assertEqual(check_staged_tfvars([path]), 1)
        self.assertEqual(report.call_count, 3)
        self.assertEqual(len(list(input_errors(Path(path), read.return_value.decode().splitlines()))), 4)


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
