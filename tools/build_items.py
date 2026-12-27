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

from build_wizards import DOGS, INK, Writer, add, cross, mul, unit
from model_kit import BLACK, Atlas, Model, Region, blend, darker, grid_faces, lighter, spline, turned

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
    bolt(m, -.52, .40, .20, 20), bolt(m, -.62, -.10, .16, 52), bolt(m, .50, -.40, .19, -16)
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


# --- Shared pieces ----------------------------------------------------------

def paired(outer, inner): return lambda p: outer(inner(p))


def scaled(k, at=(0, 0, 0)): return lambda p: tuple(v * k + a for v, a in zip(p, at))


def bolt(m, x, y, size, roll, z=.45):
    points = [(px * size, py * size) for px, py in ((.28, 1), (-.5, -.16), (-.06, -.16), (-.32, -1), (.52, .26), (.08, .26), (.6, 1))]
    r = m.atlas.region(20, 28, "#ffd428")
    r.poly([(0, 0), (9, 0), (3, 28), (0, 28)], "#fff0a0")
    m.on("hat").plate(points, .06, r, turned(0, 0, roll, at=(x, y, z)), INK * .9)
    m.on("body")


def star(m, x, y, size, color="#fff8e8", points=4, inner=.3, roll=0, z=.45):
    """A glint with four points, or a prize star with five."""
    shape = [(sin(pi * i / points) * size * (inner if i % 2 else 1), cos(pi * i / points) * size * (inner if i % 2 else 1)) for i in range(points * 2)]
    m.on("hat").plate(shape, .05, color, turned(0, 0, roll, at=(x, y, z)), INK * .8)
    m.on("body")


def link(m, path, color, size=(72, 80), seg=8, knots=True, smooth=1, move=None, paint=None):
    """A sausage along (x, y, z, radius), pinched at both ends."""
    r = m.atlas.region(*size, color).blotches(5, 14, lighter(color, .16), 4).blotches(3, 9, darker(color, .3), 3)
    light(r, size[0] * .66, size[0] * .78, .32), shade(r, 0, size[0] * .32, .3)
    r.creases(8, 8, 8, 2.2)
    if paint: paint(r)
    path = spline(path, smooth)
    ends = []
    for a, b in ((path[0], path[1]), (path[-1], path[-2])):
        ends.append((a, unit(tuple(p - q for p, q in zip(a[:3], b[:3])))))
    m.tube([(*add(ends[0][0][:3], mul(ends[0][1], .05)), ends[0][0][3] * .55), *path, (*add(ends[1][0][:3], mul(ends[1][1], .05)), ends[1][0][3] * .55)], r, seg, move=move)
    if not knots: return
    for (x, y, z, rad), way in ends:
        side = unit(cross(way, (0, 0, 1)))
        for up in (-1, 1):
            at = lambda out, off: (*(p + w * out + s * off * up for p, w, s in zip((x, y, z), way, side)),)
            m.tube([(*at(.04, 0), rad * .28), (*at(.12, .05), rad * .42), (*at(.18, .11), rad * .22)], darker(color, .25), 5, line=INK * .8, move=move)


def squirt(m, sheet, color, move, tip=None, label=None):
    """A squeeze bottle standing on the origin, nozzle up."""
    r = sheet.region(64, 44, color)
    light(r, 22, 28, .5), shade(r, 40, 64, .28)
    r.creases(7, 4, 7, 2)
    if label: label(r)
    m.lathe([(.20, -.36), (.24, -.33), (.24, .10), (.21, .17), (.16, .19)], r, 10, move=move)
    cap = sheet.region(32, 16, tip or color)
    for i in range(2, 32, 5): cap.line([(i, 0), (i, 16)], 1.6, darker(tip or color, .45), smooth=1)
    m.lathe([(.165, .17), (.175, .19), (.16, .29), (.11, .31)], cap, 10, move=move)
    m.lathe([(.09, .30), (.035, .52)], tip or color, 8, move=move)


def block(m, size, r, tiles, taper=1.0, move=None, **more):
    """A box. The region holds three tiles side by side: front and back, left and right, top and bottom."""
    w, h, d = (v / 2 for v in size)
    bounds = [(sum(tiles[:i]), sum(tiles[:i + 1])) for i in range(3)]
    spots = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    points, st, faces = [], [], []
    at = lambda x, y, z: (x * w * (taper if y > 0 else 1), y * h, z * d * (taper if y > 0 else 1))
    for tile, place in ((0, lambda u, v: at(u, v, 1)), (0, lambda u, v: at(-u, v, -1)), (1, lambda u, v: at(1, v, -u)), (1, lambda u, v: at(-1, v, u)),
                        (2, lambda u, v: at(u, 1, -v)), (2, lambda u, v: at(u, -1, v))):
        base, (a, b) = len(points), bounds[tile]
        points += [place(u, v) for u, v in spots]
        st += [((a + .5 + (u + 1) / 2 * (b - a - 1)) / r.w, (1 - v) / 2) for u, v in spots]
        faces += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
    m.part(points, st, faces, r, move=move, **more)


def ticket(m, place, size=.2):
    """An admission ticket with bitten corners."""
    w, h, n = size, size * .56, size * .16
    r = m.atlas.region(36, 22, "#f2bd35")
    r.line([(5, 4), (31, 4), (31, 18), (5, 18), (5, 4)], 1.6, "#a8650f", smooth=1)
    r.poly([(18 + sin(pi * i / 5) * (2.4 if i % 2 else 6), 11 - cos(pi * i / 5) * (2.4 if i % 2 else 6)) for i in range(10)], "#a8650f")
    m.plate([(-w, -h + n), (-w + n, -h), (w - n, -h), (w, -h + n), (w - n * .7, 0), (w, h - n), (w - n, h), (-w + n, h), (-w, h - n), (-w + n * .7, 0)],
            .035, r, place, INK * .7)


