#!/usr/bin/env python3
"""Render every spell, item, perk, prize and menu icon from 3D meshes. Standard library only.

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
from math import cos, hypot, pi, sin, tau
from multiprocessing import Pool
from pathlib import Path
import sys

from build_props import beef_coil, beef_fist, beef_leg, beefcake
from build_wizards import add, cross, sub, unit
from icon_kit import INK, Art, png, render
from solid_kit import ball, cone, cut, join, mesh, moved, rod, undo

ROOT = Path(__file__).resolve().parents[1] / "wiener-wizard-3d" / "ui" / "mobile"
TRACES = json.loads(Path(__file__).with_name("icon_traces.json").read_text())
ICONS = [n for n in TRACES if not n.startswith("badges/")]  # A few parts come from badges, which keep their drawings.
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


# --- Spells -----------------------------------------------------------------

def turned(point, at, turn):
    """Where moved() puts a point: the other way through undo()."""
    away = undo((0, 0, 0), turn)
    axes = [away(*[float(i == n) for n in range(3)]) for i in range(3)]
    return tuple(sum(axis[n] * point[n] for n in range(3)) + at[i] for i, axis in enumerate(axes))


@icon("spells/backsplash")
def backsplash():
    """Hits on you spit hot fat back: a skillet tipped until the grease slides over its lip."""
    at, turn = (-20, 40, 0), (38, 0, -30)
    place = lambda *p: turned(p, at, turn)
    steel, iron, wood = (112, 118, 136), (50, 52, 66), (190, 84, 40)
    grease, crisp = (255, 190, 34), (240, 140, 14)
    m = Art()

    def add(shape, low, high, paint, step=4.0, gloss=0.35):
        m.gloss = gloss
        m.solid(mesh(shape, low, high, step, paint if callable(paint) else lambda x, y, z: paint))

    back = undo(at, turn)
    pan = cut(cone(0, 92, 46, 118, 6), cone(10, 84, 60, 112, 5))
    def metal(x, y, z):
        x, y, z = back(x, y, z)
        return iron if hypot(x, z) < 109 and y > 6 and y < 43 else steel
    add(moved(pan, at, turn), (-190, -110, -150), (150, 190, 150), metal, 4.5, 0.2)
    grip = [place(-112, 38, 0), place(-150, 52, 0), place(-262, 74, 0)]
    add(rod([(*grip[0], 13), (*grip[1], 13)]), *around(grip[:2], 20), steel, 4, 0.2)
    add(rod([(*grip[1], 17), (*grip[2], 22)]), *around(grip[1:], 30), wood, 4)
    # The grease: a pool against the low side, one thick tongue over the lip, and what has already gone.
    lip = place(112, 50, 8)
    pool = moved(ball((38, 20, 6), (70, 17, 74)), at, turn)
    tongue = rod([(*place(50, 24, 6), 30), (*place(88, 40, 8), 30), (*lip, 29), (lip[0] + 24, lip[1] - 30, lip[2] + 8, 25), (lip[0] + 30, lip[1] - 84, lip[2] + 10, 19), (lip[0] + 30, lip[1] - 122, lip[2] + 10, 23)], 10)
    side = rod([(*place(70, 28, 50), 20), (*place(94, 50, 62), 18), (*(v + d for v, d in zip(place(94, 50, 62), (8, -34, 14))), 13), (*(v + d for v, d in zip(place(94, 50, 62), (10, -58, 16))), 16)], 8)
    far = rod([(*place(70, 28, -44), 19), (*place(98, 52, -52), 17), (*(v + d for v, d in zip(place(98, 52, -52), (22, -14, 0))), 12), (*(v + d for v, d in zip(place(98, 52, -52), (32, -44, 0))), 15)], 8)
    flow = join(pool, tongue, side, far, blend=20)
    add(flow, (-110, -190, -120), (190, 150, 170), grease, 4, 0.5)
    for x, y, size in ((lip[0] + 4, lip[1] - 178, 15), (lip[0] + 66, lip[1] - 150, 12), (lip[0] + 74, lip[1] - 52, 10)):
        add(rod([(x, y, 60, size), (x - 2, y + size * 2.1, 60, 2)], 4), (x - 20, y - 20, 40), (x + 20, y + 40, 80), grease, 3, 0.5)
    return m


def around(points, room): return [min(c) - room for c in zip(*points)], [max(c) + room for c in zip(*points)]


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


@icon("spells/frost_pierce")
def frost_pierce():
    """An icicle that has been used."""
    def tip(x, y): return BLOOD if y > 62 + 16 * sin(x / 13) else None
    drip = traced("spells/gristle_on_hit", (5,))
    return stage((traced("spells/frost_pierce", over=tip), 0, 0, 400), (drip, -88, 172, 66, 180), (drip, -40, 128, 44, 170))


@icon("spells/snowball")
def snowball():
    """Close the burst behind the cone."""
    rows = []
    for i in range(24):
        r = (232, 150, 206, 146)[i % 4]
        rows.append((r * sin(pi * i / 12), -r * cos(pi * i / 12)))
    cone = traced("spells/snowball", (2, 3))
    ice = traced("spells/snowball", (1,), tint=lambda c: tuple(min(255, v * 1.14) for v in c))
    # Keep the two as they were drawn, scoop over cone.
    cone.parts += [([(x, y, z + 90) for x, y, z in points], *rest) for points, *rest in ice.parts]
    return stage((shape((rows, (128, 206, 250), 0, 16)), 0, 0, 456), (cone, -14, 18, 340))


@icon("spells/acid_spray")
def acid_spray(): return traced("spells/acid_spray", tint=lambda c: (c[0] * 0.82, min(255, c[1] * 1.12), c[2] * 0.42))


@icon("spells/fryer")
def fryer(): return traced("spells/fryer", ink=(112, 60, 12))


@icon("spells/gristle_aura")
def gristle_aura():
    """Meat Sweats: sweat, not blood."""
    drops = traced("spells/gristle_aura", (1, 2, 3), tint=lambda c: SWEAT)
    return stage((traced("spells/gristle_aura", (0,)), 0, 20, 400), (drops, 150, -140, 130),
                 (traced("prizes/towel_off", (1, 2)), -160, -130, 120, 20))


@icon("spells/gristle_tank")
def gristle_tank():
    """Beefcake himself, from the model he walks on in the game. The joints match combat/fx/plates.gd."""
    m, view = Art(0.12), (12, -14, 0)
    legs = [(beef_leg, (-52, 88, 0), (-4, 0, -7)), (beef_leg, (52, 88, 0), (4, 0, 7))]
    for make, joint, turn in [(beefcake, (0, 0, 0), (0, 0, 0)), (beef_fist, (-117, 210, 0), (-10, 0, -14)), (beef_coil, (114, 207, 0), (-14, 0, 12)), *legs]:
        m.solid(smooth(make().mesh, lambda p: turned(turned(p, joint, turn), (0, 0, 0), view)), 0)
    return m


def smooth(mesh, place):
    """The triangles of a game model with rounded normals. Its ink is in the mesh, facing away."""
    spots, normals, out = [place(p) for p in mesh.pos], {}, []
    key = lambda n: (tuple(round(v) for v in mesh.pos[n]), mesh.color[n][:3])
    for i in range(0, len(mesh.index), 3):
        tri = mesh.index[i:i + 3]
        a, b, c = (spots[n] for n in tri)
        flat = cross(sub(b, a), sub(c, a))
        for n in tri: normals[key(n)] = add(normals.get(key(n), (0, 0, 0)), flat)
        out.append(tri)
    corner = lambda n, color: (spots[n], unit(normals[key(n)]) if any(normals[key(n)]) else (0, 0, 1), color)
    # Ink that faces the viewer hides nothing, as it is drawn behind the part it belongs to.
    paint = lambda color: (0, 0, 0) if max(color) < 40 else color
    return [[corner(n, paint(mesh.color[tri[0]][:3])) for n in tri] for tri in out]


@icon("spells/storm_pierce")
def storm_pierce():
    """It shared Shock Mustard's bottle. Its badge has an actual spear."""
    spear = traced("badges/storm_pierce_key", drop=(0, 2))
    spark = traced("spells/storm_strike", (1,))
    return stage((spear, 0, 0, 420), (spark, -92, -84, 160, -20), (spark, 104, 92, 150, 160), (spark, 26, -170, 84, 40))


