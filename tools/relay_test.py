"""Exercise four real game processes with Steam test app 480 and anonymous IDs."""
import os
import subprocess
import tempfile
import time

from ww import engine, PROJECT
from pathlib import Path


def main():
    env = dict(os.environ, SteamAppId="480", SteamGameId="480")
    if os.getenv("WW_STEAMCMD_RUNTIME"):
        env["DYLD_LIBRARY_PATH"] = os.environ["WW_STEAMCMD_RUNTIME"]
    logs = Path(tempfile.mkdtemp(prefix="ww-relay-"))
    print("Relay test logs", logs, flush=True)
    code = logs / "join"
    processes = []
    try:
        for name in ("server", "a", "b", "c"):
            path = logs / name
            with path.open("w") as stream:
                proc = subprocess.Popen(
                    [engine(), "--headless", "--log-file", str(path) + ".log", "--script",
                     "tests/relay.gd", "--", name, str(code)], cwd=PROJECT,
                    env=env,
                    stdout=stream, stderr=subprocess.STDOUT)
            processes.append((proc, path))
            if name == "server":
                deadline = time.monotonic() + 40
                while not code.exists() or code.stat().st_size != 15:
                    if proc.poll() is not None or time.monotonic() > deadline:
                        raise SystemExit(path.read_text()[-1500:])
                    time.sleep(0.1)
        failed = False
        for proc, path in processes:
            status = proc.wait(timeout=95)
            log = path.read_text()
            print(path.name, *[s for s in log.splitlines() if "TEST_SUMMARY" in s])
            if status or "TEST_SUMMARY" not in log or "ERROR:" in log:
                print(log[-1200:])
                failed = True
        return int(failed)
    finally:
        for proc, _ in processes:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


if __name__ == "__main__":
    raise SystemExit(main())
