"""Enforce Terraform source conventions using HCL block locations."""

import argparse
import re
import subprocess
from collections import defaultdict
from itertools import islice
from pathlib import Path

import hcl2
from lark import Tree

from scripts.harness.check import read_tf, terraform_paths
from scripts.harness.tfvars import BORDER, IDENTIFIER, KOREAN, tfvars_errors


REGISTRY = "https://registry.terraform.io/providers/hashicorp/aws/latest/docs"
HEADER = "#---------------------------------------"
REMOTE_DOCS = "https://developer.hashicorp.com/terraform/language/state/remote-state-data"
DECLARATIONS = {"resource", "data", "module", "variable", "output", "locals"}


def line_errors(lines, *, section_borders=False):
    allowed = {HEADER, BORDER} if section_borders else {HEADER}
    for number, line in enumerate(lines, 1):
        if "\t" in line:
            yield number, "탭 대신 공백을 사용하세요."
        if len(line) > 128 and not line.startswith("# Docs: https://"):
            yield number, "128자를 넘는 줄을 나누세요."
        if line not in allowed and re.fullmatch(r"\s*#[-=#* ]{4,}", line):
            yield number, "장식용 구분선 대신 짧은 제목을 쓰세요."
        if number > 1 and not line.strip() and not lines[number - 2].strip():
            yield number, "연속된 빈 줄을 한 줄로 줄이세요."


def declarations(config):
    for kind, blocks in config.items():
        if kind not in DECLARATIONS:
            continue
        for block in blocks:
            if kind == "locals":
                yield kind, "", [key for key in block if key not in {"__start_line__", "__end_line__"}], block
                continue
            name, body = next(iter(block.items()))
            provider_type = ""
            if kind in {"resource", "data"}:
                provider_type = name
                if "__start_line__" in body:
                    yield kind, provider_type, [], body
                    continue
                name, body = next(iter(body.items()))
            yield kind, provider_type, [name], body


def comment_errors(kind, provider_type, name, comments):
    if provider_type == "terraform_remote_state":
        link = REMOTE_DOCS
    elif provider_type.startswith("aws_"):
        category = "resources" if kind == "resource" else "data-sources"
        link = f"{REGISTRY}/{category}/{provider_type[4:]}"
    else:
        # 다른 공급자도 주석 누락을 허용하지 않는다.
        link = comments[-2].removeprefix("# Docs: ") if len(comments) > 1 else ""
        if not link.startswith(("https://registry.terraform.io/providers/", "https://developer.hashicorp.com/terraform/")):
            yield "해당 타입의 공식 문서 링크가 필요합니다."

    if len(comments) != 4 or comments[0] != HEADER or comments[-1] != HEADER:
        yield "선언 바로 위에 구분선, 용도, Docs 링크, 구분선을 네 줄로 작성하세요."
    title = comments[1] if len(comments) >= 2 else ""
    if not title.startswith("# ") or not KOREAN.search(title):
        yield "리소스 또는 조회 대상의 용도를 한국어로 설명하세요."
    if provider_type == "terraform_remote_state" and name not in title:
        yield f"{name} 스택의 출력과 사용 목적을 바로 위에 설명하세요."
    if comments[-2:-1] != [f"# Docs: {link}"]:
        yield f"선언에 맞는 공식 문서 링크를 추가하세요. # Docs: {link}"


def repetition_errors(body, list_inputs):
    """Check positional identities without prohibiting ordered provider arguments."""
    number = body["__start_line__"]
    count = str(body.get("count", ""))
    if "count" in body and not re.search(r"\?\s*(?:1\s*:\s*0|0\s*:\s*1)\s*\)*\}$", count):
        yield number, "count는 선택적 단건(0 또는 1)에만 쓰고 독립 자원은 고유 키로 구분하세요."

    expression = str(body.get("for_each", ""))
    positional = re.search(r"\brange\s*\(", expression)
    pair = re.search(
        r"\bfor\s+(\w+)\s*,\s*\w+\s+in\s+var\.(\w+)\s*:\s*(?:tostring\()?(\w+)\)?\s*=>",
        expression,
    )
    if positional or (pair and pair[2] in list_inputs and pair[1] == pair[3]):
        yield number, "for_each 키에 목록 위치를 사용하지 마세요."

    yield from dynamic_errors(body)


def dynamic_errors(node):
    if isinstance(node, list):
        for item in node:
            yield from dynamic_errors(item)
    elif isinstance(node, dict):
        for key, value in node.items():
            if key == "dynamic" and isinstance(value, list):
                yield from constant_dynamic_errors(value)
            yield from dynamic_errors(value)


def constant_dynamic_errors(blocks):
    for block in blocks:
        if not isinstance(block, dict):
            continue
        for name, spec in block.items():
            if not isinstance(spec, dict) or "__start_line__" not in spec:
                continue
            items = spec.get("for_each")
            if isinstance(items, (list, dict)) and len(items) <= 1:
                yield spec["__start_line__"], f"고정된 단건 {name} 블록은 dynamic 없이 작성하세요."