def bun(m, sheet, color="#c98a3c", long=.52, move=None):
    """An open bun lying along x, with a side in front and one behind."""
    r = sheet.region(64, 48, color).blotches(4, 12, lighter(color, .22), 4)
    r.creases(11, 9, 8, 2.2)
    light(r, 44, 52, .35), shade(r, 0, 18, .3)
    for s in (-1, 1):
        m.tube([(-long, -.10, .15 * s, .10), (-long * .82, -.10, .17 * s, .19), (0, -.11, .18 * s, .215), (long * .82, -.10, .17 * s, .19), (long, -.10, .15 * s, .10)], r, 8, move=move)


def drip(m, path, paint, **more):
    """Something thick running down, with a round end."""
    x, y, z, size = path[-1]
    m.tube([*path, (x, y - size * .75, z, size * .85), (x, y - size * 1.2, z, size * .4)], paint, 6, **more)


def wisp(m, x, y, size, color, z=.1):
    """A curl of steam, or worse."""
    m.on("hat").tube([(x, y, z, .025), (x - .09 * size, y + .11 * size, z, .045 * size), (x + .07 * size, y + .24 * size, z, .055 * size),
                      (x - .02 * size, y + .38 * size, z, .045 * size), (x + .10 * size, y + .44 * size, z, .02)], color, 6, 3, INK * .9)
    m.on("body")


# --- The rest of the shelf --------------------------------------------------

@item
def kindling():
    """Lighter Fluid."""
    m, sheet = kit()
    lean = turned(0, 0, -14)
    r = sheet.region(112, 64, "#cf2a22").creases(4, 9, 8, 2.2)
    light(r, 6, 13, .45), shade(r, 48, 80, .38), light(r, 48, 112, .15, y0=0, y1=3)
    block(m, (.56, .80, .30), r, (48, 32, 32), move=paired(lean, turned(at=(0, -.18, 0))))
    rim = sheet.region(40, 8, STEEL)
    light(rim, 6, 14, .5), shade(rim, 28, 40, .3)
    for y in (-.56, .22): block(m, (.62, .07, .36), rim, (20, 10, 10), move=paired(lean, turned(at=(0, y, 0))))
    neck = sheet.region(40, 24, STEEL)
    light(neck, 14, 20, .5), shade(neck, 26, 40, .3)
    for y in (6, 13): neck.line([(0, y), (40, y)], 1.8, BLACK, smooth=1)
    m.lathe([(.17, .25), (.17, .31), (.13, .32), (.13, .38), (.09, .39), (.09, .44)], neck, 9, move=lean)
    pipe = sheet.region(20, 32, STEEL).fill(BLACK, 0, 31, 20, 32)
    light(pipe, 12, 16, .5)
    m.tube([(0, .40, 0, .06), (.02, .54, 0, .06), (.12, .63, 0, .06), (.32, .66, 0, .06), (.44, .59, 0, .07)], pipe, 6, move=lean)
    m.lathe([(.01, .26), (.05, .15), (.075, .07), (.05, .0), (.02, -.02)], "#eaa85c", 7, move=turned(at=(.62, .06, 0)))
    return m


@item
def ember_residue():
    """Greasy Chili."""
    m, sheet = kit()
    r = sheet.region(128, 48, CREAM)
    for i in range(0, 128, 16): r.fill(darker(CREAM, .16), i, 0, i + 7, 48)
    r.line([(0, 9), (128, 9)], 2, BLACK, smooth=1).creases(4, 7, 8, 2.2)
    light(r, 40, 52, .5), shade(r, 84, 128, .26)
    m.lathe([(.34, -.46), (.38, -.43), (.53, .06), (.60, .08), (.60, .16), (.54, .18)], r, 12)
    stew = sheet.region(96, 48, "#7a2d12").blotches(3, 16, "#96401a", 5).blotches(8, 12, "#5a1d0c", 4).blotches(5, 9, "#e9b04a", 4.5)
    stew.creases(6, 8, 8, 2.2)
    m.lathe([(.53, .14), (.49, .23), (.32, .31), (.12, .38)], stew, 11, wobble=lambda a, y: 1 + .05 * sin(5 * a + 9 * y))
    for x, y, z, roll in ((-.28, .28, .18, 30), (.16, .30, .26, -20), (.26, .30, -.14, 50), (-.10, .34, -.24, 10), (-.36, .25, -.10, 80)):
        m.ball((x, y, z), (.10, .055, .065), "#4e160b", 7, 5, INK * .8, turn=(0, roll, 0))
    for a, low, wide in ((.55, -.20, .062), (.95, -.02, .05), (3.6, -.12, .058)):
        c, s = sin(a), cos(a)
        drip(m, [(c * .46, .22, s * .46, wide), (c * .60, .20, s * .60, wide), (c * .63, .08, s * .63, wide * .9), (c * .60, low, s * .60, wide * 1.15)], stew)
    return m


@item
def conductor():
    """Tin Foil."""
    m, sheet = kit()
    lean = turned(0, 0, 14, at=(-.04, .18, 0))
    foil = sheet.region(64, 64, "#a9b0c2")
    light(foil, 34, 42, .75), light(foil, 6, 11, .5), shade(foil, 48, 64, .34), shade(foil, 14, 26, .2)
    foil.creases(5, 9, 10, 2)
    lay = paired(lean, turned(0, 0, 90))
    m.lathe([(.19, -.56), (.21, -.55), (.21, .55), (.19, .56)], foil, 10, move=lay)
    for y, s in ((-.57, -1), (.57, 1)): m.lathe([(.12, y - .02), (.12, y + .02)], "#8a5a2c", 8, line=INK * .7, move=lay), m.lathe([(.07, y - .03), (.07, y + .03)], BLACK, 7, line=0, move=lay)
    sheet_ = sheet.region(72, 56, "#bcc3d2").creases(3, 15, 14, 2)
    for x in range(0, 72, 18): shade(sheet_, x, x + 7, .22), light(sheet_, x + 9, x + 13, .7)
    jag = lambda x: -.62 + .16 * abs(sin(x * 7.3)) + .06 * sin(x * 23)
    m.drape(-.46, .50, .02, jag, .035, sheet_, lambda p: lean((p[0], p[1], .20 + p[2] + .055 * sin(8 * p[0] + 5 * p[1]) * min(1, -p[1] * 3 + .1))), 10, 5)
    bolt(m, .60, -.16, .20, -12), bolt(m, .40, -.62, .13, 60), bolt(m, -.62, -.34, .14, 30)
    return m


