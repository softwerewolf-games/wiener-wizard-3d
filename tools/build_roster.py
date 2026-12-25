#!/usr/bin/env python3
"""Build the extra wizards. One function each, grouped as in the original note.

    python3 tools/build_roster.py                 every wizard
    python3 tools/build_roster.py corndog old_dog  only those

Everything is drawn by wizard_parts.py and model_kit.py. Edit a design and rerun.
"""

from math import cos, exp, pi, sin
import random
import sys

from wizard_parts import *

DESIGNS = {}


def design(make):
    DESIGNS[make.__name__] = make
    return make


# --- Regional dogs --------------------------------------------------------

@design
def corndog():
    """Skewer + armor: a knight in fried batter, standing on his own stick."""
    gold, crust = "#d99432", "#a85f1c"
    w = Wizard(gold, lumps=lambda a, y: 1 + .035 * sin(5 * a + 9 * y) * sin(11 * y), marks=False, stand=.15)
    w.b.blotches(3, 60, lighter(gold, .25), 4).blotches(5, 46, crust, 3.5).creases(4, 12, 8, 2.2, box=(4, 60, 70, 250)).creases(6, 12, 8, 2.2, box=(186, 60, 252, 250))
    w.b.fill(gold, 84, 40, 172, 130)
    w.eyes("#5a3410", lid="angry")
    w.mouth(20, 8, -4, n=6)
    w.squiggle(MUSTARD, .66, .16, 17, 4, 9)
    w.tube([(0, -.16, 0, .045), (0, .06, 0, .045)], "#e8cd98", 7)
    step = lambda a, k: 1.18 if (k * 3.2) % 1 > .35 else .86
    w.bun(crust, thick=.12, lump=step, marks=6, lip="#c98030", paint=lambda r: r.blotches(8, 34, "#c98030", 4).line([(0, 30), (164, 30)], 2.6, BLACK, smooth=1).line([(0, 62), (164, 62)], 2.6, BLACK, smooth=1))
    w.on("bun")
    for s in (-1, 1):
        w.ball((s * .50, .98, .02), (.17, .13, .20), "#c98030", 9, 6, turn=(0, 0, -s * 24), lump=lambda p: 1 + .06 * sin(9 * p[0] + 7 * p[2]))
        w.ball((s * .60, 1.02, .02), .035, "#e8cd98", 6, 4)
    w.on("hat")
    r = w.atlas.region(96, 44, "#c98030").blotches(8, 26, "#e0a34a", 4).creases(3, 5, 9, 2.4)
    helmet(w, r, .30, .325, -.03, wobble=lambda a, y: 1 + .03 * sin(7 * a))
    w.lathe([(.335, -.05), (.36, 0), (.335, .05)], crust, 14)
    for a in (-60, 60): w.plate([(-.06, .02), (-.075, -.20), (0, -.27), (.07, -.18), (.06, .02)], .04, crust, lambda p, a=a: turned(0, a, 0)((p[0], p[1], .315 + p[2])))
    w.tube([(0, .26, 0, .035), (0, .56, 0, .035), (0, .70, 0, .004)], "#e8cd98", 6)
    w.ball((0, .32, 0), (.09, .05, .09), crust, 8, 5)
    return w


@design
def foot_long():
    """Half as long again, ruler included."""
    w = Wizard("#c4392a", 2.05, .235, stomach=.86)
    w.eyes("#2d5b8c", look=(0, .35), size=.095, gap=.088, lid="sleepy")
    w.mouth(15, 4, 3, teeth="none")
    w.brows("#4a1712", 0, .02)
    w.squiggle(MUSTARD, 1.32, .12, 17, 8, 9)
    for i in range(13):  # A ruler up his side.
        y = w.py(.3 + i * .125)
        w.b.line([(168, y), (184 if i % 3 else 192, y)], 2.6, BLACK, smooth=1)
    w.bun(low=.28, high=1.42, thick=.115)
    w.on("hat")
    r = felt(w, "#3f55b8", 4, 96, 60)
    for i in range(6): r.line([(0, 6 + i * 11), (96, 2 + i * 11)], 3.4, GOLD, smooth=1)
    brim(w, "#3f55b8", .46, curl=lambda a: .05 * cos(2 * a))
    w.tube([(0, 0, 0, .29), (0, .14, 0, .23), (.01, .40, 0, .17), (-.03, .68, 0, .12), (.04, .92, 0, .08), (-.02, 1.10, 0, .05), (.10, 1.20, 0, .015)], r, 9, 2)
    return w


@design
def texas_tommy():
    """Bacon, melted cheese and a ten-gallon hat."""
    w = Wizard("#b5362a", marks=False)
    w.bacon(4, .74, .02)
    w.eyes("#3a6b8c", lid="sleepy")
    w.mouth(17, 6, 5, n=5, gold=(3,), y=3, skew=-3)
    w.mustache("#6b3a18", "walrus")
    w.heap("#f5b22e", .60, .16, .15, .05, 6, 4, 3)
    w.bun("#d1a468", paint=lambda r: [r.line([(x, 0), (x, 96)], 2, "#a87840", smooth=1) for x in range(26, 144, 12)] and None)
    w.on("bun")
    star = [(.085 * (1 if k % 2 == 0 else .45) * sin(pi * k / 5), .085 * (1 if k % 2 == 0 else .45) * cos(pi * k / 5)) for k in range(10)]
    w.plate(star, .03, GOLD, lambda p: turned(0, 38, 0, at=(.335, .84, .43))(p))
    w.on("body")
    w.drape(-.34, .34, lambda x: .83 - .1 * abs(x), lambda x: .82 - .20 * (1 - abs(x) / .34) - .04, .07, w.atlas.region(48, 24, "#c8252a").blotches(3, 9, WHITE, 2), w.wrap(.02), cols=10)
    w.on("hat")
    tan = "#a9743c"
    r = felt(w, tan, 4)
    curl = lambda a: .20 * abs(sin(a)) ** 1.5 - .04 * abs(cos(a))
    brim(w, tan, .58, .54, curl)
    dent = lambda p: (p[0], p[1] - .10 * max(0, 1 - abs(p[0]) / .12) * (p[1] > .3), p[2])
    w.lathe([(.29, 0), (.285, .14), (.26, .30), (.24, .40), (.12, .43)], r, 14, move=dent)
    w.lathe([(.298, .03), (.30, .10), (.27, .105)], "#5a2f14", 14, line=INK * .6)
    w.ball((0, .065, .30), (.045, .035, .02), GOLD, 6, 4)
    return w


@design
def danger_dog():
    """A bacon-wrapped stuntman with more courage than sense."""
    w = Wizard("#a32c22", marks=False)
    w.bacon(4, .72, .0)
    w.eyes("#7a1712", lid="angry", look=(0, .1), odd=1.18)
    w.mouth(23, 10, 5, n=7, gone=(2,), y=2)
    w.b.line([(150, w.py(1.27)), (158, w.py(1.10)), (155, w.py(1.0))], 3, "#f0a08c", 2).line([(149, w.py(1.18)), (163, w.py(1.16))], 2.4, BLACK).line([(149, w.py(1.10)), (163, w.py(1.08))], 2.4, BLACK)
    w.chunks(GREEN, 5, .06, .62, .1, .15, 4, "ring", tint="#dcecae")
    w.chunks(ONION, 5, .055, .58, .12, .15, 9, "ring", tint="#b8301f")
    def hazard(r):
        r.fill("#f2c21d")
        for x in range(-96, 200, 27): r.poly([(x, 96), (x + 14, 96), (x + 80, 0), (x + 66, 0)], "#1d1a20")
        r.fill("#f2c21d", 0, 0, 18).fill("#f2c21d", 146).fill("#f2c21d", 28, 34, 136, 62)
    w.bun("#f2c21d", marks=3, paint=hazard)
    w.on("hat")
    r = w.atlas.region(112, 48, "#f3efe6").fill("#c3202b", 0, 0, 20).fill("#c3202b", 92).fill("#2a4fa3", 47, 0, 65)
    for y in (10, 25, 40): r.oval(56, y, 4, 4, WHITE)
    r.fill(BLACK, 45, 0, 47).fill(BLACK, 65, 0, 67)
    w.lathe([(.36, -.02), (.385, .08), (.37, .20), (.28, .34), (.13, .41), (.03, .42)], r, 14)
    w.lathe([(.375, -.05), (.40, -.02), (.375, .02)], "#1d1a20", 14)
    w.plate([(-.24, .10), (-.27, .24), (0, .30), (.27, .24), (.24, .10)], .035, "#1d1a20", lambda p: (p[0], .03 + p[2] - .7 * p[0] ** 2, p[1] + .22), smooth=2)
    for s in (-1, 1): w.ball((s * .38, .04, 0), (.03, .05, .05), GOLD, 7, 5)
    return w


