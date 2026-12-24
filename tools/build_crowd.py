#!/usr/bin/env python3
"""Build the fairground regulars and both bosses. Standard library only.

Writes wiener-wizard-3d/combat/crowd/enemy_<name>.glb in the style of the supplied
enemies: flat colours, a face drawn in hard pixels on a 256 px atlas and fewer than
1000 triangles. Metres, +Y up, facing +Z, feet on the ground. The model's own right
hand is at -X, which is the left of the drawing. Edit, rerun and check the result
with tests/crowd_preview.gd.
"""

import json
from math import copysign, cos, hypot, pi, radians, sin
import struct
import zlib

from build_wizards import DOGS, Writer, add, cross, mul, sub, unit

OUT = DOGS.parents[1] / "combat" / "crowd"
BLACK, CREAM, PINK, WINE = (0, 0, 0), (248, 240, 224), (200, 100, 144), (112, 38, 72)
SKIN, TAN = (216, 183, 143), (198, 124, 72)
# Atlas regions: x, y, size.
FACE, FRONT, BACK, EYES, BADGE = (0, 0, 128), (0, 128, 128), (128, 0, 128), (128, 128, 64), (192, 128, 64)


class Paint:
    """A 256 px atlas. Drawing is in pixels of the current region, y down."""

    def __init__(self):
        self.pixels = [BLACK] * 65536
        self.swatches = {}
        self.region = FACE

    def on(self, region, color):
        self.region = region
        self.poly([(0, 0), (region[2], 0), (region[2], region[2]), (0, region[2])], color)
        return self

    def fill(self, inside, color):
        left, top, size = self.region
        for y in range(size):
            for x in range(size):
                if inside(x + 0.5, y + 0.5): self.pixels[(top + y) * 256 + left + x] = color

    def oval(self, x, y, rx, ry, color, line=0):
        if line: self.oval(x, y, rx + line, ry + line, BLACK)
        self.fill(lambda a, b: ((a - x) / rx) ** 2 + ((b - y) / ry) ** 2 <= 1, color)

    def poly(self, points, color):
        def inside(x, y):
            hit = False
            for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
                if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay): hit = not hit
            return hit
        self.fill(inside, color)

    def line(self, points, width=3, color=BLACK):
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            size = dx * dx + dy * dy or 1

            def near(x, y):
                t = min(1, max(0, ((x - ax) * dx + (y - ay) * dy) / size))
                return hypot(x - ax - t * dx, y - ay - t * dy) <= width / 2
            self.fill(near, color)

    def mouth(self, points, line=3):
        self.poly(points, BLACK)
        self.line(points + points[:1], line)

    def swatch(self, color):
        """The UV of a flat texel."""
        n = self.swatches.setdefault(color, len(self.swatches))
        assert n < 32
        x, y = 128 + n % 8 * 16, 192 + n // 8 * 16
        for row in range(y, y + 16): self.pixels[row * 256 + x:row * 256 + x + 16] = [color] * 16
        return (x + 8) / 256, (y + 8) / 256

    def png(self):
        colors = sorted(set(self.pixels))
        lookup = {c: i for i, c in enumerate(colors)}
        rows = b"".join(b"\0" + bytes(lookup[c] for c in self.pixels[y * 256:y * 256 + 256]) for y in range(256))
        chunk = lambda kind, data: (struct.pack(">I", len(data)) + kind + data
                                    + struct.pack(">I", zlib.crc32(kind + data)))
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 256, 256, 8, 3, 0, 0, 0))
                + chunk(b"PLTE", b"".join(map(bytes, colors))) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def window(region, x0, x1, y0, y1):
    """Project a region straight along Z over a rectangle in model space. Swap x0 and x1 for the back."""
    left, top, size = region

    def project(p):
        u = min(0.996, max(0.004, (p[0] - x0) / (x1 - x0)))
        v = min(0.996, max(0.004, (y1 - p[1]) / (y1 - y0)))
        return (left + u * size) / 256, (top + v * size) / 256
    return project