def pickled(sheet):
    """Cabbage pressed against the inside of a jar."""
    r = sheet.region(96, 60, "#5fa34a")
    for i in range(6):
        x = i * 16 + 8
        r.oval(x, 36 + 5 * (i % 2), 9.5, 17, "#a9cf4a", 1.8, 12 * (-1) ** i)
        r.line([(x, 50), (x + 1, 38), (x - 1, 24)], 2.4, "#e4f0a0")
        for y in (32, 40): r.line([(x, y + 4), (x + 5, y - 2)], 1.8, "#e4f0a0"), r.line([(x, y + 4), (x - 5, y - 2)], 1.8, "#e4f0a0")
    for i in range(9): r.oval((i * 37 + 9) % 96, 14 + (i * 11) % 40, 2.2, 2.2, "#f0f6cc", 1.2)
    r.fill("#9fd0a4", 0, 0, 96, 9).line([(0, 10), (96, 10)], 1.8, BLACK, smooth=1)
    return light(shade(r, 66, 90, .26), 34, 39, .75, y0=6, y1=48)


@item
def solvent():
    """Double Ferment."""
    m, sheet = kit()
    glass = pickled(sheet)
    lid = sheet.region(64, 16, "#2f7d2c")
    for i in range(1, 64, 5): lid.line([(i, 3), (i, 16)], 1.8, "#174a1b", smooth=1)
    light(lid, 24, 30, .4)
    for move in (scaled(1, (-.17, -.02, .12)), scaled(.78, (.36, -.13, -.16))):
        m.lathe([(.29, -.54), (.33, -.50), (.33, .12), (.27, .21), (.26, .25)], glass, 11, move=move)
        m.lathe([(.29, .23), (.30, .25), (.30, .37), (.27, .39)], lid, 11, move=move)
    for x, y, size in ((.02, .56, .055), (.16, .66, .04), (.25, .52, .035), (.40, .60, .05), (.34, .38, .03)): m.on("hat").ball((x, y, .3), size, "#f2f2d2", 7, 5, INK * .8)
    m.on("body")
    return m


def cube(r, x, y, s, turn=0):
    """An ice cube drawn at a slant."""
    c = lambda a, k=1: (x + s * k * cos(a + turn), y + s * k * sin(a + turn) * .95)
    ring = [c(pi / 6 + pi / 3 * i) for i in range(6)]
    for points, color in (([ring[3], ring[4], ring[5], (x, y)], "#d8f5fd"), ([ring[3], (x, y), ring[1], ring[2]], "#7fd0ee"), ([(x, y), ring[5], ring[0], ring[1]], "#48a6d8")): r.poly(points, color, 1.5)


@item
def coolant():
    """Cooler Ice."""
    m, sheet = kit()
    r = sheet.region(128, 76, "#a8dcf0")
    for i, (y, size) in enumerate(((66, 12), (62, 11), (67, 12), (63, 11), (66, 12), (62, 11), (45, 11), (42, 10), (46, 11), (43, 10), (45, 11))):
        cube(r, (i * 128 / 6 + 8 if i < 6 else (i - 6) * 128 / 5 + 18) % 128, y, size, .25 * (-1) ** i)
    r.creases(9, 6, 9, 2, box=(4, 4, 124, 26))
    for x in range(4, 128, 14): r.line([(x, 0), (x + 3, 14)], 2, "#4c90b8", smooth=1)
    light(r, 46, 52, .8, y0=16, y1=66), shade(r, 88, 118, .22)
    m.lathe([(.36, -.62), (.50, -.58), (.53, -.36), (.42, .0), (.20, .20), (.10, .27)], r, 12, wobble=lambda a, y: 1 + .045 * sin(5 * a + 7 * y))
    m.lathe([(.115, .23), (.145, .26), (.145, .31), (.115, .34)], "#e08a2c", 9)
    frill = sheet.region(64, 28, "#bfe8f6")
    for x in range(3, 64, 9): frill.line([(x, 4), (x + 1, 28)], 2.2, "#4c90b8", smooth=1)
    m.lathe([(.09, .32), (.15, .42), (.27, .60), (.20, .59), (.03, .44)], frill, 14, wobble=lambda a, y: 1 + .14 * sin(6 * a) * (y > .4))
    star(m, .42, -.10, .15)
    return m


@item
def focus():
    """Free Coffee."""
    m, sheet = kit()
    r = sheet.region(80, 48, "#f0e2c4").creases(3, 5, 7, 2)
    light(r, 28, 34, .7), shade(r, 50, 80, .26)
    m.lathe([(.21, -.68), (.24, -.66), (.34, .16)], r, 11)
    wrap = sheet.region(96, 32, "#9c6030").blotches(4, 10, "#b57840", 3.5)
    light(wrap, 34, 40, .25), shade(wrap, 60, 96, .26)
    for x in (0, 48, 96):  # A bean front and back.
        wrap.oval(x, 16, 8, 11, "#43200f", 1.6, 24).line([(x + 4, 7), (x - 1, 14), (x + 1, 18), (x - 4, 25)], 2, "#c98f55")
    m.lathe([(.275, -.42), (.295, -.42), (.345, -.04), (.325, -.04)], wrap, 11)
    m.lathe([(.32, .15), (.375, .16), (.375, .22), (.34, .24), (.31, .20)], "#f8f0dc", 11)
    m.lathe([(.32, .195), (.02, .205)], sheet.region(32, 12, "#3a1a0c").blotches(3, 5, "#6b3517", 3), 11, line=0)
    wisp(m, -.08, .26, 1, "#f4ead6"), wisp(m, .17, .28, .72, "#f4ead6")
    return m


