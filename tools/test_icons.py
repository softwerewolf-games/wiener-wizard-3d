from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import unittest

import build_icons
import icon_trace


class Icons(unittest.TestCase):
    def test_every_picture_has_a_mesh_and_the_size_the_game_expects(self):
        drawn = {str(p.relative_to(build_icons.ROOT / "icons").with_suffix("")) for p in (build_icons.ROOT / "icons").rglob("*.png")}
        drawn = {name for name in drawn if not name.startswith("badges/")}  # Badges are still drawings.
        made = {name for name in build_icons.ICONS if not name.startswith("characters/")}
        self.assertEqual(drawn, made)
        for name in build_icons.ICONS:
            data = build_icons.path(name).read_bytes()
            self.assertEqual(struct.unpack(">II", data[16:24]), (build_icons.side(name),) * 2, name)
        self.assertLessEqual(set(build_icons.STAGED), set(build_icons.ICONS))

    def test_pictures_match_their_meshes(self):
        # One traced, one from a game model and one sculpted. build_icons.py --check covers all of them.
        with TemporaryDirectory() as folder:
            for name in ("items/overload", "spells/gristle_tank", "spells/backsplash"):
                fresh = Path(folder) / "icon.png"
                fresh.write_bytes(build_icons.build(name)[1])
                self.assertEqual(icon_trace.load(fresh), icon_trace.load(build_icons.path(name)), f"Run tools/build_icons.py {name}")

    def test_mirrored_parts_still_face_the_viewer(self):
        half = build_icons.shape(([(0, 0), (90, 0), (90, 60), (0, 60)], (200, 0, 0), 0, 20))
        plain, mirrored = (build_icons.Art().put(half, (0, 0, 0), 100, 0, flip) for flip in (False, True))
        left, right = build_icons.render(plain, 32), build_icons.render(mirrored, 32)
        cover = lambda rows: sum(v > 0 for row in rows for v in row[3::4])
        self.assertAlmostEqual(cover(left), cover(right), delta=12)


if __name__ == "__main__":
    unittest.main()
