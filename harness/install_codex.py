"""Copy this project's Codex hook and skills into their discovery directories."""
import argparse
from shutil import copyfile

from verify import ROOT


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    source = ROOT / "harness/codex"
    files = [(source / "hooks.json", ROOT / ".codex/hooks.json")]
    files += [(skill, ROOT / ".agents/skills" / skill.parent.name / "SKILL.md")
              for skill in sorted((source / "skills").glob("*/SKILL.md"))]
    for base, target in files:
        if target.resolve() != target:
            parser.exit(2, f"Unexpected link or redirect: {target}\n")
        if target.exists() and (not target.is_file() or target.read_bytes() != base.read_bytes()):
            parser.exit(2, f"Existing project configuration differs: {target}\n")
    for base, target in files:
        if target.exists():
            print(f"Up to date: {target}")
        elif args.dry_run:
            print(f"Would install: {target}")
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            copyfile(base, target)
            print(f"Installed: {target}")


if __name__ == "__main__":
    main()
