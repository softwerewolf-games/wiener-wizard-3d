"""Resolve presets into complete, portable recipes before rendering."""
import argparse
import json
from dataclasses import asdict
from pathlib import Path

import yaml

from . import flipbook, noise, pack, preview, shapes
from .noise import Mask

FAMILIES = {"noise": noise, "shape": shapes, "flipbook": flipbook}


def recipe(family: str, preset: str, seed: int = 1, size: int | None = None,
           grid: str = "4x4", bits: int = 8, rgba: bool = False,
           params: dict | None = None) -> dict:
    if size is None:
        size = 1024 if family == "flipbook" else 512
    if size not in (256, 512, 1024) or seed < 0:
        raise ValueError("use size 256, 512 or 1024 and a nonnegative seed")
    defaults = FAMILIES[family].PRESETS[preset]
    if family == "shape":
        defaults = shapes.variant(preset, seed)
    resolved = asdict(defaults)
    if unknown := set(params or {}) - resolved.keys():
        raise ValueError(f"unknown parameters: {sorted(unknown)}")
    resolved.update(params or {})
    entry = dict(family=family, preset=preset, seed=seed, size=size,
                 bits=bits, mode="rgba" if rgba else "gray", params=resolved)
    if family == "flipbook":
        entry["grid"] = grid
    return entry


def render(entry: dict) -> Mask:
    family = entry["family"]
    if family == "packed":
        return pack.rgb([render(channel) for channel in entry["channels"]])
    kwargs = entry["params"].copy()
    if family == "flipbook":
        kwargs["grid"] = entry["grid"]
    return FAMILIES[family].generate(entry["preset"], entry["size"], entry["seed"], **kwargs)


def emit(folder: Path, entry: dict) -> Path:
    prefix = f"T_{entry['family'].title()}_{entry['preset'].title()}_"
    suffix = "_" + entry["grid"] if "grid" in entry else ""
    number = 1
    if suffix:
        used = {f.stem.split("_")[3] for f in folder.glob(prefix + "*_*.png")}
        while f"{number:02d}" in used:
            number += 1
    while True:
        path = folder / f"{prefix}{number:02d}{suffix}.png"
        if not path.exists() and not path.with_suffix(".json").exists():
            break
        number += 1
    pack.save(path, render(entry), entry)
    print(path)
    return path


def generate(folder: Path, count: int = 1, seed: int = 1, **job) -> None:
    if count < 1:
        raise ValueError("count must be positive")
    for i in range(count):
        emit(folder, recipe(seed=seed + i, **job))


def read_recipe(path: Path) -> dict:
    entry = json.loads(path.with_suffix(".json").read_text(encoding="utf-8"))
    family = entry["family"]
    if family == "packed":
        if entry["preset"] != "rgb" or "grid" in entry:
            raise ValueError("invalid packed recipe")
        return entry
    # Validate input names before using them as part of an output path.
    if entry["preset"] not in FAMILIES[family].PRESETS:
        raise ValueError("unknown preset")
    if "grid" in entry and entry["grid"] not in flipbook.GRIDS:
        raise ValueError("unsupported grid")
    return entry


def main() -> None:
    parser = argparse.ArgumentParser(prog="vfxgen", description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for family, module in FAMILIES.items():
        sub = commands.add_parser(family)
        sub.add_argument("--preset", choices=module.PRESETS, required=True)
        sub.add_argument("--count", type=int, default=1)
        sub.add_argument("--size", type=int, choices=[256, 512, 1024])
        sub.add_argument("--seed", type=int, default=1)
        sub.add_argument("--rgba", action="store_true")
        sub.add_argument("--set", action="append", default=[], metavar="KEY=VALUE")
        if family == "flipbook":
            sub.add_argument("--grid", choices=flipbook.GRIDS, default="4x4")
            sub.add_argument("--stylize", type=int, metavar="STEPS")
            sub.add_argument("--threshold", type=float)
    commands.add_parser("batch").add_argument("file", type=Path)
    commands.add_parser("sheet").add_argument("folder", type=Path)
    commands.add_parser("regen").add_argument("file", type=Path)
    commands.add_parser("pack").add_argument("files", type=Path, nargs=3, metavar="MASK")
    for name, sub in commands.choices.items():
        if name != "sheet":
            sub.add_argument("--out", type=Path, default=Path("out"))
        if name in FAMILIES or name == "pack":
            sub.add_argument("--bits", type=int, default=8, choices=[8, 16])
    args = vars(parser.parse_args())
    action = args.pop("action")
    folder = args.pop("out", None)
    try:
        if action == "sheet":
            print(preview.build(args["folder"]))
        elif action == "batch":
            jobs = yaml.safe_load(args["file"].read_text(encoding="utf-8"))
            for job in jobs:
                generate(folder, **job)
        elif action == "regen":
            emit(folder, read_recipe(args["file"]))
        elif action == "pack":
            channels = [read_recipe(path) for path in args["files"]]
            if any(c["family"] == "packed" for c in channels):
                raise ValueError("channels must be individual masks")
            entry = dict(family="packed", preset="rgb", channels=channels,
                         mode="rgb", bits=args["bits"])
            emit(folder, entry)
        else:
            params = {}
            for pair in args.pop("set"):
                key, value = pair.split("=", 1)
                params[key] = yaml.safe_load(value)
            for key in ("stylize", "threshold"):
                if args.get(key) is not None:
                    params[key] = args[key]
                args.pop(key, None)
            generate(folder, family=action, params=params, **args)
    except (OSError, KeyError, TypeError, ValueError, yaml.YAMLError) as error:
        parser.error(str(error))
