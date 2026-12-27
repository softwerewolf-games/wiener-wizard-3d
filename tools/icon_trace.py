#!/usr/bin/env python3
"""Read the shapes out of a folder of drawn icons for build_icons.py. Standard library only.

    python3 tools/icon_trace.py <folder of PNGs> [name ...]

Every patch of colour closed in by an ink line becomes one shape: its outline, any see-through holes,
its main colour and the marks painted on it. They go to icon_traces.json, in a 480 unit square with
the middle at 0,0 and y down. Rerun it only when a drawing changes. The game never reads any of this.

The meshes replaced the drawings in wiener-wizard-3d/ui/mobile. Git still has them, at commit 8254feb.
The folder keeps their layout: spells/, items/, perks/, prizes/, badges/, ui/ and characters/ticket.png.
Badges went back to their drawings. Only the three with parts used elsewhere are kept here.
"""

import json
from math import hypot
from multiprocessing import Pool
from pathlib import Path
import struct
import sys
import zlib

OUT = Path(__file__).with_name("icon_traces.json")
SIZE = 480  # Working pixels, one for each unit.
# Lines missing from a drawing, in working pixels from its top left.
CUTS = {"perks/fire_resistance": [[(268, 165), (225, 250), (290, 285)]]}


def load(path):
    """Decode an 8 bit RGBA PNG into (r, g, b, a) rows."""
    data, at, body = path.read_bytes(), 8, b""
    while at < len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        if kind == b"IHDR": wide, high, depth, color = struct.unpack(">IIBB", data[at + 8:at + 18])
        if kind == b"IDAT": body += data[at + 8:at + 8 + size]
        at += size + 12
    if (depth, color) != (8, 6): raise ValueError(f"{path} is not 8 bit RGBA")
    raw, last, rows = zlib.decompress(body), bytearray(wide * 4), []
    for y in range(high):
        start = y * (wide * 4 + 1)
        kind, row = raw[start], bytearray(raw[start + 1:start + 1 + wide * 4])
        for i in range(wide * 4):
            a, b, c = row[i - 4] if i > 3 else 0, last[i], last[i - 4] if i > 3 else 0
            if kind == 1: row[i] = (row[i] + a) & 255
            elif kind == 2: row[i] = (row[i] + b) & 255
            elif kind == 3: row[i] = (row[i] + (a + b) // 2) & 255
            elif kind == 4:
                p = a + b - c
                row[i] = (row[i] + min((abs(p - a), 0, a), (abs(p - b), 1, b), (abs(p - c), 2, c))[2]) & 255
        rows.append(row)
        last = row
    return wide, rows


def enlarge(wide, rows):
    """Scale to SIZE with a smooth filter, colours weighted by their cover."""
    out, k = [], wide / SIZE
    ease = lambda t: t * t * (3 - 2 * t)
    for y in range(SIZE):
        v = min(wide - 1.001, max(0, (y + 0.5) * k - 0.5))
        j, fy = int(v), ease(v - int(v))
        top, low = rows[j], rows[j + 1]
        for x in range(SIZE):
            u = min(wide - 1.001, max(0, (x + 0.5) * k - 0.5))
            i, fx = int(u), ease(u - int(u))
            total = [0, 0, 0, 0]
            for row, wy in ((top, 1 - fy), (low, fy)):
                for n, wx in ((i, 1 - fx), (i + 1, fx)):
                    w, p = wy * wx, n * 4
                    a = row[p + 3] * w
                    total[0] += row[p] * a
                    total[1] += row[p + 1] * a
                    total[2] += row[p + 2] * a
                    total[3] += a
            a = total[3]
            out.append((total[0] / a, total[1] / a, total[2] / a, a) if a > 1 else (0, 0, 0, 0))
    return out


def patches(member):
    """Connected pixels, largest first."""
    seen, out = bytearray(SIZE * SIZE), []
    for start in range(SIZE * SIZE):
        if seen[start] or not member[start]: continue
        seen[start], patch, stack = 1, [], [start]
        while stack:
            at = stack.pop()
            patch.append(at)
            x = at % SIZE
            for n in ((at - 1) if x else -1, (at + 1) if x < SIZE - 1 else -1, at - SIZE, at + SIZE):
                if 0 <= n < SIZE * SIZE and not seen[n] and member[n]:
                    seen[n] = 1
                    stack.append(n)
        out.append(patch)
    return sorted(out, key=len, reverse=True)


def outlines(patch, soften=2):
    """Smooth closed borders of a set of pixels. Outer borders run one way round and holes the other."""
    xs, ys = [p % SIZE for p in patch], [p // SIZE for p in patch]
    x0, y0, w, h = min(xs) - 3, min(ys) - 3, max(xs) - min(xs) + 7, max(ys) - min(ys) + 7
    field = [0.0] * (w * h)
    for x, y in zip(xs, ys): field[(y - y0) * w + x - x0] = 1.0
    for _ in range(soften):
        for step in (1, w):
            field = [field[i] if i < step or i >= w * h - step else (field[i - step] + 2 * field[i] + field[i + step]) / 4 for i in range(w * h)]
    links = {}
    for y in range(h - 1):
        for x in range(w - 1):
            i = y * w + x
            a, b, c, d = field[i], field[i + 1], field[i + w + 1], field[i + w]
            case = (a > 0.5) | (b > 0.5) << 1 | (c > 0.5) << 2 | (d > 0.5) << 3
            if case in (0, 15): continue
            cut = lambda p, q: (0.5 - p) / (q - p)
            top, right = ("h", x, y, x + cut(a, b) if (a > 0.5) != (b > 0.5) else 0, y), ("v", x + 1, y, x + 1, y + cut(b, c) if (b > 0.5) != (c > 0.5) else 0)
            low, left = ("h", x, y + 1, x + cut(d, c) if (d > 0.5) != (c > 0.5) else 0, y + 1), ("v", x, y, x, y + cut(a, d) if (a > 0.5) != (d > 0.5) else 0)
            for p, q in {1: [(left, top)], 2: [(top, right)], 3: [(left, right)], 4: [(right, low)], 5: [(left, top), (right, low)], 6: [(top, low)],
                         7: [(left, low)], 8: [(low, left)], 9: [(low, top)], 10: [(top, right), (low, left)], 11: [(low, right)], 12: [(right, left)],
                         13: [(right, top)], 14: [(top, left)]}[case]:
                links[p[:3]] = (q[:3], p[3], p[4])
    rings = []
    while links:
        start = at = next(iter(links))
        ring = []
        while at in links:
            at, x, y = links.pop(at)
            ring.append((x + x0 + 0.5 - SIZE / 2, y + y0 + 0.5 - SIZE / 2))
        if len(ring) > 8: rings.append(simplify(ring))
    return [r for r in rings if len(r) > 2]


def simplify(ring, off=1.0):
    """Douglas-Peucker on a closed ring."""
    far = max(range(len(ring)), key=lambda i: hypot(ring[i][0] - ring[0][0], ring[i][1] - ring[0][1]))
    def walk(points):
        (ax, ay), (bx, by) = points[0], points[-1]
        size = hypot(bx - ax, by - ay) or 1
        best, k = 0, 0
        for i, (x, y) in enumerate(points[1:-1], 1):
            d = abs((bx - ax) * (y - ay) - (by - ay) * (x - ax)) / size
            if d > best: best, k = d, i
        return walk(points[:k + 1])[:-1] + walk(points[k:]) if best > off else [points[0], points[-1]]
    return walk(ring[:far + 1])[:-1] + walk(ring[far:] + ring[:1])[:-1]


def area(ring):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1])) / 2


