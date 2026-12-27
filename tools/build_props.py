#!/usr/bin/env python3
"""Build the food and kitchenware that spells throw, swing and drop. Standard library only.

Writes wiener-wizard-3d/combat/props/props.glb with one named mesh for each prop, drawn by props.gd.
Shapes use the kit from build_familiars.py: x right, y down, z towards the viewer, about 300 pixels
long, which becomes one metre. Anything that flies points along +x. Edit, rerun and reimport.
"""

import json
from math import cos, hypot, pi, sin, tau
import struct

from build_familiars import BLACK, CREAM, Model, tube_faces
from build_wizards import DOGS, Writer

OUT = DOGS.parents[1] / "combat" / "props" / "props.glb"
SCALE = 1 / 300
WHITE, SALT = (255, 252, 240), (255, 250, 232)
CRUST, BAKED, GOLD = (176, 88, 30), (122, 52, 20), (240, 172, 60)
RED, DEEP, GREEN, LEAF = (226, 44, 30), (142, 20, 26), (110, 160, 50), (62, 112, 46)
MUSTARD, AMBER, CHEESE = (255, 204, 30), (240, 150, 24), (255, 176, 26)
ICE, FROST, BLUE = (140, 220, 250), (226, 250, 255), (58, 132, 214)
PINK, HOT, MEAT, FAT = (255, 116, 176), (232, 58, 140), (176, 56, 48), (250, 214, 190)
STEEL, IRON, WOOD, TAN = (196, 206, 220), (86, 88, 104), (150, 92, 46), (222, 164, 96)
MOLD, SICK, KRAUT, BLOOD = (112, 150, 60), (176, 190, 74), (226, 226, 150), (150, 12, 34)
LINE = 9


def ring(radius, tube, sides=14, wave=0.0, start=0.0, sweep=tau):
    """A loop to hand to Model.tube. The ends overlap so it closes."""
    rows = []
    for i in range(sides + 1):
        a = start + sweep * i / sides
        r = radius * (1 + wave * sin(3 * a))
        rows.append((r * cos(a), r * sin(a), 0, tube))
    return rows


def bar(x0, x1, r, bevel=0.0):
    """A straight horizontal rod."""
    k = bevel or r * 0.5
    return [(x0, 0, 0, r * 0.45), (x0 + k, 0, 0, r), (x1 - k, 0, 0, r), (x1, 0, 0, r * 0.45)]


def lathe(*rows):
    """A standing vessel from (height, radius) pairs, top first."""
    return [(0, y, 0, r) for y, r in rows]


def dots(m, places, size, paint):
    for at in places: m.ball(at, (size, size, size), paint, line=0, rows=2, columns=4)


def fuse(m, x, y):
    m.tube([(x, y, 0, 8), (x + 8, y - 30, 0, 8), (x + 34, y - 46, 0, 7)], TAN, columns=4, line=5)
    m.ball((x + 38, y - 50, 0), (20, 20, 20), MUSTARD, line=0, rows=3, columns=5)
    m.ball((x + 38, y - 50, 0), (12, 26, 12), WHITE, line=0, rows=2, columns=4)


