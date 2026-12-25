from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import unittest
import zlib

import build_tiles


def pixels(path):
    data, at, packed = path.read_bytes(), 8, b""
    while at < len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        if kind == b"IDAT": packed += data[at + 8:at + 8 + size]
        at += size + 12
    return zlib.decompress(packed)


class Tiles(unittest.TestCase):
    def test_sheet_matches_its_generator(self):
        with TemporaryDirectory() as folder:
            fresh = Path(folder) / "tiles.png"
            build_tiles.png(fresh, build_tiles.build())
            self.assertEqual(pixels(fresh), pixels(build_tiles.OUT), "Run tools/build_tiles.py")

    def test_layers_follow_the_game(self):
        source = (build_tiles.OUT.parent / "tiles.gd").read_text().split("enum {")[1].split("}")[0]
        names = [line.split("#")[0] for line in source.splitlines()]
        names = [name.strip() for name in ",".join(names).split(",") if name.strip()]
        self.assertEqual(names[:len(build_tiles.NAMES)], build_tiles.NAMES)


if __name__ == "__main__":
    unittest.main()
