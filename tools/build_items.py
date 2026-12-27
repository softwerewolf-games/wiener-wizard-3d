#!/usr/bin/env python3
"""Build the items that turn above an open chest. Standard library only.

Writes wiener-wizard-3d/ui/prizes/<item>.glb, drawn by ui/prize_stage.gd. They are made with model_kit.py, the
same kit as the wizards: few facets, an ink shell, and a small hard-edged texture with the shade painted on.
A second mesh called "still" holds sparks and the like, which face the viewer and never turn.
Units are about those of a wizard. Edit, rerun and reimport.

    python3 tools/build_items.py [item ...]
"""

from math import cos, hypot, pi, sin
import json
import struct
import sys

from build_wizards import DOGS, INK, Writer, add
from model_kit import BLACK, Atlas, Model, Region, blend, darker, grid_faces, spline, turned

OUT = DOGS.parents[1] / "ui" / "prizes"
TILT = 0.24  # As in prize_stage.gd.
RED, WHITE, CREAM, MUSTARD = "#c22a24", "#f6efdf", "#ecd9b0", "#efb23a"
DILL, GUM, TOOTH, STEEL, IRON = "#5f9a2e", "#d8566a", "#f6efdf", "#8d93a5", "#3a3a4a"
ITEMS = {}


class Sheet(Atlas):
    """A smaller atlas without the wizards' body panel."""
    W, H = 256, 128

    def __init__(self):
        self.px = bytearray(self.W * self.H * 3)
        self.cells, self.x, self.y, self.row = {}, 0, 0, 0

    def region(self, w, h, color=None):
        if self.x + w > self.W: self.x, self.y, self.row = 0, self.y + self.row, 0
        assert self.y + h <= self.H - 4 and w <= self.W, "atlas is full"
        made = Region(self, self.x, self.y, w, h)
        self.x, self.row = self.x + w, max(self.row, h)
        return made.fill(color) if color else made

    def swatch(self, color):
        if color not in self.cells: self.cells[color] = Region(self, len(self.cells) * 4, self.H - 4, 4, 4).fill(color)
        return self.cells[color].uv(0.5, 0.5)


class Toy(Model):
    """These are seen smaller than a wizard, so the ink is heavier."""
    def part(self, points, st, faces, paint, line=INK, *rest, **more): super().part(points, st, faces, paint, line * 1.35, *rest, **more)


def item(make):
    ITEMS[make.__name__] = make
    return make


def kit():
    m = Toy()
    m.atlas = Sheet()
    return m, m.atlas


def wash(r, x0, x1, color, k, y0=0, y1=None):
    """Lay a hard band of shade or light over what is painted, broken up along its edges like Wyatt's."""
    for y in range(int(y0), int(r.h if y1 is None else y1)):
        for x in range(max(0, int(x0)), min(r.w, int(x1))):
            edge = min(x - x0 if x0 > 0 else 9, x1 - 1 - x if x1 < r.w else 9)
            if edge < 1 and y % 2 or 1 <= edge < 2 and (x + y) % 2 and y % 4 < 2: continue
            at = ((r.y + y) * r.atlas.W + r.x + x) * 3
            old = "#" + r.atlas.px[at:at + 3].hex()
            r.dots(x, y, x, y, lambda u, v, x=x, y=y: x <= u < x + 1 and y <= v < y + 1, blend(old, color, k))
    return r


def shade(r, x0, x1, k=0.3, **more): return wash(r, x0, x1, "#1a0a18", k, **more)
def light(r, x0, x1, k=0.3, **more): return wash(r, x0, x1, "#fff6dc", k, **more)


def loft(m, rings, paint, seg=12, **more):
    """A lathe whose rings can wander: (y, x, half length, half width), bottom to top. s = 0.5 faces the viewer."""
    rows = [(rings[0][0], rings[0][1], 0, 0), *rings, (rings[-1][0], rings[-1][1], 0, 0)]
    points, st = [], []
    for i, (y, x, long, wide) in enumerate(rows):
        for k in range(seg + 1):
            a = 2 * pi * (k % seg) / seg - pi
            points.append((x + sin(a) * long, y, cos(a) * wide))
            st.append((k / seg, (rings[-1][0] - y) / (rings[-1][0] - rings[0][0])))
    m.part(points, st, grid_faces(len(rows), seg), paint, **more)