@design
def pylsur():
    """Icelandic: remoulade, crispy onions, a braided beard and horns."""
    w = Wizard("#c25a45")
    w.eyes("#3f86b8", lid="angry", size=.10)
    w.mouth(20, 8, 2, n=6)
    w.brows("#e8b23f", -.02, .03)
    w.squiggle("#e9dc9a", .50, .08, 20, 3, 9)
    w.chunks("#b06a22", 7, .035, .46, .08, .17, 3)
    hair = "#e8b23f"
    w.beard(hair, .25, .22, point=.4)
    for s in (-1, 1):
        path = [(s * .12, .70, .36, .06), (s * .125, .61, .38, .045), (s * .13, .55, .385, .055), (s * .13, .47, .38, .04), (s * .13, .41, .37, .05), (s * .125, .33, .36, .012)]
        w.tube(path, w.strands(hair, 40, 24, 5), 7)
        w.lathe([(.05, .365), (.055, .39), (.05, .415)], "#b8341f", 8, move=turned(at=(s * .13, 0, .372)), line=INK * .7)
    w.mustache(hair, "walrus")
    w.bun("#d9b78a", marks=6)
    w.rim(.93, "#8a6a4c", .065, 6, 18)
    w.on("hat")
    r = w.atlas.region(96, 40, STEEL).creases(4, 5, 9, 2.2).fill(lighter(STEEL), 0, 6, None, 10)
    helmet(w, r, .32)
    w.lathe([(.33, -.07), (.345, 0), (.33, .06)], "#7a5230", 14)
    for k in range(8): w.ball((.35 * sin(k * pi / 4 + .39), 0, .35 * cos(k * pi / 4 + .39)), .026, GOLD, 6, 4, INK * .6)
    w.tube([(0, .02, .345, .03), (0, .2, .27, .035), (0, .325, 0, .035), (0, .2, -.27, .035), (0, .02, -.345, .03)], "#7a5230", 5)
    for s in (-1, 1): horn(w, WHITE, s)
    return w


@design
def sled_dog():
    """A husky-marked musher, frosted at the edges."""
    grey, snow = "#5d6b80", "#eef4f8"
    w = Wizard(grey)
    b, eye, low = w.b, w.py(w.eye_y), w.my
    b.poly([(96, low + 32), (92, eye + 6), (104, eye - 22), (120, eye - 16), (128, eye + 4), (136, eye - 16), (152, eye - 22), (164, eye + 6), (160, low + 32), (128, low + 46)], snow, 2.6)
    b.poly([(100, 256), (104, 190), (128, 176), (152, 190), (156, 256)], snow, 2.6)
    w.eyes("#58b7ea", lid="angry", lids=grey)
    w.mouth(24, 11, 9, teeth="none", tongue=True, y=6)
    w.ball(w.wrap()((0, w.mouth_y + .075, .015)), (.13, .075, .10), snow, 10, 6)
    w.ball(w.wrap()((0, w.mouth_y + .115, .10)), (.05, .036, .04), BLACK, 8, 5, 0)
    for s in (-1, 1): b.oval(128 + s * 17, eye - 25, 6, 4, snow, 2)
    w.on("body")
    w.tube([(*w.wrap(.05)((x * .1, .80 - .03 * cos(x), 0)), .065) for x in range(-9, 9)], w.atlas.region(64, 16, "#c8322d").fill(WHITE, 0, 0, None, 4), 7, closed=True)
    w.drape(.05, .20, .80, .44, .05, "#c8322d", w.wrap(.05), cols=3)
    w.bun("#b9cddd", paint=lambda r: r.blotches(3, 26, snow, 6).blotches(4, 14, "#8fb0c8", 4), lip=snow)
    w.on("bun")
    for i, a in enumerate((1.0, 1.7, 2.4, 3.1, 3.8, 4.5, 5.2)):  # Icicles.
        x, y, z = w.lip(.05, a, .4)
        w.tube([(x, y + .07, z, .045), (x, y - .04 - .05 * (i % 2), z, .004)], "#d8f1fb", 5, line=INK * .7)
    w.on("hat")
    fur, hide = snow, "#7a4a2a"
    r = felt(w, hide, 5)
    w.lathe([(.31, -.02), (.33, .10), (.28, .24), (.12, .31)], r, 13)
    w.lathe([(.33, -.05), (.39, .02), (.34, .10)], fur, 14, wobble=lambda a, y: 1 + .06 * sin(9 * a))
    for s in (-1, 1):
        w.plate([(-.10, .05), (-.13, -.16), (-.06, -.33), (.06, -.33), (.13, -.16), (.10, .05)], .07, fur, lambda p, s=s: (s * (.31 + p[2] + .05 * (p[1] < -.2)), p[1], p[0]), smooth=2)
        w.plate([(-.05, .0), (-.07, -.16), (-.02, -.26), (.02, -.26), (.07, -.16), (.05, .0)], .085, hide, lambda p, s=s: (s * (.315 + p[2] + .05 * (p[1] < -.2)), p[1], p[0]), line=0)
    for s in (-1, 1):
        g = w.atlas.region(32, 24, "#f08a2c").line([(8, 18), (16, 5)], 4, "#ffd28a")
        w.ball((s * .125, .15, .335), (.105, .075, .06), g, 10, 6, flat=True, turn=(-22, s * 14, 0))
    w.tube([(.37 * sin(k * pi / 8), .13, .37 * cos(k * pi / 8), .024) for k in range(16)], BLACK, 5, closed=True, line=0)
    return w


@design
def hipster():
    """The Seattle dog: cream cheese, grilled onions, flannel."""
    w = Wizard("#b8503a")
    w.eyes("#5b7a4a", lid="sleepy")
    w.specs(BLACK, .118, .75)
    w.mouth(13, 4, -2, teeth="none", y=-1)
    w.beard("#7a3f1c", .27, .40, .075, 1.2, .03)
    w.mustache("#7a3f1c", "handlebar")
    w.squiggle("#f6f0e4", .40, .08, 18, 3, 11)
    w.chunks("#c98a3a", 5, .045, .36, .1, .15, 3, "ring", tint="#e9c98a")
    def flannel(r):
        r.fill("#a92a2a")
        for x in range(4, 164, 32): r.fill("#5c1420", x, 0, x + 13)
        for y in range(4, 96, 28):
            r.fill("#5c1420", 0, y, None, y + 11)
            for x in range(4, 164, 32): r.fill("#1d0f18", x, y, x + 13, y + 11)
        for x in range(26, 164, 32): r.fill("#e8c9a0", x, 0, x + 2)
        for y in range(22, 96, 28): r.fill("#e8c9a0", 0, y, None, y + 2)
    w.bun("#a92a2a", marks=0, paint=flannel)
    w.on("bun")
    for k in (.2, .45, .7): w.ball(w.lip(k, .74, .95), .025, WHITE, 6, 4, INK * .6)
    w.on("hat")
    teal = "#2f6f73"
    r = w.atlas.region(96, 40, teal)
    for x in range(3, 96, 8): r.line([(x, 0), (x, 40)], 2, darker(teal, .5), smooth=1)
    w.lathe([(.30, .02), (.31, .14), (.27, .28), (.17, .39), (.06, .44)], r, 14, move=lambda p: (p[0], p[1], p[2] - .25 * max(0, p[1] - .2)))
    cuff = w.atlas.region(96, 16, lighter(teal, .18))
    for x in range(3, 96, 6): cuff.line([(x, 0), (x, 16)], 2, darker(teal, .5), smooth=1)
    w.lathe([(.31, -.06), (.335, -.03), (.34, .06), (.31, .09)], cuff, 14)
    w.plate([(-.05, -.03), (.05, -.03), (.05, .04), (-.05, .04)], .02, "#c98a3a", lambda p: (p[0], p[1] + .01, .325 + p[2]), line=INK * .6)
    return w


@design
def kc():
    """Kansas City: kraut, melted Swiss and a jazz man's porkpie."""
    w = Wizard("#94331f")
    w.shades("#17141c", BLACK, .115, .075, .75, "#c98a3a")
    w.mouth(20, 7, 5, n=6, gold=(4,), skew=-3)
    w.b.poly([(121, w.my + 15), (135, w.my + 15), (128, w.my + 28)], BLACK)
    w.heap("#f3dd86", .66, .12, .17, .04, 6, 7, 2)
    for i in range(16):  # Kraut.
        a, y = i * 2.4, .14 + i * .032
        place, x = w.wrap(.055), .12 * sin(a)
        w.tube([(*place((x - .09, y + .02 * cos(a), .0)), .012), (*place((x, y + .05 * sin(a * 1.7), .025)), .019), (*place((x + .09, y - .02, 0)), .010)], ("#efe9b8", "#d9d489", "#f7f4d8")[i % 3], 5, 2, line=INK * .7)
    def seeds(r):
        r.blotches(2, 30, "#f7e6bd", 2.8, line=1.4)
    w.bun("#b9783c", marks=4, paint=seeds)
    w.on("hat")
    r = felt(w, "#2c3a5e", 3)
    w.lathe([(.29, 0), (.29, .10), (.28, .185), (.24, .20), (.20, .175), (.02, .17)], r, 14)
    curl = lambda a: .05
    brim(w, "#2c3a5e", .42, curl=curl)
    w.lathe([(.30, .03), (.302, .10), (.28, .105)], "#d64532", 14, line=INK * .6)
    w.tube([(.28, .07, .10, .015), (.35, .19, .06, .035), (.36, .31, -.01, .005)], GOLD, 5, 2, squash=.4)
    return w


@design
def coney():
    """A boardwalk barker under a straw boater."""
    w = Wizard("#c23a26")
    w.eyes("#4a2f14", look=(.2, 0), odd=1.0)
    w.brows("#3a1a10", .03, .024, .15)
    w.mouth(22, 9, 7, n=7, y=4)
    w.mustache("#3a1a10", "handlebar")
    w.heap("#7a2a12", .60, .10, .18, .06, 6, 5)
    w.chunks(WHITE, 8, .04, .56, .14, .15, 2, gap=.06)
    def stripes(r):
        for i, x in enumerate(range(20, 144, 14)):
            r.fill("#c8252a" if i % 2 == 0 else WHITE, x, 0, x + 14).fill(BLACK, x, 0, x + 1.6)
        r.fill(darker(WHITE, .1), 0, 90)
    w.bun(WHITE, marks=0, lip="#f0d9ac", paint=stripes)
    w.on("body")
    for s in (-1, 1): w.plate([(0, .02), (s * .12, .065), (s * .12, -.065), (0, -.02)], .04, "#2a4fa3", lambda p: w.wrap(.06)((p[0], p[1] + .74, p[2])))
    w.ball(w.wrap(.09)((0, .74, 0)), .035, GOLD, 6, 4)
    w.on("hat")
    straw = "#ecc873"
    r = w.atlas.region(96, 40, straw)
    for y in range(4, 40, 7): r.line([(0, y), (96, y)], 1.8, darker(straw, .3), smooth=1)
    brim(w, straw, .50, thick=.035)
    w.lathe([(.29, 0), (.29, .22), (.27, .235), (.02, .235)], r, 16)
    band = w.atlas.region(96, 12, "#c8252a").fill(WHITE, 0, 4, None, 8)
    w.lathe([(.298, .04), (.30, .14), (.28, .145)], band, 16, line=INK * .6)
    return w


