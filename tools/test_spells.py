import re
import unittest

import build_items
import build_spells


class Spells(unittest.TestCase):
    def test_every_spell_has_a_model_and_an_icon(self):
        game = build_items.OUT.parents[1]
        ids = re.findall(r'^\t\{"id":"(\w+)"', (game / "combat" / "spellbook.gd").read_text(), re.M)
        self.assertEqual(set(build_spells.SPELLS), set(ids))
        icons = game / "ui" / "mobile" / "icons" / "spells"
        self.assertEqual({p.stem for p in icons.glob("*.png")}, set(ids))

    def test_every_model_builds(self):
        for name in build_spells.SPELLS:
            _, triangles = build_items.build(name, build_spells.SPELLS)
            self.assertGreater(triangles, 100, name)


if __name__ == "__main__":
    unittest.main()
