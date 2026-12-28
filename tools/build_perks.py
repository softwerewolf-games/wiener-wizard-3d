#!/usr/bin/env python3
"""Model the power-ups, the perks from the prize counter and a few menu icons in the style of the wizards.
Standard library only. As with build_spells.py, only the pictures are kept:

    python3 tools/build_perks.py [folder/icon ...]
    $GODOT --path wiener-wizard-3d --script tests/prize_preview.gd -- --perks
"""

from math import cos, pi, sin
import sys

import build_items
from build_items import (CREAM, INK, IRON, MUSTARD, STEEL, WHITE, arch, block, bun, drip, flake, light, link, loft,
                         paired, scaled, shade, slab, ticket, wisp)
import build_props
from build_spells import (BLOOD, BLUE, PINK, SLIME, WOOD, aim, beans, cast, coin, fire, fling, glint, icy, kit, metal,
                          pepper, puddle, shard, shown, skin, skull, tongue, zap)
from build_wizards import add, mul
from model_kit import BLACK, darker, lighter, spline, turned

OUT = build_items.OUT.parents[2] / "artifacts"
FRONT = turned(0, 18, 0)  # Flat things turn a little further towards the viewer.
GOLD, LEAF, SNEAKER = "#f2b426", "#5fae2c", "#cc2a28"
ICONS = {}


def icon(folder):
    def keep(make):
        ICONS[f"{folder}/{make.__name__}"] = make
        return make
    return keep


# --- Shared pieces ----------------------------------------------------------

def heart(m, size=1.0, at=(0, 0, 0), roll=0):
    """The valentine from the game."""
    cast(m, build_props.heart(), paired(turned(0, 14, roll, at=at), scaled(size / 150)))


def panel(m, sheet, outline, half, color, draw=None, move=FRONT, bevel=.03, side=None):
    """A cut-out painted on both faces. draw gets the region and a map from the outline's units to its pixels."""
    wide = max(abs(v) for p in outline for v in p)
    r = sheet.region(100, 112, color)
    if draw: draw(r, lambda x, y: ((x / wide + 1) * 50, (1 - y / wide) * 50))
    r.fill(side or darker(color, .2), 0, 100, 100, 112)
    slab(m, outline, half, r, 100 / 112, bevel, move=move)


def disc(size, count=20): return [(sin(2 * pi * i / count) * size, cos(2 * pi * i / count) * size) for i in range(count)]


def shield(m, sheet, color, draw):
    half = [(0, .74), (.26, .62), (.58, .58), (.58, .08), (.42, -.36), (0, -.74)]
    edge = half + [(-x, y) for x, y in half[-2:0:-1]]
    panel(m, sheet, edge, .08, "#a4aabb", lambda r, at: r.creases(4, 8, 8, 2))
    panel(m, sheet, [(x * .78, y * .78) for x, y in edge], .12, color, draw)
    for x, y in ((0, .66), (.50, .50), (-.50, .50), (.50, .06), (-.50, .06), (0, -.62)): m.ball(FRONT((x, y, .08)), .045, "#dfe3ec", 7, 5, INK * .6)


def wing(m, sheet, at, size, way=1, roll=0):
    """A bird's wing: long flight feathers under two rows of short ones, hung from a curved arm. way is the side it spreads to."""
    r = sheet.region(28, 72, "#ffffff")
    r.fill("#dfe4ee", 0, 0, 13, 72).line([(14, 4), (14, 72)], 1.8, "#8e97ac", smooth=1)
    for y in range(20, 72, 17): r.line([(14, y), (3, y - 7)], 1.5, "#b9c0d0", smooth=1)
    lean = turned(0, 0, roll)
    place = lambda p: add(at, mul(lean((p[0] * way, p[1], p[2])), size))
    arm = spline([(0, 0), (.04, .20), (.18, .36), (.44, .44)], 4)
    for row, (count, long, wide, z) in enumerate(((6, .92, .135, 0), (5, .54, .125, .07), (4, .29, .11, .14))):
        for i in range(count):
            k = i / (count - 1)
            x, y = arm[round(k * (len(arm) - 1))]
            out = turned(0, 0, -(128 - 78 * k))  # From trailing low at the root to reaching up at the tip.
            far = long * (.62 + .38 * k)
            leaf = [(0, -.04), (wide * .7, far * .15), (wide, far * .62), (wide * .62, far * .90), (0, far), (-wide * .62, far * .88), (-wide, far * .60), (-wide * .7, far * .15)]
            m.plate(leaf, .05, r, lambda q, x=x, y=y, z=z + .012 * i: place(add(out(q), (x, y, z))), INK * .75)
    m.tube([(x, y, .17, .075 - .035 * i / len(arm)) for i, (x, y) in enumerate(arm)], "#ffffff", 7, line=INK * .8, move=place)


def cushion(m, size, r, tiles, round_, move=None, bend=None, **more):
    """A box with round edges. The region holds front, side and top tiles, as for block. bend moves points before move."""
    half = [v / 2 for v in size]
    soft = lambda h: [-1, -1 + .25 * round_ / h, -1 + .65 * round_ / h, -1 + round_ / h, 0, 1 - round_ / h, 1 - .65 * round_ / h, 1 - .25 * round_ / h, 1]
    points, st, faces = [], [], []
    for axis, sign, tile in ((2, 1, 0), (2, -1, 0), (0, 1, 1), (0, -1, 1), (1, 1, 2), (1, -1, 2)):
        a, b = {2: (0, 1), 0: (2, 1), 1: (0, 2)}[axis]
        flip = {2: 1, 0: -1, 1: -1}[axis] * sign
        left, base, us, vs = sum(tiles[:tile]), len(points), soft(half[a]), soft(half[b])
        for v in vs:
            for u in us:
                p = [0, 0, 0]
                p[axis], p[a], p[b] = sign * half[axis], u * half[a], v * half[b]
                core = [max(round_ - h, min(h - round_, q)) for q, h in zip(p, half)]
                off = [q - c for q, c in zip(p, core)]
                far = sum(q * q for q in off) ** .5
                p = tuple(c + q / far * round_ for c, q in zip(core, off))
                points.append(bend(p) if bend else p)
                st.append(((left + .5 + (u * flip + 1) / 2 * (tiles[tile] - 1)) / r.w, (1 - v) / 2))
        for i in range(8):
            for j in range(8):
                q = base + i * 9 + j
                pair = [(q, q + 1, q + 10), (q, q + 10, q + 9)]
                faces += pair if flip > 0 else [f[::-1] for f in pair]
    m.part(points, st, faces, r, move=move, **more)


def arrow(m, a, b, color, wide=.10):
    long = sum((q - p) ** 2 for p, q in zip(a, b)) ** .5
    place = aim(a, b)
    m.plate([(-wide * .45, 0), (wide * .45, 0), (wide * .45, long - wide * 1.6), (wide * 1.15, long - wide * 1.6), (0, long), (-wide * 1.15, long - wide * 1.6), (-wide * .45, long - wide * 1.6)],
            .10, color, lambda p: place((p[0], p[1], p[2] - .05)), INK * .9)


def burst(m, at, size, colors, points=10, move=FRONT):
    """A cartoon bang in layers."""
    for k, color in enumerate(colors):
        shape = [(sin(pi * i / points + .1) * size * (1 - .26 * k) * (1 if i % 2 == 0 else .58), cos(pi * i / points + .1) * size * (1 - .26 * k) * (1 if i % 2 == 0 else .58)) for i in range(points * 2)]
        m.plate(shape, .08 + .05 * k, color, lambda p: add(at, move((p[0], p[1], p[2] - .04))), INK if k == 0 else 0)


def sparks(m, at, ways, near, far, color="#ffd028"):
    """Short strokes that say look here."""
    for a in ways:
        c, s = cos(a * pi / 180), sin(a * pi / 180)
        m.lathe([(.02, 0), (.045, (far - near) * .7), (0, far - near)], color, 5, INK * .8, aim((at[0] + c * near, at[1] + s * near, at[2]), (at[0] + c * far, at[1] + s * far, at[2])))


def fork(m, sheet, move):
    """Tines up."""
    steel = metal(sheet, 48, 48, "#a9afc0", 3)
    m.tube([(0, y, 0, w) for y, w in ((-.95, .08), (-.86, .11), (-.50, .08), (-.10, .055), (.10, .07))], steel, 7, move=move, squash=.6)
    m.tube([(x, y, 0, .06) for x, y in ((-.24, .32), (-.21, .16), (0, .09), (.21, .16), (.24, .32))], steel, 6, 2, move=move)
    for x in (-.24, -.08, .08, .24): m.tube([(x, .16, 0, .05), (x, .52, 0, .045), (x, .72, 0, .012)], steel, 6, move=move)


def shoe(m, sheet, move, color=SNEAKER, tall=.38):
    """A sneaker with its toe to the left."""
    hide = skin(sheet, color, (96, 56), marks=6)
    loft(m, [(-.24, -.10, .46, .20), (-.14, -.10, .49, .22), (-.02, -.05, .42, .21), (.08, .06, .31, .195), (.16, .14, .23, .185), (tall, .17, .22, .19)], hide, 12, move=move)
    m.lathe([(.20, .185, tall - .02), (.24, .21, tall), (.24, .21, tall + .07), (.18, .16, tall + .08)], lighter(color, .12), 10, move=paired(move, turned(at=(.17, 0, 0))))
    sole = [(-.62, 0), (-.56, .14), (-.34, .22), (0, .20), (.30, .19), (.42, .10), (.42, -.10), (.30, -.19), (0, -.20), (-.34, -.22), (-.56, -.14)]
    m.plate(sole, .12, "#f4f0e4", paired(move, lambda p: (p[0], -.35 + p[2], p[1])))
    m.ball(move((-.42, -.16, 0)), (.17, .11, .19), "#f4f0e4", 9, 6, INK * .8)
    for x, y, w in ((-.24, .04, .14), (-.14, .11, .135), (-.04, .19, .13)):
        m.tube([(x - .05, y - .08, -w - .03, .022), (x, y, -.06, .03), (x, y, .06, .03), (x - .05, y - .08, w + .03, .022)], WHITE, 5, line=INK * .7, move=move)


# --- Power-ups --------------------------------------------------------------