def block_errors(path, lines, blocks, list_inputs):
    for kind, provider_type, names, body in blocks:
        number = body["__start_line__"]
        if kind in {"resource", "data"} and not names:
            yield number, f"{kind} 선언에 타입과 이름을 모두 지정하세요."
            continue
        start = number - 1
        while start and lines[start - 1].startswith("#"):
            start -= 1
        if start and lines[start - 1].strip():
            yield number, "최상위 블록 사이에 빈 줄이 필요합니다."
        for name in names:
            if not IDENTIFIER.fullmatch(name):
                yield number, f"{name} 이름은 snake_case로 작성하세요."

        if kind in {"resource", "data", "module"}:
            yield from repetition_errors(body, list_inputs)

        if kind in {"variable", "output"}:
            if path.name != f"{kind}s.tf":
                yield number, f"{kind} 선언을 {kind}s.tf로 옮기세요."
            description = body.get("description")
            if not isinstance(description, str) or not KOREAN.search(description):
                yield number, "한국어 description이 필요합니다."
            if kind == "variable" and "type" not in body:
                yield number, "변수 type을 명시하세요."
        if kind in {"resource", "data"}:
            comments = lines[start:number - 1]
            for message in comment_errors(kind, provider_type, names[0], comments):
                yield number, message


def nesting_errors(tree, depth=0):
    if tree.data in {"for_tuple_expr", "for_object_expr"}:
        depth += 1
        if depth > 2:
            yield tree.meta.line, "3중 이상 for 표현식은 입력 구조를 단순화하거나 계산을 분리하세요."
            return
    for child in tree.children:
        if isinstance(child, Tree):
            yield from nesting_errors(child, depth)


def resource_name_errors(resources):
    for declarations_for_type in resources.values():
        single = len(declarations_for_type) == 1
        for path, line, name in declarations_for_type:
            if single and name != "this":
                yield f"{path}:{line}: 같은 타입의 선언이 하나이면 this를 사용하세요."
            elif not single and name == "this":
                yield f"{path}:{line}: 같은 타입의 선언이 여러 개이면 역할별로 이름을 정하세요."


def quality_sources(root, include_tfvars):
    sources = set(terraform_paths(root))
    if include_tfvars:
        for base in ("environments", "modules"):
            for path in (root / base).rglob("*.tfvars"):
                if ".terraform" not in path.parts:
                    sources.add(path.relative_to(root))

    # variables.tf를 먼저 검사해 다른 파일의 반복 키 검증에 입력 타입을 재사용한다.
    return sorted(sources, key=lambda path: (path.name != "variables.tf", path))


def list_input_names(config):
    return {
        name for block in config.get("variable", [])
        for name, spec in block.items()
        if str(spec.get("type", "")).startswith(("${list(", "${tuple("))
    }


def expression_errors(lines):
    source = "\n".join(lines)
    # 세 번 미만이면 추가 구문 분석 없이 통과한다.
    if len(re.findall(r"\bfor\b", source)) >= 3:
        yield from nesting_errors(hcl2.parses(source + "\n"))


def input_errors(relative, lines):
    yield from line_errors(lines, section_borders=relative.name == "terraform.tfvars")
    yield from tfvars_errors(relative, lines)


def check_quality(root, *, include_tfvars=True):
    list_inputs = {}
    resources = defaultdict(list)
    for relative in quality_sources(root, include_tfvars):
        path = root / relative
        if not path.is_file() or not path.resolve().is_relative_to(root):
            yield f"{relative}: invalid source path"
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        if path.suffix == ".tfvars":
            errors = input_errors(relative, lines)
        else:
            errors = list(line_errors(lines))
            config = read_tf(path, with_meta=True)
            if path.name == "variables.tf":
                list_inputs[relative.parent] = list_input_names(config)
            blocks = list(declarations(config))
            for kind, provider_type, names, body in blocks:
                if kind == "resource" and names:
                    key = relative.parent, provider_type
                    resources[key].append((relative, body["__start_line__"], names[0]))

            errors.extend(expression_errors(lines))
            errors.extend(block_errors(relative, lines, blocks, list_inputs.get(relative.parent, set())))
        for number, message in errors:
            yield f"{relative}:{number}: {message}"

    yield from resource_name_errors(resources)


def check_staged_tfvars(paths):
    """Only the files passed by pre-commit, including partially staged edits."""
    failed = False
    for path in paths:
        try:
            source = subprocess.check_output(["git", "show", f":{path}"]).decode("utf-8")
        except (subprocess.CalledProcessError, UnicodeError):
            print(f"{path}: 스테이징한 UTF-8 입력을 읽을 수 없습니다.")
            return 1
        # 로컬 피드백은 파일당 세 건으로 제한한다. PR에서는 모든 오류를 표시한다.
        for number, message in islice(input_errors(Path(path), source.splitlines()), 3):
            print(f"{path}:{number}: {message}")
            failed = True
    return int(failed)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staged-tfvars", nargs="+", required=True)
    raise SystemExit(check_staged_tfvars(parser.parse_args().staged_tfvars))
