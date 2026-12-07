"""Run local checks and stop their process tree if the run is interrupted."""
from __future__ import annotations

import os
import signal
import subprocess


def run_bounded(command: list[str], *, timeout: int, log, data: bytes | None = None, **kwargs) -> int:
    stdin = subprocess.PIPE if data is not None else subprocess.DEVNULL
    with subprocess.Popen(command, stdin=stdin, stdout=log, stderr=subprocess.STDOUT,
                          start_new_session=os.name != "nt", **kwargs) as process:
        try:
            process.communicate(input=data, timeout=timeout)
        except (subprocess.TimeoutExpired, KeyboardInterrupt):
            if process.poll() is None:
                try:
                    if os.name == "nt":
                        subprocess.run(["taskkill", "/pid", str(process.pid), "/t", "/f"],
                                       stdout=log, stderr=subprocess.STDOUT, timeout=10, check=True)
                    else:
                        os.killpg(process.pid, signal.SIGKILL)
                except (OSError, subprocess.SubprocessError):
                    process.kill()
            process.wait()
            raise
        return process.returncode