@item
def deep_reservoir():
    """Big Gulp."""
    m, sheet = kit()
    cup = sheet.region(128, 72, WHITE)
    for i in range(-2, 4):
        x = i * 128 / 3 + 6
        cup.poly([(x, 72), (x + 24, 72), (x + 24 + 46, 0), (x + 46, 0)], RED, 2.6)
    shade(cup, 78, 128), light(cup, 34, 50, .28), shade(cup, 0, 128, .25, y0=0, y1=5)
    cup.creases(5, 7, 8, 2.2)
    m.lathe([(.27, -.66), (.31, -.63), (.41, .22)], cup, 11)
    lid = sheet.region(64, 24, CREAM)
    shade(lid, 40, 64, .22), light(lid, 16, 26, .5)
    lid.line([(0, 15), (64, 15)], 1.8, darker(CREAM, .5), smooth=1).creases(9, 3, 6, 2)
    m.lathe([(.44, .20), (.47, .23), (.47, .30), (.42, .345), (.36, .345), (.33, .31), (.05, .31)], lid, 11)
    straw = sheet.region(20, 60, WHITE)
    for i in range(6): straw.poly([(0, i * 11 + 2), (20, i * 11 - 2), (20, i * 11 + 4), (0, i * 11 + 8)], RED)
    shade(straw, 0, 6, .3), straw.fill(BLACK, 0, 59, 20, 60)
    m.tube([(.05, .28, 0, .062), (.12, .62, 0, .062), (.17, .69, 0, .066), (.42, .77, 0, .062)], straw, 6)
    return m


@item
def overload():
    """Electric Pickle, cut from the same dill as Ina Pickle's bun."""
    m, sheet = kit()
    skin = sheet.region(96, 96, DILL).blotches(6, 26, "#86bd45", 4).blotches(9, 20, "#3f7420", 3)
    light(skin, 54, 74, .32), shade(skin, 4, 38, .3)
    skin.creases(6, 13, 9, 2.4)
    spine = [(-.27, -.60, 0, .10), (-.25, -.52, 0, .19), (-.16, -.28, 0, .245), (-.03, 0, 0, .255), (.13, .28, 0, .245), (.29, .50, 0, .20), (.34, .58, 0, .11)]
    m.tube(spine, skin, 9)
    path = spline(spine, 8)
    for i in range(16):
        x, y, z, r = path[int(5 + (len(path) - 11) * i / 15)]
        a = i * 2.39996
        m.ball((x + r * .98 * cos(a) * .88, y - r * .98 * cos(a) * .47, z + r * .98 * sin(a)), .043, "#86bd45" if i % 3 else "#a9cf62", 6, 4, INK * .8)
    m.on("hat")
    for x, y, size, roll in ((-.52, .40, .20, 20), (-.62, -.10, .16, 52), (.50, -.40, .19, -16)):
        bolt = [(px * size, py * size) for px, py in ((.28, 1), (-.5, -.16), (-.06, -.16), (-.32, -1), (.52, .26), (.08, .26), (.6, 1))]
        r = sheet.region(20, 28, "#ffd428")
        r.poly([(0, 0), (9, 0), (3, 28), (0, 28)], "#fff0a0")
        m.plate(bolt, .06, r, turned(0, 0, roll, at=(x, y, .45)), INK * .9)
    return m


def slab(m, outline, half, r, split, bevel=.05, **more):
    """A thick cut of something, the same on both sides. The region has the face above the split and the side below."""
    wide, count = max(abs(v) for p in outline for v in p), len(outline)
    run, st, points, faces = [0], [], [], []
    for a, b in zip(outline, outline[1:] + outline[:1]): run.append(run[-1] + hypot(a[0] - b[0], a[1] - b[1]))
    flat = lambda x, y: ((x / wide + 1) / 2, (1 - y / wide) / 2 * split)
    for z, k in ((half, 1 - bevel / wide * 1.6), (-half, 1 - bevel / wide * 1.6)):
        base = len(points)
        points += [(0, 0, z)] + [(x * k, y * k, z) for x, y in outline]
        st += [flat(0, 0)] + [flat(x * k, y * k) for x, y in outline]
        ring = [(base, base + 1 + i, base + 1 + (i + 1) % count) for i in range(count)]
        faces += ring if z > 0 else [f[::-1] for f in ring]
    base = len(points)
    for z, k, t in ((half, 1 - bevel / wide * 1.6, 0), (half - bevel, 1, .2), (bevel - half, 1, .8), (-half, 1 - bevel / wide * 1.6, 1)):
        points += [(x * k, y * k, z) for x, y in outline + outline[:1]]
        st += [(v / run[-1], split + .02 + (1 - split - .02) * t) for v in run]
    faces += [tuple(n + base for n in f[::-1]) for f in grid_faces(4, count)]
    m.part(points, st, faces, r, **more)