@icon("perks")
def acid_potency():
    """Potency."""
    m, sheet = kit()
    r = sheet.region(96, 64, "#cfe8ea").fill("#6cbc24", 0, 30, 96, 64).line([(i * 8, 30 + 2 * (-1) ** i) for i in range(13)], 2.2, BLACK, smooth=1).blotches(3, 14, "#a6e04a", 4, box=(4, 36, 92, 60))
    light(r, 40, 45, .8), shade(r, 66, 92, .22)
    m.lathe([(.50, -.66), (.56, -.60), (.52, -.48), (.17, .12), (.17, .38)], r, 12)
    m.lathe([(.19, .36), (.23, .38), (.23, .45), (.18, .47)], "#dff0f0", 11)
    for x, y, s in ((-.05, .56, .10), (.14, .70, .075), (-.16, .78, .055), (.05, .88, .045)): m.ball((x, y, 0), s, "#a6e04a", 8, 6, INK * .8)
    return m


@icon("perks")
def armour():
    """Crust: a shield baked like a waffle."""
    m, sheet = kit()
    def waffle(r, at):
        r.blotches(4, 14, "#dc9a40", 6)
        for i in range(-6, 14): r.line([(i * 15, 0), (i * 15 + 60, 100)], 3.4, "#8a4a14", smooth=1), r.line([(i * 15 + 40, 0), (i * 15 - 20, 100)], 3.4, "#8a4a14", smooth=1)
    shield(m, sheet, "#c87c28", waffle)
    return m


@icon("perks")
def attack_speed():
    """A stopwatch in a hurry."""
    m, sheet = kit()
    place = paired(FRONT, turned(0, 0, -10, at=(.14, -.10, 0)))
    panel(m, sheet, disc(.54), .13, GOLD, lambda r, at: r.creases(4, 6, 8, 2), place, .05)
    def dial(r, at):
        for i in range(12):
            a = pi / 6 * i; r.line([at(sin(a) * .30, cos(a) * .30), at(sin(a) * .37, cos(a) * .37)], 4 if i % 3 == 0 else 2.4, BLACK, smooth=1)
        r.poly([at(-.05, -.04), at(.26, .24), at(.03, -.07)], "#c8281e", 1.4).oval(*at(0, 0), 6, 6, BLACK)
    panel(m, sheet, disc(.42), .16, "#f8efd8", dial, place, .01)
    m.lathe([(.09, .50), (.09, .62), (.15, .63), (.15, .74), (.11, .77)], metal(sheet, 32, 16, GOLD, 1), 9, move=place)
    m.lathe([(.05, .50), (.09, .56), (.09, .64)], GOLD, 7, move=paired(place, turned(0, 0, -42)))
    wing(m, sheet, (-.34, .02, -.10), .74, -1)
    for y, long in ((-.22, .40), (-.38, .52), (-.54, .34)): m.lathe([(0, 0), (.04, long * .8), (.02, long)], "#d8302a", 5, INK * .8, aim((-.42 - long, y, 0), (-.36, y, 0)))
    return m


@icon("perks")
def blast_radius():
    """Spread."""
    m, sheet = kit()
    for a in (45, 135, 225, 315):
        c, s = cos(a * pi / 180), sin(a * pi / 180); arrow(m, FRONT((c * .40, s * .40, 0)), FRONT((c * .98, s * .98, 0)), "#f09a1e", .15)
    burst(m, (0, 0, 0), .62, ("#e2481c", "#f79a24", "#ffe27a"))
    return m


@icon("perks")
def burn_damage():
    """Burn."""
    m, sheet = kit()
    r = fire(sheet)
    for x, z, tall, wide, bend in ((-.40, -.10, .62, .15, -.10), (-.18, -.20, .96, .19, .10), (.10, -.22, 1.16, .21, -.08), (.34, -.12, .92, .18, .12), (.50, -.02, .56, .13, .08), (-.30, .20, .40, .12, -.06), (.24, .24, .42, .12, .08)): tongue(m, r, (x, -.66, z), tall, wide, (bend, 0))
    pepper(m, sheet, paired(turned(0, 0, 0, at=(.0, -.04, .16)), scaled(1.08)))
    return m


@icon("perks")
def charge_damage():
    """Shock: a fork that found the socket."""
    m, sheet = kit()
    lean = turned(0, 10, -42, at=(-.06, -.06, 0))
    fork(m, sheet, lean)
    for a, b, w in (((.08, .52), (-.18, .98), .12), ((.50, .62), (.66, 1.06), .11), ((.66, .34), (1.12, .52), .12), ((.42, .02), (.80, -.26), .11)): zap(m, (*a, 0), (*b, 0), w)
    return m


@icon("perks")
def charge_linger():
    """Current."""
    m, sheet = kit()
    water = skin(sheet, "#46aee8", (32, 32), marks=2)
    puddle(m, (0, -.62, 0), .62, .50, water, .7, .10)
    for i in range(9):
        a = 2 * pi * i / 9 + .2
        c, s, tall = cos(a), sin(a), .12 + .10 * (i * 2 % 3)
        m.tube([(c * .28, -.58, s * .28, .12), (c * .42, -.54 + tall * .5, s * .40, .09), (c * .60, -.52 + tall, s * .54, .03)], water, 6, 2)
    zap(m, (.18, .86, 0), (0, -.58, 0), .36, thick=.20)
    zap(m, (-.46, .20, .1), (-.30, -.26, .1), .10), zap(m, (.62, .16, .1), (.40, -.28, .1), .10)
    return m


@icon("perks")
def chill_potency():
    """Chill: an ice cube, clear with a cloudy heart, starting to melt."""
    m, sheet = kit()
    r = sheet.region(216, 72, "#a5e0f6")
    for i, x in enumerate((0, 72, 144)):
        r.poly([(x + 13, 15), (x + 58, 11), (x + 61, 57), (x + 16, 61)], ("#7ccbee", "#62b4e0", "#b9eafa")[i])
        r.poly([(x + 20, 26), (x + 38, 20), (x + 53, 30), (x + 50, 47), (x + 33, 53), (x + 21, 44)], ("#a9e2f7", "#8accec", "#dcf6fd")[i])  # The cloudy middle.
        for a, b in (((13, 15), (4, 4)), ((58, 11), (68, 4)), ((61, 57), (68, 68)), ((16, 61), (4, 68))): r.line([(x + a[0], a[1]), (x + b[0], b[1])], 2, "#d9f5fd", smooth=1)
        # Cracks run in from a corner, a different one on each side.
        for path in ([(62, 6), (52, 17), (54, 25), (42, 33), (40, 44)], [(54, 25), (62, 33)], [(52, 17), (43, 18)], [(8, 62), (19, 53), (22, 43)], [(19, 53), (30, 55)]):
            r.line([(x + (72 - a if i == 1 else a), 72 - b if i == 2 else b) for a, b in path], 2.2, "#f6fdff", smooth=1, taper=.5)
        r.poly([(x + 7, 22), (x + 12, 17), (x + 12, 48), (x + 7, 40)], "#ffffff")
    wonky = lambda p: (p[0] * (1 + .07 * p[1]) + .03 * p[2], p[1] * (1 - .06 * p[0]), p[2] * (1 - .05 * p[1]))
    cushion(m, (1.04, .98, 1.0), r, (72, 72, 72), .15, turned(16, -4, 9, at=(0, .10, 0)), wonky)
    water = skin(sheet, "#6cc6ec", (32, 32), marks=1)
    puddle(m, (.02, -.62, .04), .74, .60, water, 1.2, .07)
    for x, y, z in ((-.30, -.40, .56), (.44, -.34, .46)): m.lathe([(0, -.10), (.06, -.07), (.065, 0), (0, .15)], "#9adcf5", 7, INK * .8, turned(at=(x, y, z)))
    glint(m, -.42, .52, .8, .17)
    return m


@icon("perks")
def cling():
    """Cling: a boot in somebody's gum."""
    m, sheet = kit()
    lean = paired(turned(0, 0, -16, at=(0, .20, 0)), scaled(1.05))
    hide = skin(sheet, "#3c3a48", (96, 56), marks=7)
    loft(m, [(-.24, -.10, .48, .22), (-.12, -.10, .50, .24), (.0, -.05, .42, .22), (.12, .08, .28, .20), (.58, .16, .24, .20)], hide, 12, move=lean)
    m.lathe([(.22, .19, .55), (.26, .23, .57), (.26, .23, .66), (.20, .18, .67)], "#55525f", 10, move=paired(lean, turned(at=(.16, 0, 0))))
    m.plate([(-.62, 0), (-.54, .18), (-.30, .25), (.30, .21), (.42, .10), (.42, -.10), (.30, -.21), (-.30, -.25), (-.54, -.18)], .14, "#25222c", paired(lean, lambda p: (p[0], -.37 + p[2], p[1])))
    for x, y, w in ((-.22, .10, .15), (-.14, .20, .14), (-.10, .32, .13), (-.09, .44, .13)): m.tube([(x - .03, y - .07, -w - .03, .02), (x, y, -.06, .028), (x, y, .06, .028), (x - .03, y - .07, w + .03, .02)], "#d8c088", 5, line=INK * .7, move=lean)
    goo = skin(sheet, PINK, (32, 32), marks=3)
    for x, z in ((-.46, .06), (-.20, .16), (.02, -.12), (.24, .10), (.36, -.08)):
        p = lean((x, -.34, z)); m.tube([(*p, .12), (p[0] * .9, (p[1] - .64) / 2, z, .05), (p[0] * .95, -.62, z * 1.2, .12)], goo, 6, 3)
    puddle(m, (-.04, -.68, 0), .66, .42, goo, 1.6, .09)
    return m


@icon("perks")
def crit_chance():
    """Critical: a fork in the bullseye."""
    m, sheet = kit()
    place = turned(0, 34, 0, at=(-.14, -.10, 0))
    def rings(r, at):
        for k, color in ((.42, WHITE), (.28, "#cc2a24"), (.14, WHITE)): r.oval(*at(0, 0), k / .56 * 50, k / .56 * 50, color, 1.6)
        r.oval(*at(0, 0), 5, 5, "#cc2a24").creases(5, 6, 8, 2)
    panel(m, sheet, disc(.56), .09, "#cc2a24", rings, place, .03)
    hit, way = place((0, 0, .06)), turned(0, 0, 0)((.62, .60, .42))
    back = aim(add(hit, mul(way, .80)), hit)
    fork(m, sheet, paired(back, scaled(.80)))
    sparks(m, (*hit[:2], .5), (100, 128, -20, -48), .34, .54)
    return m