@design
def lil_smokie():
    """A cocktail sausage in a pastry blanket. Two thirds the size, all eyes."""
    w = Wizard("#a8341f", 1.22, .29, scale=.70, stomach=.58)
    w.eye_y, w.mouth_y = .86, .60
    w.my = w.py(w.mouth_y)
    w.eyes("#4a2a14", look=(0, -.2), size=.128, gap=.118)
    w.mouth(19, 14, 8, teeth="top", n=4, tongue=True, y=0)
    for s in (-1, 1): w.b.oval(128 + s * 42, w.my - 4, 8, 5, "#e8705a")
    w.b.line([(96, w.py(.24)), (112, w.py(.16)), (128, w.py(.22)), (146, w.py(.13)), (160, w.py(.2))], 9, "#5c160c", 3)
    ridge = lambda a, k: 1 + .30 * abs(sin(pi * (k * 2.4 + a / (2 * pi))))
    w.bun("#d9a04c", low=.14, high=.66, gap=58, thick=.125, lump=ridge, marks=5, paint=lambda r: r.blotches(6, 14, "#f0c878", 6).blotches(8, 7, "#b06f28", 4))
    w.on("hat")  # A cocktail umbrella.
    r = w.atlas.region(96, 36, "#f2608c")
    for i in range(8): r.poly([(i * 12, 36), (i * 12 + 6, 36), (i * 12 + 6, 0), (i * 12, 0)], (WHITE, "#3fb5a8")[i % 2])
    for x in range(0, 96, 6): r.line([(x, 0), (x, 36)], 1.6, BLACK, smooth=1)
    lean = turned(0, 0, -9)
    w.tube([(0, -.02, 0, .026), (0, .50, 0, .026)], "#e8cd98", 6, move=lean)
    w.lathe([(.02, .28), (.50, .22), (.52, .24), (.30, .40), (.03, .50)], r, 16, wobble=lambda a, y: 1 + .05 * cos(8 * a), move=lean, shade=.45)
    w.ball(lean((0, .53, 0)), .045, "#c8252a", 7, 5)
    w.ball(lean((0, .12, 0)), (.10, .09, .10), "#7f9a3a", 8, 6)
    return w


@design
def detroit():
    """Motor City: chrome pipes, chili and a hard hat."""
    w = Wizard("#9c3222")
    w.eyes("#4a2f14", lid="angry", squint=.25)
    w.mouth(21, 8, -4, n=6, gone=(1,))
    for s in (-1, 1): w.b.blotches(4 + s, 4, "#2a1a18", 5, box=(128 + s * 40 - 9, w.my - 20, 128 + s * 40 + 9, w.my + 14))
    w.heap("#5c1a0c", .62, .10, .18, .06, 6, 8)
    w.chunks(ONION, 6, .04, .56, .14, .15, 5, gap=.06)
    denim = "#38588a"
    def overalls(r):
        r.fill(darker(denim), 28, 0, 32).fill(darker(denim), 132, 0, 136).line([(24, 0), (24, 96)], 1.8, "#e0a040", smooth=1).line([(140, 0), (140, 96)], 1.8, "#e0a040", smooth=1)
        r.fill(darker(denim, .3), 62, 40, 102, 76).line([(62, 40), (102, 40), (102, 76), (62, 76), (62, 40)], 2, "#e0a040", smooth=1).blotches(4, 6, "#20283a", 6)
    w.bun(denim, marks=5, paint=overalls)
    w.on("bun")
    for s in (-1, 1):  # Exhausts up the back.
        for k, x in enumerate((.17, .31)):
            w.tube([(s * x, .72, -.50 + .06 * k, .055), (s * x, 1.0, -.56 + .05 * k, .055), (s * (x + .05), 1.24 - .12 * k, -.60 + .05 * k, .06), (s * (x + .08), 1.32 - .12 * k, -.63 + .05 * k, .07)], "#c9d2dc", 8, 2)
            w.ball((s * (x + .083), 1.335 - .12 * k, -.635 + .05 * k), (.045, .02, .045), BLACK, 7, 4, 0, (-20, 0, 0))
    w.on("hat")
    r = w.atlas.region(96, 40, "#f0a81e").creases(6, 4, 9, 2.2)
    w.lathe([(.32, -.01), (.33, .10), (.29, .23), (.17, .32), (.04, .345)], r, 14)
    brim(w, "#f0a81e", .40, .44, lambda a: -.03 * cos(a), y=-.02)
    w.tube([(0, .03, .335, .03), (0, .22, .285, .035), (0, .345, .08, .04), (0, .345, -.08, .04), (0, .22, -.285, .035), (0, .03, -.335, .03)], "#f7c65a", 6)
    gear = [((.10 if k % 4 < 2 else .075) * cos(pi * k / 14), (.10 if k % 4 < 2 else .075) * sin(pi * k / 14)) for k in range(28)]
    w.plate(gear, .03, STEEL, lambda p: turned(-14, 0, 0)((p[0], p[1] + .13, .335 + p[2])), line=INK * .8)
    w.ball((0, .16, .345), (.03, .03, .035), BLACK, 6, 4, 0)
    return w


@design
def the_michigan():
    """Meat sauce and a lacrosse-style goal: a hockey player with a stick on his back."""
    w = Wizard("#b23a2a")
    w.eyes("#2f6fb0", lid="angry", odd=.82)
    w.b.oval(154, w.py(w.eye_y) - 2, 17, 17, "#5c2a5a")
    w.mouth(22, 10, 5, n=7, gone=(2, 4), y=2)
    w.heap("#7d3214", .62, .10, .18, .06, 5, 9)
    w.squiggle(MUSTARD, .16, .06, 14, 2, 6)
    navy, maize = "#c1272d", WHITE
    def jersey(r):
        r.fill(maize, 0, 58, None, 76).fill(BLACK, 0, 56, None, 58).fill(BLACK, 0, 76, None, 78)
        for x in (72, 86): r.line([(x, 18), (x, 46)], 7, WHITE, 2, smooth=1)  # Number 11.
    w.bun(navy, marks=4, lip=lighter(navy, .2), paint=jersey)
    w.on("bun")
    tape = w.atlas.region(12, 48, "#b9824a").fill("#1d1a20", 0, 0, None, 10)
    lean = turned(0, 0, 38, at=(0, .92, -.62))
    w.tube([(0, .62, 0, .03), (0, -.48, 0, .03)], tape, 5, move=lean)
    w.plate([(-.03, -.40), (-.03, -.55), (.26, -.60), (.27, -.50), (.03, -.46), (.03, -.40)], .05, "#1d1a20", lambda p: lean((p[0], p[1], p[2] - .025)))
    w.on("hat")  # A skater's helmet: two shells, vents, ear guards and loose straps.
    r = w.atlas.region(96, 44, navy).fill(WHITE, 42, 0, 54).fill(BLACK, 40, 0, 42).fill(BLACK, 54, 0, 56).fill(lighter(navy, .25), 60, 4, 63, 24)
    for x in (30, 66): r.line([(x, 12), (x, 24)], 4.5, BLACK, smooth=1)
    for x in (6, 90): r.line([(x, 10), (x, 26)], 4.5, BLACK, smooth=1)
    w.lathe([(.325, -.04), (.345, .02), (.345, .13), (.31, .23), (.20, .315), (.04, .335)], r, 16)
    w.lathe([(.335, -.065), (.36, -.035), (.35, .0)], "#1d1a20", 16, line=INK * .7)
    seam = [(.352 * sin(a), .02 + .335 * cos(a), -.05, .02) for a in (pi * (k / 10 - .5) for k in range(11))]
    w.tube(seam, "#1d1a20", 5, line=0)
    for s in (-1, 1):
        w.plate([(-.10, .04), (-.115, -.10), (-.05, -.20), (.05, -.20), (.10, -.10), (.09, .04)], .045, WHITE, lambda p, s=s: (s * (.325 + p[2]), p[1], p[0] - .01), smooth=2)
        w.ball((s * .372, -.085, -.01), (.012, .045, .04), BLACK, 8, 5, 0)
        w.tube([(s * .345, -.17, .02, .02), (s * .37, -.27, .07, .02), (s * .355, -.36, .10, .018)], "#1d1a20", 5, 2, line=INK * .5)
        w.ball((s * .355, -.375, .10), (.028, .024, .028), STEEL, 6, 4, INK * .6)
    return w


