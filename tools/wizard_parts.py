"""The parts every extra wizard is made of. Standard library only.

build_roster.py writes actors/dogs/<name>_rigged.glb with the same bones and clips as the first
five (see build_wizards.py). Each file holds two meshes: the skinned sausage and
bun, and a separate "Hat" that rides the hat bone. Every hat is modelled around
the same head, with its brow line at the origin, and the Hat node scales it to
fit. To swap hats, give one wizard's Hat node another wizard's hat mesh.
"""

from math import atan2, cos, hypot, pi, sin, sqrt
import random

from build_wizards import CLIPS, FOLD, INK, JOINTS, NAMES, Mesh, add, export, mul, quat, sub, cross, unit
from model_kit import BLACK, Model, darker, lighter, turned

HEAD = 0.28  # Radius every hat is modelled for.
BROW = 0.17  # The hat sits this far below the top of the head.
RED, CREAM, MUSTARD, KETCHUP = "#b8281f", "#fff3d6", "#f2b02c", "#d3221c"
BUN, WHITE, GOLD, STEEL = "#cb9a60", "#f7f1e4", "#f0b429", "#9aa5b4"
GREEN, ONION, CHILI, BEAN = "#4e9a35", "#f3ecc8", "#6e130c", "#8c2f1b"


class Wizard(Model):
    def __init__(self, skin=RED, height=1.5, radius=0.28, sway=None, scale=1.0, stomach=0.70, lumps=None, marks=True, stand=0.0, seg=14):
        super().__init__()
        self.skin, self.height, self.girth, self.scale, self.stomach = skin, height, radius, scale, stomach
        self.wet = 0  # How many drops of water fly off him. See shake().
        self.stand = stand  # Lifts the sausage off the ground, for wizards on a stick.
        if sway: self.sway = sway
        low, high = 0.20, 0.24

        def width(y):
            if y < low: return radius * sqrt(max(0, 1 - ((low - y) / low) ** 2))
            if y > height - high: return radius * sqrt(max(0, 1 - ((y - height + high) / high) ** 2))
            return radius
        self.radius = lambda y: max(0.05, width(y))
        self.b = b = self.atlas.body.fill(skin)
        self.eye_y, self.mouth_y = height - 0.37, height - 0.60
        self.fx, self.my = 128, self.py(self.mouth_y)
        b.fill(darker(skin, 0.16), 0, 0, 62).fill(darker(skin, 0.16), 194)
        if marks:
            b.creases(7, 9, 12, 2.6, box=(8, 60, 60, 240)).creases(8, 9, 12, 2.6, box=(196, 60, 250, 240))
            for x in (92, 163): b.line([(x, 150), (x + 2, 168), (x, 186)], 4, lighter(skin), taper=0.3)
            for y in (214, 226): b.line([(84, y), (92, y + 4), (100, y + 3)], 2.6, BLACK, taper=0.2)
        rows = [0, 0.03, 0.09, low] + [low + (height - high - low) * i / 10 for i in range(1, 11)]
        rows += [height - high * k for k in (0.7, 0.42, 0.18, 0.04, 0)]
        self.lathe([(width(y), y) for y in rows], b, seg, top=height, wobble=lumps, move=self.swayed)

    def swayed(self, p):
        dx, dz = self.sway(p[1])
        return (p[0] + dx, p[1], p[2] + dz)

    def py(self, y): return (self.height - y) / self.height * 256
    def px(self, x): return 128 + x / (2 * pi * self.girth) * 256

    # --- Face

    def eyes(self, iris="#3a2415", look=(0, 0), lid=None, lids=None, size=0.105, gap=0.098, white=WHITE, y=None, lash=False,
             squint=0.0, odd=1.0):
        """lid: angry, sad, sleepy or none. Each eye is a ball with the drawing projected on its front."""
        y = self.eye_y if y is None else y
        for side in (-1, 1):
            grow = odd if side > 0 else 1
            r = self.atlas.region(44, 48, white)
            x0, y0 = 22 + look[0] * 9, 24 + look[1] * 9
            r.oval(x0, y0, 11, 13, iris, 2.5).oval(x0, y0, 5.5, 7.5, BLACK).oval(x0 - 4, y0 - 5, 2.6, 3, WHITE)
            slope = {"angry": 11 * side, "sad": -9 * side, "sleepy": 0, None: 0}[lid]
            cover = {"angry": 13, "sad": 12, "sleepy": 22, None: -4}[lid] + 20 * squint
            paint = lids or darker(self.skin, 0.12)
            edge = [(0, cover + slope * (1 if side < 0 else 1)), (44, cover - slope)]
            r.poly([(0, -2), (44, -2), edge[1], edge[0]], paint).line(edge, 4, BLACK, smooth=1)
            if lash: r.line([edge[0], (22, cover - 3), edge[1]], 7, BLACK)
            if squint: r.poly([(0, 50), (44, 50), (44, 48 - 20 * squint), (0, 48 - 20 * squint)], paint)
            x = side * gap
            dx, dz = self.sway(y)
            z = sqrt(max(0, self.girth ** 2 - x * x)) - 0.012
            self.ball((x + dx, y, z + dz), (size * grow * 0.92, size * grow * 1.12, 0.075), r, 10, 8, flat=True, shade=0)
            if lash:
                for k in (0, 1, 2):
                    at = (x + dx + side * (0.03 + 0.032 * k), y + size * (0.95 - 0.22 * k), z + dz + 0.05)
                    self.tube([(*at, 0.016), (at[0] + side * 0.05, at[1] + 0.055 - 0.012 * k, at[2] + 0.02, 0.004)], BLACK, 4, line=0)

    def brows(self, color, tilt=0.0, thick=0.026, lift=0.135, long=0.085, bush=False):
        for side in (-1, 1):
            x, y = side * 0.1, self.eye_y + lift
            path = [(x - side * long, y - tilt, 0.0), (x, y + 0.018, 0.02), (x + side * long, y + tilt, 0.0)]
            place = self.wrap(0.075)
            self.tube([(*place(p), thick * k) for p, k in zip(path, (0.8, 1.1, 0.5))], color, 5, 3 if not bush else 2,
                      line=INK * 0.7)
            if bush:
                for k in range(4):
                    at = place((x + side * long * (k / 2 - 0.7), y, 0.02))
                    self.tube([(*at, thick * 0.8), (at[0] + side * 0.035, at[1] + 0.05, at[2] + 0.03, 0.006)], color, 4, line=INK * 0.5)

    def mouth(self, wide=22, open=9, smile=5, teeth="both", n=6, gone=(), gold=(), tone=CREAM, lips=None, tongue=False, y=0, x=0, skew=0):
        """Drawn per pixel: ink edge, then teeth or tongue on a dark mouth."""
        b, cx, cy = self.b, self.fx + x, self.my + y
        rim = 3.2
        def edges(t):
            bow = 1 - t * t
            return cy - open * 0.55 * bow - smile * t * t + skew * t, cy + open * bow - smile * t * t + skew * t
        if lips: 
            up = [(cx + wide * 1.1 * t / 6, edges(t / 6)[0] - 4 - (2.5 if abs(t) in (1, 2) else 0)) for t in range(-6, 7)]
            low = [(cx + wide * 1.1 * t / 6, edges(t / 6)[1] + 5 * (1 - (t / 6) ** 2) + 1) for t in range(6, -7, -1)]
            b.poly(up + low, lips, 2.4)
        def colour(px, py):
            t = (px - cx) / wide
            if abs(t) > 1: return None
            top, low = edges(t)
            if not top <= py <= low: return None
            if teeth == "none" or low - top < 3: spot = None
            else:
                k = (t + 1) / 2 * n
                i, f = int(k), abs(k % 1 - 0.5) * 2
                mid = (top + low) / 2
                if teeth == "sharp":
                    tall = (low - top) * 0.62 * (1 - f)
                    spot = tone if py < top + tall or py > low - tall * 0.8 and i % 2 else None
                elif f > 0.80 or i in gone or teeth == "both" and abs(py - mid) < 1.3: spot = None
                elif teeth == "top" and py > top + (low - top) * 0.45: spot = None
                else: spot = GOLD if i in gold else tone
            if spot: return spot
            if tongue and hypot((px - cx) / (wide * 0.6), (py - low) / (open * 0.7)) < 1: return "#e0616e"
            return BLACK if teeth != "none" else "#4a0f16"
        b.line([(cx + wide * t / 6, edges(t / 6)[0]) for t in range(-6, 7)], rim, BLACK, smooth=1)
        b.line([(cx + wide * t / 6, edges(t / 6)[1]) for t in range(-6, 7)], rim, BLACK, smooth=1)
        for py in range(int(cy - 40), int(cy + 40)):
            for px in range(int(cx - wide), int(cx + wide) + 1):
                paint = colour(px + 0.5, py + 0.5)
                if paint: b.fill(paint, px, py, px + 1, py + 1)
        for side in (-1, 1):  # Dimples.
            y0 = cy - smile + skew * side
            b.line([(cx + side * (wide + 1), y0 - 4), (cx + side * (wide + 4), y0), (cx + side * (wide + 1), y0 + 4)], 2.6, BLACK, taper=0.3)

    def shades(self, color=BLACK, frame=BLACK, wide=0.115, tall=0.085, square=0.6, shine="#5b6b8c", y=None):
        """Opaque glasses, instead of eyes."""
        y = self.eye_y if y is None else y
        for side in (-1, 1):
            r = self.atlas.region(40, 32, color).line([(9, 24), (19, 7)], 4, shine, taper=0.6).line([(18, 25), (26, 11)], 2.4, shine)
            power = lambda v: (abs(v) ** square) * (1 if v > 0 else -1)
            shape = [(side * (wide + 0.012) + wide * power(cos(2 * pi * k / 14)), y + tall * power(sin(2 * pi * k / 14))) for k in range(14)]
            self.plate(shape, 0.035, r, self.wrap(0.05), shade=0)
            ear = self.wrap(0.03)
            self.tube([(*ear((side * (0.22 + 0.1 * k), y + 0.03, 0.01)), 0.018) for k in range(4)], frame, 4, line=INK * 0.5)
        self.tube([(*self.wrap(0.08)((x, y + 0.02, 0)), 0.018) for x in (-0.03, 0.03)], frame, 4, line=INK * 0.5)

    def specs(self, frame=BLACK, r=0.125, square=1.0, y=None):
        """Open frames worn over the eyes."""
        y = self.eye_y if y is None else y
        power = lambda v: (abs(v) ** square) * (1 if v > 0 else -1)
        for side in (-1, 1):
            place = self.wrap(0.10, 0.6)
            self.tube([(*place((side * (r + 0.005) + r * power(cos(2 * pi * k / 14)), y + r * power(sin(2 * pi * k / 14)), 0)), 0.017)
                       for k in range(14)], frame, 5, closed=True, line=INK * 0.6)
            self.tube([(*self.wrap(0.05)((side * (0.27 + 0.08 * k), y + 0.03, 0.01)), 0.015) for k in range(4)], frame, 4, line=INK * 0.5)

    # --- Hair

    def strands(self, color, w=64, h=40, seed=1, wave=3):
        r, rng = self.atlas.region(w, h, color), random.Random(seed)
        for i in range(w // 6):
            x, tint = (i + 0.5) * 6 + rng.uniform(-1.5, 1.5), (BLACK, BLACK, lighter(color, 0.28))[i % 3]
            y0, y1 = rng.uniform(0, h * 0.3), rng.uniform(h * 0.6, h)
            r.line([(x, y0), (x + wave, (y0 + y1) / 2), (x - wave / 2, y1)], 2.2, tint, taper=0.2)
        return r

    def beard(self, color, wide=0.24, long=0.4, drop=0.085, point=1.0, ragged=0.03, seed=3, up=0.24, thick=0.10):
        y, paint = self.mouth_y - drop, self.strands(color, seed=seed)
        self.drape(-wide, wide, lambda x: y + up * (x / wide) ** 2,
                   lambda x: y + up * (x / wide) ** 2 * 0.5 - long * (1 - abs(x / wide) ** (1.2 + point)) - 0.05
                   - ragged * (round(x / wide * 5) % 2), thick, paint, self.wrap(0.01), cols=10, rows=4)

    def mustache(self, color, kind="handlebar", y=None):
        y = self.mouth_y + 0.075 if y is None else y
        shapes = {
            "handlebar": [(0, .02, .028), (.07, .012, .042), (.14, -.02, .032), (.20, .01, .02), (.225, .06, .010)],
            "walrus": [(0, .02, .04), (.06, .0, .055), (.12, -.045, .05), (.16, -.10, .02)],
            "thin": [(0.012, .0, .012), (.06, .005, .016), (.12, -.022, .008)],
            "fu": [(0.01, .02, .022), (.08, .015, .03), (.14, -.05, .026), (.155, -.18, .022), (.145, -.32, .006)],
        }[kind]
        place = self.wrap(0.035)
        for side in (-1, 1):
            self.tube([(*place((side * a, y + b, 0)), r) for a, b, r in shapes], color, 6, 3, line=INK * 0.8)

    # --- Food

    def squiggle(self, color, y0=0.62, y1=0.08, amp=20, turns=4, width=9):
        top, low = self.py(y0), self.py(y1)
        points = [(self.fx + amp * (1 if i % 2 else -1) * (0.4 if i in (0, turns) else 1), top + (low - top) * i / turns) for i in range(turns + 1)]
        self.b.line(points, width, color, 3, smooth=8)
        self.b.line([(x - 1.5, y - 2) for x, y in points], 2, lighter(color, 0.6), smooth=8)
        return points

    def bacon(self, bands=4, y0=0.95, y1=0.1, wide=17):
        """A spiral that meets itself at the back."""
        b, top, step = self.b, self.py(y0), (self.py(y1) - self.py(y0)) / bands
        for n in range(-1, bands):
            path = lambda off: [(x, top + step * (n + x / 256) + off + 3 * sin(x / 256 * 6 * pi)) for x in range(-8, 273, 8)]
            b.line(path(0), wide, "#a5352a", 3, smooth=1)
            b.line(path(-wide * 0.27), 3.4, "#f0c39a", smooth=1).line(path(wide * 0.2), 2.4, "#e59c78", smooth=1)
            b.line(path(wide * 0.38), 2.4, "#6d1a18", smooth=1)

    def grill(self, count=5, color="#4a130f", y0=0.95, y1=0.15):
        for i in range(count):
            y = self.py(y0 + (y1 - y0) * i / max(1, count - 1))
            self.b.line([(-6, y + 9), (64, y - 6), (128, y + 9), (192, y - 6), (262, y + 9)], 6, color)

    def chunks(self, color, count, size=0.05, y0=0.62, y1=0.08, wide=0.17, seed=1, kind="box", gap=0.0, tint=None):
        rng, place = random.Random(seed), self.wrap(gap)
        for i in range(count):
            y = y1 + (y0 - y1) * (i + rng.random() * 0.7) / count
            x = wide * ((i * 0.618 + 0.3 + rng.random() * 0.1) % 1 * 2 - 1)
            at, turn = place((x, y, size * 0.25)), tuple(rng.uniform(-40, 40) for _ in range(3))
            if kind == "box": self.box(at, (size, size, size * 0.8), color, turn)
            elif kind == "bean": self.ball(at, (size, size * 0.62, size * 0.6), color, 7, 5, INK * 0.8, turn)
            elif kind == "ring":
                ring = [(*add(at, turned(*turn)((cos(a) * size, sin(a) * size, 0.01))), size * 0.3) for a in (2 * pi * k / 8 for k in range(8))]
                self.tube(ring, color, 5, closed=True, line=INK * 0.7)
                self.ball(at, (size * 0.8, size * 0.8, size * 0.25), tint or lighter(color), 6, 4, 0, turn)

    def heap(self, color, y0=0.62, y1=0.08, wide=0.19, thick=0.07, drips=5, seed=2, marks=6):
        """A sauce that lies on the front of the sausage and runs."""
        r = self.atlas.region(56, 56, color).blotches(seed, 8, lighter(color, 0.16), 5).creases(seed, marks, 8, 2.2)
        rng = random.Random(seed)
        offs = [rng.uniform(-0.05, 0.05) for _ in range(12)]
        self.drape(-wide, wide, lambda x: y0 + offs[int((x + wide) / wide * 5)] * 0.7,
                   lambda x: y1 + 0.10 * (x / wide) ** 2 + offs[int((x + wide) / wide * 5.4)] * (drips / 5), thick, r, self.wrap(), cols=10, rows=5)

    # --- Bun

    def bun(self, color=BUN, low=0.24, high=1.06, gap=51, thick=0.13, wide=1.0, lip=None, marks=8, lump=None, paint=None, lining=None):
        """A padded C with the opening at the front. s runs from one lip round the back to the other."""
        r = self.atlas.region(164, 96, color)
        lip = lip or lighter(color, 0.28)
        r.fill(darker(color, 0.10), 0, 74).fill(lip, 0, 0, 20).fill(lip, 144)
        if paint: paint(r)
        if marks: r.creases(5, marks, 13, 2.8, box=(28, 12, 136, 84)).creases(6, 3, 8, 2.4, box=(5, 20, 15, 80)).creases(9, 3, 8, 2.4, box=(149, 20, 159, 80))
        pad = [(0, .88, 0), (.035, .92, .55), (.11, .97, .9), (.24, 1.01, 1), (.38, 1.02, 1), (.5, 1.02, 1), (.62, 1.02, 1),
               (.76, 1.0, 1), (.89, .95, .9), (.965, .90, .55), (1, .87, 0)]
        turn, points, st, dims = gap * pi / 180, [], [], []
        rx, rz, n = 0.30 + thick * 1.06, 0.29 + thick, 14
        rx, rz = rx * wide * max(1, self.girth / HEAD), rz * wide * max(1, self.girth / HEAD)
        spots = [(turn + (2 * pi - 2 * turn) * i / n, 0, 0.10 + 0.8 * i / n) for i in range(n + 1)]
        spots += [(2 * pi - turn, 60, 0.95), (2 * pi - turn, 120, 0.99)]
        spots += [(turn + (2 * pi - 2 * turn) * i / 8, 180, 0.01) for i in range(8, -1, -1)]
        spots += [(turn, 120, 0.01), (turn, 60, 0.05)]
        for k, width, puff in pad:
            for a, bend, s in spots + spots[:1]:
                t = thick * puff * (lump(a, k) if lump and bend < 180 else 1)
                if bend and bend < 180: t *= 1.12
                out, along = bend * pi / 180, -1 if a < pi else 1
                nx, nz = sin(a), cos(a)
                tx, tz = cos(a) * along, -sin(a) * along
                x = nx * rx * width + t * (nx * cos(out) + tx * sin(out))
                z = nz * rz * width + t * (nz * cos(out) + tz * sin(out))
                dx, dz = self.sway(low + (high - low) * k)
                points.append((x + dx, low + (high - low) * k, z + dz))
                st.append((s, 1 - k))
                dims.append(0.42 if bend == 180 else 1)
        self.lip = lambda k, a=turn, w=1.0: (sin(a) * (rx + thick * w), low + (high - low) * k, cos(a) * (rz + thick * w))
        cols, faces = len(spots), []
        for row in range(len(pad) - 1):
            for c in range(cols):
                p = row * (cols + 1) + c
                faces += [(p, p + 1, p + cols + 2), (p, p + cols + 2, p + cols + 1)]
        self.on("bun").part(points, st, faces, r, dim=lambda i: dims[i])
        self.on("body")
        return r

    def rim(self, k, color, size=0.05, seg=6, bumps=0, front=True, reach=0.75, smooth=1):
        """A roll of trim that follows the bun at height k: fur, piping, a hem."""
        turn = 0.62
        count = bumps or 14
        self.on("bun")
        path = []
        for i in range(count + 1):
            x, y, z = self.lip(k, turn + (2 * pi - 2 * turn) * i / count, reach)
            path.append((x, y, z, size * (1.25 if bumps and i % 2 else 0.95)))
        self.tube(path, color, seg, smooth)
        self.on("body")

    # --- Out

    def save(self, slug):
        title = "".join(word.capitalize() for word in slug.split("_"))
        top, s = self.height - BROW, self.stomach
        joints = {k: (p, (at[0], s if at[1] == 0.70 else at[1], at[2])) for k, (p, at) in JOINTS.items()}
        dx, dz = self.sway(top)
        joints["hat"] = ("chest", (dx, top, dz))
        body, bun = self.layers["body"], self.layers["bun"]
        for mesh, (lower, upper) in ((body, ("recoil", "chest")), (bun, ("bun", "bun_top"))):
            for step in (-0.6, 0, 0.6): mesh.slice(s + step * FOLD)
            for _, y, _ in mesh.pos:
                k = min(1, max(0, (y - s + FOLD) / (2 * FOLD)))
                k = k * k * (3 - 2 * k)
                mesh.joints.append((NAMES.index(lower), NAMES.index(upper), 0, 0))
                mesh.weights.append((1 - k, k, 0, 0))
        whole = body
        whole.merge(bun)
        whole.pos = [mul(add(p, (0, self.stand, 0)), self.scale) for p in whole.pos]
        joints = {k: (p, add(at, (0, self.stand if p else 0, 0))) for k, (p, at) in joints.items()}
        joints = {k: (p, mul(at, self.scale)) for k, (p, at) in joints.items()}
        clips = clips_for(self.scale)
        # Every bun is a different depth. Rest each one on the ground in the slide.
        lift = -0.02 - min(floor_of(whole, joints, pose) for _, pose in clips["slide"][::3])
        clips["slide"] = [(t, pose | {"root.at": add(pose["root.at"], (0, lift, 0))}) for t, pose in clips["slide"]]
        if self.wet:
            for i, (_, pose) in enumerate(clips["walk"]):  # A wet dog's shimmy.
                pose["chest"] = add(pose["chest"], (0, 8 * sin(8 * pi * i / (len(clips["walk"]) - 1)), 0))
            self.shake(whole, joints, clips)
        look = {"materials": [{"name": slug, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1}}],
                "textures": [{"source": 0, "sampler": 0}],
                "samplers": [{"magFilter": 9728, "minFilter": 9728, "wrapS": 33071, "wrapT": 33071}]}
        export(slug, title, whole, joints, clips, {"name": slug, "mimeType": "image/png"}, self.atlas.png(), look,
               self.layers["hat"], self.girth / HEAD * self.scale)


    def shake(self, whole, joints, clips):
        """Water flung off as he moves. Each drop has a bone, so the clips carry it anywhere the model is shown.

        A drop leaves the skin, flies, falls and shrinks to nothing, then starts again out of sight.
        """
        gone, rest = 0.001, (0, self.stomach, 0)  # Resting inside the body keeps the model's bounds its own.
        r = self.atlas.region(32, 24, "#8fd8f4").fill("#5fb4de", 0, 17).oval(19, 11, 3.5, 4.5, WHITE)
        self.layers["drop"] = drop = Mesh()
        self.on("drop").lathe([(.03, -.064), (.055, -.04), (.062, -.005), (.045, .04), (.018, .085), (.0, .12)], r, 8, INK * .75)
        self.on("body")
        rng, falls = random.Random(4), {
            # clip: (drops, first launch, spacing, share of the clip in flight, speed out, speed (x, y, z), gravity)
            "idle": (3, .0, .33, .26, .10, (0, .0, 0), 3.2),
            "walk": (self.wet, None, None, .44, 1.5, (0, 1.5, -1.3), 6.5),
            "slide": (self.wet, .0, 1 / self.wet, .70, 1.0, (0, 1.9, -2.6), 6.0),
            "air": (self.wet, .0, 1 / self.wet, .80, 1.1, (0, 1.1, -1.2), 5.0),
            "down": (0, 0, 0, 0, 0, (0, 0, 0), 0)}
        skin = [(i * 2.4 + rng.uniform(-.3, .3), rng.uniform(.45, .93) * self.height, rng.uniform(.8, 1.25)) for i in range(self.wet)]
        for n in range(self.wet):
            name = f"drop_{n + 1}"
            index = len(joints)
            joints[name] = ("root", rest, gone)
            mesh = Mesh()
            mesh.merge_plain(drop)
            mesh.pos = [add(p, rest) for p in mesh.pos]
            mesh.joints, mesh.weights = [(index, 0, 0, 0)] * len(mesh.pos), [(1., 0., 0., 0.)] * len(mesh.pos)
            whole.merge(mesh)
        bones = {k: v[:2] for k, v in joints.items() if not k.startswith("drop")}
        for clip, (count, first, gap, share, out, drift, pull) in falls.items():
            keys = clips[clip]
            steps, seconds = len(keys) - 1, keys[-1][0]
            for n, (a, y, size) in enumerate(skin):
                name = f"drop_{n + 1}"
                # The run throws half of them at each landing.
                when = n % 2 * .5 + n // 2 * .045 if first is None else first + gap * n
                start, life = round(when * steps) % steps, max(3, round(share * steps))
                point = (sin(a) * self.radius(y), y, cos(a) * self.radius(y))
                frame = frames_of(bones, keys[start][1])["chest" if y > self.stomach else "recoil"]
                at, way = frame(point), sub(frame(add(point, (sin(a), 0, cos(a)))), frame(point))
                speed = add(mul(way, out * size), drift)
                for i, (_, pose) in enumerate(keys):
                    age = (i - start) % steps
                    t = (age if age <= life else 0) / steps * seconds
                    p = add(at, add(mul(speed, t), (0, -pull * t * t / 2, 0)))
                    now = add(speed, (0, -pull * t, 0))
                    alive = n < count and 0 < age < life and p[1] > .09
                    x, y2, z, w = quat(*pose.get("root", (0, 0, 0)))
                    back = (-x, -y2, -z, w)
                    pose[f"{name}.at"] = sub(spun(back, sub(p, pose.get("root.at", (0, 0, 0)))), rest)
                    pose[name] = times(back, tail(now))
                    pose[f"{name}.size"] = size * min(1, 1.6 * (1 - age / life) + .25) if alive else gone


