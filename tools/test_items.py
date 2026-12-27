import json
from math import cos
import struct
import unittest

import build_items


def pixels(data):
    """The parts that do not depend on the version of zlib: everything but the picture."""
    size = struct.unpack_from("<I", data, 12)[0]
    head = json.loads(data[20:20 + size])
    views = {i: v for i, v in enumerate(head["bufferViews"]) if i != head["images"][0]["bufferView"]}
    body = data[28 + size:]
    return head["accessors"], [body[v.get("byteOffset", 0):][:v["byteLength"]] for v in views.values()]


class Items(unittest.TestCase):
    def test_models_on_disk_come_from_the_script(self):
        self.assertEqual({p.stem for p in build_items.OUT.glob("*.glb")}, set(build_items.ITEMS))
        for name in build_items.ITEMS:
            made, _ = build_items.build(name)
            self.assertEqual(pixels(made), pixels((build_items.OUT / f"{name}.glb").read_bytes()), f"Run tools/build_items.py {name}")

    def test_models_stay_light_and_fill_the_view(self):
        for name in build_items.ITEMS:
            data, triangles = build_items.build(name)
            self.assertLess(triangles, 5000, name)
            spots = [a for a in pixels(data)[0] if "min" in a and a["type"] == "VEC3"]
            # Seen from a little above, a tall item looks shorter than it is.
            self.assertLessEqual(max(abs(v) for v in spots[0]["min"] + spots[0]["max"]), 1 / cos(build_items.TILT) + 0.0001, name)


if __name__ == "__main__":
    unittest.main()
