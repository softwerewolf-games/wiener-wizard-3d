"""Pack Spell Stage's approved masks into the runtime's single linear atlas."""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
TILES = (
    "Shape_Splat", "Shape_Crown", "Shape_Drop", "Shape_Bubble",
    "Shape_Shard", "Shape_Ribbon", "Shape_Spark", "Shape_Star",
    "Shape_Starburst", "Shape_Glow", "Shape_Flare", "Noise_Cracks",
    "Noise_Caustics", "Noise_Wispy", "Noise_Smoke",
)
CLIPS = ("Burst", "Detonation", "Lightning", "Smoke", "Flame")
TARGET = ROOT / "wiener-wizard-3d/combat/fx/spells.png"


def atlas() -> Image.Image:
    folder = ROOT / "vfxlab/masks"
    sheet = Image.new("L", (2048, 1280))
    # First 16 slots are 256 px. Slot 15 is a tapered 126-degree sweep.
    for i, name in enumerate(TILES):
        with Image.open(folder / f"T_{name}_01.png") as im:
            tile = im.resize((256, 256), Image.Resampling.LANCZOS)
            sheet.paste(tile, (i % 8 * 256, i // 8 * 256))
    y, x = np.mgrid[-1:1:768j, -1:1:768j]
    d = np.hypot(x, y)
    a = np.arctan2(x, -y) / 1.10
    width = 0.21 * np.maximum(0, 1 - a**2)
    energy = np.clip(1 - (0.94 - d) / np.maximum(width, 0.001), 0, 1)
    arc = np.where((d < 0.94) & (d > 0.94 - width), 0.28 + 0.72 * energy, 0)
    swipe = Image.fromarray(np.rint(arc * 255).astype(np.uint8))
    sheet.paste(swipe.resize((256, 256), Image.Resampling.LANCZOS), (1792, 256))
    # Individual frames get their own filter footprint and a clear gutter.
    slot = 0
    for name in CLIPS:
        grid = 5 if name == "Flame" else 4
        with Image.open(folder / f"T_Flipbook_{name}_01_{grid}x{grid}.png") as im:
            side = im.width // grid
            for frame in range(grid * grid):
                u, v = frame % grid * side, frame // grid * side
                cell = im.crop((u, v, u + side, v + side))
                tile = cell.resize((126, 126), Image.Resampling.LANCZOS)
                sheet.paste(tile, (slot % 16 * 128 + 1, 513 + slot // 16 * 128))
                slot += 1
    return sheet


if __name__ == "__main__":
    atlas().save(TARGET)
    print(TARGET)