@icon("perks")
def damage():
    """A wand going off."""
    m, sheet = kit()
    lean = turned(0, 0, -40)
    burst(m, (.16, .22, -.14), .66, ("#d8302a", "#f0603c"))
    m.tube([(*lean((0, y, 0)), w) for y, w in ((-.96, .07), (-.90, .09), (.10, .06))], skin(sheet, WOOD, (24, 48), marks=5), 7)
    for y in (-.62, -.02): m.lathe([(.095, y - .04), (.11, y), (.095, y + .04)], GOLD, 8, INK * .8, lean)
    shape = [(sin(pi * i / 5) * .40 * (.48 if i % 2 else 1), cos(pi * i / 5) * .40 * (.48 if i % 2 else 1)) for i in range(10)]
    panel(m, sheet, shape, .12, "#ffd028", lambda r, at: r.oval(34, 34, 7, 5, WHITE).creases(4, 4, 8, 2), paired(FRONT, turned(0, 0, -20, at=(.17, .24, 0))), .06)
    sparks(m, (.16, .22, .1), (108, 150, 196, 285), .74, .96)
    return m


@icon("perks")
def dodge():
    """A sausage getting out of the way."""
    m, sheet = kit()
    def grill(r):
        for i in range(5): r.line([(34, 16 + i * 12), (52, 10 + i * 12)], 3, "#5a1a0a", smooth=1)
    link(m, [(-.44, -.50, 0, .15), (-.18, -.46, 0, .20), (.12, -.26, 0, .22), (.36, .04, 0, .20), (.44, .30, 0, .15)], "#d2562e", (64, 72), 9, smooth=2, paint=grill)
    dart = aim((-.66, .72, .1), (-.06, .30, .1))
    m.lathe([(.05, .0), (.055, .30), (.03, .40), (.018, .44), (0, .74)], metal(sheet, 24, 24, STEEL, 1), 7, move=dart)
    for a in range(0, 360, 90): m.plate([(.0, -.18), (.17, -.24), (.17, -.06), (.04, .10), (0, .10)], .03, MUSTARD, paired(dart, turned(0, a + 45, 0)), INK * .8)
    for r_, a0 in ((.74, 200), (.86, 214)):
        m.tube([(cos((a0 + 14 * i) * pi / 180) * r_, -.10 + sin((a0 + 14 * i) * pi / 180) * r_, 0, w) for i, w in enumerate((.006, .025, .03, .02, .005))], WHITE, 5, 2, INK * .7)
    return m


@icon("perks")
def duration():
    """Shift: an hourglass full of ketchup."""
    m, sheet = kit()
    lean = turned(0, 0, -8)
    r = sheet.region(96, 72, "#cfe6ea").fill("#c8281e", 0, 17, 96, 36).fill("#c8281e", 0, 54, 96, 72)
    for y in (17, 54): r.line([(0, y), (96, y)], 2, BLACK, smooth=1)
    light(r, 40, 46, .8), shade(r, 66, 92, .22)
    m.lathe([(.36, -.56), (.38, -.40), (.28, -.14), (.07, 0), (.28, .14), (.38, .40), (.36, .56)], r, 12, move=lean)
    wood = metal(sheet, 64, 16, "#d8902a", 3)
    for s in (-1, 1): m.lathe([(.46, s * .56 - .05), (.50, s * .56 - .03), (.50, s * .56 + .05), (.44, s * .56 + .10 * (s > 0) + .06 * (s < 0))], wood, 12, move=lean)
    for i in range(3):
        a = 2 * pi * i / 3 + 1.2
        m.tube([(sin(a) * .43, y, cos(a) * .43, w) for y, w in ((-.54, .04), (-.2, .05), (0, .035), (.2, .05), (.54, .04))], "#d8902a", 6, line=INK * .8, move=lean)
    return m


@icon("perks")
def extra_staff():
    """Another pair of hands: a cook's hat with a plus on the band."""
    m, sheet = kit()
    lean = turned(0, 0, -10)
    puff = sheet.region(64, 64, "#f6f1e6").creases(6, 9, 8, 2)
    light(puff, 40, 56, .5), shade(puff, 0, 18, .22)
    for x, y, z, size in ((0, .42, -.10, .40), (-.40, .26, 0, .31), (.40, .26, 0, .31), (-.16, .34, .20, .32), (.20, .36, .20, .31)):
        m.ball(lean((x, y, z)), size, puff, 12, 9)
    m.lathe([(.44, -.62), (.47, -.58), (.45, -.10), (.50, .08), (.44, .14)], sheet.region(96, 32, "#fffaf0").creases(8, 5, 8, 2), 14, move=lean)
    m.lathe([(.475, -.62), (.49, -.60), (.485, -.50), (.47, -.48)], "#d8302a", 14, INK * .7, lean)
    cross = [(-.09, .27), (.09, .27), (.09, .09), (.27, .09), (.27, -.09), (.09, -.09), (.09, -.27), (-.09, -.27), (-.09, -.09), (-.27, -.09), (-.27, .09), (-.09, .09)]
    panel(m, sheet, cross, .10, LEAF, None, paired(FRONT, turned(0, 0, -10, at=(.44, -.44, .52))), .03)
    return m


@icon("perks")
def fire_resistance():
    """A shield turning fire aside."""
    m, sheet = kit()
    shield(m, sheet, "#3a62a8", lambda r, at: (r.blotches(4, 10, "#4c78c4", 6), r.poly([at(-.46, .58), at(0, .58), at(0, -.58), at(-.46, -.2)], "#5a86d0"), r.creases(5, 5, 9, 2)))
    r = fire(sheet)
    hit = (.26, .02, .20)
    for a, tall, wide in ((-38, .84, .15), (-62, .92, .17), (-88, .66, .13), (-14, .60, .12)): tongue(m, r, (0, 0, 0), tall, wide, (.10, .04), turned(12, 0, a, at=hit))
    glint(m, *hit[:2], .7, .26)
    return m


@icon("perks")
def fluid_depth():
    """Puddle."""
    m, sheet = kit()
    r = sheet.region(64, 48, BLUE).blotches(3, 8, "#56b8f0", 5)
    light(r, 40, 45, .85, y0=20, y1=40), shade(r, 0, 20, .28)
    m.lathe([(0, -.40), (.22, -.36), (.38, -.20), (.42, .0), (.34, .22), (.16, .52), (0, .86)], r, 12)
    water = skin(sheet, "#46aee8", (32, 32), marks=2)
    puddle(m, (0, -.64, 0), .62, .52, water, .7, .10)
    for i in range(10):
        a = 2 * pi * i / 10 + .2
        c, s, tall = cos(a), sin(a), .14 + .10 * (i * 2 % 3)
        m.tube([(c * .34, -.60, s * .34, .13), (c * .48, -.56 + tall * .5, s * .46, .10), (c * .68, -.54 + tall, s * .62, .03)], water, 6, 2)
    fling(m, (0, -.50), "#46aee8", (-.62, .06, 0, .08), (.62, .10, 0, .085), (-.48, .36, 0, .05), (.52, .40, 0, .05))
    return m


