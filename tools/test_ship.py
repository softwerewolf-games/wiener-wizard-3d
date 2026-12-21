import tempfile
import unittest
import zipfile
from pathlib import Path

import ship


class ShippingTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.dest = self.folder / "ww-builds"
        for name in ship.FILES:
            (self.folder / name).write_bytes(b"MZ-test")

    def test_republish(self):
        (self.folder / "private.txt").write_text("ignore")
        ship.publish(self.folder, self.dest, ship.package(self.folder, "old"))
        (self.dest / "notes").write_text("keep")
        (self.folder / ship.GAME).write_bytes(b"MZ-new")
        ship.publish(self.folder, self.dest, ship.package(self.folder, "new"))
        self.assertEqual((self.dest / "notes").read_text(), "keep")
        self.assertIn("Revision new", (self.dest / ship.MARKER).read_text())
        self.assertFalse((self.dest / "private.txt").exists())
        with zipfile.ZipFile(self.dest / ship.ZIP) as z:
            self.assertEqual(set(z.namelist()), set(ship.FILES))
            self.assertEqual(z.read(ship.GAME), b"MZ-new")

    def test_missing_library(self):
        (self.folder / "wizard_steam.dll").unlink()
        with self.assertRaises(FileNotFoundError):
            ship.package(self.folder, "bad")

    def test_bad_copy_keeps_previous_file_and_marker(self):
        ship.publish(self.folder, self.dest, ship.package(self.folder, "old"))
        hashes = ship.package(self.folder, "bad")
        (self.folder / ship.GAME).write_bytes(b"damaged")
        hashes[ship.GAME] = "invalid"
        with self.assertRaises(ValueError):
            ship.publish(self.folder, self.dest, hashes)
        self.assertEqual((self.dest / ship.GAME).read_bytes(), b"MZ-test")
        self.assertIn("Revision old", (self.dest / ship.MARKER).read_text())
        self.assertFalse(list(self.dest.glob(".ww-*")))
