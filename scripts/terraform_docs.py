"""Generate module README tables from the Git index without staging any files."""

import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory


CONFIG = ".terraform-docs.yml"
START = "<!-- BEGIN_TF_DOCS -->"
END = "<!-- END_TF_DOCS -->"


def checkout_modules(root):
    """Isolate terraform-docs from untracked files and partially staged edits."""
    entries = subprocess.check_output(
        ["git", "ls-files", "--stage", "-z", "--", CONFIG, "modules/aws"]
    )
    files = []
    docs = set()
    for entry in entries.decode().split("\0"):
        if not entry:
            continue
        status, name = entry.split("\t", 1)
        path = Path(name)
        if "tests" in path.parts:
            continue
        if name.endswith((".tf", ".tf.json")):
            docs.add(path.with_name("README.md"))
        elif name != CONFIG and path.name not in {"README.md", ".terraform.lock.hcl"}:
            continue
        if not status.startswith("100"):
            raise ValueError(f"Expected a regular staged file: {path}")
        files.append(name)

    if CONFIG not in files:
        raise ValueError(f"Stage {CONFIG} before generating module docs.")
    subprocess.run(
        ["git", "checkout-index", f"--prefix={root}/", "-z", "--stdin"],
        input="\0".join(files).encode() + b"\0",
        check=True,
    )
    return sorted(docs)


def manual_text(doc, data):
    text = data.decode()
    if START not in text and END not in text:
        return text.strip()
    markers = [line for line in text.splitlines() if START in line or END in line]
    if markers != [START, END]:
        raise ValueError(f"Fix terraform-docs markers in {doc}")
    return (text.split(START)[0] + text.split(END)[1]).strip()


def write_update(doc, original, generated):
    if doc.exists() and (not doc.is_file() or doc.stat().st_nlink != 1):
        raise ValueError(f"Expected a regular, unlinked README: {doc}")
    current = doc.read_bytes() if doc.exists() else None
    if current != original:
        print(f"Preserved unstaged changes. Review and stage {doc} before retrying.")
        return
    doc.write_bytes(generated)
    print(f"Review and stage the updated {doc} before retrying.")


def refresh(root):
    staged = {}
    for doc in checkout_modules(root):
        original = (root / doc).read_bytes() if (root / doc).exists() else None
        staged[doc] = original, manual_text(doc, original or b"")

    if not staged:
        return 0
    subprocess.run(
        ["terraform-docs", "--output-file", "README.md", "--output-mode", "inject", "."],
        cwd=root,
        check=True,
        stdout=subprocess.DEVNULL,
    )
    failed = False
    for doc, (original, description) in staged.items():
        if any(path.is_symlink() for path in (doc, *doc.parents)):
            raise ValueError(f"Refusing to update a linked README path: {doc}")
        generated = (root / doc).read_bytes()
        if START.encode() not in generated or description != manual_text(doc, generated):
            raise ValueError(f"Check the generated markers and manual text in {doc}")
        if not description:
            print(f"Describe the module outside the generated table in {doc}")
            failed = True
        if generated != original:
            write_update(doc, original, generated)
            failed = True
    return int(failed)


def main():
    try:
        with TemporaryDirectory() as directory:
            return refresh(Path(directory))
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(error)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
