"""Bundle Godot's captured frames into one offline review page."""
import argparse
import base64
import json
from pathlib import Path


def uri(path: Path) -> str:
    encoded = base64.b64encode(path.read_bytes()).decode("ascii")
    return f"data:image/{path.suffix[1:]};base64,{encoded}"


def build(stills: Path, motion: Path, output: Path) -> None:
    items = []
    for style in range(6):
        item = {key: uri(stills / f"{style}-{i:02d}.png") for key, i in (
            ("impact", 2), ("day", 6), ("bare", 7), ("far", 8), ("stack", 9),
            ("flash", 10), ("flashBare", 11),
        )}
        item["frames"] = [uri(motion / f"{style}-{i:02d}.webp") for i in range(48)]
        items.append(item)
    page = Path(__file__).with_name("review.html").read_text(encoding="utf-8")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(page.replace("/*FRAMES*/", json.dumps(items)), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stills", type=Path)
    parser.add_argument("motion", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.stills, args.motion, args.output)
