"""Solid shapes for build_items.py. Standard library only.

A shape is a function giving the distance from a point to its surface, negative inside. mesh() wraps
one in triangles, takes the normals from the distance itself and cuts the triangles where the paint
changes, so painted edges stay sharp. Units are about 100 to the edge of a model: x right, y up, z
towards the viewer.
"""

from math import atan2, cos, floor, hypot, pi, radians, sin, sqrt


# --- Shapes -----------------------------------------------------------------

def ball(at, size):
    """An ellipsoid."""
    (cx, cy, cz), (a, b, c) = at, size
    def f(x, y, z):
        x, y, z = x - cx, y - cy, z - cz
        k = sqrt((x / a) ** 2 + (y / b) ** 2 + (z / c) ** 2)
        g = sqrt((x / a / a) ** 2 + (y / b / b) ** 2 + (z / c / c) ** 2)
        return k * (k - 1) / g if g > 1e-9 else -min(size)
    return f


def rod(path, blend=0.0):
    """A tube through (x, y, z, radius) points, thickest where they say."""
    rows = []
    for a, b in zip(path, path[1:]):
        d = [q - p for p, q in zip(a, b)]
        rows.append((a, d, (d[0] ** 2 + d[1] ** 2 + d[2] ** 2) or 1e-9))
    def f(x, y, z):
        best = 1e9
        for (ax, ay, az, r), (dx, dy, dz, dr), size in rows:
            px, py, pz = x - ax, y - ay, z - az
            k = min(1, max(0, (px * dx + py * dy + pz * dz) / size))
            d = sqrt((px - dx * k) ** 2 + (py - dy * k) ** 2 + (pz - dz * k) ** 2) - r - dr * k
            best = soft(best, d, blend) if blend else min(best, d)
        return best
    return f


def cone(y0, r0, y1, r1, edge=4):
    """A standing frustum with rounded edges."""
    slope = (r1 - r0) / (y1 - y0)
    lean = 1 / sqrt(1 + slope * slope)
    middle, half = (y0 + y1) / 2, (y1 - y0) / 2
    def f(x, y, z):
        side = (hypot(x, z) - r0 - (y - y0) * slope) * lean + edge
        end = abs(y - middle) - half + edge
        return min(max(side, end), 0) + hypot(max(side, 0), max(end, 0)) - edge
    return f


def torus(at, radius, tube, flat=1.0):
    """A level ring. flat squashes it."""
    cx, cy, cz = at
    return lambda x, y, z: hypot(hypot(x - cx, z - cz) - radius, (y - cy) / flat) * min(1, flat) - tube * min(1, flat)


def box(at, half, edge=4):
    (cx, cy, cz), (a, b, c) = at, half
    def f(x, y, z):
        x, y, z = abs(x - cx) - a + edge, abs(y - cy) - b + edge, abs(z - cz) - c + edge
        return min(max(x, y, z), 0) + sqrt(max(x, 0) ** 2 + max(y, 0) ** 2 + max(z, 0) ** 2) - edge
    return f


def outline(points):
    """Distance to a flat outline of (x, y) points."""
    edges = [(a, (b[0] - a[0], b[1] - a[1]), ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2) or 1e-9, b) for a, b in zip(points, points[1:] + points[:1])]
    def f(x, y):
        best, inside = 1e18, False
        for (ax, ay), (dx, dy), size, (bx, by) in edges:
            px, py = x - ax, y - ay
            k = min(1, max(0, (px * dx + py * dy) / size))
            best = min(best, (px - dx * k) ** 2 + (py - dy * k) ** 2)
            if (ay > y) != (by > y) and x < dx * (y - ay) / dy + ax: inside = not inside
        return -sqrt(best) if inside else sqrt(best)
    return f


def slab(flat, half, edge=8):
    """A flat outline given thickness along z, with rounded edges."""
    def f(x, y, z):
        a, b = flat(x, y) + edge, abs(z) - half + edge
        return min(max(a, b), 0) + hypot(max(a, 0), max(b, 0)) - edge
    return f


def moved(shape, at=(0, 0, 0), turn=(0, 0, 0)):
    """Turn a shape about x, then y, then z, in degrees, and move it."""
    back = undo(at, turn)
    return lambda x, y, z: shape(*back(x, y, z))


def undo(at, turn):
    """Take a point back to where it was before a shape was moved."""
    (ax, bx), (ay, by), (az, bz) = ((cos(radians(v)), sin(radians(v))) for v in turn)
    def back(x, y, z):
        x, y, z = x - at[0], y - at[1], z - at[2]
        x, y = x * az + y * bz, y * az - x * bz
        x, z = x * ay - z * by, z * ay + x * by
        y, z = y * ax + z * bx, z * ax - y * bx
        return x, y, z
    return back


def soft(a, b, k):
    """The nearer of two distances, with a fillet of about k where they meet."""
    h = max(0, k - abs(a - b)) / k
    return min(a, b) - h * h * k / 4