@item
def vitality():
    """All Beef: a T-bone, the same on both sides."""
    m, sheet = kit()
    edge = [(-.62, -.02), (-.52, -.36), (-.20, -.55), (.14, -.52), (.42, -.34), (.58, -.05), (.67, .28), (.54, .55), (.24, .63), (0, .50), (-.22, .36), (-.48, .27)]
    size, r = 100, sheet.region(100, 124, RED)
    at = lambda x, y: ((x / .67 + 1) / 2 * size, (1 - y / .67) / 2 * size)
    fat = "#f3cfae"
    r.fill(fat, 0, 0, size, size)
    r.poly(spline([at(x * .77 + .015, y * .75 + .015) for x, y in edge], 3, True), "#b3261f", 2.6)
    # Marbling, the bone, and pen marks.
    for line in ([(-.40, .22), (-.18, .10), (.06, .12), (.24, .20)], [(.28, .10), (.24, -.10), (.13, -.26), (.15, -.44)], [(-.18, .10), (-.30, -.06), (-.50, -.10)]):
        r.line([at(x, y) for x, y in line], 5, fat, 1.5)
    r.poly(spline([at(x, y) for x, y in ((.28, .06), (.12, .24), (.15, .41), (.29, .37), (.43, .42), (.49, .26), (.42, .13))], 3, True), "#fbe6c8", 2.4)
    r.blotches(4, 12, "#d8483a", 4, box=(14, 58, 84, 88)), r.blotches(8, 5, "#8c1a1c", 3, box=(20, 30, 60, 84))
    r.creases(12, 8, 8, 2.2, box=(16, 24, 84, 84))
    # The rind runs along the bottom.
    for x in range(0, 100, 25): r.poly([(x, 100), (x + 9, 100), (x + 12, 124), (x + 3, 124)], "#e58f78")
    r.creases(3, 7, 7, 2.2, box=(4, 106, 96, 118))
    r.fill(fat, 0, 100, 100, 105).fill(fat, 0, 119, 100, 124)  # The bevels.
    shade(r, 0, 100, .2, y0=112, y1=119)
    slab(m, edge, .17, r, 100 / 124, .045)
    return m


def arch(k):
    """Along a jaw from one end, round the front, to the other. Returns (x, z) and the angle it faces."""
    a = pi * (k - .5) * 1.12
    if abs(a) <= pi / 2: return sin(a) * .40, .06 + cos(a) * .44, a
    s = 1 if a > 0 else -1
    return .40 * s, .06 - (abs(a) - pi / 2) * .9, pi / 2 * s


