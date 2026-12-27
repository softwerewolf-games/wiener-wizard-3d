#!/usr/bin/env python3
"""Render every spell, item, perk, prize, badge and menu icon from 3D meshes. Standard library only.

Most icons inflate the shapes that icon_trace.py read out of the original drawing. Where a drawing did
not say what the thing does, a function below stages a new picture, mostly out of parts of other
drawings so the set stays in one hand. icon_kit.py has the meshes and the renderer.

    python3 tools/build_icons.py                  every icon
    python3 tools/build_icons.py spells ui        some folders
    python3 tools/build_icons.py spells/ricochet  one icon
    python3 tools/build_icons.py --check          fail if a PNG no longer matches its mesh
"""

import argparse
import json
from math import cos, pi, sin, tau
from multiprocessing import Pool
from pathlib import Path
import sys

from icon_kit import INK, Art, png, render

ROOT = Path(__file__).resolve().parents[1] / "wiener-wizard-3d" / "ui" / "mobile"
TRACES = json.loads(Path(__file__).with_name("icon_traces.json").read_text())
STAGED = {}  # Icons with a function of their own.
STEEL, WHITE, BLOOD, SWEAT = (176, 180, 192), (252, 250, 244), (196, 14, 20), (70, 190, 246)


def icon(*names):
    def keep(make):
        for name in names: STAGED[name] = make
        return make
    return keep


# --- From drawing to mesh ---------------------------------------------------

def pairs(ring): return list(zip(ring[::2], ring[1::2]))


def box(ring): return min(p[0] for p in ring), max(p[0] for p in ring), min(p[1] for p in ring), max(p[1] for p in ring)


def holds(ring, edge, x, y):
    if not (edge[0] <= x <= edge[1] and edge[2] <= y <= edge[3]): return False
    inside = False
    for (ax, ay), (bx, by) in zip(ring, ring[1:] + ring[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax: inside = not inside
    return inside


def painter(shape, tint, ink, over, marked):
    """Colour a point from the marks drawn on its shape. The last one drawn wins."""
    base = tint(tuple(shape["color"]))
    rows = [(tint(tuple(m["color"])), m["rings"]) for m in shape["marks"] if marked(m["color"])]
    if ink: rows += [(ink, [r]) for r in shape["ink"]]
    rows = [(color, [(ring, box(ring)) for ring in map(pairs, rings) if len(ring) > 2]) for color, rings in reversed(rows)]

    def paint(p):
        color = over and over(p[0], p[1])
        if color: return color
        for color, rings in rows:
            if sum(holds(ring, edge, p[0], p[1]) for ring, edge in rings) % 2: return color
        return base
    return paint


def traced(name, pick=None, drop=(), tint=lambda c: c, ink=INK, over=None, marked=lambda c: True):
    """The mesh of a drawing, or of the shapes picked from it by number, largest first.

    tint recolours it, ink is the colour of lines inside a shape, over(x, y) can repaint a spot and
    marked(color) says which marks to keep.
    """
    shapes, m = TRACES[name], Art()
    borders = [(ring, box(ring)) for ring in (pairs(s["rings"][0]) for s in shapes)]
    for i, shape in enumerate(shapes):
        if i in drop or pick is not None and i not in pick: continue
        # A shape drawn inside another sits on top of it.
        x, y = borders[i][0][0]
        above = sum(shape["size"] < shapes[j]["size"] and holds(*borders[j], x, y) for j in range(len(shapes)) if j != i)
        # Metal and paper keep a crisp edge. Food is rounder.
        grey = max(shape["color"]) - min(shape["color"]) < 40
        m.gloss = 0.15 if grey else 0.3
        m.cushion(shape["rings"], 80 * above, 60, painter(shape, tint, ink, over, marked), 10, soft=16 if grey else 38)
    return m


def backing(name):
    """The round background of a badge as a true circle, whatever is drawn over it: outline, colour and highlight."""
    shapes = TRACES[name]
    edges = [box(pairs(s["rings"][0])) for s in shapes]
    whole = min(e[0] for e in edges), max(e[1] for e in edges), min(e[2] for e in edges), max(e[3] for e in edges)
    r = (whole[1] - whole[0] + whole[3] - whole[2]) / 4
    rim = next(i for i, e in enumerate(edges) if min(abs(e[k] - whole[k]) for k in range(4)) < 4)
    glint = [m for m in shapes[rim]["marks"] if box(pairs(m["rings"][0]))[3] < -60 and min(m["color"]) > min(shapes[rim]["color"])]
    m = Art()
    m.cushion([oval((whole[0] + whole[1]) / 2, (whole[2] + whole[3]) / 2, r, r, 96)], 0, 60,
              painter({**shapes[rim], "marks": glint}, lambda c: c, None, None, lambda c: True), 10, soft=38)
    return m


def badge(name, **options):
    """A drawing on a disc. The disc often comes out of the tracer in pieces, so put a whole one behind."""
    m, pieces = backing(name), traced(name, **options)
    if TRACES[name][0]["size"] > 60000:  # The disc is in one piece, with marks of its own.
        full = traced(name, (0,), **options).parts[-1]
        m.parts[-1] = (*m.parts[-1][:3], full[3], *m.parts[-1][4:])
        pieces = traced(name, drop=(0,), **options)
    m.parts += [([(x, y, z + 80) for x, y, z in points], *rest) for points, *rest in pieces.parts]
    return m


def stage(*rows):
    """Stack models from the back forward. Each row is a model, x, y, size, then roll and flip if needed."""
    m = Art()
    for i, (model, x, y, size, *rest) in enumerate(rows):
        m.put(model, (x, y, 700 * i), size, *rest)
    return m


def shape(*rows, gloss=0.3):
    """A new part from outlines in the units of the drawings: points, colour, height and softness."""
    m = Art(gloss)
    for points, paint, z, soft in rows: m.cushion([points], z, 60, paint, 10, soft=soft)
    return m


def curve(points, steps=6):
    """Round off a closed outline."""
    out, count = [], len(points)
    for i in range(count):
        a, b, c, d = points[i - 1], points[i], points[(i + 1) % count], points[(i + 2) % count]
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t ** 3)
                             for p, q, r, s in zip(a, b, c, d)))
    return out


