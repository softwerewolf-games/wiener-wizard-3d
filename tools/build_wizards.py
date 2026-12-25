#!/usr/bin/env python3
"""Build the rigged wizards from the original models. Standard library only.

Reads actors/dogs/<name>.glb and writes <name>_rigged.glb beside it: one skinned
mesh, outline included, with the clips played by actors/rig.gd. Body and bun each
fold at the stomach, and the bun moves on its own. Wyatt gets a new padded vest
for a bun. The others keep their own, shortened. Edit the poses and rerun.

Model space is glTF's: +Y up, facing +Z. Every bone rests unrotated, so a
negative X rotation leans back and a positive one leans forward.
"""

import json
from math import atan2, cos, hypot, pi, radians, sin, sqrt
from pathlib import Path
import struct

DOGS = Path(__file__).resolve().parents[1] / "wiener-wizard-3d" / "actors" / "dogs"
WIZARDS = ["wyatt_wiener", "moldy_wizard", "chili_dog", "burnt_ranger", "jerky_jerome"]

STOMACH = 0.70  # Height of the fold.
FOLD = 0.2  # Half the height it is spread over.
SHORT = 0.76  # Height of the supplied buns against the originals.
HEM = 0.24  # Where their lower edge sits, so all five show the same amount of sausage.
DARK = (75.5 / 128, 125.5 / 128)  # A flat dark texel in the original 128 px atlas.

# name: (parent, rest position in model space). Each hat pivots where its source part does.
JOINTS = {
    "root": (None, (0, 0, 0)),
    "recoil": ("root", (0, 0, 0)),  # Only the cast clip moves this, so it layers over any pose.
    "chest": ("recoil", (0, STOMACH, 0)),
    "hat": ("chest", (0, 1.3, 0)),
    "bun": ("recoil", (0, STOMACH, 0)),
    "bun_top": ("bun", (0, STOMACH, 0)),
}
NAMES = list(JOINTS)


# --- Geometry -------------------------------------------------------------

def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def add(a, b): return tuple(x + y for x, y in zip(a, b))
def mul(a, k): return tuple(x * k for x in a)
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def unit(a):
    size = sqrt(sum(x * x for x in a)) or 1
    return mul(a, 1 / size)


class Mesh:
    def __init__(self):
        self.pos, self.normal, self.uv, self.color, self.joints, self.weights, self.index = ([] for _ in range(7))

    def vertex(self, pos, normal, uv, tone):
        self.pos.append(pos)
        self.normal.append(normal)
        self.uv.append(uv)
        self.color.append((tone, tone, tone, 255))
        return len(self.pos) - 1

    def slice(self, height):
        """Cut every triangle that crosses a height, so the fold has edges to bend along."""
        made, index = {}, []

        def split(a, b):
            key = (min(a, b), max(a, b))
            if key not in made:
                a, b = key
                k = (height - self.pos[a][1]) / (self.pos[b][1] - self.pos[a][1])
                mix = lambda rows: tuple(p + (q - p) * k for p, q in zip(rows[a], rows[b]))
                tone = round(mix(self.color)[0])
                made[key] = self.vertex(mix(self.pos), unit(mix(self.normal)), mix(self.uv), tone)
            return made[key]

        for i in range(0, len(self.index), 3):
            tri = self.index[i:i + 3]
            above = [self.pos[n][1] > height for n in tri]
            if len(set(above)) == 1 or any(abs(self.pos[n][1] - height) < 1e-4 for n in tri):
                index += tri
                continue
            lone = next(n for n in range(3) if above.count(above[n]) == 1)
            a, b, c = tri[lone:] + tri[:lone]
            ab, ac = split(a, b), split(a, c)
            index += [a, ab, ac, ab, b, c, ab, c, ac]
        self.index = index

    def fold_lines(self):
        for step in (-0.6, 0, 0.6): self.slice(STOMACH + step * FOLD)

    def skin(self, lower, upper=None):
        for x, y, z in self.pos:
            k = min(1, max(0, (y - STOMACH + FOLD) / (2 * FOLD))) if upper else 0
            k = k * k * (3 - 2 * k)
            self.joints.append((NAMES.index(lower), NAMES.index(upper or lower), 0, 0))
            self.weights.append((1 - k, k, 0, 0))

    def merge(self, other):
        base = len(self.pos)
        for name in ("pos", "normal", "uv", "color", "joints", "weights"):
            getattr(self, name).extend(getattr(other, name))
        self.index += [base + n for n in other.index]