@item
def blasting():
    """Overstuffed."""
    m, sheet = kit()
    lean = turned(0, 0, 18)
    bun(m, sheet, move=lean)
    link(m, [(-.66, .05, 0, .15), (-.3, .03, 0, .17), (.3, .03, 0, .17), (.66, .05, 0, .15)], "#cf5a3a", (56, 56), move=lean)
    chili = sheet.region(48, 40, "#8a2414").blotches(3, 12, "#a83a1e", 4).blotches(6, 7, "#5a130c", 3).creases(4, 5, 7, 2)
    for i in range(9):
        x, s = -.46 + i * .115, 1 if i % 2 else -1
        m.ball(lean((x, .15 + .03 * (i % 3), .13 * s)), (.12, .10, .12), chili, 7, 5, INK * .9, turn=(0, i * 50, 0))
    for x, s, low in ((-.34, 1, -.16), (-.02, 1, -.26), (.32, 1, -.12), (.2, -1, -.22), (-.22, -1, -.14)):
        drip(m, [(x, .14, .18 * s, .07), (x + .01, .10, .33 * s, .065), (x + .02, -.04, .405 * s, .05), (x + .02, low, .40 * s, .06)], chili, move=lean, line=INK * .9)
    relish = sheet.region(24, 16, "#8fae3a").blotches(2, 8, "#5e7d22", 2.5)
    for i in range(7): m.ball(lean((-.40 + i * .135, .235, .10 * (-1) ** i)), (.075, .05, .06), relish, 6, 4, INK * .7)
    m.tube([(-.50 + i * .1, .285, .085 * (-1) ** i, .038) for i in range(11)], MUSTARD, 6, 2, move=lean)
    return m


def paddle(line, widths, out, thick=.045):
    """A flat bar along points in the picture plane, as deep as the widths. Returns points, st and faces."""
    points, st = [], []
    rows = [(*line[0], 0)] + [(*p, w) for p, w in zip(line, widths)] + [(*line[-1], 0)]
    for i, (x, y, w) in enumerate(rows):
        for k, (u, v) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1), (1, -1))):
            t = thick if w else 0
            points.append((x + out[0] * u * t, y + out[1] * u * t, v * w))
            st.append((k / 4, i / (len(rows) - 1)))
    return points, st, grid_faces(len(rows), 4)


@item
def scavenger():
    """Tongs."""
    m, sheet = kit()
    steel = sheet.region(24, 48, "#a4aabb")
    light(steel, 14, 18, .7), shade(steel, 0, 8, .3)
    rubber = sheet.region(32, 32, "#c42830").blotches(3, 6, "#df4a4c", 3).creases(5, 4, 7, 2)
    light(rubber, 18, 22, .4)
    hinge, held = (.62, .60), turned(0, 0, 40, at=(-.36, -.36, 0))
    way = lambda a, b, k: tuple(p + (q - p) * k for p, q in zip(a, b))
    for elbow, jaw, tip in (((.16, .46), (-.16, .10), (-.40, -.20)), ((.50, .10), (.12, -.16), (-.20, -.40))):
        m.tube([(*hinge, 0, .04), (*way(hinge, elbow, .5), 0, .045), (*elbow, 0, .045), (*jaw, 0, .045)], steel, 6)
        a, b = way(hinge, elbow, .25), way(elbow, jaw, .15)
        m.tube([(*a, 0, .045), (*way(a, elbow, .25), 0, .07), (*elbow, 0, .07), (*b, 0, .045)], rubber, 6)
        # Flat silicone paddles, wide from the side.
        c, d = way(elbow, jaw, .72), way(jaw, tip, .5)
        out = unit((-(tip[1] - jaw[1]), tip[0] - jaw[0], 0))
        m.part(*paddle([c, jaw, d, tip], (.05, .10, .125, .09), out), rubber)
    m.lathe([(.065, -.10), (.065, .10)], STEEL, 9, move=turned(90, 0, 0, at=(*hinge, 0)))
    ticket(m, held, .30)
    ticket(m, turned(20, 30, -16, at=(.24, -.56, .14)), .22)
    ticket(m, turned(-14, -40, 30, at=(.56, -.30, -.12)), .19)
    return m