# --- Items, perks and prizes ------------------------------------------------

@icon("items/grounding_rod")
def grounding_rod():
    """Static Cling: a sock stuck to the mustard."""
    def knit(x, y): return (232, 48, 60) if -96 < y < -66 or -40 < y < -10 else (60, 132, 226) if x < -52 and y > 46 or x > 52 and 50 < y else None
    sock = shape((curve([(-6, -70), (76, -70), (74, 10), (78, 66), (40, 112), (-50, 122), (-104, 108), (-108, 66), (-70, 42), (-16, 26), (-6, -20)]),
                  lambda p: knit(p[0], p[1]) or (250, 246, 236), 0, 34),
                 (curve([(-16, -112), (84, -112), (86, -68), (-16, -68)]), (232, 48, 60), 60, 20), gloss=0.1)
    spark = traced("spells/storm_strike", (1,))
    return stage((traced("items/grounding_rod", (0, 2)), -50, 0, 440), (sock, 62, 46, 250, 14), (spark, 150, -112, 104, 20), (spark, 22, -40, 104, 15), (spark, -44, 150, 92, 200))


@icon("characters/ticket")
def ticket(): return traced("perks/interest", (0,))


# --- Output -----------------------------------------------------------------

def path(name): return ROOT / ("" if name.startswith("characters/") else "icons") / f"{name}.png"


def side(name):
    if name == "characters/ticket": return 96
    if name == "ui/power-up-token": return 256
    return 192 if name.startswith("ui/home") else 128


def model(name):
    if name in STAGED: return STAGED[name]()
    return traced(name)


def build(name):
    size = side(name)
    return name, png(render(model(name), size, samples=3 if size > 128 else 4))


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("names", nargs="*", help="folders or icons, such as spells or items/focus")
    args.add_argument("--out", type=Path, help="write to another folder")
    args.add_argument("--check", action="store_true", help="compare with the files on disk and write nothing")
    args = args.parse_args()
    names = [n for n in ICONS if not args.names or n in args.names or n.split("/")[0] in args.names]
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