# The bun is a padded vest. Columns run from the open front round to the back:
# outer x and z, inner x and z, hem and collar heights, atlas x, tone.
VEST = [
    (0.18, 0.25, 0.22, 0.20, 0.26, 1.06, 66, 225),
    (0.23, 0.35, 0.26, 0.17, 0.20, 1.11, 66, 255),
    (0.33, 0.37, 0.28, 0.11, 0.16, 1.15, 80, 255),
    (0.42, 0.27, 0.30, 0.05, 0.14, 1.17, 80, 255),
    (0.46, 0.09, 0.31, 0.00, 0.14, 1.18, 80, 235),
    (0.45, -0.15, 0.29, -0.12, 0.14, 1.18, 80, 255),
    (0.38, -0.33, 0.24, -0.22, 0.15, 1.17, 80, 255),
    (0.24, -0.43, 0.15, -0.28, 0.16, 1.15, 80, 255),
    (0.00, -0.46, 0.00, -0.31, 0.16, 1.14, 80, 255),
]
# Height up the vest, overall width, padding. The padding closes at both ends to round the edges.
PAD = [(0.0, 0.90, 0.0), (0.03, 0.93, 0.62), (0.12, 1.0, 1.0), (0.38, 1.0, 1.0), (0.48, 1.0, 1.0), (0.58, 1.0, 1.0),
       (0.70, 0.99, 1.0), (0.88, 0.92, 0.93), (0.97, 0.83, 0.62), (1.0, 0.79, 0.0)]
INK = 0.024


def bun():
    """Flat coloured facets, so the shading falls in hard cartoon bands."""
    mesh = Mesh()
    half = VEST + [(-c[0], c[1], -c[2], *c[3:]) for c in VEST[-2::-1]]
    count = len(half)

    def point(i, row, inner):
        c, (k, wide, pad) = half[i], PAD[row]
        here, there = ((c[2], c[3]), (c[0], c[1])) if inner else ((c[0], c[1]), (c[2], c[3]))
        x, z = ((a + b) / 2 + (a - b) / 2 * pad for a, b in zip(here, there))
        flare = min(1, max(0, (k - 0.55) / 0.3)) * (0.035, 0.035, 0.02)[min(i, count - 1 - i)] if min(i, count - 1 - i) < 3 else 0
        x += flare if i < count / 2 else -flare
        return (x * wide, c[4] + (c[5] - c[4]) * k, z * (0.4 + 0.6 * wide))

    def quad(corners, u, tone):
        base = len(mesh.pos)
        normal = unit(cross(sub(corners[2], corners[0]), sub(corners[3], corners[1])))
        for at in corners:
            mesh.vertex(at, normal, ((u + 0.5) / 128, 30.5 / 128), tone)
        mesh.index += [base, base + 1, base + 2, base, base + 2, base + 3]

    for row in range(len(PAD) - 1):
        dim = {0: 0.74, 1: 0.86}.get(row, 1)
        for i in range(count - 1):
            c = half[min(i, count - 2 - i)]
            quad([point(i, row, False), point(i + 1, row, False), point(i + 1, row + 1, False), point(i, row + 1, False)],
                 c[6], int(c[7] * dim))
            if row == 0 or row >= len(PAD) - 3:  # The lining only shows at the hem and inside the collar.
                quad([point(i + 1, row, True), point(i, row, True), point(i, row + 1, True), point(i + 1, row + 1, True)], 80, 120)
        for i, (a, b) in ((0, (True, False)), (count - 1, (False, True))):
            quad([point(i, row, a), point(i, row, b), point(i, row + 1, b), point(i, row + 1, a)], 66, 200)
    return mesh


