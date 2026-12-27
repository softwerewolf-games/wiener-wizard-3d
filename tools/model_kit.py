"""Paint and shapes for build_roster.py and build_items.py. Standard library only.

An Atlas is a small hard-edged texture. A Model collects closed shapes in three
layers (body, bun, hat), each with the black ink shell used by the first five
wizards. Units are metres, +Y up, facing +Z, so +X is to the right of the picture.
"""

from math import atan2, ceil, cos, floor, hypot, pi, radians, sin, sqrt
import random
import struct
import zlib

from build_wizards import INK, Mesh, add, cross, ink, mul, quat, sub, unit

BLACK = "#0b0810"


def rgb(color): return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def blend(a, b, k):
    return "#" + "".join(f"{round(x + (y - x) * k):02x}" for x, y in zip(rgb(a), rgb(b)))


def darker(color, k=0.22): return blend(color, "#1a0a18", k)
def lighter(color, k=0.3): return blend(color, "#fff6dc", k)


def spline(points, steps=4, closed=False):
    """Catmull-Rom through points of any dimension."""
    if steps < 2 or len(points) < 3: return list(points)
    count, out = len(points), []
    at = (lambda i: points[i % count]) if closed else (lambda i: points[min(count - 1, max(0, i))])
    for i in range(count if closed else count - 1):
        a, b, c, d = (at(i + k) for k in (-1, 0, 1, 2))
        for n in range(steps):
            t = n / steps
            out.append(tuple(0.5 * (2*q + (r - p)*t + (2*p - 5*q + 4*r - s)*t*t + (3*q - p - 3*r + s)*t**3)
                             for p, q, r, s in zip(a, b, c, d)))
    return out if closed else out + [tuple(points[-1])]


# --- Paint ----------------------------------------------------------------

class Region:
    """A rectangle of the atlas, drawn on in its own pixels with y down."""

    def __init__(self, atlas, x, y, w, h):
        self.atlas, self.x, self.y, self.w, self.h = atlas, x, y, w, h

    def uv(self, s, t):
        s, t = min(1, max(0, s)), min(1, max(0, t))
        return ((self.x + 0.5 + s * (self.w - 1)) / self.atlas.W, (self.y + 0.5 + t * (self.h - 1)) / self.atlas.H)

    def dots(self, x0, y0, x1, y1, inside, color):
        ink = bytes(rgb(color))
        for y in range(max(0, floor(y0)), min(self.h, ceil(y1) + 1)):
            for x in range(max(0, floor(x0)), min(self.w, ceil(x1) + 1)):
                if inside(x + 0.5, y + 0.5):
                    at = ((self.y + y) * self.atlas.W + self.x + x) * 3
                    self.atlas.px[at:at + 3] = ink

    def fill(self, color, x0=0, y0=0, x1=None, y1=None):
        x1, y1 = self.w if x1 is None else x1, self.h if y1 is None else y1
        self.dots(x0, y0, x1, y1, lambda x, y: x0 <= x < x1 and y0 <= y < y1, color)
        return self

    def oval(self, cx, cy, rx, ry, color, line=0, turn=0):
        c, s = cos(radians(turn)), sin(radians(turn))
        for grow, paint in ((line, BLACK), (0, color)) if line else ((0, color),):
            a, b = rx + grow, ry + grow
            reach = max(a, b)
            self.dots(cx - reach, cy - reach, cx + reach, cy + reach, lambda x, y: (
                ((x - cx) * c + (y - cy) * s) / a) ** 2 + (((y - cy) * c - (x - cx) * s) / b) ** 2 <= 1, paint)
        return self

    def poly(self, points, color, line=0):
        def inside(x, y):
            hit = False
            for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
                if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax: hit = not hit
            return hit
        xs, ys = zip(*points)
        self.dots(min(xs), min(ys), max(xs), max(ys), inside, color)
        if line: self.line(points + points[:1], line, BLACK, smooth=1, taper=1)
        return self

    def line(self, points, width, color, line=0, smooth=4, taper=1.0):
        """A brush stroke. taper is the relative width of its ends. line adds an ink edge."""
        path = spline(points, smooth)
        last = max(1, len(path) - 1)
        for grow, paint in ((line, BLACK), (0, color)) if line else ((0, color),):
            for i, (a, b) in enumerate(zip(path, path[1:])):
                size = lambda k: width / 2 * (taper + (1 - taper) * sin(pi * k / last)) + grow
                ra, rb = size(i), size(i + 1)
                dx, dy = b[0] - a[0], b[1] - a[1]
                long = dx * dx + dy * dy or 1e-9
                def inside(x, y):
                    k = min(1, max(0, ((x - a[0]) * dx + (y - a[1]) * dy) / long))
                    return hypot(x - a[0] - dx * k, y - a[1] - dy * k) <= ra + (rb - ra) * k
                r = max(ra, rb)
                self.dots(min(a[0], b[0]) - r, min(a[1], b[1]) - r, max(a[0], b[0]) + r, max(a[1], b[1]) + r, inside, paint)
        return self

    def creases(self, seed, count, size=9, width=2.4, color=BLACK, box=None):
        """Loose pen marks, like the ones on the supplied buns."""
        rng = random.Random(seed)
        x0, y0, x1, y1 = box or (6, 6, self.w - 6, self.h - 6)
        for i in range(count):
            # Spread evenly, then jitter.
            x = x0 + (x1 - x0) * ((i * 0.618 + rng.random() * 0.12) % 1)
            y = y0 + (y1 - y0) * ((i + 0.2 + 0.6 * rng.random()) / count)
            turn, long, bow = rng.uniform(0, pi), size * rng.uniform(0.6, 1.2), rng.uniform(-0.45, 0.45)
            c, s = cos(turn) * long / 2, sin(turn) * long / 2
            self.line([(x - c, y - s), (x + s * bow, y - c * bow), (x + c, y + s)], width, color, taper=0.3)
        return self

    def blotches(self, seed, count, color, size=4, box=None, line=0):
        rng = random.Random(seed)
        x0, y0, x1, y1 = box or (4, 4, self.w - 4, self.h - 4)
        for i in range(count):
            x = x0 + (x1 - x0) * ((i * 0.618 + rng.random() * 0.1) % 1)
            y = y0 + (y1 - y0) * ((i + rng.random()) / count)
            self.oval(x, y, size * rng.uniform(0.6, 1.2), size * rng.uniform(0.5, 0.9), color, line, rng.uniform(0, 180))
        return self


