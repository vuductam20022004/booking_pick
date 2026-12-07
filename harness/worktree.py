"""Capture changes relative to the start of a run, including untracked source."""
from __future__ import annotations

from dataclasses import dataclass
from difflib import unified_diff
from hashlib import sha256
from pathlib import Path
import subprocess

from verify import ROOT


@dataclass(frozen=True)
class Entry:
    digest: str
    lines: tuple[str, ...] | None


def git(*args: str) -> bytes:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, check=True).stdout


def index_identity() -> tuple[bytes, str]:
    return git("rev-parse", "HEAD"), sha256(git("ls-files", "--stage", "-z")).hexdigest()


def sensitive(name: str) -> bool:
    leaf = Path(name).name.lower()
    if leaf in (".env.example", ".env.sample", ".env.template"):
        return False
    compact = leaf.replace("-", "").replace("_", "")
    return (leaf == "chusanjwtutil.java" or leaf.startswith((".env", "application.")) or
            (leaf.startswith("application-") and leaf.endswith((".properties", ".yaml", ".yml"))) or
            "serviceaccount" in compact or leaf.endswith((".pem", ".p12", ".key")))


def protected(name: str) -> bool:
    return sensitive(name) or name.casefold().startswith(
        (".agents/", ".codex/", "harness/", "evals/"))


def snapshot() -> dict[str, Entry]:
    names = set(git("ls-files", "--cached", "--others", "--exclude-standard", "-z")
                .decode("utf-8", errors="surrogateescape").split("\0"))
    names.update(p.relative_to(ROOT).as_posix() for folder in (ROOT, ROOT / "ai-service")
                 for p in folder.glob(".env*"))
    entries = {}
    for name in sorted(names):
        if not name or name.startswith((".harness/", ".claude/worktrees/")):
            continue
        path = ROOT / name
        if not path.resolve().is_relative_to(ROOT) or path.is_symlink() or not path.is_file():
            continue
        data = path.read_bytes()
        lines = None
        if not sensitive(name) and len(data) <= 512_000 and b"\0" not in data:
            try:
                lines = tuple(data.decode("utf-8-sig").splitlines())
            except UnicodeDecodeError:
                pass
        entries[name] = Entry(sha256(data).hexdigest(), lines)
    return entries


def changes(before: dict[str, Entry], after: dict[str, Entry]) -> list[str]:
    return sorted(name for name in before.keys() | after.keys()
                  if before.get(name) != after.get(name))


def patch(before: dict[str, Entry], after: dict[str, Entry], paths: list[str]) -> str:
    empty = Entry("", ())
    result = []
    for name in paths:
        old, new = before.get(name, empty), after.get(name, empty)
        if old.lines is None or new.lines is None or old.lines == new.lines:
            result.append(f"# {name}: change detected, text diff omitted")
        else:
            result.extend(unified_diff(old.lines, new.lines, fromfile=f"before/{name}",
                                       tofile=f"after/{name}", lineterm=""))
    return "\n".join(result) + "\n"


def added_whitespace(before: dict[str, Entry], after: dict[str, Entry], paths: list[str]) -> list[str]:
    findings = []
    for name in paths:
        lines = patch(before, after, [name]).splitlines()
        if any(line.startswith("+") and line.endswith((" ", "\t")) for line in lines[2:]):
            findings.append(name)
    return findings
