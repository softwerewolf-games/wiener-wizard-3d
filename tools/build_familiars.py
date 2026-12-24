#!/usr/bin/env python3
"""Build the four familiar models. Standard library only.

Writes wiener-wizard-3d/combat/familiars/<name>.glb: flat vertex colours and an
ink outline in one surface, drawn by familiars.gd. Colours are stored as sRGB. Shapes are laid out in the
pixels of the concept drawing (x right, y down) with depth z towards the viewer.
Each model is then centred, scaled and written facing +Z. Edit and rerun.
"""

import json
from math import cos, copysign, hypot, pi, radians, sin
import struct

from build_wizards import DOGS, Mesh, Writer, add, cross, ink, sub, unit

OUT = DOGS.parents[1] / "combat" / "familiars"
SCALE = 1.1 / 320  # Metres per pixel.
LINE = 8  # Outline width in pixels.
CREAM, BLACK = (250, 243, 230), (0, 0, 0)


class Model:
    def __init__(self):
        self.mesh = Mesh()

    def part(self, points, faces, paint, line=LINE):
        """Add a closed shape. paint is a colour or a function of a point."""
        mesh, normals = Mesh(), [(0, 0, 0)] * len(points)
        points = [(x, -y, z) for x, y, z in points]
        middle = tuple(sum(c) / len(points) for c in zip(*points))
        faces = [f for f in faces if len({tuple(round(v, 3) for v in points[n]) for n in f}) == 3]
        volume = sum(sum(p * q for p, q in zip(sub(points[a], middle), cross(sub(points[b], middle), sub(points[c], middle))))
                     for a, b, c in faces)
        if volume < 0: faces = [(a, c, b) for a, b, c in faces]
        for f in faces:
            a, b, c = (points[n] for n in f)
            normal = cross(sub(b, a), sub(c, a))
            for n in f: normals[n] = add(normals[n], normal)
            mesh.index += f
        for point, normal in zip(points, normals):
            normal = unit(normal)
            mesh.vertex(point, normal, (0, 0), 0)
            # Soft shade on the underside. The rest stays flat like the drawing.
            shade = 1 - 0.24 * min(1, max(0, 0.1 - normal[1] * 0.9))
            color = paint((point[0], -point[1], point[2])) if callable(paint) else paint
            mesh.color[-1] = tuple(round(v * shade) for v in color) + (255,)
        if line: ink(mesh, line)
        self.mesh.merge(mesh)

    def ball(self, at, size, paint, tilt=0, line=LINE, lid=None, rows=9, columns=16):
        """An ellipsoid. A lid is a line (x1, y1, x2, y2) that flattens everything above it."""
        self.part(self.round(at, size, tilt, lid, rows, columns), tube_faces(rows + 1, columns), paint, line)

    def eye(self, at, size, tilt=0, lid=None):
        """Set into a surface, which would hide the outline, so back it with a black plate."""
        if lid:
            nx, ny = lid[1] - lid[3], lid[2] - lid[0]
            k = LINE / hypot(nx, ny) * (-1 if ny > 0 else 1)
            rim = (lid[0] + nx * k, lid[1] + ny * k, lid[2] + nx * k, lid[3] + ny * k)
        self.ball(at, (size[0] + LINE, size[1] + LINE, 5), BLACK, tilt, 0, rim if lid else None, 8, 18)
        self.ball(at, size, CREAM, tilt, LINE, lid, 10 if lid else 9, 18 if lid else 16)

    @staticmethod
    def round(at, size, tilt, lid, rows, columns):
        points, c, s = [], cos(radians(tilt)), sin(radians(tilt))
        for r in range(rows + 1):
            for k in range(columns):
                a, b = pi * r / rows, 2 * pi * k / columns
                x, y, z = size[0] * sin(a) * cos(b), -size[1] * cos(a), size[2] * sin(a) * sin(b)
                x, y = at[0] + x * c - y * s, at[1] + x * s + y * c
                if lid:
                    dx, dy = lid[2] - lid[0], lid[3] - lid[1]
                    if dx < 0: dx, dy = -dx, -dy
                    over = ((x - lid[0]) * dy - (y - lid[1]) * dx) / hypot(dx, dy)
                    if over > 0: x, y = x - over * dy / hypot(dx, dy), y + over * dx / hypot(dx, dy)
                points.append((x, y, at[2] + z))
        return points

    def tube(self, path, paint, depth=1.0, line=LINE, power=2.0, level=False, columns=12, smooth=3):
        """Sweep a rounded section along (x, y, z, radius). Level sections stay horizontal."""
        path = spline(path, smooth)
        points = []
        for i, (x, y, z, r) in enumerate(path):
            a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
            along = (1, 0) if level else (b[1] - a[1], a[0] - b[0])
            size = hypot(*along) or 1
            for k in range(columns):
                turn = 2 * pi * k / columns
                u, v = (copysign(abs(f) ** (2 / power), f) * r for f in (cos(turn), sin(turn)))
                points.append((x + along[0] / size * u, y + along[1] / size * u, z + v * depth))
        self.part(points, tube_faces(len(path), columns, True), paint, line)

    def slab(self, outline, z, thick, paint, line=LINE, bend=None):
        """Extrude a convex outline. bend gives a depth to add at (x, y)."""
        bend = bend or (lambda x, y: 0)
        cx, cy = (sum(c) / len(outline) for c in zip(*outline))
        points, count = [], len(outline)
        for side in (thick, -thick):
            for k in (1.0, 0.5): points += [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in outline]
            points.append((cx, cy))
            points[-2 * count - 1:] = [(x, y, z + side + bend(x, y)) for x, y in points[-2 * count - 1:]]
        faces, half = [], 2 * count + 1
        for i in range(count):
            j = (i + 1) % count
            for base, flip in ((0, 1), (half, -1)):
                ring = [(base + i, base + j, base + count + j), (base + i, base + count + j, base + count + i),
                        (base + count + i, base + count + j, base + 2 * count)]
                faces += [t[::flip] for t in ring]
            faces += [(i, half + i, half + j), (i, half + j, j)]
        self.part(points, faces, paint, line)

    def stroke(self, points, width=4.5, smooth=2):
        """A drawn ink line with tapered ends."""
        last = len(points) - 1
        self.tube([(*p, width * (0.45 if i in (0, last) else 1)) for i, p in enumerate(points)],
                  BLACK, line=0, columns=5, smooth=smooth)


