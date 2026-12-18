"""Inspect PreToolUse input locally. Never execute or print the supplied command."""

import json
import re
import shlex
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
INFRA = "AI는 인프라와 state를 변경할 수 없습니다. 검증은 저장소의 모의 테스트를 사용하세요."
FILES = "프로젝트 밖의 문서와 파일을 변경하거나 삭제할 수 없습니다. 대상 경로를 확인하세요."
UNKNOWN = "작업 대상을 안전하게 확인할 수 없어 실행을 차단했습니다."
PATCH_PATH = re.compile(r"^\*\*\* (?:Add File|Update File|Delete File|Move to): (.+)$", re.M)
CLOUD_TOOLS = {"aws", "aws-vault", "eksctl", "terragrunt", "pulumi", "cdk", "argocd", "kops"}
LOCAL_ONLY = {
    "kubectl": {"version", "help", "explain", "api-resources", "get", "describe", "logs"},
    "helm": {"version", "help", "lint", "template", "show", "list", "status"},
}
SHELLS = {"bash", "dash", "sh", "zsh", "ksh"}


def resolve_target(cwd, name):
    if not name or any(char in name for char in "$*?[]{}" + chr(96)):
        raise ValueError
    return (cwd / Path(name).expanduser()).resolve()


def check_paths(cwd, names):
    for name in names:
        target = resolve_target(cwd, name)
        if target == ROOT or not target.is_relative_to(ROOT):
            return FILES
    return None


def commands(script):
    lexer = shlex.shlex(script, posix=True, punctuation_chars=";&|()\n<>")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    words = []
    for word in lexer:
        if word and not word.strip(";&|()\n"):
            if words:
                yield words
                words = []
        else:
            words.append(word)
    if words:
        yield words


def terraform_is_local(args):
    if args and args[0].startswith("-chdir="):
        args = args[1:]
    if not args or args[0] in {"-version", "--version", "version", "fmt", "validate", "help", "-help"}:
        return True
    if args[0] == "init":
        return [arg for arg in args if arg.startswith("-backend")] == ["-backend=false"] and not any(
            arg.startswith(("-migrate-state", "-force-copy", "-cloud")) for arg in args
        )
    return args[:2] in (["providers", "lock"], ["providers", "schema"])


def check_git(args, cwd):
    for index, arg in enumerate(args):
        if arg == "-C":
            cwd = resolve_target(cwd, args[index + 1])
        elif arg.startswith("-C"):
            cwd = resolve_target(cwd, arg[2:])
        elif arg.startswith(("--work-tree", "--git-dir")):
            return UNKNOWN
        elif arg in {"rm", "mv", "clean", "reset", "restore", "checkout", "switch"}:
            if not cwd.is_relative_to(ROOT):
                return FILES
            if arg in {"rm", "mv", "clean"}:
                return check_paths(cwd, [name for name in args[index + 1:] if not name.startswith("-")])
            break
    return None


def checked_arguments(words, cwd):
    """Check output paths before passing only command arguments to the policy."""
    remaining = iter(words)
    args = []
    for word in remaining:
        if word not in {">", ">>", ">|", "&>", "&>>", ">&", "<"}:
            args.append(word)
            continue
        name = next(remaining, None)
        if not name:
            raise ValueError
        if word == "<" or name == "/dev/null" or (word == ">&" and name.isdecimal()):
            continue
        if check_paths(cwd, [name]):
            raise ValueError
    return args


def check_file_command(program, args, cwd):
    if any(arg.startswith(("-t", "--target-directory", "--reference")) for arg in args):
        return UNKNOWN
    targets = [arg for arg in args if not arg.startswith("-")]
    if not targets:
        return UNKNOWN
    if program not in {"cp", "mv"}:
        return check_paths(cwd, targets)
    if len(targets) < 2:
        return UNKNOWN
    sources = targets[:-1]
    if program == "mv" and check_paths(cwd, sources):
        return FILES
    destination = resolve_target(cwd, targets[-1])
    if destination.is_dir():
        return check_paths(cwd, [str(destination / Path(source).name) for source in sources])
    return check_paths(cwd, [targets[-1]])


