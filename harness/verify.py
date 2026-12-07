"""Run deterministic project checks and keep their actual exit codes."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime

from process import run_bounded

ROOT = Path(__file__).resolve().parents[1]
SCOPES = ("ai", "java", "all")


def new_run(label: str) -> Path:
    run = ROOT / ".harness" / "runs" / f"{datetime.now():%Y%m%d-%H%M%S-%f}-{label}"
    run.mkdir(parents=True)
    return run


def write_json(path: Path, data: object) -> None:
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def run_check(name: str, command: list[str], cwd: Path, output: Path, timeout: int,
              *, env: dict[str, str] | None = None) -> dict:
    log = output / f"{name}.log"
    start = time.monotonic()
    code = None
    with log.open("wb") as stream:
        try:
            code = run_bounded(command, cwd=cwd, log=stream, timeout=timeout, env=env)
        except (OSError, subprocess.TimeoutExpired) as error:
            stream.write(f"\n{error}\n".encode("utf-8"))
    return {"name": name, "status": "blocked" if code is None else "pass" if code == 0 else "fail",
            "exit_code": code, "seconds": round(time.monotonic() - start, 2), "log": log.name}


def ai_python() -> str:
    venv = ROOT / "ai-service" / ".venv"
    interpreter = venv / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
    return str(interpreter) if interpreter.is_file() else sys.executable


def maven_command() -> list[str]:
    maven = shutil.which("mvn.cmd" if os.name == "nt" else "mvn")
    command = [maven or ("mvn.cmd" if os.name == "nt" else "mvn")]
    command += ["-o", "-B", "--no-transfer-progress"]
    user_profile = os.environ.get("USERPROFILE")
    cache = os.environ.get("DATSAN_MAVEN_REPO")
    if not cache and os.name == "nt" and user_profile:
        cache_dir = Path(user_profile) / ".m2" / "repository"
        if cache_dir.is_dir():
            cache = str(cache_dir)
    if cache:
        command.append(f"-Dmaven.repo.local={cache}")
    return command


def verify(scope: str, output: Path) -> dict:
    output.mkdir(parents=True, exist_ok=True)
    checks = []
    if scope in ("ai", "all"):
        command = [ai_python(), "-B", "-X", "utf8", "-m", "pytest", "-q", "-ra",
                   "-p", "no:cacheprovider"]
        ai_root = ROOT / "ai-service"
        ai_env = os.environ | {"PYTHON_DOTENV_DISABLED": "1", "LANGSMITH_TRACING": "false",
                              "LANGCHAIN_TRACING_V2": "false"}
        checks.append(run_check("ai-tests", [*command, "tests"], ai_root, output, 120, env=ai_env))
        checks.append(run_check("chat-eval", [*command, str(ROOT / "evals/test_chat_contract.py")],
                                ai_root, output, 120, env=ai_env))
        for check in checks:
            log = (output / check["log"]).read_text(encoding="utf-8", errors="replace")
            if "No module named" in log and "ModuleNotFoundError" not in log:
                check["status"] = "blocked"
            if check["status"] == "pass" and not re.search(r"\b[1-9][0-9]* passed\b", log):
                check["status"] = "fail"
                check["detail"] = "pytest reported no passing tests"
    if scope in ("java", "all"):
        check = run_check("java-tests", [*maven_command(), "-Dtest=*,!DemoApplicationTests",
                          "-Dsurefire.failIfNoSpecifiedTests=false", "test"],
                          ROOT / "demo", output, 240)
        log = (output / check["log"]).read_text(encoding="utf-8", errors="replace")
        if "in offline mode" in log or "Could not create local repository" in log:
            check["status"] = "blocked"
        counts = re.findall(r"Tests run: (\d+), Failures: \d+, Errors: \d+, Skipped: (\d+)", log)
        executed = max((int(total) - int(skipped) for total, skipped in counts), default=0)
        check["detail"] = f"{executed} test(s) executed. Live Spring context excluded."
        checks.append(check)
    states = {check["status"] for check in checks}
    status = "blocked" if "blocked" in states else "fail" if "fail" in states else "pass"
    report = {"scope": scope, "status": status, "checks": checks,
              "not_run": ["live retrieval", "live Spring context", "live gateway or provider calls"]}
    write_json(output / "verify.json", report)
    for check in checks:
        print(f'{check["status"].upper()} {check["name"]}: {output / check["log"]}', flush=True)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scope", choices=SCOPES, default="all")
    args = parser.parse_args()
    output = new_run("verify")
    return {"pass": 0, "fail": 1, "blocked": 2}[verify(args.scope, output)["status"]]


if __name__ == "__main__":
    sys.exit(main())
