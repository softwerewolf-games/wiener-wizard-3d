"""Meshes and a small renderer for build_icons.py. Standard library only.

An Art is a list of parts, each a mesh inflated from a flat outline with a paint function worked out per
pixel. Outlines have y down, meshes have y up, and z points at the viewer.
"""

from math import ceil, cos, floor, hypot, radians, sin, sqrt
import struct
import zlib

from build_wizards import add, sub, unit

INK = (13, 8, 20)
RIM = 0.7  # Extra ink round the whole silhouette, in pixels of a 128 pixel icon.
EDGE = 4  # Clear pixels left round the picture, on the same scale.
KEY = unit((-0.5, 0.8, 0.65))
HALF = unit(add(KEY, (0, 0, 1)))


class Art:
    """Meshes with paint. gloss is the strength of the highlight on parts added next."""

    def __init__(self, gloss=0.35):
        self.parts, self.gloss = [], gloss

    def cushion(self, rings, z, deep, paint, line=9, step=4.5, soft=None, ink=INK):
        """Inflate a traced outline, holes and all. The ink is a flat sheet behind, the same width all round."""
        rings = [r if isinstance(r[0], (tuple, list)) else list(zip(r[::2], r[1::2])) for r in rings]
        grow = line * 0.55
        xs, ys = zip(*rings[0])
        x0, y0 = min(xs) - grow - step * 1.5, min(ys) - grow - step * 1.5
        wide, high = ceil((max(xs) + grow + step * 1.5 - x0) / step) + 1, ceil((max(ys) + grow + step * 1.5 - y0) / step) + 1
        field = distances(rings, x0, y0, wide, high, step, grow + step * 2)
        far = max(field)
        soft = min(soft or far, far)
        deep = min(deep, soft * 1.3)
        dome = [deep * sqrt(max(0, 1 - (1 - min(1, max(0, d) / soft)) ** 2)) for d in field]
        # Rounding off the ridge keeps the light from picking out the skeleton of the shape.
        for _ in range(3):
            dome = [h if d <= 0 else (4 * h + dome[i - 1] + dome[i + 1] + dome[i - wide] + dome[i + wide]) / 8
                    for i, (h, d) in enumerate(zip(dome, field))]
        def slope(i):
            return unit(((dome[i - 1] - dome[i + 1]) / (2 * step), (dome[i + wide] - dome[i - wide]) / (2 * step), 0.75))
        for level, flat in ((-grow, True), (0, False)):
            if flat and not line: continue
            points, normals, faces, seen = [], [], [], {}
            def node(i, j=None):
                key = (i, j)
                if key not in seen:
                    seen[key] = len(points)
                    x, y, h = x0 + i % wide * step, y0 + i // wide * step, dome[i]
                    n = (0, 0, 1) if flat else None
                    if j is not None:
                        k = (level - field[i]) / (field[j] - field[i])
                        x, y, h = x + (j % wide - i % wide) * step * k, y + (j // wide - i // wide) * step * k, 0
                        inner = i if field[i] > field[j] else j
                        n = n or slope(inner)
                    points.append((x, y, z - 1.5 if flat else z + h))
                    normals.append(n or slope(i))
                return seen[key]
            for r in range(1, high - 2):
                for c in range(1, wide - 2):
                    i = r * wide + c
                    corners, ring = (i, i + 1, i + wide + 1, i + wide), []
                    if max(field[k] for k in corners) <= level: continue
                    for a, b in zip(corners, corners[1:] + corners[:1]):
                        if field[a] > level: ring.append(node(a))
                        if (field[a] > level) != (field[b] > level): ring.append(node(min(a, b), max(a, b)))
                    faces += [(ring[0], ring[n + 1], ring[n]) for n in range(1, len(ring) - 1)]
            self.parts.append(([(x, -y, h) for x, y, h in points], faces, points, ink if flat else paint, self.gloss, normals))

    def put(self, other, at, size, roll=0, flip=False):
        """Add another Art with its middle at a point and its longest side this size.

        roll turns it clockwise in degrees, and flip mirrors it left to right first.
        """
        c, s, side = cos(radians(roll)), sin(radians(roll)), -1 if flip else 1
        def turn(p):
            x = p[0] * side
            return x * c + p[1] * s, p[1] * c - x * s, p[2]
        turned = [[turn(p) for p in part[0]] for part in other.parts]
        low, high = bounds(turned)
        middle = [(a + b) / 2 for a, b in zip(low, high)]
        scale = size / max(high[0] - low[0], high[1] - low[1])
        for points, (_, faces, local, paint, gloss, normals) in zip(turned, other.parts):
            points = [((x - middle[0]) * scale + at[0], (y - middle[1]) * scale - at[1], (z - middle[2]) * scale + at[2]) for x, y, z in points]
            self.parts.append((points, faces, local, paint, gloss, [turn(n) for n in normals]))
        return self


    def solid(self, triangles, line=5.0):
        """Add a closed mesh: triangles of (position, normal, colour) corners, turned the way it should be seen.

        The ink is the same mesh a little larger, with only the far side kept.
        """
        rows, faces, shell = {}, {}, []
        for tri in triangles:
            index = [rows.setdefault((p, n), len(rows)) for p, n, _ in tri]
            (faces.setdefault(tri[0][2], []) if facing(tri) > 0 else shell).append(index)
        points, normals = [p for p, _ in rows], [n for _, n in rows]
        for color, kept in faces.items(): self.parts.append((points, kept, points, color, self.gloss, normals))
        if line: self.parts.append(([tuple(a + b * line for a, b in zip(p, n)) for p, n in rows], shell, points, (0, 0, 0), 0, normals))
        return self


def facing(tri):
    """Positive when the front of a triangle can be seen."""
    (ax, ay, _), (bx, by, _), (cx, cy, _) = (corner[0] for corner in tri)
    return (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)


def bounds(clouds):
    points = [p for cloud in clouds for p in cloud]
    return [min(c) for c in zip(*points)], [max(c) for c in zip(*points)]


def distances(rings, x0, y0, wide, high, step, reach):
    """How far inside the outlines each grid point is. Negative is outside, and no lower than -reach."""
    edges = [(a, b) for ring in rings for a, b in zip(ring, ring[1:] + ring[:1])]
    cell, table = 16, {}
    for a, b in edges:
        for gx in range(floor((min(a[0], b[0]) - 1) / cell), floor((max(a[0], b[0]) + 1) / cell) + 1):
            for gy in range(floor((min(a[1], b[1]) - 1) / cell), floor((max(a[1], b[1]) + 1) / cell) + 1): table.setdefault((gx, gy), []).append((a, b))
    out = []
    for r in range(high):
        y = y0 + r * step
        cross_ = sorted(a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) for a, b in edges if (a[1] <= y) != (b[1] <= y))
        for c in range(wide):
            x = x0 + c * step
            inside = sum(k < x for k in cross_) % 2
            gx, gy, best, span = floor(x / cell), floor(y / cell), 1e9, 0
            while best > (span - 1) * cell and span < 30:
                if not inside and (span - 1) * cell > reach: break
                for u in range(gx - span, gx + span + 1):
                    for v in ((gy - span, gy + span) if abs(u - gx) < span and span else range(gy - span, gy + span + 1)):
                        for a, b in table.get((u, v), ()):
                            dx, dy = b[0] - a[0], b[1] - a[1]
                            k = min(1, max(0, ((x - a[0]) * dx + (y - a[1]) * dy) / ((dx * dx + dy * dy) or 1)))
                            best = min(best, hypot(x - a[0] - dx * k, y - a[1] - dy * k))
                span += 1
            out.append(best if inside else -min(best, reach))
    return out