def check_command(program, args, cwd, depth):
    if program in {"terraform", "tofu"}:
        if not terraform_is_local(args):
            return INFRA
        if args and args[0].startswith("-chdir="):
            cwd = resolve_target(cwd, args[0].split("=", 1)[1])
            args = args[1:]
        if args and args[0] in {"fmt", "init"}:
            if not cwd.is_relative_to(ROOT):
                return FILES
            if args[0] == "fmt" and "-check" not in args:
                return check_paths(cwd, [arg for arg in args[1:] if not arg.startswith("-") and arg != "."])
    elif program in CLOUD_TOOLS:
        return INFRA
    elif program in LOCAL_ONLY:
        if not args or args[0] not in LOCAL_ONLY[program]:
            return INFRA
    elif program in SHELLS:
        for i, flag in enumerate(args):
            if re.fullmatch(r"-[a-zA-Z]*c", flag):
                return check_shell(args[i + 1], cwd, depth + 1)
        return UNKNOWN
    elif program in {"eval", "ssh", "source", ".", "osascript"}:
        return UNKNOWN
    elif program == "git":
        return check_git(args, cwd)
    elif program in {"rm", "rmdir", "unlink", "trash", "mv", "shred", "truncate", "tee", "cp"}:
        return check_file_command(program, args, cwd)
    elif program == "find" and {"-delete", "-exec", "-execdir"}.intersection(args):
        return UNKNOWN
    elif program == "sed" and any(arg.startswith("-i") for arg in args):
        return check_paths(cwd, [arg for arg in args if arg and not arg.startswith("-")])
    return None


def command_words(words):
    """Skip leading assignments and wrappers without interpreting program arguments."""
    for index, word in enumerate(words):
        program = Path(word).name
        if program in {"sudo", "xargs"} or word in {"-S", "--split-string", "-u", "--unset"}:
            return None
        if re.match(r"^[a-zA-Z_]\w*=", word) or word.startswith("-"):
            continue
        if program in {"env", "command", "exec", "time", "then", "do", "if", "!"}:
            continue
        return words[index:]
    return []


def check_shell(script, cwd, depth=0):
    if depth > 6 or not isinstance(script, str) or not script.strip():
        return UNKNOWN
    if re.search(r"\bpython[0-9.]*\b", script) and re.search(
        r"\b(?:subprocess|boto3)\b|\b(?:unlink|rmtree|remove|rmdir|rename|system|os\.replace)\s*\(", script
    ):
        return UNKNOWN
    for words in commands(script):
        command = command_words(checked_arguments(words, cwd))
        if command is None:
            return UNKNOWN
        if not command:
            continue
        word, *args = command
        program = Path(word).name
        if program in {"cd", "pushd"}:
            cwd = resolve_target(cwd, args[-1]) if args else Path.home()
            continue
        if program == "popd" or "$" in word or chr(96) in word:
            return UNKNOWN
        reason = check_command(program, args, cwd, depth)
        if reason:
            return reason
    return None


def check_event(event):
    if event["hook_event_name"] != "PreToolUse":
        return UNKNOWN
    tool = event["tool_name"]
    data = event["tool_input"]
    cwd = Path(event["cwd"]).resolve()
    if tool in {"Bash", "exec_command", "shell_command"}:
        workdir = data.get("workdir") or data.get("cwd")
        if workdir:
            cwd = resolve_target(cwd, workdir)
        return check_shell(data.get("command", data.get("cmd")), cwd)
    if tool in {"Write", "Edit", "MultiEdit", "NotebookEdit"}:
        return check_paths(cwd, [data.get("file_path") or data["notebook_path"]])
    if tool == "apply_patch":
        names = PATCH_PATH.findall(data.get("command") or data.get("patch") or data["input"])
        return check_paths(cwd, names) if names else UNKNOWN
    if tool == "mcp__filesystem__delete_file":
        return check_paths(cwd, [data["path"]])
    if tool == "mcp__filesystem__move_file":
        return check_paths(cwd, [data["source"], data["destination"]])
    if tool.startswith("mcp__"):
        return INFRA
    return None


if __name__ == "__main__":
    try:
        denial = check_event(json.load(sys.stdin))
    except (ValueError, KeyError, IndexError, TypeError, AttributeError, OSError, RuntimeError):
        denial = UNKNOWN
    if denial:
        print(denial, file=sys.stderr)
        sys.exit(2)
