#!/usr/bin/env python3
"""Build the park's texture sheet. Standard library only.

Writes wiener-wizard-3d/arena/tiles.png, 32 square tiles of 128 px in 8 columns. Godot
imports it as a texture array, so layer = row * 8 + column. The order matches the enum in
arena/tiles.gd. Colours are few and edges are hard, with ordered dither for in-between
tones. Alpha says how much of the mesh colour a texel takes: 1 for neutral paint and 0
for a colour of its own. In TUFTS alpha cuts the shape out instead. Edit, rerun, and
check the result with tests/park_preview.gd.
"""

from math import atan2, cos, floor, hypot, pi, sin
from pathlib import Path
import random
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "wiener-wizard-3d" / "arena" / "tiles.png"
SIZE, COLUMNS, ROWS = 128, 8, 4
NAMES = """GRASS DIRT PLANK PAVE STRIPE BOARD CLOVER GRAVEL PAINTED GRAIN CANVAS LEAF BARK METAL
STONE GLOW SHINGLE STRAW CRATE SIGNS POSTER_DOG POSTER_HAT POSTER_TOP POSTER_COOK GAUGE
MEDALLION TUFTS CORRUGATED ROCK COBBLE BUNTING PLAIN""".split()
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
INK, CREAM, RED, TEAL = (43, 26, 46), (246, 226, 172), (204, 62, 46), (24, 142, 152)
GOLD, PLUM, BUN, SAUSAGE = (240, 170, 40), (122, 62, 156), (222, 152, 78), (190, 74, 52)
FONT = {
    "A": "0E11111F111111", "B": "1E11111E11111E", "C": "0E11101010110E", "D": "1E11111111111E",
    "E": "1F10101E10101F", "G": "0E11101713110F", "H": "1111111F111111", "I": "0E04040404040E",
    "K": "11121418141211", "L": "1010101010101F", "M": "111B1515111111", "N": "11191513111111",
    "O": "0E11111111110E", "P": "1E11111E101010", "R": "1E11111E141211", "S": "0F10100E01011E",
    "T": "1F040404040404", "U": "1111111111110E", "W": "11111115151B11", "Z": "1F01020408101F",
    "0": "0E11131519110E", "1": "040C040404040E", "2": "0E11010204081F", "5": "1F101E0101110E",
    "7": "1F010204040404", " ": "00000000000000", "!": "04040404040004",
}


def gray(v, a=1.0):
    return (v * 255, v * 255, v * 255, a)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Tile:
    """One tile, wrapping at its edges unless told otherwise. y runs down."""

    def __init__(self, seed, base=(255, 255, 255, 1.0)):
        self.rng = random.Random(seed)
        self.px = [tuple(base) if len(base) == 4 else (*base, 0.0)] * (SIZE * SIZE)
        self.wrap = True
        self.region = (0, 0, SIZE, SIZE)

    def put(self, x, y, color):
        x, y = floor(x), floor(y)
        if self.wrap: x, y = x % SIZE, y % SIZE
        else:
            left, top, wide, high = self.region
            if not (0 <= x < wide and 0 <= y < high): return
            x, y = x + left, y + top
        self.px[y * SIZE + x] = color if len(color) == 4 else (*color, 0.0)

    def get(self, x, y):
        return self.px[(floor(y) % SIZE) * SIZE + floor(x) % SIZE]

    def scale(self, x, y, by):
        r, g, b, a = self.get(x, y)
        self.put(x, y, (min(255, r * by), min(255, g * by), min(255, b * by), a))

    def each(self, paint):
        for y in range(SIZE):
            for x in range(SIZE): self.px[y * SIZE + x] = paint(x, y)

    def noise(self, cells):
        """Smooth noise in 0..1 that repeats with the tile."""
        grid = [[self.rng.random() for _ in range(cells)] for _ in range(cells)]

        def at(x, y):
            u, v = x / SIZE * cells, y / SIZE * cells
            i, j = floor(u), floor(v)
            s, t = u - i, v - j
            s, t = s * s * (3 - 2 * s), t * t * (3 - 2 * t)
            a = grid[j % cells][i % cells] * (1 - s) + grid[j % cells][(i + 1) % cells] * s
            b = grid[(j + 1) % cells][i % cells] * (1 - s) + grid[(j + 1) % cells][(i + 1) % cells] * s
            return a * (1 - t) + b * t
        return at

    def oval(self, x, y, rx, ry, color, line=0, ink=INK):
        if line: self.oval(x, y, rx + line, ry + line, ink)
        for j in range(floor(y - ry), floor(y + ry) + 2):
            for i in range(floor(x - rx), floor(x + rx) + 2):
                if ((i + 0.5 - x) / rx) ** 2 + ((j + 0.5 - y) / ry) ** 2 <= 1: self.put(i, j, color)

    def poly(self, points, color):
        xs, ys = [p[0] for p in points], [p[1] for p in points]
        for j in range(floor(min(ys)), floor(max(ys)) + 1):
            for i in range(floor(min(xs)), floor(max(xs)) + 1):
                x, y, hit = i + 0.5, j + 0.5, False
                for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
                    if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay): hit = not hit
                if hit: self.put(i, j, color)

    def rect(self, x, y, wide, high, color):
        for j in range(high):
            for i in range(wide): self.put(x + i, y + j, color)

    def line(self, points, width, color):
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            steps = max(1, int(hypot(bx - ax, by - ay) * 2))
            for k in range(steps + 1):
                x, y = ax + (bx - ax) * k / steps, ay + (by - ay) * k / steps
                if width <= 1: self.put(x, y, color)
                else: self.oval(x, y, width / 2, width / 2, color)

    def text(self, words, x, y, scale, color, shadow=None):
        if shadow: self.text(words, x + 1, y + 1, scale, shadow)
        for letter in words:
            for row in range(7):
                bits = int(FONT[letter][row * 2:row * 2 + 2], 16)
                for column in range(5):
                    if bits >> (4 - column) & 1:
                        self.rect(x + column * scale, y + row * scale, scale, scale, color)
            x += 6 * scale