def tube_faces(rows, columns, caps=False):
    faces = []
    for r in range(rows - 1):
        for k in range(columns):
            a, b = r * columns + k, r * columns + (k + 1) % columns
            faces += [(a, b, b + columns), (a, b + columns, a + columns)]
    if caps:
        end = (rows - 1) * columns
        for k in range(1, columns - 1): faces += [(0, k + 1, k), (end, end + k, end + k + 1)]
    return faces


def spline(path, steps):
    """Catmull-Rom through every point."""
    rows = []
    for i in range(len(path) - 1):
        a, b, c, d = path[max(0, i - 1)], path[i], path[i + 1], path[min(len(path) - 1, i + 2)]
        for s in range(steps):
            t = s / steps
            rows.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s_) * t * t
                                     + (3 * q - p - 3 * r + s_) * t ** 3) for p, q, r, s_ in zip(a, b, c, d)))
    rows = [(*r[:3], max(0.5, r[3])) for r in rows]
    return rows + [path[-1]]


def chill():
    """An ice lolly with its stick showing through."""
    m, ice, deep = Model(), (146, 196, 216), (80, 114, 132)
    m.tube([(172, 262, 0, 27), (168, 300, 0, 28), (165, 330, 0, 25), (164, 342, 0, 16)], (190, 155, 110),
           depth=0.5, power=2.6, level=True, columns=16, smooth=2)
    m.tube([(209, 36, 0, 46), (208, 42, 0, 64), (206, 56, 0, 74), (200, 100, 0, 77), (186, 190, 0, 73),
            (176, 262, 0, 69), (173, 284, 0, 64), (172, 291, 0, 54)],
           ice, depth=0.56, power=4.5, level=True, columns=28, smooth=2)
    for z in (1, -1):
        m.stroke([(107, 246, 28 * z), (118, 250, 39 * z), (176, 256, 40 * z), (232, 262, 39 * z), (241, 266, 28 * z)], 3.5)
        m.tube([(196, 74, 37 * z, 16), (193, 90, 39 * z, 25), (184, 180, 38 * z, 26), (177, 262, 36 * z, 26)], deep,
               depth=0.2, line=0, power=3, level=True, smooth=2)
        m.ball((234 if z > 0 else 145, 229, 36 * z), (9, 21, 5), CREAM, tilt=8, line=0, rows=5, columns=8)
    m.eye((163, 134, 47), (24, 59, 20), tilt=2)
    m.eye((216, 149, 47), (25, 54, 20), tilt=10)
    m.ball((164, 138, 65), (7.5, 23, 6), BLACK, line=0, rows=5, columns=8)
    m.ball((211, 153, 65), (8, 21, 6), BLACK, tilt=12, line=0, rows=5, columns=8)
    return m