@design
def sonoran():
    """Bacon, beans, jalapeños and a saguaro in bloom."""
    w = Wizard("#b23a26", marks=False)
    w.bacon(4, .74, .02)
    w.eyes("#3a2415", lid="sleepy", look=(.2, 0))
    w.mouth(17, 5, 5, teeth="top", n=5, skew=-3)
    w.mustache("#2a1712", "thin")
    w.chunks(BEAN, 7, .055, .62, .10, .15, 3, "bean")
    w.chunks("#e2402c", 5, .05, .60, .12, .16, 8)
    w.squiggle("#fbf6e6", .60, .10, 16, 5, 6)
    def zigzag(r):
        colors = ("#2f8f8a", "#e2572c", "#f2b02c")
        for i, y in enumerate((16, 40, 64)):
            r.line([(x, y + (9 if n % 2 else 0)) for n, x in enumerate(range(-4, 176, 12))], 6, colors[i], 2, smooth=1)
    w.bun("#e6c48e", low=.22, high=1.06, marks=4, paint=zigzag)
    w.rim(.05, "#e2572c", .035, 5, 24)
    w.on("hat")
    green = "#3f8f4a"
    r = w.atlas.region(64, 48, green)
    for x in range(4, 64, 9): r.line([(x, 0), (x, 48)], 2, darker(green, .55), smooth=1)
    for x in range(8, 64, 9):
        for y in range(5, 48, 11): r.oval(x, y + x % 3, 1.5, 1.5, "#f3ecc8")
    w.lathe([(.32, -.04), (.40, 0), (.40, .05), (.32, .09)], "#c9713d", 14)
    w.lathe([(.29, .06), (.27, .20), (.22, .38), (.19, .52), (.12, .62), (.03, .65)], r, 12, wobble=lambda a, y: 1 + .05 * cos(6 * a))
    for s, y in ((-1, .26), (1, .34)): w.tube([(s * .18, y, 0, .07), (s * .33, y + .01, 0, .08), (s * .38, y + .10, 0, .08), (s * .38, y + .23, 0, .065), (s * .38, y + .27, 0, .03)], r, 8, 2)
    for a in range(6): w.ball((.07 * sin(a * pi / 3), .67, .07 * cos(a * pi / 3)), (.045, .025, .045), "#f0579a", 6, 4, INK * .7)
    w.ball((0, .69, 0), .032, MUSTARD, 6, 4, INK * .6)
    return w


@design
def dodger_dog():
    """The ballpark classic, stitched like a baseball."""
    w = Wizard("#c4412e")
    w.eyes("#2a4f8c", look=(-.55, 0), lid="angry")
    for s in (-1, 1): w.b.line([(128 + s * 14, w.py(1.03)), (128 + s * 30, w.py(1.02))], 5, BLACK, smooth=1)
    w.mouth(18, 6, 4, n=5, skew=4, y=3)
    w.squiggle(MUSTARD, .60, .10, 19, 5, 9)
    def stitches(r):
        for x0 in (36, 128):
            curve = [(x0 + 10 * sin(y / 96 * pi) * (1 if x0 < 80 else -1), y) for y in range(-6, 104, 8)]
            r.line(curve, 2.4, "#c8252a", smooth=1)
            for x, y in curve: r.line([(x - 6, y - 4), (x, y), (x + 6, y - 4)], 2.2, "#c8252a", smooth=1)
    w.bun("#f1ebdc", marks=3, lip="#e6d3ab", paint=stitches)
    w.on("hat")
    blue = "#2557b5"
    r = w.atlas.region(96, 40, blue).creases(4, 3, 9, 2.2).fill(lighter(blue, .35), 58, 6, 62, 26)
    w.lathe([(.315, -.04), (.33, .08), (.30, .20), (.19, .30), (.04, .335)], r, 14)
    w.plate([(-.24, .16), (-.28, .28), (-.17, .45), (0, .50), (.17, .45), (.28, .28), (.24, .16)], .035, blue, lambda p: (p[0], p[2] + .0 - .8 * p[0] ** 2, p[1]), smooth=2, shade=.4)
    w.plate([(-.13, .06), (-.14, -.18), (-.05, -.30), (.07, -.28), (.13, -.12), (.12, .06)], .05, blue, lambda p: (.30 + p[2], p[1], p[0]), smooth=2)
    w.ball((.35, -.13, .0), (.02, .055, .05), darker(blue, .6), 8, 5, 0)
    ball = w.atlas.region(32, 24, WHITE).line([(4, 0), (10, 12), (4, 24)], 2.4, "#c8252a").line([(28, 0), (22, 12), (28, 24)], 2.4, "#c8252a")
    w.ball((0, .14, .315), (.085, .085, .035), ball, 9, 6, flat=True, turn=(-14, 0, 0), shade=0)  # Beaned.
    return w


@design
def the_brat():
    """A bratwurst with no manners."""
    w = Wizard("#d9a47c")
    w.eyes("#3f86b8", look=(.1, .2), odd=.8)
    w.brows("#a85a20", -.03, .024, .10)
    w.mouth(21, 9, 6, teeth="top", n=6, gone=(3,))
    w.on("body").plate([(-.045, .02), (-.05, -.10), (0, -.14), (.05, -.10), (.045, .02)], .035, "#e8606c", lambda p: w.wrap(.01)((p[0] + .02, p[1] + w.mouth_y - .03, p[2])), smooth=2)
    for s in (-1, 1):
        for dx, dy in ((0, 0), (8, 4), (3, 9)): w.b.oval(128 + s * (30 + dx), w.py(1.02) + dy, 1.9, 1.9, "#a85a20")
    w.grill(3, "#8a4a26", .50, .16)
    w.squiggle("#c98f1e", .55, .10, 17, 4, 8)
    def salt(r): r.blotches(3, 20, WHITE, 3, line=1.4)
    w.bun("#7d3f1a", marks=5, lip="#c98a4c", paint=salt)
    w.on("hat")  # A propeller beanie.
    r = w.atlas.region(96, 36, "#e2402c")
    for i, c in enumerate(("#e2402c", "#f2c21d", "#2f7fd0", "#3fa24a") * 2): r.fill(c, i * 12, 0, i * 12 + 12).fill(BLACK, i * 12, 0, i * 12 + 1.6)
    w.lathe([(.31, -.03), (.315, .07), (.27, .19), (.15, .26), (.03, .28)], r, 16)
    w.tube([(0, .27, 0, .02), (0, .36, 0, .02)], STEEL, 5)
    for s in (-1, 1): w.plate([(0, -.02), (s * .12, -.075), (s * .29, -.06), (s * .31, .02), (s * .16, .05), (0, .02)], .025, "#f2c21d" if s > 0 else "#2f7fd0", lambda p, s=s: (p[0], .36 + p[2] + s * p[1] * .5, p[1]), smooth=2)
    w.ball((0, .385, 0), .04, "#e2402c", 7, 5)
    return w


@design
def kdog():
    """A potato-crusted Korean corn dog, dressed for the stage."""
    gold = "#dd9a3a"
    w = Wizard(gold, marks=False, stand=.13)
    w.b.blotches(5, 40, "#b8701f", 3.4).fill(gold, 84, 36, 172, 128)
    w.eyes("#7a4ac0", look=(0, .1), lash=True)
    w.mouth(16, 6, 6, teeth="top", n=6)
    for s in (-1, 1): w.b.oval(128 + s * 36, w.my - 8, 8, 5, "#f08a7a")
    w.squiggle(KETCHUP, .62, .10, 18, 5, 7)
    w.squiggle(MUSTARD, .57, .07, -18, 5, 7)
    w.tube([(0, -.14, 0, .042), (0, .06, 0, .042)], "#e8cd98", 7)
    w.bun("#c9822c", thick=.10, marks=4, lip="#eab860", paint=lambda r: r.blotches(3, 22, WHITE, 2))
    w.on("bun")
    rng = random.Random(4)
    for i in range(34):  # Fried potato cubes.
        a, k = 1.0 + (i * .618 % 1) * 4.3, .10 + .8 * i / 34
        w.box(w.lip(k, a, .95), (.105, .10, .09), ("#f0c25e", "#e3a640", "#f7d88a")[i % 3], (rng.uniform(-30, 30), a * 57, rng.uniform(-30, 30)))
    w.on("body")  # Headset mic.
    w.tube([(*w.wrap(.03)((x, 1.10 - .1 * k, .01)), .013) for k, x in enumerate((.42, .34, .24, .17))], BLACK, 4, 2, line=0)
    w.ball(w.wrap(.05)((.16, .79 + .01, .01)), .035, BLACK, 7, 5, 0)
    w.on("hat")  # Hair.
    pink = "#f27ab0"
    r = w.strands(pink, 72, 40, 6, 5)
    w.lathe([(.31, -.12), (.345, .02), (.33, .16), (.23, .27), (.06, .31)], r, 14, move=lambda p: (p[0], p[1] + (.13 if p[2] > .12 and p[1] < 0 else 0), p[2]))
    for i, (x, y, z, long) in enumerate(((-.20, .20, .20, .26), (-.09, .24, .22, .30), (.03, .25, .22, .30), (.15, .22, .2, .22))):
        w.tube([(x, y, z, .07), (x + .10, y + .02, z + .12, .075), (x + .20, y - .10, z + .13, .055), (x + .24, y - long, z + .08, .008)], r, 7, 2)
    for s in (-1, 1): w.tube([(s * .30, .06, .04, .06), (s * .345, -.10, .05, .05), (s * .31, -.24, .08, .008)], r, 6, 2)
    return w