def brim(mesh):
    """The source brim is a sheet with no thickness. Part its faces and close them with an inked rim."""
    wide = [i for i, p in enumerate(mesh.pos) if hypot(p[0], p[2]) > 0.3]
    rim = {}
    for i in wide:
        up = mesh.normal[i][1] > 0
        if hypot(mesh.pos[i][0], mesh.pos[i][2]) > 0.5:
            rim.setdefault(tuple(round(v, 3) for v in mesh.pos[i]), {})[up] = i
        mesh.pos[i] = add(mesh.pos[i], (0, 0.014 if up else -0.014, 0))
    edge = sorted(rim, key=lambda p: atan2(p[2], p[0]))
    for a, b in zip(edge, edge[1:] + edge[:1]):
        out = [add(p, mul(unit((p[0], 0, p[2])), 0.026)) for p in (a, b)]
        for up in (True, False):
            base = len(mesh.pos)
            for at in (mesh.pos[rim[a][up]], mesh.pos[rim[b][up]], out[1], out[0]):
                mesh.vertex(at, (0, 1 if up else -1, 0), DARK, 0)
            face = cross(sub(mesh.pos[base + 1], mesh.pos[base]), sub(mesh.pos[base + 2], mesh.pos[base]))
            order = [0, 1, 2, 0, 2, 3] if (face[1] > 0) == up else [0, 2, 1, 0, 3, 2]
            mesh.index += [base + n for n in order]
    return mesh


# Where each source part needs no outline: the brim has its own, and the vest hides most of the body.
BARE = {
    "Hat": lambda at: hypot(at[0], at[2]) > 0.3,
    "Body": lambda at: 0.4 < at[1] < 0.84,
    "Bun": lambda at: False,
}


def ink(mesh, width=INK, bare=lambda at: False):
    """Add an inside-out black shell to the same surface, so the outline costs no draw call."""
    welded = {}
    keys = [tuple(round(v, 4) for v in p) for p in mesh.pos]
    for i in range(0, len(mesh.index), 3):
        a, b, c = mesh.index[i:i + 3]
        face = cross(sub(mesh.pos[b], mesh.pos[a]), sub(mesh.pos[c], mesh.pos[a]))
        for n in {keys[a], keys[b], keys[c]}: welded[n] = add(welded.get(n, (0, 0, 0)), unit(face))
    shell, remap = {}, []
    for i, key in enumerate(keys):
        if key not in shell:
            normal = unit(welded.get(key, (0, 1, 0)))
            shell[key] = mesh.vertex(add(mesh.pos[i], mul(normal, width)), normal if any(normal) else (0, 1, 0), DARK, 0)
        remap.append(shell[key])
    for i in range(0, len(mesh.index), 3):
        if mesh.uv[mesh.index[i]] == DARK: continue  # Already black.
        if any(bare(mesh.pos[n]) for n in mesh.index[i:i + 3]): continue
        a, b, c = (remap[n] for n in mesh.index[i:i + 3])
        if len({a, b, c}) == 3: mesh.index += [a, c, b]
    return mesh


# --- Poses: {joint: (x, y, z degrees)} plus {"joint.at": offset} ----------

def quat(x, y, z):
    """Rotate about Z, then Y, then X."""
    def times(a, b):
        (ax, ay, az, aw), (bx, by, bz, bw) = a, b
        return (aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz)
    x, y, z = (radians(v) / 2 for v in (x, y, z))
    return times(times((sin(x), 0, 0, cos(x)), (0, sin(y), 0, cos(y))), (0, 0, sin(z), cos(z)))


def fold(degrees, bun=0):
    """Bend body and bun together at the stomach."""
    return {"chest": (degrees, 0, 0), "bun_top": (degrees + bun, 0, 0)}


def idle(p):
    a = 2 * pi * p
    return fold(2 * sin(a)) | {"hat": (2.5 * sin(a - 0.7), 0, 2 * sin(a - 0.7)), "bun.at": (0, 0.018 * sin(a - 1), 0)}


