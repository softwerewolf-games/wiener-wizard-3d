import re
import unittest

import build_items
import build_perks

GAME = build_items.OUT.parents[1]


def rows(path, start, pattern):
    """What pattern finds in the constant that opens with start."""
    text = (GAME / path).read_text()
    return re.findall(pattern, re.split(r"^[}\]]", text[text.index(start):], maxsplit=1, flags=re.M)[0], re.M)


class Perks(unittest.TestCase):
    def test_everything_offered_has_a_model_and_an_icon(self):
        perks = {re.sub(r"(?<!^)(?=[A-Z])", "_", key).lower() for key in rows("combat/build.gd", "const PERKS", r'^\t"(\w+)"')}
        prizes = {name.lower().replace(" ", "_") for name in rows("progression.gd", "const PRIZES", r'^\t\["([^"]+)"')}
        for folder, names in (("perks", perks), ("prizes", prizes)):
            self.assertTrue(names)
            self.assertEqual({key.split("/")[1] for key in build_perks.ICONS if key.startswith(folder + "/")}, names)
            self.assertEqual({p.stem for p in (GAME / "ui/mobile/icons" / folder).glob("*.png")}, names)

    def test_every_model_builds(self):
        for name in build_perks.ICONS:
            _, triangles = build_items.build(name, build_perks.ICONS)
            self.assertGreater(triangles, 50, name)


if __name__ == "__main__":
    unittest.main()