def oval(x, y, wide, high, count=48): return [(x + wide * cos(tau * i / count), y + high * sin(tau * i / count)) for i in range(count)]


def tone(low, high):
    """Recolour by brightness, from low to high."""
    def tint(c):
        k = min(1, (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]) / 190)
        return tuple(a + (b - a) * k for a, b in zip(low, high))
    return tint


# --- Spells -----------------------------------------------------------------

@icon("spells/backsplash")
def backsplash():
    """Hits on you spit hot fat back: a dented skillet instead of a knight's shield."""
    iron, dark = (92, 98, 116), (52, 54, 68)
    pan = shape((curve([(-62, 82), (-30, 112), (-128, 216), (-158, 236), (-186, 226), (-190, 200), (-168, 172)]), (178, 92, 44), 0, 20),
                (oval(20, 0, 146, 146), iron, 40, 16),
                (oval(20, 0, 112, 112), dark, 90, 10))
    dent = shape(([(0, -40), (9, -9), (40, 0), (9, 9), (0, 40), (-9, 9), (-40, 0), (-9, -9)], WHITE, 0, 10))
    fat = traced("spells/sticky_control", tint=tone((226, 104, 0), (255, 206, 60)), drop=(1, 6))
    return stage((pan, -46, 50, 392), (fat, 74, -70, 300, 20), (dent, -106, 66, 60, 15))


@icon("spells/flame_bomb")
def flame_bomb():
    """The torn sack read as a potato. Its badge already had the better idea, a chili with a fuse."""
    return traced("badges/flame_bomb_key", (1, 3, 4, 5))


@icon("spells/frost_control")
def frost_control():
    """Flash Freeze holds everyone still, so show someone it caught."""
    cube = traced("items/permafrost", ink=None, marked=lambda c: c[2] > c[0] + 20)
    return stage((cube, 0, 0, 420), (traced("badges/survivor", (1,), tint=lambda c: (c[0] * 0.86, c[1] * 0.97, min(255, c[2] * 1.1))), 0, 6, 236, -8),
                 (traced("spells/frost_on_hit", (1, 2, 3, 4, 5, 6)), 0, 6, 470))


@icon("spells/frost_on_hit")
def frost_on_hit():
    """Blood Burst's sausage, frozen solid before it went off."""
    link = traced("spells/gristle_on_hit", (1, 2, 3, 4, 8, 9, 15, 16), tint=tone((44, 120, 206), (255, 255, 255)))
    return stage((traced("spells/frost_on_hit"), 0, 0, 440, 20), (link, 0, 0, 420))