def times(a, b):
    (ax, ay, az, aw), (bx, by, bz, bw) = a, b
    return (aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz)


def spun(q, p):
    t = mul(cross(q[:3], p), 2)
    return add(add(p, mul(t, q[3])), cross(q[:3], t))


def tail(speed):
    """Turn a drop, which points up, so its tail trails behind."""
    x, y, z = unit(mul(speed, -1))
    if y < -.999: return (1., 0., 0., 0.)
    size = sqrt(2 * (1 + y))
    return (z / size, 0., -x / size, size / 2)


def clips_for(scale):
    """The original clips, with the hat hopping on its own beat as well as the bun."""
    beat = lambda f: (lambda i, n: max(0, f(2 * pi * i / n)))
    hops = {
        "idle": beat(lambda a: 0.012 * (1 + sin(a - 1.7))),
        # The hat leaves late as the body lands, then drops back on.
        "walk": beat(lambda a: 0.13 * abs(sin(a - 0.62)) - 0.08 * abs(sin(a))),
        "slide": beat(lambda a: 0.022 * (1 + sin(2 * a - 0.8))),
        "air": beat(lambda a: 0.085 + 0.018 * sin(2 * a - 0.9)),
    }
    out = {}
    for name, keys in CLIPS.items():
        made = []
        for i, (t, pose) in enumerate(keys):
            pose = dict(pose)
            if name in hops: pose["hat.at"] = (0, hops[name](i % (len(keys) - 1), len(keys) - 1), 0)
            made.append((t, {k: mul(v, scale) if k.endswith(".at") else v for k, v in pose.items()}))
        out[name] = made
    return out