@item
def leech_fang():
    """Bite Back: a full set of teeth, shut on somebody's lunch."""
    m, sheet = kit()
    gum = sheet.region(64, 64, GUM).blotches(4, 12, "#ee8290", 3.5).blotches(7, 9, "#a83650", 3)
    light(gum, 40, 50, .35), shade(gum, 0, 22, .3)
    gum.creases(5, 9, 8, 2.2)
    bone = sheet.region(20, 24, TOOTH)
    shade(bone, 0, 20, .22, y0=0, y1=6), light(bone, 4, 8, .8, y0=8)
    for side in (1, -1):
        tip = turned(-24, 0, 0, about=(0, 0, -.24))
        place = lambda p: (lambda q: (q[0], q[1] * side, q[2]))(tip(add(p, (0, .20, 0))))
        rows = []
        for i in range(13):
            x, z, _ = arch(i / 12)
            rows.append((x, .07, z, .125))
        m.tube([(-.36, .07, -.28, .08), *rows, (.36, .07, -.28, .08)], gum, 7, move=place)
        # The roof of the mouth closes the back.
        roof = [(x, -z) for x, z, _ in (arch(i / 10) for i in range(11))]
        m.plate([(-.34, .26), *roof, (.34, .26)], .06, "#7c1c30", lambda p: place((p[0], .10 + p[2], -p[1])), INK * .5)
        for i in range(9):
            k = .5 + (i - 4) / 10.4
            x, z, a = arch(k)
            fang = i in (2, 6)
            shape = [(-.066, .05), (.066, .05), (.058, -.10), (.012, -.27), (-.012, -.27), (-.058, -.10)] if fang else [(-.058, .05), (.058, .05), (.060, -.09), (.040, -.125), (-.040, -.125), (-.060, -.09)]
            m.plate(shape, .085, bone, lambda p, a=a, x=x, z=z: place(add(turned(0, a * 180 / pi, 0)((p[0], p[1], p[2] + .02)), (x, 0, z))), INK * .62)
    for x in (-.37, .37): m.tube([(x, .24, -.25, .12), (x, 0, -.30, .11), (x, -.24, -.25, .12)], gum, 6)
    dog = sheet.region(72, 96, "#c4552a").blotches(5, 16, "#d9733c", 4).blotches(3, 10, "#94391c", 3)
    shade(dog, 0, 26, .3)
    dog.line([(45 + (7 if i % 2 else -5), 12 + i * 9) for i in range(9)], 6.5, MUSTARD, 2)
    dog.line([(44 + (7 if i % 2 else -5), 12 + i * 9) for i in range(9)], 1.6, "#fff0b0").creases(8, 7, 8, 2.2)
    bend = [(-.52, -.09, .28, .06), (-.47, -.085, .30, .12), (-.24, -.05, .36, .145), (0, -.03, .38, .15), (.24, -.02, .36, .145), (.47, -.005, .30, .12), (.52, 0, .28, .06)]
    m.tube(bend, dog, 8)
    for s in (-1, 1):
        x, y = .53 * s, -.045 + .045 * s
        for up in (-1, 1): m.tube([(x - .03 * s, y, .28, .03), (x + .05 * s, y + .05 * up, .27, .05), (x + .10 * s, y + .10 * up, .27, .028)], "#a8431f", 5, line=INK * .8)
    return m


@item
def swift_boots():
    """On A Rail!: a roller skate, toe to the right."""
    m, sheet = kit()
    blue = "#2f62c4"
    hide = sheet.region(128, 72, blue).blotches(5, 12, "#4579dc", 4)
    for mid, lean in ((64, 1), (128, -1), (0, -1)):  # Three stripes down each side. The toe is at three quarters.
        for i in (-1, 0):
            x = mid + (i * 14 - 12) * lean
            hide.poly([(x, 72), (x + 8 * lean, 72), (x + 36 * lean, 22), (x + 28 * lean, 22)], WHITE, 2)
    shade(hide, 14, 40, .28), light(hide, 88, 100, .3), hide.creases(4, 9, 9, 2.4)
    loft(m, [(-.24, .10, .46, .20), (-.16, .10, .50, .225), (-.04, .08, .47, .22), (.06, -.03, .34, .205), (.16, -.14, .235, .195), (.44, -.18, .215, .20)], hide, 12)
    gold = sheet.region(64, 24, MUSTARD)
    shade(gold, 40, 64, .24), light(gold, 18, 30, .4)
    gold.line([(0, 12), (64, 12)], 1.8, BLACK, smooth=1).creases(6, 4, 7, 2.2)
    at = turned(at=(-.18, 0, 0))
    m.lathe([(.22, .22, .30), (.265, .255, .32), (.265, .255, .40), (.28, .27, .42), (.275, .265, .51), (.22, .21, .54), (.19, .18, .50), (.03, .03, .49)], gold, 11, move=at)
    m.lathe([(.18, .17, .505), (.02, .02, .512)], "#1d1626", 11, line=0, move=at)
    tongue = sheet.region(24, 32, MUSTARD).creases(2, 3, 6, 2)
    light(tongue, 6, 12, .4)
    m.plate([(-.11, .12), (.11, .12), (.14, .58), (.08, .69), (-.08, .69), (-.14, .58)], .07, tongue, lambda p: (.045 + p[2] + (p[1] - .3) * .16, p[1], p[0]))
    for x, y, w in ((.12, .165, .13), (.21, .115, .14), (.30, .065, .145)):
        m.tube([(x - .06, y - .07, -w - .03, .024), (x + .015, y + .005, -.07, .030), (x + .015, y + .005, .07, .030), (x - .06, y - .07, w + .03, .024)], WHITE, 5, line=INK * .7)
    sole = [(-.40, .0), (-.34, .17), (0, .19), (.36, .19), (.58, .10), (.63, 0), (.58, -.10), (.36, -.19), (0, -.19), (-.34, -.17)]
    metal = sheet.region(48, 16, STEEL).creases(3, 4, 6, 2)
    light(metal, 8, 16, .4)
    m.plate(sole, .075, metal, lambda p: (p[0], -.315 + p[2], p[1]))
    tire = sheet.region(40, 40, "#c93648").blotches(2, 9, "#e05a66", 3, box=(2, 14, 38, 26))
    for top in (0, 1):  # Hub, plate and tread, the same on both sides.
        y = lambda v: 40 - v if top else v
        tire.fill(IRON, 0, min(y(0), y(4)), 40, max(y(0), y(4))).fill("#cfd2dc", 0, min(y(4), y(9)), 40, max(y(4), y(9))).fill(BLACK, 0, min(y(9), y(11)), 40, max(y(9), y(11)))
    for i in range(0, 40, 8): tire.line([(i, 15), (i + 3, 25)], 2, BLACK, smooth=1)
    for x in (-.23, .40):
        m.box((x, -.37, 0), (.18, .10, .20), IRON)
        m.tube([(x, -.47, -.26, .035), (x, -.47, .26, .035)], IRON, 5)
        for z in (-.20, .20):
            m.lathe([(.05, -.075), (.115, -.075), (.155, -.045), (.155, .045), (.115, .075), (.05, .075)], tire, 10, move=turned(90, 0, 0, at=(x, -.47, z)))
    m.ball((.62, -.40, 0), (.075, .085, .08), "#c93648", 7, 5)
    return m


