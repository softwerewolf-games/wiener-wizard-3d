#!/usr/bin/env python3
"""Model the spells in the style of the wizards, for their icons. Standard library only.

The game only shows the pictures, so the models go to artifacts/spells and are not kept. Shapes and paint come
from model_kit.py and build_items.py. After an edit:

    python3 tools/build_spells.py [spell ...]
    $GODOT --path wiener-wizard-3d --script tests/prize_preview.gd -- --spells
"""

from math import cos, hypot, pi, sin
import sys

import build_familiars
import build_items
import build_props
from build_items import (INK, IRON, STEEL, WHITE, Sheet, Toy, block, drip, light, link, paired, scaled, shade,
                         slab, squirt, wisp)
from build_wizards import add, cross, mul, sub, unit
from model_kit import BLACK, darker, lighter, spline, turned

OUT = build_items.OUT.parents[2] / "artifacts" / "spells"
BLUE, ICE, PINK, BLOOD, SLIME = "#2f9be0", "#8fd8f4", "#ee6fa8", "#a8141c", "#9cc23c"
WOOD, CRUST, CHILI = "#9a5526", "#b5631f", "#8a2414"
SPELLS = {}


class Page(Sheet):
    H = 256


def spell(make):
    SPELLS[make.__name__] = make
    return make


def kit():
    m = Toy()
    m.atlas = Page()
    return m, m.atlas


# --- Shared pieces ----------------------------------------------------------

def aim(a, b):
    """Put a shape made along +y on the line from a towards b."""
    along = unit(sub(b, a))
    side = unit(cross(along, (0, 0, 1) if abs(along[2]) < .9 else (1, 0, 0)))
    front = cross(side, along)
    return lambda p: add(a, add(add(mul(side, p[0]), mul(along, p[1])), mul(front, p[2])))


