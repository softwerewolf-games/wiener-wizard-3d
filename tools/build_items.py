#!/usr/bin/env python3
"""Sculpt the items that turn above an open chest. Standard library only.

Writes wiener-wizard-3d/ui/prizes/<item>.glb, drawn by ui/prize_stage.gd. Each model is solid, with a back
and sides. A second mesh called "still" holds sparks and the like, which face the viewer and never turn.
See solid_kit.py for the shapes. Edit, rerun and reimport.

    python3 tools/build_items.py [item ...]
"""

import json
from math import atan2, cos, floor, hypot, pi, sin, sqrt, tau
from multiprocessing import Pool
import struct
import sys

from build_wizards import DOGS, Writer
from solid_kit import ball, box, cone, curve, cut, join, mesh, moved, outline, rod, slab, soft, torus, undo

OUT = DOGS.parents[1] / "ui" / "prizes"
INK = (13, 8, 20)
RED, DEEP, WHITE, CREAM = (226, 32, 34), (150, 18, 28), (255, 252, 244), (250, 236, 212)
YELLOW, GOLD, GUM, TOOTH = (255, 214, 30), (255, 186, 0), (240, 92, 98), (255, 248, 232)
BLUE, GREY, IRON = (14, 104, 222), (152, 156, 168), (64, 64, 76)
ITEMS = {}


class Item:
    def __init__(self): self.parts, self.still = [], []

    def add(self, shape, reach, paint, step=4.0, still=False):
        """reach is the lower and upper corner of a box round the shape."""
        paint = paint if callable(paint) else (lambda x, y, z, color=paint: color)
        low, high = ([v + s * step * 2 for v in corner] for corner, s in zip(reach, (-1, 1)))
        (self.still if still else self.parts).extend(mesh(shape, low, high, step, paint))


def item(make):
    ITEMS[make.__name__] = make
    return make


def bolt(m, x, y, size, turn):
    shape = outline([(px * size, py * size) for px, py in ((0.28, 1), (-0.46, -0.14), (-0.04, -0.14), (-0.30, -1), (0.50, 0.24), (0.08, 0.24), (0.58, 1))])
    m.add(moved(slab(shape, 7, 4), (x, y, 60), (0, 0, turn)), ((x - size * 1.1, y - size * 1.1, 50), (x + size * 1.1, y + size * 1.1, 70)), YELLOW, 2.5, True)


@item
def deep_reservoir():
    """Big Gulp."""
    m = Item()
    def stripes(x, y, z): return RED if (atan2(x, z) / tau * 3 - y / 118) % 1 < 0.56 else WHITE
    m.add(cone(-112, 56, 66, 80, 6), ((-84, -112, -84), (84, 66, 84)), stripes, 4.6)
    lid = join(cone(58, 90, 78, 88, 7), cone(70, 74, 90, 70, 5), blend=6)
    lid = cut(lid, cone(84, 58, 110, 62, 4))
    m.add(lid, ((-92, 56, -92), (92, 92, 92)), CREAM, 3)
    path = [(14, 70, 0, 11), (32, 140, 0, 11), (82, 158, 0, 11)]
    straw = cut(rod(path), box((92, 160, 0), (9, 24, 20), 0.5), rod([(70, 154, 0, 7), (100, 165, 0, 7)]))
    def candy(x, y, z):
        if (y - 154) ** 2 + z * z < 60 and x > 74: return DEEP
        along = (y - 70) * 1.03 if y < 140 + (x - 32) * -2.2 else 72 + (x - 32)
        return RED if along % 27 < 13.5 else WHITE
    m.add(straw, ((0, 60, -12), (96, 172, 12)), candy, 2.5)
    return m