@icon("spells/frost_pierce")
def frost_pierce():
    """An icicle that has been used."""
    def tip(x, y): return BLOOD if y > 62 + 16 * sin(x / 13) else None
    drip = traced("spells/gristle_on_hit", (5,))
    return stage((traced("spells/frost_pierce", over=tip), 0, 0, 400), (drip, -88, 172, 66, 180), (drip, -40, 128, 44, 170))


@icon("spells/snowball")
def snowball():
    """Close the burst behind the cone, and pour syrup on it."""
    rows = []
    for i in range(24):
        r = (232, 150, 206, 146)[i % 4]
        rows.append((r * sin(pi * i / 12), -r * cos(pi * i / 12)))
    def syrup(x, y): return (236, 34, 58) if y < 6 + 0.3 * x + 12 * sin(x / 10) else None
    cone = traced("spells/snowball", (2, 3), tint=lambda c: (244, 190, 112) if min(c) > 150 else c)
    ice = traced("spells/snowball", (1,), tint=lambda c: tuple(min(255, v * 1.14) for v in c), over=syrup)
    # Keep the two as they were drawn, scoop over cone.
    cone.parts += [([(x, y, z + 90) for x, y, z in points], *rest) for points, *rest in ice.parts]
    return stage((shape((rows, (128, 206, 250), 0, 16)), 0, 0, 456), (cone, -14, 18, 340))


@icon("spells/acid_spray")
def acid_spray(): return traced("spells/acid_spray", tint=lambda c: (c[0] * 0.82, min(255, c[1] * 1.12), c[2] * 0.42))


@icon("spells/fryer")
def fryer(): return traced("spells/fryer", ink=(112, 60, 12))


@icon("spells/gristle_aura")
def gristle_aura():
    """Meat Sweats: sweat, not blood, and the steak is not enjoying it."""
    eyes = traced("spells/frost_ranged", (1, 2))
    drops = traced("spells/gristle_aura", (1, 2, 3), tint=lambda c: SWEAT)
    return stage((traced("spells/gristle_aura", (0,)), 0, 20, 400), (eyes, -30, -20, 128), (drops, 150, -140, 130),
                 (traced("prizes/towel_off", (1, 2)), -160, -130, 120, 20))


@icon("spells/gristle_tank")
def gristle_tank():
    """Beefcake, literally: the T-bone from All Beef with somebody's arms."""
    arm = traced("badges/gristle_tank_key", (1, 3))
    def glare(x, y):
        """Pupils looking ahead, under one heavy pair of brows."""
        near = abs(x)
        return INK if y < -34 + 0.55 * (46 - near) or (near - 38) ** 2 + (y - 14) ** 2 < 170 else WHITE
    face = shape((oval(-46, 0, 40, 44), lambda p: glare(p[0], p[1]), 0, 24), (oval(46, 0, 40, 44), lambda p: glare(p[0], p[1]), 0, 24),
                 ([(-52, 66), (52, 66), (46, 104), (-46, 104)], lambda p: INK if abs((p[0] + 78) % 26 - 13) < 3 or abs(p[1] - 85) < 3 else WHITE, 0, 12))
    return stage((arm, 146, -62, 262), (arm, -146, -62, 262, 0, True), (traced("items/vitality"), 0, 50, 330), (face, -4, 50, 170))


@icon("spells/storm_pierce")
def storm_pierce():
    """It shared Shock Mustard's bottle. Its badge has an actual spear."""
    spear = traced("badges/storm_pierce_key", drop=(0, key_of("badges/storm_pierce_key")))
    spark = traced("spells/storm_strike", (1,))
    return stage((spear, 0, 0, 420), (spark, -92, -84, 160, -20), (spark, 104, 92, 150, 160), (spark, 26, -170, 84, 40))


# --- Items, perks and prizes ------------------------------------------------

@icon("items/grounding_rod")
def grounding_rod():
    """Static Cling: the one sock that never comes off."""
    def knit(x, y): return (232, 48, 60) if -96 < y < -66 or -40 < y < -10 else (60, 132, 226) if x < -52 and y > 46 or x > 52 and 50 < y else None
    sock = shape((curve([(-6, -70), (76, -70), (74, 10), (78, 66), (40, 112), (-50, 122), (-104, 108), (-108, 66), (-70, 42), (-16, 26), (-6, -20)]),
                  lambda p: knit(p[0], p[1]) or (250, 246, 236), 0, 34),
                 (curve([(-16, -112), (84, -112), (86, -68), (-16, -68)]), (232, 48, 60), 60, 20), gloss=0.1)
    spark = traced("spells/storm_strike", (1,))
    return stage((traced("perks/dodge", (0,)), 0, 0, 430), (sock, 10, 22, 262, 12), (spark, -140, -92, 118, -30), (spark, 176, 104, 110, 150),
                 (spark, -10, -176, 100, 30))