def frames_of(joints, pose):
    """For each joint, a function that carries a resting point to where the pose puts it."""
    frames = {}
    for name, (parent, at) in joints.items():
        def move(p, name=name, parent=parent, at=at):
            x, y, z, w = quat(*pose.get(name, (0, 0, 0)))
            p = sub(p, at)
            t = mul(cross((x, y, z), p), 2)
            p = add(add(add(p, mul(t, w)), cross((x, y, z), t)), add(at, pose.get(f"{name}.at", (0, 0, 0))))
            return frames[parent](p) if parent else p
        frames[name] = move
    return frames


def floor_of(mesh, joints, pose):
    """The lowest point of a posed mesh."""
    frames = frames_of(joints, pose)
    lowest = 9
    for p, j, w in zip(mesh.pos, mesh.joints, mesh.weights):
        lowest = min(lowest, sum(frames[NAMES[n]](p)[1] * k for n, k in zip(j, w) if k))
    return lowest


# --- Hats. Modelled around a head of radius HEAD whose brow line is y = 0 -----

def felt(w, color, marks=4, width=96, height=40, band=None):
    r = w.atlas.region(width, height, color).fill(darker(color, 0.14), 0, height * 0.72)
    if band: r.fill(band, 0, height * 0.74).fill(BLACK, 0, height * 0.70, None, height * 0.75)
    return r.creases(11, marks, 10, 2.4, box=(6, 5, width - 6, height * 0.62)) if marks else r


