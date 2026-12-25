"""Run with pytest or the standard-library unittest runner."""
import json
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest.mock import patch

import numpy as np
import yaml
from PIL import Image

from vfxgen import cli, flipbook, game, noise, pack, preview, shapes


class TestMasks(unittest.TestCase):
    def test_runtime_atlas(self) -> None:
        with Image.open(game.TARGET) as im:
            self.assertEqual((im.mode, im.size), ("L", (2048, 1280)))
            pixels = np.array(im)
        np.testing.assert_array_equal(pixels, np.asarray(game.atlas()))
        frames = pixels[512:].reshape(6, 128, 16, 128).transpose(0, 2, 1, 3)
        frames = frames.reshape(-1, 128, 128)
        self.assertFalse(frames[:, [0, -1], :].any())
        self.assertFalse(frames[:, :, [0, -1]].any())
        self.assertFalse(frames[89:].any())
        # Sprites read averaged mips down to 16 texels a tile. Frames must fade
        # out at their edges there too, or neighbours show as a hard border.
        coarse = frames[:89].reshape(89, 16, 8, 16, 8).mean(axis=(2, 4)) / 255
        rim = max(coarse[:, [0, -1], :].max(), coarse[:, :, [0, -1]].max())
        self.assertLess(rim, 0.5)

    def test_spell_bakes_match_recipes(self) -> None:
        root = Path(__file__).resolve().parents[1]
        jobs = yaml.safe_load((root / "presets/spells.yaml").read_text())
        masks = root / "vfxlab/masks"
        self.assertEqual(len(jobs), len(list(masks.glob("*.png"))))
        for job in jobs:
            with self.subTest(preset=job["preset"]):
                entry = cli.recipe(**job)
                stem = f"T_{entry['family'].title()}_{entry['preset'].title()}_01"
                if "grid" in entry:
                    stem += "_" + entry["grid"]
                path = masks / (stem + ".png")
                self.assertEqual(entry, cli.read_recipe(path))
                with Image.open(path) as im:
                    self.assertEqual(im.mode, "L")
                    actual = np.array(im)
                expected = np.rint(cli.render(entry) * 255)
                np.testing.assert_allclose(actual, expected, atol=1)
                self.assertEqual(int(actual.max()), 255)
                if job["family"] == "flipbook":
                    self.assertEqual(actual.shape[0], actual.shape[1])
                    n = int(entry["grid"][0])
                    tiles = actual.reshape(n, actual.shape[0] // n, n, -1)
                    self.assertFalse(tiles[:, [0, -1], :, :].any())
                    self.assertFalse(tiles[:, :, :, [0, -1]].any())

    def test_every_noise_tiles(self) -> None:
        for preset in noise.PRESETS:
            for size in (256, 512, 1024):
                with self.subTest(preset=preset, size=size):
                    field = noise.generate(preset, size, 17)
                    self.assertEqual(field.shape, (size, size))
                    np.testing.assert_array_equal(field[0], field[-1])
                    np.testing.assert_array_equal(field[:, 0], field[:, -1])
                    self.assertEqual(field.min(), 0)
                    self.assertEqual(field.max(), 1)

    def test_continuous_period(self) -> None:
        x, y = noise.uv(80)
        p = noise.Noise(lacunarity=1.7)
        a = noise.fbm(x, y, 9, p)
        b = noise.fbm(x + 1, y - 1, 9, p)
        np.testing.assert_allclose(a, b, atol=2e-6)

    def test_determinism_and_range(self) -> None:
        for family, module in cli.FAMILIES.items():
            for preset in module.PRESETS:
                with self.subTest(family=family, preset=preset):
                    entry = cli.recipe(family, preset, seed=8, size=256)
                    mask = cli.render(entry)
                    np.testing.assert_array_equal(mask, cli.render(json.loads(json.dumps(entry))))
                    self.assertEqual(mask.dtype, np.float32)
                    self.assertEqual(mask.min(), 0)
                    self.assertEqual(mask.max(), 1)

    def test_shape_edges(self) -> None:
        for preset in shapes.PRESETS:
            with self.subTest(preset=preset):
                a = shapes.generate(preset, 256, 1)
                self.assertFalse(a[[0, 1, 2, -1, -2, -3], :].any())
                self.assertFalse(a[:, [0, 1, 2, -1, -2, -3]].any())
                self.assertTrue(np.any((a > 0.05) & (a < 0.95)))
        outline = shapes.generate("circle", 256, 2, outline=True, breakup=0.1)
        self.assertEqual(outline[128, 128], 0)
        self.assertEqual(outline.max(), 1)

    def test_grid_order_and_geometry(self) -> None:
        for grid in flipbook.GRIDS:
            cols, rows = map(int, grid.split("x"))
            frames = [np.full((5, 5), i) for i in range(cols * rows)]
            atlas = pack.atlas(frames, cols, rows)
            expected = np.arange(len(frames)).reshape(rows, cols)
            np.testing.assert_array_equal(atlas[::5, ::5], expected)
            a = flipbook.generate("burst", 256, 7, grid=grid)
            self.assertEqual(a.shape, (rows * (256 // rows), cols * (256 // rows)))
        with self.assertRaises(ValueError):
            pack.atlas(frames[:-1], cols, rows)

    def test_flame_wrap_is_one_normal_step(self) -> None:
        p = flipbook.Flame()
        np.testing.assert_array_equal(
            flipbook.flame_frame(96, 1, 0, p), flipbook.flame_frame(96, 1, 1, p)
        )
        for grid in flipbook.GRIDS:
            cols, rows = map(int, grid.split("x"))
            frames = np.stack(flipbook.flame(96, cols * rows, 1, p))
            delta = np.abs(frames - np.roll(frames, 1, axis=0)).mean(axis=(1, 2))
            self.assertGreater(delta[0], 0.5 * np.median(delta[1:]))
            self.assertLess(delta[0], 1.5 * np.median(delta[1:]))

    def test_cel_levels(self) -> None:
        for name in flipbook.PRESETS:
            a = flipbook.generate(name, 256, 2, grid="3x3", stylize=5, threshold=0.15)
            self.assertTrue(np.isin(a, np.linspace(0, 1, 5)).all())
            self.assertGreater(len(np.unique(a)), 2)

    def test_formats_and_channel_precision(self) -> None:
        a = np.linspace(0, 1, 1024, dtype=np.float32).reshape(32, 32)
        b = pack.rgb([a, 1 - a, a.T])
        with tempfile.TemporaryDirectory() as folder:
            for bits in (8, 16):
                for mode in ("gray", "rgba", "rgb"):
                    path = Path(folder) / f"{mode}{bits}.png"
                    source = b if mode == "rgb" else a
                    pack.save(path, source, dict(bits=bits, mode=mode))
                    data = path.read_bytes()
                    self.assertEqual(data[24], bits)
                    with Image.open(path) as im:
                        samples = np.array(im)
                    if bits == 16 and mode != "gray":
                        # Pillow decodes multi-channel images as 8-bit.
                        length = int.from_bytes(data[33:37], "big")
                        raw = zlib.decompress(data[41:41 + length])
                        rows = np.frombuffer(raw, np.uint8).reshape(32, -1)
                        samples = rows[:, 1:].view(">u2").reshape(32, 32, -1)
                    if mode == "rgba":
                        self.assertTrue(np.all(samples[..., :3] == (2**bits - 1)))
                        samples = samples[..., 3]
                    np.testing.assert_array_equal(samples, np.rint(source * (2**bits - 1)))

    def test_cli_batch_pack_replay_sheet(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            batch = root / "jobs.yaml"
            batch.write_text("- {family: shape, preset: star, count: 3, size: 256}\n")
            with patch("sys.argv", ["vfxgen", "batch", str(batch), "--out", folder]):
                cli.main()
            sources = sorted(root.glob("*.png"))
            self.assertEqual([cli.read_recipe(p)["seed"] for p in sources], [1, 2, 3])
            with patch("sys.argv", ["vfxgen", "pack", *map(str, sources), "--out", folder]):
                cli.main()
            packed = next(root.glob("T_Packed*.png"))
            page = preview.build(root).read_text(encoding="utf-8")
            self.assertEqual(page.count("data:image/png;base64,"), 4)
            for source in sources:
                source.unlink()
                source.with_suffix(".json").unlink()
            replay = cli.emit(root, cli.read_recipe(packed))
            self.assertNotEqual(packed, replay)
            self.assertEqual(packed.read_bytes(), replay.read_bytes())