def shock():
    """A mustard jar with a blank label and startled eyes."""
    m, mustard, power, depth = Model(), (226, 184, 100), 2.6, 0.82
    side = [(118, 84), (124, 98), (140, 108), (180, 112), (235, 104), (285, 93), (297, 95), (312, 103), (328, 102), (340, 86)]
    m.tube([(430, 80, 0, 88), (430, 94, 0, 87), (430, 124, 0, 80)], (84, 108, 196), depth=depth, level=True,
           power=power, columns=24, smooth=1)
    m.tube([(430, y, 0, r) for y, r in side], mustard, depth=depth, level=True, power=power, columns=28, smooth=2)

    def face(x, y):
        a, b = next((p, q) for p, q in zip(side, side[1:]) if y <= q[0])
        r = a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0])
        return depth * r * max(0, 1 - abs((x - 430) / r) ** power) ** (1 / power)

    def label(grow):
        corners = [(368 - grow, 157 - grow), (495 + grow, 157 - grow), (479 + grow, 285 + grow), (387 - grow, 285 + grow)]
        return [tuple(p + (q - p) * k / 4 for p, q in zip(a, b))
                for a, b in zip(corners, corners[1:] + corners[:1]) for k in range(4)]
    m.slab(label(8), 1, 3, BLACK, line=0, bend=face)
    m.slab(label(0), 3, 4, CREAM, line=0, bend=face)
    draw = lambda *points: m.stroke([(x, y, face(x, y) + 7) for x, y in points], 3.6)
    draw((389, 189), (391, 212), (402, 220), (414, 206), (418, 194))
    draw((418, 194), (420, 216), (428, 229), (436, 214), (436, 197))
    draw((436, 197), (441, 215), (455, 214), (467, 200), (474, 178))
    draw((400, 266), (430, 263), (464, 260))
    for x in (-1, 1):
        m.eye((430 + 40 * x, 70, 74), (28, 47, 20), 26 * x)
        m.ball((430 + 27 * x, 82, 91), (8, 16, 6), BLACK, tilt=20 * x, line=0, rows=5, columns=8)
        m.stroke([(430, 45, 74), (430 + 16 * x, 22, 74), (430 + 45 * x, 12, 74)])
        m.stroke([(430 + 78 * x, 98, 38), (430 + 87 * x, 84, 34), (430 + 91 * x, 62, 34)], 4)
        m.stroke([(430 + 60 * x, 112, 58), (430 + 66 * x, 104, 55), (430 + 72 * x, 94, 52)], 4)
    return m


def fire():
    """A furious chili with a scorched tip."""
    m, red, gold = Model(), (150, 58, 46), (226, 184, 100)
    m.tube([(680, 98, 0, 38), (677, 104, 0, 62), (674, 122, 0, 82), (672, 160, 0, 95), (680, 205, 0, 92),
            (704, 250, 0, 74), (742, 280, 0, 54), (782, 276, 0, 41), (810, 246, 0, 29), (825, 212, 0, 19),
            (828, 192, 0, 7)], red, depth=0.86, columns=20, smooth=3)
    m.tube([(800, 260, 0, 36), (810, 246, 0, 31), (825, 212, 0, 21), (828, 190, 0, 9)], gold, depth=0.9, line=0, columns=16)
    m.tube([(612, 146, 0, 33), (600, 130, 0, 28), (592, 106, 0, 20), (602, 78, 0, 16), (626, 63, 0, 14),
            (648, 62, 0, 13), (657, 63, 0, 6)], (82, 122, 70), smooth=2)
    for x, y, r in ((784, 284, 11), (766, 318, 12), (762, 296, 6)):
        for z in (1, -1): m.ball((x, y, 34 * z), (r * 1.3, r * 0.8, 10), gold, tilt=-25, line=0, rows=5, columns=8)
    m.eye((655, 200, 74), (42, 55, 24), -16, (612, 146, 706, 222))
    m.eye((742, 182, 66), (34, 53, 24), 10, (700, 222, 772, 134))
    m.ball((651, 211, 94), (9, 18, 6), BLACK, tilt=-6, line=0, rows=5, columns=8)
    m.ball((734, 200, 86), (8, 17, 6), BLACK, tilt=6, line=0, rows=5, columns=8)
    m.stroke([(697, 146, 77), (699, 175, 82), (704, 212, 86)], 5)
    return m