def tone(v, x, y, steps):
    """Pick from a list of tones, dithering between neighbours."""
    v = max(0.0, min(0.999, v)) * (len(steps) - 1)
    low = floor(v)
    # Narrow the dither so most of each tone stays flat.
    part = (v - low - 0.5) * 2.2 + 0.5
    return steps[low + (part > (BAYER[y % 4 * 4 + x % 4] + 0.5) / 16)]


def grass(seed, flowers):
    t = Tile(seed)
    broad, fine = t.noise(4), t.noise(16)
    t.each(lambda x, y: gray(tone(broad(x, y) * 0.65 + fine(x, y) * 0.35, x, y, [0.80, 0.86, 0.91, 0.95])))
    for _ in range(330):
        x, y, high = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.randint(2, 5)
        lean = t.rng.choice([-1, 0, 0, 1])
        t.put(x, y, gray(0.66))
        for k in range(1, high): t.put(x + (lean if k > high / 2 else 0), y - k, gray(0.84 + 0.16 * k / high))
    for _ in range(9 if flowers else 4):  # Clumps with a dark root.
        x, y = t.rng.randrange(SIZE), t.rng.randrange(SIZE)
        t.oval(x, y, 5, 2, gray(0.70))
        for k in range(9):
            for j in range(t.rng.randint(4, 8)): t.put(x - 4 + k + (k - 4) * j // 9, y - j, gray(0.80 + 0.03 * j))
    if flowers:
        for _ in range(16):
            x, y = t.rng.randrange(SIZE), t.rng.randrange(SIZE)
            hue = t.rng.choice([(250, 240, 205), (250, 240, 205), (244, 196, 84), (226, 130, 120)])
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]: t.put(x + dx, y + dy, hue)
            t.put(x, y, GOLD)
            t.put(x, y + 2, gray(0.62))
    return t


def dirt(seed, rough):
    t = Tile(seed)
    broad, fine = t.noise(5), t.noise(18)
    shades = [(170, 104, 60), (186, 117, 68), (200, 130, 76), (211, 142, 86)]
    if rough: shades = [mix(c, (138, 98, 78), 0.28) for c in shades]
    t.each(lambda x, y: (*tone(broad(x, y) * 0.6 + fine(x, y) * 0.4, x, y, shades), 0.0))
    for _ in range(120): t.put(t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.choice([(150, 90, 54), (226, 162, 106)]))
    for _ in range(46 if rough else 17):  # Stones with a lit top and a cast shadow.
        x, y, rx = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.choice([1.4, 2, 2, 3.2])
        t.oval(x + 0.7, y + 0.9, rx, rx * 0.7, (128, 74, 52))
        stone = t.rng.choice([(186, 146, 118), (170, 132, 120), (206, 160, 116)])
        t.oval(x, y, rx, rx * 0.7, stone)
        t.oval(x - 0.4, y - 0.6, rx * 0.55, rx * 0.3, mix(stone, (255, 236, 200), 0.45))
    for _ in range(3 if rough else 5):  # Dry cracks.
        x, y, way = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.random() * 6.28
        for _ in range(t.rng.randint(9, 18)):
            t.put(x, y, (146, 86, 54))
            way += t.rng.uniform(-0.6, 0.6)
            x, y = x + cos(way), y + sin(way)
    for _ in range(12):  # Straw.
        x, y, way = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.random() * 6.28
        t.line([(x, y), (x + cos(way) * 5, y + sin(way) * 5)], 1, (232, 186, 104))
    return t