def skin(sheet, color, size=(64, 48), seed=3, spots=12, marks=6):
    r = sheet.region(*size, color).blotches(seed, spots, lighter(color, .16), 4).blotches(seed + 4, spots // 2, darker(color, .22), 3)
    light(r, size[0] * .60, size[0] * .72, .35), shade(r, 0, size[0] * .30, .28)
    return r.creases(seed + 1, marks, 8, 2) if marks else r


def metal(sheet, w=64, h=32, color=STEEL, marks=4):
    r = sheet.region(w, h, color)
    light(r, w * .56, w * .68, .65), shade(r, w * .08, w * .34, .3)
    return r.creases(5, marks, 8, 2) if marks else r


def fire(sheet):
    """Yellow at the root, red at the tip."""
    r = sheet.region(48, 48, "#ffd94e")
    for color, y in (("#f9a02c", 11), ("#ea5c1c", 27)):
        r.poly([(0, 48)] + [(x, y + (5 if x // 6 % 2 else -5)) for x in range(0, 49, 6)] + [(48, 48)], color)
    return r


def tongue(m, r, at, tall, wide, bend=(.1, 0), move=None):
    x, y, z = at
    rows = [(x + bend[0] * k, y + tall * h, z + bend[1] * k, wide * w) for h, k, w in ((0, 0, .55), (.26, -.35, 1), (.60, .15, .66), (.84, .35, .30), (1, 1, .04))]
    m.tube(rows, r, 6, 2, INK * .9, move=move)


def drop(m, at, size, color, turn=(0, 0, 0), line=INK * .8):
    m.lathe([(0, -size), (size * .75, -size * .72), (size, -size * .1), (size * .55, size * .7), (0, size * 1.7)], color, 7, line, turned(*turn, at=at))


def puddle(m, at, wide, deep, paint, seed=0, thick=.07):
    edge = [(1 + .16 * sin(3 * a + seed) + .10 * sin(5 * a + 2 * seed), a) for a in (2 * pi * i / 22 for i in range(22))]
    m.plate([(cos(a) * k * wide, sin(a) * k * deep) for k, a in edge], thick, paint, lambda p: (at[0] + p[0], at[1] + p[2], at[2] - p[1]))


def icy(sheet):
    r = sheet.region(60, 40)
    for i, color in enumerate(("#8fd8f4", "#3c8fc8", "#c8f0fb", "#58b4e2", "#2f78b4")): r.fill(color, i * 12, 0, i * 12 + 12, 40).line([(i * 12, 0), (i * 12, 40)], 1.4, "#e8fbff", smooth=1)
    return r.creases(4, 4, 8, 1.8)


def shard(m, r, a, b, wide, line=INK, blunt=.45):
    """A crystal from its root a to its point b."""
    long = hypot(*sub(b, a))
    m.lathe([(wide * blunt, 0), (wide, long * .30), (wide * .80, long * .68), (0, long)], r, 5, line, aim(a, b))


def zap(m, a, b, wide, color="#ffd428", thick=.09):
    """A solid bolt that strikes at b."""
    long, wide = hypot(*sub(b, a)), wide * 1.25
    r = m.atlas.region(20, 28, color)
    r.poly([(0, 0), (8, 0), (2, 28), (0, 28)], "#fff0a0")
    shape = [(-.10, 0), (.75, 0), (.30, .30), (.72, .30), (.10, .62), (.40, .62), (-.40, 1), (-.08, .70), (-.42, .70), (-.02, .38), (-.45, .38)]
    place = aim(a, b)
    m.plate([(x * wide, y * long) for x, y in shape], thick, r, lambda p: place((p[0], p[1], p[2] - thick / 2)), INK * .9)


def glint(m, x, y, z, size):
    shape = [(sin(pi * i / 4) * size * (.28 if i % 2 else 1), cos(pi * i / 4) * size * (.28 if i % 2 else 1)) for i in range(8)]
    m.on("hat").plate(shape, .04, "#fff8e8", turned(at=(x, y, z)), INK * .6)
    m.on("body")


def eye(m, at, size, look=(0, 0), turn=(0, 0, 0), white=WHITE, pupil=.42, dead=False):
    r = m.atlas.region(32, 32, white)
    if dead:
        for s in (-1, 1): r.line([(8, 16 - 8 * s), (24, 16 + 8 * s)], 4, BLACK, smooth=1)
    else: r.oval(16 + look[0] * 16, 16 - look[1] * 16, 16 * pupil * .72, 16 * pupil, BLACK).oval(18 + look[0] * 16, 13 - look[1] * 16, 2, 2, WHITE)
    m.ball(at, size, r, 9, 7, INK * .9, turn, flat=True, shade=.08)


def pepper(m, sheet, move, color="#c4201c"):
    """A chili pepper, about one long, with its stem up and to the right."""
    r = skin(sheet, color, (64, 64), marks=5)
    m.tube([(-.56, -.34, 0, .02), (-.36, -.34, 0, .085), (-.10, -.20, 0, .17), (.10, .04, 0, .22), (.20, .24, 0, .20), (.24, .34, 0, .11)], r, 8, 2, move=move)
    green = "#4c8a2c"
    m.lathe([(.20, -.05), (.19, .03), (.07, .08)], green, 9, INK * .8, paired(move, turned(0, 0, -18, at=(.24, .33, 0))), lambda a, y: 1 + .18 * sin(5 * a))
    m.tube([(.25, .38, 0, .055), (.29, .50, 0, .045), (.38, .58, 0, .055)], darker(green, .1), 6, line=INK * .8, move=move)


def twist(m, r, move, radius, thick, turns, low, high, taper=1):
    """Two strands wound round each other along y."""
    for side in (0, pi):
        rows = []
        for i in range(int(turns * 9) + 1):
            k = i / int(turns * 9)
            a, w = side + 2 * pi * turns * k, 1 + (taper - 1) * k
            rows.append((cos(a) * radius * w, low + (high - low) * k, sin(a) * radius * w, thick * w))
        m.tube(rows, r, 6, move=move)


def salt(m, places, size=.05):
    for i, at in enumerate(places): m.box(at, (size, size * .85, size), "#f6f1e4", (20 * i, 37 * i, 25 * i), INK * .6)


def cast(m, model, place=None, yaw=0):
    """Bring in a model from the game as it is. Its paint is in the vertices and its ink is already on."""
    mesh = model.mesh
    if not place:  # The familiars are laid out in the pixels of a drawing, so centre them.
        middle = [-(min(c) + max(c)) / 2 for c in zip(*mesh.pos)]
        place = paired(turned(0, yaw, 0), turned(at=middle))
    mesh.pos = [place(p) for p in mesh.pos]
    mesh.uv = [m.atlas.swatch("#ffffff")] * len(mesh.pos)
    m.layers[m.layer].merge_plain(mesh)


# --- Projectiles ------------------------------------------------------------

def beans(sheet, size=(96, 56)):
    r = sheet.region(*size, CHILI).blotches(3, 18, "#a83a1e", 5).blotches(6, 10, "#5a130c", 4)
    for i in range(6): r.oval((i * 37 + 12) % size[0], 8 + (i * 17) % (size[1] - 14), 6, 4, "#c25a34", 1.8, i * 40)
    return r.creases(4, 6, 8, 2)


@spell
def firebolt():
    """Chili Blast."""
    m, sheet = kit()
    at = (.20, .20, 0)
    m.ball(at, .40, beans(sheet), 11, 8, lump=lambda p: 1 + .10 * sin(9 * p[0] + 2) * sin(8 * p[1]) + .07 * sin(11 * p[2] + p[0]))
    r = fire(sheet)
    tail = turned(0, 0, 135, at=at)
    for x, z, tall, wide, bend in ((0, 0, 1.02, .24, .12), (.24, .06, .82, .16, .16), (-.24, -.04, .80, .17, -.16), (.04, .24, .72, .14, .05), (-.04, -.24, .74, .14, -.06)):
        tongue(m, r, (x, .16, z), tall, wide, (bend, 0), tail)
    return m


@spell
def oil_flask():
    """Fryer Grease."""
    m, sheet = kit()
    oil = "#f0a81e"
    glass = sheet.region(96, 48, "#c4e2ea").fill(oil, 0, 25, 96, 48).line([(0, 25), (96, 25)], 1.8, "#7a4a0c", smooth=1).blotches(4, 7, "#f8c84a", 3, box=(4, 30, 92, 44))
    light(glass, 54, 60, .8), shade(glass, 6, 30, .2)
    at = (-.30, .12, 0)
    m.ball(at, .36, glass, 11, 8)
    lean = turned(0, 0, -72, at=at)
    neck = metal(sheet, 48, 24, "#c4e2ea", 2)
    m.lathe([(.15, .28), (.12, .42), (.13, .52), (.20, .58), (.20, .62), (.13, .62)], neck, 10, move=lean)
    m.lathe([(.12, .60), (.12, .635)], darker(oil, .15), 9, line=0, move=lean)
    m.tube([(-.30 + .17 * cos(a), .54 + .19 * sin(a), 0, .05) for a in (-1.0 + 4.9 * i / 9 for i in range(10))], neck, 6)
    r = skin(sheet, oil, (32, 32), marks=2)
    m.tube([(.22, .30, 0, .09), (.40, .32, 0, .10), (.50, .16, 0, .09), (.52, -.20, 0, .08), (.52, -.50, 0, .12)], r, 7, 2)
    puddle(m, (.46, -.60, 0), .42, .30, r, 1)
    for x, y, z, s, roll in ((.76, -.12, .05, .06, -25), (.24, -.22, .1, .055, 20), (.82, -.34, -.05, .045, -40)): drop(m, (x, y, z), s, oil, (0, 0, roll))
    return m


def pot(m, sheet, move, fill, wide=.40, tall=.40, size=(96, 40)):
    r = metal(sheet, *size, "#a4aabb")
    m.lathe([(wide * .92, -tall), (wide, -tall * .9), (wide, tall * .86), (wide * 1.08, tall * .90), (wide * 1.08, tall), (wide * .94, tall)], r, 12, move=move)
    m.lathe([(wide * .94, tall - .01), (wide * .9, tall + .02)], fill, 11, line=0, move=move)
    for s in (-1, 1): m.tube([(s * wide * .98, tall * .62, -.14, .04), (s * wide * 1.32, tall * .66, -.13, .045), (s * wide * 1.32, tall * .66, .13, .045), (s * wide * .98, tall * .62, .14, .04)], "#8d93a5", 6, line=INK * .9, move=move)


@spell
def brine_bolt():
    """Hotdog Water."""
    m, sheet = kit()
    lean = turned(0, 0, -62, at=(-.26, .22, 0))
    pot(m, sheet, lean, "#2f7fc0")
    r = skin(sheet, "#46aee8", (48, 48), marks=5)
    for z, x1, wide in ((-.17, .50, .13), (0, .60, .17), (.18, .46, .14)):
        m.tube([(.02, .16, z, wide * .7), (.24, .20, z, wide), (x1 - .08, .02, z, wide), (x1, -.30, z * .8, wide * .85), (x1 + .02, -.54, z, wide * 1.2)], r, 7, 2)
    link(m, [(.02, .44, .10, .085), (.22, .42, .12, .10), (.44, .30, .14, .085)], "#cf4f34", (40, 32), 7, False)
    link(m, [(.24, .18, .24, .085), (.44, .06, .28, .10), (.58, -.14, .28, .085)], "#cf4f34", (40, 32), 7, False)
    puddle(m, (.46, -.62, 0), .52, .38, r, 2.2)
    for x, y, z, s, roll in ((.90, -.02, 0, .07, -30), (.12, -.30, .2, .05, 30), (.98, -.34, .1, .05, -40)): drop(m, (x, y, z), s, "#46aee8", (0, 0, roll))
    return m


@spell
def arc_lightning():
    """Shock Mustard."""
    m, sheet = kit()
    squirt(m, sheet, "#f0b41e", paired(turned(0, 0, -38, at=(-.26, -.22, 0)), scaled(1.12)))
    zap(m, (.10, .26, 0), (.72, .80, 0), .19, thick=.13)
    zap(m, (-.16, .30, .05), (-.36, .62, .05), .10), zap(m, (.28, .10, .05), (.60, -.02, .05), .10)
    return m


@spell
def snowball():
    """Snow Cone."""
    m, sheet = kit()
    lean = turned(0, 0, -24, at=(-.14, -.08, 0))
    paper = sheet.region(64, 48, "#f4f1ea").creases(4, 4, 8, 2)
    shade(paper, 0, 20, .22), shade(paper, 44, 47, .4), shade(paper, 0, 64, .16, y0=0, y1=5)
    m.lathe([(.02, -.72), (.29, .02), (.31, .06), (.27, .07)], paper, 10, move=lean)
    snow = sheet.region(64, 48, "#cdeaf6").blotches(3, 14, "#f2fbff", 6).blotches(8, 8, "#92c8e4", 4).creases(6, 5, 9, 2)
    m.ball(lean((0, .25, 0)), (.33, .31, .33), snow, 11, 8, turn=(0, 0, -24), lump=lambda p: 1 + .07 * sin(8 * p[0] + 1) * sin(7 * p[1]) + .05 * sin(9 * p[2]))
    # A cold burst behind it, open at the bottom left as the old icon was.
    outer, inner, count = [], [], 8
    for i in range(count * 2 + 1):
        a = 2.95 - 4.1 * i / (count * 2)
        k = .84 if i % 2 else .60
        outer.append((cos(a) * k, .08 + sin(a) * k)), inner.append((cos(a) * .50, .08 + sin(a) * .50))
    m.plate(outer + inner[::-1], .09, "#9ad4ee", lambda p: (p[0], p[1], p[2] - .12))
    return m


@spell
def acid_spray():
    """Expired Kraut."""
    m, sheet = kit()
    lean = turned(0, 0, -9)
    r = sheet.region(112, 60, "#8f9c34").blotches(3, 14, "#aab848", 6).blotches(6, 10, "#5e6c1e", 5)
    for i in range(9): r.line([((i * 31) % 112, 14 + (i * 13) % 38), ((i * 31) % 112 + 9, 20 + (i * 13) % 38), ((i * 31) % 112 + 16, 13 + (i * 13) % 38)], 2.4, "#ccd878", 1.2, 2)
    light(r, 40, 46, .75, y0=8, y1=50), shade(r, 76, 104, .26)
    m.lathe([(.38, -.64), (.44, -.58), (.44, .02), (.35, .16), (.33, .20)], r, 11, move=lean)
    m.lathe([(.36, .16), (.385, .19), (.385, .28), (.34, .30)], metal(sheet, 48, 12, "#8d8a62", 2), 11, move=lean)
    strand = skin(sheet, "#b4c24a", (24, 32), marks=3)
    m.ball(lean((0, .29, 0)), (.33, .14, .33), strand, 10, 6)
    for i in range(9):
        a = i * 2.4
        c, s = cos(a), sin(a)
        m.tube([(c * .10, .32, s * .10, .04), (c * .20, .46 + .05 * (i % 3), s * .20, .045), (c * .33, .42, s * .33, .04), (c * .42, .24 - .05 * (i % 2), s * .42, .035)], strand, 5, 2, INK * .8, move=lean)
    for a, low in ((.5, -.20), (-.35, -.04), (3.4, -.12)):
        c, s = sin(a), cos(a)
        drip(m, [(c * .36, .28, s * .36, .055), (c * .42, .20, s * .42, .055), (c * .46, .04, s * .46, .045), (c * .47, low, s * .47, .06)], "#a6d03a", move=lean, line=INK * .9)
    for x, y, s in ((-.36, .42, .8), (.02, .54, 1), (.38, .40, .8)): wisp(m, x, y, s, "#b4cf4c", .2)
    return m


# --- Blades -----------------------------------------------------------------

def cleaver(m, sheet, coat=None):
    """Handle down to the left, edge down to the right. Returns where its parts go."""
    lean = turned(0, 0, 38, at=(-.04, .02, 0))
    r = sheet.region(100, 116, "#aeb5c6").blotches(4, 8, "#c0c7d6", 5)
    at = lambda x, y: ((x / .46 + 1) / 2 * 100, (1 - y / .46) / 2 * 100)
    edge = [(-.40, .24), (.36, .28), (.46, .18), (.44, -.28), (-.32, -.24), (-.40, -.02)]
    r.poly([at(-.46, -.12), at(.46, -.14), at(.46, -.46), at(-.46, -.46)], "#dfe4ee").line([at(-.46, -.12), at(.46, -.14)], 1.8, "#6a7186", smooth=1)
    if coat == "blood":
        r.poly([at(-.46, .46), at(.46, .46), at(.46, -.02), at(.38, -.18), at(.30, .0), at(.20, -.08), at(.12, -.24), at(.03, -.04), at(-.08, -.02), at(-.16, -.16), at(-.24, 0), at(-.46, .02)], BLOOD, 2).blotches(3, 7, "#cc2c30", 4, box=(10, 22, 88, 44))
    r.creases(7, 7, 9, 2.2, box=(10, 28, 90, 76)).oval(*at(.32, .16), 5, 5, BLACK)
    r.fill("#7c8398", 0, 100, 100, 116)
    slab(m, edge, .05, r, 100 / 116, .02, move=paired(lean, turned(at=(.28, .02, 0))))
    grip = skin(sheet, WOOD, (40, 48), marks=5)
    m.tube([(-.10, .06, 0, .085), (-.24, .05, 0, .095), (-.52, .02, 0, .10), (-.74, -.03, 0, .12), (-.80, -.05, 0, .09)], grip, 8, move=lean, squash=.8)
    for x in (-.24, -.62): m.lathe([(.035, -.115), (.035, .115)], "#d8dce6", 7, INK * .6, paired(lean, turned(90, 0, 0, at=(x, .02, 0))))
    return lean


@spell
def cleave():
    """Cleave."""
    m, sheet = kit()
    cleaver(m, sheet)
    glint(m, .10, .20, .3, .13)
    return m


@spell
def flame_sweep():
    """Flame Cleave."""
    m, sheet = kit()
    lean = cleaver(m, sheet)
    r = fire(sheet)
    for x, y, tall, wide, bend in ((-.16, .16, .44, .10, -.10), (.02, .22, .58, .13, .10), (.24, .22, .66, .14, -.08), (.48, .22, .56, .12, .12), (.70, .16, .40, .09, .08)):
        tongue(m, r, lean((x, y, -.02)), tall, wide, (bend, 0))
    for x, tall, wide in ((.02, .34, .09), (.24, .42, .11), (.48, .36, .10)):
        tongue(m, r, lean((x, -.36, .07)), tall * .72, wide, (-.10, .0))
        tongue(m, r, lean((x + .1, -.34, -.10)), tall, wide, (.10, .0))
    return m


@spell
def frost_sweep():
    """Chill Cleave."""
    m, sheet = kit()
    lean = cleaver(m, sheet)
    r = icy(sheet)
    for x, dx, dy, wide in ((-.08, -.10, .22, .10), (.08, -.04, .30, .12), (.26, .0, .26, .12), (.44, .06, .32, .12), (.62, .10, .22, .10)):
        a = lean((x, .20, 0)); shard(m, r, a, add(a, turned(0, 0, 38)((dx, dy, .04))), wide)
    for x, drop_, wide, z in ((-.02, .34, .09, .04), (.14, .50, .11, .05), (.32, .38, .10, -.04), (.48, .52, .11, .05), (.64, .30, .09, 0)):
        a = lean((x, -.20, z)); shard(m, r, a, add(a, (0, -drop_, 0)), wide, blunt=.8)
    return m


@spell
def gristle_sweep():
    """Blood Cleave."""
    m, sheet = kit()
    lean = cleaver(m, sheet, "blood")
    for x, z, low in ((.12, .07, .20), (.40, .07, .30), (.60, .06, .16), (.26, -.07, .26), (.52, -.07, .18)):
        x0, y0, z0 = lean((x, -.10, z)); drip(m, [(x0, y0, z0, .05), (x0, y0 - low * .5, z0, .045), (x0, y0 - low, z0, .06)], BLOOD, line=INK * .8)
    drop(m, (.42, -.52, .05), .085, BLOOD), drop(m, (.18, -.62, 0), .05, BLOOD)
    return m


@spell
def skewer():
    """Shish Kebab."""
    m, sheet = kit()
    lean = turned(0, 0, -45)
    m.lathe([(.035, -.96), (.04, -.90), (.04, .80), (0, 1.0)], skin(sheet, "#d9a25c", (24, 48), marks=3), 7, move=lean)
    meat = sheet.region(144, 48, "#8a4a26").blotches(3, 18, "#a45c30", 5).blotches(8, 10, "#6a3216", 4)
    for x in range(0, 144, 48):
        for i in (0, 1, 2): meat.line([(x + 6 + i * 13, 4), (x + 14 + i * 13, 44)], 4, "#331408", smooth=1)
    for y, spin in ((-.52, 20), (.02, -15), (.56, 30)): block(m, (.36, .27, .36), meat, (48, 48, 48), .93, paired(lean, turned(0, spin, 0, at=(0, y, 0))))
    for y, color in ((-.25, "#4c9a2c"), (.29, "#cc2420")):
        m.lathe([(.15, -.10), (.22, -.06), (.19, .0), (.23, .06), (.14, .10)], skin(sheet, color, (48, 24), marks=3), 9, move=paired(lean, turned(8, 0, 0, at=(0, y, 0))), wobble=lambda a, y: 1 + .10 * sin(3 * a))
    return m


@spell
def sticky_thrust():
    """Taffy Pull."""
    m, sheet = kit()
    lean = turned(0, 0, -40)
    r = skin(sheet, PINK, (32, 64), marks=6)
    twist(m, r, lean, .10, .135, 1.6, -.72, .36, .8)
    m.lathe([(.10, .28), (.25, .38), (.21, .48), (0, 1.0)], skin(sheet, PINK, (48, 40), marks=3), 6, move=lean)
    m.ball(lean((0, -.80, 0)), (.27, .16, .24), r, 9, 6, turn=(0, 0, -20))
    glint(m, .52, .52, .3, .10)
    return m


@spell
def stone_shot():
    """Pretzel Bite."""
    m, sheet = kit()
    lean = turned(18, 0, 24)
    crust = sheet.region(96, 56, CRUST).blotches(3, 14, "#c8742a", 6).creases(4, 6, 9, 2)
    shade(crust, 0, 96, .3, y0=40), light(crust, 40, 46, .4, y0=18, y1=40)
    boxy = lambda p: (abs(p[0]) ** 7 + abs(p[1]) ** 7 + abs(p[2]) ** 7) ** (-1 / 7)
    for s in (-1, 1): m.ball(lean((.36 * s, 0, 0)), (.27, .30, .42), crust, 16, 10, turn=(18, 0, 24), lump=boxy)
    m.ball(lean((0, .0, 0)), (.16, .255, .37), skin(sheet, "#f0d49a", (48, 40), marks=6), 16, 10, turn=(18, 0, 24), lump=boxy)
    salt(m, [lean(p) for p in ((-.48, .30, .16), (-.24, .30, -.16), (-.30, .30, .30), (.28, .30, .10), (.48, .30, -.16), (.44, .30, .26), (-.44, .06, .42), (.34, .10, .42), (.50, -.12, .42), (.63, .08, .06))], .085)
    return m


@spell
def kinetic_pierce():
    """Pretzel Pierce."""
    m, sheet = kit()
    lean = turned(0, 0, -40)
    r = skin(sheet, CRUST, (32, 72), marks=7)
    twist(m, r, lean, .095, .13, 2, -.72, .46)
    m.lathe([(.11, -.98), (.12, -.92), (.10, -.66)], r, 8, move=lean)
    m.lathe([(.12, .38), (.22, .46), (.18, .60), (0, 1.0)], skin(sheet, "#efcb86", (48, 40), marks=5), 7, move=lean)
    salt(m, [lean((cos(a) * .215, y, sin(a) * .215)) for a, y in ((1.2, -.5), (2.2, -.32), (.6, -.16), (1.8, .0), (1.0, .18), (2.4, .32), (4.4, -.4), (5.2, -.05), (4, .22))], .06)
    return m


@spell
def storm_pierce():
    """Shock Spear."""
    m, sheet = kit()
    lean = turned(0, 0, -42)
    m.tube([(*lean((0, y, 0)), .05) for y in (-.98, -.4, .22)], skin(sheet, WOOD, (24, 64), marks=6), 7)
    for y in (-.94, .14): m.lathe([(.075, y - .05), (.085, y), (.075, y + .05)], "#3568c0", 8, INK * .8, lean)
    # The head is one big bolt.
    zap(m, lean((0, .14, 0)), lean((0, 1.02, 0)), .26, thick=.15)
    for s in (-1, 1): zap(m, lean((.16 * s, .18, 0)), lean((.44 * s, .46, 0)), .09)
    return m


@spell
def frost_pierce():
    """Icicle."""
    m, sheet = kit()
    lean = turned(0, 0, -36)
    r = icy(sheet)
    m.lathe([(0, -1.0), (.10, -.55), (.19, -.05), (.25, .42), (.20, .62), (.05, .70)], r, 6, move=lean, wobble=lambda a, y: 1 + .08 * sin(3 * a + 9 * y))
    for x, y, z, low, wide in ((.17, .40, .05, .52, .10), (-.17, .30, .05, .56, .09), (.04, .44, -.18, .60, .09), (.10, .20, .15, .50, .08)): shard(m, r, lean((x, y, z)), lean((x * 1.25, y - low, z * 1.2)), wide, blunt=.7)
    return m


# --- Beams and bounces ------------------------------------------------------

def beam(m, sheet, a, b, core, glow, dark):
    r = sheet.region(48, 16, core)
    for x in (0, 24): r.fill(glow, x, 0, x + 6, 16).fill(glow, x + 18, 0, x + 24, 16)
    long = hypot(*sub(b, a))
    m.lathe([(.085, 0), (.085, long)], r, 8, move=aim(a, b))
    place = aim(a, b)
    burst = [(sin(pi * i / 8) * (.12 if i % 2 else .27), cos(pi * i / 8) * (.12 if i % 2 else .27)) for i in range(16)]
    for color, size, z in ((dark, 1, -.05), (glow, .74, .0), (WHITE, .42, .05)):
        for facing in (0, 90):  # A star from the front and from the side.
            m.plate([(x * size, y * size) for x, y in burst], .05, color, paired(turned(0, facing, 0, at=a), lambda p, z=z: (p[0], p[1], p[2] + z)), INK * .7 if size == 1 else 0)


@spell
def flame_beam():
    """Chili Beam."""
    m, sheet = kit()
    pepper(m, sheet, turned(0, 0, -8, at=(-.24, -.22, 0)))
    beam(m, sheet, (.22, .34, 0), (.84, .70, 0), "#ffe27a", "#f58a1f", "#d8431a")
    return m


@spell
def storm_beam():
    """Shock Beam."""
    m, sheet = kit()
    squirt(m, sheet, "#f0b41e", paired(turned(0, 0, -42, at=(-.32, -.28, 0)), scaled(.98)))
    beam(m, sheet, (.13, .22, 0), (.84, .76, 0), "#fffce0", "#ffe23c", "#e0a010")
    return m


@spell
def ricochet():
    """Pinball Pretzel."""
    m, sheet = kit()
    lean = paired(turned(0, 0, -18, at=(.08, .06, 0)), scaled(.92))
    half = [(-.32, -.56, .15, .10), (-.22, -.34, .14, .115), (-.04, -.04, .10, .12), (.16, .22, .02, .125), (.36, .46, 0, .13), (.60, .42, 0, .14), (.72, .10, 0, .15), (.56, -.26, 0, .16), (.28, -.46, 0, .165)]
    path = half + [(0, -.52, 0, .17)] + [(-x, y, -z if i < 4 and i > 1 else z, r) for i, (x, y, z, r) in reversed(list(enumerate(half)))]
    m.tube(path, skin(sheet, "#b8661f", (40, 128), spots=18, marks=14), 8, 2, move=lean)
    spots = spline(path, 2)
    salt(m, [lean((x + r * .2 * (-1) ** i, y + r * .25 * (i % 3 - 1), z + r * .95)) for i, (x, y, z, r) in enumerate(spots) if i % 2 and 3 < i < len(spots) - 3], .06)
    m.plate([(-.30, -.10), (-.86, -.36), (-.62, -.38), (-.92, -.62), (-.60, -.58), (-.74, -.84), (-.34, -.66), (.06, -.48)], .10, "#ffd428", lambda p: (p[0], p[1], p[2] - .26))
    return m


@spell
def tide_bounce():
    """Brine Ball."""
    m, sheet = kit()
    r = sheet.region(96, 56, BLUE).blotches(3, 9, "#56b8f0", 6).blotches(7, 7, "#1c74bc", 5).oval(36, 13, 7, 4, WHITE, 0, -20).oval(28, 22, 2.4, 2.4, WHITE).creases(4, 4, 9, 2)
    shade(r, 0, 96, .22, y0=40)
    m.ball((0, .10, 0), .46, r, 12, 9)
    link(m, [(-.20, .06, .46, .10), (.03, .14, .52, .13), (.26, .30, .42, .10)], "#cf4f34", (48, 40), 8)
    water = skin(sheet, "#46aee8", (32, 32), marks=2)
    puddle(m, (0, -.62, 0), .58, .50, water, .7, .10)
    for i in range(11):
        a = 2 * pi * i / 11 + .2
        c, s, tall = cos(a), sin(a), .14 + .11 * (i * 2 % 3)
        m.tube([(c * .34, -.58, s * .34, .15), (c * .46, -.56 + tall * .5, s * .46, .11), (c * .62, -.54 + tall, s * .62, .055), (c * .76, -.52 + tall, s * .76, .02)], water, 6, 2)
    for x, y, z, s, roll in ((-.52, .52, 0, .07, 35), (.50, .56, 0, .075, -35), (.66, .22, .1, .06, -60), (-.66, .18, .1, .055, 60)): drop(m, (x, y, z), s, "#46aee8", (0, 0, roll))
    return m


@spell
def sticky_bounce():
    """Gum Ball."""
    m, sheet = kit()
    r = sheet.region(96, 56, PINK).blotches(3, 8, "#f58cba", 6).oval(34, 13, 8, 5, WHITE, 0, -20).oval(24, 24, 2.6, 2.6, WHITE).creases(4, 4, 9, 2)
    shade(r, 0, 96, .24, y0=38)
    m.ball((-.18, .20, 0), .46, r, 12, 9)
    goo = skin(sheet, "#e45c98", (32, 32), marks=3)
    for x0, y0, z0, x1, z1 in ((.12, -.04, .16, .44, .10), (.20, .08, -.08, .56, -.08), (-.06, -.12, .06, .34, .02), (.08, -.02, -.2, .42, -.16)):
        m.tube([(x0, y0, z0, .13), (x0 * .5 + x1 * .5, -.28, z0 * .5 + z1 * .5, .05), (x1, -.58, z1, .11)], goo, 6, 3)
    puddle(m, (.44, -.64, 0), .42, .32, goo, 1.6, .09)
    return m


@spell
def discus():
    """Croissant."""
    m, sheet = kit()
    lean = turned(0, 0, -24)
    r = skin(sheet, "#c9792a", (48, 40), spots=16, marks=6)
    rows = 7
    for i in range(rows):
        # Overlapping rolls, fattest in the middle.
        k = (i - (rows - 1) / 2) / ((rows - 1) / 2)
        a, fat = k * 1.25, .36 * (1 - .70 * abs(k) ** 1.6)
        at = (sin(a) * .66, cos(a) * .52 - .34, 0)
        m.lathe([(fat * .70, -.18), (fat * 1.05, -.07), (fat * 1.0, .06), (fat * .66, .17)], r, 9, move=paired(lean, turned(0, 0, -90 - a * 57.3 + (180 if k < 0 else 0), at=at)))
    for s in (-1, 1): m.tube([(*lean((s * .60, -.16, 0)), .10), (*lean((s * .68, -.30, 0)), .07), (*lean((s * .64, -.42, 0)), .02)], r, 7)
    for s in (0, pi): m.tube([(cos(a + s) * .92, sin(a + s) * .46 * .9 + .0, 0, w) for a, w in ((.25, .008), (.7, .028), (1.2, .032), (1.7, .024), (2.1, .008))], "#f7a83a", 5, 2, INK * .7, move=turned(0, 0, -24))
    return m


@spell
def flame_volley():
    """Extra Chili."""
    m, sheet = kit()
    r = fire(sheet)
    for x, y, z, size in ((.24, .34, 0, .78), (-.34, -.20, .18, .56), (.40, -.30, .10, .56)):
        place = paired(turned(0, 0, -12, at=(x, y, z)), scaled(size))
        pepper(m, sheet, place)
        for dx, tall, bend in ((0, .62, .06), (.13, .44, .10), (-.13, .44, -.10)): tongue(m, r, (dx, 0, 0), tall, .13, (bend, 0), paired(place, turned(0, 0, 128, at=(-.34, -.32, 0))))
    return m


# --- Bombs and bursts -------------------------------------------------------

def bomb(m, r, cap, fuse="#c9a878"):
    lean = turned(0, 0, -22, about=(0, -.14, 0))
    m.ball((0, -.14, 0), .48, r, 12, 9, turn=(0, 0, -22))
    m.lathe([(.17, .28), (.185, .31), (.185, .44), (.15, .47)], metal(m.atlas, 48, 16, cap, 2), 10, move=lean)
    rope = m.atlas.region(16, 32, fuse)
    for y in range(0, 32, 6): rope.line([(0, y), (16, y + 4)], 1.8, darker(fuse, .5), smooth=1)
    m.tube([(0, .44, 0, .045), (.01, .58, 0, .045), (.07, .68, 0, .045), (.18, .72, 0, .045)], rope, 6, 2, move=lean)
    return lean((.20, .73, 0))


@spell
def flame_bomb():
    """Chili Bomb."""
    m, sheet = kit()
    x, y, z = bomb(m, beans(sheet, (112, 64)), "#4a4a5c")
    r = fire(sheet)
    for dx, dz, tall, wide, bend in ((0, 0, .46, .13, .08), (.10, .03, .30, .08, .12), (-.10, -.03, .30, .08, -.10)): tongue(m, r, (x + dx, y - .06, z + dz), tall, wide, (bend, 0))
    sauce = skin(sheet, "#c8501e", (32, 24), marks=2)
    m.ball((.10, .24, 0), (.32, .10, .32), sauce, 10, 5, turn=(0, 0, -22))
    for a, y in ((.1, -.02), (.75, -.30), (-.35, -.36), (-.9, -.10), (2.6, -.1), (3.6, -.3)): m.ball((sin(a) * .46, y, cos(a) * .46), (.10, .065, .06), "#e07a48", 7, 5, INK * .8, (0, a * 57, 30 * a))
    for a, low in ((.4, -.10), (-.5, .02), (1.5, .0), (3, -.06), (4.4, .04)): drip(m, [(sin(a) * .20 + .12, .27, cos(a) * .20, .07), (sin(a) * .38 + .04, .16, cos(a) * .38, .065), (sin(a) * .47, low, cos(a) * .47, .07)], sauce)
    return m


@spell
def frost_bomb():
    """Ice Bomb."""
    m, sheet = kit()
    r = sheet.region(112, 64, "#2f86d4").blotches(3, 9, "#4c9ee4", 5).creases(4, 5, 9, 2)
    r.poly([(0, 0), (112, 0), (112, 16)] + [(112 - i * 8, 26 if i % 2 else 14) for i in range(1, 14)] + [(0, 16)], "#e4f6fd", 1.8)
    shade(r, 0, 112, .24, y0=48)
    x, y, z = bomb(m, r, "#1f5fae")
    ice = icy(sheet)
    for i in range(8):
        a = 2 * pi * i / 8 + .3
        c, s = sin(a), cos(a)
        shard(m, ice, (c * .30, -.48, s * .30), (c * .56, -.20 + .12 * (i % 2), s * .56), .12)
    for i in range(8):
        a = 2 * pi * i / 8
        shard(m, ice, (x, y, z), (x + cos(a) * .24, y + sin(a) * .24, z + .08 * (-1) ** i), .055, INK * .8)
    return m


@spell
def rot_bomb():
    """Rot Bomb."""
    m, sheet = kit()
    r = sheet.region(112, 64, "#5a6428").blotches(3, 12, "#6e7a30", 5).creases(4, 6, 9, 2)
    r.poly([(0, 0), (112, 0), (112, 20)] + [(112 - i * 8, 32 + (i * 7) % 9 if i % 2 else 18) for i in range(1, 14)] + [(0, 20)], SLIME, 1.8)
    r.blotches(5, 7, "#7ea02c", 4, box=(6, 6, 106, 16)).oval(30, 48, 5, 5, SLIME, 1.8).oval(70, 50, 4, 4, SLIME, 1.8)
    x, y, z = bomb(m, r, "#4a5020", "#7a8a34")
    for a, low in ((.3, -.36), (-.5, -.16), (1.3, -.28), (2.7, -.30), (4.3, -.2)): drip(m, [(sin(a) * .34, .20, cos(a) * .34, .08), (sin(a) * .46, .06, cos(a) * .46, .075), (sin(a) * .51, -.14, cos(a) * .51, .06), (sin(a) * .50, low, cos(a) * .50, .075)], SLIME)
    for dx, dy, dz, s in ((0, 0, 0, .085), (.20, .14, .05, .075), (.22, -.14, .1, .055), (-.24, .10, 0, .045), (-.42, -.02, .1, .035)): m.ball((x + dx, y + dy, z + dz), s, "#b6da4c", 7, 5, INK * .8)
    return m


@spell
def storm_bomb():
    """Shock Bomb."""
    m, sheet = kit()
    r = sheet.region(112, 64, "#f2b81c").blotches(3, 9, "#ffd44c", 5)
    jag = lambda y, h: [(i * 8, y + (h if i % 2 else -h)) for i in range(15)]
    r.poly(jag(28, 5) + jag(42, 5)[::-1], "#fff0a0", 1.8).poly([(0, 64), *jag(48, 5), (112, 64)], "#a87410", 1.8)
    r.oval(40, 14, 5, 3, WHITE).creases(4, 4, 9, 2)
    x, y, z = bomb(m, r, "#d8960c")
    zap(m, (x - .02, y - .06, 0), (x + .34, y + .36, 0), .13), zap(m, (x - .10, y + .04, .05), (x - .30, y + .32, .05), .085), zap(m, (x + .08, y - .08, .05), (x + .40, y - .18, .05), .085)
    return m


@spell
def flame_on_hit():
    """Jalapeño Popper."""
    m, sheet = kit()
    lean = turned(0, 0, 26, at=(0, -.24, 0))
    green = skin(sheet, "#3f8a2a", (64, 64), marks=6)
    m.tube([(-.74, .06, 0, .05), (-.58, -.02, 0, .17), (-.20, -.08, 0, .25), (.24, -.06, 0, .24), (.52, .04, 0, .16), (.60, .08, 0, .09)], green, 9, 2, move=lean)
    m.tube([(.58, .08, 0, .06), (.72, .12, 0, .05), (.80, .06, 0, .06)], "#2f6c20", 6, move=lean)
    cheese = sheet.region(64, 40, "#f6d98c").blotches(4, 12, "#fdeebc", 5).blotches(7, 7, "#dcb258", 4).creases(3, 4, 8, 2)
    m.ball(lean((-.06, .12, .05)), (.52, .19, .22), cheese, 12, 7, turn=(0, 0, 26), lump=lambda p: 1 + .08 * sin(9 * p[0]) + .05 * sin(8 * p[2]))
    for x, y, z in ((-.32, .24, .14), (-.06, .30, .10), (.20, .26, .14), (.06, .20, .22)): m.ball(lean((x, y, z)), (.085, .06, .07), "#8e2c1c", 6, 4, INK * .8, (0, 40 * x, 26))
    drip(m, [(*lean((-.02, .10, .24)), .08), (*lean((.02, -.08, .30)), .07), (*lean((-.02, -.24, .30)), .075)], cheese)
    r = fire(sheet)
    for x, tall, wide, bend in ((-.30, .52, .13, -.10), (-.06, .82, .17, .10), (.20, .70, .15, -.08), (.38, .44, .10, .10)): tongue(m, r, lean((x, .08, -.14)), tall, wide, (bend, 0))
    return m


@spell
def frost_on_hit():
    """Chill Burst."""
    m, sheet = kit()
    r = icy(sheet)
    for i, (a, long, z) in enumerate(((58, .80, .10), (122, .84, -.12), (172, .62, .14), (238, .84, .12), (316, .92, -.10), (8, .58, -.16), (90, .44, .22), (274, .44, -.2))):
        a *= pi / 180
        shard(m, r, (cos(a) * .04, sin(a) * .04, 0), (cos(a) * long, sin(a) * long, z), .125, blunt=.3)
    for s in (-1, 1): shard(m, r, (0, 0, .04 * s), (.12, .10, .62 * s), .12, blunt=.3)
    m.ball((0, 0, 0), .14, "#dff6fd", 7, 5)
    for a, long, size in ((88, .74, .06), (145, .82, .05), (200, .84, .055), (30, .80, .05), (346, .80, .055), (282, .80, .06), (214, .62, .04)):
        a *= pi / 180
        shard(m, r, (cos(a) * long, sin(a) * long, .05), (cos(a) * (long + size * 3), sin(a) * (long + size * 3), .05), size, INK * .8)
    return m



# --- Traps ------------------------------------------------------------------

def trap(m, sheet, color, tooth):
    tip = turned(16, 0, 0, at=(0, -.12, 0))
    r = sheet.region(24, 128, color).blotches(3, 14, lighter(color, .16), 4).creases(5, 14, 8, 2)
    shade(r, 0, 8, .3)
    round_ = lambda a, k=1: (cos(a) * .64 * k, sin(a) * .54 * k)
    ring = []
    for i in range(20):
        x, z = round_(pi / 2 + 2 * pi * i / 20)
        ring.append((x, 0, z, .115))
    m.tube(ring, r, 6, closed=True, move=tip, squash=.42)
    for i in range(18):
        a = 2 * pi * (i + .5) / 18
        (x, z), (u, v) = round_(a), round_(a, .93)
        m.lathe([(.105, 0), (0, .30)], tooth, 4, INK * .8, paired(tip, aim((x, .06, z), (u, .38, v))))
    pan = metal(sheet, 48, 24, lighter(color, .12), 2)
    m.lathe([(.20, -.02), (.24, .02), (.24, .07), (.19, .10)], pan, 8, move=tip)
    m.tube([(*tip((.12, .0, .10)), .04), (*tip((.34, -.02, .36)), .04)], darker(color, .2), 5)
    spring = paired(tip, aim((.16, -.02, .60), (.60, .02, .36)))
    m.lathe([(.10, 0), (.10, .46)], pan, 8, move=spring)
    for y in (0, .40): m.lathe([(.13, y), (.14, y + .02), (.14, y + .08), (.13, y + .10)], darker(color, .18), 8, move=spring)
    return tip


@spell
def kinetic_trap():
    """Snap Trap."""
    m, sheet = kit()
    trap(m, sheet, "#8d93a5", "#c9ceda")
    return m


@spell
def flame_trap():
    """Chili Trap."""
    m, sheet = kit()
    tip = trap(m, sheet, "#c42a20", "#e2503a")
    r = fire(sheet)
    for i in range(11):
        a = pi * (.92 + 1.16 * i / 10)
        tongue(m, r, tip((cos(a) * .72, -.04, sin(a) * .60)), .44 + .22 * (i * 2 % 3), .13, (.09 * (-1) ** i, 0))
    return m


@spell
def sticky_trap():
    """Sticky Trap."""
    m, sheet = kit()
    tip = trap(m, sheet, "#8d93a5", "#f191bc")
    goo = skin(sheet, PINK, (24, 128), spots=16, marks=10)
    ring = []
    for i in range(24):
        a = pi / 2 + 2 * pi * (i + 6) / 24
        if .5 < (a % (2 * pi)) < 1.25: continue  # The spring stays bare.
        ring.append((cos(a) * .64, .06 + .03 * (i % 2), sin(a) * .54, .125 + .025 * (i % 2)))
    m.tube(ring, goo, 7, move=tip)
    for a, low in ((1.95, -.40), (2.6, -.24), (.25, -.30), (-.5, -.20), (4, -.2)):
        x, y, z = tip((cos(a) * .72, 0, sin(a) * .62)); drip(m, [(x * .95, y + .06, z * .95, .08), (x, y - .06, z, .075), (x, low - .04, z, .06)], goo)
    return m


# --- Things that stand there --------------------------------------------------

@spell
def sentry():
    """Condiment Cart."""
    m, sheet = kit()
    steel = metal(sheet, 144, 32, "#b4bac8", 6)
    block(m, (.86, .36, .52), steel, (48, 48, 48), move=turned(at=(.04, -.24, 0)))
    block(m, (1.0, .08, .64), steel, (48, 48, 48), move=turned(at=(.04, -.03, 0)))
    for x in (-.34, .42):
        for z in (-.24, .24): m.tube([(x, 0, z, .028), (x, .46, z, .028)], "#9aa0b2", 5, line=INK * .8)
    roof = sheet.region(144, 32, "#f4b52e")
    for x in range(0, 144, 24): roof.fill("#c8281e", x, 0, x + 12, 32)
    for x in range(0, 145, 12): roof.line([(x, 0), (x, 32)], 1.6, BLACK, smooth=1)
    block(m, (1.10, .24, .76), roof, (48, 48, 48), .62, turned(at=(.04, .58, 0)))
    for i in range(4):
        x, color = -.375 + i * .277, "#f4b52e" if i % 2 else "#c8281e"
        for z in (-.38, .38): m.ball((x, .455, z), (.135, .085, .035), color, 7, 5, INK * .8)
    for i in range(3):
        for x in (-.51, .59): m.ball((x, .455, -.25 + .25 * i), (.035, .085, .12), "#f4b52e" if i % 2 else "#c8281e", 7, 5, INK * .8)
    for x, color in ((-.12, "#c8261e"), (.20, "#f0b41e")): squirt(m, sheet, color, scaled(.50, (x, .19, .04)))
    for z in (-.33, .33):
        m.lathe([(.10, -.045), (.22, -.045), (.24, -.02), (.24, .02), (.22, .045), (.10, .045)], IRON, 12, move=turned(90, 0, 0, at=(-.18, -.52, z)))
        m.lathe([(.13, -.06), (.13, .06)], "#c4cad6", 9, INK * .8, turned(90, 0, 0, at=(-.18, -.52, z)))
        m.lathe([(.04, -.08), (.04, .08)], IRON, 6, line=0, move=turned(90, 0, 0, at=(-.18, -.52, z)))
        m.lathe([(.09, -.035), (.09, .035)], IRON, 9, INK * .8, turned(90, 0, 0, at=(.34, -.66, z * .7)))
        m.tube([(.34, -.40, z * .7, .03), (.34, -.62, z * .7, .03)], STEEL, 5, line=INK * .8)
    m.tube([(-.42, -.06, -.2, .035), (-.62, .02, -.2, .035), (-.70, .02, -.1, .04), (-.70, .02, .1, .04), (-.62, .02, .2, .035), (-.42, -.06, .2, .035)], "#8d93a5", 6)
    return m


@spell
def flame_deployable():
    """Chili Pot."""
    m, sheet = kit()
    pot(m, sheet, turned(at=(0, -.24, 0)), CHILI, .52, .38, (112, 48))
    stew = beans(sheet, (96, 40))
    m.lathe([(.48, .12), (.42, .24), (.26, .36), (.08, .44)], stew, 11, wobble=lambda a, y: 1 + .06 * sin(5 * a + 9 * y))
    for x, y, z, roll in ((-.26, .28, .24, 30), (.18, .30, .28, -20), (.30, .28, -.10, 50), (-.06, .42, .06, 10), (-.36, .24, -.06, 80), (.02, .30, .34, 60)): m.ball((x, y, z), (.10, .06, .07), "#c2482c", 7, 5, INK * .8, (0, roll, 0))
    for a, low, wide in ((.45, -.30, .09), (.85, -.12, .075), (.12, -.10, .07), (3.4, -.2, .08)):
        c, s = sin(a), cos(a); drip(m, [(c * .44, .20, s * .44, wide), (c * .56, .18, s * .56, wide), (c * .59, .06, s * .59, wide * .9), (c * .57, low, s * .57, wide)], stew)
    wisp(m, -.20, .50, .7, "#f4ead6"), wisp(m, .14, .54, .9, "#f4ead6")
    return m


@spell
def frost_deployable():
    """Ice Box."""
    m, sheet = kit()
    blue = sheet.region(144, 40, "#2463c4").blotches(4, 10, "#3a7cdc", 5).creases(5, 8, 9, 2)
    shade(blue, 48, 96, .25), light(blue, 6, 11, .5)
    white = sheet.region(144, 16, "#f0f1ec").creases(3, 4, 7, 1.8)
    shade(white, 48, 96, .14)
    block(m, (1.0, .50, .62), blue, (48, 48, 48), 1.06, turned(at=(0, -.34, 0)))
    block(m, (1.14, .12, .76), white, (48, 48, 48), move=turned(at=(0, -.06, 0)))
    block(m, (.98, .03, .60), sheet.region(48, 16, "#5cb8e4"), (16, 16, 16), move=turned(at=(0, .01, 0)), line=0)
    ice = sheet.region(72, 24, "#9adcf4").blotches(4, 7, "#e2f7fd", 5).creases(3, 4, 7, 1.8)
    shade(ice, 24, 48, .22), light(ice, 48, 72, .5)
    for i, (x, y, z) in enumerate(((-.34, .08, .14), (-.08, .09, .17), (.18, .08, .15), (.38, .07, .10), (-.22, .10, -.12), (.06, .12, -.10), (.32, .10, -.14), (-.06, .24, .02), (.18, .23, .02), (-.28, .22, .06))):
        block(m, (.22, .20, .22), ice, (24, 24, 24), .92, turned(12 * (-1) ** i, 34 * i, 10 * (i % 3 - 1), at=(x, y, z)), line=INK * .8)
    lid = turned(-14, 0, 0, at=(0, .0, -.36))
    block(m, (1.14, .72, .14), white, (48, 48, 48), move=paired(lid, turned(at=(0, .38, -.04))))
    block(m, (.90, .50, .04), sheet.region(48, 32, "#7fb8e4").creases(4, 3, 8, 2), (16, 16, 16), move=paired(lid, turned(at=(0, .38, .04))), line=INK * .6)
    for s in (-1, 1): m.tube([(s * .52, -.16, -.16, .035), (s * .68, -.26, -.15, .04), (s * .68, -.26, .15, .04), (s * .52, -.16, .16, .035)], "#f0f1ec", 6)
    return m


# --- Strikes ----------------------------------------------------------------

@spell
def kinetic_strike():
    """Tenderizer."""
    m, sheet = kit()
    lean = turned(0, 0, -38, at=(-.02, -.04, 0))
    grip = skin(sheet, "#c07a34", (40, 64), marks=6)
    m.tube([(0, -.92, 0, .08), (0, -.86, 0, .12), (0, -.55, 0, .105), (0, -.10, 0, .075), (0, .30, 0, .075)], grip, 8, move=lean)
    head = metal(sheet, 144, 48, "#a4aabb", 8)
    block(m, (.62, .44, .44), head, (48, 48, 48), move=paired(lean, turned(at=(-.02, .42, 0))))
    for s in (-1, 1):
        for i in range(3):
            for j in range(3):
                a = (s * .31 - .02, .28 + .14 * i, -.14 + .14 * j)
                m.lathe([(.095, 0), (0, .17)], "#d4d8e2", 4, INK * .7, paired(lean, aim(a, add(a, (s, 0, 0)))))
    glint(m, .16, .52, .4, .11)
    return m


def rubble(m, sheet, color, ring=.44, count=8, low=-.62):
    r = skin(sheet, color, (32, 32), marks=5)
    for i in range(count):
        a = 2 * pi * i / count + .3
        size = .13 + .05 * (i * 2 % 3)
        m.lathe([(size, -.05), (size * .9, .05), (size * .3, .10)], r, 5, move=turned(20 * cos(a), 40 * i, -20 * sin(a), at=(cos(a) * ring, low, sin(a) * ring * .8)))
    for i, (x, y, z) in enumerate(((-.60, -.28, .1), (.56, -.34, .1), (-.36, -.40, .3), (.70, -.10, -.1), (.34, -.40, .32))): m.lathe([(.05, -.04), (.075, 0), (.03, .06)], r, 5, INK * .8, turned(30 * i, 50 * i, 20, at=(x, y, z)))


@spell
def storm_strike():
    """Shock Strike."""
    m, sheet = kit()
    zap(m, (.18, .86, 0), (.0, -.62, 0), .40, thick=.22)
    rubble(m, sheet, "#7c5a44")
    zap(m, (-.40, .12, .08), (-.24, -.40, .08), .11), zap(m, (.58, .16, .08), (.30, -.36, .08), .11)
    return m


@spell
def frost_strike():
    """Ice Strike."""
    m, sheet = kit()
    r = icy(sheet)
    lean = turned(0, 0, -52, at=(-.12, .30, 0))
    grip = sheet.region(24, 64, "#2463c4")
    for y in range(4, 64, 9): grip.line([(0, y), (24, y + 3)], 2.2, "#123a80", smooth=1)
    m.tube([(0, .20, 0, .085), (0, .92, 0, .085), (0, .96, 0, .12), (0, 1.04, 0, .12)], grip, 7, move=lean)
    m.lathe([(.22, -.40), (.36, -.24), (.36, .20), (.24, .36)], r, 6, move=paired(turned(0, 0, 38, at=(-.12, .30, 0)), turned(0, 24, 0)))
    for i in range(12):
        a = 2 * pi * i / 12
        long = .74 if i % 2 else .48
        shard(m, r, (cos(a) * .06, -.62, sin(a) * .06), (cos(a) * long, -.56 + .20 * (i % 3), sin(a) * long * .85), .10)
    for x, y, z in ((-.62, -.10, .1), (.52, -.16, .1), (.70, .06, 0), (-.74, -.30, 0)): shard(m, r, (x, y - .09, z), (x + .04, y + .10, z), .06, INK * .8, .2)
    glint(m, -.30, .62, .4, .13)
    return m


def skull(m, sheet, move, bone="#e8d9b4"):
    r = skin(sheet, bone, (64, 48), marks=5)
    place = lambda *at: paired(move, turned(at=at))
    m.lathe([(.20, -.30), (.36, -.20), (.42, .02), (.37, .24), (.20, .38), (.06, .41)], r, 11, move=move)
    jaw = sheet.region(72, 32, bone)
    for x in range(4, 72, 7): jaw.line([(x, 12), (x, 32)], 2.2, BLACK, smooth=1)
    block(m, (.46, .26, .34), jaw, (24, 24, 24), 1.10, place(0, -.34, .14))
    for s in (-1, 1):
        dark = paired(move, turned(0, 20 * s, 0, at=(s * .165, -.03, .37)))
        m.plate([(-.12, .10 if s < 0 else .02), (.12, .02 if s < 0 else .10), (.11, -.10), (-.02, -.15), (-.11, -.10)], .05, BLACK, dark, 0, 2)
    m.plate([(0, .07), (.055, -.05), (-.055, -.05)], .05, BLACK, place(0, -.18, .37), 0)


@spell
def frost_control():
    """Flash Freeze: somebody did not get away."""
    m, sheet = kit()
    skull(m, sheet, turned(6, 8, -6, at=(0, .12, 0)), "#dfeaf0")
    r = icy(sheet)
    for a, out, tall, wide in ((.35, .50, .62, .17), (1.1, .50, .84, .19), (1.9, .48, .98, .19), (2.7, .46, 1.12, .20), (3.6, .46, 1.10, .20), (4.4, .48, .96, .19), (5.2, .50, .86, .18), (5.95, .52, .56, .17)):
        c, s = sin(a), cos(a)
        shard(m, r, (c * out * .72, -.72, s * out * .72), (c * out * 1.22, -.72 + tall, s * out * 1.22), wide, blunt=.8)
    for a, out, tall in ((.0, .60, .34), (.8, .70, .30), (1.6, .68, .40), (4.8, .68, .38), (5.6, .70, .30), (3.1, .64, .4)):
        c, s = sin(a), cos(a)
        shard(m, r, (c * out * .8, -.72, s * out * .8), (c * out * 1.15, -.72 + tall, s * out * 1.15), .12, blunt=.8)
    cap = sheet.region(48, 16, "#f2fbff").blotches(4, 5, "#b8e2f2", 4)
    m.ball((.02, .50, 0), (.27, .09, .27), cap, 10, 5, turn=(6, 0, -6), lump=lambda p: 1 + .08 * sin(9 * p[0]) + .06 * sin(8 * p[2]))
    glint(m, .52, .52, .4, .13)
    return m


@spell
def sticky_control():
    """Sticky Situation."""
    m, sheet = kit()
    arms = ((20, .70, 13), (72, .50, 9), (112, .80, 10), (160, .58, 9), (212, .82, 11), (262, .56, 9), (312, .84, 11))
    edge = []
    for (a, long, wide), (b, _, _) in zip(arms, arms[1:] + ((380, 0, 0),)):
        for turn, k in ((-wide * .8, .62), (-wide, .86), (0, 1), (wide, .86), (wide * .8, .62)): edge.append((cos((a + turn) * pi / 180) * long * k, sin((a + turn) * pi / 180) * long * k))
        mid = (a + b) / 2 * pi / 180
        edge.append((cos(mid) * .30, sin(mid) * .30))
    r = sheet.region(100, 116, PINK).blotches(4, 10, "#f58cba", 6).blotches(8, 7, "#cc4c88", 4).creases(6, 6, 10, 2)
    r.oval(64, 30, 9, 4, WHITE, 0, -30).oval(34, 44, 5, 3, WHITE, 0, -30)
    shade(r, 0, 100, .25, y0=100)
    slab(m, spline(edge, 2, True), .13, r, 100 / 116, .05)
    m.ball((.0, .0, .06), (.30, .27, .16), r, 10, 6, line=0)
    for x, y, s, roll in ((.10, .74, .07, -10), (-.74, -.02, .06, 90), (.72, -.16, .06, -90), (-.18, -.76, .07, 170)): drop(m, (x, y, 0), s, PINK, (0, 0, roll))
    return m


@spell
def tornado():
    """Meat Grinder."""
    m, sheet = kit()
    steel = metal(sheet, 96, 40, "#a9afc0", 6)
    m.lathe([(.13, .0), (.15, .18), (.32, .40), (.35, .42), (.35, .48), (.30, .49)], steel, 11, move=turned(at=(-.12, .10, 0)))
    mince = skin(sheet, "#cf3e38", (40, 32), marks=5)
    for x, y, z in ((-.30, .62, .10), (-.12, .64, .18), (.06, .62, .10), (-.22, .62, -.12), (.0, .63, -.14), (-.12, .76, .02), (-.26, .72, .0), (.03, .73, .02)): m.ball((x, y, z), (.12, .10, .12), mince, 7, 5, INK * .9)
    face = turned(0, -20, 0)
    m.lathe([(.16, -.44), (.20, -.38), (.20, .24), (.29, .28), (.29, .42), (.24, .44)], steel, 11, move=paired(face, turned(0, 0, -90, at=(-.06, .06, 0))))
    for i in range(7):
        a = 2 * pi * i / 6
        k = .15 if i < 6 else 0
        m.lathe([(.042, .43), (.042, .455)], BLACK, 6, line=0, move=paired(face, turned(0, 0, -90, at=(-.06, .06 + cos(a) * k, sin(a) * k))))
    for i in range(6):
        z, y = -.15 + .06 * i, .04 + .10 * (i % 2)
        m.tube([(*face((.36, y, z)), .045), (*face((.50, y - .04, z)), .05), (*face((.56 + .02 * (i % 3), -.22, z)), .045), (*face((.54, -.52, z * 1.2)), .05)], mince, 5, 2, INK * .8)
    for i in range(3): m.tube([(*face((.52 + cos(a) * (.24 - .06 * i), -.66 + .08 * i, sin(a) * (.22 - .05 * i))), .065) for a in (2 * pi * n / 9 for n in range(9))], mince, 5, closed=True)
    m.lathe([(.26, -.72), (.24, -.64), (.10, -.56), (.09, -.10)], steel, 8, move=turned(at=(-.12, 0, 0)))
    m.tube([(*face((-.46, .06, 0)), .05), (*face((-.60, .06, 0)), .05), (*face((-.60, -.10, .05)), .045), (*face((-.60, -.34, .10)), .05)], "#8d93a5", 6)
    grip = turned(0, 0, 90, at=face((-.60, -.34, .10)))
    m.lathe([(.05, -.02), (.08, .02), (.075, .24), (.05, .28)], skin(sheet, "#b82a22", (32, 24), marks=2), 8, move=grip)
    return m


# --- Things that pour -------------------------------------------------------

@spell
def squeeze_bottle():
    """Squeeze Bottle."""
    m, sheet = kit()
    squirt(m, sheet, "#cc281e", paired(turned(0, 0, -142, at=(-.30, .26, 0)), scaled(1.10)))
    r = skin(sheet, "#cc281e", (32, 32), marks=2)
    m.tube([(.06, -.20, 0, .05), (.18, -.34, .02, .06), (.24, -.48, .05, .06), (.16, -.58, .10, .08)], r, 6, 2)
    m.tube([(.12, -.62, .06, .11), (-.16, -.63, .20, .13), (-.40, -.63, .10, .12), (-.24, -.63, -.10, .12), (.16, -.63, -.14, .13), (.52, -.63, -.02, .13), (.70, -.63, .10, .07)], r, 7, 3, squash=.6)
    for x, y, z, s, roll in ((.56, -.28, 0, .07, -40), (.74, -.42, .05, .05, -60), (.46, -.10, 0, .045, -20)): drop(m, (x, y, z), s, "#cc281e", (0, 0, roll))
    return m


@spell
def nacho_pump():
    """Nacho Pump."""
    m, sheet = kit()
    steel = metal(sheet, 144, 40, "#a9afc0", 5)
    steel.fill("#f0dfb8", 8, 5, 40, 37).line([(8, 5), (40, 5), (40, 37), (8, 37), (8, 5)], 1.6, BLACK, smooth=1)
    steel.poly([(14, 12), (36, 15), (22, 32)], "#f2a81e", 1.8).oval(22, 18, 2, 2, "#c4721a").oval(28, 18, 1.6, 1.6, "#c4721a").oval(22, 25, 1.6, 1.6, "#c4721a")
    block(m, (1.02, .52, .66), steel, (48, 48, 48), 1.08, turned(at=(0, -.36, 0)))
    rim = metal(sheet, 72, 12, "#c4cad6", 0)
    block(m, (1.18, .09, .80), rim, (24, 24, 24), move=turned(at=(0, -.08, 0)))
    cheese = skin(sheet, "#f4ac22", (48, 48), marks=5)
    m.ball((.26, -.02, 0), (.31, .15, .31), cheese, 11, 6, lump=lambda p: 1 + .08 * sin(7 * p[0]) + .06 * sin(8 * p[2]))
    m.ball((.30, .10, 0), (.17, .10, .17), cheese, 9, 5)
    pump = metal(sheet, 48, 24, "#a9afc0", 2)
    m.lathe([(.17, -.06), (.17, .16), (.09, .20), (.08, .44), (.16, .46), (.17, .58), (.13, .62)], pump, 10, move=turned(at=(-.28, 0, 0)))
    m.tube([(-.28, .52, 0, .055), (.02, .54, 0, .055), (.22, .50, 0, .055), (.30, .38, 0, .055)], pump, 7, 2)
    m.tube([(.30, .38, 0, .06), (.31, .20, 0, .065), (.30, .06, 0, .10)], cheese, 7)
    drip(m, [(.38, .02, .28, .10), (.39, -.04, .43, .09), (.39, -.18, .45, .08), (.38, -.38, .43, .085)], cheese), drip(m, [(.20, .0, .28, .07), (.20, -.05, .43, .07), (.20, -.14, .44, .06)], cheese)
    return m


@spell
def busted_keg():
    """Busted Keg."""
    m, sheet = kit()
    lean = paired(turned(0, 18, -12, at=(-.04, .16, 0)), turned(0, 0, 90))
    r = sheet.region(128, 72, "#7c4424").blotches(3, 14, "#925430", 5).blotches(7, 9, "#5c2f16", 4)
    for x in range(0, 128, 13): r.line([(x, 0), (x, 72)], 2, BLACK, smooth=1)
    light(r, 40, 46, .3), shade(r, 80, 128, .2)
    m.lathe([(.38, -.60), (.46, -.30), (.49, 0), (.46, .30), (.38, .60)], r, 12, move=lean)
    lid = sheet.region(64, 24, "#99603a").creases(4, 5, 8, 2)
    for y in (-.61, .61): m.lathe([(.31, y - .02), (.31, y + .02)], lid, 11, INK * .6, lean)
    hoop = metal(sheet, 64, 12, "#a9afc0", 0)
    for y, wide in ((-.36, .465), (.36, .465), (-.58, .405), (.58, .405)): m.lathe([(wide, y - .05), (wide + .02, y - .04), (wide + .02, y + .04), (wide, y + .05)], hoop, 12, move=lean)
    water = skin(sheet, "#46aee8", (32, 48), marks=3)
    m.plate([(sin(pi * i / 6) * (.23 if i % 2 else .14), cos(pi * i / 6) * (.23 if i % 2 else .14)) for i in range(12)], .04, BLACK, lambda p: (p[0] + .02, p[1] + .06, p[2] + .46), INK * .5)
    for x, wide in ((-.07, .09), (.05, .11), (.15, .08)): m.tube([(x, .06, .42, wide * .8), (x * 1.2, .04, .60, wide), (x * 1.5, -.22, .70, wide), (x * 1.7, -.58, .72, wide * 1.3)], water, 6, 2)
    puddle(m, (.06, -.62, .46), .66, .40, water, .4, .08)
    for x, y, s, roll in ((-.30, -.24, .06, 30), (.40, -.20, .06, -30)): drop(m, (x, y, .74), s, "#46aee8", (0, 0, roll))
    return m


@spell
def backsplash():
    """Backsplash: hot grease sliding out of a tipped skillet."""
    m, sheet = kit()
    lean = turned(38, 0, -30, at=(-.10, .22, 0))
    r = metal(sheet, 96, 24, "#3f4150", 5)
    # The wall is a ring and the floor a disc, so it is really hollow.
    m.lathe([(.44, -.13), (.52, -.09), (.55, .02), (.50, .02), (.46, -.06)], r, 14, move=lean)
    m.tube([(sin(2 * pi * i / 16) * .55, .05, cos(2 * pi * i / 16) * .55, .05) for i in range(16)], r, 6, closed=True, move=lean)
    m.tube([(*lean((-.52, .02, 0)), .06), (*lean((-.72, .06, 0)), .07), (*lean((-1.12, .10, 0)), .085), (*lean((-1.20, .10, 0)), .06)], skin(sheet, WOOD, (32, 48), marks=4), 7)
    grease = sheet.region(64, 48, "#f0a81e").blotches(4, 12, "#ffd052", 6).blotches(7, 7, "#d07c12", 4).oval(18, 12, 6, 4, WHITE).creases(5, 3, 8, 2)
    m.lathe([(.42, -.02), (.40, .03)], grease, 14, INK * .5, paired(lean, turned(at=(.07, 0, .04))))
    for z, dx, low, wide in ((-.04, .10, -.50, .13), (.14, .02, -.62, .15), (.30, -.10, -.46, .12)):
        p, q = lean((.30, .05, z)), lean((.56, .10, z * 1.1 + .06))
        m.tube([(*p, wide * .8), (*q, wide), (q[0] + dx * .6 + .06, q[1] - .20, q[2] + .10, wide * .85), (q[0] + dx + .06, low, q[2] + .10, wide)], grease, 7, 2)
    puddle(m, (.42, -.66, .44), .46, .34, grease, 2.6, .08)
    for x, y, z, s, roll in ((.80, .10, .2, .075, -40), (.66, .34, .1, .06, -20), (.92, -.20, .2, .06, -60), (.44, .46, .1, .045, -5)): drop(m, (x, y, z), s, "#f8bc34", (0, 0, roll))
    return m


# --- Kitchen ----------------------------------------------------------------

@spell
def roller():
    """Roller Grill."""
    m, sheet = kit()
    steel = metal(sheet, 144, 40, "#a9afc0", 5)
    steel.fill("#cc2a20", 16, 16, 24, 27).line([(16, 16), (24, 16), (24, 27), (16, 27), (16, 16)], 1.6, BLACK, smooth=1).oval(31, 21, 3, 4, "#f08a24", 1.6).oval(40, 21, 3, 4, "#f4c62c", 1.6)
    block(m, (1.10, .30, .74), steel, (48, 48, 48), move=turned(at=(0, -.38, 0)))
    side = metal(sheet, 72, 32, "#8d93a5", 3)
    for s in (-1, 1):
        m.plate([(-.40, -.54), (.40, -.54), (.40, -.18), (.26, -.10), (-.26, .26), (-.40, .26)], .08, side, lambda p, s=s: (s * .58 + p[2] - .04, p[1], p[0]))
        for z in (-.28, .28): m.lathe([(.06, -.62), (.06, -.52)], IRON, 7, INK * .7, turned(at=(s * .46, 0, z)))
    bar = metal(sheet, 24, 32, "#c4cad6", 0)
    for i in range(4):
        z, y = .28 - .18 * i, -.15 + .10 * i
        m.tube([(-.56, y, z, .06), (.56, y, z, .06)], bar, 7, line=INK * .8)
    def marks(r):  # Grill marks on the outside of each, not bands round it.
        for i in range(4):
            for x in (6, 34): r.line([(x, 14 + i * 13), (x + 13, 9 + i * 13)], 3, "#5a1a0a", smooth=1)
    for i in range(3):
        z, y = .20 - .18 * i, .02 + .10 * i
        link(m, [(-.38, y, z, .09), (-.18, y, z, .115), (.18, y, z, .115), (.38, y, z, .09)], "#dc6236", (56, 64), 8, False, paint=marks)
        for s in (-1, 1): m.ball((s * .42, y, z), (.05, .07, .07), "#a83c1c", 6, 4, INK * .7)
    for x, s in ((-.26, .75), (.02, .95), (.30, .75)): wisp(m, x, .40, s, "#f4ead6")
    return m


@spell
def fryer():
    """The Vat."""
    m, sheet = kit()
    steel = metal(sheet, 144, 40, "#a9afc0", 4)
    steel.oval(24, 20, 9, 11, "#cc2a20", 2).line([(24, 20), (29, 12)], 2.6, WHITE, smooth=1)
    block(m, (1.02, .50, .80), steel, (48, 48, 48), 1.06, turned(at=(0, -.40, 0)))
    block(m, (1.18, .10, .94), metal(sheet, 72, 12, "#c4cad6", 0), (24, 24, 24), move=turned(at=(0, -.12, 0)))
    oil = sheet.region(72, 24, "#f0a81e").blotches(4, 14, "#ffd052", 4)
    block(m, (1.02, .04, .78), oil, (24, 24, 24), move=turned(at=(0, -.06, 0)), line=0)
    tip = turned(8, -10, 6, at=(.0, .12, 0))
    mesh = sheet.region(108, 32, "#b87a1c")
    for x in range(2, 108, 5): mesh.line([(x, 0), (x, 32)], 1.7, "#25222c", smooth=1)
    for y in range(3, 32, 5): mesh.line([(0, y), (108, y)], 1.7, "#25222c", smooth=1)
    block(m, (.62, .28, .44), mesh, (36, 36, 36), 1.12, tip, line=INK * .7)
    rim = [(-.35, .15, -.25, .032), (.35, .15, -.25, .032), (.35, .15, .25, .032), (-.35, .15, .25, .032)]
    m.tube(rim, "#8d93a5", 5, closed=True, move=tip)
    fries = skin(sheet, "#f4c44a", (24, 24), marks=2)
    for i in range(12): m.box(tip((-.25 + .045 * i, .17 + .05 * (i % 3), -.14 + .14 * (i * 2 % 3))), (.075, .34, .075), fries, (20 * (i % 3 - 1), 30 * i, 34 * ((i * 2) % 3 - 1)), INK * .7)
    m.tube([(*tip((.34, .14, 0)), .035), (*tip((.44, .28, 0)), .035), (*tip((.56, .42, 0)), .035)], "#8d93a5", 6)
    m.tube([(*tip((.54, .40, 0)), .06), (*tip((.62, .47, 0)), .07), (*tip((.92, .60, 0)), .06)], "#cc2a20", 7)
    for x, y, z, s in ((-.44, .0, .30, .08), (-.24, -.02, .33, .065), (.10, -.01, .34, .085), (.40, .0, .30, .07), (.46, -.01, .0, .08), (-.46, .0, .02, .075), (-.10, -.02, -.34, .08), (.3, -.02, -.32, .07)): m.ball((x, y, z), s, "#ffd052", 7, 5, INK * .8)
    for x, y, s in ((-.46, .34, .065), (-.58, .16, .045), (-.34, .52, .05), (-.62, .46, .03)): m.ball((x, y, .1), s, "#ffd052", 7, 5, INK * .8)
    return m


@spell
def frost_aura():
    """The Walk-In."""
    m, sheet = kit()
    steel = metal(sheet, 144, 64, "#a4aabb", 6)
    block(m, (.92, 1.24, .60), steel, (48, 48, 48), move=turned(at=(-.10, .04, -.12)))
    room = sheet.region(64, 96, "#123a6c")
    for y in (40, 64): room.fill("#2a6cb0", 0, y, 64, y + 4).line([(0, y + 4), (64, y + 4)], 1.6, BLACK, smooth=1)
    for x, y, w, h in ((8, 26, 16, 14), (30, 30, 12, 10), (46, 24, 12, 16), (12, 52, 14, 12), (34, 50, 20, 14)): room.fill("#4c98d8", x, y, x + w, y + h).line([(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)], 1.6, BLACK, smooth=1)
    room.poly([(0, 0), (64, 0), (64, 10), (57, 22), (50, 9), (43, 16), (36, 9), (28, 26), (20, 10), (13, 18), (6, 9), (0, 15)], "#dff6fd", 1.8)
    block(m, (.62, 1.02, .02), room, (64, 0, 0), move=turned(at=(-.10, .02, .19)), line=INK * .8)
    door = paired(turned(0, 0, 0, at=(.22, .02, .20)), turned(0, -28, 0))
    panel = metal(sheet, 144, 64, "#b4bac8", 4)
    panel.fill("#2f7fc8", 14, 12, 34, 32).line([(14, 12), (34, 12), (34, 32), (14, 32), (14, 12)], 1.6, BLACK, smooth=1)
    build_items.flake(panel, 24, 22, 7)
    block(m, (.62, 1.06, .09), panel, (48, 48, 48), move=paired(door, turned(at=(.32, 0, 0))))
    for s in (-1, 1): m.box(door((.56, -.06, .08 * s)), (.05, .24, .06), IRON, (0, -28, 0), INK * .7)
    for y in (.36, -.34): m.box((.22, y, .22), (.09, .16, .08), "#6d7488", line=INK * .7)
    snow = sheet.region(48, 24, "#eef9fd").blotches(4, 7, "#b4dff0", 5)
    for x, z, s in ((-.50, .26, .17), (-.30, .34, .16), (-.08, .40, .20), (.14, .52, .17), (.02, .66, .14), (.40, .62, .13), (-.62, .10, .13)): m.ball((x, -.58 + s * .3, z), (s, s * .72, s), snow, 8, 5, INK * .9)
    r = icy(sheet)
    for x, tall in ((-.50, .20), (-.36, .30), (-.20, .18), (-.04, .26), (.12, .20)): shard(m, r, (x, .67, .20), (x, .67 - tall, .22), .055, INK * .8, .9)
    return m


# --- Meat -------------------------------------------------------------------

@spell
def rot_aura():
    """The Stink."""
    m, sheet = kit()
    def mould(r):
        for x, y, s in ((38, 14, 6), (30, 40, 7), (48, 60, 6), (14, 30, 6), (12, 58, 5), (56, 34, 5)):
            for dx, dy in ((0, 0), (s * .8, s * .3), (-s * .5, s * .6)): r.oval(x + dx, y + dy, s * .75, s * .7, "#86a044", 1.6)
            r.oval(x, y, s * .5, s * .4, "#b8cc6c")
    path = [(-.62, .02, 0, .14), (-.42, -.18, 0, .20), (0, -.30, 0, .24), (.42, -.18, 0, .20), (.62, .02, 0, .14)]
    link(m, path, "#a85a48", (72, 80), 9, smooth=2, paint=mould)
    for x, y, z, s in ((-.28, -.14, .20, .08), (-.20, -.08, .17, .06), (.24, -.24, .23, .08), (.32, -.16, .20, .06), (.05, -.06, -.1, .07)): m.ball((x, y, z), s, "#9ab44e", 7, 5, INK * .8)
    for x, y, s in ((-.24, .04, 1.2), (.06, .02, 1.7), (.34, .06, 1.0)): wisp(m, x, y, s, "#b4cf4c", .1)
    for x, y, z in ((-.60, .46, .1), (.62, .52, .1), (.50, .26, .2)):
        m.ball((x, y, z), (.045, .04, .045), "#25222c", 6, 4, INK * .6)
        for s in (-1, 1): m.ball((x + .055 * s, y + .05, z), (.055, .025, .03), WHITE, 6, 4, INK * .6, (0, 0, 35 * s))
    return m


@spell
def gristle_aura():
    """Meat Sweats."""
    m, sheet = kit()
    edge = [(-.70, .10), (-.62, -.24), (-.34, -.40), (.02, -.38), (.30, -.44), (.60, -.34), (.72, -.08), (.62, .18), (.36, .24), (.14, .38), (-.18, .48), (-.52, .40)]
    r = sheet.region(100, 124, "#f3cfae")
    at = lambda x, y: ((x / .72 + 1) / 2 * 100, (1 - y / .72) / 2 * 100)
    r.poly(spline([at(x * .80, y * .76 + .005) for x, y in edge], 3, True), "#b42a22", 2.6).blotches(4, 9, "#cc4236", 5, box=(18, 34, 82, 68))
    r.line([at(.08, .30), at(.06, .06), at(-.02, -.10), at(.02, -.30)], 5, "#f3cfae", 1.6)
    r.oval(*at(-.42, .24), 7, 4, WHITE, 0, -30).creases(6, 6, 8, 2.2, box=(20, 34, 80, 68))
    r.fill("#8e1c1a", 0, 104, 100, 119).blotches(3, 8, "#aa2c26", 4, box=(4, 107, 96, 117)).creases(5, 6, 7, 2, box=(4, 107, 96, 117)).fill("#f3cfae", 0, 100, 100, 104).fill("#f3cfae", 0, 119, 100, 124)
    lean = turned(-38, 0, 0)
    slab(m, edge, .20, r, 100 / 124, .05, move=lean)
    for x, y, z, s, roll in ((.30, .46, .1, .085, -14), (.56, .38, .1, .075, -34), (.72, .16, .15, .06, -55), (.10, .62, 0, .06, 0), (-.66, .42, .1, .065, 35)): drop(m, (x, y, z), s, "#58b8ec", (0, 0, roll))
    for x, y, long in ((-.36, .02, .16), (.30, -.10, .20), (.02, -.24, .14)):
        x0, y0, z0 = lean((x, y, .21)); drip(m, [(x0, y0 + .02, z0, .035), (x0, y0 - long * .5, z0 + .05, .03), (x0, y0 - long, z0 + .09, .045)], "#58b8ec", line=INK * .7)
    return m


@spell
def onion_ring():
    """Onion Rings."""
    m, sheet = kit()
    r = sheet.region(40, 128, "#dc8e22").blotches(3, 40, "#f0ac3c", 3.5).blotches(8, 26, "#b06a14", 3).creases(5, 10, 6, 1.8)
    def ring(move, size):
        m.tube([(cos(2 * pi * i / 20) * size, sin(2 * pi * i / 20) * size, 0, .108 + .020 * (i % 2) + .010 * sin(i * 2.3)) for i in range(20)], r, 8, closed=True, move=move)
        m.tube([(cos(2 * pi * i / 16) * (size - .075), sin(2 * pi * i / 16) * (size - .075), 0, .058) for i in range(16)], "#f4e6bc", 5, closed=True, move=move, line=0)
    ring(turned(0, 30, 0, at=(-.24, .22, -.12)), .41), ring(turned(-10, 14, 0, at=(.22, -.20, .14)), .41)
    for x, y, s in ((.44, .56, .06), (.60, .40, .04), (-.62, -.34, .055), (-.44, -.52, .04)): m.ball((x, y, 0), s, "#f0ac3c", 6, 4, INK * .8)
    return m


@spell
def gristle_tank():
    """Beefcake, posed on the joints in combat/fx/plates.gd."""
    m, _ = kit()
    view = turned(0, 14, 0)
    cast(m, build_props.beefcake(), view)
    for make, joint, turn in ((build_props.beef_fist, (-117, 210, 0), (-10, 0, -14)), (build_props.beef_coil, (114, 207, 0), (-14, 0, 12)),
                              (build_props.beef_leg, (-52, 88, 0), (-4, 0, -7)), (build_props.beef_leg, (52, 88, 0), (4, 0, 7))):
        cast(m, make(), paired(view, turned(*turn, at=joint)))
    return m


@spell
def necromancy():
    """Blood Sausage, posed on the joints in combat/fx/plates.gd, claws out."""
    m, _ = kit()
    view = turned(0, 14, 0)
    cast(m, build_props.sausage(), view)
    for s in (-1, 1):
        cast(m, build_props.sausage_arm(), paired(view, turned(-104, 24 * s, 22 * s, at=(43.5 * s, 198, 9))))
        cast(m, build_props.sausage_leg(), paired(view, turned(-12 * s, 0, 6 * s, at=(22.5 * s, 110, -12))))
    return m


# --- Familiars --------------------------------------------------------------
# These, Beefcake and the Blood Sausage are the models that walk about in the game.

@spell
def storm_ranged():
    """Shock Familiar."""
    m, _ = kit()
    cast(m, build_familiars.shock(), yaw=14)
    return m


@spell
def flame_ranged():
    """Fire Familiar."""
    m, _ = kit()
    cast(m, build_familiars.fire(), yaw=14)
    return m


@spell
def frost_ranged():
    """Chill Familiar."""
    m, _ = kit()
    cast(m, build_familiars.chill(), yaw=14)
    return m


@spell
def rot_ranged():
    """Rot Familiar."""
    m, _ = kit()
    cast(m, build_familiars.rot(), yaw=22)
    return m


# --- Wildcards --------------------------------------------------------------

@spell
def gristle_on_hit():
    """Blood Burst."""
    m, sheet = kit()
    cut = sheet.region(48, 48, "#a82c2c").blotches(4, 16, "#e89c90", 4).blotches(7, 8, "#6c1014", 3)
    blood = skin(sheet, BLOOD, (32, 32), marks=2)
    for a, b, end in (((-.14, .02, .06), (-.62, -.26, 0), -1), ((.18, .20, .06), (.62, .52, 0), 1)):
        way = unit(sub(b, a))
        at = lambda k: add(a, mul(sub(b, a), k))
        link(m, [(*at(0), .205), (*at(.4), .22), (*at(.8), .19), (*at(1), .12)], "#9c2020", (64, 56), 10, False)
        m.lathe([(.19, -.03), (.17, .035)], cut, 10, INK * .6, aim(a, sub(a, way)))
        for s in (-1, 0, 1):
            side = turned(0, 0, 45 * s)(way)
            m.tube([(*at(1.06), .05), (*add(at(1.1), mul(side, .09)), .06), (*add(at(1.1), mul(side, .18)), .025)], "#7c1418", 5, line=INK * .8)
    for x, z, wide in ((-.02, .10, .09), (.08, .02, .07)): m.tube([(-.08, .02, z, wide), (.04, -.02, z, wide), (x + .12, -.28, z, wide * .8), (x + .12, -.58, z, wide * 1.4)], blood, 6, 2)
    puddle(m, (.10, -.62, .05), .52, .36, blood, 3, .08)
    for x, y, s, roll in ((-.10, .52, .095, 12), (.10, .66, .075, -8), (-.34, .36, .08, 40), (.0, .34, .05, 0), (.44, -.04, .08, -120), (.60, -.22, .06, -130), (-.62, .14, .055, 70)): drop(m, (x, y, .08), s, BLOOD, (0, 0, roll))
    return m


@spell
def blood_price():
    """Blood Price."""
    m, sheet = kit()
    lean = paired(turned(6, 12, 14), turned(90, 0, 0))
    edge = sheet.region(128, 16, "#c8871a")
    for x in range(0, 128, 6): edge.line([(x, 0), (x, 16)], 2.2, "#6c430c", smooth=1)
    m.lathe([(.60, -.10), (.64, -.08), (.64, .08), (.60, .10)], edge, 18, move=lean)
    face = sheet.region(64, 32, "#f4bc26").blotches(4, 8, "#ffd75c", 4).creases(5, 4, 8, 2)
    light(face, 14, 20, .6), light(face, 44, 48, .5)
    for s in (-1, 1):
        m.lathe([(.60, s * .09), (.58, s * .11)], face, 18, INK * .4, lean)
        m.tube([(sin(2 * pi * i / 18) * .54, s * .11, cos(2 * pi * i / 18) * .54, .035) for i in range(18)], "#e0a01c", 5, closed=True, move=lean, line=INK * .6)
        # A fat drop standing out of each side.
        flat = paired(turned(6, 12, 14), lambda p, s=s: (p[0], p[1] - .06, p[2] * .42 + s * .12))
        m.lathe([(0, -.32), (.17, -.27), (.24, -.12), (.20, .06), (.09, .26), (0, .46)], skin(sheet, "#c01c22", (32, 24), spots=5, marks=1), 10, move=flat)
    # It costs you.
    for x, y, s in ((.40, -.62, .06), (.10, -.80, .045)): drop(m, (x, y, .1), s, BLOOD)
    glint(m, .40, .50, .4, .13)
    return m


@spell
def kill_streak():
    """Hot Streak."""
    m, sheet = kit()
    skull(m, sheet, paired(turned(0, -12, 10, at=(-.26, -.22, .06)), scaled(1.02)))
    r = fire(sheet)
    out = turned(0, 0, -52, at=(-.20, -.12, -.10))
    for x, z, tall, wide, bend in ((0, 0, 1.28, .26, .10), (.26, .02, .98, .18, .18), (-.26, .0, 1.0, .19, -.16), (.10, -.22, .98, .18, .06), (-.10, .20, .86, .16, -.05), (.42, 0, .62, .12, .10), (-.42, -.02, .66, .13, -.06)): tongue(m, r, (x, .04, z), tall, wide, (bend, 0), out)
    for x, y, s in ((.22, .74, .06), (.74, .12, .055)): tongue(m, r, (x, y, 0), s * 3, s, (.03, 0))
    return m


@spell
def ferment():
    """Ferment."""
    m, sheet = kit()
    lean = turned(0, 0, -5)
    r = sheet.region(128, 72, "#7c9c1c").blotches(3, 12, "#93b42c", 6)
    for i in range(16):
        x, y = (i * 128 * .618) % 128, 20 + (i * 17) % 44
        for shift in (-128, 0, 128):
            if -24 < x + shift < 140: r.line([(x + shift, y), (x + shift + 7, y - 6 + 9 * (i % 2)), (x + shift + 15, y + 2), (x + shift + 22, y - 5 * (-1) ** i)], 4.6, "#d2e64c", 1.4, 3, .8)
    r.fill("#cfe8e4", 0, 0, 128, 11).line([(0, 12), (128, 12)], 1.8, BLACK, smooth=1)
    light(r, 40, 46, .8, y0=5, y1=60), shade(r, 88, 116, .22)
    m.lathe([(.40, -.68), (.47, -.62), (.47, .08), (.40, .20), (.29, .28), (.29, .34)], r, 12, move=lean)
    cork = skin(sheet, "#b4702e", (64, 24), marks=5)
    m.lathe([(.32, .32), (.345, .35), (.345, .50), (.31, .54)], cork, 11, move=lean)
    # It is still working.
    foam = "#eef4c0"
    for a, s in ((.2, .08), (.7, .06), (1.2, .07), (-.4, .065), (-1, .075), (2.4, .07), (3.4, .08)): m.ball(lean((sin(a) * .31, .31, cos(a) * .31)), s, foam, 7, 5, INK * .8)
    drip(m, [(*lean((.10, .30, .32)), .06), (*lean((.14, .20, .42)), .055), (*lean((.15, .0, .50)), .06)], foam, line=INK * .9)
    for x, y, s in ((-.20, .68, .06), (.02, .78, .045), (.24, .66, .05)): m.ball((x, y, .1), s, foam, 7, 5, INK * .8)
    return m


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or SPELLS:
        data, triangles = build_items.build(name, SPELLS)
        (OUT / f"{name}.glb").write_bytes(data)
        print(f"{name}: {triangles} triangles")
