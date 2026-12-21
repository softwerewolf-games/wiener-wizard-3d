"""Install the verified editor in .tools. Requires curl and Python 3.9+."""

import argparse
import hashlib
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import zipfile

VERSION = "4.8-stable"
DEST = Path(__file__).resolve().parents[1] / ".tools" / "godot-4.8"
# Official godot-builds 4.8-stable SHA512-SUMS.txt
SHA512 = {
    "macos.arm64.zip": "3df1db4f3b3ecfaf9d759166e3129881a3cf88e3c2ad9190cbd6d7831c42826aa13aa468e71d83c27368c6fabd0f5689b6902ce3ce350e60a04ac081ae8991b5",
    "macos.x86_64.zip": "17bfb243272f764d2b29e3748f102ea9a4115b8f2dd40d88b951415b996d158b70dd79f9df3236bab06084ae06123e5374b098a4f84e6b070904f17c9e9eb5f8",
    "linux.x86_64.zip": "3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b",
    "win64.exe.zip": "77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a",
    "export_templates.tpz": "1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307",
}
TEMPLATES = ("macos.zip", "linux_release.x86_64", "windows_release_x86_64.exe")


def editor_suffix(system, machine):
    arch = {"amd64": "x86_64", "aarch64": "arm64"}.get(machine.lower(), machine.lower())
    if system == "Darwin" and arch in ("arm64", "x86_64"):
        return f"macos.{arch}.zip"
    if system in ("Linux", "Windows") and arch == "x86_64":
        return "linux.x86_64.zip" if system == "Linux" else "win64.exe.zip"
    raise SystemExit("Install Godot 4.8 for this architecture and set GODOT to the binary.")


def download(suffix, folder):
    filename = f"Godot_v{VERSION}_{suffix}"
    archive = folder / filename
    url = f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}/{filename}"
    subprocess.run(["curl", "-fsSL", "--retry", "3", url, "-o", str(archive)], check=True)
    digest = hashlib.sha512()
    with archive.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != SHA512[suffix]:
        raise SystemExit(f"{filename} failed SHA-512 verification")
    return archive


def install_editor(folder):
    system = platform.system()
    suffix = editor_suffix(system, platform.machine())
    stem = f"Godot_v{VERSION}_{suffix[:-4]}"
    target = DEST / {"Darwin": "Godot.app", "Linux": "godot", "Windows": stem}[system]
    if target.exists():
        print("Already present, leaving in place:", target)
        return
    archive = download(suffix, folder)
    if system == "Darwin":
        subprocess.run(["ditto", "-x", "-k", str(archive), str(folder)], check=True)
        shutil.move(str(folder / "Godot.app"), str(target))
    else:
        with zipfile.ZipFile(archive) as z:
            binary = Path(z.extract(stem, folder))
            if system == "Windows":
                wrapper = z.extract(stem.replace(".exe", "_console.exe"), folder)
                shutil.move(wrapper, str(DEST / Path(wrapper).name))
            binary.chmod(0o755)
            shutil.move(str(binary), str(target))
    print("Installed", target)


def install_templates(folder):
    dest = DEST / "templates"
    if all((dest / name).is_file() for name in TEMPLATES):
        print("Already present, leaving in place:", dest)
        return
    archive = download("export_templates.tpz", folder)
    dest.mkdir(exist_ok=True)
    with zipfile.ZipFile(archive) as z:
        for name in TEMPLATES:
            source = Path(z.extract("templates/" + name, folder))
            if name.startswith("linux_"):
                source.chmod(0o755)
            source.replace(dest / name)
    print("Installed desktop release templates in", dest)


def install():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--templates", action="store_true", help="also install desktop release templates")
    args = parser.parse_args()
    DEST.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=DEST) as tmp:
        install_editor(Path(tmp))
        if args.templates:
            install_templates(Path(tmp))


if __name__ == "__main__":
    install()