@item
def overload():
    """Electric Pickle."""
    m, spine = Item(), []
    for i in range(9):
        k = i / 8 * 2 - 1
        spine.append((k * 46 + 12 * k * k - 6, k * 88, 0, 40 - 9 * k ** 4))
    body = rod(spine)
    warts = []
    for i in range(46):
        # Spread evenly round the body from end to end.
        k, a = (i + 0.5) / 46 * 2 - 1, i * 2.39996
        x, y = k * 46 + 12 * k * k - 6, k * 88
        r = 40 - 9 * k ** 4
        tilt = 0.5
        warts.append((x + r * cos(a) * cos(tilt), y - r * cos(a) * sin(tilt), r * sin(a)))
    def bumps(x, y, z):
        d = body(x, y, z)
        if d > 14: return d - 5
        near = min((x - a) ** 2 + (y - b) ** 2 + (z - c) ** 2 for a, b, c in warts)
        return d - 7 * max(0, 1 - near / 110) ** 2
    def skin(x, y, z):
        near = min((x - a) ** 2 + (y - b) ** 2 + (z - c) ** 2 for a, b, c in warts)
        if near < 26: return (176, 206, 62)
        return (66, 114, 14) if 64 < near < 124 else (104, 156, 22)
    m.add(bumps, ((-86, -134, -48), (100, 134, 48)), skin, 3)
    bolt(m, -84, 70, 36, 24)
    bolt(m, -104, -8, 30, 58)
    bolt(m, 92, -74, 34, -14)
    return m


@item
def vitality():
    """All Beef: a T-bone, the same on both sides."""
    m = Item()
    edge = outline(curve([(-104, -6), (-84, -62), (-30, -92), (24, -84), (70, -56), (96, -8), (112, 44), (92, 92), (40, 108), (2, 84), (-36, 62), (-82, 44)]))
    heart = outline(curve([(48, 14), (22, 42), (26, 70), (48, 66), (72, 72), (82, 46), (70, 26)]))
    lines = [curve([(-60, 40), (-34, 18), (2, 22), (30, 34)], 5, False), curve([(48, 20), (40, -14), (22, -40), (24, -74)], 5, False),
             curve([(-34, 18), (-54, -8), (-88, -18)], 5, False)]
    veins = [rod([(x, y, 0, 6.5) for x, y in line]) for line in lines]
    def cutlet(x, y, z):
        if abs(z) < 19:
            # Fat round the side, streaked like the drawing.
            return (250, 172, 160) if sin(atan2(y, x) * 9) > 0.45 else (204, 38, 50)
        d = edge(x, y)
        if d > -13 or heart(x, y) < 0 or min(v(x, y, 0) for v in veins) < 0: return (255, 212, 190)
        return (232, 72, 72) if (x + 42) ** 2 / 400 + (y + 44) ** 2 / 90 < 1 or (x - 76) ** 2 / 50 + (y - 2) ** 2 / 320 < 1 else (204, 30, 42)
    m.add(slab(edge, 27, 11), ((-108, -96, -28), (114, 110, 28)), cutlet, 4.2)
    return m


@item
def leech_fang():
    """Bite Back: a full set of teeth, shut on somebody's lunch."""
    m = Item()
    def jaw(side):
        """One arch, built level with the teeth pointing down, then swung open from the back. The lower is its mirror."""
        place, turn = (0, 34, -58), (-27, 0, 0)
        level = undo(place, turn)
        back = lambda x, y, z: level(x, y * side, z)
        def arch(x, z): return hypot(x / 92, (z - 34) / 104) if z > 34 else abs(x) / 92 if z > -6 else hypot(x / 92, (z + 6) / 26)
        def gum(x, y, z):
            ring = (arch(x, z) - 0.80) * 88
            wall = hypot(ring, (y - 14) * 0.86) - 23
            roof = hypot(max(0, arch(x, z) - 0.72) * 88, max(0, abs(y - 24) - 5)) - 6
            return soft(wall, roof, 12) * 0.3 # The arch is squeezed at the back, so this errs low.
        def flesh(x, y, z):
            x, y, z = back(x, y, z)
            return DEEP if arch(x, z) < 0.66 else GUM
        shape = lambda x, y, z: gum(*back(x, y, z))
        m.add(shape, ((-112, 8, -100), (112, 146, 112)) if side > 0 else ((-112, -146, -100), (112, -8, 112)), flesh, 4.6)
        for i in range(11):
            a = pi * (i - 5) / 11.5
            fang = i in (2, 8)
            x, z = sin(a) * 77, 34 + cos(a) * 90
            if i in (0, 10): z = 22
            wide = 13.5 if 2 < i < 8 else 12.5
            if fang: tooth = rod([(0, 2, 0, 17), (0, -26, 0, 13), (0, -58, 1, 2.5)])
            else: tooth = box((0, -8, 0), (wide, 19, 10), 7)
            local = moved(tooth, (x, -3, z), (0, a * 57.3, 0))
            world = lambda px, py, pz, local=local: local(*back(px, py, pz))
            def enamel(px, py, pz, local=undo((x, -3, z), (0, a * 57.3, 0)), wide=wide - 1.6, fang=fang):
                # An ink line between neighbors.
                return INK if not fang and abs(local(*back(px, py, pz))[0]) > wide else TOOTH
            c = moved_point((x, -16, z), place, turn)
            c = (c[0], c[1] * side, c[2])
            m.add(world, ([v - 48 for v in c], [v + 48 for v in c]), enamel, 3)
    jaw(1)
    jaw(-1)
    # The hinges.
    for x in (-73, 73): m.add(rod([(x, 34, -58, 19), (x, 0, -64, 17), (x, -34, -58, 19)]), ((x - 22, -56, -84), (x + 22, 56, -36)), GUM, 4.6)
    # Lunch.
    path = curve([(-92, -20, 46, 26), (-48, -13, 56, 31), (0, -10, 60, 32), (48, -7, 56, 31), (92, 0, 46, 26)], 5, False)
    m.add(rod(path), ((-120, -52, 12), (120, 40, 94)), (226, 92, 24), 4.4)
    for s in (-1, 1):
        x, y = 118 * s, -10 + 11 * s
        knot = join(ball((x, y, 43), (9, 9, 9)), rod([(x, y, 43, 6), (x + 17 * s, y + 13, 43, 7)]), rod([(x, y, 43, 6), (x + 18 * s, y - 11, 43, 7)]), blend=5)
        m.add(knot, ((x - 26, y - 22, 30), (x + 26, y + 24, 56)), (206, 70, 18), 2.4)
    wave = [(x, 14 + x * 0.09, 76 - x * x * 0.0014 + 7 * sin(x / 9), 7) for x in range(-78, 79, 6)]
    m.add(rod(wave), ((-88, -6, 44), (88, 36, 96)), YELLOW, 3)
    return m