@icon("perks")
def punch_card():
    """A punch card, nearly full, with a stub popping off."""
    m, sheet = kit()
    place = paired(FRONT, turned(0, 0, 10, at=(-.06, -.12, 0)))
    def card(r, at):
        r.poly([at(-.74, .44), at(.74, .44), at(.74, .20), at(-.74, .20)], "#d8302a")
        r.line([at(-.52, .32), at(.52, .32)], 4, WHITE, smooth=1)
        for i in range(8):
            x, y = -.54 + .36 * (i % 4), .00 - .30 * (i // 4)
            r.oval(*at(x, y), 7.5, 10, BLACK if i < 7 else GOLD)
            if i < 7: r.oval(*at(x, y), 5, 7, "#6a3f7c")
    panel(m, sheet, [(-.80, -.46), (-.74, -.52), (.74, -.52), (.80, -.46), (.80, .46), (.74, .52), (-.74, .52), (-.80, .46)], .05, "#fbf0d2", card, place, .02)
    ticket(m, paired(FRONT, turned(0, 0, -24, at=(.46, .58, .22))), .36, 3)
    sparks(m, (.46, .58, .2), (28, 74, 330), .46, .62)
    return m


@icon("perks")
def gravy_boat():
    """A gravy boat tipping out its last helping."""
    m, sheet = kit()
    lean = turned(8, 16, 16, at=(.10, .02, 0))
    china = sheet.region(128, 64, "#fff8ea")
    shade(china, 0, 36, .20), light(china, 78, 96, .5)
    china.fill("#d8302a", 0, 9, 128, 15).creases(6, 6, 8, 2)
    loft(m, [(-.44, .06, .30, .22), (-.38, .06, .34, .25), (-.32, .05, .20, .16), (-.24, .03, .34, .26), (-.08, .0, .54, .36), (.10, -.06, .66, .41), (.22, -.12, .74, .42)], china, 18, move=lean)
    gravy = skin(sheet, "#8a4a1c", (48, 32), marks=3)
    loft(m, [(.21, -.12, .66, .35), (.26, -.12, .62, .33)], gravy, 16, move=lean)
    m.tube([(.54, .18, 0, .07), (.80, .30, 0, .075), (.92, .10, 0, .075), (.80, -.12, 0, .07), (.44, -.12, 0, .06)], "#fff8ea", 7, 2, move=lean)
    x, y, z = lean((-.80, .22, 0))
    drip(m, [(x + .16, y + .04, z, .10), (x - .02, y, z, .11), (x - .08, y - .20, z, .09), (x - .08, y - .40, z, .10)], gravy)
    puddle(m, (x + .16, -.72, 0), .46, .32, gravy, 2, .08)
    for x, y, size in ((-.24, .62, .30), (.08, .74, .34), (.38, .70, .28)): wisp(m, x, y, size, "#fff6e4")
    return m


@icon("perks")
def interest():
    """Tickets going up."""
    m, sheet = kit()
    ticket(m, turned(0, 12, 20, at=(-.14, -.20, -.10)), .62, 3)
    ticket(m, turned(0, 16, -8, at=(-.08, -.34, .10)), .62, 3)
    path = [(.10, .16), (.34, .26), (.52, .52)]
    m.plate([(.06, .08), (.30, .12), (.52, .34), (.62, .54), (.80, .48), (.66, .94), (.22, .70), (.42, .62), (.34, .46), (.22, .32), (.02, .26)], .12, LEAF, lambda p: (p[0], p[1], p[2] - .02))
    return m


@icon("perks")
def leech():
    """Lifesteal: one big drop of blood."""
    m, sheet = kit()
    r = sheet.region(96, 80, "#c4161e").blotches(3, 7, "#d62c30", 6)
    shade(r, 0, 30, .32), light(r, 52, 66, .2)
    r.oval(60, 49, 3.4, 11, "#ffd9cf", turn=-6).oval(58.5, 66, 2.4, 2.6, "#ffd9cf")
    m.lathe([(0, -.74), (.24, -.71), (.43, -.60), (.55, -.42), (.58, -.22), (.53, .0), (.41, .22), (.27, .43), (.15, .64), (.06, .82), (0, .94)], r, 16)
    return m


@icon("perks")
def leftovers():
    """A takeaway box from last week, with something growing out of it."""
    m, sheet = kit()
    place = turned(10, 26, -6, at=(0, -.24, 0))
    r = sheet.region(128, 56, "#f6f1e6")
    shade(r, 40, 80, .20)
    r.poly([(8, 34), (20, 20), (32, 34), (20, 48)], "#d8302a", 2).creases(6, 6, 8, 2)
    block(m, (.98, .84, .82), r, (40, 40, 48), 1.24, move=place)
    slime = skin(sheet, SLIME, (48, 40), marks=3)
    for x, y, z, size in ((-.32, .46, .10, .27), (.04, .54, .06, .33), (.36, .46, .08, .26), (.02, .48, .30, .24)): m.ball(place((x, y, z)), size, slime, 10, 8)
    drip(m, [(-.30, .44, .54, .09), (-.29, .16, .54, .08), (-.29, -.04, .53, .08)], slime, move=place)
    drip(m, [(.26, .44, .55, .08), (.26, .24, .54, .07)], slime, move=place)
    for s in (-1, 1): m.plate([(-.44, 0), (.44, 0), (.30, .36), (-.30, .36)], .05, "#fffaf0", paired(place, turned(0, 90, 0, at=(s * .60, .40, 0))))
    for x, y, size in ((-.42, .56, .34), (.06, .74, .38), (.50, .56, .32)): wisp(m, x, y, size, "#a6e04a")
    return m


@icon("perks")
def max_health():
    """Max health."""
    m, sheet = kit()
    heart(m, 1.05)
    cross_ = [(-.09, .26), (.09, .26), (.09, .09), (.26, .09), (.26, -.09), (.09, -.09), (.09, -.26), (-.09, -.26), (-.09, -.09), (-.26, -.09), (-.26, .09), (-.09, .09)]
    m.plate(cross_, .10, WHITE, paired(turned(0, 14, 0), lambda p: (p[0], p[1] + .06, p[2] + .28)))
    return m


@icon("perks")
def move_speed():
    """Speed."""
    m, sheet = kit()
    shoe(m, sheet, paired(turned(0, 14, -14, at=(-.10, -.14, 0)), scaled(1.12)))
    wing(m, sheet, (.12, .06, .26), 1.0, 1, 4)
    for y, x, long in ((-.18, .54, .34), (-.36, .46, .46), (-.52, .36, .34)): m.lathe([(.02, 0), (.035, long * .2), (0, long)], WHITE, 5, INK * .7, aim((x, y, 0), (x + 1, y - .06, 0)))
    return m


@icon("perks")
def oil_residue():
    """Grease: a bottle of chili oil on its side, glugging out."""
    m, sheet = kit()
    lean = turned(0, 10, 118, at=(.14, .34, 0))  # Neck down to the left.
    glass = skin(sheet, "#e08a1a", (96, 64), marks=5)
    m.lathe([(0, -.62), (.27, -.62), (.31, -.54), (.31, .06), (.26, .20), (.12, .34), (.10, .56)], glass, 12, move=lean)
    m.lathe([(.10, .50), (.15, .51), (.15, .60), (.09, .61)], "#b3231f", 10, move=lean)
    m.lathe([(.32, -.42), (.335, -.41), (.335, -.03), (.32, -.02)], CREAM, 12, INK * .7, lean)
    pepper(m, sheet, paired(lean, paired(turned(0, 0, -60, at=(0, -.22, .36)), scaled(.30))))
    x, y, z = lean((0, .60, 0))
    oil = skin(sheet, "#f0a81e", (32, 32), marks=2)
    m.tube([(x + .06, y + .03, z, .07), (x - .05, y - .06, z, .09), (x - .09, y - .24, z, .06), (x - .09, -.44, z, .07), (x - .08, -.58, z, .14)], oil, 7, 2)
    puddle(m, (x + .12, -.66, 0), .60, .42, oil, 2, .09)
    fling(m, (x - .08, -.62), "#f0a81e", (x + .34, -.32, 0, .07), (x - .46, -.28, 0, .06))
    return m


@icon("perks")
def the_works():
    """A dog with everything on it."""
    m, sheet = kit()
    place = paired(turned(24, 14, 16, at=(0, -.10, 0)), scaled(1.24))
    bun(m, sheet, move=place)
    link(m, [(-.70, .10, 0, .17), (0, .06, 0, .18), (.70, .10, 0, .17)], "#c4442c", smooth=4, knots=False, move=place)
    m.tube([(-.56 + .14 * i, .27, .09 * (-1) ** i, .045) for i in range(9)], "#ffcf28", 6, 3, move=place)
    for i, (x, z) in enumerate(((-.48, -.12), (-.26, .16), (-.05, -.15), (.18, .16), (.38, -.13), (.52, .12))):
        m.ball(place((x, .29, z)), .075, (LEAF, "#e8453a", "#fff6e4")[i % 3], 7, 5, INK * .7)
    for x, z in ((-.36, .05), (.08, .03), (.46, .0)): m.tube([(x - .08, .30, z, .03), (x, .40, z, .04), (x + .09, .32, z, .03)], "#a65ac8", 6, 2, move=place)
    sparks(m, (0, .22, .1), (62, 90, 118), .50, .74)
    return m


@icon("perks")
def overload_damage():
    """Overload: a battery past its limit."""
    m, sheet = kit()
    burst(m, (0, 0, -.22), .92, ("#f0a81e", "#ffe04a"), 9)
    lean = turned(0, 0, -18)
    r = sheet.region(96, 56, "#cc2a24").creases(4, 7, 8, 2)
    light(r, 26, 32, .5), shade(r, 72, 96, .28)
    r.poly([(66, 6), (46, 30), (57, 30), (50, 50), (72, 24), (61, 24), (72, 6)], "#ffd428", 2)
    m.lathe([(.30, -.44), (.30, .42)], r, 12, move=lean)
    steel = metal(sheet, 64, 16, "#b4bac8", 2)
    for a, b in ((-.60, -.42), (.40, .54)): m.lathe([(.27, a), (.32, a + .03), (.32, b - .03), (.27, b)], steel, 12, move=lean)
    m.lathe([(.12, .53), (.12, .64), (.09, .66)], steel, 9, move=lean)
    zap(m, (-.50, .30, .1), (-.84, .74, .1), .12), zap(m, (.46, -.20, .1), (.86, -.56, .1), .12)
    return m


@icon("perks")
def pickup_range():
    """Pickup radius: a magnet for tickets."""
    m, sheet = kit()
    lean = turned(0, 6, 14, at=(-.34, -.16, 0))
    bend = [(.40, .32), (.10, .33), (-.18, .24), (-.32, 0), (-.18, -.24), (.10, -.33), (.40, -.32)]
    m.tube([(x, y, 0, .15) for x, y in bend], skin(sheet, "#cc2a24", (48, 64), marks=5), 8, 2, move=lean)
    for y in (-.32, .325): m.lathe([(.15, 0), (.165, .02), (.165, .18), (.15, .20)], metal(sheet, 32, 16, "#dfe3ec", 1), 8, move=paired(lean, turned(0, 0, -90, at=(.38, y, 0))))
    for x, y, roll in ((.62, .56, 14), (.74, .06, 4), (.62, -.46, -14)): ticket(m, turned(0, 14, roll, at=(x, y, 0)), .24)
    for x, y, a in ((.30, .44, 24), (.38, .02, 6), (.26, -.40, -20)):
        c, s = cos(a * pi / 180), sin(a * pi / 180); m.lathe([(0, 0), (.03, .10), (0, .16)], "#ffd028", 5, INK * .7, aim((x, y, 0), (x + c, y + s, 0)))
    return m


@icon("perks")
def regen():
    """Regeneration."""
    m, sheet = kit()
    heart(m, .72, (0, -.02, 0))
    r = skin(sheet, LEAF, (32, 48), marks=4)
    for turn in (0, 180):
        spin = paired(FRONT, turned(0, 0, turn))
        m.tube([(cos(a) * .76, sin(a) * .76, 0, w) for a, w in ((k * pi / 180, w) for k, w in ((198, .03), (176, .07), (150, .09), (122, .10), (96, .10), (70, .10)))], r, 7, 2, move=spin, squash=.7)
        a = 72 * pi / 180
        base = (cos(a) * .76, sin(a) * .76)
        m.plate([(-.24, 0), (.24, 0), (0, .36)], .12, LEAF, paired(spin, lambda p: turned(0, 0, 162 + 80, at=(*base, -.06))((p[0], p[1], p[2]))))
    return m


@icon("perks")
def shatter_damage():
    """Shatter."""
    m, sheet = kit()
    lean = turned(0, 0, -50, at=(-.08, .22, 0))
    grip = skin(sheet, WOOD, (32, 64), marks=5)
    m.tube([(0, .16, 0, .075), (0, .80, 0, .08), (0, .92, 0, .10), (0, .98, 0, .08)], grip, 7, move=lean)
    head = metal(sheet, 144, 48, "#a4aabb", 8)
    block(m, (.74, .44, .44), head, (48, 48, 48), move=lean)
    r = icy(sheet)
    for i in range(11):
        a = 2 * pi * i / 11
        long = .80 if i % 2 else .54
        shard(m, r, (.10 + cos(a) * .10, -.66, sin(a) * .10), (.10 + cos(a) * long, -.56 + .22 * (i % 3), sin(a) * long * .8), .13)
    for x, y in ((-.72, -.10), (.74, -.02), (.56, .22), (-.56, -.34)): shard(m, r, (x, y - .10, .1), (x + .05, y + .12, .1), .07, INK * .8, .2)
    return m


@icon("perks")
def soak_duration():
    """Soaking: a fat sponge, dripping."""
    m, sheet = kit()
    r = sheet.region(224, 72, "#f7cf3a").blotches(4, 34, "#ffe273", 5)
    pores = ((12, 15, 5), (31, 11, 3), (47, 19, 6.5), (68, 12, 4), (84, 20, 5), (22, 31, 3.5), (62, 32, 3.5), (36, 38, 5), (80, 38, 3), (10, 42, 4), (52, 45, 3), (70, 46, 4.5), (24, 47, 2.6), (88, 8, 2.4))
    for left, wide in ((0, 96), (96, 48), (144, 80)):
        for x, y, size in pores:
            if x > wide - 6: continue
            if left == 144: y = y * 1.35
            r.oval(left + x, y, size, size * .86, "#a96a08", 1.4).oval(left + x + size * .2, y + size * .25, size * .6, size * .45, "#c98a14")
    # The scourer underneath.
    r.fill("#2f9a4c", 0, 55, 144, 72).blotches(9, 30, "#46b862", 3, box=(3, 59, 141, 70)).line([(0, 55), (144, 55)], 2.2, BLACK, smooth=1)
    squash = lambda p: (p[0] * (1 + .05 * sin(5 * p[1])), p[1] + .05 * sin(3.2 * p[0] + .6), p[2])
    lean = turned(20, -26, 8, at=(0, .10, 0))
    cushion(m, (1.42, .72, .86), r, (96, 48, 80), .13, lean, squash)
    water = "#46aee8"
    for x, z, low in ((-.52, .40, .22), (-.12, .42, .40), (.34, .42, .26)):
        a = lean(squash((x, -.30, z))); drip(m, [(*a, .07), (a[0], a[1] - low * .5, a[2] + .01, .055), (a[0], a[1] - low, a[2] + .01, .08)], water)
    for x, y in ((-.34, -.72), (.30, -.74)): m.lathe([(0, -.09), (.07, -.055), (.075, .01), (0, .16)], water, 7, INK * .8, turned(at=(x, y, .40)))
    return m


@icon("perks")
def virulence():
    """Contagion."""
    m, sheet = kit()
    r = sheet.region(64, 48, "#7cb82c").blotches(3, 12, "#9ad444", 6).blotches(7, 8, "#5a9220", 4).creases(5, 4, 9, 2)
    for x, y, z, s in ((0, .10, -.16, .50), (-.36, -.10, -.06, .34), (.42, -.06, -.08, .34), (-.20, .44, -.12, .30), (.26, .46, -.12, .30), (-.46, -.40, .02, .24), (0, -.42, -.04, .34), (.42, -.42, .02, .26), (-.66, -.52, .04, .14), (.70, -.34, 0, .16)): m.ball((x, y, z), (s, s * .88, s * .8), r, 9, 7)
    skull(m, sheet, paired(turned(0, 16, 0, at=(.06, .06, .22)), scaled(.72)), "#d4ec8c")
    for x, y, s in ((-.70, .28, .07), (.74, .34, .08), (-.52, .70, .05), (.62, .68, .045), (.0, .90, .05)): m.ball((x, y, 0), s, "#9ad444", 7, 5, INK * .8)
    return m


# --- Perks from the prize counter -------------------------------------------

@icon("prizes")
def asbestos_mitts():
    """Asbestos Mitts."""
    m, sheet = kit()
    lean = paired(FRONT, turned(0, 0, -20, at=(-.04, -.04, 0)))
    r = fire(sheet)
    for x, tall, wide, bend in ((-.06, .74, .15, -.08), (.16, .92, .18, .08), (.38, .72, .15, .10), (.52, .46, .11, .08)): tongue(m, r, (x, .16, -.26), tall, wide, (bend, 0))
    def quilt(r, at):
        for i in range(-6, 14): r.line([(i * 14, 0), (i * 14 + 50, 100)], 2.2, "#7c1414", smooth=1), r.line([(i * 14 + 40, 0), (i * 14 - 10, 100)], 2.2, "#7c1414", smooth=1)
    panel(m, sheet, spline([(-.30, -.36), (.30, -.36), (.36, .10), (.30, .50), (.04, .64), (-.24, .52), (-.34, .10)], 2, True), .16, "#cc2a28", quilt, lean, .08)
    m.tube([(-.20, -.22, .02, .13), (-.44, -.02, .02, .15), (-.56, .20, .02, .15), (-.56, .32, .02, .09)], skin(sheet, "#cc2a28", (40, 40), marks=5), 8, 2, move=lean)
    cuff = sheet.region(64, 24, "#f0e2c0").creases(4, 4, 7, 2)
    m.lathe([(.28, .20, -.70), (.32, .23, -.68), (.32, .23, -.40), (.29, .19, -.38)], cuff, 12, move=lean)
    return m


@icon("prizes")
def bite_back():
    """Bite Back: wind-up chompers."""
    m, sheet = kit()
    turn = turned(0, 10, 0, at=(.06, .06, 0))
    red = sheet.region(96, 48, "#d8282a").blotches(4, 12, "#ec4a44", 4).creases(6, 7, 8, 2)
    light(red, 52, 58, .5), shade(red, 0, 24, .28)
    tooth = sheet.region(20, 24, "#fdf8e8")
    shade(tooth, 14, 20, .16), light(tooth, 3, 7, .8)
    m.ball(turn((0, -.02, -.06)), (.40, .34, .34), "#5a0d18", 12, 7, 0)  # The dark of the mouth.
    m.ball(turn((0, -.14, .16)), (.20, .09, .26), "#ee6f86", 9, 6, INK * .6)
    for up in (1, -1):
        tip = turned(-17 if up > 0 else 9, 0, 0, about=(0, 0, -.42))
        jaw = lambda p, tip=tip: turn(tip(p))
        rows = [(1.0, .20), (1.06, .30), (1.0, .42), (.78, .53), (.42, .59)]
        gum = lambda k, y: [(sin(a) * .54 * k, up * y, .02 + cos(a) * .52 * k) for a in (2 * pi * i / 18 for i in range(19))]
        points, st = [], []
        for t, (k, y) in enumerate([(.80, .20), *rows, (0, .60)]):
            points += gum(k, y); st += [((i / 18 + .5) % 1.0001, t / 6) for i in range(19)]
        faces = [(a * 19 + i, a * 19 + i + 1, a * 19 + i + 20) for a in range(6) for i in range(18)] + [(a * 19 + i, a * 19 + i + 20, a * 19 + i + 19) for a in range(6) for i in range(18)]
        m.part(points, st, faces if up > 0 else [f[::-1] for f in faces], red, move=jaw)
        for i in range(8):
            a = (i - 3.5) * .385
            high = .22 if abs(i - 3.5) < 1 else .19
            shape = [(-.092, .06), (.092, .06), (.098, -high * .6), (.070, -high), (-.070, -high), (-.098, -high * .6)]
            m.plate(shape, .09, tooth, lambda p, a=a: jaw(add(turned(0, a * 180 / pi, 0)((p[0], p[1] * up, p[2] - .045 if up > 0 else .045 - p[2])), (sin(a) * .50, up * .235, .02 + cos(a) * .48))), INK * .75)
    gold = metal(sheet, 48, 24, GOLD, 2)
    for s in (-1, 1):
        x, y, z = turn((.25 * s, -.60, .02))
        m.tube([(x, y + .04, z, .07), (x, y - .10, z, .07)], gold, 7)
        m.ball((x + .02 * s, y - .16, z + .12), (.18, .10, .29), gold, 10, 6)
    # The key.
    m.tube([(-.44, .02, 0, .05), (-.74, .04, 0, .05)], gold, 7)
    for s in (-1, 1): m.tube([(-.82 + sin(2 * pi * i / 12) * .12, .04 + s * .155 + cos(2 * pi * i / 12) * .135, 0, .05) for i in range(12)], gold, 6, closed=True)
    m.ball((-.80, .04, 0), .08, gold, 7, 5)
    return m


@icon("prizes")
def bottomless_cup():
    """Bottomless Cup."""
    m, sheet = kit()
    cup = sheet.region(128, 72, "#e4d2f6")
    for i in range(-2, 4):
        x = i * 128 / 3 + 20
        cup.poly([(x, 72), (x + 24, 72), (x + 70, 0), (x + 46, 0)], "#8a4cc4", 2.4)
    for x in (72, 8, 136):
        eight = [(x + sin(2 * pi * i / 20) * 19, 36 + sin(4 * pi * i / 20) * 9) for i in range(21)]
        cup.line(eight, 11, BLACK, smooth=1).line(eight, 7, WHITE, smooth=1)
    shade(cup, 92, 128, .25), light(cup, 40, 46, .4)
    m.lathe([(.30, -.68), (.34, -.65), (.45, .24)], cup, 12)
    lid = sheet.region(64, 24, CREAM)
    shade(lid, 44, 64, .22), light(lid, 18, 28, .5), lid.line([(0, 15), (64, 15)], 1.8, darker(CREAM, .5), smooth=1)
    m.lathe([(.48, .22), (.51, .25), (.51, .32), (.46, .37), (.36, .38), (.05, .34)], lid, 12)
    straw = sheet.region(20, 60, WHITE)
    for i in range(6): straw.poly([(0, i * 11 + 2), (20, i * 11 - 2), (20, i * 11 + 4), (0, i * 11 + 8)], "#8a4cc4")
    m.tube([(.05, .30, 0, .062), (.10, .66, 0, .062), (.15, .74, 0, .066), (.42, .82, 0, .062)], straw, 6)
    return m


@icon("prizes")
def extra_padding():
    """Extra Padding: a puffer vest, unzipped at the neck."""
    m, sheet = kit()
    turn = turned(4, 14, 0, at=(0, -.02, 0))
    puff = sheet.region(48, 96, "#d42c2a").blotches(3, 16, "#e84a42", 4).blotches(8, 8, "#b01f22", 3).creases(5, 9, 7, 1.8)
    round_ = lambda a, w, d, y, size: (sin(a * pi / 180) * w, y, cos(a * pi / 180) * d, size)
    arc = lambda a, b, w, d, y, size, n: [round_(a, w, d, y, size * .8)] + [round_(a + (b - a) * i / n, w, d, y, size) for i in range(1, n)] + [round_(b, w, d, y, size * .8)]
    lining = "#3a0f1c"
    m.lathe([(.36, .20, -.62), (.38, .22, -.3), (.36, .20, .1), (.28, .18, .42), (.17, .14, .60)], lining, 14, line=0, move=turn)
    for i, (w, d) in enumerate(((.47, .27), (.50, .29), (.47, .28))):  # Below the arms, all the way round.
        m.tube(arc(7, 353, w, d, -.58 + i * .275, .165, 18), puff, 8, move=turn)
    small = sheet.region(40, 20, "#d42c2a").blotches(3, 5, "#e84a42", 2.5)
    for s in (-1, 1):  # Beside the arms: a panel in front and one behind, meeting over the shoulder.
        for z in (.25, -.25):
            m.tube([(.10 * s, .24, z, .12), (.22 * s, .24, z * .96, .155), (.37 * s, .24, z * .76, .13)], small, 8, 2, move=turn)
            m.tube([(.17 * s, .48, z * .84, .11), (.27 * s, .485, z * .72, .14), (.42 * s, .48, z * .5, .13)], small, 8, 2, move=turn)
        m.tube([(.30 * s, .56, .12, .10), (.37 * s, .60, 0, .12), (.30 * s, .56, -.12, .10)], small, 8, 2, move=turn)
        m.tube([(s * (.50 - .04 * cos(a)), .25 + cos(a) * .25, sin(a) * .19, .036) for a in (2 * pi * i / 14 for i in range(14))], "#8c161c", 6, closed=True, line=INK * .8, move=turn)
    m.tube([(-.2, .30, -.26, .15), (.2, .30, -.26, .15)], small, 8, move=turn)
    m.tube(arc(40, 320, .23, .19, .72, .115, 12), small, 8, move=turn)
    # The zip, done up to the chest.
    teeth = sheet.region(12, 64, "#dfe3ec")
    for y in range(2, 64, 6): teeth.line([(0, y), (12, y)], 2, BLACK, smooth=1)
    m.box(turn((0, -.27, .425)), (.075, .92, .05), teeth, (4, 14, 0), INK * .8)
    for s in (-1, 1): m.tube([(.03 * s, .18, .40, .026), (.08 * s, .36, .375, .026), (.135 * s, .56, .33, .026), (.15 * s, .80, .27, .024)], "#dfe3ec", 5, line=INK * .7, move=turn)
    m.box(turn((0, .15, .455)), (.10, .10, .05), GOLD, (4, 14, 0), INK * .7), m.box(turn((0, .04, .47)), (.055, .13, .035), GOLD, (4, 14, 8), INK * .7)
    return m


@icon("prizes")
def fat_tips():
    """Fat Tips: a very pleased pig."""
    m, sheet = kit()
    hide = skin(sheet, "#ee86ac", (96, 56), marks=5)
    m.ball((.06, 0, -.04), (.60, .46, .46), hide, 12, 8)
    look = turned(0, -24, 0, at=(-.16, .02, .12))
    m.ball(look((0, .02, .22)), (.34, .33, .26), hide, 10, 7, INK * .9)
    m.lathe([(.15, .0), (.17, .03), (.17, .14), (.14, .17)], "#f7a8c4", 10, move=paired(look, turned(90, 0, 0, at=(0, -.05, .42))))
    for s in (-1, 1):
        m.ball(look((.06 * s, -.05, .60)), (.03, .05, .02), "#8c3458", 6, 4, 0)
        m.tube([(*look((.19 * s + x, .11 + y, .45 - abs(s * .19 + x) * .25)), .022) for x, y in ((-.075, -.02), (-.04, .04), (.04, .04), (.075, -.02))], BLACK, 5, 2, 0)
        m.plate([(-.11, -.04), (.11, -.04), (.05 * s, .22)], .05, "#e06a98", paired(look, turned(-20, 0, -26 * s, at=(.22 * s, .28, .18))))
    for x, z in ((-.26, .24), (.36, .24), (-.22, -.26), (.38, -.26)): m.lathe([(.11, -.62), (.13, -.58), (.14, -.34)], hide, 8, move=turned(at=(x, 0, z)))
    m.tube([(.62, .10, -.06, .035), (.74, .14, -.06, .035), (.76, .26, -.04, .035), (.68, .26, .02, .035), (.70, .16, .04, .03), (.84, .16, .02, .015)], "#e06a98", 5, 2)
    m.box((.12, .45, 0), (.36, .04, .09), "#7c2c4c", line=INK * .6)
    ticket(m, turned(0, 16, 78, at=(.12, .66, 0)), .34)
    return m


@icon("prizes")
def good_scraps():
    """Good Scraps."""
    m, sheet = kit()
    foam = sheet.region(144, 32, "#f2ead6").creases(4, 7, 8, 2)
    shade(foam, 48, 96, .2)
    block(m, (.98, .36, .70), foam, (48, 48, 48), 1.14, turned(at=(0, -.40, 0)))
    block(m, (1.18, .05, .86), foam, (48, 48, 48), move=turned(at=(0, -.20, 0)))
    lid = turned(-22, 0, 0, at=(0, -.16, -.42))
    block(m, (1.16, .70, .20), foam, (48, 48, 48), .90, paired(lid, turned(at=(0, .36, -.06))))
    m.plate([(-.44, .08), (.44, .08), (.40, .62), (-.40, .62)], .02, "#d8ccb0", paired(lid, turned(at=(0, 0, .045))), INK * .5)
    rice = skin(sheet, "#f6f0dc", (32, 24), marks=3)
    m.ball((-.32, -.14, .12), (.24, .15, .24), rice, 9, 6, lump=lambda p: 1 + .08 * sin(9 * p[0]) * sin(8 * p[2]))
    for i in range(7): m.ball((-.34 + .11 * cos(i * 2.4), -.01, .14 + .10 * sin(i * 2.4)), .035, "#5fae2c", 6, 4, INK * .6)
    meat = skin(sheet, "#b8641e", (48, 40), marks=5)
    m.tube([(-.08, -.06, .06, .10), (.06, .0, .08, .20), (.24, .06, .08, .17), (.38, .14, .08, .07)], meat, 9, 2)
    m.tube([(.36, .13, .08, .05), (.54, .22, .08, .045)], "#fbf5e4", 6)
    for z in (-.04, .06): m.ball((.57, .24 + z * .3, .08 + z), .06, "#fbf5e4", 6, 5, INK * .8)
    for x, z in ((.18, .28), (.34, .24), (.44, .10), (.06, .30)): m.box((x, -.12, z), (.13, .12, .13), "#e07a24", (14, 40 * x * 5, 10), INK * .8)
    sparks(m, (.44, .26, 0), (28, 52, 76), .36, .60)
    return m


@icon("prizes")
def greasy_apron():
    """Greasy Apron."""
    m, sheet = kit()
    def stains(r, at):
        r.creases(4, 8, 10, 2)
        for x, y, s in ((-.16, .30, 9), (.20, -.30, 10), (-.24, -.44, 6), (.24, .10, 5)):
            r.oval(*at(x, y), s, s * .8, "#e8941e", 1.6)
            u, v = at(x, y); r.line([(u, v), (u + 1, v + s * 2.1)], s * .7, "#e8941e", 1.4, 1, .8).oval(u, v, s * .7, s * .5, "#f4b23c")
        r.line([at(-.22, -.06), at(-.22, -.34), at(.22, -.34), at(.22, -.06), at(-.22, -.06)], 2.2, BLACK, smooth=1)
    edge = [(-.20, .60), (.20, .60), (.24, .30), (.44, .10), (.52, -.66), (0, -.72), (-.52, -.66), (-.44, .10), (-.24, .30)]
    panel(m, sheet, edge, .05, "#f6f1e2", stains, FRONT, .02)
    m.tube([(*FRONT((x, y, 0)), .04) for x, y in ((-.17, .56), (-.19, .80), (-.10, .96), (.10, .96), (.19, .80), (.17, .56))], "#f6f1e2", 6, 2)
    for s in (-1, 1):
        for x, y in ((.80, .12), (.72, -.16)): m.tube([(*FRONT((s * .42, .06, 0)), .045), (*FRONT((s * (.42 + x) / 2, (.10 + y) / 2 + .07, .04)), .055), (*FRONT((s * x, y, 0)), .03)], "#f6f1e2", 5, 2)
    a = FRONT((.20, -.44, .07)); drip(m, [(*a, .06), (a[0], a[1] - .12, a[2], .045), (a[0], a[1] - .30, a[2], .055)], "#e8941e", line=INK * .8)
    return m


@icon("prizes")
def long_arms():
    """Long Arms: an extending grabber."""
    m, sheet = kit()
    lean = paired(FRONT, turned(0, 0, 24))
    red = skin(sheet, "#cc2a28", (32, 48), marks=4)
    m.tube([(-.92 + cos(2 * pi * i / 12) * .15, sin(2 * pi * i / 12) * .22, 0, .065) for i in range(12)], red, 7, closed=True, move=lean)
    bar = metal(sheet, 32, 24, "#b4bac8", 1)
    for i in range(3):
        x = -.70 + i * .32
        for s in (-1, 1):
            m.tube([(x, -.17 * s, .035 * s, .04), (x + .32, .17 * s, .035 * s, .04)], bar, 6, move=lean, line=INK * .8)
            m.lathe([(.05, -.10), (.05, .10)], "#6d7488", 7, INK * .7, paired(lean, turned(90, 0, 0, at=(x + .32, .17 * s, 0))))
        m.lathe([(.05, -.10), (.05, .10)], "#6d7488", 7, INK * .7, paired(lean, turned(90, 0, 0, at=(x + .16, 0, 0))))
    for s in (-1, 1): m.tube([(.24, .15 * s, 0, .06), (.38, .32 * s, 0, .075), (.62, .34 * s, 0, .075), (.80, .20 * s, 0, .06), (.82, .10 * s, 0, .035)], red, 7, 2, move=lean)
    ticket(m, paired(lean, turned(0, 0, 90, at=(.78, 0, 0))), .27)
    return m


@icon("prizes")
def coupon_book():
    """Coupon Book: a pad of coupons on a stub, the top one marked down."""
    m, sheet = kit()
    lean = paired(FRONT, turned(0, 0, 10))
    page = [(-.72, -.42), (.72, -.42), (.72, .42), (-.72, .42)]
    for i, (roll, color) in enumerate(((-9, "#e0952a"), (-4, "#d8302a"))):
        panel(m, sheet, page, .03, color, None, paired(lean, turned(0, 0, roll, at=(.04 * (2 - i), -.05 * (2 - i), -.16 + .08 * i))), .01)
    def coupon(r, at):
        for i in range(7): r.line([at(-.40, -.36 + i * .11), at(-.40, -.31 + i * .11)], 3, BLACK, smooth=1)
        r.line([at(-.02, -.22), at(.42, .24)], 6, "#c8281e", smooth=1)
        for x, y in ((-.02, .15), (.42, -.13)): r.oval(*at(x, y), 9, 13, "#c8281e").oval(*at(x, y), 4, 6.5, "#fbf0d2")
    panel(m, sheet, page, .04, "#fbf0d2", coupon, lean, .01)
    panel(m, sheet, [(-.13, -.47), (.13, -.47), (.13, .47), (-.13, .47)], .10, "#2f8f4a", None, paired(lean, turned(at=(-.68, 0, 0))), .03)
    for y in (-.24, .24): m.ball(lean((-.68, y, .12)), .05, STEEL, 7, 5, INK * .7)
    return m


@icon("prizes")
def on_a_rail():
    """On a Rail."""
    m, sheet = kit()
    tip = turned(4, 6, -14, at=(0, 0, 0))
    blue = skin(sheet, "#2f7fc8", (128, 48), marks=6)
    for x in (32, 96): blue.poly([(x + 5, 8), (x - 8, 24), (x, 24), (x - 5, 40), (x + 9, 20), (x + 1, 20), (x + 8, 8)], "#ffd428", 1.8)
    loft(m, [(-.24, 0, .46, .24), (-.16, .04, .58, .30), (.0, .04, .60, .31), (.10, .0, .52, .29)], blue, 14, move=tip)
    m.lathe([(.44, .24, .09), (.42, .22, .12)], "#1c2c4c", 12, INK * .3, paired(tip, turned(at=(-.02, 0, 0))))
    seat = skin(sheet, "#e8742a", (32, 32), marks=3)
    for x in (-.26, .10):
        block(m, (.12, .44, .42), sheet.region(48, 24, "#e8742a").creases(3, 3, 6, 2), (16, 16, 16), .86, paired(tip, turned(0, 0, 10, at=(x, .28, 0))))
        m.tube([(x + .22, .10, -.16, .03), (x + .20, .34, -.16, .03), (x + .20, .34, .16, .03), (x + .22, .10, .16, .03)], STEEL, 5, line=INK * .8, move=tip)
    m.ball(tip((.62, -.04, .14)), .07, "#fff0a0", 7, 5, INK * .8), m.ball(tip((.62, -.04, -.14)), .07, "#fff0a0", 7, 5, INK * .8)
    for x in (-.32, .34):
        for z in (-.26, .26): m.lathe([(.09, -.04), (.13, -.03), (.13, .03), (.09, .04)], IRON, 10, move=paired(tip, turned(90, 0, 0, at=(x, -.27, z))))
    rail = lambda x: -.42 - .10 * sin(x * 2.4)
    for i in range(6):
        x = -.86 + i * .34
        m.box(tip((x, rail(x) - .06, 0)), (.12, .06, .78), WOOD, (4, 6, -14 - 14 * cos(x * 2.4)), INK * .8)
    for z in (-.26, .26): m.tube([(x, rail(x), z, .04) for x in (-1.0 + .2 * i for i in range(11))], STEEL, 6, move=tip)
    for y, x in ((.28, -.70), (.12, -.82), (-.04, -.76)): m.lathe([(0, 0), (.03, .26), (.015, .34)], "#7cc4f4", 5, INK * .7, aim((x - .34, y + .16, 0), (x, y + .08, 0)))
    return m


@icon("prizes")
def opening_float():
    """Opening Float: a till with two tickets in it."""
    m, sheet = kit()
    red = sheet.region(144, 40, "#c8302a").blotches(3, 9, "#dc4a40", 5).creases(4, 7, 9, 2)
    shade(red, 48, 96, .28)
    block(m, (.92, .40, .74), red, (48, 48, 48), move=turned(at=(0, -.46, -.06)))
    block(m, (.92, .46, .50), red, (48, 48, 48), .92, turned(at=(0, -.06, -.18)))
    keys = turned(-34, 0, 0, at=(0, -.10, .16))
    block(m, (.84, .44, .14), red, (48, 48, 48), move=keys)
    for i in range(4):
        for j in range(3): m.box(keys((-.29 + .19 * i, .12 - .13 * j, .09)), (.13, .09, .07), ("#f6f1e2", "#f6f1e2", "#8fd0a0")[j if i == 3 else 0], (-34, 0, 0), INK * .7)
    show = turned(-10, 0, 0, at=(0, .42, -.18))
    block(m, (.74, .34, .16), red, (48, 48, 48), move=show)
    m.box((0, .23, -.18), (.16, .18, .12), "#8e1f1c")
    glass = sheet.region(48, 20, "#1f4a3c").line([(8, 5), (8, 15)], 2.4, "#8cf0a0", smooth=1).line([(18, 5), (26, 5), (26, 10), (18, 10), (18, 15), (26, 15)], 2.4, "#8cf0a0", smooth=1)
    m.plate([(-.29, -.10), (.29, -.10), (.29, .10), (-.29, .10)], .02, glass, paired(show, turned(at=(0, 0, .085))), INK * .6)
    drawer = metal(sheet, 96, 24, "#8d93a5", 3)
    block(m, (.86, .24, .46), drawer, (32, 32, 32), move=turned(at=(0, -.52, .44)))
    m.box((0, -.40, .43), (.76, .02, .36), "#2c2a36", line=0)
    m.ball((0, -.52, .70), .055, GOLD, 7, 5, INK * .8)
    for x, roll in ((-.20, 8), (.18, -8)): ticket(m, paired(turned(-52, 0, 0, at=(x, -.34, .46)), turned(0, 0, roll)), .19)
    return m


@icon("prizes")
def quick_feet():
    """Quick Feet."""
    m, sheet = kit()
    for at, size in (((.16, .26, -.26), .88), ((-.10, -.20, .22), .96)):
        move = paired(turned(0, 10, -8, at=at), scaled(size))
        shoe(m, sheet, move, tall=.52)
        x, y, z = move((.20, .20, .20)); zap(m, (x + .05, y + .16, z), (x - .05, y - .20, z), .09, thick=.05)
    zap(m, (.50, .56, 0), (1.02, .84, 0), .12), zap(m, (.42, .0, .2), (.98, .18, .2), .12)
    return m


@icon("prizes")
def regulars():
    """Regulars: best of friends."""
    m, sheet = kit()
    dog = skin(sheet, "#d2562e", (48, 56), marks=3)
    roll = skin(sheet, "#d79a45", (48, 56), marks=5)
    for s, sauce in ((-1, MUSTARD), (1, "#b81c1c")):
        place = paired(turned(0, 18, -9 * s, at=(.36 * s, .0, 0)), scaled(.92))
        for side in (-1, 1): m.tube([(.20 * side, y, -.05, w) for y, w in ((-.50, .10), (-.38, .17), (0, .19), (.32, .17), (.44, .09))], roll, 8, 2, move=place)
        m.tube([(0, y, .06, w) for y, w in ((-.62, .06), (-.52, .15), (0, .19), (.48, .18), (.62, .12), (.68, .04))], dog, 9, 2, move=place)
        m.tube([(.05 * (-1) ** i, -.44 + .08 * i, .26, .03) for i in range(6)], sauce, 5, 2, INK * .7, move=place)
        for e in (-1, 1):
            m.ball(place((.075 * e, .36, .22)), (.055, .075, .04), WHITE, 7, 5, INK * .6)
            m.ball(place((.075 * e + .02, .36, .258)), (.026, .038, .014), BLACK, 6, 4, 0)
        m.plate([(-.11, .04), (.11, .04), (.06, -.07), (-.06, -.07)], .03, "#4e0a12", paired(place, turned(at=(0, .20, .235))), INK * .5, 2)
        m.tube([(.32 * s, .04, .05, .04), (.50 * s, .10, .10, .04), (.58 * s, .30, .12, .04)], dog, 6, 2, move=place)
        x, y, z = place((.60 * s, .38, .12)); m.ball((x, y, z), .09, WHITE, 7, 5)
        for f in (-1, 0, 1): m.tube([(x + .04 * f, y + .04, z, .028), (x + .08 * f, y + .15, z, .03)], WHITE, 5, line=INK * .7)
        for e in (-1, 1):
            m.tube([(.10 * e, -.52, .02, .035), (.11 * e, -.74, .04, .035)], BLACK, 5, line=0, move=place)
            m.ball(place((.12 * e, -.78, .10)), (.08, .05, .13), "#5a3420", 7, 5, INK * .8)
        if s < 0:
            m.ball(place((0, .64, .04)), (.22, .15, .22), "#cc2a28", 9, 6), m.ball(place((-.02, .58, .26)), (.17, .035, .16), "#cc2a28", 8, 4)
        else: m.lathe([(.20, .15, .56), (.23, .17, .58), (.21, .10, .84), (.17, .03, .86)], sheet.region(48, 20, WHITE).fill("#cc2a28", 0, 12, 48, 16), 10, move=place)
    return m


@icon("prizes")
def second_wind():
    """Second Wind: not staying buried."""
    m, sheet = kit()
    stone = [(-.46, -.62), (-.46, .30), (-.40, .52), (-.24, .68), (0, .74), (.24, .68), (.40, .52), (.46, .30), (.46, -.62)]
    def carve(r, at):
        r.blotches(4, 16, "#a9b0be", 6).blotches(9, 9, "#6f7686", 5).creases(5, 6, 9, 2)
        for path in ([(-.27, .20), (-.27, .46), (-.13, .44), (-.13, .34), (-.27, .32), (-.12, .20)], [(0, .20), (0, .46)], [(.12, .20), (.12, .46), (.27, .44), (.26, .33), (.12, .32)]):
            r.line([at(*p) for p in path], 5, "#2b2838", smooth=1)
        r.line([at(.46, .10), at(.30, .04), at(.34, -.08), at(.18, -.16)], 3, BLACK, smooth=1)
    panel(m, sheet, stone, .13, "#8d94a4", carve, turned(0, 14, 7, at=(-.24, .12, -.24)), .04)
    dirt = sheet.region(72, 40, "#7a4a26").blotches(3, 16, "#98622f", 4).blotches(8, 10, "#55301a", 3).creases(6, 6, 7, 2)
    m.ball((0, -.64, .02), (.86, .24, .52), dirt, 14, 7, lump=lambda p: 1 + .07 * sin(9 * p[0] + 4 * p[2]))
    for x, y, z, size in ((.02, -.42, .44, .09), (.70, -.42, .34, .10), (.86, -.24, .2, .055), (.12, -.22, .34, .05), (.24, -.42, .52, .08)): m.ball((x, y, z), (size, size * .8, size), dirt, 6, 4, INK * .8)
    # A frankfurter arm and its glove, punched up through the dirt.
    fist = paired(turned(0, 0, -8, at=(.46, -.12, .30)), scaled(1.22))
    m.tube([(0, -.44, 0, .13), (0, -.20, 0, .13), (0, .04, 0, .12)], skin(sheet, "#d2562e", (48, 48), marks=4), 9, 2, move=fist)
    m.lathe([(.12, .02), (.17, .04), (.17, .13), (.12, .15)], WHITE, 10, move=fist)
    m.ball(fist((0, .26, .01)), (.23, .22, .17), WHITE, 10, 7)
    for i in range(4): m.tube([(-.14, .37 - .085 * i, .10, .052), (-.02, .38 - .085 * i, .16, .056), (.10, .37 - .085 * i, .12, .05)], WHITE, 6, 2, INK * .75, move=fist)
    m.tube([(.10, .32, .04, .07), (.07, .48, .04, .07), (.05, .64, .03, .062)], WHITE, 7, 2, move=fist)
    return m


@icon("prizes")
def slow_cooker():
    """Slow Cooker."""
    m, sheet = kit()
    r = sheet.region(128, 48, "#c8302a").creases(4, 7, 9, 2)
    light(r, 36, 42, .5), shade(r, 88, 122, .26)
    r.oval(72, 36, 7, 7, IRON, 1.6).line([(72, 36), (76, 31)], 2, WHITE, smooth=1)
    m.lathe([(.46, -.56), (.54, -.50), (.60, -.06), (.58, .02)], r, 14)
    m.lathe([(.60, 0), (.65, .02), (.65, .10), (.58, .11)], metal(sheet, 64, 12, "#c4cad6", 1), 14)
    stew = beans(sheet, (96, 32))
    m.lathe([(.58, .08), (.46, .13), (.20, .17)], stew, 12, wobble=lambda a, y: 1 + .03 * sin(6 * a))
    for x, z, a in ((-.26, .16, 20), (.14, .28, 70), (.30, -.10, 130), (-.04, -.12, 40)): m.ball((x, .17, z), (.10, .05, .07), "#e07a48", 7, 5, INK * .8, (0, a, 0))
    for s in (-1, 1): m.tube([(s * .58, -.10, -.14, .045), (s * .78, -.08, -.13, .05), (s * .78, -.08, .13, .05), (s * .58, -.10, .14, .045)], IRON, 6)
    for a in (.6, 2.2, 3.8, 5.4): m.lathe([(.07, -.66), (.08, -.52)], IRON, 7, move=turned(at=(sin(a) * .36, 0, cos(a) * .36)))
    m.plate([(0, -.13), (-.13, .0), (-.13, .08), (-.06, .12), (0, .07), (.06, .12), (.13, .08), (.13, 0)], .05, "#f6e7c4", turned(-5, 24, 0, at=(.23, -.16, .53)), INK * .7, 2)
    m.tube([(.50, -.44, -.20, .035), (.72, -.56, -.10, .035), (.86, -.50, .06, .035), (.98, -.56, .10, .035)], IRON, 5, 2)
    m.box((1.02, -.57, .10), (.12, .12, .10), IRON, line=INK * .8)
    wisp(m, -.18, .26, .9, "#f4ead6"), wisp(m, .16, .28, 1.1, "#f4ead6")
    return m


@icon("prizes")
def stale_crust():
    """Stale Crust: a loaf with rivets."""
    m, sheet = kit()
    lean = turned(10, 10, 10)
    r = sheet.region(128, 64, "#c47a2c").blotches(3, 16, "#d89444", 6).blotches(7, 9, "#9a5418", 5).creases(4, 8, 9, 2.2)
    for x in (18, 46, 74, 102): r.line([(x - 10, 26), (x, 14), (x + 12, 8)], 7, "#f0cf8c", 2)
    shade(r, 0, 128, .28, y0=48)
    m.ball((0, .04, 0), (.70, .44, .46), r, 14, 9, turn=(10, 10, 10), lump=lambda p: (abs(p[0]) ** 3 + abs(p[1]) ** 3 + abs(p[2]) ** 3) ** (-1 / 3))
    band = metal(sheet, 96, 16, "#8d93a5", 4)
    m.lathe([(.72, .47, -.30), (.75, .50, -.28), (.76, .51, -.10), (.73, .48, -.08)], band, 16, move=lean)
    for i in range(12):
        a = 2 * pi * i / 12; m.ball(lean((sin(a) * .75, -.19, cos(a) * .50)), .05, "#dfe3ec", 7, 5, INK * .7)
    return m


@icon("prizes")
def tip_jar():
    """Tip Jar: with love."""
    m, sheet = kit()
    r = sheet.region(128, 72, "#bfe0ea")
    for i in range(22):
        x, y = (i * 128 * .618) % 128, 68 - (i // 6) * 11
        for shift in (-128, 0, 128):
            if -14 < x + shift < 142: r.oval(x + shift, y, 10, 5.5, ("#f2bd35", "#e0a428", "#f9d258")[i % 3], 1.6).oval(x + shift, y, 5, 2.4, "#c4851a")
    light(r, 38, 44, .8, y0=6, y1=60), shade(r, 90, 118, .22)
    m.lathe([(.44, -.70), (.52, -.64), (.52, .08), (.42, .24), (.33, .30), (.33, .38)], r, 13)
    m.lathe([(.35, .34), (.375, .36), (.375, .54), (.34, .57)], skin(sheet, "#b4702e", (64, 24), marks=5), 12)
    m.plate([(0, -.22), (-.21, .0), (-.22, .12), (-.11, .20), (0, .12), (.11, .20), (.22, .12), (.21, 0)], .08, "#e83a68", turned(0, 24, 0, at=(.20, -.24, .46)), INK * .9, 2)
    return m


@icon("prizes")
def towel_off():
    """Towel Off."""
    m, sheet = kit()
    lean = turned(0, 6, 10, at=(0, .20, 0))
    teal = "#2fb4a8"
    r = sheet.region(96, 64, teal).blotches(3, 10, "#54ccc0", 5).creases(4, 8, 9, 2)
    for y, tall in ((20, 8), (33, 8), (50, 5)): r.fill("#f2fbf8", 0, y, 96, y + tall).line([(0, y), (96, y)], 1.6, BLACK, smooth=1).line([(0, y + tall), (96, y + tall)], 1.6, BLACK, smooth=1)
    end = sheet.region(64, 24, teal)
    m.lathe([(.22, -.56), (.24, -.55), (.24, .55), (.22, .56)], skin(sheet, teal, (64, 48), marks=5), 11, move=paired(lean, turned(0, 0, 90)))
    for s in (-1, 1):  # The end of the roll.
        turns = [(s * .585, cos(i * .62) * (.19 - .0105 * i), sin(i * .62) * (.19 - .0105 * i), .018) for i in range(16)]
        m.tube(turns, "#0f5a54", 4, line=0, move=lean)
    m.drape(-.54, .54, .06, lambda x: -.66 + .05 * sin(9 * x), .05, r, lambda p: lean((p[0], p[1], .21 + p[2] + .05 * sin(7 * p[0] + 3 * p[1]) * min(1, -p[1] * 2 + .1))), 10, 5)
    for x, y, s in ((-.34, -.62, .07), (.02, -.72, .085), (.38, -.60, .06)): m.lathe([(0, -s), (s * .8, -s * .6), (s * .9, 0), (0, s * 1.8)], "#46aee8", 7, INK * .8, turned(at=(x, y, .26)))
    return m


@icon("prizes")
def warm_bun():
    """Warm Bun."""
    m, sheet = kit()
    lean = turned(10, 0, 16)
    bun(m, sheet, "#dc9a40", .60, paired(lean, scaled(1.12)))
    m.tube([(-.50, .02, 0, .06), (-.3, .0, 0, .12), (.3, .0, 0, .12), (.50, .02, 0, .06)], "#f4d9a0", 7, move=lean)
    butter = sheet.region(72, 24, "#fbe05a").creases(3, 3, 6, 1.8)
    shade(butter, 24, 48, .16), light(butter, 48, 72, .3)
    block(m, (.30, .16, .28), butter, (24, 24, 24), .92, paired(lean, turned(6, 24, -4, at=(0, .20, .04))))
    m.ball(lean((0, .12, .06)), (.28, .06, .24), "#f6c832", 10, 5)
    for x, low in ((-.12, -.10), (.08, -.24), (.22, -.04)): drip(m, [(*lean((x, .12, .22)), .07), (*lean((x, .06, .40)), .06), (*lean((x, low, .47)), .06)], "#f6c832", line=INK * .9)
    for x, y, s in ((-.30, .22, .8), (.0, .40, 1.2), (.30, .36, .8)): wisp(m, x, y, s, "#f4ead6", .1)
    return m


# --- Menus ------------------------------------------------------------------

@icon("ui")
def heat_pepper():
    """The heat levels."""
    m, sheet = kit()
    pepper(m, sheet, turned(0, 0, 24))
    return m


@icon("ui")
def token():
    """What badges pay: a coin with a hot dog on it."""
    m, sheet = kit()
    coin(m, sheet)
    for s in (-1, 1):
        flat = paired(turned(6, 12, 14), lambda p, s=s: (p[0], p[1], p[2] * .5 + s * .12))
        for side in (-1, 1): m.tube([(x, y * side + x * .30, 0, w) for x, y, w in ((-.36, .08, .06), (-.26, .12, .12), (.26, .12, .12), (.36, .08, .06))], "#e0952a", 7, 2, move=flat)
        m.tube([(x, x * .30, .10, w) for x, w in ((-.46, .05), (-.38, .09), (.38, .09), (.46, .05))], "#c8421e", 7, 2, move=flat)
    glint(m, .40, .50, .4, .13)
    return m


@icon("ui")
def admission():
    """The tickets you spend."""
    m, sheet = kit()
    ticket(m, paired(FRONT, turned(0, 0, 16)), .80, 4)
    return m


if __name__ == "__main__":
    for name in sys.argv[1:] or ICONS:
        data, triangles = build_items.build(name, ICONS)
        path = OUT / f"{name}.glb"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        print(f"{name}: {triangles} triangles")