@design
def ina_pickle():
    """Wedged in a dill and not happy about it."""
    w = Wizard("#c8452f")
    w.eyes("#3a2415", look=(-.3, -.1), lid="sad", lash=True)
    w.mouth(18, 9, -5, teeth="both", n=7, lips="#e2305a")
    w.squiggle("#e9dc4a", .58, .10, 16, 4, 8)
    dill = "#5f9a2e"
    bumps = lambda a, k: 1 + .13 * sin(7 * a) * sin(k * 17)
    w.bun(dill, low=.14, high=1.12, gap=42, thick=.15, lip="#b9d873", lump=bumps, marks=6, paint=lambda r: r.blotches(6, 26, "#86bd45", 4).blotches(9, 18, "#3f7420", 3))
    w.on("bun")
    for i in range(12): w.ball(w.lip(.12 + .066 * i, 1.0 + (i * .618 % 1) * 4.3, 1.0), .035, "#86bd45", 6, 4, INK * .8)
    w.on("body")
    for s in (-1, 1): w.ball((s * .315, .98, .02), (.03, .045, .03), GOLD, 7, 5)
    w.on("hat")  # The jar lid, and the dill that came with it.
    r = w.atlas.region(96, 20, "#e8b23f")
    for x in range(2, 96, 5): r.line([(x, 0), (x, 20)], 1.8, darker("#e8b23f", .5), smooth=1)
    lean = turned(0, 0, 7)
    w.lathe([(.35, -.02), (.37, 0), (.37, .14), (.34, .165), (.31, .15), (.02, .15)], r, 18, move=lean)
    for i in range(3):
        a = -.5 + i * .45
        stem = [(0, .15, -.04, .018), (.10 * sin(a * 2), .34, -.04, .015), (.30 * sin(a * 2), .50 + .05 * (i == 1), -.04, .010)]
        w.tube(stem, "#3f7420", 5, 2, move=lean, line=INK * .6)
        for k in range(6): w.ball(lean((stem[2][0] + .07 * sin(k * 1.05), stem[2][1] + .05 * cos(k * 1.05), -.04 + .02 * (k % 2))), (.038, .03, .03), "#7fc043", 5, 4, INK * .6)
    return w


@design
def the_big_kielbowski():
    """A curved kielbasa in a cardigan. He abides."""
    bend = lambda y: (0, .10 * cos((y - .1) / 1.4 * 2 * pi) - .06)
    w = Wizard("#9c4a2c", radius=.295, sway=bend)
    w.shades("#2a1d18", "#2a1d18", .12, .08, .8, "#8c6a4a")
    w.mouth(16, 4, 3, teeth="none", y=2)
    hair = "#a8763e"
    w.beard(hair, .23, .20, .085, .3, .02)
    w.mustache(hair, "walrus")
    w.grill(3, "#5c2214", .52, .16)
    def cardigan(r):
        r.fill("#8a7458", 0, 24, None, 72)
        for y, c in ((14, "#4a3324"), (82, "#4a3324")): r.line([(x, y + (7 if n % 2 else -7)) for n, x in enumerate(range(-4, 176, 11))], 5, c, smooth=1)
        for n, x in enumerate(range(12, 164, 28)): r.poly([(x, 48), (x + 12, 32), (x + 24, 48), (x + 12, 64)], "#efe0c0", 2).poly([(x + 6, 48), (x + 12, 40), (x + 18, 48), (x + 12, 56)], "#4a3324")
    w.bun("#d9c39a", marks=0, lip="#efe0c0", paint=cardigan)
    w.rim(.95, "#efe0c0", .055, 6)
    w.on("hat")  # Long hair, and a bowling pin that will not fall.
    r = w.strands(hair, 80, 44, 9, 4)
    part = lambda p: (p[0], p[1] - .03 * max(0, 1 - abs(p[0]) / .08) * (p[1] > .15), p[2])
    w.lathe([(.29, -.02), (.325, .04), (.31, .15), (.21, .24), (.04, .26)], r, 14, move=part)
    w.drape(-.80, .80, .10, lambda x: -.40 - .03 * (round(x * 12) % 2), .055, r, lambda p: (sin(pi + p[0] / .31) * (.31 + p[2] - .08 * min(0, p[1])), p[1], cos(pi + p[0] / .31) * (.31 + p[2] - .08 * min(0, p[1]))), cols=14, rows=4)
    pin = w.atlas.region(32, 32, WHITE).fill("#c8252a", 0, 9, None, 11.5).fill("#c8252a", 0, 13.5, None, 16)
    w.lathe([(.05, .22), (.085, .32), (.10, .40), (.075, .50), (.042, .58), (.055, .65), (.04, .70), (.01, .715)], pin, 9)
    return w


# --- The puns -------------------------------------------------------------

@design
def the_wurst():
    """The villain. Blood sausage, high collar, iron crown."""
    w = Wizard("#4a2434")
    w.eyes("#e8d020", lid="angry", white="#f7e9a0")
    w.brows("#1a0f18", -.045, .034, .12)
    w.mouth(24, 10, 7, teeth="sharp", n=8, tone=CREAM, y=2)
    w.squiggle("#7fb52c", .62, .08, 18, 5, 9)
    robe = "#2f2440"
    w.bun(robe, marks=6, lip="#8a2a6a", paint=lambda r: r.fill("#1d1430", 0, 80).blotches(4, 10, "#43305c", 6))
    w.on("bun")
    for s in (-1, 1):  # The collar.
        w.plate([(0, 0), (.34, 0), (.42, .38), (.24, .24), (.10, .30)], .04, "#8a2a6a", lambda p, s=s: (s * (.47 + p[2] + .25 * p[1]), p[1] + .96, .24 - p[0]))
    w.plate([(-.36, 0), (.36, 0), (.40, .28), (.20, .20), (0, .32), (-.20, .20), (-.40, .28)], .04, "#8a2a6a", lambda p: (p[0], p[1] + .96, -.44 - p[2] - .25 * p[1]))
    w.on("hat")
    iron = "#5b6274"
    r = w.atlas.region(96, 24, iron).creases(5, 6, 8, 2.2)
    w.lathe([(.31, -.03), (.33, .0), (.33, .12), (.30, .14), (.27, .10)], r, 14)
    for k in range(7):
        a = 2 * pi * k / 7
        tall = .30 if k in (0,) else .24
        w.tube([(.315 * sin(a), .10, .315 * cos(a), .06), (.35 * sin(a), .10 + tall * .5, .35 * cos(a), .045), (.41 * sin(a), .12 + tall, .41 * cos(a), .004)], iron, 5)
        w.ball((.335 * sin(a + pi / 7), .06, .335 * cos(a + pi / 7)), .035, "#c8252a", 6, 4, INK * .7)
    w.lathe([(.28, .06), (.24, .18), (.10, .24)], "#8a2a6a", 12)
    return w


@design
def ash_ketchup():
    """Half charcoal, half condiment."""
    w = Wizard("#b5402f")
    w.b.poly([(0, 256), (0, 190), (30, 200), (60, 180), (96, 200), (128, 186), (160, 202), (196, 182), (226, 200), (256, 190), (256, 256)], "#3a3438", 2.6).blotches(6, 14, "#6b6468", 3, box=(4, 208, 252, 250))
    w.eyes("#4a2a14", look=(0, .1))
    w.brows("#17141c", -.03, .024, .095)
    w.mouth(22, 11, 7, teeth="top", n=6, tongue=True)
    for s in (-1, 1): w.b.line([(128 + s * 33, w.my - 14), (128 + s * 38, w.my - 7), (128 + s * 33, w.my - 5), (128 + s * 39, w.my + 2)], 2.6, BLACK, smooth=1)
    w.squiggle(KETCHUP, .60, .16, 18, 4, 10)
    vest = "#3f6fc0"
    w.bun(vest, marks=3, lip=WHITE, paint=lambda r: r.fill("#f2c21d", 0, 78, None, 86).fill(BLACK, 0, 76, None, 78).fill(WHITE, 24, 0, 30).fill(WHITE, 134, 0, 140))
    w.rim(.95, WHITE, .05, 6)
    w.on("hat")
    spike = "#17141c"
    for a, y in ((-2.4, -.10), (-1.9, -.06), (-1.4, -.10), (1.4, -.10), (1.9, -.06), (2.4, -.10), (3.14, -.10)):
        w.tube([(.24 * sin(a), y + .06, .24 * cos(a), .085), (.38 * sin(a), y, .38 * cos(a), .055), (.50 * sin(a), y - .09, .50 * cos(a), .004)], spike, 5, line=0)
    r = cap(w, KETCHUP, KETCHUP, front=WHITE, bill_long=.24, button=WHITE)
    r.poly([(48, 9), (51, 18), (54, 25), (52, 31), (48, 33), (44, 31), (42, 25), (45, 18)], KETCHUP, 2)  # One drop of ketchup.
    return w


@design
def barbie_q():
    """Grill marks, pink bun, perfect hair."""
    w = Wizard("#c4603e")
    w.eyes("#3f9ad0", look=(.1, .1), lash=True, lids="#f27ab0", lid=None)
    w.mouth(17, 7, 7, teeth="top", n=7, lips="#e8307a")
    w.grill(3, "#6b2414", .50, .16)
    w.squiggle("#5c160c", .56, .10, 17, 4, 9)
    pink = "#f25c9c"
    w.bun(pink, marks=4, lip="#ffb3d1", paint=lambda r: r.blotches(4, 16, "#ff8fbd", 5).blotches(7, 14, WHITE, 2))
    w.on("body")
    for k in range(-4, 5): w.ball(w.wrap(.05)((k * .062, .76 + .006 * k * k, 0)), .032, WHITE, 6, 4, INK * .8)
    w.on("hat")
    blond = "#f5cf5a"
    r = w.strands(blond, 80, 44, 4, 5)
    w.lathe([(.29, -.04), (.33, .04), (.32, .16), (.23, .26), (.05, .30)], r, 14)
    w.tube([(-.02, .22, .24, .08), (.16, .16, .27, .085), (.29, .02, .18, .075), (.35, -.16, .10, .07), (.33, -.36, .12, .06), (.42, -.48, .12, .01)], r, 7, 2)
    w.tube([(-.04, .22, .24, .07), (-.20, .14, .24, .08), (-.31, -.02, .14, .07), (-.35, -.20, .08, .065), (-.33, -.38, .10, .055), (-.42, -.48, .1, .01)], r, 7, 2)
    w.tube([(0, .20, -.24, .10), (0, .30, -.38, .12), (0, .12, -.50, .13), (0, -.14, -.50, .11), (.04, -.32, -.46, .08), (.10, -.42, -.52, .01)], r, 8, 2)
    w.tube([(0, .22, -.27, .13), (0, .25, -.31, .13)], pink, 8)
    for s in (-1, 1):  # Sunglasses, pushed up.
        heart = [(0, -.09), (.09, .01), (.08, .075), (.035, .085), (0, .05), (-.035, .085), (-.08, .075), (-.09, .01)]
        w.plate(heart, .03, w.atlas.region(20, 18, "#e8307a").line([(5, 10), (9, 4)], 2.4, WHITE), lambda p, s=s: turned(-34, 0, 0, at=(s * .105, .22, .29))((p[0], p[1], p[2])), smooth=2, shade=0)
    return w