# --- Render -----------------------------------------------------------------

def smoothstep(a, b, x):
    x = min(1, max(0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def render(art, side, samples=4):
    """Draw an Art as rows of RGBA bytes, scaled to fit."""
    big, unit_px = side * samples, side / 128 * samples
    low, high = bounds([part[0] for part in art.parts])
    edge = (EDGE * side / 128 + 1) * samples + RIM * unit_px
    scale = (big - 2 * edge) / max(high[0] - low[0], high[1] - low[1])
    cx, cy = (low[0] + high[0]) / 2, (low[1] + high[1]) / 2
    near, who, tris = [-1e9] * (big * big), [0] * (big * big), [None]

    def fill(a, b, c, tag):
        """Scan one triangle of (x, y, z) screen points."""
        top, bottom = max(0, ceil(min(a[1], b[1], c[1]) - 0.5)), min(big - 1, floor(max(a[1], b[1], c[1]) - 0.5))
        if top > bottom: return
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9: return
        dx = ((b[2] - a[2]) * (c[1] - a[1]) - (c[2] - a[2]) * (b[1] - a[1])) / det
        dy = ((c[2] - a[2]) * (b[0] - a[0]) - (b[2] - a[2]) * (c[0] - a[0])) / det
        for row in range(top, bottom + 1):
            y, x0, x1 = row + 0.5, 1e9, -1e9
            for p, q in ((a, b), (b, c), (c, a)):
                if (p[1] <= y) != (q[1] <= y):
                    x = p[0] + (q[0] - p[0]) * (y - p[1]) / (q[1] - p[1])
                    x0, x1 = min(x0, x), max(x1, x)
            left, right = max(0, ceil(x0 - 0.5)), min(big - 1, ceil(x1 - 0.5) - 1)
            z = a[2] + (left + 0.5 - a[0]) * dx + (y - a[1]) * dy
            for at in range(row * big + left, row * big + right + 1):
                if z > near[at]: near[at], who[at] = z, tag
                z += dx

    for points, faces, local, paint, gloss, normals in art.parts:
        spots = [((x - cx) * scale + big / 2, big / 2 - (y - cy) * scale, z * scale) for x, y, z in points]
        for f in faces:
            tris.append(([spots[n] for n in f], [local[n] for n in f], [normals[n] for n in f], paint, gloss))
            fill(*(spots[n] for n in f), len(tris) - 1)

    colors = [None] * (big * big)
    for at, tag in enumerate(who):
        if not tag: continue
        (a, b, c), local, corners, paint, gloss = tris[tag]
        x, y = at % big + 0.5, at // big + 0.5
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / det
        w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / det
        mix = lambda rows: tuple(p * (1 - v - w) + q * v + r * w for p, q, r in zip(*rows))
        color = paint(mix(local)) if callable(paint) else paint
        if color == (0, 0, 0):
            colors[at] = INK
            continue
        normal = unit(mix(corners))
        key = sum(p * q for p, q in zip(normal, KEY))
        lit = smoothstep(-0.12, 0.32, key)
        glow = 0.16 * smoothstep(0.72, 0.98, key) + gloss * smoothstep(0.955, 0.985, sum(p * q for p, q in zip(normal, HALF)))
        colors[at] = tuple((p * (k + (1 - k) * lit)) * (1 - glow) + 255 * glow for p, k in zip(color, (0.66, 0.56, 0.68)))
    rim(colors, big, RIM * unit_px)
    return shrink(colors, big, samples)


def rim(colors, big, reach):
    """Ink everything within reach of the silhouette, by a two-pass distance."""
    far = [0.0 if c else 1e9 for c in colors]
    for order, sign in ((range(big * big), -1), (range(big * big - 1, -1, -1), 1)):
        for at in order:
            if not far[at]: continue
            x, y, best = at % big, at // big, far[at]
            side, over = 0 <= x + sign < big, 0 <= y + sign < big
            if side: best = min(best, far[at + sign] + 1)
            if over:
                best = min(best, far[at + sign * big] + 1)
                if x > 0: best = min(best, far[at + sign * big - 1] + sqrt(2))
                if x < big - 1: best = min(best, far[at + sign * big + 1] + sqrt(2))
            far[at] = best
    for at, d in enumerate(far):
        if 0 < d <= reach: colors[at] = INK


def shrink(colors, big, samples):
    side, rows = big // samples, []
    for y in range(side):
        row = bytearray()
        for x in range(side):
            cell = [c for k in range(samples) for c in colors[(y * samples + k) * big + x * samples:(y * samples + k) * big + (x + 1) * samples] if c]
            if cell: row += bytes(min(255, round(sum(c) / len(cell))) for c in zip(*cell)) + bytes((round(255 * len(cell) / samples ** 2),))
            else: row += b"\0\0\0\0"
        rows.append(bytes(row))
    return rows


def png(rows):
    """Encode RGBA rows, choosing the smallest filter for each."""
    out, last = bytearray(), bytes(len(rows[0]))
    for row in rows:
        left = bytes(4) + row[:-4]
        options = [(0, row), (1, bytes((a - b) & 255 for a, b in zip(row, left))), (2, bytes((a - b) & 255 for a, b in zip(row, last))),
                   (3, bytes((a - (b + c) // 2) & 255 for a, b, c in zip(row, left, last)))]
        kind, data = min(options, key=lambda o: sum(min(v, 256 - v) for v in o[1]))
        out += bytes((kind,)) + data
        last = row
    chunk = lambda name, data: struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]) // 4, len(rows), 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(out), 9)) + chunk(b"IEND", b""))