def within(point, ring):
    x, y = point
    return sum((a[1] > y) != (b[1] > y) and x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0] for a, b in zip(ring, ring[1:] + ring[:1])) % 2 == 1


def light(c): return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def tones(patch, pixels):
    """Split a patch into a main colour and up to three others."""
    count = lambda rows: tuple(sum(c) / len(rows) for c in zip(*rows))
    sample = [pixels[p][:3] for p in patch[::max(1, len(patch) // 1500)]]
    middles = [count(sample)]
    apart = lambda a, b: sum((p - q) ** 2 for p, q in zip(a, b))
    while len(middles) < 4:
        far = max(sample, key=lambda c: min(apart(c, m) for m in middles))
        middles.append(far)
        for _ in range(8):
            groups = [[] for _ in middles]
            for c in sample: groups[min(range(len(middles)), key=lambda i: apart(c, middles[i]))].append(c)
            middles = [count(g) for g in groups if g]
    groups = [[] for _ in middles]
    for p in patch: groups[min(range(len(middles)), key=lambda i: apart(pixels[p], middles[i]))].append(p)
    order = sorted(range(len(middles)), key=lambda i: -len(groups[i]))
    return [(middles[i], groups[i]) for i in order if groups[i]]


def brightest(field, reach):
    """The largest value within reach, taken along rows and then columns."""
    for step in (1, SIZE):
        spans = [range(k * (SIZE if step == 1 else 1), k * (SIZE if step == 1 else 1) + step * SIZE, step) for k in range(SIZE)]
        out = field[:]
        for span in spans:
            row = [field[i] for i in span]
            for n, i in enumerate(span): out[i] = max(row[max(0, n - reach):n + reach + 1])
        field = out
    return field


def paint_not_line(ink, tone):
    """Dark brown and charcoal parts of the picture, as opposed to the black lines round them."""
    faint = [1 if i and t > 25 else 0 for i, t in zip(ink, tone)]
    core = [1 - v for v in brightest([1 - v for v in faint], 4)]
    return [a and b for a, b in zip(brightest(core, 5), faint)]


def cut(ink, line, wide=5):
    """Draw a missing line in, for two things that touch without one."""
    for (ax, ay), (bx, by) in zip(line, line[1:]):
        steps = int(hypot(bx - ax, by - ay)) + 1
        for i in range(steps + 1):
            cx, cy = ax + (bx - ax) * i / steps, ay + (by - ay) * i / steps
            for y in range(int(cy) - wide, int(cy) + wide + 1):
                for x in range(int(cx) - wide, int(cx) + wide + 1):
                    if hypot(x - cx, y - cy) <= wide and 0 <= x < SIZE and 0 <= y < SIZE: ink[y * SIZE + x] = True


def only_shade(color, base):
    """A mark that is just a darker tone of what it sits on. The renderer lights the shape itself."""
    a, b = max(1, light(color)), max(1, light(base))
    return 0.62 < a / b < 1 and sum(abs(p / a - q / b) for p, q in zip(color, base)) < 0.35


def flat(rings): return [[round(v) for p in ring for v in p] for ring in rings]


def trace(job):
    name, path = job
    pixels = enlarge(*load(path))
    solid = [p[3] > 127 for p in pixels]
    tone = [light(p) if s else 0 for s, p in zip(solid, pixels)]
    near = brightest(tone, 11)
    # Thin lines blend with what they cross, so also take anything grey and far darker than its surroundings.
    ink = [s and ((t < 58 and max(p[:3]) < 105) or (t < 0.52 * n and max(p[:3]) - min(p[:3]) < 75 and t < 105))
           for s, p, t, n in zip(solid, pixels, tone, near)]
    dark = paint_not_line(ink, tone)
    ink = [i and not d for i, d in zip(ink, dark)]
    for line in CUTS.get(name, ()): cut(ink, line)
    shapes = []
    clear = set()
    for patch in patches([not s for s in solid]): clear.update(patch)
    for patch in patches([s and not i for s, i in zip(solid, ink)]):
        if len(patch) < 45: continue
        rings = outlines(patch)
        if not rings: continue
        # Smoothing can part a shape at a thin neck, so take every outer border, not only the longest.
        way = area(max(rings, key=lambda r: abs(area(r)))) > 0
        outers = [r for r in rings if (area(r) > 0) == way and abs(area(r)) > 45]
        parts = tones(patch, pixels)
        marks = []
        for color, group in parts[1:]:
            if only_shade(color, parts[0][0]): continue
            for bit in patches_of(group):
                if len(bit) < 110: continue
                marks.append({"color": [round(v) for v in color], "rings": flat(outlines(bit, 2))})
        for outer in outers:
            holes, dark = [], []
            for ring in rings:
                if (area(ring) > 0) == way or abs(area(ring)) < 40 or not within(ring[0], outer): continue
                x, y = (sum(c) / len(ring) for c in zip(*ring))
                spot = int(y + SIZE / 2) * SIZE + int(x + SIZE / 2)
                (holes if spot in clear else dark).append(ring)
            kept = [m for m in marks if within(m["rings"][0][:2], outer)] if len(outers) > 1 else marks
            shapes.append({"size": round(abs(area(outer))), "color": [round(v) for v in parts[0][0]], "rings": flat([outer] + holes), "ink": flat(dark), "marks": kept})
    shapes.sort(key=lambda s: -s["size"])
    return name, shapes


def patches_of(group):
    member = bytearray(SIZE * SIZE)
    for p in group: member[p] = 1
    return patches(member)


def main():
    folder, wanted = Path(sys.argv[1]), sys.argv[2:]
    jobs = [(str(p.relative_to(folder).with_suffix("")), p) for p in sorted(folder.rglob("*.png"))]
    jobs = [j for j in jobs if not wanted or j[0] in wanted]
    found = json.loads(OUT.read_text()) if OUT.is_file() else {}
    with Pool() as pool: found.update(pool.map(trace, jobs, 1))
    lines = ",\n".join(f"{json.dumps(k)}:{json.dumps(v, separators=(',', ':'))}" for k, v in sorted(found.items()))
    OUT.write_text("{\n" + lines + "\n}\n")
    print(f"Traced {len(jobs)} drawings, {OUT.stat().st_size // 1024} KiB")


if __name__ == "__main__":
    main()
