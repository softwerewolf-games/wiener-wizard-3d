"""Stage a Steamworks GDExtension for the host or selected Rust targets."""
from pathlib import Path
import argparse
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
CRATE = ROOT / "steam"
DEST = ROOT / "wiener-wizard-3d/net/native"


def build(target, relay_test):
    env = os.environ.copy()
    args = ["cargo", "build", "--release", "--locked"]
    if relay_test:
        args += ["--features", "relay-test"]
    out = CRATE / "target"
    if target:
        args += ["--target", target]
        out /= target
    else:
        target = subprocess.check_output(["rustc", "--print", "host-tuple"], cwd=CRATE, text=True).strip()
    if "darwin" in target:
        lib, sdk = "libwizard_steam.dylib", "libsteam_api.dylib"
    elif "linux" in target:
        lib, sdk = "libwizard_steam.so", "libsteam_api.so"
        env["RUSTFLAGS"] = env.get("RUSTFLAGS", "") + " -C link-arg=-Wl,-rpath,$ORIGIN"
    elif "windows" in target:
        lib, sdk = "wizard_steam.dll", "steam_api64.dll"
    else:
        raise SystemExit("Unsupported platform " + target)
    out /= "release"
    subprocess.run(args, cwd=CRATE, env=env, check=True)
    runtime = max(out.glob("build/steamworks-sys-*/out/" + sdk), key=lambda p: p.stat().st_mtime)
    shutil.copyfile(runtime, DEST / sdk)
    return out / lib


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", action="append", help="Rust target triple, repeat for fat Mac builds")
    parser.add_argument("--relay-test", action="store_true", help="local test extension only, never ship")
    args = parser.parse_args()
    DEST.mkdir(parents=True, exist_ok=True)
    mac = []
    for target in args.target or [None]:
        library = build(target, args.relay_test)
        if library.suffix == ".dylib":
            mac.append(library)
        else:
            shutil.copyfile(library, DEST / library.name)
    if mac:
        lib = DEST / mac[0].name
        subprocess.run(["lipo", "-create", *mac, "-output", lib], check=True)
        subprocess.run(["install_name_tool", "-id", "@rpath/" + lib.name, lib], check=True)
        subprocess.run(["codesign", "-s", "-", "--force", lib], check=True)
    shutil.copyfile(CRATE / "wizard.gdextension.in", DEST / "wizard.gdextension")
    print("Staged Steam libraries. Run a Godot import before launching.")


if __name__ == "__main__":
    main()