class Model:
    def __init__(self):
        self.paint = Paint()
        self.rows, self.lookup, self.index = [], {}, []
        self.turns = []

    def turn(self, pivot, x=0, y=0, z=0, shift=(0, 0, 0), grow=1):
        """Rotate and scale every following part about a pivot until the turn is popped from the list."""
        self.turns.append((pivot, radians(x), radians(y), radians(z), shift, grow))

    def _place(self, p):
        for pivot, ax, ay, az, shift, grow in reversed(self.turns):
            x, y, z = mul(sub(p, pivot), grow)
            x, y = x * cos(az) - y * sin(az), x * sin(az) + y * cos(az)
            x, z = x * cos(ay) + z * sin(ay), z * cos(ay) - x * sin(ay)
            y, z = y * cos(ax) - z * sin(ax), y * sin(ax) + z * cos(ax)
            p = add(add((x, y, z), pivot), shift)
        return p

    def part(self, points, faces, uv, tone=None, hidden=()):
        """Add a closed shape, less its hidden faces. uv(face number, its points) gives a function from a point to a UV."""
        volume = sum(sum(p * q for p, q in zip(points[a], cross(points[b], points[c]))) for a, b, c in faces)
        for n, face in enumerate(faces):
            if n in hidden: continue
            corners = [points[i] for i in face]
            if len({tuple(round(v, 5) for v in p) for p in corners}) < 3: continue
            project = uv(n, corners)
            made = []
            for i, p in zip(face, corners):
                row = (tuple(round(v, 5) for v in self._place(p)), project(p), tone(i) if tone else 255)
                if row not in self.lookup:
                    self.lookup[row] = len(self.rows)
                    self.rows.append(row)
                made.append(self.lookup[row])
            self.index += made if volume > 0 else made[::-1]

    def flat(self, color):
        at = self.paint.swatch(color)
        return lambda n, corners: lambda p: at

    def loft(self, rings, columns, uv, tones=None, bands=None, caps="ab"):
        """Join rings of points. bands are per-ring colours. caps names the visible ends, first a and last b."""
        points = [p for ring in rings for p in ring]
        faces, owner = [], []
        for r in range(len(rings) - 1):
            for k in range(columns):
                a, b = r * columns + k, r * columns + (k + 1) % columns
                faces += [(a, b, b + columns), (a, b + columns, a + columns)]
                owner += [r, r]
        end = (len(rings) - 1) * columns
        for k in range(1, columns - 1):
            faces += [(0, k + 1, k), (end, end + k, end + k + 1)]
            owner += [0, len(rings) - 2]
        if bands:
            colors = [self.paint.swatch(c) for c in bands]
            uv = lambda n, corners: lambda p: colors[owner[n]]
        self.part(points, faces, uv, (lambda i: tones[i // columns]) if tones else None,
                  {n for n in range(len(faces) - 2 * (columns - 2), len(faces)) if "ab"[n % 2] not in caps})

    def tube(self, path, color, columns=6, flat=1.0, tones=None, across=None, caps="b"):
        """Sweep (x, y, z, radius) points. The first end is usually buried in another part. color may list one colour per segment. flat squashes along the
        section's second axis, which starts out square to `across`. A window() in place of
        color projects a drawing."""
        spots = [p[:3] for p in path]
        rings, side = [], across or (1, 0, 0)
        for i, (x, y, z, r) in enumerate(path):
            along = unit(sub(spots[min(len(path) - 1, i + 1)], spots[max(0, i - 1)]))
            side = sub(side, mul(along, sum(a * b for a, b in zip(side, along))))
            if hypot(*side) < 0.05: side = cross(along, (0, 0, 1) if abs(along[2]) < 0.9 else (0, 1, 0))
            side = unit(side)
            other = cross(along, side)
            rings.append([add((x, y, z), add(mul(side, r * cos(2 * pi * k / columns)),
                                             mul(other, r * flat * sin(2 * pi * k / columns)))) for k in range(columns)])
        many = isinstance(color, list)
        uv = (lambda n, corners: color) if callable(color) else None if many else self.flat(color)
        self.loft(rings, columns, uv, tones, color if many else None, caps)

    def stack(self, levels, columns, front=None, back=None, color=BLACK, power=2.0, bands=None, caps="ab"):
        """Level rings (y, half width, half depth, z). The faces turned forwards and back can carry a drawing."""
        rings = []
        for y, rx, rz, z in levels:
            turns = [2 * pi * k / columns for k in range(columns)]
            rings.append([(copysign(abs(cos(t)) ** (2 / power), cos(t)) * rx, y,
                           z + copysign(abs(sin(t)) ** (2 / power), sin(t)) * rz) for t in turns])
        plain = self.flat(color)
        middles = {y: z for y, _, _, z in levels}

        def uv(n, corners):
            depth = sum(p[2] - middles[p[1]] for p in corners)
            chosen = front if depth > 0.001 else back
            return (lambda p: chosen(p)) if chosen else plain(n, corners)
        self.loft(rings, columns, uv, bands=bands, caps=caps)

    def ball(self, at, size, color, rows=4, columns=6):
        x, y, z = at
        self.stack_at(x, [(y - cos(pi * r / rows) * size[1], max(0.0, sin(pi * r / rows)) * size[0],
                           max(0.0, sin(pi * r / rows)) * size[2], z) for r in range(rows + 1)], columns, color)

    def stack_at(self, x, levels, columns, color, bands=None):
        """A plain stack moved sideways."""
        self.turns.append(((0, 0, 0), 0, 0, 0, (x, 0, 0), 1))
        self.stack(levels, columns, color=color, bands=bands)
        self.turns.pop()

    def slab(self, outline, z, thick, color, front=None):
        """Extrude an (x, y) outline that is visible from its first point."""
        count = len(outline)
        points = [(x, y, z + side) for side in (thick, -thick) for x, y in outline]
        faces = []
        for k in range(1, count - 1): faces += [(0, k, k + 1), (count, count + k + 1, count + k)]
        for k in range(count):
            j = (k + 1) % count
            faces += [(k, count + k, count + j), (k, count + j, j)]
        plain = self.flat(color)
        self.part(points, faces, lambda n, c: front if front and all(p[2] > z for p in c) else plain(n, c))

    def sheet(self, levels, widths, uv, lift=0.03, columns=6):
        """A cloth over the front of a stack. widths holds (y, half width). It hangs straight below the last level."""
        points = []
        for y, wide in widths:
            low = max([v for v in levels if v[0] <= y] or [levels[0]])
            high = min([v for v in levels if v[0] >= y] or [levels[-1]])
            k = (y - low[0]) / (high[0] - low[0]) if high[0] > low[0] else 0
            _, rx, rz, z = (a + (b - a) * k for a, b in zip(low, high))
            for i in range(columns + 1):
                x = wide * (2 * i / columns - 1)
                edge = 0 if i in (0, columns) else lift
                points.append((x, y, z + rz * max(0, 1 - (x / rx) ** 2) ** 0.5 + edge))
        faces, across = [], columns + 1
        for row in range(len(widths) - 1):
            for i in range(columns):
                a = row * across + i
                faces += [(a, a + 1, a + across + 1), (a, a + across + 1, a + across)]
        self.part(points, faces, lambda n, corners: uv)

    def fist(self, at, side, color):
        """Knuckles closed round an upright handle."""
        x, y, z = at
        self.ball(at, (0.12, 0.125, 0.12), color, 3, 6)
        for k in range(3):
            up = y - 0.065 + 0.065 * k
            self.tube([(x + 0.07 * side, up, z + 0.06, 0.045), (x - 0.02 * side, up, z + 0.14, 0.045), (x - 0.11 * side, up, z + 0.07, 0.02)],
                      color, 3, tones=[215, 255, 225])

    def eye(self, at, size, half, lean=0, turn=0):
        """A shallow dome with half of the EYES region on it. The drawing's black rim shows at the edge."""
        left = EYES[0] + 32 * half
        self.turn(at, lean, turn)
        points = [add(at, (cos(a) * size[0] * k, sin(a) * size[1] * k, z))
                  for k, z in ((1, -0.08), (0.9, 0.025)) for a in [2 * pi * i / 8 for i in range(8)]] + [add(at, (0, 0, 0.055))]
        faces = [f for i in range(8) for f in ((i, (i + 1) % 8, 8 + (i + 1) % 8), (i, 8 + (i + 1) % 8, 8 + i),
                                               (8 + i, 8 + (i + 1) % 8, 16))]
        back = [(0, i + 1, i) for i in range(1, 7)]
        self.part(points, faces + back, lambda n, c: lambda p: ((left + 16 + (p[0] - at[0]) / size[0] * 15.5) / 256,
                                                       (EYES[1] + 32 - (p[1] - at[1]) / size[1] * 31) / 256), hidden=range(24, 30))
        self.turns.pop()

    def hand(self, at, aim, across, size, color, fingers=4, spread=0.5, tips=None, thumb=1):
        """A palm with tapered fingers fanned across it. The shade falls towards the wrist like the supplied hands."""
        aim, across = unit(aim), unit(across)
        out = lambda k, s: add(at, add(mul(aim, k * size), mul(across, s * size)))
        self.tube([(*out(-0.5, 0), 0.26 * size), (*out(-0.05, 0), 0.5 * size), (*out(0.5, 0), 0.4 * size)],
                  color, 5, 0.55, [190, 235, 255], across, "")
        for i in range(fingers):
            s = (i / (fingers - 1) - 0.5) * 2 if fingers > 1 else 0
            reach = 1.45 - 0.22 * abs(s)
            path = [(*out(0.35, 0.34 * s), 0.17 * size), (*out(0.9, (0.34 + spread * 0.45) * s), 0.18 * size),
                    (*out(reach, (0.34 + spread) * s), 0.02 * size)]
            self.tube(path, [color, tips or color], 4, 1, [225, 255, 255], across)
        if thumb:
            self.tube([(*out(-0.1, 0.3 * thumb), 0.17 * size), (*out(0.25, 0.75 * thumb), 0.17 * size),
                       (*out(0.65, 0.95 * thumb), 0.02 * size)], color, 4, 1, [215, 255, 255], across)

    def leg(self, x, hip, foot, colors, radii, toe=0.24, wide=1.0):
        """Hip to ankle, then a shoe pointing forwards. colors are thigh, shin, shoe."""
        y, z = hip
        self.tube([(x * 0.8, y, z, radii[0]), (x, (y + 0.1) * 0.52, z + 0.03, radii[1]), (x * wide, 0.12, z, radii[2])],
                  colors[:2], 6, caps="")
        self.tube([(x * wide, 0.13, z - 0.06, radii[2] * 0.95), (x * wide, 0.075, z + 0.03, radii[2] * 1.15),
                   (x * wide * 1.12, 0.07, z + toe, radii[2] * 1.2), (x * wide * 1.14, 0.06, z + toe + 0.08, radii[2] * 0.5)],
                  colors[2], 5, 0.62, caps="ab")


def draw_eyes(paint, pupils, lids=None, iris=PINK, sizes=(10, 15)):
    """Two tall eyes. pupils are (x, y) per eye in 32 x 64 px. lids are (colour, inner y, outer y)."""
    paint.on(EYES, BLACK)
    for side, (x, y) in enumerate(pupils):
        left = 32 * side
        paint.oval(left + 16, 32, 13, 28, CREAM)
        paint.oval(left + x, y, sizes[0], sizes[1], iris)
        paint.oval(left + x, y, sizes[0] * 0.5, sizes[1] * 0.58, BLACK)
        paint.oval(left + x - 2, y - 4, 2, 3, CREAM)
        if lids:
            color, inner, outer = lids
            a, b = (outer, inner) if side == 0 else (inner, outer)
            old = list(paint.pixels)
            paint.poly([(left, -40), (left + 32, -40), (left + 32, b), (left, a)], color)
            paint.line([(left, a), (left + 31, b)], 4)
            ox, oy, _ = EYES
            for py in range(64):  # Keep the lid inside the eye.
                for px in range(left, left + 32):
                    if ((px + 0.5 - left - 16) / 13) ** 2 + ((py + 0.5 - 32) / 28) ** 2 > 1:
                        paint.pixels[(oy + py) * 256 + ox + px] = old[(oy + py) * 256 + ox + px]


def teeth(paint, points, color=CREAM):
    """Blocks between pairs of (x, top, bottom) edges, with a black gap."""
    for (ax, at, ab), (bx, bt, bb) in zip(points, points[1:]):
        paint.poly([(ax + 1, at), (bx - 1, bt), (bx - 2, bb), (ax + 2, ab)], color)


GLYPHS = {  # 5 x 7 pixels, a row per number.
    "K": (17, 18, 20, 24, 20, 18, 17), "I": (14, 4, 4, 4, 4, 4, 14), "S": (15, 16, 16, 14, 1, 1, 30), "T": (31, 4, 4, 4, 4, 4, 4),
    "H": (17, 17, 17, 31, 17, 17, 17), "E": (31, 16, 16, 30, 16, 16, 31), "C": (14, 17, 16, 16, 16, 17, 14), "F": (31, 16, 16, 30, 16, 16, 16)}


def write_text(paint, text, x, y, scale, color):
    """Centred on x, with y at the top."""
    left = x - (len(text) * 6 - 1) * scale / 2
    for n, letter in enumerate(text):
        for row, bits in enumerate(GLYPHS[letter]):
            for column in range(5):
                if bits >> (4 - column) & 1:
                    a, b = left + (n * 6 + column) * scale, y + row * scale
                    paint.poly([(a, b), (a + scale, b), (a + scale, b + scale), (a, b + scale)], color)


def sticky_kid():
    """Beanie, cotton candy and one hand nobody wants to hold."""
    m, p = Model(), None
    p = m.paint
    shirt, stripe, shorts = (236, 188, 62), (200, 62, 52), (62, 132, 136)
    goo, floss, light = (232, 84, 142), (238, 134, 178), (250, 178, 204)
    hair, shoe = (112, 66, 44), (72, 48, 98)

    p.on(FACE, SKIN)
    # Syrup first, so the grin sits in the mess.
    for x, y, rx, ry in ((40, 82, 20, 13), (88, 84, 21, 14), (64, 94, 32, 20), (102, 74, 8, 7), (26, 72, 7, 6)): p.oval(x, y, rx, ry, goo)
    for x, y in ((34, 104), (48, 122), (84, 118), (98, 108)): p.line([(x, 88), (x, y)], 7, goo)
    p.mouth([(28, 72), (44, 78), (64, 80), (86, 77), (102, 68), (98, 90), (84, 104), (62, 108), (42, 101), (31, 88)])
    teeth(p, [(34, 77, 87), (43, 80, 91), (53, 81, 93)])
    teeth(p, [(64, 82, 95), (75, 81, 93), (85, 79, 90), (95, 74, 84)])
    p.oval(66, 104, 17, 9, WINE)
    p.poly([(68, 96), (88, 95), (94, 112), (88, 122), (76, 120), (70, 108)], BLACK)
    p.poly([(71, 98), (86, 97), (91, 111), (86, 119), (78, 117), (73, 107)], PINK)
    p.line([(80, 100), (84, 113)], 2, WINE)
    for x in (22, 27, 32, 96, 101, 106): p.oval(x, 60 + x % 3 * 3, 1.6, 1.6, (164, 104, 70))
    p.line([(58, 60), (62, 65), (68, 60)], 3)

    for region in (FRONT, BACK):
        p.on(region, shirt)
        for y in (18, 50, 82): p.poly([(0, y), (64, y + 6), (128, y), (128, y + 15), (64, y + 21), (0, y + 15)], stripe)
        p.poly([(0, 104), (64, 110), (128, 104), (128, 128), (0, 128)], shorts)
        p.line([(0, 103), (64, 109), (128, 103)], 3)
    p.region = FRONT
    p.oval(78, 60, 10, 8, goo)
    p.line([(80, 62), (80, 82)], 6, goo)
    draw_eyes(p, [(19, 40), (13, 40)])

    for x in (-1, 1): m.leg(0.16 * x, (0.36, -0.1), 0, [shorts, SKIN, shoe], (0.13, 0.115, 0.07), 0.16, 1.05)
    m.stack([(0.27, 0.17, 0.15, -0.1), (0.36, 0.27, 0.23, -0.1), (0.52, 0.31, 0.27, -0.1), (0.68, 0.27, 0.22, -0.1),
             (0.8, 0.16, 0.13, -0.08)], 8, window(FRONT, -0.32, 0.32, 0.27, 0.8), window(BACK, 0.32, -0.32, 0.27, 0.8))
    m.stack([(0.46, 0.17, 0.14, 0.1), (0.54, 0.33, 0.27, 0.12), (0.7, 0.45, 0.36, 0.1), (0.9, 0.48, 0.37, 0.07),
             (1.1, 0.42, 0.34, 0.05), (1.25, 0.28, 0.24, 0.03), (1.3, 0.1, 0.09, 0.03)], 12,
            window(FACE, -0.48, 0.48, 0.46, 1.42), color=SKIN)
    for x in (-1, 1):
        m.eye((0.13 * x, 1.06, 0.39), (0.135, 0.2), int(x > 0), -14, 10 * x)
        m.ball((0.47 * x, 0.88, 0.04), (0.07, 0.1, 0.05), SKIN, 3, 4)
    # Eight panels, then the propeller.
    colors = [m.paint.swatch(c) for c in (stripe, (74, 104, 196), shirt, (62, 132, 136))]
    rings = [[(cos(2 * pi * k / 8) * r, y, 0.02 + sin(2 * pi * k / 8) * r * 0.86) for k in range(8)]
             for y, r in ((1.17, 0.4), (1.31, 0.35), (1.42, 0.2), (1.46, 0.03))]
    m.loft(rings, 8, lambda n, c: lambda q: colors[(n % 16 // 2) % 4 if n < 48 else 0])
    m.tube([(0, 1.44, 0.02, 0.022), (0, 1.55, 0.02, 0.022)], BLACK, 3)
    for x in (-1, 1):
        m.tube([(0, 1.55, 0.02, 0.03), (0.16 * x, 1.57, 0.02 + 0.03 * x, 0.075), (0.27 * x, 1.56, 0.02 + 0.05 * x, 0.03)],
               shirt if x > 0 else stripe, 4, 0.3, across=(0, 0, 1))
    for x, y, z in ((-0.36, 1.1, 0.22), (0.37, 1.08, 0.2), (-0.2, 1.02, -0.3), (0.12, 1.0, -0.33)):
        m.tube([(x * 0.9, 1.2, z * 0.8, 0.085), (x * 1.12, y - 0.03, z * 1.12, 0.004)], hair, 4)

    # Cotton candy in the right hand.
    m.tube([(-0.2, 0.7, -0.1, 0.11), (-0.5, 0.56, -0.04, 0.115), (-0.62, 0.68, 0.14, 0.1)], [shirt, stripe], 6)
    m.tube([(-0.58, 0.62, 0.1, 0.055), (-0.66, 0.78, 0.24, 0.05)], SKIN, 5)
    m.tube([(-0.66, 0.6, 0.31, 0.012), (-0.7, 1.0, 0.27, 0.07)], CREAM, 5)
    m.hand((-0.68, 0.82, 0.27), (0.35, 0.25, 0.9), (0, 1, -0.2), 0.12, SKIN, 3, 0.2, goo, 0)
    m.ball((-0.72, 1.16, 0.26), (0.25, 0.19, 0.22), floss, 4, 6)
    m.ball((-0.66, 1.36, 0.25), (0.18, 0.15, 0.16), light, 3, 6)
    m.ball((-0.86, 1.28, 0.24), (0.12, 0.11, 0.12), light, 3, 4)
    # The other hand reaches out, dripping.
    m.tube([(0.2, 0.7, -0.1, 0.11), (0.5, 0.58, 0.0, 0.115), (0.6, 0.66, 0.24, 0.1)], [shirt, stripe], 6)
    m.tube([(0.58, 0.64, 0.18, 0.055), (0.61, 0.76, 0.4, 0.055)], SKIN, 5)
    m.hand((0.61, 0.86, 0.46), (0.1, 0.9, 0.35), (1, 0, 0), 0.2, SKIN, 4, 0.65, goo, -1)
    for x, y, z, drop in ((0.52, 0.86, 0.53, 0.26), (0.66, 0.84, 0.53, 0.18)):
        m.tube([(x, y, z, 0.035), (x, y - drop * 0.7, z, 0.022), (x, y - drop, z, 0.004)], goo, 4)
    return m


def karen(lunge=False):
    """She would like a word. The lunge holds the finger out in front."""
    m = Model()
    p = m.paint
    skin, coral, dark, gold = (226, 170, 134), (222, 92, 84), (168, 56, 62), (226, 178, 84)
    blond, honey, white, shade = (240, 208, 116), (196, 142, 66), (236, 230, 222), (70, 166, 170)
    nail = (196, 40, 74)

    p.on(FACE, skin)
    for x in (-1, 1):
        c = 64 + 40 * x
        p.oval(c, 72, 11, 7, (222, 128, 112))
        p.line([(64 + 20 * x, 62), (64 + 29 * x, 72), (64 + 31 * x, 82)], 2.5)
    p.line([(58, 58), (55, 64), (62, 67), (70, 64)], 3)
    p.line([(60, 26), (62, 38)], 3)
    p.line([(68, 26), (66, 38)], 3)
    # The mouth of the supplied big guys, traced from their atlas and set a little lower.
    drop = lambda points: [(x, y + 4) for x, y in points]
    p.poly(drop([(57, 65), (70, 65), (74, 69), (77, 73), (77, 86), (74, 93), (68, 99), (57, 99), (52, 93), (48, 86), (48, 73), (51, 69)]), BLACK)
    p.poly(drop([(56, 68), (62, 68), (61, 76), (57, 76)]), CREAM)
    p.poly(drop([(65, 68), (71, 68), (71, 74), (66, 74)]), CREAM)
    p.oval(64, 95, 9, 6.5, WINE)
    p.line(drop([(63.5, 84), (64, 92)]), 2)
    p.line([(56, 105), (62, 108)], 2.5)
    p.line([(42, 105), (47, 111), (56, 115), (67, 115), (77, 112), (83, 105)], 3)

    p.on(FRONT, coral)
    p.poly([(0, 108), (128, 108), (128, 128), (0, 128)], white)
    p.line([(0, 107), (64, 111), (128, 107)], 3)
    p.on(BACK, coral)
    p.line([(64, 52), (64, 107)], 3)
    p.poly([(0, 108), (128, 108), (128, 128), (0, 128)], white)
    p.line([(0, 107), (64, 111), (128, 107)], 3)
    draw_eyes(p, [(19, 36), (13, 36)], (shade, 24, 8), sizes=(8, 11))

    hip = (0, 0.78, -0.12)
    if lunge:
        for x, path in ((-1, [(0.72, -0.12, 0.17), (0.5, 0.42, 0.12), (0.34, 0.86, 0.075), (0.26, 1.2, 0.055)]),
                        (1, [(0.76, -0.2, 0.17), (0.72, -0.66, 0.12), (0.62, -1.08, 0.075), (0.62, -1.42, 0.055)])):
            m.tube([(0.16 * x, *q) for q in path], [white, white, skin], 6, caps="")
            y, z = path[-1][:2]
            up = 1 if x < 0 else -1
            m.tube([(0.16 * x, y - 0.06 * up, z - 0.05, 0.07), (0.17 * x, y + 0.04 * up, z + 0.07, 0.085),
                    (0.19 * x, y + 0.24 * up, z + 0.12, 0.05)], coral, 5, 0.65, caps="ab")
        m.turn(hip, 52, grow=1.12)
    else:
        for x in (-1, 1):
            m.tube([(0.18 * x, 0.56, -0.12, 0.21), (0.22 * x, 0.34, -0.07, 0.15), (0.2 * x, 0.21, -0.12, 0.1), (0.2 * x, 0.1, -0.13, 0.055)],
                   [white, white, skin], 6, caps="")
            # Wedge heels.
            m.tube([(0.2 * x, 0.13, -0.18, 0.05), (0.2 * x, 0.1, -0.08, 0.075), (0.23 * x, 0.055, 0.1, 0.085), (0.24 * x, 0.04, 0.19, 0.03)],
                   coral, 5, 0.6, caps="ab")
            m.tube([(0.2 * x, 0.13, -0.15, 0.05), (0.2 * x, 0.0, -0.17, 0.03)], dark, 4)
        m.turn(hip, shift=(0, -0.2, 0), grow=1.12)
    m.stack([(0.62, 0.2, 0.17, -0.12), (0.74, 0.37, 0.3, -0.13), (0.88, 0.34, 0.26, -0.11), (1.0, 0.23, 0.18, -0.07),
             (1.18, 0.31, 0.25, -0.01), (1.32, 0.28, 0.19, -0.04), (1.4, 0.1, 0.09, 0.0)], 10,
            window(FRONT, -0.37, 0.37, 0.7, 1.4), window(BACK, 0.37, -0.37, 0.7, 1.4))

    # The right arm accuses.
    if lunge:
        arm = [(-0.24, 1.3, -0.04, 0.11), (-0.54, 1.46, 0.1, 0.09), (-0.56, 1.7, 0.3, 0.085)]
        aim, at = (0.06, 0.8, 0.55), (-0.555, 1.81, 0.39)
    else:
        arm = [(-0.24, 1.26, -0.04, 0.11), (-0.54, 1.08, 0.06, 0.1), (-0.53, 1.15, 0.42, 0.085)]
        aim, at = (-0.45, 0.3, 1), (-0.56, 1.2, 0.55)
    m.tube(arm, coral, 6)
    m.tube([arm[-1][:3] + (0.05,), (*at, 0.05)], skin, 5)
    m.ball(at, (0.095, 0.1, 0.1), skin, 3, 6)
    ray = lambda k: add(at, mul(unit(aim), k))
    m.tube([(*ray(0.05), 0.045), (*ray(0.22), 0.045), (*ray(0.31), 0.04), (*ray(0.41), 0.004)], [skin, skin, nail], 5)
    side = (0, 0, 1) if lunge else (0, 1, 0)
    m.tube([(*add(ray(0), mul(side, 0.05)), 0.04), (*add(ray(0.1), mul(side, 0.17)), 0.035), (*add(ray(0.14), mul(side, 0.22)), 0.004)], skin, 4)

    # The left hand films everything.
    if lunge:
        arm, wrist = [(0.24, 1.3, -0.04, 0.11), (0.52, 1.4, 0.12, 0.09), (0.5, 1.62, 0.3, 0.08)], (0.5, 1.72, 0.36)
    else:
        arm, wrist = [(0.24, 1.26, -0.04, 0.11), (0.55, 1.02, 0.0, 0.1), (0.62, 1.22, 0.2, 0.08)], (0.63, 1.34, 0.28)
    m.tube(arm, coral, 6)
    m.tube([arm[-1][:3] + (0.05,), (*wrist, 0.05)], skin, 5)
    x, y, z = wrist
    m.ball((x, y + 0.05, z), (0.075, 0.085, 0.07), skin, 3, 5)
    m.slab([(x - 0.11, y + 0.02), (x + 0.11, y + 0.02), (x + 0.11, y + 0.4), (x - 0.11, y + 0.4)], z + 0.07, 0.022, BLACK,
           window(BADGE, x - 0.11, x + 0.11, y + 0.02, y + 0.4))
    p.on(BADGE, shade)
    p.line([(0, 0), (63, 0), (63, 63), (0, 63), (0, 0)], 5)
    p.oval(18, 14, 8, 6, BLACK)
    p.oval(18, 27, 8, 5, BLACK)
    p.oval(18, 14, 3, 2, CREAM)
    p.oval(42, 14, 4, 3, CREAM, 1)
    p.oval(32, 47, 9, 6, gold, 1)
    for k in (-1, 0, 1):
        m.tube([(x + 0.12, y + 0.09 + 0.055 * k, z + 0.02, 0.028), (x + 0.06, y + 0.1 + 0.055 * k, z + 0.13, 0.006)], skin, 3)
    # A handbag in the crook of the arm.
    x, y, z = add(arm[1][:3], (0.03, 0, 0.0))
    m.tube([(x - 0.02, y + 0.09, z + 0.1, 0.018), (x + 0.02, y - 0.12, z + 0.13, 0.018)], gold, 3)
    m.tube([(x + 0.02, y + 0.09, z - 0.09, 0.018), (x + 0.02, y - 0.12, z - 0.12, 0.018)], gold, 3)
    m.stack_at(x + 0.02, [(y - 0.4, 0.09, 0.2, z), (y - 0.24, 0.1, 0.19, z), (y - 0.1, 0.06, 0.13, z)], 4, WINE, [WINE, gold])

    # Head, thrust forwards.
    if lunge: m.turn((0, 1.4, 0), -48, shift=(0, -0.02, 0.05))
    m.turn((0, 1.32, 0.1), grow=1.3)
    m.stack([(1.27, 0.1, 0.09, 0.2), (1.36, 0.22, 0.2, 0.17), (1.5, 0.28, 0.27, 0.13), (1.66, 0.33, 0.29, 0.09),
             (1.82, 0.3, 0.27, 0.06)], 10, window(FACE, -0.33, 0.33, 1.27, 1.93), color=skin, caps="a")
    for x in (-1, 1):
        m.eye((0.115 * x, 1.69, 0.35), (0.12, 0.15), int(x > 0), -4, 10 * x)
        m.tube([(0.03 * x, 1.765, 0.44, 0.012), (0.13 * x, 1.87, 0.41, 0.026), (0.27 * x, 1.9, 0.29, 0.008)], honey, 4)
        # Curtains cut to a point at the jaw, cropped and stacked behind.
        m.tube([(0.2 * x, 1.95, 0.08, 0.1), (0.38 * x, 1.78, 0.06, 0.15), (0.45 * x, 1.62, 0.12, 0.17), (0.42 * x, 1.42, 0.36, 0.004)],
               [blond, honey if x > 0 else blond, blond], 5, 0.5, across=(0, 0, 1))
    m.tube([(0.22, 1.98, 0.1, 0.05), (0.0, 2.08, 0.26, 0.12), (-0.26, 1.98, 0.3, 0.11), (-0.43, 1.76, 0.24, 0.004)],
           [blond, honey, blond], 5, 0.6)
    m.stack([(1.6, 0.26, 0.14, -0.12), (1.74, 0.39, 0.3, -0.1), (1.94, 0.39, 0.33, -0.09), (2.12, 0.25, 0.24, -0.1), (2.17, 0.07, 0.07, -0.1)],
            8, color=blond)
    for i, (x, y) in enumerate(((-0.24, 1.72), (0.0, 1.7), (0.24, 1.72), (-0.13, 1.96), (0.14, 1.96))):
        m.tube([(x * 0.9, y + 0.05, -0.28, 0.13), (x * 1.5, y - 0.17, -0.56, 0.004)], honey if i > 2 else blond, 4)
    m.turns.pop()
    m.turns.clear()
    return m


def ballpark_fan():
    """Drinks helmet, foam finger and a shirt that gave up."""
    m = Model()
    p = m.paint
    navy, gold, brass, jersey = (40, 56, 104), (240, 178, 52), (190, 122, 34), CREAM
    red = (190, 50, 44)

    p.on(FACE, SKIN)
    p.oval(64, 100, 42, 26, (190, 156, 122))  # Stubble.
    for x, color in ((-1, navy), (1, gold)):
        for y in (62, 72): p.poly([(64 + 24 * x, y), (64 + 50 * x, y - 3), (64 + 50 * x, y + 4), (64 + 24 * x, y + 7)], color)
    p.oval(64, 58, 13, 10, (222, 128, 100), 3)
    p.oval(60, 55, 3, 2, CREAM)
    p.mouth([(38, 78), (52, 82), (64, 80), (76, 82), (92, 76), (90, 98), (78, 112), (62, 114), (48, 109), (40, 96)])
    teeth(p, [(43, 82, 89), (53, 84, 92), (63, 83, 92), (73, 84, 92), (86, 81, 89)])
    p.oval(65, 106, 15, 7, WINE)
    p.line([(32, 74), (36, 79)], 3)
    p.line([(94, 71), (97, 78)], 3)

    for region in (FRONT, BACK):
        p.on(region, jersey)
        for x in range(5, 128, 13): p.line([(x, 0), (x, 90)], 1.5, navy)
    # The shirt stopped fitting some seasons ago.
    p.poly([(0, 88), (64, 96), (128, 88), (128, 128), (0, 128)], navy)
    p.line([(0, 87), (64, 95), (128, 87)], 3)
    letters = {"0": [(0, 0), (1, 0), (1, 1), (0, 1), (0, 0)], "1": [(0.1, 0.2), (0.5, 0), (0.5, 1)]}
    for width, color in ((13, BLACK), (8, gold)):
        for n, glyph in enumerate("10"): p.line([(40 + 28 * n + 20 * x, 28 + 42 * y) for x, y in letters[glyph]], width, color)
    p.region = FRONT
    p.poly([(0, 80), (40, 74), (64, 66), (88, 74), (128, 80), (128, 104), (64, 112), (0, 104)], SKIN)
    p.line([(0, 80), (40, 74), (64, 66), (88, 74), (128, 80)], 3)
    p.line([(0, 104), (64, 112), (128, 104)], 3)
    p.poly([(0, 105), (64, 113), (128, 105), (128, 128), (0, 128)], navy)
    p.line([(59, 88), (64, 93), (69, 88)], 3)
    p.line([(64, 0), (64, 66)], 3)
    for y in (38, 52): p.oval(64, y, 2.5, 2.5, gold, 1)
    draw_eyes(p, [(18, 34), (14, 34)], sizes=(9, 13))

    for x in (-1, 1): m.leg(0.26 * x, (0.5, -0.05), 0, [navy, navy, red], (0.24, 0.17, 0.11), 0.22, 1.1)
    m.stack([(0.36, 0.28, 0.24, -0.04), (0.5, 0.52, 0.42, 0.0), (0.72, 0.62, 0.54, 0.05), (0.96, 0.57, 0.48, 0.03),
             (1.2, 0.46, 0.34, -0.04), (1.38, 0.24, 0.2, -0.04)], 12, window(FRONT, -0.62, 0.62, 0.36, 1.42), window(BACK, 0.62, -0.62, 0.36, 1.42))
    m.turn((0, 1.25, 0.1), grow=1.2)
    m.stack([(1.14, 0.2, 0.16, 0.18), (1.24, 0.36, 0.29, 0.17), (1.42, 0.39, 0.33, 0.12), (1.62, 0.33, 0.3, 0.08),
             (1.76, 0.28, 0.26, 0.06)], 10, window(FACE, -0.39, 0.39, 1.14, 1.92), color=SKIN, caps="a")
    for x in (-1, 1): m.eye((0.105 * x, 1.59, 0.37), (0.108, 0.14), int(x > 0), -5, 8 * x)

    # Helmet, two cans and their straws.
    m.stack([(1.68, 0.36, 0.34, 0.04), (1.84, 0.32, 0.3, 0.03), (1.95, 0.17, 0.16, 0.03), (1.98, 0.03, 0.03, 0.03)], 8, color=gold)
    m.tube([(0, 1.71, 0.28, 0.3), (0, 1.69, 0.52, 0.27), (0, 1.67, 0.64, 0.14)], brass, 6, 0.09, caps="")
    for x in (-1, 1):
        m.stack_at(0.44 * x, [(1.68, 0.09, 0.09, 0.04), (1.76, 0.115, 0.115, 0.04), (1.86, 0.115, 0.115, 0.04), (2.0, 0.115, 0.115, 0.04),
                              (2.03, 0.08, 0.08, 0.04)], 6, red, [red, red, CREAM, red] if x < 0 else [navy, navy, CREAM, navy])
        m.tube([(0.46 * x, 2.0, 0.08, 0.018), (0.5 * x, 1.86, 0.36, 0.018), (0.38 * x, 1.42, 0.5, 0.018), (0.2 * x, 1.32, 0.5, 0.018)], CREAM, 3, caps="")
    m.turns.pop()

    # The foam finger is mostly finger.
    m.tube([(-0.34, 1.24, -0.06, 0.19), (-0.68, 1.06, 0.0, 0.18), (-0.8, 1.2, 0.18, 0.14)], jersey, 6)
    m.tube([(-0.77, 1.16, 0.14, 0.09), (-0.82, 1.34, 0.24, 0.08)], SKIN, 5)
    p.on(BADGE, gold)
    p.line([(18, 22), (32, 10), (32, 54)], 13)
    p.line([(18, 54), (46, 54)], 11)
    p.line([(18, 22), (32, 10), (32, 54)], 7, CREAM)
    p.line([(18, 54), (46, 54)], 5, CREAM)
    m.turn((-0.82, 1.3, 0.28), 0, 6, 14, grow=1.15)
    m.slab([(-0.78, 1.72), (-0.78, 2.05), (-0.83, 2.13), (-0.89, 2.13), (-0.94, 2.05), (-0.95, 1.72), (-1.06, 1.6), (-1.05, 1.36),
            (-0.96, 1.26), (-0.7, 1.26), (-0.6, 1.36), (-0.58, 1.6), (-0.7, 1.7)], 0.3, 0.07, brass, window(BADGE, -1.08, -0.56, 1.26, 1.72))
    m.turns.pop()

    # The other hand is empty and waving.
    m.tube([(0.34, 1.24, -0.06, 0.19), (0.66, 1.02, 0.02, 0.18), (0.78, 1.14, 0.22, 0.14)], jersey, 6)
    m.tube([(0.75, 1.1, 0.18, 0.09), (0.82, 1.26, 0.3, 0.08)], SKIN, 5)
    m.hand((0.84, 1.38, 0.34), (0.15, 0.95, 0.2), (1, 0, 0), 0.24, SKIN, 4, 0.5, None, -1)
    return m


def gym_bro():
    """Every day is arm day."""
    m = Model()
    p = m.paint
    tank, trim, shorts, band = (70, 206, 176), (34, 122, 116), (50, 44, 66), (214, 56, 72)
    hair, steel, plate, shadow = (62, 40, 34), (150, 156, 168), (64, 66, 78), (158, 90, 50)

    p.on(FACE, TAN)
    p.poly([(8, 82), (120, 82), (120, 128), (8, 128)], (170, 104, 62))
    p.poly([(30, 76), (98, 76), (92, 90), (36, 90)], TAN)
    p.line([(57, 50), (54, 64), (64, 69), (74, 64), (71, 50)], 3)
    p.mouth([(30, 84), (64, 88), (102, 76), (100, 92), (86, 105), (62, 107), (40, 101)])
    teeth(p, [(35, 88, 97), (46, 90, 100), (57, 91, 102), (68, 91, 102), (79, 88, 100), (89, 84, 97), (98, 81, 91)])
    p.line([(24, 80), (31, 87)], 3)
    p.line([(100, 72), (107, 80)], 3)
    p.line([(63, 116), (63, 124)], 3)

    p.on(FRONT, TAN)
    p.poly([(34, 0), (46, 0), (48, 28), (64, 38), (80, 28), (82, 0), (94, 0), (94, 40), (104, 62), (104, 108), (24, 108), (24, 62), (34, 40)], tank)
    for x in (-1, 1):
        p.line([(64 + 30 * x, 0), (64 + 30 * x, 38), (64 + 42 * x, 62)], 3)
        p.line([(64 + 18 * x, 0), (64 + 16 * x, 28), (64, 38)], 3)
        p.line([(64 + 6 * x, 56), (64 + 20 * x, 61), (64 + 34 * x, 54)], 3, trim)
    p.line([(64, 40), (64, 98)], 3, trim)
    for y in (72, 84): p.line([(52, y), (64, y + 2), (76, y)], 3, trim)
    p.on(BACK, TAN)
    p.poly([(54, 0), (74, 0), (78, 30), (104, 66), (104, 108), (24, 108), (24, 66), (50, 30)], tank)
    for x in (-1, 1):
        p.line([(64 + 10 * x, 0), (64 + 14 * x, 30), (64 + 41 * x, 66)], 3)
        p.line([(64 + 30 * x, 22), (64 + 40 * x, 34)], 3, shadow)
    for region in (FRONT, BACK):
        p.region = region
        p.poly([(0, 106), (128, 106), (128, 128), (0, 128)], shorts)
        p.line([(0, 105), (128, 105)], 3)
    p.region = FRONT
    p.line([(60, 108), (55, 122)], 3, CREAM)
    p.line([(68, 108), (72, 120)], 3, CREAM)
    draw_eyes(p, [(18, 38), (14, 38)], (TAN, 26, 20), sizes=(8, 11))

    for x in (-1, 1): m.leg(0.17 * x, (0.66, -0.05), 0, [shorts, TAN, CREAM], (0.19, 0.115, 0.07), 0.17, 1.15)
    m.stack([(0.52, 0.2, 0.17, -0.05), (0.64, 0.3, 0.24, -0.05), (0.82, 0.3, 0.23, -0.03), (1.08, 0.5, 0.33, 0.0),
             (1.32, 0.64, 0.4, 0.02), (1.5, 0.56, 0.3, -0.03), (1.62, 0.22, 0.18, -0.02)], 12,
            window(FRONT, -0.64, 0.64, 0.52, 1.6), window(BACK, 0.64, -0.64, 0.52, 1.6))

    # A small head on a big jaw.
    m.turn((0, 1.5, 0.08), grow=1.5)
    m.stack([(1.46, 0.17, 0.15, 0.17), (1.53, 0.25, 0.22, 0.15), (1.64, 0.26, 0.23, 0.12), (1.78, 0.21, 0.2, 0.1),
             (1.92, 0.19, 0.18, 0.08)], 10, window(FACE, -0.26, 0.26, 1.46, 1.98), color=TAN, power=2.5, caps="a")
    for x in (-1, 1):
        m.eye((0.08 * x, 1.77, 0.29), (0.085, 0.1), int(x > 0), -4, 6 * x)
        m.ball((0.24 * x, 1.72, 0.1), (0.045, 0.07, 0.04), TAN, 3, 4)
    m.tube([(-0.17, 1.86, 0.29, 0.02), (0, 1.835, 0.35, 0.026), (0.17, 1.89, 0.29, 0.02)], hair, 3)
    m.stack([(1.87, 0.225, 0.22, 0.08), (1.95, 0.22, 0.215, 0.075)], 8, color=band, caps="b")
    m.stack([(1.93, 0.2, 0.19, 0.07), (2.05, 0.23, 0.2, 0.06), (2.1, 0.15, 0.13, 0.05)], 6, color=hair, caps="b")
    for i in range(3): m.tube([(-0.14 + 0.14 * i, 2.04, 0.12, 0.09), (-0.16 + 0.18 * i, 2.19, 0.2, 0.004)], hair, 4)

    m.turns.pop()

    for x in (-1, 1):
        m.ball((0.6 * x, 1.42, -0.02), (0.23, 0.22, 0.23), TAN, 3, 6)
        # Biceps, elbow, forearm.
        m.tube([(0.6 * x, 1.38, 0.0, 0.17), (0.8 * x, 1.4, 0.03, 0.235), (0.99 * x, 1.3, 0.05, 0.15), (1.07 * x, 1.42, 0.1, 0.17),
                (1.03 * x, 1.62, 0.17, 0.14), (0.99 * x, 1.77, 0.2, 0.07)], TAN, 6, tones=[225, 255, 230, 255, 255, 220], caps="")
        m.tube([(1.0 * x, 1.71, 0.19, 0.1), (0.98 * x, 1.78, 0.2, 0.095)], band, 5, caps="a")
        m.ball((0.97 * x, 1.89, 0.22), (0.125, 0.12, 0.12), TAN, 3, 6)
        for k in range(3):
            y = 1.83 + 0.065 * k
            m.tube([(1.03 * x, y, 0.28, 0.045), (0.95 * x, y, 0.36, 0.045), (0.86 * x, y, 0.29, 0.02)], TAN, 4, tones=[215, 255, 225])
    # The dumbbell stands upright in the right fist.
    m.tube([(-0.95, 1.6, 0.3, 0.035), (-0.95, 2.18, 0.3, 0.035)], steel, 4, caps="")
    for y in (1.6, 2.1):
        m.stack_at(-0.95, [(y - 0.03, 0.16, 0.16, 0.3), (y + 0.05, 0.2, 0.2, 0.3), (y + 0.13, 0.16, 0.16, 0.3)], 6, plate)
    return m


def grillmaster():
    """Bill, king of the cul-de-sac. The apron is a gift he takes literally."""
    m = Model()
    p = m.paint
    burnt, pale, plaid, deep = (222, 142, 108), SKIN, (188, 52, 48), (112, 32, 44)
    khaki, hair, steel, grip, red = (178, 152, 106), (104, 66, 42), (176, 182, 192), (92, 54, 40), (206, 40, 62)

    # Sunburnt, except where the sunglasses were.
    p.on(FACE, burnt)
    p.oval(64, 47, 49, 19, pale)
    for x in (-1, 1): p.oval(64 + 41 * x, 78, 11, 8, (206, 98, 84))
    p.mouth([(36, 86), (64, 90), (92, 86), (89, 102), (78, 112), (64, 115), (50, 112), (39, 102)])
    teeth(p, [(40, 90, 99), (49, 92, 101), (59, 93, 102), (69, 93, 102), (79, 92, 101), (88, 90, 99)])
    p.oval(64, 109, 12, 4, WINE)
    p.line([(52, 121), (64, 124), (76, 121)], 3)
    p.on(FRONT, plaid)
    for k in range(8, 128, 24):
        for path in ([(k, 0), (k, 128)], [(0, k), (128, k)]): p.line(path, 8, deep)
    for k in range(20, 128, 24):
        for path in ([(k, 0), (k, 128)], [(0, k), (128, k)]): p.line(path, 2, (240, 178, 84))
    p.poly([(0, 104), (128, 104), (128, 128), (0, 128)], khaki)
    p.line([(0, 103), (128, 103)], 5, grip)
    p.on(BACK, CREAM)
    p.line([(1, 1), (127, 1), (127, 127), (1, 127), (1, 1)], 5)
    write_text(p, "KISS", 64, 20, 3, BLACK)
    write_text(p, "THE", 64, 46, 2, BLACK)
    write_text(p, "CHEF", 64, 65, 3, BLACK)
    # Lips, then sauce.
    p.poly([(42, 104), (54, 96), (64, 100), (74, 96), (86, 104), (74, 114), (64, 116), (54, 114)], red)
    p.line([(44, 104), (64, 106), (84, 104)], 2.5)
    for x, y, size in ((22, 100, 6), (30, 111, 3), (106, 88, 5), (101, 114, 4)): p.oval(x, y, size, size * 0.8, (150, 58, 36))
    draw_eyes(p, [(19, 36), (13, 36)], sizes=(8, 12))

    for x in (-1, 1):
        m.tube([(0.22 * x, 0.6, -0.02, 0.27), (0.27 * x, 0.4, 0.0, 0.22), (0.27 * x, 0.38, 0.0, 0.12), (0.28 * x, 0.25, 0.0, 0.105),
                (0.28 * x, 0.1, -0.02, 0.1)], [khaki, khaki, burnt, CREAM], 5, caps="")
        m.tube([(0.28 * x, 0.12, -0.12, 0.09), (0.28 * x, 0.08, 0.02, 0.13), (0.31 * x, 0.075, 0.24, 0.14), (0.32 * x, 0.06, 0.34, 0.06)],
               (222, 224, 226), 5, 0.65, caps="ab")
    body = [(0.44, 0.32, 0.28, 0.0), (0.58, 0.52, 0.42, 0.02), (0.8, 0.6, 0.52, 0.06), (1.02, 0.56, 0.47, 0.04),
            (1.28, 0.47, 0.32, -0.02)]
    m.stack(body, 10, window(FRONT, -0.6, 0.6, 0.42, 1.42), window(FRONT, 0.6, -0.6, 0.42, 1.42))
    m.sheet([(0.3, 0.52, 0.5, 0.06), (0.58, 0.56, 0.5, 0.06)] + body[2:], [(0.36, 0.42), (0.6, 0.44), (0.8, 0.43), (1.02, 0.34), (1.26, 0.27)],
            window(BACK, -0.44, 0.44, 0.36, 1.26))
    for x in (-1, 1):
        m.tube([(0.25 * x, 1.24, 0.29, 0.03), (0.2 * x, 1.42, 0.1, 0.03)], CREAM, 3, caps="")
        # The bow behind.
        m.tube([(0, 0.86, -0.48, 0.02), (0.13 * x, 0.92, -0.53, 0.06), (0.2 * x, 0.88, -0.5, 0.02)], CREAM, 3)
        m.tube([(0, 0.86, -0.48, 0.03), (0.09 * x, 0.64, -0.5, 0.035)], CREAM, 3)
        m.tube([(0, 0.86, -0.47, 0.025), (0.36 * x, 0.86, -0.38, 0.025), (0.6 * x, 0.85, 0.06, 0.025)], CREAM, 3, caps="")

    m.turn((0, 1.32, 0.1), grow=1.22)
    m.stack([(1.22, 0.2, 0.18, 0.17), (1.32, 0.33, 0.29, 0.16), (1.48, 0.36, 0.32, 0.12), (1.68, 0.32, 0.29, 0.08), (1.84, 0.25, 0.23, 0.05),
             (1.92, 0.09, 0.08, 0.04)], 10, window(FACE, -0.36, 0.36, 1.22, 1.92), color=burnt, caps="b")
    for x in (-1, 1):
        m.eye((0.11 * x, 1.655, 0.36), (0.11, 0.14), int(x > 0), -6, 10 * x)
        m.tube([(0.04 * x, 1.77, 0.4, 0.02), (0.13 * x, 1.83, 0.37, 0.035), (0.23 * x, 1.79, 0.28, 0.01)], hair, 3)
        # A proud moustache.
        m.tube([(0, 1.5, 0.46, 0.05), (0.12 * x, 1.49, 0.45, 0.065), (0.24 * x, 1.42, 0.38, 0.05), (0.31 * x, 1.45, 0.31, 0.004)], hair, 4, caps="")
        m.ball((0.33 * x, 1.6, -0.03), (0.07, 0.13, 0.17), hair, 3, 4)
        m.ball((0.36 * x, 1.54, 0.1), (0.05, 0.08, 0.04), burnt, 3, 4)
    m.ball((0, 1.56, 0.47), (0.075, 0.065, 0.08), (206, 98, 84), 3, 6)
    # Wraparounds, parked on top.
    m.turn((0, 1.88, 0.18), -52)
    for x in (-1, 1): m.slab([(0.02 * x, 1.92), (0.02 * x, 1.86), (0.08 * x, 1.82), (0.2 * x, 1.83), (0.25 * x, 1.93)][::x], 0.2, 0.018, BLACK)
    m.turns.pop()
    m.turns.pop()

    # The spatula, brandished.
    m.tube([(-0.36, 1.26, -0.04, 0.2), (-0.72, 1.12, 0.02, 0.19)], plaid, 6)
    m.tube([(-0.68, 1.12, 0.02, 0.12), (-0.88, 1.14, 0.1, 0.12), (-0.95, 1.36, 0.22, 0.08)], burnt, 5, caps="")
    m.fist((-0.96, 1.44, 0.25), -1, burnt)
    m.tube([(-0.95, 1.22, 0.3, 0.04), (-0.98, 1.6, 0.32, 0.035)], grip, 4, caps="ab")
    m.tube([(-0.98, 1.58, 0.32, 0.02), (-1.01, 1.84, 0.3, 0.02)], steel, 3, caps="")
    p.on(BADGE, steel)
    p.line([(1, 1), (63, 1), (63, 63), (1, 63), (1, 1)], 4)
    for x in (18, 32, 46): p.line([(x, 16), (x, 46)], 6)
    m.slab([(-1.09, 1.82), (-0.93, 1.82), (-0.85, 1.92), (-0.85, 2.24), (-1.17, 2.24), (-1.17, 1.92)], 0.3, 0.018, steel, window(BADGE, -1.17, -0.85, 1.82, 2.24))
    # The tongs. They must be clicked twice before use.
    m.tube([(0.36, 1.26, -0.04, 0.2), (0.7, 1.06, 0.02, 0.19)], plaid, 6)
    m.tube([(0.66, 1.08, 0.02, 0.12), (0.84, 0.98, 0.12, 0.12), (0.86, 1.08, 0.38, 0.08)], burnt, 5, caps="")
    m.fist((0.86, 1.12, 0.46), 1, burnt)
    for x in (-1, 1):
        m.tube([(0.87, 1.02, 0.5, 0.025), (0.87 + 0.1 * x, 1.4, 0.62, 0.03), (0.87 + 0.13 * x, 1.6, 0.68, 0.05), (0.87 + 0.04 * x, 1.7, 0.7, 0.03)],
               steel, 3, 0.8)
    return m


def short_order_cook():
    """The Cook. Most of the height is hat, and the rest is temper."""
    m = Model()
    p = m.paint
    flush, jacket, fold = (220, 148, 116), (238, 234, 226), (204, 200, 198)
    red, iron, steel, wood, hair, clog = (198, 44, 50), (58, 58, 70), (176, 182, 192), (120, 72, 46), (70, 58, 62), (44, 38, 50)
    rose = (204, 96, 84)

    p.on(FACE, flush)
    p.oval(64, 104, 46, 26, (186, 122, 100))
    for x in (-1, 1): p.oval(64 + 44 * x, 72, 12, 10, rose)
    # Every tooth on show.
    p.mouth([(28, 82), (46, 78), (64, 82), (82, 78), (100, 82), (102, 98), (92, 111), (64, 115), (36, 111), (26, 98)])
    teeth(p, [(30, 85, 95), (41, 82, 95), (52, 83, 96), (64, 86, 96), (76, 83, 96), (87, 82, 95), (98, 85, 95)])
    teeth(p, [(33, 99, 106), (44, 99, 109), (54, 99, 111), (64, 99, 111), (74, 99, 111), (84, 99, 109), (95, 99, 106)])
    for x in (-1, 1): p.line([(64 + 24 * x, 66), (64 + 42 * x, 76), (64 + 44 * x, 90)], 3)
    for x, y in ((14, 54), (113, 60)):
        p.oval(x, y, 4, 6, (150, 206, 226), 1)
    p.on(FRONT, jacket)
    p.line([(44, 0), (50, 40), (50, 128)], 3)
    for y in (34, 58, 82, 106):
        for x in (38, 74): p.oval(x, y, 4.5, 4.5, red, 2)
    for x, y, size in ((92, 72, 7), (100, 86, 4), (22, 92, 5), (86, 96, 3)): p.oval(x, y, size, size * 0.8, (190, 92, 46))
    p.on(BACK, jacket)
    for row in range(16):
        for column in range(16):
            if (row + column) % 2: p.poly([(column * 8, row * 8), (column * 8 + 8, row * 8), (column * 8 + 8, row * 8 + 8), (column * 8, row * 8 + 8)], clog)
    draw_eyes(p, [(20, 38), (12, 38)], (flush, 26, 8), sizes=(7, 9))

    check = window(BACK, -0.64, 0.64, -0.6, 0.68)
    for x in (-1, 1):
        m.tube([(0.21 * x, 0.46, 0.02, 0.25), (0.25 * x, 0.28, 0.02, 0.2), (0.25 * x, 0.09, 0.0, 0.16)], check, 6, caps="")
        m.tube([(0.24 * x, 0.1, -0.13, 0.09), (0.24 * x, 0.075, 0.04, 0.13), (0.28 * x, 0.075, 0.24, 0.15), (0.29 * x, 0.06, 0.33, 0.07)],
               clog, 5, 0.65, caps="ab")
    m.stack([(0.35, 0.49, 0.41, 0.03), (0.44, 0.5, 0.43, 0.04), (0.58, 0.5, 0.43, 0.05), (0.78, 0.43, 0.34, 0.02), (0.94, 0.2, 0.17, 0.0)], 10,
            window(FRONT, -0.5, 0.5, 0.35, 0.94), color=jacket, caps="a")
    m.stack([(0.8, 0.3, 0.27, 0.06), (0.88, 0.36, 0.33, 0.07), (0.97, 0.24, 0.22, 0.08)], 8, color=red, caps="")
    for x in (-1, 1): m.tube([(0.0, 0.86, 0.38, 0.05), (0.1 * x, 0.72, 0.5, 0.055), (0.13 * x, 0.62, 0.52, 0.004)], red, 4)

    m.stack([(0.88, 0.2, 0.17, 0.18), (0.96, 0.38, 0.32, 0.17), (1.12, 0.44, 0.37, 0.13), (1.32, 0.4, 0.34, 0.09), (1.46, 0.34, 0.3, 0.06)], 10,
            window(FACE, -0.44, 0.44, 0.88, 1.6), color=flush, caps="a")
    for x in (-1, 1):
        m.eye((0.13 * x, 1.3, 0.4), (0.125, 0.14), int(x > 0), -8, 10 * x)
        m.tube([(0.02 * x, 1.345, 0.5, 0.03), (0.15 * x, 1.44, 0.45, 0.05), (0.31 * x, 1.49, 0.33, 0.012)], hair, 4)
        m.ball((0.4 * x, 1.2, -0.02), (0.07, 0.15, 0.18), hair, 3, 4)
        m.ball((0.45 * x, 1.18, 0.12), (0.06, 0.1, 0.05), flush, 3, 4)
    m.ball((0, 1.17, 0.52), (0.11, 0.1, 0.11), rose, 4, 6)

    # The toque leans under its own importance.
    m.stack([(1.4, 0.37, 0.34, 0.05), (1.6, 0.37, 0.34, 0.03)], 10, color=jacket, caps="")
    pleats = [m.paint.swatch(c) for c in (jacket, fold)]
    rings = [[(lean + cos(2 * pi * k / 10) * r, y, z + sin(2 * pi * k / 10) * r * 0.92) for k in range(10)]
             for y, r, lean, z in ((1.58, 0.34, 0, 0.03), (1.82, 0.46, 0.02, 0.0), (2.06, 0.56, 0.06, -0.03), (2.24, 0.44, 0.09, -0.05), (2.3, 0.16, 0.1, -0.05))]
    m.loft(rings, 10, lambda n, c: lambda q: pleats[n // 2 % 2 if n < 80 else 0], caps="b")
    # An order, waiting.
    p.on(BADGE, (244, 224, 150))
    p.line([(1, 1), (63, 1), (63, 63), (1, 63), (1, 1)], 4)
    for y, end in ((16, 50), (28, 42), (40, 52)): p.line([(12, y), (end, y)], 5)
    m.turn((-0.17, 1.55, 0.36), 6, -26, 10)
    m.slab([(-0.27, 1.44), (-0.07, 1.44), (-0.07, 1.74), (-0.27, 1.74)], 0.37, 0.012, CREAM, window(BADGE, -0.27, -0.07, 1.44, 1.74))
    m.turns.pop()

    # A pan, with breakfast still in it.
    m.tube([(-0.32, 0.78, 0.0, 0.17), (-0.66, 0.66, 0.06, 0.16), (-0.8, 0.84, 0.2, 0.13)], [jacket, fold], 6)
    m.fist((-0.82, 0.98, 0.26), -1, flush)
    m.tube([(-0.81, 0.8, 0.31, 0.035), (-0.86, 1.3, 0.33, 0.035)], wood, 5, caps="ab")
    m.turn((-0.9, 1.56, 0.32), 78, 0, 0)
    m.stack_at(-0.9, [(1.5, 0.22, 0.22, 0.32), (1.6, 0.31, 0.31, 0.32), (1.54, 0.22, 0.22, 0.32)], 8, iron)
    m.stack_at(-0.92, [(1.54, 0.16, 0.13, 0.31), (1.575, 0.12, 0.1, 0.31)], 6, CREAM)
    m.ball((-0.9, 1.58, 0.31), (0.06, 0.04, 0.06), (244, 176, 44), 3, 5)
    m.turns.pop()
    # And a cleaver.
    m.tube([(0.32, 0.78, 0.0, 0.17), (0.66, 0.66, 0.06, 0.16), (0.78, 0.8, 0.24, 0.13)], [jacket, fold], 6)
    m.fist((0.8, 0.94, 0.32), 1, flush)
    m.tube([(0.79, 0.76, 0.37, 0.04), (0.82, 1.14, 0.38, 0.035)], wood, 5, caps="ab")
    m.slab([(0.76, 1.12), (0.94, 1.12), (1.06, 1.18), (1.08, 1.56), (0.78, 1.58)], 0.38, 0.02, steel)
    m.slab([(1.0, 1.15), (1.06, 1.18), (1.08, 1.56), (1.02, 1.565)], 0.38, 0.024, CREAM)
    return m


def write(name, model):
    out = Writer()
    low = min(row[0][1] for row in model.rows)
    pos = [(x, y - low, z) for (x, y, z), _, _ in model.rows]
    attributes = {"POSITION": out.rows(pos, 5126, "VEC3", 34962),
                  "TEXCOORD_0": out.rows([row[1] for row in model.rows], 5126, "VEC2", 34962),
                  "COLOR_0": out.rows([(row[2],) * 3 + (255,) for row in model.rows], 5121, "VEC4", 34962, normalized=True)}
    indices = out.rows(model.index, 5123, "SCALAR", 34963)
    slug = f"enemy_{name}"
    image = out.view(model.paint.png())
    out.bin += b"\0" * (-len(out.bin) % 4)
    text = json.dumps({
        "asset": {"version": "2.0", "generator": "tools/build_crowd.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"name": slug, "mesh": 0}],
        "materials": [{"name": slug, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1}}],
        "textures": [{"source": 0, "sampler": 0}], "images": [{"name": slug, "mimeType": "image/png", "bufferView": image}],
        "samplers": [{"magFilter": 9728, "minFilter": 9728, "wrapS": 33071, "wrapT": 33071}],
        "meshes": [{"name": slug, "primitives": [{"attributes": attributes, "indices": indices, "material": 0}]}],
        "bufferViews": out.views, "accessors": out.accessors, "buffers": [{"byteLength": len(out.bin)}],
    }, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    (OUT / f"{slug}.glb").write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin)) + struct.pack("<I4s", len(text), b"JSON") + text
        + struct.pack("<I4s", len(out.bin), b"BIN\0") + out.bin)
    size = [(round(min(c), 2), round(max(c), 2)) for c in zip(*pos)]
    print(f"{slug}.glb: {len(model.index) // 3} triangles, {len(pos)} vertices, {size} m")


if __name__ == "__main__":
    write("sticky_kid", sticky_kid())
    write("karen", karen())
    write("karen_lunge", karen(True))
    write("ballpark_fan", ballpark_fan())
    write("gym_bro", gym_bro())
    write("grillmaster", grillmaster())
    write("short_order_cook", short_order_cook())