@icon("items/iron_skin")
def iron_skin():
    """Stale Bun: hard enough to keep a tooth."""
    tooth = shape((curve([(-34, -52), (0, -40), (34, -52), (46, -14), (36, 24), (24, 66), (10, 60), (0, 26), (-10, 60), (-24, 66), (-36, 24), (-46, -14)]),
                   lambda p: (214, 30, 40) if p[1] > 34 + 5 * sin(p[0] / 4) else WHITE, 0, 24))
    drip = traced("spells/gristle_on_hit", (5,))
    return stage((traced("items/iron_skin"), 0, 0, 440), (tooth, 62, -34, 128, -150), (drip, 116, 58, 62, 180), (drip, 78, 92, 42, 185))


@icon("items/kindling")
def kindling():
    """Lighter Fluid, lit."""
    return stage((traced("items/kindling", drop=(6,)), 0, 0, 440), (traced("badges/pyromancer", (1,)), 172, -58, 170))


# --- Badges -----------------------------------------------------------------

def key_of(name):
    """Which shape is the key: the golden one in the bottom right corner."""
    for i, s in enumerate(TRACES[name]):
        x0, x1, y0, y1 = box(pairs(s["rings"][0]))
        if i and s["color"][0] > 200 and s["color"][2] < 60 and x0 > -20 and y0 > 0 and x1 > 120: return i


def medal(name, subject):
    """A new subject on the disc of a badge, with its key if it has one."""
    key = key_of(name) if name.endswith("_key") else None
    m = backing(name)
    low = min(p[2] for part in subject.parts for p in part[0])
    for points, *_ in subject.parts:
        for i, (x, y, z) in enumerate(points): points[i] = (x, y, (z - low) * 0.2 + 60)
    m.parts += subject.parts
    if key: m.put(traced(name, (key,)), middle(name, key), span(name, key))
    return m


def middle(name, i):
    x0, x1, y0, y1 = box(pairs(TRACES[name][i]["rings"][0]))
    return (x0 + x1) / 2, (y0 + y1) / 2, 2000


def span(name, i):
    x0, x1, y0, y1 = box(pairs(TRACES[name][i]["rings"][0]))
    return max(x1 - x0, y1 - y0)


def same_as(spell, size=300):
    """A spell whose icon was restaged keeps the same picture on its key."""
    name = f"badges/{spell}_key"
    STAGED[name] = lambda: medal(name, stage(((STAGED.get("spells/" + spell) or (lambda: traced("spells/" + spell)))(), -14, -14, size)))


for _spell in ("frost_control", "frost_on_hit", "gristle_aura"): same_as(_spell)
same_as("gristle_tank", 350)
same_as("kinetic_pierce", 250)


@icon("badges/first_blood")
def first_blood():
    """Amuse-Bouche, your first kill: speared, and dripping."""
    drip = traced("spells/gristle_on_hit", (5,))
    return medal("badges/first_blood", stage((traced("badges/first_blood", drop=(0,)), -8, 18, 340), (traced("perks/crit_chance", (1,)), 66, -76, 236),
                                             (drip, 40, 118, 60, 180), (drip, 92, 92, 42, 170)))


@icon("badges/boss_killer")
def boss_killer():
    """Whopper, for a dead boss: the crowned dog, with the cleaver left in."""
    drip = traced("spells/gristle_on_hit", (5,))
    return medal("badges/boss_killer", stage((traced("badges/boss_killer", drop=(0,)), -14, 0, 320), (traced("spells/cleave"), 84, -34, 230, 100),
                                             (drip, 44, 96, 58, 180), (drip, 10, 92, 40, 185)))


@icon("badges/wave_ten")
def wave_ten():
    """Half-Smoke. The old 10 counted waves, and it now takes four and a half minutes."""
    half = traced("spells/gristle_on_hit", (1, 2, 3, 4, 8, 9, 15, 16), tint=tone((70, 10, 0), (255, 150, 70)))
    smoke = traced("prizes/warm_bun", (3, 4, 5), tint=lambda c: (214, 216, 228))
    return medal("badges/wave_ten", stage((smoke, 0, -96, 170), (half, 0, 44, 380)))