class Atlas:
    W, H = 512, 256

    def __init__(self):
        self.px = bytearray(self.W * self.H * 3)
        self.body = Region(self, 0, 0, 256, 256)
        self.cells, self.x, self.y, self.row = {}, 256, 0, 0

    def region(self, w, h, color=None):
        if self.x + w > self.W: self.x, self.y, self.row = 256, self.y + self.row, 0
        assert self.y + h <= self.H - 8, "atlas is full"
        made = Region(self, self.x, self.y, w, h)
        self.x, self.row = self.x + w, max(self.row, h)
        return made.fill(color) if color else made

    def swatch(self, color):
        """One flat colour, from a palette along the bottom right."""
        if color not in self.cells:
            i = len(self.cells)
            assert i < 128, "palette is full"
            self.cells[color] = Region(self, 256 + i % 64 * 4, self.H - 8 + i // 64 * 4, 4, 4).fill(color)
        return self.cells[color].uv(0.5, 0.5)

    def png(self):
        rows = b"".join(b"\0" + bytes(self.px[y * self.W * 3:(y + 1) * self.W * 3]) for y in range(self.H))
        chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", self.W, self.H, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


# --- Shapes ---------------------------------------------------------------

def turned(x=0, y=0, z=0, at=(0, 0, 0), about=(0, 0, 0)):
    """A transform: rotate in degrees about a point, then move."""
    qx, qy, qz, w = quat(x, y, z)
    def move(p):
        p = sub(p, about)
        t = mul(cross((qx, qy, qz), p), 2)
        return add(add(add(p, mul(t, w)), cross((qx, qy, qz), t)), add(about, at))
    return move


def grid_faces(rows, cols):
    """Quads between rows of cols + 1 points."""
    faces, wide = [], cols + 1
    for r in range(rows - 1):
        for c in range(cols):
            a, b = r * wide + c, r * wide + c + 1
            faces += [(a, b, b + wide), (a, b + wide, a + wide)]
    return faces


def ears(points):
    """Triangulate a simple polygon."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    left = list(range(len(points)))
    if area < 0: left.reverse()
    side = lambda a, b, c: (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])
    faces = []
    while len(left) > 3:
        for i in range(len(left)):
            tri = left[i - 1], left[i], left[(i + 1) % len(left)]
            a, b, c = (points[n] for n in tri)
            if side(a, b, c) <= 1e-12: continue
            if any(side(a, b, points[n]) >= 0 and side(b, c, points[n]) >= 0 and side(c, a, points[n]) >= 0
                   for n in left if n not in tri): continue
            faces.append(tri)
            left.pop(i)
            break
        else:
            left.pop(0)  # A sliver. Dropping it is invisible.
    return faces + [tuple(left)]


class Model:
    def __init__(self):
        self.atlas = Atlas()
        self.layers = {"body": Mesh(), "bun": Mesh(), "hat": Mesh()}
        self.layer = "body"
        self.radius = lambda y: 0.28
        self.sway = lambda y: (0, 0)

    def on(self, layer):
        self.layer = layer
        return self

    def part(self, points, st, faces, paint, line=INK, move=None, shade=0.26, dim=None):
        """Add a closed shape. paint is a colour or a Region looked up with st."""
        if move: points = [move(p) for p in points]
        keys = [tuple(round(v, 4) for v in p) for p in points]
        faces = [f for f in faces if len({keys[n] for n in f}) == 3]
        volume = sum(sum(p * q for p, q in zip(points[a], cross(points[b], points[c]))) for a, b, c in faces)
        if volume < 0: faces = [(a, c, b) for a, b, c in faces]
        normals, mesh = {}, Mesh()
        for f in faces:
            a, b, c = (points[n] for n in f)
            face = cross(sub(b, a), sub(c, a))
            for n in f: normals[keys[n]] = add(normals.get(keys[n], (0, 0, 0)), face)
            mesh.index += f
        flat = self.atlas.swatch(paint) if isinstance(paint, str) else None
        for i, p in enumerate(points):
            normal = unit(normals.get(keys[i], (0, 1, 0)))
            tone = 1 - shade * min(1, max(0, 0.1 - normal[1] * 0.9))
            if dim: tone *= dim(i)
            mesh.vertex(p, normal, flat or paint.uv(*st[i]), round(255 * tone))
        if line: ink(mesh, line)
        self.layers[self.layer].merge_plain(mesh)

    def lathe(self, rings, paint, seg=12, line=INK, move=None, wobble=None, top=None, **more):
        """Rings of (radius, y) or (radius x, radius z, y), bottom to top. s = 0.5 is the front, t = 0 the top."""
        rings = [r if len(r) == 3 else (r[0], r[0], r[1]) for r in rings]
        run = [0]
        for a, b in zip(rings, rings[1:]): run.append(run[-1] + hypot(a[0] - b[0], a[2] - b[2]))
        points, st = [], []
        # Close both ends to a point so every lathe is solid.
        closed = [(0, 0, rings[0][2])] * (rings[0][0] > 0) + rings + [(0, 0, rings[-1][2])] * (rings[-1][0] > 0)
        runs = [0] * (rings[0][0] > 0) + run + [run[-1]] * (rings[-1][0] > 0)
        for (rx, rz, y), at in zip(closed, runs):
            for k in range(seg + 1):
                a = 2 * pi * (k % seg) / seg - pi
                f = wobble(a, y) if wobble else 1
                points.append((sin(a) * rx * f, y, cos(a) * rz * f))
                st.append((k / seg, (top - y) / top if top else 1 - at / (run[-1] or 1)))
        self.part(points, st, grid_faces(len(closed), seg), paint, line, move, **more)

    def ball(self, at, size, paint, seg=8, rows=6, line=INK, turn=(0, 0, 0), flat=False, lump=None, **more):
        """An ellipsoid. flat projects the paint from the front, for eyes."""
        size = (size,) * 3 if isinstance(size, (int, float)) else size
        points, st = [], []
        for r in range(rows + 1):
            b = pi * r / rows
            for k in range(seg + 1):
                a = 2 * pi * (k % seg) / seg - pi
                p = (sin(b) * sin(a), cos(b), sin(b) * cos(a))
                st.append((p[0] / 2 + 0.5, 0.5 - p[1] / 2) if flat else (k / seg, r / rows))
                points.append(tuple(v * s * (lump(p) if lump else 1) for v, s in zip(p, size)))
        self.part(points, st, grid_faces(rows + 1, seg), paint, line, turned(*turn, at=at), **more)

    def tube(self, path, paint, seg=6, smooth=1, line=INK, closed=False, move=None, squash=1.0, **more):
        """Sweep a circle along (x, y, z, radius). squash flattens it."""
        path = spline(path, smooth, closed)
        count, points, st, side = len(path), [], [], None
        for i, (x, y, z, r) in enumerate(path):
            a = path[i - 1] if closed else path[max(0, i - 1)]
            b = path[(i + 1) % count] if closed else path[min(count - 1, i + 1)]
            along = unit(sub(b[:3], a[:3]))
            if side is None: side = unit(cross(along, (0, 0, 1) if abs(along[2]) < 0.8 else (0, 1, 0)))
            side = unit(sub(side, mul(along, sum(p * q for p, q in zip(side, along)))))
            up = cross(along, side)
            for k in range(seg + 1):
                t = 2 * pi * (k % seg) / seg
                points.append(add((x, y, z), add(mul(side, cos(t) * r), mul(up, sin(t) * r * squash))))
                st.append((k / seg, i / max(1, count - 1)))
        rows = count
        if closed:
            points, st, rows = points + points[:seg + 1], st + st[:seg + 1], count + 1
        else:
            points = [path[0][:3]] * (seg + 1) + points + [path[-1][:3]] * (seg + 1)
            st, rows = st[:seg + 1] + st + st[-seg - 1:], count + 2
        self.part(points, st, grid_faces(rows, seg), paint, line, move, **more)

    def box(self, at, size, paint, turn=(0, 0, 0), line=INK * 0.8, **more):
        corners = [(x * size[0] / 2, y * size[1] / 2, z * size[2] / 2) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        faces = [t for a, b, c, d in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))
                 for t in ((a, b, c), (a, c, d))]
        self.part(corners, [(p[0] / size[0] + 0.5, 0.5 - p[1] / size[1]) for p in corners], faces, paint, line,
                  turned(*turn, at=at), **more)

    def plate(self, outline, thick, paint, place=None, line=INK, smooth=1, **more):
        """Extrude an outline of (x, y). place maps (x, y, depth) into the scene; by default onto the sausage."""
        outline, seen = spline(outline, smooth, True), []
        for p in outline:
            if not seen or hypot(p[0] - seen[-1][0], p[1] - seen[-1][1]) > 1e-4: seen.append(p)
        outline, count = seen, len(seen)
        xs, ys = zip(*outline)
        st = [((x - min(xs)) / (max(xs) - min(xs)), (max(ys) - y) / (max(ys) - min(ys))) for x, y in outline]
        faces = ears(outline)
        faces += [(a + count, c + count, b + count) for a, b, c in faces]
        area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(outline, outline[1:] + outline[:1]))
        for i in range(count):
            j = (i + 1) % count
            wall = [(i, i + count, j + count), (i, j + count, j)]
            faces += wall if area > 0 else [t[::-1] for t in wall]
        place = place or self.wrap()
        self.part([place((x, y, thick)) for x, y in outline] + [place((x, y, 0)) for x, y in outline],
                  st * 2, faces, paint, line, **more)

    def drape(self, x0, x1, top, bottom, thick, paint, place=None, cols=8, rows=3, line=INK, **more):
        """A curved sheet between two edges: beards, bibs, scarves and melted cheese."""
        edge = lambda f, x: f(x) if callable(f) else f
        place, front, st = place or self.wrap(), [], []
        for r in range(rows + 1):
            for c in range(cols + 1):
                s, t = c / cols, r / rows
                x = x0 + (x1 - x0) * s
                high, low = edge(top, x), edge(bottom, x)
                rim = min(1, 0.45 + 2.2 * min(s, 1 - s, t + 0.1, 1 - t))
                front.append((x, high + (low - high) * t, thick * rim))
                st.append((s, t))
        count, wide = len(front), cols + 1
        points = [place(p) for p in front] + [place((x, y, -0.01)) for x, y, _ in front]
        faces = grid_faces(rows + 1, cols)
        faces += [(a + count, c + count, b + count) for a, b, c in faces]
        rim = ([(c, c + 1) for c in range(cols)] + [(r * wide + cols, (r + 1) * wide + cols) for r in range(rows)]
               + [(rows * wide + c + 1, rows * wide + c) for c in range(cols)]
               + [((r + 1) * wide, r * wide) for r in range(rows)])
        for a, b in rim: faces += [(b, a, a + count), (b, a + count, b + count)]
        self.part(points, st * 2, faces, paint, line, **more)

    def wrap(self, gap=0.0, flat=0.0):
        """Place (x, y, depth) on the sausage, x measured round it. flat eases the curve towards a plane."""
        def place(p):
            x, y, z = p
            r, (dx, dz) = self.radius(y) + gap, self.sway(y)
            a = x / r * (1 - flat)
            return (sin(a) * (r + z) + x * flat + dx, y, cos(a) * (r + z) + dz)
        return place


def merge_plain(self, other):
    """Mesh.merge before any weights exist."""
    base = len(self.pos)
    for name in ("pos", "normal", "uv", "color"): getattr(self, name).extend(getattr(other, name))
    self.index += [base + n for n in other.index]


Mesh.merge_plain = merge_plain
