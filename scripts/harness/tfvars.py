"""Check stack input sections without printing variable values."""

import json
import re
from pathlib import Path

import hcl2
from lark import Tree
from lark.exceptions import LarkError


BORDER = "#" * 40
KOREAN = re.compile("[가-힣]")
IDENTIFIER = re.compile(r"[a-z][a-z0-9]*(?:_[a-z0-9]+)*")
PLACEHOLDER = re.compile(r"main|default|item|[a-z]|\d+", re.IGNORECASE)
SECTIONS = {
    "공통 태그": {"tags"},
    "VPC": {"vpc_cidr", "enable_dns_support", "enable_dns_hostnames"},
    "서브넷": {
        "availability_zones", "public_subnet_cidrs", "private_subnet_cidrs",
        "public_subnet_tags", "private_subnet_tags",
    },
    "NAT Gateway": {"nat_gateway_count", "nat_gateway_zone"},
    "보안 그룹": {"security_groups"},
    "보안 그룹 규칙": {"security_group_rules"},
}

# 기존 for_each 주소는 스택 개편 시 함께 변경한다. 파일이나 하위 키 전체를 제외하지 않는다.
BASELINE = json.loads(Path(__file__).with_name("tfvars_baseline.json").read_text(encoding="utf-8"))


def heading_errors(lines, previous, start, borders):
    if len(borders) != 2:
        yield start + 1, "제목 위아래에 # 40개로 구분선을 작성하세요."
        return
    top, bottom = borders
    expected = previous + 1 if previous else 0
    if top != expected or (previous and lines[previous].strip()):
        yield top + 1, "첫 줄부터 제목을 작성하고 섹션 사이는 한 줄만 비우세요."
    comments = lines[top + 1:bottom]
    if not comments or not KOREAN.search(comments[0]):
        yield top + 1, "구분선 다음 줄에 한국어로 설정 제목을 적으세요."
    if any(not line.startswith("# ") or not line[2:].strip() for line in comments + lines[bottom + 1:start]):
        yield top + 1, "제목과 선택 설명은 # 으로 시작하고 바로 아래에 설정을 작성하세요."


def layout_errors(lines, attributes):
    # HCL 속성 내부의 문자열, 중첩 객체와 주석은 섹션 경계로 해석하지 않는다.
    previous = 0
    current = None
    last_group = -1
    for name, attr in attributes:
        start = attr.meta.line - 1
        borders = [i for i in range(previous, start) if lines[i] == BORDER]
        if not previous or borders:
            yield from heading_errors(lines, previous, start, borders)
            current = None
        if (name == "tags" and previous) or current == "공통 태그":
            yield start + 1, "공통 tags는 첫 섹션에 단독으로 작성하세요."
            return
        for order, (title, keys) in enumerate(SECTIONS.items()):
            if name not in keys:
                continue
            if current and current != title:
                yield start + 1, f"{title} 설정은 별도 제목으로 분리하세요."
            elif order < last_group:
                yield start + 1, f"{title} 설정의 섹션 순서를 확인하세요."
            current = title
            last_group = order
            break
        previous = attr.meta.end_line
    if any(line == BORDER for line in lines[previous:]):
        yield previous + 1, "설정이 없는 구분선을 제거하세요."


def role_errors(source, node, path, allowed):
    # 실제 객체를 값으로 갖는 키만 검사한다. 태그 이름과 문자열 값은 건드리지 않는다.
    if node.data != "expr_term" or not isinstance(node.children[0], Tree):
        return
    obj = node.children[0]
    if obj.data != "object":
        return
    keys = set()
    for item in obj.children:
        if not isinstance(item, Tree) or item.data != "object_elem":
            continue
        key = item.children[0].meta
        name = source[key.start_pos:key.end_pos].strip('"')
        if name in keys:
            yield key.line, "같은 객체에 중복된 키가 있습니다."
        keys.add(name)
        child = f"{path}.{name}"
        value = item.children[-1]
        if PLACEHOLDER.fullmatch(name) and child not in allowed and any(value.find_data("object")):
            yield key.line, "자원 맵 키는 main, default, item, 한 글자, 순번 대신 역할명으로 작성하세요."
        yield from role_errors(source, value, child, allowed)


def subnet_errors(tree, positions):
    try:
        values = hcl2.transform(tree)
    except (LarkError, ValueError):
        yield positions["availability_zones"], "서브넷 목록 형식을 확인하세요."
        return
    zones = values["availability_zones"]
    if not isinstance(zones, list) or not all(
        isinstance(zone, str) and re.fullmatch(r"[a-z]{2}(?:-[a-z0-9]+)+-\d+[a-z]", zone) for zone in zones
    ):
        yield positions["availability_zones"], "가용 영역은 리전을 포함한 전체 이름으로 작성하세요."
        return
    if len(set(zones)) != len(zones):
        yield positions["availability_zones"], "가용 영역은 중복될 수 없습니다."
    for key in ("public_subnet_cidrs", "private_subnet_cidrs"):
        if key in values and (not isinstance(values[key], list) or len(values[key]) != len(zones)):
            yield positions[key], f"{key} 길이를 availability_zones와 맞추세요."


def tfvars_errors(relative, lines):
    source = "\n".join(lines) + "\n"
    try:
        tree = hcl2.parses(source)
    except (LarkError, ValueError) as error:
        yield getattr(error, "line", 1), "tfvars HCL 구문을 확인하세요."
        return

    attributes = [
        (str(node.children[0].children[0]), node)
        for node in tree.children[0].children if node.data == "attribute"
    ]
    if not attributes or any(tree.find_data("block")):
        yield 1, "tfvars에는 최상위 변수 대입만 작성하세요."
        return
    if relative.name == "common.auto.tfvars":
        if not lines or not lines[0].startswith("# ") or not KOREAN.search(lines[0]):
            yield 1, "첫 줄에 공통 설정의 용도를 한국어로 적으세요."
    else:
        yield from layout_errors(lines, attributes)
    allowed = BASELINE.get(relative.as_posix(), ())
    positions = {}
    for name, attr in attributes:
        number = attr.meta.line
        if name in positions:
            yield number, "최상위 변수는 한 번만 선언하세요."
            return
        positions[name] = number
        if not IDENTIFIER.fullmatch(name) or PLACEHOLDER.fullmatch(name):
            yield number, "최상위 변수는 용도가 드러나는 snake_case로 작성하세요."
        if name in {"network", "networks"} and name not in allowed:
            yield number, "네트워크 설정은 기능별 최상위 변수로 나누세요."
        yield from role_errors(source, attr.children[-1], name, allowed)
    if "availability_zones" in positions:
        yield from subnet_errors(tree, positions)