def brim(w, color, rx=0.5, rz=None, curl=None, y=0.0, thick=0.03, seg=18, inner=0.24, **more):
    rz = rz or rx
    curl = curl or (lambda a: 0)
    def move(p):
        k = max(0, hypot(p[0] / rx, p[2] / rz) - 0.5) * 2
        a = 0 if not (p[0] or p[2]) else atan2(p[0] / rx, p[2] / rz)
        return (p[0], p[1] + y + curl(a) * k * k, p[2])
    mid = ((rx + inner) / 2, (rz + inner) / 2)
    w.lathe([(inner, inner, 0), (*mid, -0.004), (rx, rz, 0), (rx, rz, thick), (*mid, thick + 0.004), (inner, inner, thick)], color, seg, move=move, shade=0.5, **more)


def fedora(w, color, band, tilt=0, feather=None):
    move = turned(0, 0, tilt)
    r = felt(w, color, 4)
    def dent(p):
        k = max(0, (p[1] - 0.2) / 0.14)
        return move((p[0] * (1 - .22 * k * (p[2] > 0)), p[1] - .07 * k * (abs(p[0]) < .1), p[2]))
    w.lathe([(.29, .0), (.285, .12), (.26, .24), (.21, .32), (.09, .34)], r, 14, move=dent)
    def curl(a): return .07 * abs(sin(a)) - .05 * max(0, cos(a))
    rx, rz = .47, .50
    def bend(p):
        k = max(0, hypot(p[0], p[2]) - .25) / .24
        a = atan2(p[0], p[2]) if p[0] or p[2] else 0
        return move((p[0], p[1] + curl(a) * k * k, p[2]))
    w.lathe([(.24, 0), (.37, -.004), (rx, rz, 0), (rx, rz, .028), (.37, .032), (.24, .03)], color, 18, move=bend, shade=.5)
    w.lathe([(.295, .03), (.298, .10), (.27, .105)], band, 14, line=INK * .6, move=move)
    if feather: w.tube([(*move(p), r) for p, r in (((.29, .06, .05), .015), ((.32, .2, .0), .04), ((.36, .36, -.06), .006))], feather, 5, 2, squash=.4)