def box(m, x0, y0, x1, y1, depth, paint, z=0, line=LINE):
    m.slab([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z, depth, paint, line=line)


# --- Pretzels and pastry ---------------------------------------------------

def bite():
    """A chubby soft pretzel nugget: cut ends, glossy crust, coarse salt."""
    m = Model()
    m.tube([(-112, 6, 0, 52), (-104, 4, 0, 74), (-50, -4, 0, 96), (20, -6, 0, 100), (80, 0, 0, 86), (108, 8, 0, 64),
            (114, 8, 0, 48)], lambda p: GOLD if abs(p[0]) > 101 else (BAKED if p[1] < -58 else CRUST), columns=8, line=11)
    dots(m, [(-62, -84, 30), (-20, -98, -20), (26, -92, 40), (66, -78, -8), (0, -60, 82), (-52, -30, 88), (48, -34, 84),
             (-30, 30, 92), (36, 28, 86), (-56, -58, -66), (10, -52, -86), (58, -20, -84), (-24, 10, -98)], 15, SALT)
    return m


def crumb():
    m = Model()
    m.ball((0, 0, 0), (120, 90, 100), lambda p: GOLD if p[1] > 20 else CRUST, rows=3, columns=5, line=22)
    dots(m, [(20, -84, 40)], 34, SALT)
    return m


def rod():
    """A long pretzel stick, scored and salted."""
    m = Model()
    m.tube([(-230, 0, 0, 14), (-216, 0, 0, 27), (0, 0, 0, 30), (190, 0, 0, 27), (232, 0, 0, 10)], CRUST, columns=6)
    for i, x in enumerate(range(-190, 200, 32)):
        a = i * 2.4
        dots(m, [(x, 27 * sin(a), 27 * cos(a)), (x + 14, -27 * sin(a), -27 * cos(a))], 9, SALT)
    return m


def knot():
    """The classic twisted pretzel: one rope with a fat split belly, two open loops, a double twist
    and thin ends pressed back onto the belly."""
    m = Model()
    # From the middle of the belly, up round one loop, twice across the other arm and back down.
    half = [(0, 130, 0, 44), (78, 120, 0, 40), (140, 68, 0, 34), (158, -10, 0, 30), (132, -95, 0, 28), (75, -130, 5, 25),
            (25, -105, 16, 22), (-12, -70, 15, 21), (-26, -38, 0, 21), (-10, -5, -16, 21), (30, 32, -5, 21), (70, 72, 30, 21),
            (100, 105, 48, 21), (115, 128, 48, 14)]
    # The other arm goes behind at the first crossing and in front at the second. Both ends land on the front.
    other = [(-x, y, -z if i < 11 else z, r) for i, (x, y, z, r) in enumerate(half)]
    m.tube(other[:0:-1] + half, CRUST, columns=6, smooth=2, line=10)
    # The crust bursts along the belly as it bakes.
    for z in (1, -1): m.tube([(-55, 125, 39 * z, 4), (-20, 132, 41 * z, 14), (20, 132, 41 * z, 14), (55, 125, 39 * z, 4)],
                             (250, 214, 150), depth=0.6, columns=5, line=0)
    for x, y, r in ((150, 35, 31), (152, -38, 29), (105, -112, 26), (50, -115, 25), (88, 105, 38), (130, 82, 34)):
        for s in (1, -1): dots(m, [(x * s, y + 5 * s, r), (x * s, y - 5 * s, -r)], 11, SALT)
    return m


def croissant():
    """A fat crescent with ridged layers."""
    m, rows = Model(), []
    for i in range(15):
        a = pi * (0.02 + 0.96 * i / 14)
        k = sin(pi * i / 14)
        r = 16 + 64 * k ** 0.8 + (9 if i % 2 else -5) * k
        rows.append((-128 * cos(a), 60 - 118 * sin(a), 0, r))
    m.tube(rows, lambda p: (255, 206, 112) if int((p[0] + 300) / 30) % 2 else (214, 128, 42), columns=8, depth=0.85, line=11)
    return m


def flake():
    m = Model()
    m.slab([(-130, 20), (-40, -60), (110, -36), (130, 30), (0, 62)], 0, 18, (246, 182, 84), line=16)
    return m


# --- Chili and heat --------------------------------------------------------

def chili():
    m = Model()
    m.tube([(-118, -16, 0, 26), (-108, -14, 0, 48), (-60, -6, 0, 58), (0, 6, 0, 52), (60, 12, 0, 40), (116, 2, 0, 24),
            (150, -24, 0, 6)], lambda p: (255, 92, 40) if p[1] < -22 else RED, columns=8, line=11)
    m.ball((-112, -16, 0), (22, 42, 42), GREEN, rows=4, columns=6, line=8)
    m.tube([(-126, -16, 0, 13), (-150, -30, 0, 12), (-168, -56, 0, 13)], LEAF, columns=5, line=7)
    return m


def bean():
    m = Model()
    m.tube([(-104, 32, 0, 34), (-76, -12, 0, 62), (0, -34, 0, 68), (76, -12, 0, 62), (104, 32, 0, 34)],
           lambda p: (214, 66, 48) if p[1] < -50 else (150, 28, 32), columns=6, line=17)
    return m


def scoop():
    """A lump of chili con carne, beans and all."""
    m = Model()
    m.ball((0, 0, 0), (104, 88, 96), lambda p: (196, 62, 24) if p[1] < 0 else (140, 34, 20), rows=5, columns=7, line=12)
    for x, y, z, t in ((-46, -58, 48, 20), (48, -46, 56, -40), (6, 24, 88, 10), (30, -70, -40, 0), (-60, 20, -64, 50)):
        m.ball((x, y, z), (32, 19, 20), (110, 14, 26), tilt=t, line=6, rows=4, columns=5)
    dots(m, [(-10, -84, 10), (70, 6, 58), (-80, -10, 40)], 14, GREEN)
    return m


def can():
    """A bulging tin of chili with a lit fuse."""
    m = Model()
    m.tube(lathe((-104, 66), (-100, 82), (-88, 84), (-80, 76)), STEEL, level=True, columns=10, line=8)
    m.tube(lathe((-80, 76), (-20, 86), (30, 86), (84, 76)), lambda p: MUSTARD if -8 < p[1] < 40 else RED, level=True, columns=10)
    m.tube(lathe((-8, 88), (0, 90), (40, 88)), MUSTARD, level=True, columns=10, line=0)
    m.tube(lathe((84, 78), (96, 84), (104, 66)), STEEL, level=True, columns=10, line=8)
    for z in (1, -1): m.tube([(-30, 6, 88 * z, 9), (0, 26, 92 * z, 13), (34, 6, 88 * z, 5)], RED, columns=4, line=0)
    fuse(m, 0, -104)
    return m


def popper():
    """A breaded jalapeno, split and stuffed with cheese."""
    m = Model()
    m.tube([(-120, 0, 0, 30), (-96, 0, 0, 56), (-20, 0, 0, 66), (60, 0, 0, 54), (124, 6, 0, 16)],
           lambda p: (232, 160, 58) if (int(p[0]) // 20 + int(p[2]) // 20) % 2 else (206, 126, 40), columns=8)
    m.ball((6, -48, 0), (78, 26, 34), (255, 226, 96), rows=4, columns=6, line=7)
    m.ball((-120, 0, 0), (18, 40, 40), GREEN, rows=3, columns=6, line=7)
    m.tube([(-130, 0, 0, 11), (-164, -18, 0, 13)], LEAF, columns=5, line=6)
    return m


def burner():
    """A camp stove with a pan of chili on the boil."""
    m = Model()
    m.tube(lathe((20, 70), (30, 128), (52, 134), (70, 110)), IRON, level=True, columns=8)
    m.tube(lathe((-30, 118), (-26, 138), (8, 124), (18, 80)), (56, 54, 68), level=True, columns=10)
    m.tube(lathe((-40, 60), (-32, 116), (-24, 118)), (206, 60, 24), level=True, columns=10, line=0)
    for x, z in ((-50, 30), (40, 50), (10, -50), (70, -20)): m.ball((x, -42, z), (22, 12, 14), DEEP, line=0, rows=3, columns=5)
    m.tube(bar(130, 236, 13), WOOD, columns=5)
    return m


def pot():
    m = Model()
    m.tube(lathe((-84, 112), (-78, 128), (-60, 128), (-52, 116)), IRON, level=True, columns=10, line=8)
    m.tube(lathe((-52, 116), (0, 136), (52, 128), (94, 84)), (54, 50, 66), level=True, columns=10)
    m.tube(lathe((-98, 50), (-88, 108), (-76, 112)), (216, 64, 24), level=True, columns=10, line=0)
    for x, z in ((-46, 26), (36, 44), (6, -48), (62, -16), (-20, 70)):
        m.ball((x, -98, z), (24, 14, 15), DEEP, line=5, rows=3, columns=5)
    for s in (-1, 1):
        m.tube([(124 * s, -40, 0, 11), (164 * s, -30, 0, 12), (160 * s, 8, 0, 12), (130 * s, 6, 0, 11)], IRON, columns=5, line=7)
    m.tube([(40, -90, -20, 9), (84, -170, -40, 10), (96, -196, -44, 20)], WOOD, columns=5, line=7)
    return m


def wing():
    """A buffalo wing for the hot streak."""
    m = Model()
    m.tube([(-124, 26, 0, 40), (-90, 10, 0, 64), (-34, -8, 0, 66), (20, -6, 0, 42), (70, 10, 0, 26)],
           lambda p: (255, 138, 34) if p[1] < -20 else (214, 72, 18), columns=8, line=11)
    m.tube([(60, 8, 0, 18), (112, 22, 0, 16)], CREAM, columns=5)
    m.ball((124, 12, 0), (20, 18, 18), CREAM, rows=3, columns=5, line=7)
    m.ball((122, 38, 0), (18, 17, 18), CREAM, rows=3, columns=5, line=7)
    return m


# --- Cold ------------------------------------------------------------------

def cone():
    """A snow cone flying ice first, striped with syrup."""
    m = Model()
    m.tube([(-150, 0, 0, 5), (-80, 0, 0, 34), (20, 0, 0, 76)], lambda p: WHITE if int((p[0] + 300) / 34) % 2 else BLUE,
           columns=8, smooth=2)
    m.ball((56, 0, 0), (84, 86, 86), lambda p: (255, 70, 110) if p[2] > 26 else ((80, 170, 255) if p[2] < -26 else WHITE),
           rows=6, columns=8, line=11)
    return m


def icicle():
    m = Model()
    m.tube([(-190, 0, 0, 24), (-176, 0, 0, 50), (-90, 6, 0, 42), (20, -4, 0, 28), (130, 2, 0, 14), (228, 0, 0, 2)],
           lambda p: FROST if p[1] < -4 else ICE, columns=5, line=9)
    m.tube([(-180, -30, 14, 20), (-100, -40, 16, 13), (-20, -34, 12, 2)], FROST, columns=4, line=7)
    m.tube([(-184, 32, -14, 18), (-120, 38, -14, 11), (-60, 34, -12, 2)], ICE, columns=4, line=7)
    return m


def cube():
    """A block of ice with a lit fuse."""
    m = Model()
    box(m, -92, -80, 92, 92, 84, lambda p: FROST if p[1] < 0 else ICE, line=11)
    m.stroke([(-60, -50, 90), (-60, 20, 90)], 9)
    for z in (1, -1): box(m, -64, -56, -44, 18, 3, WHITE, z=88 * z, line=0)
    fuse(m, 0, -84)
    return m


def chip():
    m = Model()
    m.slab([(-120, 10), (-20, -70), (130, -10), (10, 66)], 0, 34, lambda p: WHITE if p[1] < -10 else ICE, line=16)
    return m


def scoops():
    """A double scoop of ice cream."""
    m = Model()
    m.ball((-46, 16, 0), (78, 74, 76), (255, 190, 214), rows=5, columns=8, line=11)
    m.ball((52, -10, 0), (74, 72, 74), (190, 240, 232), rows=5, columns=8, line=11)
    for i in range(12):
        a = i * 2.4
        x = -46 if i % 2 else 52
        c = (RED, MUSTARD, BLUE)[i % 3]
        m.ball((x + 74 * cos(a) * 0.72, 4 - 74 * abs(sin(a * 1.3)) * 0.8, 74 * sin(a) * 0.72), (14, 7, 8), c, tilt=i * 40, line=0, rows=2, columns=4)
    return m


def cooler():
    m = Model()
    box(m, -130, -30, 130, 96, 84, BLUE)
    box(m, -138, -56, 138, -28, 92, WHITE)
    for x, z in ((-70, 20), (0, -20), (66, 26), (-20, 40)): box(m, x - 28, -98, x + 28, -50, 26, FROST, z=z, line=7)
    box(m, -42, 4, 42, 48, 3, WHITE, z=88, line=5)
    m.tube([(-136, -20, 0, 9), (-160, 20, 0, 9), (-136, 50, 0, 9)], IRON, columns=4, line=6)
    m.tube([(136, -20, 0, 9), (160, 20, 0, 9), (136, 50, 0, 9)], IRON, columns=4, line=6)
    return m


def snowflake():
    m = Model()
    for i in range(3):
        a = i * pi / 3
        c, s = cos(a), sin(a)
        m.tube([(-140 * c, -140 * s, 0, 6), (0, 0, 0, 15), (140 * c, 140 * s, 0, 6)], WHITE, columns=4, line=8)
        for k in (-1, 1):
            for b in (-0.75, 0.75):
                d = a + b
                m.tube([(84 * c * k, 84 * s * k, 0, 9), ((84 * c + 44 * cos(d)) * k, (84 * s + 44 * sin(d)) * k, 0, 5)], ICE, columns=4, line=7)
    return m


# --- Mustard and lightning -------------------------------------------------

def spear():
    """A mustard-yellow lightning bolt with a steel fork at the front."""
    m = Model()
    zig = [(-230, 6, 0, 8), (-150, -30, 0, 20), (-130, 24, 0, 22), (-40, -26, 0, 24), (-16, 26, 0, 24), (70, -10, 0, 20), (110, 0, 0, 16)]
    m.tube(zig, lambda p: (255, 240, 110) if p[1] < 0 else MUSTARD, columns=5, line=10)
    m.tube([(100, -44, 0, 11), (112, 0, 0, 12), (100, 44, 0, 11)], STEEL, columns=4, line=7)
    for y in (-44, 0, 44): m.tube([(104, y, 0, 11), (170, y, 0, 9), (212, y, 0, 2)], STEEL, columns=4, line=7)
    return m


def bottle():
    """A mustard squeeze bottle."""
    m = Model()
    m.tube(lathe((-150, 5), (-104, 16), (-86, 24)), (232, 168, 10), level=True, columns=6)
    m.tube(lathe((-86, 50), (-66, 54), (-60, 40)), (232, 168, 10), level=True, columns=8, line=8)
    m.tube(lathe((-62, 44), (-40, 66), (90, 68), (110, 50)), MUSTARD, level=True, columns=8)
    m.tube(lathe((-6, 70), (0, 71), (60, 71), (64, 69)), WHITE, level=True, columns=8, line=0)
    for z in (1, -1):
        m.slab([(-8, 4), (22, 4), (6, 24), (24, 24), (-14, 58), (-2, 34), (-20, 34)], 71 * z, 4, (148, 48, 220), line=0)
    return m


def packet():
    """A little condiment sachet."""
    m = Model()
    m.slab([(-110, -62), (110, -62), (110, 62), (-110, 62)], 0, 20, lambda p: WHITE if abs(p[0]) > 88 else RED, line=12)
    box(m, -84, -46, 84, 46, 5, RED, z=20, line=0)
    box(m, -84, -46, 84, 46, 5, RED, z=-20, line=0)
    for z in (1, -1): m.ball((0, 0, 26 * z), (40, 26, 6), MUSTARD, line=0, rows=4, columns=6)
    return m


def star():
    """A four-pointed splat of live mustard."""
    m = Model()
    points = [((130 if i % 2 == 0 else 48) * cos(i * pi / 5), (130 if i % 2 == 0 else 48) * sin(i * pi / 5)) for i in range(10)]
    m.slab(points, 0, 26, lambda p: WHITE if hypot(p[0], p[1]) < 50 else MUSTARD, line=13)
    return m


def cart():
    """A striped condiment cart with two pump bottles and a parasol."""
    m = Model()
    for x in range(-3, 3): box(m, x * 40, 0, x * 40 + 40, 80, 66, RED if x % 2 else WHITE, line=6)
    box(m, -132, -14, 132, 2, 76, STEEL, line=8)
    for x, paint in ((-74, RED), (-28, MUSTARD)):
        m.tube([(x, -66, 0, 9), (x, -58, 0, 19), (x, -14, 0, 20)], paint, level=True, columns=6, line=7)
        m.tube([(x + 26, -84, 0, 6), (x, -86, 0, 8), (x, -62, 0, 7)], WHITE, columns=4, line=5)
    for x in (-80, 80):
        for z in (1, -1):
            m.ball((x, 96, 62 * z), (36, 36, 10), IRON, rows=4, columns=8, line=7)
            m.ball((x, 96, 70 * z), (14, 14, 8), MUSTARD, rows=3, columns=6, line=0)
    m.tube([(60, -210, 0, 6), (60, -10, 0, 6)], WOOD, columns=4, line=6)
    m.tube([(60, -236, 0, 6), (60, -206, 0, 70), (60, -172, 0, 124), (60, -166, 0, 110)],
           lambda p: WHITE if (p[0] - 60) * p[2] > 0 else MUSTARD, level=True, columns=8, line=9)
    return m


# --- Grease, brine and barrels ---------------------------------------------

def jug():
    """A jug of old fryer oil."""
    m = Model()
    m.tube(lathe((-132, 26), (-124, 32), (-104, 32), (-100, 24)), RED, level=True, columns=8, line=8)
    m.tube(lathe((-100, 26), (-78, 40), (-46, 78), (80, 82), (104, 62)), lambda p: (255, 214, 96) if p[1] < -30 else AMBER,
           level=True, columns=8, depth=0.7)
    m.tube([(48, -74, 0, 13), (110, -76, 0, 14), (118, -20, 0, 14), (76, 0, 0, 12)], AMBER, columns=5, line=8)
    for z in (1, -1): box(m, -48, 0, 40, 62, 4, CREAM, z=60 * z, line=5)
    return m


def fry():
    m = Model()
    box(m, -136, -26, 136, 26, 24, lambda p: (214, 134, 34) if abs(p[0]) > 110 else (255, 216, 92), line=13)
    return m


def dog():
    """A pale boiled wiener."""
    m = Model()
    m.tube([(-150, -26, 0, 10), (-138, -20, 0, 34), (-70, 4, 0, 44), (0, 12, 0, 46), (70, 4, 0, 44), (138, -20, 0, 34), (150, -26, 0, 10)],
           lambda p: (255, 160, 130) if p[1] < 0 else (224, 104, 84), columns=8, line=11)
    return m


def grilled():
    """The roller grill's finest: dark, blistered and striped."""
    m = Model()
    m.tube([(-150, 0, 0, 14), (-134, 0, 0, 44), (0, 0, 0, 50), (134, 0, 0, 44), (150, 0, 0, 14)], (184, 62, 34), columns=8, line=11)
    for x in (-96, -48, 0, 48, 96): m.tube([(x - 8, 0, 0, 51), (x + 8, 0, 0, 51)], (66, 20, 20), columns=8, line=0)
    return m


def pickle():
    m = Model()
    m.tube([(-120, -10, 0, 16), (-104, -6, 0, 40), (-40, 8, 0, 52), (40, 8, 0, 52), (104, -6, 0, 40), (120, -10, 0, 16)],
           lambda p: (150, 196, 62) if p[1] < 0 else (84, 136, 40), columns=8, line=11)
    dots(m, [(-60, -40, 20), (0, -44, -10), (56, -38, 24), (-30, 10, 52), (34, 14, 52), (-20, 12, -52), (60, 4, -48)], 12, (196, 224, 110))
    return m


def keg():
    m = Model()
    m.tube(lathe((-120, 60), (-112, 84), (-90, 92), (0, 112), (90, 92), (112, 84), (120, 60)),
           lambda p: (196, 126, 62) if int((p[0] + 300) / 34) % 2 else WOOD, level=True, columns=10, line=11)
    for y, r in ((-74, 98), (74, 98), (-26, 111), (26, 111)): m.tube(lathe((y - 9, r + 3), (y + 9, r + 3)), STEEL, level=True, columns=10, line=0)
    m.ball((0, 0, 112), (22, 22, 14), CREAM, rows=3, columns=6, line=7)
    return m


def syrup():
    """A diner bottle of strawberry syrup, held upside down."""
    m = Model()
    m.tube(lathe((-104, 50), (-94, 70), (30, 72), (56, 50)), HOT, level=True, columns=8)
    m.tube(lathe((56, 48), (74, 48), (78, 30)), WHITE, level=True, columns=8, line=8)
    m.tube(lathe((78, 26), (124, 8)), WHITE, level=True, columns=6, line=7)
    for z in (1, -1): m.ball((0, -34, 72 * z), (38, 30, 5), WHITE, line=0, rows=4, columns=6)
    return m


# --- Cheese ----------------------------------------------------------------

def nacho():
    m = Model()
    m.slab([(-120, 84), (0, -118), (120, 84)], 0, 12, (250, 190, 74), line=13)
    m.slab([(-60, 60), (-70, 10), (-6, -96), (62, 0), (40, 70), (14, 36), (-14, 96), (-30, 40)], 0, 22, CHEESE, line=8)
    return m


def trap():
    """A mousetrap baited with cheese."""
    m = Model()
    box(m, -150, 0, 150, 26, 88, TAN, line=10)
    m.slab([(-30, 2), (44, 2), (44, -58)], 0, 34, (255, 214, 60), line=9)
    dots(m, [(20, -14, 36), (34, -34, 36)], 9, AMBER)
    for z in (-70, 70): m.tube([(-10, -4, z, 9), (-60, -70, z, 9), (-118, -88, z, 9)], STEEL, columns=4, line=7)
    m.slab([(-128, -98), (-108, -98), (-108, -78), (-128, -78)], 0, 80, STEEL, line=7)
    box(m, -22, -16, 2, 2, 82, IRON, line=6)
    return m


# --- Gum and taffy ---------------------------------------------------------

def gumball():
    m = Model()
    m.ball((0, 0, 0), (100, 100, 100), PINK, rows=7, columns=10, line=13)
    for x, y, z in ((-40, -58, 74), (40, -62, -74), (62, -72, 34)): m.ball((x, y, z), (24, 18, 14), WHITE, tilt=-30, line=0, rows=4, columns=6)
    return m


def taffy():
    """A twisted rope of salt water taffy, stretched to any length."""
    m = Model()
    for k in (0, 1):
        m.tube([(x, 22 * sin(x / 34 + k * pi), 22 * cos(x / 34 + k * pi), 24) for x in range(-150, 151, 25)],
               HOT if k else (255, 220, 232), columns=5, line=8)
    return m


def wad():
    """Chewed gum with a bubble on the go."""
    m = Model()
    m.tube(lathe((-10, 30), (6, 84), (36, 130), (56, 150), (66, 120)), HOT, level=True, columns=9)
    m.ball((0, -50, 0), (76, 74, 76), PINK, rows=6, columns=9, line=9)
    for s in (1, -1): m.ball((-26, -92, 48 * s), (18, 12, 10), WHITE, tilt=-30, line=0, rows=3, columns=5)
    for a in (0.4, 1.9, 3.3, 4.9): m.ball((132 * cos(a), 48, 132 * sin(a)), (38, 20, 34), HOT, rows=3, columns=6, line=8)
    return m


# --- Rot -------------------------------------------------------------------

def kraut():
    """A soggy tangle of shreds."""
    m = Model()
    m.ball((0, 0, 0), (62, 50, 58), (150, 160, 70), rows=4, columns=6, line=0)
    for i in range(9):
        a, b = i * 2.4, i * 1.7
        points = []
        for k in range(5):
            t = a + (k - 2) * 0.62
            r = 70 + 22 * sin(k * 2 + i)
            points.append((r * 1.25 * cos(t), r * 0.9 * sin(t + b), 66 * sin(b + k * 0.7), 5 if k in (0, 4) else 14))
        m.tube(points, (KRAUT, SICK, (246, 244, 196))[i % 3], columns=4, line=7)
    return m


def shred():
    m = Model()
    m.tube([(-130, 30, 0, 10), (-60, -30, 0, 28), (40, 26, 0, 28), (130, -30, 0, 10)], KRAUT, columns=4, line=15)
    return m


def egg():
    """A cracked, very old egg."""
    m = Model()
    m.tube([(-112, 0, 0, 18), (-90, 0, 0, 58), (-30, 0, 0, 88), (30, 0, 0, 84), (84, 0, 0, 52), (112, 0, 0, 14)],
           lambda p: (214, 226, 180), columns=9, line=11)
    for x, y, z, r in ((-20, -62, 50, 24), (44, -30, 62, 18), (-50, 20, 72, 22), (10, -50, -66, 26), (50, 50, -30, 20)):
        m.ball((x, y, z), (r, r, r * 0.8), MOLD, line=0, rows=3, columns=6)
    m.tube([(-34, -72, 46, 5), (-10, -40, 74, 7), (-30, -14, 86, 7), (4, 10, 90, 7), (-8, 40, 78, 4)], BLACK, columns=3, line=0)
    return m


def jar():
    """A pickling jar about to blow its lid."""
    m = Model()
    m.tube(lathe((-128, 40), (-120, 62), (-92, 64), (-88, 50)), (214, 170, 70), level=True, columns=9, line=9)
    m.tube(lathe((-88, 56), (-66, 82), (74, 84), (100, 60)), lambda p: (208, 216, 120) if p[1] > -40 else (206, 238, 226), level=True, columns=9)
    for i in range(7):
        a = i * 0.9
        m.tube([(80 * cos(a), 50 - i * 12, 80 * sin(a), 8), (83 * cos(a + 0.4), 30 - i * 8, 83 * sin(a + 0.4), 14),
                (80 * cos(a + 0.8), 44 - i * 10, 80 * sin(a + 0.8), 8)], (MOLD, (226, 92, 48))[i % 2], columns=4, line=0)
    return m


def fishbone():
    m = Model()
    m.tube([(-110, 0, 0, 10), (70, 0, 0, 11)], CREAM, columns=5)
    m.slab([(60, -46), (110, -30), (142, 4), (108, 34), (60, 44)], 0, 26, (150, 176, 90), line=9)
    for z in (1, -1): m.ball((102, -6, 27 * z), (13, 13, 6), BLACK, line=0, rows=3, columns=5)
    for x, r in ((-60, 36), (-16, 48), (28, 54)): m.tube([(x - 16, -r, 0, 5), (x, 0, 0, 9), (x - 16, r, 0, 5)], CREAM, columns=4, line=7)
    m.slab([(-100, 0), (-150, -44), (-136, 0), (-150, 44)], 0, 9, (150, 176, 90), line=8)
    return m


# --- Meat ------------------------------------------------------------------

def meatball():
    m = Model()
    m.ball((0, 0, 0), (100, 92, 96), lambda p: (206, 40, 44) if p[1] < -10 else (116, 22, 28), rows=6, columns=8, line=13)
    dots(m, [(-40, -66, 44), (30, -72, 40), (60, -30, 66), (-66, -10, 60), (10, 6, 92), (-20, -70, -50), (50, -50, -60)], 14, (250, 130, 110))
    return m


def heart():
    """A plump valentine, trimmed in fat."""
    m, half = Model(), [(0, -58), (28, -96), (74, -106), (112, -78), (118, -30), (92, 22), (48, 72), (0, 114)]
    outline = half + [(-x, y) for x, y in half[-2:0:-1]]
    m.slab(outline, 0, 26, lambda p: (255, 58, 84) if p[1] < 0 else (206, 14, 50), line=13)
    m.slab([(x * 0.78, y * 0.78) for x, y in outline], 0, 46, lambda p: (255, 58, 84) if p[1] < 0 else (206, 14, 50), line=0)
    for z in (1, -1): m.ball((-56, -56, 44 * z), (20, 13, 8), WHITE, tilt=-35, line=0, rows=3, columns=6)
    return m


def droplet():
    m = Model()
    m.tube([(-130, 0, 0, 3), (-20, 0, 0, 46), (50, 0, 0, 72), (104, 0, 0, 52), (122, 0, 0, 14)], (214, 16, 44), columns=6, line=15)
    return m


def steak():
    """Beefcake: a T-bone with a flexing pair of arms and a scowl."""
    m = Model()
    outline = [(-96, -112), (-10, -128), (84, -116), (122, -50), (96, 40), (30, 118), (-40, 118), (-108, 40), (-126, -40)]
    m.slab(outline, 0, 36, FAT, line=12)
    m.slab([(x * 0.84, y * 0.84) for x, y in outline], 0, 42, MEAT, line=0)
    for z in (1, -1):
        m.tube([(-50, -70, 42 * z, 8), (0, -56, 44 * z, 13), (50, -70, 42 * z, 8)], CREAM, columns=4, line=5)
        m.tube([(0, -56, 44 * z, 12), (0, 60, 42 * z, 8)], CREAM, columns=4, line=5)
        for s in (-1, 1):
            m.ball((42 * s, -18, 46 * z), (22, 16, 10), WHITE, line=6, rows=4, columns=6)
            m.ball((38 * s, -14, 56 * z), (8, 9, 5), BLACK, line=0, rows=3, columns=5)
            m.stroke([(16 * s, -28, 56 * z), (42 * s, -42, 54 * z), (72 * s, -46, 48 * z)], 9)
    for s in (-1, 1):
        m.tube([(104 * s, -20, 0, 30), (176 * s, 10, 0, 40), (206 * s, -40, 0, 42), (180 * s, -100, 0, 34)], MEAT, columns=6, line=10)
        m.ball((172 * s, -118, 0), (32, 32, 32), FAT, rows=4, columns=6, line=9)
        m.tube([(44 * s, 96, 0, 26), (52 * s, 150, 0, 28)], MEAT, columns=6, line=9)
    return m


def sausage():
    """A knotted blood sausage that bites."""
    m = Model()
    m.tube([(-150, -30, 0, 8), (-134, -20, 0, 34), (-60, 8, 0, 52), (30, 4, 0, 56), (96, -20, 0, 58), (128, -30, 0, 44), (140, -32, 0, 14)],
           lambda p: (150, 22, 48) if p[1] < -16 else (84, 10, 34), columns=8, line=11)
    m.tube([(-146, -30, 0, 8), (-176, -44, 0, 20), (-184, -36, 0, 5)], (84, 10, 34), columns=5, line=7)
    for s in (1, -1):
        m.ball((96, -50, 38 * s), (17, 22, 14), WHITE, line=7, rows=4, columns=6)
        m.ball((104, -50, 50 * s), (7, 11, 6), BLACK, line=0, rows=3, columns=5)
        for x in (70, 94, 116): m.tube([(x, 0, 48 * s, 11), (x + 2, 28, 44 * s, 2)], WHITE, columns=4, line=5)
    return m


def kebab():
    m = Model()
    m.tube([(-230, 0, 0, 7), (150, 0, 0, 7), (232, 0, 0, 1)], STEEL, columns=5, line=6)
    m.tube([(x - 246, y, z, r) for x, y, z, r in ring(22, 7, 8)], STEEL, columns=4, line=6)
    for x, paint in ((-120, MEAT), (-66, GREEN), (-16, MEAT), (34, MUSTARD), (84, MEAT), (132, RED)):
        if paint == MEAT: box(m, x - 26, -46, x + 26, 46, 42, (150, 74, 40), line=9)
        else: m.tube([(x - 16, 0, 0, 40), (x, 0, 0, 52), (x + 16, 0, 0, 40)], paint, columns=7, line=9)
    return m


# --- Kitchenware -----------------------------------------------------------

def _cleaver(steel, edge, handle, outline=None):
    m = Model()
    outline = outline or [(-30, -74), (190, -74), (200, -20), (196, 84), (-30, 70)]
    m.slab(outline, 0, 11, lambda p: edge if p[1] > 46 else steel, line=10)
    m.tube([(-190, -40, 0, 17), (-170, -40, 0, 24), (-60, -40, 0, 20), (-26, -40, 0, 20)], handle, columns=6)
    return m


def cleaver():
    m = _cleaver(STEEL, WHITE, WOOD)
    for z in (1, -1): m.ball((164, -44, 11 * z), (15, 15, 4), IRON, line=0, rows=3, columns=6)
    return m


def cleaver_hot():
    m = _cleaver((255, 104, 26), (255, 236, 120), (60, 48, 60))
    for x, h in ((0, 56), (50, 84), (104, 66), (156, 90)): m.tube([(x, -70, 0, 24), (x - 8, -70 - h * 0.5, 0, 17), (x - 24, -70 - h, 0, 2)], RED, columns=5, line=8)
    return m


def cleaver_ice():
    m = _cleaver(ICE, WHITE, BLUE, [(-30, -60), (40, -96), (110, -66), (214, -104), (190, 10), (206, 96), (120, 62), (60, 100), (-30, 56)])
    return m


def cleaver_blood():
    """A bone-handled butcher's saw, freshly used."""
    teeth = [(x, 40 if i % 2 else 78) for i, x in enumerate(range(190, -40, -26))]
    m = _cleaver((190, 26, 48), (110, 8, 30), CREAM, [(-30, -60), (170, -84), (216, -50)] + teeth)
    for y in (-58, -22): m.ball((-194, y, 0), (22, 20, 20), CREAM, rows=3, columns=6, line=8)
    return m


def mallet():
    """A meat tenderiser, head down."""
    m = Model()
    box(m, -76, 10, 76, 120, 76, STEEL, line=11)
    for x in (-50, 0, 50):
        for z in (-50, 0, 50): m.tube([(x, 116, z, 22), (x, 150, z, 2)], WHITE, level=True, columns=4, line=0)
    box(m, -84, 0, 84, 22, 84, IRON, line=8)
    m.tube([(0, -250, 0, 14), (0, -238, 0, 24), (0, -120, 0, 18), (0, 10, 0, 22)], WOOD, columns=7, level=True)
    return m


def grinder():
    """A cast iron mincer with hopper, crank and mince."""
    m = Model()
    m.tube(lathe((-170, 96), (-156, 104), (-90, 44), (-40, 42)), STEEL, level=True, columns=9)
    m.tube(lathe((-172, 40), (-166, 88), (-160, 92)), (196, 50, 56), level=True, columns=9, line=0)
    m.tube([(-100, -10, 0, 34), (-84, -10, 0, 56), (60, -10, 0, 62), (72, -10, 0, 76), (104, -10, 0, 76), (110, -10, 0, 60)], STEEL, columns=9)
    for y, z in ((-40, 0), (-10, -34), (-10, 30), (20, 0), (-10, 0)):
        m.tube([(104, y, z, 11), (142, y + 6, z, 12), (164, y + 34, z, 10)], (236, 96, 96), columns=4, line=5)
    m.tube([(-10, 40, 0, 26), (-10, 90, 0, 30), (-10, 104, 0, 60), (-10, 116, 0, 56)], IRON, columns=7, level=True)
    m.tube([(-100, -10, 0, 12), (-134, -10, 0, 12), (-136, 70, 0, 12)], IRON, columns=5, line=7)
    m.tube([(-134, 70, 0, 18), (-190, 70, 0, 18)], RED, columns=6, line=8)
    return m


def onion():
    """A battered onion ring."""
    m = Model()
    rows = [(x, y, 0, 32 + 6 * sin(i * 2.3)) for i, (x, y, _, _) in enumerate(ring(112, 32, 14, 0.04))]
    rows[-1] = rows[0]
    m.tube(rows, lambda p: (255, 196, 88) if (int(p[0] + 400) // 26 + int(p[1] + 400) // 26) % 2 else (222, 140, 44), columns=6, line=11)
    m.tube(ring(82, 9, 12), WHITE, depth=2.0, columns=4, line=0)
    return m


# --- Markers ---------------------------------------------------------------

# Height, half width, depth to the front and depth to the back, from the crown to the chin.
SKULL = [(-158, 34, 28, 30), (-146, 78, 62, 70), (-118, 116, 92, 100), (-78, 138, 108, 116), (-34, 142, 108, 114),
         (0, 130, 100, 100), (24, 136, 106, 88), (42, 126, 102, 76), (58, 106, 95, 67), (78, 89, 87, 59), (106, 80, 80, 52), (130, 68, 68, 44), (140, 50, 50, 32)]


def skull():
    """The mark over an elite. It faces the viewer and reads from across the park."""
    m, columns, points = Model(), 16, []
    # One skin from crown to chin, so cheekbones and jaw grow out of the head.
    for y, wide, front, back in SKULL:
        for k in range(columns):
            a = tau * k / columns
            points.append((wide * cos(a), y, (front if sin(a) > 0 else back) * sin(a)))
    m.part(points, tube_faces(len(SKULL), columns, True), lambda p: WHITE if p[1] < -40 else CREAM, line=15)

    def face(x, y):
        """How far forward the skin is, so the features drape over it instead of cutting in."""
        for (y0, w0, f0, _), (y1, w1, f1, _) in zip(SKULL, SKULL[1:]):
            if y <= y1:
                t = (y - y0) / (y1 - y0)
                return (f0 + (f1 - f0) * t) * max(0, 1 - (x / (w0 + (w1 - w0) * t)) ** 2) ** 0.5
        return 0

    def oval(x, y, wide, tall, tilt, sides):
        turns = [(tau * i / sides) for i in range(sides)]
        return [(x + wide * cos(a) * cos(tilt) - tall * sin(a) * sin(tilt), y + wide * cos(a) * sin(tilt) + tall * sin(a) * cos(tilt)) for a in turns]

    for s in (-1, 1):
        # Sockets tilt down to the nose, each with an ember.
        m.slab(oval(60 * s, -16, 46, 37, -0.45 * s, 12), 0, 7, BLACK, line=0, bend=face)
        m.slab(oval(55 * s, -10, 18, 16, 0, 8), 0, 13, RED, line=0, bend=face)
    m.slab([(0, 24), (10, 40), (19, 60), (0, 54), (-19, 60), (-10, 40)], 0, 7, BLACK, line=0, bend=face)
    for x in (-36, 0, 36): m.slab([(x - 5, 88), (x + 5, 88), (x + 5, 110), (x + 5, 130), (x - 5, 130), (x - 5, 110)], 0, 7, BLACK, line=0, bend=face)
    return m


PROPS = [bite, crumb, rod, knot, croissant, flake, chili, bean, scoop, can, popper, burner, pot, wing, cone, icicle, cube, chip,
         scoops, cooler, snowflake, spear, bottle, packet, star, cart, jug, fry, dog, grilled, pickle, keg, syrup, nacho, trap,
         gumball, taffy, wad, kraut, shred, egg, jar, fishbone, meatball, heart, droplet, steak, sausage, kebab, cleaver,
         cleaver_hot, cleaver_ice, cleaver_blood, mallet, grinder, onion, skull]


def main():
    out, meshes, nodes = Writer(), [], []
    for make in PROPS:
        mesh, name = make().mesh, make.__name__
        low, high = ([f(c) for c in zip(*mesh.pos)] for f in (min, max))
        rows = [tuple((v - (a + b) / 2) * SCALE for v, a, b in zip(p, low, high)) for p in mesh.pos]
        attributes = {"POSITION": out.rows(rows, 5126, "VEC3", 34962),
                      "COLOR_0": out.rows(mesh.color, 5121, "VEC4", 34962, normalized=True)}
        meshes.append({"name": name, "primitives": [{"attributes": attributes, "indices": out.rows(mesh.index, 5123, "SCALAR", 34963), "material": 0}]})
        nodes.append({"name": name, "mesh": len(nodes)})
        size = [round((b - a) * SCALE, 2) for a, b in zip(low, high)]
        print(f"{name}: {len(mesh.index) // 3} triangles, {size} m")
        # Keep the next view aligned to four bytes.
        out.bin += b"\0" * (-len(out.bin) % 4)
    text = json.dumps({
        "asset": {"version": "2.0", "generator": "tools/build_props.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": nodes, "meshes": meshes, "extensionsUsed": ["KHR_materials_unlit"],
        "materials": [{"name": "props", "extensions": {"KHR_materials_unlit": {}}}],
        "bufferViews": out.views, "accessors": out.accessors, "buffers": [{"byteLength": len(out.bin)}],
    }, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    OUT.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin)) + struct.pack("<I4s", len(text), b"JSON") + text
                    + struct.pack("<I4s", len(out.bin), b"BIN\0") + out.bin)
    print(f"{OUT.name}: {len(nodes)} props, {OUT.stat().st_size // 1024} KiB")


if __name__ == "__main__":
    main()
