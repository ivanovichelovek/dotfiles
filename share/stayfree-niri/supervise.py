#!/usr/bin/env python3
"""Recover when StayFree stops tracking for an update but never exits."""

import datetime
import os
from pathlib import Path
import signal
import subprocess
import sys
import time


def main():
    logs = Path.home() / ".config/StayFree/logs"
    offsets = {p: p.stat().st_size for p in logs.glob("*.log")}
    child = subprocess.Popen(
        ["/usr/bin/stayfree", *sys.argv[1:]],
        start_new_session=True,
    )
    stopping = False

    def forward(signum, _frame):
        nonlocal stopping
        stopping = True
        try:
            os.killpg(child.pid, signum)
        except ProcessLookupError:
            pass

    signal.signal(signal.SIGTERM, forward)
    signal.signal(signal.SIGINT, forward)
    update_deadline = None
    while True:
        # Only consume new log bytes, including the first entries after midnight.
        path = logs / (datetime.date.today().isoformat() + ".log")
        try:
            size = path.stat().st_size
            offset = offsets.get(path, 0)
            if size < offset:
                offset = 0
            with path.open("rb") as stream:
                stream.seek(offset)
                for line in stream:
                    if b"Stopped all tasks" in line and update_deadline is None:
                        update_deadline = time.monotonic() + 120
                offsets[path] = stream.tell()
        except FileNotFoundError:
            pass

        status = child.poll()
        if status is not None:
            # Relaunch through systemd and the niri PATH even after a clean update exit.
            if update_deadline is not None and not stopping:
                return 1
            return status if status >= 0 else 128 - status
        if update_deadline is not None and time.monotonic() >= update_deadline and not stopping:
            print("StayFree update stalled after stopping tasks; restarting", file=sys.stderr, flush=True)
            os.killpg(child.pid, signal.SIGTERM)
            try:
                child.wait(timeout=15)
            except subprocess.TimeoutExpired:
                os.killpg(child.pid, signal.SIGKILL)
                child.wait()
            return 1
        time.sleep(2)


if __name__ == "__main__":
    sys.exit(main())