def cap(w, color, bill, sideways=0, button=None, front=None, bill_long=.30, puff=1.0):
    r = w.atlas.region(96, 44, color)
    if front: r.fill(front, 30, 0, 66)
    for x in (16, 48, 80) if not front else (12, 30, 66, 84): r.line([(x, 0), (x, 44)], 2, BLACK, smooth=1)
    move = turned(0, sideways, 0)
    w.lathe([(.298, -.05), (.305 * puff, .06), (.27 * puff, .17), (.17 * puff, .24), (.05, .265)], r, 14, move=move)
    w.ball(move((0, .27, 0)), (.035, .02, .035), button or bill, 6, 4, INK * .7)
    shape = [(-.25, .10), (-.27, .24), (-.18, .24 + bill_long * .8), (0, .24 + bill_long), (.18, .24 + bill_long * .8), (.27, .24), (.25, .10)]
    w.plate(shape, .035, bill, lambda p: move((p[0], p[2] - .035 - .9 * p[0] ** 2 - .25 * max(0, p[1] - .25), p[1])), smooth=2, shade=.4)
    return r


def helmet(w, paint, tall=.30, rim=.32, low=-.05, seg=14, **more):
    w.lathe([(rim, low), (rim, low + .08), (rim * .93, tall * .45), (rim * .66, tall * .82), (.06, tall)], paint, seg, **more)


def horn(w, color, side, path=((.28, .08, 0, .075), (.42, .12, 0, .065), (.50, .26, 0, .045), (.47, .42, 0, .008)), tip=None):
    w.tube([(side * x, y, z, r) for x, y, z, r in path], color, 7, 3)


def curls(w, color, at, size, count, seed=1, spread=(.30, .16, .28), line=INK):
    """A loose pile of round locks."""
    rng = random.Random(seed)
    for i in range(count):
        a, up = i * 2.4, (i + .5) / count
        r = sqrt(max(0, 1 - up * up))
        p = (sin(a) * r * spread[0], up * spread[1], cos(a) * r * spread[2])
        w.ball(add(at, p), size * rng.uniform(.85, 1.15), color, 7, 5, line)