def join(*shapes, blend=0.0):
    def f(x, y, z):
        best = 1e9
        for shape in shapes: best = soft(best, shape(x, y, z), blend) if blend else min(best, shape(x, y, z))
        return best
    return f


def cut(shape, *others): return lambda x, y, z: max(shape(x, y, z), *(-o(x, y, z) for o in others))


def curve(points, steps=6, closed=True):
    """Round off a line through points of any dimension."""
    count, out = len(points), []
    at = (lambda i: points[i % count]) if closed else (lambda i: points[min(count - 1, max(0, i))])
    for i in range(count if closed else count - 1):
        for n in range(steps):
            t = n / steps
            out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t ** 3)
                             for p, q, r, s in zip(at(i - 1), at(i), at(i + 1), at(i + 2))))
    return out if closed else out + [tuple(points[-1])]


# --- Mesh -------------------------------------------------------------------

def slope(shape, p, e=0.05):
    """Which way is out, and how fast the shape's value grows that way."""
    x, y, z = p
    n = (shape(x + e, y, z) - shape(x - e, y, z), shape(x, y + e, z) - shape(x, y - e, z), shape(x, y, z + e) - shape(x, y, z - e))
    size = sqrt(sum(v * v for v in n)) or 1
    return tuple(v / size for v in n), size / (2 * e)


def mesh(shape, low, high, step, paint):
    """Triangles of (position, normal, colour) corners round a shape within the given corners."""
    size = [int((b - a) / step) + 2 for a, b in zip(low, high)]
    values = {}
    def at(i, j, k):
        key = (i, j, k)
        if key not in values: values[key] = shape(low[0] + i * step, low[1] + j * step, low[2] + k * step)
        return values[key]
    # Look at blocks first, and only inside the ones the surface can reach.
    block, cells = 4, []
    for i in range(0, size[0], block):
        for j in range(0, size[1], block):
            for k in range(0, size[2], block):
                if abs(at(i + block // 2, j + block // 2, k + block // 2)) > step * block * 1.3: continue
                cells += [(i + a, j + b, k + c) for a in range(block) for b in range(block) for c in range(block)]
    corners = [(a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)]
    edges = [(p, q) for p in corners for q in corners if sum(q) - sum(p) == 1 and all(b >= a for a, b in zip(p, q))]
    spots = {}
    for i, j, k in cells:
        d = {c: at(i + c[0], j + c[1], k + c[2]) for c in corners}
        if min(d.values()) >= 0 or max(d.values()) < 0: continue
        total, count = [0, 0, 0], 0
        for p, q in edges:
            if (d[p] < 0) == (d[q] < 0): continue
            t = d[p] / (d[p] - d[q])
            for n in range(3): total[n] += p[n] + (q[n] - p[n]) * t
            count += 1
        spot = tuple(low[n] + ((i, j, k)[n] + total[n] / count) * step for n in range(3))
        for _ in range(3):
            n, steep = slope(shape, spot)
            far = max(-step / 2, min(step / 2, shape(*spot) / max(steep, 0.1)))
            spot = tuple(p - v * far for p, v in zip(spot, n))
        spots[i, j, k] = (spot, slope(shape, spot)[0])
    triangles = []
    for (i, j, k) in spots:
        for axis, (u, v) in enumerate((((0, 1, 0), (0, 0, 1)), ((0, 0, 1), (1, 0, 0)), ((1, 0, 0), (0, 1, 0)))):
            ahead = [i, j, k]
            ahead[axis] += 1
            a, b = at(i, j, k), at(*ahead)
            if (a < 0) == (b < 0): continue
            ring = [(i, j, k), (i - u[0], j - u[1], k - u[2]), (i - u[0] - v[0], j - u[1] - v[1], k - u[2] - v[2]), (i - v[0], j - v[1], k - v[2])]
            if any(c not in spots for c in ring): continue
            quad = [spots[c] for c in ring]
            if a >= 0: quad.reverse()
            triangles += [(quad[0], quad[1], quad[2]), (quad[0], quad[2], quad[3])]
    return [t for tri in triangles for t in colored(tri, paint)]


def colored(tri, paint):
    """Cut a triangle along the edge between two colours."""
    tones = [paint(*p) for p, _ in tri]
    if tones[0] == tones[1] == tones[2]: return [tuple((p, n, tones[0]) for p, n in tri)]
    lone = next((i for i in range(3) if tones[(i + 1) % 3] == tones[(i + 2) % 3]), 0)
    a, b, c = (tri[(lone + i) % 3] for i in range(3))
    one, two = tones[lone], tones[(lone + 1) % 3]
    def split(p, q):
        x, y = 0.0, 1.0
        for _ in range(7):
            m = (x + y) / 2
            if paint(*(s + (t - s) * m for s, t in zip(p[0], q[0]))) == one: x = m
            else: y = m
        return tuple(tuple(s + (t - s) * x for s, t in zip(p[i], q[i])) for i in (0, 1))
    ab, ac = split(a, b), split(a, c)
    return [tuple((*v, one) for v in (a, ab, ac)), tuple((*v, two) for v in (ab, b, c)), tuple((*v, two) for v in (ab, c, ac))]