@design
def anne_chovie():
    """Red braids, freckles, a straw hat and a fish."""
    w = Wizard("#dd8a63")
    w.eyes("#3f8a6a", look=(0, -.2), lash=True)
    w.brows("#b8481f", .03, .018, .15)
    w.mouth(17, 6, 6, teeth="top", n=5, gone=(2,))
    for s in (-1, 1):
        w.b.oval(128 + s * 36, w.my - 9, 8, 6, "#f0a07a")
        for dx, dy in ((-6, 0), (0, 4), (6, -1), (1, -4)): w.b.oval(128 + s * 35 + dx, w.my - 9 + dy, 1.7, 1.7, "#9c4a24")
    w.squiggle("#e9dc9a", .50, .10, 17, 4, 7)
    sea = "#5fa8a0"
    def scales(r):
        for row, y in enumerate(range(0, 100, 12)):
            for x in range(-6 + 7 * (row % 2), 176, 14): r.line([(x - 7, y - 5), (x - 5, y + 1), (x, y + 4), (x + 5, y + 1), (x + 7, y - 5)], 2.2, darker(sea, .5), smooth=1)
        r.fill(lighter(sea, .4), 0, 0, 18).fill(lighter(sea, .4), 146)
    w.bun(sea, marks=0, paint=scales)
    w.on("body")
    w.drape(-.24, .24, .84, lambda x: .72 - .05 * cos(x * 40), .05, WHITE, w.wrap(.02), cols=12)
    w.on("hat")
    red, straw = "#c8481f", "#ecc873"
    hair = w.strands(red, 48, 32, 3)
    w.lathe([(.295, -.12), (.32, -.02), (.26, .02)], hair, 14, move=lambda p: (p[0], p[1] + (.12 if p[2] > .14 and p[1] < 0 else 0), p[2]))
    for s in (-1, 1):
        path = [(s * .29, -.04, .12, .06), (s * .37, -.12, .30, .06)] + [(s * (.36 + .012 * (k % 2)), -.20 - .072 * k, .47 + .012 * k, .066 if k % 2 else .050) for k in range(5)]
        w.tube(path + [(s * .36, -.55, .53, .036), (s * .37, -.63, .54, .062), (s * .37, -.70, .55, .01)], hair, 7)
        w.ball((s * .36, -.545, .53), (.058, .035, .058), "#3f8ad0", 7, 4)
    r = w.atlas.region(96, 36, straw)
    for y in range(4, 36, 7): r.line([(0, y), (96, y)], 1.8, darker(straw, .3), smooth=1)
    brim(w, straw, .54, curl=lambda a: -.05 + .03 * sin(3 * a), thick=.035)
    w.lathe([(.29, 0), (.285, .14), (.22, .21), (.05, .23)], r, 14)
    w.lathe([(.298, .03), (.30, .10), (.28, .105)], "#3f8ad0", 14, line=INK * .6)
    # The fish, lying across the crown.
    fish = w.atlas.region(56, 24, "#8fa8c0").fill("#dfe8ee", 0, 0, 12).fill("#dfe8ee", 44)
    bed = turned(0, 0, 8, at=(0, .28, .02))
    w.tube([(-.36, .02, 0, .02), (-.30, .02, 0, .06), (-.16, .03, 0, .095), (.04, .02, 0, .085), (.22, .0, 0, .045), (.28, .0, 0, .03)], fish, 8, move=bed)
    w.plate([(.24, 0), (.42, .12), (.38, 0), (.42, -.12)], .03, "#6f8aa5", lambda p: bed((p[0], p[1], p[2] - .015)))
    w.plate([(-.10, .08), (0, .19), (.08, .08)], .025, "#6f8aa5", lambda p: bed((p[0], p[1], p[2] - .012)))
    for s in (-1, 1):
        w.ball(bed((-.25, .05, s * .06)), (.034, .034, .02), WHITE, 7, 5, INK * .7)
        w.ball(bed((-.255, .05, s * .078)), (.015, .015, .01), BLACK, 6, 4, 0)
    return w


@design
def the_dogfather():
    """Makes offers. Bun in black tie."""
    w = Wizard("#a8503a", radius=.295)
    w.eyes("#2a1712", lid="sleepy", squint=.15)
    w.brows("#2a2024", -.012, .034, .12)
    w.mouth(17, 4, -7, teeth="none", y=3)
    w.mustache("#2a2024", "thin")
    for s in (-1, 1):  # Jowls.
        w.ball(w.wrap()((s * .17, w.mouth_y - .035, -.02)), (.085, .10, .075), w.skin, 8, 6)
    w.b.poly([(98, 256), (98, 150), (128, 188), (158, 150), (158, 256)], WHITE, 2.6)
    for y in (200, 218, 236): w.b.oval(128, y, 3, 3, BLACK)
    for s in (-1, 1): w.plate([(0, .025), (s * .13, .08), (s * .13, -.08), (0, -.025)], .045, "#17141c", lambda p: w.wrap(.05)((p[0], p[1] + .70, p[2])))
    w.ball(w.wrap(.085)((0, .70, 0)), .035, "#3a3440", 6, 4)
    suit = "#2a2832"
    def pinstripe(r):
        for x in range(26, 140, 10): r.line([(x, 0), (x, 96)], 1.6, "#6b6878", smooth=1)
    w.bun(suit, marks=0, lip="#45424f", paint=pinstripe)
    w.on("bun")  # A rose.
    x, y, z = w.lip(.72, .74, .98)
    for k in range(5): w.ball((x + .035 * sin(k * 1.26), y + .035 * cos(k * 1.26), z + .02), .035, "#d3222c", 6, 4, INK * .7)
    w.ball((x, y, z + .045), .03, "#8c1420", 6, 4, INK * .6)
    w.plate([(0, 0), (.05, -.08), (0, -.11), (-.03, -.07)], .02, GREEN, lambda p: (p[0] + x, p[1] + y - .03, p[2] + z))
    w.on("hat")
    fedora(w, "#3a3742", "#17141c", 7)
    return w


@design
def old_dog():
    """Has been under the heat lamp since the park opened."""
    w = Wizard("#a87864", height=1.42, sway=lambda y: (0, .14 * max(0, y - .7) ** 1.5))
    w.eyes("#7a8a9a", lid="sad", size=.092, squint=.1)
    w.specs(GOLD, .108, 1.0)
    w.brows("#e6e2da", .02, .030, .115, bush=True)
    w.mouth(17, 6, -5, n=6, gone=(0, 2, 3, 5), y=-1)
    for y in (-52, -58): w.b.line([(108, w.my + y), (128, w.my + y - 3), (148, w.my + y)], 2, BLACK, taper=.3)
    w.b.creases(12, 14, 14, 2.4, box=(100, 158, 158, 246))
    w.beard("#e6e2da", .23, .52, .08, 1.0, .03)
    w.mustache("#e6e2da", "walrus")
    w.bun("#a89474", marks=16, lip="#c4b494", paint=lambda r: r.blotches(5, 12, "#8a9a72", 4).blotches(6, 8, "#8a7658", 5))
    w.on("hat")
    tweed = "#7a6a52"
    r = w.atlas.region(96, 40, tweed)
    for x in range(-40, 96, 12): r.line([(x, 0), (x + 40, 40)], 1.8, "#a8967a", smooth=1).line([(x + 40, 0), (x, 40)], 1.8, "#4a3f30", smooth=1)
    w.lathe([(.30, -.03), (.36, .04), (.35, .12), (.25, .19), (.04, .21)], r, 14, move=lambda p: (p[0], p[1] - .22 * max(0, p[2]) * (p[1] > .08), p[2] + .05 * (p[1] > .02)))
    w.plate([(-.22, .20), (-.25, .32), (-.14, .44), (0, .47), (.14, .44), (.25, .32), (.22, .20)], .035, tweed, lambda p: (p[0], p[2] - .02 - .8 * p[0] ** 2 - .25 * (p[1] - .2), p[1]), smooth=2, shade=.4)
    w.ball((0, .205, .02), (.035, .02, .035), "#4a3f30", 6, 4, INK * .7)
    return w