def planks():
    """Metre-wide boards across the route, with staggered butt joints."""
    t = Tile(3)
    ripple, wear = t.noise(9), t.noise(4)
    woods = [(186, 113, 62), (170, 100, 56), (197, 124, 70), (178, 108, 64), (162, 96, 58)]

    def paint(x, y):
        board, inner = y // 16, y % 16
        joint = (x + board * 53) % SIZE
        if inner == 0 or joint == 0: return (*(74, 38, 36), 0.0)
        wood = woods[(board * 3 + (joint > 0) + board // 5) % 5]
        streak = sin((inner + ripple(x, y) * 7 + board * 3) * 1.9 + ripple(x, board * 16) * 5)
        c = mix(wood, (120, 68, 44), 0.24) if streak > 0.62 else mix(wood, (232, 168, 104), 0.14) if streak < -0.7 else wood
        if inner == 1: c = mix(c, (244, 188, 124), 0.42)
        if inner == 15 or joint == SIZE - 1: c = mix(c, (92, 48, 40), 0.42)
        if wear(x, y) > 0.72 and (x + y) % 2: c = mix(c, (214, 162, 116), 0.3)
        return (*c, 0.0)
    t.each(paint)
    for board in range(8):
        joint = -board * 53
        for x in [joint - 5, joint + 5]:
            for y in [4, 11]:
                t.put(x, board * 16 + y, (70, 40, 42))
                t.put(x, board * 16 + y - 1, (232, 176, 124))
        if board % 3 == 0:
            x = t.rng.randrange(20, 100)
            t.oval(x, board * 16 + 8, 4, 2.5, (128, 72, 46))
            t.oval(x, board * 16 + 8, 2, 1.2, (88, 48, 40))
    return t


def slabs(t, rows, high, stones, seam, bevel=0.20, chips=20):
    """Courses of cut stone. Each row lists the x of its seams."""
    grain, stain = t.noise(20), t.noise(4)
    pick = {}
    for r, cuts in enumerate(rows):
        for k in range(len(cuts)): pick[r, k] = stones[(k * 2 + r * 3 + t.rng.randrange(2)) % len(stones)]

    def paint(x, y):
        r = y // high
        cuts, inner = rows[r], y % high
        k = max((i for i, c in enumerate(cuts) if c <= x), default=len(cuts) - 1)
        left = (x - cuts[k]) % SIZE
        right = (cuts[(k + 1) % len(cuts)] - x) % SIZE or SIZE
        corner = (left < 3 or right < 2) and (inner < 3 or inner > high - 2)
        if inner < 2 or left < 2 or corner: return (*mix(seam, (84, 78, 62), 0.45 * (stain(x, y) > 0.6)), 0.0)
        c = pick[r, k]
        v = grain(x, y)
        if v > 0.74: c = mix(c, (232, 206, 180), 0.13)
        elif v < 0.24: c = mix(c, seam, 0.15)
        if stain(x, y) < 0.3 and (x + y) % 2: c = mix(c, seam, 0.12)
        if inner == 2 or left == 2: c = mix(c, (255, 232, 200), bevel)
        elif inner == high - 1 or right == 1: c = mix(c, seam, 0.42)
        return (*c, 0.0)
    t.each(paint)
    for _ in range(chips):
        x, y = t.rng.randrange(SIZE), t.rng.randrange(SIZE)
        t.scale(x, y, 0.8)
        t.scale(x + 1, y, 0.8)
        t.scale(x, y - 1, 1.1)
    for _ in range(4):  # A few cracked slabs.
        x, y, way = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.random() * 6.28
        for _ in range(16):
            t.scale(x, y, 0.72)
            way += t.rng.uniform(-0.5, 0.5)
            x, y = x + cos(way), y + sin(way)
    return t


def pave():
    stones = [(142, 108, 104), (156, 120, 100), (130, 102, 118), (162, 126, 98), (138, 102, 112)]
    return slabs(Tile(4), [[0, 44, 96], [22, 64, 108], [8, 60, 84], [30, 74, 118]], 32, stones, (66, 47, 72))


def cobble():
    stones = [(150, 122, 112), (134, 110, 118), (166, 134, 106), (124, 102, 112)]
    rows = [[(k * 16 + (r % 2) * 8) % SIZE for k in range(8)] for r in range(8)]
    return slabs(Tile(29), [sorted(r) for r in rows], 16, stones, (64, 46, 70), 0.24, 8)


def boards():
    """Painted hoarding, two metres to a board with a rail every eight. y is up the wall."""
    t = Tile(5)
    streak, chip = t.noise(12), t.noise(22)

    def paint(x, y):
        board, inner = x // 32, x % 32
        if y < 4: return gray([0.36, 0.62, 0.55, 0.40][y])
        if y in (4, 127): return gray(0.60)
        if inner == 0: return gray(0.40)
        v = [1.0, 0.92, 0.97, 0.89][board]
        if inner == 1: v += 0.05
        if inner == 31: v -= 0.12
        if inner == 16: v -= 0.05  # Tongue and groove.
        if sin(x * 1.7 + streak(x, y / 6) * 9) > 0.86: v -= 0.05
        if chip(x, y) + 0.12 * (y < 18) > 0.93: return (168, 116, 78, 0.35)
        if streak(x, y / 5) > 0.76 and (x + y) % 2: v -= 0.07
        return gray(min(1.0, v))
    t.each(paint)
    for x in range(0, SIZE, 32):
        for dx in (5, 26):
            for y in (9, 122):
                t.put(x + dx, y, gray(0.35))
                t.put(x + dx, y + 1, gray(1.0))
    return t


def painted():
    t = Tile(8)
    a, b = t.noise(6), t.noise(26)
    t.each(lambda x, y: gray(tone(a(x, y) * 0.7 + b(x, y) * 0.3, x, y, [0.88, 0.94, 0.97, 1.0])))
    for _ in range(26):
        x, y = t.rng.randrange(SIZE), t.rng.randrange(SIZE)
        for k in range(t.rng.randint(2, 6)): t.put(x + k // 3, y + k, gray(0.80))
    for _ in range(12): t.oval(t.rng.randrange(SIZE), t.rng.randrange(SIZE), 1.6, 1.2, (*(150, 112, 92), 0.5))
    return t


def grain():
    t = Tile(9)
    ripple = t.noise(6)

    def paint(x, y):
        board, inner = x // 16, x % 16
        if inner == 0: return gray(0.52)
        s = sin((inner + ripple(x, y) * 6) * 1.7 + board * 2)
        v = [0.94, 0.86, 1.0, 0.90][board % 4] - (0.13 if s > 0.6 else 0) + (0.05 if inner == 1 else 0)
        return gray(min(1, v if inner != 15 else v - 0.12))
    t.each(paint)
    for board in range(8):
        y = t.rng.randrange(SIZE)
        t.oval(board * 16 + 8, y, 2.4, 4, gray(0.66))
        t.oval(board * 16 + 8, y, 1.2, 2, gray(0.50))
    return t


def canvas():
    """Tent cloth: soft folds, a stitched seam each metre and weather near the hem."""
    t = Tile(10)
    stain = t.noise(7)

    def paint(x, y):
        fold = 0.5 + 0.5 * sin(x / SIZE * 2 * pi * 4 + 0.8 * sin(y / SIZE * 2 * pi))
        v = tone(fold * 0.75 + stain(x, y) * 0.25, x, y, [0.80, 0.89, 0.95, 1.0])
        if x % 32 == 0: v = 0.70
        if x % 32 in (2, 30) and y % 4 < 2: v -= 0.12
        return gray(v)
    t.each(paint)
    return t


def leaves():
    t = Tile(11, gray(0.55))
    for layer, (low, high) in enumerate([(0.58, 0.70), (0.70, 0.84), (0.82, 1.0)]):
        for _ in range([170, 150, 90][layer]):
            x, y, v = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.uniform(low, high)
            way = t.rng.choice([-1, 1])
            t.oval(x + 1, y + 1.6, 4.2, 3.0, gray(low * 0.80))
            t.oval(x, y, 4.0, 2.7, gray(v))
            t.oval(x - way, y - 1, 2.0, 1.0, gray(min(1, v * 1.12)))
            for k in range(-2, 3): t.scale(x + k, y + k * way * 0.5, 0.88)
    return t


def bark():
    t = Tile(12)
    n, m = t.noise(8), t.noise(20)

    def paint(x, y):
        s = sin(x / SIZE * 2 * pi * 11 + n(x, y / 3) * 9)
        v = 0.94 if s > 0.35 else 0.76 if s > -0.55 else 0.52
        return gray(v - 0.10 * (m(x, y) > 0.68))
    t.each(paint)
    return t


def metal(corrugated=False):
    t = Tile(27 if corrugated else 13)
    rust = t.noise(9)

    def paint(x, y):
        if corrugated:
            v = [0.62, 0.78, 0.92, 1.0, 1.0, 0.90, 0.78, 0.66][x % 8]
            if y % 64 == 0: v = 0.45
        else:
            v = tone(rust(x, y), x, y, [0.86, 0.93, 0.98])
            if x % 64 == 0 or y % 64 == 0: v = 0.52
            elif x % 64 == 1 or y % 64 == 1: v = 1.0
        if rust(x, y / 2) > (0.80 if corrugated else 0.90): return (v * 215, v * 160, v * 135, 0.75)
        return gray(v)
    t.each(paint)
    if not corrugated:
        for x in range(0, SIZE, 64):
            for y in range(0, SIZE, 64):
                for k in range(6, 64, 13):
                    for a, b in [(k, 5), (k, 60), (5, k), (60, k)]:
                        t.put(x + a, y + b, gray(1.0))
                        t.put(x + a + 1, y + b + 1, gray(0.55))
    return t


def neutral(source):
    """Drain a tile of colour so the mesh can tint it."""
    top = max(sum(p[:3]) for p in source.px)
    source.px = [gray(0.42 + 0.58 * (sum(p[:3]) / top) ** 1.4) for p in source.px]
    return source


def shingles():
    t = Tile(16, gray(0.5))
    for row in range(8, -1, -1):
        for k in range(8):
            x, y = k * 16 + 8 * (row % 2) + 8, row * 16
            v = t.rng.choice([0.82, 0.9, 0.96])
            for j in range(18):
                half = 7.5 if j < 10 else 7.5 * (1 - ((j - 10) / 8) ** 2) ** 0.5
                for i in range(floor(-half), floor(half) + 1):
                    edge = j > 14 or abs(i) > half - 1.3
                    t.put(x + i, y + j, gray(0.58 if edge else v + 0.06 if j < 4 else v))
    return t


def straw():
    t = Tile(17, gray(0.66))
    for k in range(900):
        x, y = t.rng.randrange(SIZE), t.rng.randrange(SIZE)
        rise = t.rng.uniform(-1.5, 1.5)
        t.line([(x, y), (x + t.rng.randint(5, 12), y + rise)], 1, gray(t.rng.choice([0.70, 0.80, 0.90, 1.0])))
    return t


def crate():
    t = grain()
    t.wrap = False
    for color, inset in [(gray(0.40), 0), (gray(0.96), 2)]:
        for a, b in [((13, 13), (115, 115))]: t.line([a, b], 20 - inset * 2, color)
        t.rect(0, 0, SIZE, 18 - inset, color)
        t.rect(0, SIZE - 18 + inset, SIZE, 18 - inset, color)
        t.rect(0, 0, 18 - inset, SIZE, color)
        t.rect(SIZE - 18 + inset, 0, 18 - inset, SIZE, color)
    for x in (8, 119):
        for y in (8, 64, 119): t.oval(x, y, 2, 2, gray(0.45))
    return t


def signs():
    """Eight lettered boards, 128 by 16. arena/paint.gd picks a row."""
    t = Tile(18)
    words = ["HOT DOGS", "POPCORN", "PRETZELS", "COLD SODA", "DONUTS", "SNO CONES", "TICKETS", "PRIZES"]
    hues = [RED, TEAL, PLUM, (30, 96, 140), (190, 70, 110), (36, 120, 160), RED, (70, 120, 52)]
    for k, (word, hue) in enumerate(zip(words, hues)):
        t.rect(0, k * 16, SIZE, 16, (*hue, 0.0))
        t.rect(0, k * 16, SIZE, 1, GOLD)
        t.rect(0, k * 16 + 15, SIZE, 1, GOLD)
        t.text(word, (SIZE - len(word) * 12) // 2 + 1, k * 16 + 1, 2, CREAM, mix(hue, INK, 0.7))
    return t


def poster(seed, back, rays, title, footer, draw):
    """A bill three metres by four, so shapes are drawn a third too wide."""
    t = Tile(seed, CREAM)
    t.wrap = False
    age = t.noise(9)

    def paint(x, y):
        if min(x, 127 - x) < 6 or min(y, 127 - y) < 5: return (*CREAM, 0.0)
        ray = floor(atan2(y - 62, (x - 64) * 0.75) / (2 * pi) * 20) % 2
        return (*(rays if ray else back), 0.0)
    t.each(paint)
    draw(t)
    for top, words, size in [(5, title, 2), (103, footer, 2)]:
        t.rect(6, top, 116, 19, INK)
        t.text(words, (SIZE - len(words) * 6 * size) // 2 + 1, top + 3, size, GOLD if top < 50 else CREAM)
    for y in range(SIZE):
        for x in range(SIZE):
            v = age(x, y)
            if v > 0.78 and (x + y) % 2: t.scale(x, y, 0.86)
            if v < 0.2: t.scale(x, y, 1.06)
            if abs(x - 64) < 1 or abs(y - 64) < 1: t.scale(x, y, 0.90)  # Folds.
    for x, y in [(3, 3), (124, 3), (3, 124), (124, 124)]: t.oval(x, y, 2, 1.6, (110, 84, 88))
    return t


def dog_art(t):
    t.oval(64, 70, 50, 19, BUN, 2)
    t.oval(64, 66, 54, 10, SAUSAGE, 2)
    t.oval(52, 62, 30, 2.4, (232, 126, 88))
    t.oval(64, 79, 45, 9, mix(BUN, (255, 230, 170), 0.35))
    t.line([(18 + k * 4, 66 + (4 if k % 2 else -4)) for k in range(24)], 4, GOLD)
    for x, y in [(24, 40), (64, 34), (104, 40)]:
        t.line([(x + 4 * sin(k), y + k * 2) for k in range(7)], 3, CREAM)


def hat_art(t):
    t.poly([(64, 24), (34, 84), (96, 84)], INK)
    t.poly([(64, 29), (38, 81), (91, 81)], PLUM)
    t.poly([(64, 29), (74, 81), (91, 81)], mix(PLUM, INK, 0.35))
    t.oval(64, 85, 46, 9, mix(PLUM, INK, 0.2), 2)
    t.rect(38, 72, 53, 8, GOLD)
    t.rect(58, 70, 14, 12, INK)
    t.rect(61, 73, 8, 6, CREAM)
    for x, y, r in [(26, 42, 9), (104, 50, 11), (66, 52, 7)]: star(t, x, y, r, GOLD)


def star(t, x, y, r, color, squash=0.75):
    points = []
    for k in range(10):
        a, size = k * pi / 5, r if k % 2 == 0 else r * 0.45
        points.append((x + sin(a) * size / squash, y - cos(a) * size))
    t.poly(points, color)


def top_art(t):
    t.rect(26, 68, 76, 30, INK)
    for k in range(9): t.rect(28 + k * 8, 68, 8, 28, CREAM if k % 2 else RED)
    t.poly([(64, 32), (14, 70), (114, 70)], INK)
    for k in range(8):
        t.poly([(64, 36), (19 + k * 11.2, 68), (30.2 + k * 11.2, 68)], RED if k % 2 else CREAM)
    t.poly([(52, 98), (64, 70), (76, 98)], INK)
    t.line([(64, 34), (64, 26)], 2, INK)
    t.poly([(64, 26), (84, 29), (64, 33)], TEAL)


def cook_art(t):
    t.oval(64, 78, 30, 22, (222, 160, 120), 2)
    for x in (42, 64, 86): t.oval(x, 40, 19, 13, (244, 236, 220), 2)
    t.rect(38, 42, 53, 18, (244, 236, 220))
    t.rect(38, 57, 53, 4, INK)
    for x in (50, 78):
        t.oval(x, 72, 6, 4, CREAM, 1)
        t.oval(x + (2 if x < 64 else -2), 73, 2, 2.4, RED)
        t.line([(x - 9, 64 if x < 64 else 68), (x + 9, 68 if x < 64 else 64)], 3, INK)
    t.oval(52, 84, 14, 5, (70, 40, 38))
    t.oval(76, 84, 14, 5, (70, 40, 38))
    t.oval(64, 78, 7, 5, (204, 110, 90), 1)


def gauge():
    """Left quarter: the high striker's scale. Right: prize shelves, a target and a door."""
    t = Tile(24, INK)
    t.wrap = False
    t.region = (0, 0, 32, SIZE)
    marks = ["200", "175", "150", "125", "100", "75", "50", "25"]
    for k, mark in enumerate(marks):
        hue = [RED, GOLD, CREAM][k % 3] if k else GOLD
        t.rect(1, k * 16 + 1, 30, 14, hue)
        t.rect(1, k * 16 + 12, 30, 3, mix(hue, INK, 0.25))
        t.text(mark, 16 - len(mark) * 3, k * 16 + 4, 1, INK)
    t.region = (32, 0, 96, 64)
    t.rect(0, 0, 96, 64, (72, 40, 58))
    for row in range(2):
        for k in range(6):
            x, y = 8 + k * 16, 26 + row * 31
            hue = [(224, 122, 92), (92, 172, 176), (236, 186, 80), (168, 112, 190), (150, 176, 84)][(k * 2 + row) % 5]
            if (k + row) % 3 == 0:  # Bear.
                t.oval(x, y - 6, 6, 6, hue)
                t.oval(x - 4, y - 16, 2.4, 2.4, hue)
                t.oval(x + 4, y - 16, 2.4, 2.4, hue)
                t.oval(x, y - 12, 4.6, 4.2, mix(hue, CREAM, 0.3))
                t.put(x - 2, y - 13, INK)
                t.put(x + 1, y - 13, INK)
            elif (k + row) % 3 == 1:  # Bottle.
                t.rect(x - 3, y - 13, 7, 13, hue)
                t.rect(x - 1, y - 18, 3, 6, hue)
                t.rect(x - 3, y - 9, 7, 4, CREAM)
                t.rect(x - 1, y - 19, 3, 2, RED)
            else:  # Striped tub.
                for j in range(5): t.rect(x - 5 + j * 2, y - 11, 2, 11, CREAM if j % 2 else hue)
                t.oval(x, y - 12, 6, 3, (250, 226, 150))
        t.rect(0, 27 + row * 31, 96, 3, (176, 110, 64))
        t.rect(0, 30 + row * 31, 96, 1, INK)
    t.region = (32, 64, 64, 64)
    for r, hue in [(32, INK), (30, GOLD), (26, INK), (25, TEAL), (17, mix(TEAL, CREAM, 0.35))]: t.oval(32, 32, r, r, hue)
    star(t, 32, 33, 20, INK, 1)
    star(t, 32, 33, 17, CREAM, 1)
    star(t, 32, 33, 9, GOLD, 1)
    t.region = (96, 64, 32, 64)
    t.rect(0, 0, 32, 64, (92, 54, 46))
    for k in range(4): t.rect(2 + k * 7, 3, 6, 61, [(150, 92, 60), (138, 82, 56)][k % 2])
    for y in (12, 48): t.rect(1, y, 30, 5, (92, 54, 46))
    t.oval(26, 34, 2, 2, GOLD)
    return t


def medallion():
    """One quarter of the plaza's centrepiece. The shader mirrors it about both axes."""
    t = Tile(25)
    grit = t.noise(24)
    dark, pale, warm, cool = (74, 52, 78), (178, 146, 112), (156, 104, 88), (112, 104, 124)

    def paint(x, y):
        r, a = hypot(x + 0.5, y + 0.5), atan2(y + 0.5, x + 0.5)
        if r > 126: return (0, 0, 0, 1.0)  # Bare plaza. The shader reads alpha.
        c = pale
        point = 118 * (0.42 + 0.58 * abs(cos(2 * a)) ** 5)
        half = 94 * (0.40 + 0.60 * abs(sin(2 * a)) ** 5)
        if any(abs(r - edge) < 1.4 for edge in (20, 32, 104, 125)): c = dark
        elif r < 20: c = warm if floor(a / pi * 16) % 2 else pale
        elif r < 32: c = cool
        elif r > 104:
            c = [cool, warm][floor(a / pi * 32) % 2]
            if abs((a / pi * 32) % 1 - 0.5) > 0.46: c = dark
        elif abs(r - point) < 1.8 and r > 50 or abs(r - half) < 1.8 and r > 40 and point < half: c = dark
        elif r < point: c = warm if (a % (pi / 2)) < pi / 4 else mix(warm, pale, 0.45)
        elif r < half: c = cool if (a % (pi / 2)) < pi / 4 else mix(cool, pale, 0.45)
        elif floor(r) % 14 == 0 or abs((a * floor(r / 14 + 1) * 4 / pi) % 1 - 0.5) > 0.47: c = mix(pale, dark, 0.45)
        v = grit(x, y)
        if v > 0.72: c = mix(c, (240, 214, 180), 0.13)
        elif v < 0.26: c = mix(c, dark, 0.14)
        return (*c, 0.0)
    t.each(paint)
    return t


def tufts():
    """Sixteen 32 px cut-outs. Gray parts take the grass colour, the rest keep their own."""
    t = Tile(26, (200, 200, 200, 0.0))
    t.wrap = False
    for k in range(16):
        t.region = (k % 4 * 32, k // 4 * 32, 32, 32)
        row, seed = k // 4, t.rng.random
        blades = [15, 9, 13, 20][row]
        for b in range(blades):
            x = 16 + (b - blades / 2 + 0.5) * [1.5, 1.6, 1.3, 1.25][row] + seed() * 2 - 1
            high = [12, 9, 24, 17][row] * (0.6 + 0.5 * seed()) * (1 - 0.35 * abs(x - 16) / 14)
            lean, v = (x - 16) * 0.055 + seed() * 0.3 - 0.15, 0.74 + 0.26 * seed()
            for j in range(int(high)):
                at = x + lean * j * j / 10
                shade = v * (0.58 + 0.42 * j / high)
                t.put(at, 31 - j, gray(shade))
                if j < high * 0.55: t.put(at + 1, 31 - j, gray(shade * 0.86))
            if row == 2 and b % 3 == 0:  # Seed heads.
                for j in range(5): t.oval(x + lean * high * high / 10, 31 - high - j + 2, 1.2, 1, (236, 196, 112, 1.0))
        if row == 1:
            hue = [(252, 244, 220), (236, 92, 70), (176, 130, 222), (250, 200, 70)][k % 4]
            for x, y in [(8, 15), (16, 8), (24, 14), (13, 21)][:3 + k % 2]:
                for j in range(y, 32): t.put(x + (16 - x) * (j - y) / 40, j, gray(0.70))
                for a in range(6): t.oval(x + 2.6 * cos(a * pi / 3), y + 2.3 * sin(a * pi / 3), 1.5, 1.4, (*hue, 1.0))
                t.oval(x, y, 1.3, 1.3, (*(GOLD if k % 4 != 3 else (170, 92, 50)), 1.0))
    return t


def rock():
    t = Tile(28)
    a, b = t.noise(6), t.noise(17)
    t.each(lambda x, y: gray(tone(a(x, y) * 0.55 + b(x, y) * 0.45, x, y, [0.62, 0.78, 0.88, 1.0])))
    for _ in range(9):
        x, y, way = t.rng.randrange(SIZE), t.rng.randrange(SIZE), t.rng.random() * 6.28
        for _ in range(20):
            t.put(x, y, gray(0.55))
            t.put(x, y + 1, gray(1.0))
            way += t.rng.uniform(-0.7, 0.7)
            x, y = x + cos(way), y + sin(way)
    return t


def bunting():
    """Diamonds and dots for valances and friezes."""
    t = Tile(30)

    def paint(x, y):
        u, v = x % 32 - 15.5, y % 32 - 15.5
        if y % 32 in (0, 1, 30, 31): return (*GOLD, 0.0)
        if abs(u) + abs(v) < 5: return (*GOLD, 0.0)
        if abs(u) + abs(v) < 12: return (*CREAM, 0.0)
        return gray(0.94 if abs(u) + abs(v) > 13.5 else 0.5)
    t.each(paint)
    return t


def build():
    stone = [(150, 150, 150), (128, 128, 128), (170, 170, 170), (140, 140, 140)]
    rows = [sorted((k * 32 + (r % 2) * 16) % SIZE for k in range(4)) for r in range(8)]
    pink, amber = (226, 142, 116), (238, 186, 96)
    return [
        grass(1, False), dirt(2, False), planks(), pave(), painted(), boards(), grass(6, True), dirt(7, True),
        painted(), grain(), canvas(), leaves(), bark(), metal(), neutral(slabs(Tile(14), rows, 16, stone, (60, 60, 60))),
        Tile(15), shingles(), straw(), crate(), signs(),
        poster(20, amber, (246, 210, 130), "HOT DOGS", "2 TICKETS", dog_art),
        poster(21, (98, 168, 166), (134, 194, 180), "WIZARDS", "WELCOME!", hat_art),
        poster(22, (110, 176, 196), (150, 204, 206), "BIG TOP", "TONIGHT!", top_art),
        poster(23, pink, (240, 176, 136), "THE COOK", "LAST CALL", cook_art),
        gauge(), medallion(), tufts(), metal(True), rock(), cobble(), bunting(), Tile(31),
    ]


def png(path, tiles):
    wide, high = SIZE * COLUMNS, SIZE * ROWS
    raw = bytearray()
    for y in range(high):
        raw.append(0)
        for column in range(COLUMNS):
            tile = tiles[y // SIZE * COLUMNS + column]
            for r, g, b, a in tile.px[y % SIZE * SIZE:(y % SIZE + 1) * SIZE]:
                raw += bytes((round(max(0, min(255, r))), round(max(0, min(255, g))), round(max(0, min(255, b))), round(a * 255)))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", wide, high, 8, 6, 0, 0, 0)) +
                     chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    tiles = build()
    assert len(tiles) == len(NAMES) == COLUMNS * ROWS
    png(OUT, tiles)
    print(OUT, OUT.stat().st_size, "bytes")
