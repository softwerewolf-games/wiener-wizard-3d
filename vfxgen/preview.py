"""Build an offline contact sheet with embedded, canvas-safe thumbnails."""
import base64
import io
import json
from pathlib import Path

import numpy as np
from PIL import Image


def thumbnail(path: Path, recipe: dict) -> str:
    cols, rows = map(int, recipe.get("grid", "1x1").split("x"))
    with Image.open(path) as image:
        if recipe["mode"] == "rgba":
            image = image.getchannel("A")
        elif recipe["mode"] == "gray" and recipe["bits"] == 16:
            image = Image.fromarray((np.asarray(image) >> 8).astype(np.uint8))
        side = min(224, image.width // cols)
        small = image.resize((side * cols, side * rows), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        small.save(buf, format="PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def build(folder: Path) -> Path:
    items = []
    for path in sorted(folder.glob("T_*.png")):
        sidecar = path.with_suffix(".json")
        if not sidecar.exists():
            continue
        entry = json.loads(sidecar.read_text(encoding="utf-8"))
        items.append(dict(name=path.name, recipe=entry, src=thumbnail(path, entry)))
    if not items:
        raise ValueError("no generated PNG/JSON pairs found")
    template = Path(__file__).with_name("sheet.html").read_text(encoding="utf-8")
    encoded = json.dumps(items).replace("<", "\\u003c")
    result = folder / "index.html"
    result.write_text(template.replace("/*LIBRARY*/", encoded), encoding="utf-8")
    return result
