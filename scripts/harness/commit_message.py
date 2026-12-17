"""Check the repository's Korean commit convention without rewriting messages."""

import re
import sys
from pathlib import Path


SUBJECT = re.compile(r"(?:feat|fix|refactor|docs|test|ci|chore)(?:\([^\s()]+\))?: \S.*")
SIGNATURE = re.compile(r"co-(?:authored|developed)-by\s*:|generated with\b", re.IGNORECASE)


def check_message(text):
    lines = [line.rstrip() for line in text.splitlines() if not line.startswith("#")]
    if not lines:
        return "커밋 메시지가 비어 있습니다."
    message = "\n".join(lines)
    if SIGNATURE.search(message) or "\u00b7" in message:
        return "공동 작성자 표기, 도구 서명과 가운뎃점은 제외하세요."

    subject = lines[0]
    if subject.startswith(("Merge ", 'Revert "')):
        return None
    if not SUBJECT.fullmatch(subject) or not re.search("[가-힣]", subject.split(": ", 1)[1]):
        return "제목은 fix(network): 환경 간 state 참조 차단 형식으로 작성하세요."
    if len(lines) < 3 or lines[1] or not any(lines[2:]):
        return "제목 다음 한 줄을 비우고 변경 이유, 영향과 검증 결과를 작성하세요."
    return None


if __name__ == "__main__":
    error = check_message(Path(sys.argv[1]).read_text(encoding="utf-8"))
    if error:
        raise SystemExit(error)