def moved_point(p, at, turn):
    """Where moved() puts a point that turns about x only."""
    a = turn[0] * pi / 180
    x, y, z = p
    return x + at[0], y * cos(a) - z * sin(a) + at[1], z * cos(a) + y * sin(a) + at[2]


@item
def swift_boots():
    """On A Rail!: a roller skate, toe to the right."""
    m = Item()
    foot = rod([(-46, -14, 0, 34), (0, -14, 0, 33), (52, -22, 0, 30), (72, -26, 0, 26)], 14)
    shaft = rod([(-44, -8, 0, 33), (-40, 34, 0, 31), (-42, 62, 0, 31)], 10)
    instep = rod([(-24, 18, 0, 26), (26, -8, 0, 24)])
    body = join(foot, shaft, instep, blend=22)
    boot = lambda x, y, z: max(body(x, y, z), -44 - y, y - 62)
    def leather(x, y, z):
        if y > 60.5: return IRON
        for start in (-44, -14):
            if abs(z) > 9 and 0 < x - start - (y + 44) * 0.62 < 15 and y < 30 - (start + 44) * 0.5: return WHITE
        return BLUE
    m.add(boot, ((-84, -46, -38), (102, 64, 38)), leather, 4)
    cuff = lambda x, y, z: hypot(hypot(x + 42, z) - 31, max(0, abs(y - 52) - 9)) - 7
    m.add(cuff, ((-82, 34, -40), (-2, 70, 40)), GOLD, 3)
    strap = lambda x, y, z: hypot(hypot(x + 41, z) - 32, max(0, abs(y - 26) - 4)) - 6
    m.add(lambda x, y, z: max(strap(x, y, z), x + 30), ((-82, 14, -40), (-24, 38, 40)), GOLD, 3)
    tongue = rod([(-6, 44, 0, 14), (0, 74, 0, 17), (2, 86, 0, 15)])
    m.add(lambda x, y, z: max(tongue(x, y, z * 0.62), abs(x - (y - 60) * 0.2) - 9), ((-24, 30, -30), (22, 104, 30)), GOLD, 3)
    # Laces lie on the leather, square to the slope of the instep.
    for along in (6, 21, 36, 51):
        def lace(x, y, z, along=along):
            down, out = (x + 12) * 0.887 - (y - 41) * 0.461 - along, (x + 12) * 0.461 + (y - 41) * 0.887
            return max(hypot(body(x, y, z), down + abs(z) * 0.22) - 5, abs(z) - 25, -26 - out)
        x, y = -12 + along * 0.887, 41 - along * 0.461
        m.add(lace, ((x - 34, y - 30, -32), (x + 26, y + 26, 32)), WHITE, 2.8)
    sole = outline(curve([(-84, 0), (-76, 30), (-40, 36), (10, 31), (60, 35), (96, 22), (106, 0), (96, -22), (60, -35), (10, -31), (-40, -36), (-76, -30)]))
    plate = lambda x, y, z: slab(sole, 8, 4)(x, z, y + 50)
    m.add(plate, ((-88, -60, -38), (108, -40, 38)), GREY, 3.8)
    for x in (-50, 62):
        m.add(join(cone_at(x, -72), rod([(x, -84, -30, 7), (x, -84, 30, 7)]), blend=8), ((x - 24, -94, -40), (x + 24, -54, 40)), IRON, 3.8)
        for z in (-36, 36):
            wheel = torus((0, 0, 0), 16, 13, 1.0)
            turned = lambda px, py, pz, x=x, z=z: min(wheel(px - x, pz - z, py + 88), max(hypot(px - x, py + 88) - 15, abs(pz - z) - 9))
            def rubber(px, py, pz, x=x):
                r = hypot(px - x, py + 88)
                return IRON if r < 5 else (214, 216, 224) if r < 13 else (240, 62, 78)
            m.add(turned, ((x - 30, -118, z - 14), (x + 30, -58, z + 14)), rubber, 3.6)
    m.add(ball((104, -66, 0), (13, 14, 13)), ((90, -82, -14), (118, -50, 14)), (240, 62, 78), 2.8)
    return m


