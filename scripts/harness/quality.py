"""Enforce Terraform source conventions using HCL block locations."""

import re

from scripts.harness.check import read_tf, terraform_paths


IDENTIFIER = re.compile(r"[a-z][a-z0-9]*(?:_[a-z0-9]+)*")
KOREAN = re.compile("[가-힣]")
REGISTRY = "https://registry.terraform.io/providers/hashicorp/aws/latest/docs"
DECLARATIONS = {"resource", "data", "module", "variable", "output", "locals"}


def line_errors(lines):
    for number, line in enumerate(lines, 1):
        if "\t" in line:
            yield number, "탭 대신 공백을 사용하세요."
        if len(line) > 128 and not line.startswith("# Docs: https://"):
            yield number, "128자를 넘는 줄을 나누세요."
        if re.fullmatch(r"\s*#[-=#* ]{4,}", line):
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
                name, body = next(iter(body.items()))
            yield kind, provider_type, [name], body


def comment_errors(kind, provider_type, name, comments):
    if provider_type == "terraform_remote_state":
        if not comments or name not in comments[-1] or not KOREAN.search(comments[-1]):
            yield f"{name} 스택의 출력과 사용 목적을 바로 위에 설명하세요."
        return

    if not provider_type.startswith("aws_"):
        return
    category = "resources" if kind == "resource" else "data-sources"
    docs = f"# Docs: {REGISTRY}/{category}/{provider_type[4:]}"
    if not comments or comments[-1] != docs:
        yield f"블록 바로 위에 공식 문서 링크를 추가하세요. {docs}"
    if not any(KOREAN.search(line) for line in comments):
        yield "리소스 또는 조회 대상의 용도를 한국어로 설명하세요."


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

    for block in body.get("dynamic", []):
        for name, spec in block.items():
            items = spec.get("for_each")
            if isinstance(items, (list, dict)) and len(items) <= 1:
                yield spec["__start_line__"], f"고정된 단건 {name} 블록은 dynamic 없이 작성하세요."


def block_errors(path, lines, config, list_inputs):
    for kind, provider_type, names, body in declarations(config):
        number = body["__start_line__"]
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


def check_quality(root):
    sources = set(terraform_paths(root))
    for base in ("environments", "modules"):
        for path in (root / base).rglob("*.tfvars"):
            if ".terraform" not in path.parts:
                sources.add(path.relative_to(root))

    # 입력 타입을 먼저 읽어 맵의 실제 키와 목록의 인덱스를 구분한다.
    list_inputs = {}
    for path in sources:
        if path.name != "variables.tf" or not (root / path).resolve().is_relative_to(root):
            continue
        list_inputs[path.parent] = {
            name for block in read_tf(root / path).get("variable", [])
            for name, spec in block.items()
            if str(spec.get("type", "")).startswith(("${list(", "${tuple("))
        }

    for relative in sorted(sources):
        path = root / relative
        if not path.is_file() or not path.resolve().is_relative_to(root):
            yield f"{relative}: invalid source path"
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        errors = list(line_errors(lines))
        if path.suffix == ".tfvars":
            if not lines or not lines[0].startswith("# ") or not KOREAN.search(lines[0]):
                errors.append((1, "첫 줄에 설정의 용도를 한국어로 적으세요."))
        else:
            config = read_tf(path, with_meta=True)
            errors.extend(block_errors(relative, lines, config, list_inputs.get(relative.parent, set())))
        for number, message in errors:
            yield f"{relative}:{number}: {message}"