# --- Output -----------------------------------------------------------------

def write(name):
    m, out, meshes, nodes = ITEMS[name](), Writer(), [], []
    turn, still = m.layers["body"], m.layers["hat"]
    middle = (min(p[1] for p in turn.pos) + max(p[1] for p in turn.pos)) / 2
    # Every angle fits a view from -1 to 1, so an item never changes size as it turns.
    reach = max(max(r, abs(y - middle) * cos(TILT) + r * sin(TILT)) for r, y in ((hypot(p[0], p[2]), p[1]) for p in turn.pos))
    reach = max([reach] + [max(abs(p[0]), abs(p[1] - middle)) for p in still.pos])
    for label, mesh in (("turn", turn), ("still", still)):
        if not mesh.index: continue
        rows = [(p[0] / reach, (p[1] - middle) / reach, p[2] / reach) for p in mesh.pos]
        attributes = {"POSITION": out.rows(rows, 5126, "VEC3", 34962), "NORMAL": out.rows(mesh.normal, 5126, "VEC3", 34962),
                      "TEXCOORD_0": out.rows(mesh.uv, 5126, "VEC2", 34962), "COLOR_0": out.rows(mesh.color, 5121, "VEC4", 34962, normalized=True)}
        meshes.append({"name": label, "primitives": [{"attributes": attributes, "indices": out.rows(mesh.index, 5123, "SCALAR", 34963), "material": 0}]})
        nodes.append({"name": label, "mesh": len(nodes)})
    image = out.view(m.atlas.png())
    out.bin += b"\0" * (-len(out.bin) % 4)
    text = json.dumps({"asset": {"version": "2.0", "generator": "tools/build_items.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                       "nodes": nodes, "meshes": meshes, "bufferViews": out.views, "accessors": out.accessors,
                       "materials": [{"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1}}],
                       "textures": [{"sampler": 0, "source": 0}], "samplers": [{"magFilter": 9728, "minFilter": 9728, "wrapS": 33071, "wrapT": 33071}],
                       "images": [{"name": name, "mimeType": "image/png", "bufferView": image}],
                       "buffers": [{"byteLength": len(out.bin)}]}, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path = OUT / f"{name}.glb"
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(out.bin), b"BIN\0") + out.bin)
    print(f"{name}: {(len(turn.index) + len(still.index)) // 3} triangles, {path.stat().st_size // 1024} KiB")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[1:] or ITEMS: write(name)