def rot():
    """A fish picked down to its bones."""
    m, green, mint = Model(), (142, 160, 94), (190, 212, 196)
    m.tube([(1002, 160, 0, 11), (1040, 196, 0, 12), (1057, 236, 0, 12), (1034, 278, 0, 12), (1002, 312, 0, 11), (972, 324, 0, 9)],
           CREAM, columns=8, smooth=2)
    m.tube([(858, 104, 0, 9), (872, 104, 0, 22), (900, 110, 0, 35), (940, 122, 0, 50), (982, 126, 0, 56),
            (1016, 122, 0, 46), (1036, 116, 0, 28), (1043, 114, 0, 9)], green, depth=0.8, columns=16, smooth=3)
    m.ball((908, 137, 0), (37, 16, 34), mint, tilt=20, line=0)
    m.stroke([(868, 118, 18), (905, 118, 31), (934, 134, 42), (944, 162, 34)], 5)
    for z in (1, -1):
        # The eye beyond the brow sits higher, as in the drawing.
        x, y = (974, 92) if z > 0 else (925, 70)
        m.eye((x, y, 38 * z), (30, 38, 20), -14)
        m.stroke([(x - 15, y - 14, 53 * z), (x + 1, y, 57 * z), (x + 18, y + 12, 53 * z)], 4.5)
        m.stroke([(x + 9, y - 20, 53 * z), (x + 1, y, 57 * z), (x - 5, y + 20, 53 * z)], 4.5)
    for rib in ([(952, 211), (1000, 209), (1046, 190), (1078, 152), (1097, 106)],
                [(966, 247), (1010, 257), (1058, 254), (1096, 235), (1122, 204)],
                [(966, 268), (988, 296), (1018, 314), (1050, 324), (1080, 330)]):
        # Bowed towards the viewer at both ends, so the cage reads from every side.
        m.tube([(x, y, 26 * ((i - 2) / 2) ** 2, 5 if i in (0, 4) else 11) for i, (x, y) in enumerate(rib)], CREAM, columns=7, smooth=2)
    tail = [(912, 248), (944, 284), (974, 314), (970, 332), (938, 340), (882, 318), (892, 280)]
    m.slab(tail, 0, 9, lambda p: mint if hypot(p[0] - 950, p[1] - 318) < 32 else green)
    for z in (1, -1):
        m.stroke([(966, 322, 10 * z), (932, 304, 10 * z), (892, 282, 10 * z)], 4)
        m.stroke([(966, 325, 10 * z), (930, 318, 10 * z), (886, 302, 10 * z)], 4)
        m.stroke([(966, 318, 10 * z), (940, 294, 10 * z), (906, 262, 10 * z)], 4)
    return m


def write(name, mesh, turn=0):
    low, high = ([f(c) for c in zip(*mesh.pos)] for f in (min, max))
    middle = [(a + b) / 2 for a, b in zip(low, high)]
    c, s = cos(radians(turn)), sin(radians(turn))
    rows = [tuple((v - m) * SCALE for v, m in zip(p, middle)) for p in mesh.pos]
    rows = [(x * c + z * s, y, z * c - x * s) for x, y, z in rows]
    out = Writer()
    attributes = {"POSITION": out.rows(rows, 5126, "VEC3", 34962),
                  "COLOR_0": out.rows(mesh.color, 5121, "VEC4", 34962, normalized=True)}
    indices = out.rows(mesh.index, 5123, "SCALAR", 34963)
    out.bin += b"\0" * (-len(out.bin) % 4)
    text = json.dumps({
        "asset": {"version": "2.0", "generator": "tools/build_familiars.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"name": name.capitalize(), "mesh": 0}], "extensionsUsed": ["KHR_materials_unlit"],
        "materials": [{"name": name, "extensions": {"KHR_materials_unlit": {}}}],
        "meshes": [{"name": name, "primitives": [{"attributes": attributes, "indices": indices, "material": 0}]}],
        "bufferViews": out.views, "accessors": out.accessors, "buffers": [{"byteLength": len(out.bin)}],
    }, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    (OUT / f"{name}.glb").write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin)) + struct.pack("<I4s", len(text), b"JSON") + text
        + struct.pack("<I4s", len(out.bin), b"BIN\0") + out.bin)
    size = [round((b - a) * SCALE, 2) for a, b in zip(low, high)]
    print(f"{name}.glb: {len(mesh.index) // 3} triangles, {len(mesh.pos)} vertices, {size} m")


if __name__ == "__main__":
    write("chill", chill().mesh)
    write("shock", shock().mesh)
    write("fire", fire().mesh)
    write("rot", rot().mesh, 35)  # Drawn in profile. Lead with the nose.