def walk(p):
    """A waddle: two hops, rocking side to side. The loose bun rides up as the body drops."""
    a = 2 * pi * p
    hop, late = abs(sin(a)), abs(sin(a - 0.95))
    return fold(5 - 7 * hop, 5 * cos(2 * a)) | {
        "root": (5, 6 * cos(a), 7 * cos(a)), "root.at": (0, 0.11 * hop, 0),
        "bun": (4 * sin(2 * a), -5 * cos(a), -4.5 * cos(a - 0.6)), "bun.at": (0, 0.17 * late - 0.11 * hop - 0.02, 0),
        "hat": (6 * cos(2 * a - 0.8), 0, -5 * cos(a - 0.7))}


def slide(p):
    """Bottom first along the ground, folded 45 degrees at the stomach. build() lifts deeper buns."""
    a = 2 * pi * p
    return fold(45 + 2 * sin(a), 2 * sin(a - 1)) | {
        "root": (-66 + sin(a), 0, 2 * sin(a)), "root.at": (0, 0.215, 0.62),
        "bun.at": (0, 0.02 * sin(2 * a), 0), "hat": (-6 + 4 * sin(2 * a), 0, 3 * sin(a))}


def air(p):
    a = 2 * pi * p
    return fold(-9 + 2 * sin(a)) | {"bun.at": (0, 0.07 + 0.015 * sin(2 * a), 0), "root": (0, 0, 2 * sin(a)),
                                    "hat": (-8 + 3 * sin(2 * a), 0, 0)}


def down(_p):
    return fold(16) | {"hat": (-14, 0, 10), "bun.at": (0, -0.03, 0)}


CAST = [  # Rear back, then throw the whole body into it.
    (0.00, {}),
    (0.06, {"recoil": (-13, 0, 0), "hat": (-10, 0, 0)}),
    (0.13, {"recoil": (19, 0, 0), "recoil.at": (0, 0.03, 0.06), "hat": (15, 0, 0), "hat.at": (0, 0.02, 0)}),
    (0.20, {"recoil": (13, 0, 0), "recoil.at": (0, 0.01, 0.05), "hat": (-6, 0, 0), "hat.at": (0, 0.09, 0)}),
    (0.36, {}),
]


def loop(pose, seconds, steps):
    return [(seconds * i / steps, pose((i % steps) / steps)) for i in range(steps + 1)]


CLIPS = {
    "idle": loop(idle, 2.4, 24),
    "walk": loop(walk, 1.0, 32),  # Two hops per second. rig.gd scales it to ground speed.
    "slide": loop(slide, 0.6, 12),
    "air": loop(air, 0.5, 12),
    "down": loop(down, 0.5, 1),
    "cast": CAST,
}


# --- glTF -----------------------------------------------------------------

FORMATS = {5121: "B", 5123: "H", 5126: "f"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Reader:
    def __init__(self, path):
        data = path.read_bytes()
        size = struct.unpack_from("<I", data, 12)[0]
        self.json = json.loads(data[20:20 + size])
        self.bin = data[28 + size:]

    def view(self, index):
        v = self.json["bufferViews"][index]
        return self.bin[v.get("byteOffset", 0):][:v["byteLength"]]

    def rows(self, index):
        a = self.json["accessors"][index]
        fmt = f"<{WIDTHS[a['type']]}{FORMATS[a['componentType']]}"
        data = self.view(a["bufferView"])[a.get("byteOffset", 0):]
        return list(struct.iter_unpack(fmt, data[:struct.calcsize(fmt) * a["count"]]))


class Writer:
    def __init__(self):
        self.bin, self.views, self.accessors = bytearray(), [], []

    def view(self, data, target=None):
        self.bin += b"\0" * (-len(self.bin) % 4)
        self.views.append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
                          | ({"target": target} if target else {}))
        self.bin += data
        return len(self.views) - 1

    def rows(self, rows, component, kind, target=None, **extra):
        rows = [r if isinstance(r, tuple) else (r,) for r in rows]
        data = b"".join(struct.pack(f"<{WIDTHS[kind]}{FORMATS[component]}", *r) for r in rows)
        entry = {"bufferView": self.view(data, target), "componentType": component, "count": len(rows), "type": kind}
        if component == 5126 and kind in ("SCALAR", "VEC3"):
            # Bounds must match the stored float32 values.
            stored = list(struct.iter_unpack(f"<{WIDTHS[kind]}f", data))
            entry |= {"min": [min(c) for c in zip(*stored)], "max": [max(c) for c in zip(*stored)]}
        self.accessors.append(entry | extra)
        return len(self.accessors) - 1