@icon("badges/survivor")
def survivor():
    """Uneaten, for beating The Cook: what is left of The Cook."""
    hat = shape((curve([(-86, 40), (-128, 6), (-122, -54), (-70, -74), (-30, -112), (36, -110), (72, -74), (124, -52), (128, 8), (86, 40)]), WHITE, 0, 40),
                ([(-88, 22), (88, 22), (84, 82), (-84, 82)], (232, 232, 238), 60, 18), gloss=0.1)
    return medal("badges/survivor", stage((traced("badges/survivor", (1,)), 0, 52, 262), (hat, 14, -112, 236, 8)))


@icon("badges/pyromancer")
def pyromancer():
    """Flame Broiled needs something to broil."""
    return medal("badges/pyromancer", stage((traced("badges/pyromancer", (1,)), 0, -20, 370), (traced("perks/dodge", (0,)), 0, 84, 280, 12)))


@icon("badges/stormcaller")
def stormcaller():
    """Shock Value: the bolt, and who it hit."""
    dog = traced("perks/dodge", (0,), tint=tone((60, 20, 16), (214, 92, 50)))
    spark = traced("spells/storm_strike", (1,))
    return medal("badges/stormcaller", stage((dog, 0, 28, 370), (traced("badges/stormcaller", (1,)), 6, -6, 330), (spark, -128, -84, 86, -20), (spark, 146, 80, 86, 160)))


@icon("badges/alchemist")
def alchemist():
    """Health Code Violation: a sandwich, not a chemistry set."""
    return medal("badges/alchemist", stage((traced("perks/virulence", (0, 1)), 6, -96, 200), (traced("items/virulence", drop=(2, 3, 6)), 0, 74, 264)))


@icon("badges/butcher")
def butcher():
    """The Butcher soaks the ground in blood, so the cleavers should look busy."""
    knife = traced("badges/gristle_sweep_key", (1, 3, 4, 5, 6))
    return medal("badges/butcher", stage((knife, 36, 6, 320, -8), (knife, -36, 6, 320, 8, True)))


@icon("badges/meat")
def meat():
    """Match the colour of the Blood Sausage it is for."""
    return badge("badges/meat", tint=lambda c: (min(255, c[0] * 1.6), c[1] * 0.55, c[2] * 0.75) if max(c) < 170 else c)


@icon("badges/the_deep_end")
def the_deep_end():
    """Somebody is in the deep end."""
    hand = traced("prizes/regulars", (7,))
    return medal("badges/the_deep_end", stage((traced("badges/the_deep_end", (0, 1)), 0, 0, 440), (traced("perks/dodge", (0,)), 104, 66, 170, -38),
                                              (hand, 34, 10, 76, -50), (hand, 164, -6, 76)))


@icon("characters/ticket")
def ticket(): return traced("perks/interest", (0,))


# --- Output -----------------------------------------------------------------

def path(name): return ROOT / ("" if name.startswith("characters/") else "icons") / f"{name}.png"


def side(name):
    if name.startswith("badges/"): return 224
    if name == "characters/ticket": return 96
    if name == "ui/power-up-token": return 256
    return 192 if name.startswith("ui/home") else 128


def model(name):
    if name in STAGED: return STAGED[name]()
    return (badge if name.startswith("badges/") else traced)(name)


def build(name):
    size = side(name)
    return name, png(render(model(name), size, samples=3 if size > 128 else 4))


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("names", nargs="*", help="folders or icons, such as spells or items/focus")
    args.add_argument("--out", type=Path, help="write to another folder")
    args.add_argument("--check", action="store_true", help="compare with the files on disk and write nothing")
    args = args.parse_args()
    names = [n for n in TRACES if not args.names or n in args.names or n.split("/")[0] in args.names]
    if not names: sys.exit("No icon matches " + " ".join(args.names))
    stale = []
    with Pool() as pool:
        for name, data in pool.imap_unordered(build, names):
            at = args.out / f"{name}.png" if args.out else path(name)
            if args.check:
                if not at.is_file() or at.read_bytes() != data: stale.append(name)
                continue
            at.parent.mkdir(parents=True, exist_ok=True)
            at.write_bytes(data)
    if stale: sys.exit("Out of date, run tools/build_icons.py: " + " ".join(sorted(stale)))
    print(f"{'Checked' if args.check else 'Rendered'} {len(names)} icons")


if __name__ == "__main__":
    main()