def cone_at(x, y):
    block = cone(-14, 10, 14, 20, 4)
    return lambda px, py, pz: block(px - x, py - y, pz)


# --- Output -----------------------------------------------------------------

TILT = 0.24 # As in prize_stage.gd.


def write(name):
    m, out, meshes, nodes = ITEMS[name](), Writer(), [], []
    points = [p for tri in m.parts for p, _, _ in tri]
    middle = (min(p[1] for p in points) + max(p[1] for p in points)) / 2
    # Every angle fits a view from -1 to 1, so an item never changes size as it turns.
    reach = max(max(r, abs(y - middle) * cos(TILT) + r * sin(TILT)) for r, y in ((hypot(p[0], p[2]), p[1]) for p in points))
    reach = max([reach] + [max(abs(p[0]), abs(p[1] - middle)) for tri in m.still for p, _, _ in tri])
    for label, triangles in (("turn", m.parts), ("still", m.still)):
        if not triangles: continue
        rows, index = {}, []
        for tri in triangles:
            keys = [(tuple(round(v / reach, 4) for v in (p[0], p[1] - middle, p[2])), tuple(round(v, 3) for v in n), color) for p, n, color in tri]
            if len({k[0] for k in keys}) < 3: continue
            index += [rows.setdefault(k, len(rows)) for k in keys]
        attributes = {"POSITION": out.rows([k[0] for k in rows], 5126, "VEC3", 34962), "NORMAL": out.rows([k[1] for k in rows], 5126, "VEC3", 34962),
                      "COLOR_0": out.rows([(*k[2], 255) for k in rows], 5121, "VEC4", 34962, normalized=True)}
        big = len(rows) > 65535
        meshes.append({"name": label, "primitives": [{"attributes": attributes, "indices": out.rows(index, 5125 if big else 5123, "SCALAR", 34963)}]})
        nodes.append({"name": label, "mesh": len(nodes)})
        out.bin += b"\0" * (-len(out.bin) % 4)
    text = json.dumps({"asset": {"version": "2.0", "generator": "tools/build_items.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "bufferViews": out.views, "accessors": out.accessors,
                       "buffers": [{"byteLength": len(out.bin)}]}, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path = OUT / f"{name}.glb"
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(out.bin), b"BIN\0") + out.bin)
    return f"{name}: {(len(m.parts) + len(m.still)) // 1000}k triangles, {path.stat().st_size // 1024} KiB"


def main():
    names = sys.argv[1:] or list(ITEMS)
    OUT.mkdir(exist_ok=True)
    with Pool() as pool:
        for line in pool.imap(write, names, 1): print(line)


if __name__ == "__main__":
    main()