BONES = {"Bun": ("bun", "bun_top"), "Hat": ("hat",)}  # Everything else rides on the body.


def load(source, node):
    prim = source.json["meshes"][node["mesh"]]["primitives"][0]
    attr, mesh = prim["attributes"], Mesh()
    mesh.pos = source.rows(attr["POSITION"])
    if "TEXCOORD_0" in attr:
        mesh.normal, mesh.uv, mesh.color = (source.rows(attr[k]) for k in ("NORMAL", "TEXCOORD_0", "COLOR_0"))
    else:  # A supplied outline: plain black, whatever the texel.
        count = len(mesh.pos)
        mesh.normal, mesh.uv, mesh.color = [(0., 1., 0.)] * count, [DARK] * count, [(0, 0, 0, 255)] * count
    mesh.index = [i for i, in source.rows(prim["indices"])]
    return mesh


def wyatt(source):
    """The original body and hat with a new bun. The source has no outline, so ink it here."""
    for node in source.json["nodes"]:
        if "mesh" not in node: continue
        part = node["name"]
        mesh = bun() if part == "Bun" else load(source, node)
        if part == "Hat": brim(mesh)
        if part == "Body": mesh.fold_lines()
        yield part, node["translation"], ink(mesh, bare=BARE[part])


def supplied(source):
    """The original parts and outlines, with the bun shortened from both ends."""
    nodes = source.json["nodes"]
    for node in nodes:
        if "translation" not in node: continue
        part, at = node["name"], node["translation"]
        mesh = load(source, node)
        low = min(p[1] for p in mesh.pos)
        for child in node.get("children", []): mesh.merge(load(source, nodes[child]))
        if part == "Bun": mesh.pos = [(x, HEM - at[1] + (y - low) * SHORT, z) for x, y, z in mesh.pos]
        mesh.pos = [add(p, at) for p in mesh.pos]
        if part != "Hat": mesh.fold_lines()
        yield part, (0, 0, 0), mesh


def build(slug):
    source = Reader(DOGS / f"{slug}.glb")
    title = "".join(word.capitalize() for word in slug.split("_"))
    joints, wizard, back = dict(JOINTS), Mesh(), 0
    joints["hat"] = ("chest", next(tuple(n["translation"]) for n in source.json["nodes"] if n["name"] == "Hat"))
    for part, at, mesh in (wyatt if slug == "wyatt_wiener" else supplied)(source):
        mesh.pos = [add(p, at) for p in mesh.pos]
        mesh.skin(*BONES.get(part, ("recoil", "chest")))
        if part == "Bun": back = -min(p[2] for p in mesh.pos)
        wizard.merge(mesh)
    # The slide is posed for Wyatt. A deeper bun needs its back lifted clear of the ground.
    lift = max(0, back - 0.484) * sin(radians(66))
    clips = CLIPS | {"slide": [(t, pose | {"root.at": add(pose["root.at"], (0, lift, 0))}) for t, pose in CLIPS["slide"]]}
    image = source.json["images"][0]
    export(slug, title, wizard, joints, clips, image, source.view(image["bufferView"]),
           {k: source.json[k] for k in ("materials", "textures", "samplers")})