@item
def reclaimer():
    """Tip Jar."""
    m, sheet = kit()
    r = sheet.region(128, 76, "#a9c8d8")
    for i in range(22):
        x, y, a = (i * 128 * .618) % 128, 70 - (i // 6) * 10, ((i * 37) % 50 - 25) * pi / 180
        for shift in (-128, 0, 128):
            corner = lambda u, v: (x + shift + u * cos(a) - v * sin(a), y + u * sin(a) + v * cos(a))
            if -20 < x + shift < 148: r.poly([corner(-12, -6), corner(12, -6), corner(12, 6), corner(-12, 6)], ("#f2bd35", "#e0a428", "#f7cb52")[i % 3], 1.6), r.line([corner(-7, 0), corner(7, 0)], 1.6, "#a8650f", smooth=1)
    light(r, 46, 53, .8, y0=10, y1=60), light(r, 57, 59, .7, y0=14, y1=50), shade(r, 88, 118, .24)
    m.lathe([(.40, -.62), (.47, -.57), (.49, -.05), (.44, .14), (.34, .25), (.33, .30)], r, 12)
    rim = sheet.region(64, 14, "#dbe8ee")
    light(rim, 24, 32, .7), shade(rim, 42, 58, .2)
    m.lathe([(.34, .27), (.385, .29), (.385, .40), (.35, .42), (.31, .40)], rim, 12)
    m.lathe([(.32, .385), (.02, .39)], "#4d6a7c", 12, line=0)
    ticket(m, turned(0, 25, 62, at=(-.08, .46, .06)), .22)
    ticket(m, turned(0, -50, 112, at=(.13, .44, -.08)), .20)
    return m


@item
def whetstone():
    """Sharp Cheddar."""
    m, sheet = kit()
    r = sheet.region(100, 116, "#f0a526").blotches(4, 12, "#f7bd4a", 5).blotches(7, 8, "#d98818", 4)
    r.creases(5, 6, 9, 2.4, box=(16, 24, 84, 60))
    r.fill("#d8701a", 0, 80, 100, 116).blotches(6, 10, "#e88a30", 4, box=(4, 86, 96, 112)).creases(9, 9, 9, 2.4, box=(4, 86, 96, 112))
    for x, y, size in ((34, 34, 6), (28, 54, 4), (54, 40, 4.5), (70, 38, 3), (8, 102, 6), (24, 95, 3.5), (44, 104, 5.5), (58, 96, 4), (74, 104, 6), (90, 96, 4)):
        r.oval(x, y, size, size * .8, "#a8480f", 1.6).oval(x + size * .2, y + size * .3, size * .6, size * .4, "#c9631a")
    r.fill("#ffe08a", 0, 80, 100, 85), shade(r, 0, 38, .3, y0=85), shade(r, 70, 100, .12, y0=85)
    wedge = [(-.52, -.40), (-.20, -.37), (.40, -.06), (.74, .02), (.40, .08), (-.20, .38), (-.52, .42), (-.56, 0)]
    slab(m, wedge, .29, r, 80 / 116, .04, move=paired(turned(16, 0, -6), turned(-90, 0, 0)))
    star(m, .58, .34, .20)
    return m


@item
def keen_eye():
    """Perfect Sear."""
    m, sheet = kit()
    edge = [(-.68, -.16), (-.54, -.42), (-.22, -.50), (.10, -.40), (.38, -.34), (.62, -.12), (.68, .18), (.52, .42), (.22, .47), (-.02, .34), (-.26, .20), (-.56, .10)]
    r = sheet.region(100, 124, "#8f4120").blotches(4, 18, "#a5532a", 5).blotches(8, 10, "#6f2d14", 4)
    for i in range(-6, 12): r.line([(i * 17, 0), (i * 17 + 60, 100)], 4.4, "#2a0f0a", smooth=1), r.line([(i * 17 + 40, 0), (i * 17 - 40, 100)], 4.4, "#2a0f0a", smooth=1)
    r.fill("#6a2a14", 0, 100, 100, 124)
    for x in range(3, 100, 11): r.fill("#3a150c", x, 104, x + 4, 120)
    r.fill("#c97a40", 0, 100, 100, 104).fill("#c97a40", 0, 120, 100, 124)
    slab(m, edge, .15, r, 100 / 124, .045, move=turned(-34, 0, 8))
    star(m, .44, .40, .22), star(m, -.56, .28, .11)
    return m


@item
def iron_skin():
    """Stale Bun: split, dried out and cracked."""
    m, sheet = kit()
    lean = turned(0, 0, 14)
    crust, crumb_ = "#c4702a", "#f0dcae"
    r = sheet.region(80, 104, crust).blotches(4, 14, lighter(crust, .18), 5).blotches(9, 10, darker(crust, .22), 4)
    shade(r, 0, 22, .3), light(r, 50, 58, .3)
    for x, y, s in ((66, 18, 1), (46, 40, -1), (30, 62, 1), (62, 70, -1), (12, 34, 1), (74, 48, 1), (40, 88, 1)):
        r.poly([(x, y), (x + 4 * s, y + 5), (x + 2 * s, y + 12), (x + 6 * s, y + 18), (x - 2 * s, y + 13), (x - 3 * s, y + 6)], crumb_, 1.8)
        r.line([(x, y), (x - 5 * s, y - 7), (x - 2 * s, y - 13)], 2, BLACK, smooth=1), r.line([(x + 6 * s, y + 18), (x + 3 * s, y + 24), (x + 8 * s, y + 30)], 2, BLACK, smooth=1)
    for s in (-1, 1): m.tube([(.10 * s, -.66, 0, .10), (.17 * s, -.54, 0, .20), (.21 * s, -.2, 0, .245), (.21 * s, .2, 0, .245), (.17 * s, .54, 0, .20), (.10 * s, .66, 0, .10)], r, 9, move=lean)
    inside = sheet.region(40, 72, crumb_).blotches(3, 14, "#d9bd84", 4).creases(6, 9, 8, 2)
    m.tube([(0, -.56, .05, .08), (0, -.4, .06, .17), (0, .4, .06, .17), (0, .56, .05, .08)], inside, 7, move=lean)
    m.tube([(0, -.60, -.09, .09), (0, -.45, -.10, .18), (0, .45, -.10, .18), (0, .60, -.09, .09)], r, 7, move=lean)
    return m


@item
def lucky_charm():
    """Slippery."""
    m, sheet = kit()
    def wet(r):
        for x, y in ((50, 18), (44, 44), (54, 66), (20, 30), (30, 58)): r.oval(x, y, 3.4, 4.6, "#a5dcf2", 1.4).dots(x - 2, y - 3, x, y - 1, lambda u, v: True, WHITE)
    link(m, [(-.50, -.24, 0, .15), (-.24, -.34, 0, .19), (.06, -.27, 0, .205), (.27, -.02, 0, .205), (.36, .28, 0, .195), (.36, .52, 0, .15)], "#c8452a", (72, 88), 9, smooth=2, paint=wet)
    pool = sheet.region(64, 32, "#7cc6ea").blotches(5, 9, "#b8e6f8", 4)
    puddle = [(cos(2 * pi * i / 16) * (.62 if i % 2 else .50) * (1 + .1 * sin(i * 2.3)), sin(2 * pi * i / 16) * (.40 if i % 2 else .30)) for i in range(16)]
    m.plate(puddle, .05, pool, lambda p: (p[0] - .04, -.56 + p[2], p[1]), smooth=2)
    for x, y, z, size in ((-.62, -.10, .12, .05), (-.50, .04, .16, .04), (.50, -.34, .14, .055), (.60, -.18, -.10, .04), (.10, .06, .22, .04)): m.ball((x, y, z), (size, size * 1.35, size), "#a5dcf2", 6, 5, INK * .8)
    return m


@item
def troll_salve():
    """Mystery Meat. It loves you."""
    m, sheet = kit()
    tip = turned(10, 0, 0)
    r = sheet.region(100, 124, "#d9806a").blotches(4, 26, "#ecaa94", 4).blotches(7, 16, "#b85c4c", 3).creases(6, 7, 7, 2, box=(20, 24, 80, 76))
    box = [(-.56, -.24), (-.46, -.34), (.46, -.34), (.56, -.24), (.56, .24), (.46, .34), (-.46, .34), (-.56, .24)]
    r.fill("#a4a9b8", 0, 100, 100, 124)
    for y in (106, 119): r.line([(0, y), (100, y)], 1.8, BLACK, smooth=1)
    light(r, 8, 16, .6, y0=100), light(r, 56, 62, .6, y0=100), shade(r, 24, 50, .26, y0=100), r.creases(3, 4, 7, 2, box=(4, 108, 96, 118))
    slab(m, box, .24, r, 100 / 124, .02, move=paired(tip, turned(-90, 0, 0, at=(0, -.30, 0))))
    # The rim, and the lid rolled back.
    rim = [(x * 1.0, .0, -y * 1.0) for x, y in box]
    m.tube([(x, -.055, z, .035) for x, _, z in rim], "#c4c9d6", 5, closed=True, move=tip)
    tin = sheet.region(64, 24, "#a4a9b8").creases(8, 4, 8, 2)
    light(tin, 34, 42, .7), shade(tin, 4, 18, .3)
    m.plate([(-.48, 0), (.48, 0), (.46, .44), (-.46, .44)], .03, tin, lambda p: tip((p[0], -.05 + p[1], -.34 - p[1] * .22 + p[2])))
    roll = paired(tip, turned(0, 0, 90, at=(0, .44, -.33)))
    m.lathe([(.05, -.47), (.13, -.47), (.13, .47), (.05, .47)], tin, 9, move=roll)
    for y in (-.485, .485): m.lathe([(.075, y - .01), (.075, y + .01)], "#4c5162", 8, line=0, move=roll)
    m.on("hat")
    red = "#d2343c"
    m.tube([(.30, .02, .45, .02), (.38, .12, .45, .03), (.30, .22, .45, .036), (.40, .32, .45, .042)], red, 5, 2, INK * .8)
    m.plate([(0, -.20), (-.17, -.02), (-.18, .10), (-.09, .16), (0, .09), (.09, .16), (.18, .10), (.17, -.02)], .07, red, turned(0, 0, -10, at=(.44, .52, .45)), smooth=2)
    return m.on("body")


@item
def grounding_rod():
    """Static Cling: a sock stuck to the mustard."""
    m, sheet = kit()
    at = scaled(1.22, (-.10, -.18, 0))
    squirt(m, sheet, "#eeb422", at)
    m.ball(at((.015, .53, 0)), (.05, .06, .05), "#eeb422", 6, 5, INK * .8)
    knit = sheet.region(48, 100, WHITE).creases(5, 8, 7, 2)
    for y, h in ((0, 13), (18, 6), (28, 6)): knit.fill("#cc3038", 0, y, 48, y + h).line([(0, y + h), (48, y + h)], 1.8, BLACK, smooth=1)
    for y in range(2, 13, 4): knit.line([(0, y), (48, y)], 1.4, "#8e1a26", smooth=1)
    knit.fill("#3568c0", 0, 84, 48, 100).line([(0, 84), (48, 84)], 1.8, BLACK, smooth=1)
    knit.oval(8, 60, 11, 8, "#3568c0", 1.8)
    shade(knit, 26, 40, .2)
    m.tube([(.40, .40, .12, .13), (.38, .37, .13, .155), (.34, .16, .17, .135), (.31, -.06, .20, .14), (.28, -.24, .24, .165), (.14, -.32, .33, .15), (-.06, -.33, .37, .14), (-.20, -.32, .36, .10)], knit, 8)
    bolt(m, .56, .02, .17, -14), bolt(m, -.50, .34, .15, 26), bolt(m, .40, -.52, .14, 40)
    return m


def flake(r, x, y, size):
    for i in range(3):
        a = pi / 3 * i + .1
        r.line([(x - cos(a) * size, y - sin(a) * size), (x + cos(a) * size, y + sin(a) * size)], 1.8, WHITE, smooth=1)
        for s in (-1, 1):
            u, v = x + s * cos(a) * size * .62, y + s * sin(a) * size * .62
            for t in (-.8, .8): r.line([(u, v), (u + s * cos(a + t) * size * .4, v + s * sin(a + t) * size * .4)], 1.4, WHITE, smooth=1)


@item
def permafrost():
    """Freezer Burn: a sausage frozen right through the block."""
    m, sheet = kit()
    lean = turned(8, 0, 0)
    r = sheet.region(144, 52, "#5cb8e4").blotches(4, 16, "#86d2f2", 5).blotches(9, 9, "#3d97cc", 4)
    r.creases(5, 9, 9, 2)
    for x0 in (0, 48):  # Frost runs down from the top edge.
        r.poly([(x0, 0), (x0 + 48, 0), (x0 + 48, 16), (x0 + 43, 9), (x0 + 38, 20), (x0 + 32, 10), (x0 + 27, 14), (x0 + 21, 9), (x0 + 15, 24), (x0 + 9, 10), (x0 + 4, 15), (x0, 9)], "#e2f7fd", 1.6)
    flake(r, 36, 40, 8), flake(r, 60, 40, 7)
    r.fill("#c4ecf9", 96, 0, 144, 52).blotches(2, 8, WHITE, 6, box=(100, 4, 140, 48)).creases(3, 4, 10, 2, box=(100, 6, 140, 46))
    light(r, 3, 7, .7, y0=26, y1=48), shade(r, 88, 96, .2)
    block(m, (.84, .84, .84), r, (48, 48, 48), .95, lean)
    link(m, [(-.60, -.22, .16, .12), (-.36, -.16, .10, .155), (.36, .16, -.10, .155), (.60, .22, -.16, .12)], "#d0553a", (56, 48), move=lean)
    # Ice creeping out along it.
    for s in (-1, 1): m.lathe([(.23, -.03), (.21, .05), (.16, .08)], "#c4ecf9", 8, move=paired(lean, turned(0, 15 * s if s < 0 else 15, -66 if s > 0 else 114, at=(.42 * s, .18 * s, -.11 * s))), wobble=lambda a, y: 1 + .14 * sin(5 * a))
    star(m, .40, .52, .15), star(m, -.54, .26, .10)
    return m


@item
def shatterpoint():
    """Crushed Ice."""
    m, sheet = kit()
    r = sheet.region(60, 40, "#58b4e2")
    for i, color in enumerate(("#8fd8f4", "#3c8fc8", "#c8f0fb", "#58b4e2", "#2f78b4")): r.fill(color, i * 12, 0, i * 12 + 12, 40).line([(i * 12, 0), (i * 12, 40)], 1.4, "#e8fbff", smooth=1)
    r.creases(4, 5, 8, 1.8)
    def shard(at, tall, wide, turn): m.lathe([(wide * .5, -tall * .5), (wide, -tall * .22), (wide * .86, tall * .22), (.0, tall * .55)], r, 5, move=turned(*turn, at=at))
    for row in (((.06, .10, 0), 1.0, .22, (0, 10, -10)), ((-.22, -.14, .10), .74, .19, (14, 40, 34)), ((.36, -.16, .04), .72, .18, (6, 80, -42)), ((.02, -.24, .30), .56, .17, (50, 20, 6)),
                ((.10, -.22, -.28), .60, .17, (-48, 60, -8)), ((-.44, -.38, .06), .44, .13, (10, 0, 66)), ((.54, -.40, -.06), .40, .13, (0, 30, -70)), ((-.20, -.36, -.26), .44, .14, (-60, 0, 30))): shard(*row)
    for x, y, z, size, roll in ((-.50, .20, .16, .075, 30), (-.32, .46, -.10, .06, 70), (.44, .38, .10, .08, -30), (.62, .10, -.12, .055, 20), (.30, .60, .06, .05, 50)):
        m.lathe([(0, -size * 1.5), (size, 0), (0, size * 1.6)], r, 5, move=turned(20, 40, roll, at=(x, y, z)), line=INK * .8)
    return m


@item
def virulence():
    """Outbreak: a sandwich that has been in the locker since spring."""
    m, sheet = kit()
    tip = turned(16, 0, 0)
    bread = sheet.region(84, 108, "#e6c98e").blotches(3, 18, "#d4b070", 3)
    for x, y, s in ((24, 26, 8), (56, 20, 6), (62, 54, 9), (30, 58, 6)):
        for dx, dy in ((0, 0), (s * .8, s * .3), (-s * .5, s * .6)): bread.oval(x + dx, y + dy, s * .75, s * .6, "#4e7048", 1.6)
        bread.oval(x, y, s * .4, s * .3, "#86a878")
    bread.creases(8, 6, 6, 2, box=(14, 14, 70, 70))
    bread.fill("#7c4a1c", 0, 84, 84, 108).blotches(5, 10, "#945c26", 4, box=(2, 88, 82, 104)).creases(2, 6, 7, 2, box=(2, 88, 82, 104))
    slice_ = [(-.50, -.46), (.0, -.50), (.50, -.46), (.52, 0), (.50, .42), (.30, .52), (0, .47), (-.30, .52), (-.50, .42), (-.52, 0)]
    for y, spin in ((.18, 4), (-.42, -3)): slab(m, slice_, .085, bread, 84 / 108, .02, move=paired(tip, turned(-90, spin, 0, at=(0, y, 0))))
    wavy = lambda size, wave, k: [(cos(2 * pi * i / 20) * size * (1 + wave * sin(k * i)), sin(2 * pi * i / 20) * size * (1 + wave * sin(k * i))) for i in range(20)]
    square = lambda size, wave, k: [(max(-.54, min(.54, x * 1.3)), max(-.54, min(.54, y * 1.3))) for x, y in wavy(size, wave, k)]
    for y, thick, points, color in ((-.33, .07, square(.52, .06, 2.4), "#6fa03a"), (-.25, .09, square(.48, .03, 1.7), "#8a4a3c"), (-.15, .06, square(.50, .02, 2), "#e8a42c"), (-.08, .08, square(.46, .04, 3), "#6e5a4c"), (0, .06, square(.53, .07, 2.4), "#86b848")):
        m.plate(points, thick, color, lambda p, y=y: tip((p[0], y + p[2] + .025 * sin(9 * p[0]) * cos(8 * p[1]), -p[1])))
    for x, z, low, color in ((-.24, .54, -.42, "#e8a42c"), (.30, .54, -.34, "#8a8a2c"), (.55, .1, -.40, "#8a8a2c"), (-.1, -.54, -.40, "#e8a42c")):
        drip(m, [(x * .9, low + .24, z * .9, .04), (x * 1.0, low + .22, z * 1.0, .05), (x * 1.04, low + .12, z * 1.04, .035), (x * 1.05, low, z * 1.05, .05)], color, move=tip, line=INK * .8)
    for x, y, size in ((-.34, .30, .85), (.02, .36, 1.1), (.36, .28, .8)): wisp(m, x, y, size, "#b4cf4c", .4)
    return m


def seeker(m, sheet, color, label, ring, drop, glint):
    """A bottle taking aim. The sight is as solid as the rest."""
    squirt(m, sheet, color, paired(turned(0, 0, -135, at=(-.24, .24, 0)), scaled(1.12, (0, .02, 0))), label=label)
    x0, y0, r0 = .36, -.36, .235
    m.tube([(x0 + r0 * cos(2 * pi * i / 14), y0 + r0 * sin(2 * pi * i / 14), 0, .036) for i in range(14)], ring, 6, closed=True)
    for i in range(4):
        c, s = cos(pi / 2 * i), sin(pi / 2 * i)
        m.box((x0 + c * r0, y0 + s * r0, 0), (.17 if i % 2 == 0 else .07, .07 if i % 2 == 0 else .17, .085), lighter(ring, .12))
    m.lathe([(.03, -.115), (.075, -.08), (.085, -.03), (.05, .05), (.0, .135)], drop, 8, move=turned(at=(x0, y0, 0)))
    m.ball((x0 - .03, y0 - .03, .075), (.015, .025, .012), glint, 5, 4, line=0)


@item
def oil_sense():
    """Grease Seeker."""
    m, sheet = kit()
    def chili(r):
        for x in (0, 32, 64):
            r.oval(x, 25, 11, 11, "#f4e4c0", 1.6)
            r.line([(x + 5, 19), (x + 3, 27), (x - 6, 31)], 6, "#e0641c", 1.4, taper=.35).line([(x + 5, 19), (x + 8, 15)], 2.4, "#3d7a2a")
    seeker(m, sheet, "#c8261e", chili, "#e0701c", "#f2b428", WHITE)
    return m


@item
def storm_sense():
    """Soak Seeker."""
    m, sheet = kit()
    def spark(r):
        for x in (0, 32, 64): r.oval(x, 25, 11, 11, "#fff2c4", 1.6).poly([(x + 2, 16), (x - 5, 26), (x, 26), (x - 2, 34), (x + 6, 23), (x + 1, 23), (x + 5, 16)], "#3568c0", 1.4)
    seeker(m, sheet, "#eeb422", spark, "#2f9cd0", "#7fd4f4", WHITE)
    bolt(m, .42, .22, .17, -10), bolt(m, -.36, -.48, .16, 62)
    return m


@item
def volley():
    """Crowd Pleaser: a hot dog worth a trophy."""
    m, sheet = kit()
    lean = paired(turned(0, 0, 10, at=(0, .10, 0)), scaled(.92))
    bun(m, sheet, "#d79a45", move=lean)
    def stripe(r):
        for color, wide, line in ((MUSTARD, 6, 1.8), ("#fff0b0", 1.5, 0)): r.line([(28 + (6 if i % 2 else -6), 8 + i * 5.2) for i in range(9)], wide, color, line, 2)
    link(m, [(-.64, .06, 0, .15), (-.3, .05, 0, .17), (.3, .05, 0, .17), (.64, .06, 0, .15)], "#b8331f", (56, 56), move=lean, paint=stripe)
    gold = sheet.region(64, 24, "#e8ab28").creases(3, 4, 7, 2)
    light(gold, 22, 30, .6), shade(gold, 40, 60, .32)
    m.lathe([(.13, -.44), (.07, -.38), (.06, -.26), (.12, -.19), (.24, -.15)], gold, 9)
    foot = sheet.region(72, 20, "#e8ab28").creases(6, 4, 7, 2)
    light(foot, 5, 10, .6), shade(foot, 24, 48, .28)
    block(m, (.42, .12, .36), foot, (24, 24, 24), .86, turned(at=(0, -.49, 0)))
    block(m, (.62, .14, .50), foot, (24, 24, 24), .88, turned(at=(0, -.62, 0)))
    star(m, 0, .56, .16, "#ffd028", 5, .45), star(m, -.38, .46, .11, "#ffd028", 5, .45, 14), star(m, .38, .50, .11, "#ffd028", 5, .45, -14)
    return m


@item
def overtime():
    """Overtime: punch in, never punch out."""
    m, sheet = kit()
    teal = "#3f9488"
    r = sheet.region(144, 64, teal).blotches(3, 12, lighter(teal, .14), 4).creases(5, 9, 8, 2)
    shade(r, 48, 96, .34), light(r, 96, 144, .25), light(r, 2, 6, .4)
    r.oval(24, 27, 20, 23, "#ecd9a0", 2.4)
    for i in range(12):
        a, near = pi / 6 * i, .72 if i % 3 else .60
        r.line([(24 + 20 * near * sin(a), 27 - 23 * near * cos(a)), (24 + 17 * sin(a), 27 - 19.5 * cos(a))], 1.6 if i % 3 else 2.6, BLACK, smooth=1)
    r.line([(24, 27), (13, 19)], 3, BLACK, smooth=1).line([(24, 27), (35, 17)], 2.4, "#b3261f", smooth=1).oval(24, 27, 2.6, 2.6, BLACK)
    block(m, (.66, .78, .44), r, (48, 48, 48), .94, turned(at=(0, .02, 0)))
    base = sheet.region(96, 20, darker(teal, .12)).creases(2, 5, 8, 2)
    light(base, 0, 32, .2, y0=0, y1=4), shade(base, 32, 64, .34)
    block(m, (.80, .30, .56), base, (32, 32, 32), .92, turned(at=(0, -.50, 0)))
    m.box((0, .415, 0), (.46, .06, .14), "#1f4c48")
    card = sheet.region(36, 44, "#efe0b4")
    for y in (8, 15, 22, 29): card.line([(6, y), (30 - y % 4 * 3, y)], 2, "#6a5a3c", smooth=1)
    m.plate([(-.17, .40), (.17, .40), (.17, .70), (-.17, .70)], .03, card, paired(turned(0, 0, -6), lambda p: (p[0], p[1], p[2] - .015)))
    m.lathe([(.07, 0), (.07, .06)], "#1f4c48", 8, move=turned(0, 0, -90, at=(.32, .02, 0)))
    m.tube([(.36, .02, 0, .035), (.48, .02, 0, .035), (.52, .05, .06, .04), (.54, .10, .16, .05)], "#8e1c20", 6)
    m.ball((.55, .13, .20), (.075, .085, .075), "#c42830", 7, 5)
    return m


# --- Output -----------------------------------------------------------------

def build(name):
    """The bytes of <name>.glb and how many triangles are in it."""
    m, out, meshes, nodes = ITEMS[name](), Writer(), [], []
    turn, still = m.layers["body"], m.layers["hat"]
    tall = [p[1] for p in turn.pos + still.pos]
    middle = (min(tall) + max(tall)) / 2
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
    data = (struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin)) + struct.pack("<I4s", len(text), b"JSON") + text
            + struct.pack("<I4s", len(out.bin), b"BIN\0") + bytes(out.bin))
    return data, (len(turn.index) + len(still.index)) // 3


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[1:] or ITEMS:
        data, triangles = build(name)
        (OUT / f"{name}.glb").write_bytes(data)
        print(f"{name}: {triangles} triangles, {len(data) // 1024} KiB")
