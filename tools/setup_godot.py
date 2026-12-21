"""Install the verified editor in .tools. Requires curl and Python 3.9+."""

import hashlib
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import zipfile

VERSION = "4.6.1-stable"
BUILDS = {
    "Darwin": ("macos.universal", "f43613ad72ab1cc9ef14383545f4de344844451a5c9c5f4ea4a923f1f34f91e4"),
    "Linux": ("linux.x86_64", "cecd0cb6b55e931318a9d7237dc4197d69ea914966787a454808523626e2789f"),
    "Windows": ("win64.exe", "088da0457e2d1f7f8a45e6d4605a42b756ea33b9ccd75059bdbc01bb31c2b40d"),
}
DEST = Path(__file__).resolve().parents[1] / ".tools"


def install():
    system = platform.system()
    if system not in BUILDS or (system != "Darwin" and platform.machine().lower() not in ("amd64", "x86_64")):
        raise SystemExit("Install Godot 4.6.1 for this architecture and set GODOT to the binary.")
    suffix, digest = BUILDS[system]
    stem = f"Godot_v{VERSION}_{suffix}"
    target = DEST / {"Darwin": "Godot.app", "Linux": "godot", "Windows": stem}[system]
    if target.exists():
        raise SystemExit(f"Already present, leaving in place: {target}")
    DEST.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=DEST) as tmp:
        archive = Path(tmp) / "godot.zip"
        url = f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}/{stem}.zip"
        subprocess.run(["curl", "-fsSL", "--retry", "3", url, "-o", str(archive)], check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != digest:
            raise SystemExit("Godot download failed SHA-256 verification")
        if system == "Darwin":
            subprocess.run(["ditto", "-x", "-k", str(archive), tmp], check=True)
            shutil.move(str(Path(tmp) / "Godot.app"), str(target))
        else:
            with zipfile.ZipFile(archive) as z:
                binary = Path(z.extract(stem, tmp))
                if system == "Windows":
                    wrapper = z.extract(stem.replace(".exe", "_console.exe"), tmp)
                    shutil.move(wrapper, str(DEST / Path(wrapper).name))
                binary.chmod(0o755)
                shutil.move(str(binary), str(target))
    print("Installed", target)


if __name__ == "__main__":
    install()
