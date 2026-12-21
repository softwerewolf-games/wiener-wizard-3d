"""Build, test and publish the Windows playtest to a local Dropbox folder."""

import argparse
from datetime import datetime, timezone
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

import ww


GAME = "Wiener Wizard.exe"
FILES = ("steam_api64.dll", "wizard_steam.dll", GAME)
ZIP = "Wiener-Wizard-Windows.zip"
MARKER = "BUILD.txt"
BUILD = ww.ROOT / "build"


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def package(folder, revision):
    for name in FILES:
        with (folder / name).open("rb") as f:
            if f.read(2) != b"MZ":
                raise ValueError(f"Invalid Windows binary: {name}")
    archive = folder / ZIP
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
        for name in FILES:
            z.write(folder / name, name)
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None:
            raise ValueError("Failed Windows ZIP integrity check")
    hashes = {name: digest(folder / name) for name in (*FILES, ZIP)}
    stamp = datetime.now(timezone.utc).isoformat(timespec="seconds")
    (folder / MARKER).write_text(
        f"Wiener Wizard for Windows x64\nRevision {revision}\nBuilt {stamp}\n\n"
        "Wait for Dropbox to finish syncing. Run Wiener Wizard.exe with both DLLs beside it.\n"
        "Alternatively extract the entire ZIP to a local folder and run the game there.\n\n"
        "SHA-256\n" + "".join(f"{value}  {name}\n" for name, value in hashes.items()),
        encoding="utf-8")
    hashes[MARKER] = digest(folder / MARKER)
    return hashes


def install(source, dest, expected):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and digest(dest) == expected:
        return
    with tempfile.NamedTemporaryFile(dir=dest.parent, prefix=".ww-", delete=False) as tmp:
        staged = Path(tmp.name)
    try:
        shutil.copyfile(source, staged)
        if digest(staged) != expected:
            raise ValueError(f"Copy verification failed for {dest}")
        staged.replace(dest)
    finally:
        staged.unlink(missing_ok=True)


def publish(folder, dest, hashes):
    # Keep unrelated files and playtest results. Update the build marker last.
    for name in (*FILES, ZIP, MARKER):
        install(folder / name, dest / name, hashes[name])
    for name, expected in hashes.items():
        if digest(dest / name) != expected:
            raise ValueError(f"Verification failed for {dest / name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", type=Path, default=os.getenv("WW_SHIP_DIR"),
                        help="Override the ww-builds directory (also WW_SHIP_DIR)")
    args = parser.parse_args()
    if args.dest:
        dest = args.dest.expanduser().resolve()
    else:
        dropbox = Path.home() / "Dropbox"
        if not dropbox.is_dir():
            raise SystemExit("Dropbox not found. Set --dest to the synced ww-builds directory.")
        dest = dropbox / "ww-builds"

    build = [sys.executable, "tools/build_steam.py"]
    if sys.platform == "darwin":
        build += ["--target", "aarch64-apple-darwin", "--target", "x86_64-apple-darwin"]
    elif sys.platform != "win32":
        build += ["--target", "x86_64-unknown-linux-gnu"]
    if sys.platform != "win32":
        build += ["--target", "x86_64-pc-windows-gnu"]
    subprocess.run(build, cwd=ww.ROOT, check=True)
    logs = ww.ROOT / "artifacts" / datetime.now().strftime("ship-%Y%m%d-%H%M%S-%f")
    subprocess.run([sys.executable, "tools/ww.py", "check", "--network", "--out", logs],
                   cwd=ww.ROOT, check=True)
    if "PASS native Steam extension loaded" not in (logs / "tests-steam.txt").read_text(encoding="utf-8"):
        raise SystemExit("The host Steam extension did not load. Check the staged libraries.")
    revision = ww.git("rev-parse", "--short", "HEAD") or "unknown"
    if ww.git("status", "--porcelain"):
        revision += " + local changes"
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=BUILD) as staging:
        folder = Path(staging)
        ww.run(ww.engine(), logs, "windows-export",
               ["--headless", "--export-release", "Windows Desktop", str(folder / GAME)])
        hashes = package(folder, revision)
        for name in FILES:
            install(folder / name, BUILD / "windows" / name, hashes[name])
        install(folder / ZIP, BUILD / ZIP, hashes[ZIP])
        publish(folder, dest, hashes)
        print(f"Verified Windows build {revision} in {dest}\n{ZIP} SHA-256 {hashes[ZIP]}")


if __name__ == "__main__":
    main()