@design
def top_dog():
    """The champion, and he will tell you so."""
    w = Wizard("#cf3a24")
    w.shades("#17141c", GOLD, .118, .085, .7, "#8a78d0")
    w.mouth(23, 9, 8, n=8, gold=(2, 5), skew=-3)
    w.squiggle(GOLD, .46, .08, 18, 3, 8)
    robe = "#7a2aa0"
    w.bun(robe, marks=5, lip="#a85ad0", paint=lambda r: [r.poly([(x, y - 6), (x + 5, y), (x, y + 6), (x - 5, y)], GOLD, 1.6) for x in range(34, 140, 24) for y in (24, 56)] and None)
    ermine = w.atlas.region(96, 16, WHITE)
    for x in range(5, 96, 9): ermine.oval(x, 5 + x % 7, 1.8, 3.2, BLACK)
    w.rim(.95, ermine, .075, 7, 16)
    w.rim(.03, ermine, .055, 6, 18)
    w.on("body")
    w.tube([(*w.wrap(.04)((x, .80 - 2.2 * (.2 - abs(x)) + 1.2 * (.2 - abs(x)) ** 2 * 4, .02)), .02) for x in (-.24, -.16, -.08, 0, .08, .16, .24)], GOLD, 5, 2)
    medal = w.atlas.region(32, 32, GOLD).line([(12, 12), (17, 8), (17, 24)], 4.5, BLACK, smooth=1).line([(12, 24), (22, 24)], 4, BLACK, smooth=1)
    w.ball(w.wrap(.08)((0, .52, 0)), (.11, .11, .035), medal, 12, 6, flat=True, shade=0)
    w.on("hat")
    r = w.atlas.region(96, 24, GOLD).fill(lighter(GOLD, .5), 0, 6, None, 9)
    w.lathe([(.32, -.04), (.34, -.02), (.34, .12), (.31, .14), (.28, .10)], r, 16)
    for k in range(8):
        a = 2 * pi * k / 8
        w.tube([(.315 * sin(a), .10, .315 * cos(a), .075), (.36 * sin(a), .30, .36 * cos(a), .012)], GOLD, 5)
        w.ball((.37 * sin(a), .33, .37 * cos(a)), .045, ("#d3222c", "#3f8ad0")[k % 2], 7, 5)
        w.ball((.35 * sin(a), .045, .35 * cos(a)), (.03, .04, .03), ("#3fb56a", "#d3222c")[k % 2], 6, 4, INK * .7)
    w.lathe([(.29, .06), (.25, .22), (.12, .28), (.02, .29)], robe, 12)
    return w


@design
def paul_bunyan():
    """Buffalo check, black beard, big axe."""
    w = Wizard("#b8553c", height=1.62, radius=.30, stomach=.74)
    w.eyes("#3a2415", lid=None, look=(0, .1))
    w.brows("#17110f", -.02, .042, .14)
    w.mouth(20, 8, 6, n=6, y=-1)
    w.beard("#2a1c18", .30, .36, .085, .5, .05, thick=.13)
    w.mustache("#2a1c18", "walrus")
    w.squiggle(MUSTARD, .42, .08, 19, 3, 9)
    red = "#c8252a"
    def check(r):
        for i, x in enumerate(range(0, 164, 18)):
            for j, y in enumerate(range(0, 96, 16)):
                r.fill((red, "#7a1420", "#1d1218")[i % 2 + j % 2], x, y, x + 18, y + 16)
    w.bun(red, high=1.12, marks=0, paint=check)
    w.on("bun")
    lean = turned(0, 0, -40, at=(0, 1.0, -.64))
    w.tube([(0, .52, 0, .034), (0, 0, 0, .03), (0, -.36, 0, .036)], "#b9824a", 6, move=lean)
    blade = [(-.05, .52), (.05, .54), (.20, .62), (.25, .46), (.20, .28), (.05, .37), (-.05, .38)]
    w.plate(blade, .07, w.atlas.region(32, 32, STEEL).fill("#dfe6ee", 23), lambda p: lean((p[0], p[1], p[2] - .035)))
    w.on("hat")
    knit = w.atlas.region(96, 40, "#d6452a")
    for x in range(3, 96, 8): knit.line([(x, 0), (x, 40)], 2, darker("#d6452a", .5), smooth=1)
    w.lathe([(.30, .02), (.32, .14), (.27, .28), (.15, .36), (.04, .38)], knit, 14)
    w.lathe([(.31, -.07), (.345, -.03), (.35, .06), (.31, .10)], w.atlas.region(96, 14, "#f0e2c0").creases(3, 9, 5, 2), 14)
    w.ball((0, .44, 0), .10, "#f0e2c0", 9, 7, lump=lambda p: 1 + .10 * sin(9 * p[0] + 5 * p[1]) * sin(8 * p[2]))
    return w


@design
def linksalot():
    """Sir. Plate bun, great helm, and mail made of sausages."""
    w = Wizard("#c23a2a")
    w.eyes("#3f6fc0", lid=None, look=(.1, .15))
    w.brows("#7a3a14", .02, .024)
    w.mouth(17, 6, 5, teeth="top", n=6)
    w.mustache("#7a3a14", "handlebar")
    b = w.b
    b.poly([(94, 256), (94, 148), (128, 156), (162, 148), (162, 256)], WHITE, 2.6)
    b.fill("#c8252a", 121, 160, 135, 252).fill("#c8252a", 98, 184, 158, 198)
    for k in range(8):  # A string of links for a gorget.
        a = -1.05 + 2.1 * k / 7
        at = w.wrap(.065)((a * .29, .80 - .07 * cos(a * 1.5), 0))
        w.ball(at, (.056, .038, .040), "#e08058", 7, 5, INK * .8, (0, a * 57, -a * 14))
    steel = "#8c97a8"
    step = lambda a, k: 1.12 if (k * 4) % 1 > .3 else .90
    def plates(r):
        for y in (22, 46, 70): r.line([(0, y), (164, y)], 2.4, BLACK, smooth=1).line([(0, y + 4), (164, y + 4)], 2, "#dfe6ee", smooth=1)
        for x in range(26, 144, 20):
            for y in (12, 36, 60, 84): r.oval(x, y, 1.9, 1.9, "#e8edf2", 1.2)
    w.bun(steel, marks=0, lump=step, lip="#c9d2dc", paint=plates)
    w.on("bun")
    for s in (-1, 1):
        for k in range(3): w.ball((s * (.46 + .05 * k), 1.02 - .075 * k, .0), (.15, .075, .20), "#c9d2dc" if k % 2 == 0 else steel, 9, 5, turn=(0, 0, -s * 24))
    w.on("hat")
    r = w.atlas.region(96, 44, "#aab4c2").creases(3, 3, 9, 2.2)
    for x in (24, 72): r.line([(x, 0), (x, 44)], 2, BLACK, smooth=1)
    helmet(w, r, .34, .325, -.05)
    visor = w.atlas.region(64, 28, "#c9d2dc").fill(BLACK, 6, 8, 28, 13).fill(BLACK, 36, 8, 58, 13)
    for x in range(12, 58, 8): visor.oval(x, 21, 1.8, 1.8, BLACK)
    up = turned(-30, 0, 0, at=(0, .07, .02))  # Raised.
    w.drape(-.42, .42, .20, lambda x: -.02 - .07 * cos(x * 3.6), .035, visor, lambda p: up((sin(p[0] / .37) * (.36 + p[2]), p[1], cos(p[0] / .37) * (.36 + p[2] + .10 * (1 - min(1, abs(p[0]) / .3))))), cols=10)
    for s in (-1, 1): w.ball((s * .35, .08, .02), (.03, .055, .055), GOLD, 8, 5)
    plume = w.strands("#d3222c", 40, 24, 4)
    w.tube([(0, .32, .02, .035), (0, .50, .02, .07), (0, .60, -.12, .10), (0, .54, -.32, .10), (0, .34, -.46, .075), (0, .16, -.50, .01)], plume, 7, 2)
    return w


@design
def bun_dmc():
    """Black hat, black glasses, gold rope."""
    w = Wizard("#8c4a34")
    w.shades("#17141c", BLACK, .125, .085, .45, "#8a90a8")
    w.mouth(20, 6, -3, n=6, gold=(1, 4), y=2)
    w.squiggle(MUSTARD, .36, .08, 17, 3, 8)
    place = w.wrap(.055)
    rope = w.atlas.region(64, 12, GOLD)
    for x in range(0, 64, 5): rope.line([(x, 0), (x + 5, 12)], 1.8, "#8a5a10", smooth=1)
    xs = [-.27 + .54 * k / 14 for k in range(15)]
    w.tube([(*place((x, .80 - .34 * (1 - (x / .27) ** 2), .02)), .034 if k % 2 else .042) for k, x in enumerate(xs)], rope, 7)
    bun = [(-.10, 0), (-.085, .055), (0, .075), (.085, .055), (.10, 0), (.085, -.055), (0, -.075), (-.085, -.055)]
    charm = w.atlas.region(24, 16, GOLD).fill("#c8252a", 0, 6, None, 11).fill(BLACK, 0, 5, None, 6).fill(BLACK, 0, 11, None, 12)
    w.plate(bun, .045, charm, lambda p: w.wrap(.07)((p[0], p[1] + .41, p[2])))
    leather = "#26222c"
    def jacket(r):
        r.fill("#3a3542", 24, 0, 34).fill("#3a3542", 130, 0, 140)
        for x in (40, 122): r.fill(WHITE, x, 0, x + 4)
        r.blotches(5, 5, "#4a4454", 5)
    w.bun(leather, marks=3, lip="#45404e", paint=jacket)
    w.rim(.95, "#3a3542", .06, 6)
    w.on("bun")
    for k in (.2, .4, .6, .8): w.ball(w.lip(k, .72, .98), .02, STEEL, 5, 4, INK * .6)
    w.on("hat")
    fedora(w, "#1f1c24", "#3a3542")
    return w