def export(slug, title, wizard, joints, clips, image, pixels, look, hat=None, fit=1):
    """Write <slug>_rigged.glb. A separate hat is modelled around the hat bone and rides it, scaled to fit the head.

    A joint may add a third value, its resting scale. Poses can hold "joint.size" and ready-made quaternions too.
    """
    out = Writer()
    nodes, names = [], list(joints)
    sizes = {name: rest[2] for name, rest in joints.items() if len(rest) > 2}
    joints = {name: rest[:2] for name, rest in joints.items()}
    for name, (parent, at) in joints.items():
        node = {"name": name, "translation": list(sub(at, joints[parent][1]) if parent else at)}
        if name in sizes: node["scale"] = [sizes[name]] * 3
        children = [names.index(n) for n, (p, _) in joints.items() if p == name]
        nodes.append(node | ({"children": children} if children else {}))
    document = {"asset": {"version": "2.0", "generator": "tools/build_wizard.py"}, "scene": 0, "nodes": nodes,
                "meshes": [], "skins": [], "animations": []}
    def surface(mesh, name, skinned):
        attributes = {
            "POSITION": out.rows(mesh.pos, 5126, "VEC3", 34962),
            "NORMAL": out.rows(mesh.normal, 5126, "VEC3", 34962),
            "TEXCOORD_0": out.rows(mesh.uv, 5126, "VEC2", 34962),
            "COLOR_0": out.rows(mesh.color, 5121, "VEC4", 34962, normalized=True)}
        if skinned: attributes |= {
            "JOINTS_0": out.rows(mesh.joints, 5121, "VEC4", 34962),
            "WEIGHTS_0": out.rows(mesh.weights, 5126, "VEC4", 34962)}
        document["meshes"].append({"name": name, "primitives": [{
            "attributes": attributes, "indices": out.rows(mesh.index, 5123, "SCALAR", 34963), "material": 0}]})

    surface(wizard, title, True)
    nodes.append({"name": title, "mesh": 0, "skin": 0})
    # Bones rest unrotated, so each inverse bind matrix is a plain translation.
    binds = [(1., 0., 0., 0., 0., 1., 0., 0., 0., 0., 1., 0., -x, -y, -z, 1.) for _, (x, y, z) in joints.values()]
    document["skins"] = [{"joints": list(range(len(joints))), "skeleton": 0,
                          "inverseBindMatrices": out.rows(binds, 5126, "MAT4")}]
    nodes.append({"name": f"{title}Rigged", "children": [0, len(nodes) - 1]})
    document["scenes"] = [{"nodes": [len(nodes) - 1]}]
    if hat:
        surface(hat, f"{title}Hat", False)
        nodes[names.index("hat")]["children"] = [len(nodes)]
        nodes.append({"name": "Hat", "mesh": 1, "scale": [fit] * 3})

    for name, keys in clips.items():
        clip = {"name": name, "channels": [], "samplers": []}
        times = out.rows([t for t, _ in keys], 5126, "SCALAR")
        for track in sorted({k for _, pose in keys for k in pose}):
            joint, _, moved = track.partition(".")
            if moved == "size":
                rows, kind = [(pose.get(track, sizes.get(joint, 1)),) * 3 for _, pose in keys], "VEC3"
            elif moved:
                rest = nodes[names.index(joint)]["translation"]
                rows, kind = [add(rest, pose.get(track, (0, 0, 0))) for _, pose in keys], "VEC3"
            else:
                turns = [pose.get(track, (0, 0, 0)) for _, pose in keys]
                rows, kind = [t if len(t) == 4 else quat(*t) for t in turns], "VEC4"
            clip["samplers"].append({"input": times, "output": out.rows(rows, 5126, kind), "interpolation": "LINEAR"})
            clip["channels"].append({"sampler": len(clip["samplers"]) - 1, "target": {
                "node": names.index(joint), "path": {"": "rotation", "at": "translation", "size": "scale"}[moved]}})
        document["animations"].append(clip)

    document |= look
    document["images"] = [image | {"bufferView": out.view(pixels)}]
    out.bin += b"\0" * (-len(out.bin) % 4)
    document |= {"bufferViews": out.views, "accessors": out.accessors, "buffers": [{"byteLength": len(out.bin)}]}
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    target = DOGS / f"{slug}_rigged.glb"
    target.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out.bin))
                       + struct.pack("<I4s", len(text), b"JSON") + text
                       + struct.pack("<I4s", len(out.bin), b"BIN\0") + out.bin)
    print(f"{target.name}: {target.stat().st_size} bytes, {len(joints)} bones, "
          f"{(len(wizard.index) + (len(hat.index) if hat else 0)) // 3} triangles, clips {', '.join(clips)}")


if __name__ == "__main__":
    for slug in WIZARDS: build(slug)
