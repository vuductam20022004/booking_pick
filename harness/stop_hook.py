"""Optional Codex Stop hook for interactive sessions."""
import json
import os
import sys
from contextlib import redirect_stdout

from verify import SCOPES, new_run, verify


def main() -> None:
    scope = os.environ.get("DATSAN_VERIFY_ON_STOP")
    if scope not in SCOPES:
        print("{}")
        return
    event = json.load(sys.stdin)
    output = new_run("stop")
    with redirect_stdout(sys.stderr):
        report = verify(scope, output)
    log_path = output / "verify.json"
    status = report["status"]
    if status == "fail" and not event.get("stop_hook_active"):
        response = {"decision": "block", "reason":
                    f"Verification failed. Read {log_path}, address the failures within the "
                    "requested task, then report the actual check results."}
    else:
        response = {"systemMessage": f"Verification status: {status}. Report: {log_path}"}
    print(json.dumps(response))


if __name__ == "__main__":
    main()