@design
def attila_the_bun():
    """Scourge of the condiment bar."""
    w = Wizard("#a8482f")
    w.eyes("#2a1712", lid="angry", squint=.12)
    w.brows("#17110f", -.05, .034, .12)
    w.mouth(22, 9, -6, n=6, gone=(4,))
    w.b.line([(96, w.py(1.2)), (104, w.py(1.05)), (100, w.py(.92))], 3.4, "#e8907a", 2)
    w.mustache("#17110f", "fu")
    w.tube([(*w.wrap(.03)((0, w.mouth_y - .10, 0)), .035), (*w.wrap(.06)((0, w.mouth_y - .20, 0)), .032), (*w.wrap(.05)((0, w.mouth_y - .33, 0)), .005)], "#17110f", 6)
    w.squiggle(KETCHUP, .50, .08, 18, 3, 9)
    hide = "#7a4a2a"
    def lamellar(r):
        for row, y in enumerate(range(6, 96, 15)):
            for x in range(22 + 6 * (row % 2), 142, 12): r.poly([(x, y), (x + 10, y), (x + 10, y + 9), (x + 5, y + 13), (x, y + 9)], ("#a87a44", "#8c6234")[(x + row) % 2], 1.6)
    w.bun(hide, marks=0, lip="#a87a44", paint=lamellar)
    fur = w.atlas.region(96, 16, "#5c4230").creases(3, 26, 7, 2)
    w.rim(.95, fur, .095, 6, 20)
    w.rim(.03, fur, .05, 6, 20)
    w.on("hat")
    r = w.atlas.region(96, 48, "#6b7484").creases(4, 5, 9, 2.2)
    for x in (0, 24, 48, 72): r.fill(GOLD, x, 0, x + 5).fill(BLACK, x + 5, 0, x + 6.4)
    w.lathe([(.31, .0), (.31, .12), (.25, .28), (.13, .42), (.05, .52), (.03, .60)], r, 12)
    w.lathe([(.32, -.07), (.40, 0), (.33, .09)], fur, 18, wobble=lambda a, y: 1 + .07 * sin(9 * a))
    w.tube([(0, .56, 0, .03), (0, .70, 0, .02), (0, .76, 0, .004)], GOLD, 5)
    tail = w.strands("#c8252a", 32, 20, 2)
    w.tube([(0, .60, 0, .045), (0, .64, -.12, .075), (0, .48, -.28, .08), (0, .26, -.36, .06), (0, .12, -.38, .008)], tail, 7, 2)
    return w


@design
def chili_con_carnage():
    """The chili got into him. Now it does the talking."""
    red, gore = "#a3161a", "#5c0a10"
    w = Wizard(red, lumps=lambda a, y: 1 + .05 * sin(4 * a + 8 * y) * sin(7 * y), marks=False)
    w.b.creases(5, 20, 20, 3, "#2a060c", box=(4, 40, 74, 250)).creases(6, 20, 20, 3, "#2a060c", box=(182, 40, 252, 250))
    for s in (-1, 1): w.b.line([(128 + s * 10, w.py(1.32)), (128 + s * 34, w.py(1.22)), (128 + s * 44, w.py(1.0)), (128 + s * 36, w.py(.7))], 4, "#2a060c", taper=.3)
    w.eyes("#f2c21d", lid="angry", lids=gore, white="#fbeeb0", size=.118, odd=1.15)
    w.mouth(27, 15, 10, teeth="sharp", n=9, tone=CREAM, y=5)
    w.heap(gore, .60, .08, .21, .08, 9, 3)
    w.chunks(BEAN, 7, .055, .54, .12, .17, 5, "bean", gap=.08)
    w.chunks(ONION, 4, .035, .50, .14, .15, 8, gap=.09)
    def claws(r):
        for x in (58, 74, 90): r.line([(x + 10, 14), (x + 2, 46), (x - 8, 80)], 6, red, 2.4, taper=.1)
        r.blotches(4, 12, gore, 5)
        for x in range(4, 164, 13): r.line([(x, 0), (x + 2, 9 + x % 11)], 8, gore, smooth=1)
    w.bun("#b8824a", marks=6, paint=claws)
    w.on("bun")
    for i in range(8):  # Chili breaking over the collar.
        x, y, z = w.lip(.94, .8 + i * .67, .5)
        w.ball((x, y, z), (.10, .065, .10), gore, 7, 5)
        if i % 2: w.tube([(x, y, z, .05), (x * 1.13, y - .13, z * 1.13, .04), (x * 1.15, y - .26, z * 1.15, .05), (x * 1.15, y - .31, z * 1.15, .01)], gore, 6)
    w.on("hat")
    curls(w, gore, (0, .02, 0), .13, 15, 4, (.27, .20, .27))
    curls(w, red, (0, .06, 0), .075, 8, 7, (.33, .22, .33))
    w.tube([(0, .20, 0, .16), (.02, .32, 0, .11), (-.02, .44, 0, .07), (.05, .52, 0, .012)], gore, 8, 2)
    for s in (-1, 1):  # Peppers for horns.
        w.tube([(s * .22, .16, .10, .075), (s * .36, .24, .12, .078), (s * .46, .38, .11, .055), (s * .45, .56, .08, .006)], "#e8281c", 8, 3)
        w.tube([(s * .17, .13, .09, .05), (s * .25, .18, .10, .085), (s * .28, .20, .10, .07)], GREEN, 7)
    return w


@design
def frank_n_furter():
    """Pearls, curls and a laboratory manner."""
    w = Wizard("#e0a890")
    w.eyes("#4a7a5a", lid="sleepy", lids="#4a5fc0", lash=True, look=(.15, 0))
    w.brows("#17110f", .045, .018, .16)
    w.mouth(19, 6, 6, teeth="top", n=6, lips="#c8142c")
    w.b.oval(154, w.my - 4, 2.4, 2.4, BLACK)
    w.squiggle(KETCHUP, .52, .10, 16, 4, 8)
    for row, (y, n) in enumerate(((.80, 4), (.725, 4))):
        for k in range(-n, n + 1): w.ball(w.wrap(.05)((k * .058, y + .005 * k * k, 0)), .030, WHITE, 6, 4, INK * .8)
    coat = "#231c2c"
    def sequins(r):
        r.blotches(3, 30, "#5a4a78", 2.2).blotches(5, 26, "#c8b8e8", 1.5)
        for y in range(12, 90, 16): r.line([(70, y), (94, y + 10)], 2.4, "#c8142c", smooth=1).line([(94, y), (70, y + 10)], 2.4, "#c8142c", smooth=1)
    w.bun(coat, marks=0, lip="#c8142c", paint=sequins)
    boa = w.atlas.region(96, 16, "#c8142c").creases(3, 22, 7, 2, "#6b0a18")
    w.rim(.95, boa, .085, 7, 18)
    w.on("hat")
    curls(w, "#1d161c", (0, .0, -.02), .125, 26, 3, (.32, .28, .30))
    for s in (-1, 1):
        for k in range(3): w.ball((s * (.35 + .02 * k), -.04 - .12 * k, -.02 - .05 * k), .105, "#1d161c", 7, 5)
    return w


@design
def raw_dog():
    """Straight out of the water: no bun, no hat, no shame. Drops fly off him instead."""
    def seat(a, y):  # Two small cheeks low on the back, with a dip between.
        side, up = (pi - abs(a)) - .50, (y - .36) / .15
        cheek = .27 * exp(-(side / .34) ** 2 - up * up)
        return 1 + cheek - .07 * exp(-((pi - abs(a)) / .16) ** 2 - up * up)
    pink = "#e58c7c"
    w = Wizard(pink, lumps=seat, marks=False, seg=26)
    shine, blush = lighter(pink, .45), "#d9665f"
    w.eyes("#4a7f9c", lid="sleepy", look=(.25, 0))
    w.brows("#a34a42", .02, .018, .15)
    w.mouth(20, 7, 7, teeth="top", n=6, skew=-2)
    for s in (-1, 1): w.b.oval(128 + s * 45, w.my - 9, 8, 4.5, blush)
    # The crease and the undersides. x = 0 and 256 meet at the middle of the back.
    top, low = w.py(.47), w.py(.24)
    for x, s in ((0, 1), (256, -1)):
        w.b.line([(x, top), (x, (top + low) / 2), (x, low)], 5, BLACK, taper=.3)
        w.b.line([(x, low), (x + s * 14, low + 5), (x + s * 30, low - 3)], 3.4, BLACK, taper=.2)
    for x, y0, y1 in ((92, .80, .52), (100, .66, .56), (166, .50, .30), (40, 1.18, .82), (212, 1.12, .78)):
        w.b.line([(x, w.py(y0)), (x + 2, w.py((y0 + y1) / 2)), (x, w.py(y1))], 5, shine, taper=.3)
    w.b.oval(128, w.py(.42), 2.4, 3.2, BLACK)
    # Beads still clinging on, and the twist in the end of the casing.
    for x, y, r in ((-.16, .70, .032), (.13, .60, .026), (.06, .78, .020), (-.09, .30, .028), (.17, .33, .022), (.20, 1.33, .026),
                    (-.34, .95, .030), (.36, .80, .032), (.62, .95, .028), (-.66, .78, .030), (.80, .66, .024)):
        w.ball(w.wrap(.004)((x, y, 0)), (r, r * 1.3, r * .8), "#a5e0f6", 6, 5, INK * .6)
    w.lathe([(.07, 1.485), (.035, 1.515), (.06, 1.55), (.045, 1.575)], "#c96a5e", 7, INK * .8)
    w.on("hat").ball((0, -.05, 0), .002, pink, 4, 2, 0)  # Nothing to see, but the slot is there for a hat to go on.
    w.wet = 16
    return w


if __name__ == "__main__":
    for slug in sys.argv[1:] or DESIGNS:
        DESIGNS[slug]().save(slug)
