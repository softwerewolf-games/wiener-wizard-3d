"""Animated masks with square frames in row-major order."""
from dataclasses import dataclass, replace

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from .noise import Mask, Noise, fbm, uv
from .pack import atlas

GRIDS = ("3x3", "3x4", "4x4", "4x5", "5x5")


@dataclass(frozen=True)
class Animation:
    stylize: int = 0
    threshold: float = 0.09


@dataclass(frozen=True)
class Lightning(Animation):
    branches: int = 6
    roughness: float = 0.21
    thickness: float = 0.016


@dataclass(frozen=True)
class Burst(Animation):
    erosion: float = 0.76
    thickness: float = 0.15


@dataclass(frozen=True)
class Flame(Animation):
    warp: float = 0.34
    width: float = 0.25


@dataclass(frozen=True)
class Smoke(Animation):
    buoyancy: float = 0.052
    confinement: float = 0.35
    impulse: float = 2.6


@dataclass(frozen=True)
class Detonation(Animation):
    lobes: int = 9
    turbulence: float = 0.16


PRESETS = {
    "lightning": Lightning(), "smoke": Smoke(), "flame": Flame(), "burst": Burst(),
    "detonation": Detonation(stylize=6),
}


def detonation(n: int, count: int, seed: int, p: Detonation) -> list[Mask]:
    """A fast hot core separates into independently cooling, rising lobes."""
    if not 3 <= p.lobes <= 24 or not 0 <= p.turbulence <= 0.5:
        raise ValueError("invalid detonation lobes or turbulence")
    rng = np.random.default_rng(seed)
    x, y = uv(n)
    dx, dy = x * 2 - 1, y * 2 - 1
    lobes = []
    for i in range(p.lobes):
        angle = (i + rng.uniform(-0.26, 0.26)) * np.pi * 2 / p.lobes
        lobes.append((np.cos(angle).item(), np.sin(angle).item(),
                      rng.uniform(0.22, 0.38), rng.uniform(0.68, 1.15)))
    frames = []
    for t in np.linspace(0, 1, count).tolist():
        spread = 1 - (1 - t)**5
        lift = 0.19 * t
        field = 1.65 - np.hypot(dx, dy + lift) / (0.12 + spread * 0.35) - 2.7 * t
        rough = fbm(x, y + t * 0.26, seed, Noise(5, 4)) * p.turbulence
        for a, b, radius, life in lobes:
            dist = np.hypot(dx - a * spread * 0.49, dy + lift - b * spread * 0.45)
            lobe = 1.25 - (dist + rough) / (radius * (0.21 + spread)) - (t / life)**1.6
            field = np.maximum(field, lobe)
        frames.append(np.clip(field, 0, 1) * (1 - t**5))
    return frames


def _bolt(a: np.ndarray, b: np.ndarray, rng: np.random.Generator,
          roughness: float, depth: int) -> list[np.ndarray]:
    if depth == 0:
        return [a]
    delta = b - a
    normal = np.array([-delta[1], delta[0]])
    mid = (a + b) / 2 + normal * rng.uniform(-roughness, roughness)
    return (_bolt(a, mid, rng, roughness, depth - 1)
            + _bolt(mid, b, rng, roughness, depth - 1))


def lightning(n: int, count: int, seed: int, p: Lightning) -> list[Mask]:
    if not 0 <= p.branches <= 32 or not 0 < p.thickness < 0.2 or not 0 <= p.roughness <= 0.4:
        raise ValueError("invalid bolt geometry")
    rng = np.random.default_rng(seed)
    start, end = np.array([0.48, 0.06]), np.array([0.52, 0.94])
    spine = _bolt(start, end, rng, p.roughness, 4) + [end]
    frames = []
    scale = n * 3
    for i in range(count):
        phase = i / (count - 1)
        image = Image.new("L", (scale, scale))
        pen = ImageDraw.Draw(image)
        width = max(2, round(scale * p.thickness * rng.uniform(0.7, 1.15)))

        def stroke(points: list[np.ndarray], brightness: int, weight: float) -> None:
            coords = np.clip(np.array(points), 0.04, 0.96) * scale
            pen.line(list(map(tuple, coords)), fill=brightness,
                     width=max(1, round(width * weight)), joint="curve")

        path = []
        for a, b in zip(spine, spine[1:]):
            path.extend(_bolt(a, b, rng, p.roughness * 1.35, 2))
        path.append(end)
        for j in range(p.branches):
            root = path[rng.integers(4, 48)]
            target = root + np.array([(-1)**j * rng.uniform(0.09, 0.32), rng.uniform(0.06, 0.28)])
            target = np.clip(target, 0.06, 0.94)
            branch = _bolt(root, target, rng, p.roughness, 4) + [target]
            stroke(branch, 185, 0.42)
            fork = branch[8] + rng.uniform(-0.12, 0.12, 2)
            stroke(_bolt(branch[8], fork, rng, p.roughness, 3) + [fork], 145, 0.24)
        stroke(path, 255, 1)
        image = image.resize((n, n), Image.Resampling.LANCZOS)
        core = np.asarray(image, dtype=np.float32)
        near = np.asarray(image.filter(ImageFilter.GaussianBlur(n * 0.014)))
        far = np.asarray(image.filter(ImageFilter.GaussianBlur(n * 0.044)))
        field = (core + 0.92 * near.astype(np.float32) + 1.05 * far) / 255
        frames.append(np.clip(field * rng.uniform(0.72, 1.32), 0, 1) * (1 - phase**4))
    return frames


def burst(n: int, count: int, seed: int, p: Burst) -> list[Mask]:
    if not 0 < p.thickness < 0.5 or not 0 <= p.erosion <= 1:
        raise ValueError("invalid ring thickness or erosion")
    x, y = uv(n)
    dx, dy = 2 * x - 1, 2 * y - 1
    r = np.hypot(dx, dy)
    angle = np.arctan2(dy, dx)
    ripple = fbm(x, y, seed, Noise(6, 4))
    chips = fbm(np.cos(angle) + r * 0.4, np.sin(angle), seed + 10, Noise(4, 3))
    frames = []
    for t in np.linspace(0, 1, count).tolist():
        radius = 0.09 + 0.79 * (1 - (1 - t)**2.4)
        width = p.thickness * (1 - 0.72 * t)
        offset = (radius + ripple * 0.1 * t - r) / width
        front = np.exp(-((offset - 0.12) / 0.33)**2)
        wake = np.clip(1 - np.abs(offset - 0.58) / (1.3 + chips), 0, 1)
        field = np.maximum(front, wake * 0.72)
        band = np.clip(1.5 - np.abs(offset - 0.5), 0, 1)
        field += band * p.erosion * (chips * 1.8 + ripple - 1.85 * t**3) * t
        frames.append(np.clip(field, 0, 1) * (1 - t**8))
    return frames


def flame_frame(n: int, seed: int, phase: float, p: Flame) -> Mask:
    """One cycle of upward advection. Phase 1 samples the same field as 0."""
    if not 0 < p.width <= 0.4 or not 0 <= p.warp <= 1:
        raise ValueError("invalid flame width or warp")
    x, y = uv(n)
    h = np.clip((0.94 - y) / 0.9, 0, 1)
    scroll = y + (phase % 1)
    curl = fbm(x, scroll, seed, Noise(3, 3, stretch=1.5))
    drift = x - 0.5 + p.warp * curl * (0.25 + h)
    flow = fbm(x + 0.12 * curl, scroll, seed + 20, Noise(8, 3, stretch=4))
    # Round foot, narrow crown and detached tongues at higher elevations.
    profile = (1 - h)**0.94 * np.sqrt(np.clip(h * 9, 0, 1))
    heat = profile - np.abs(drift) / p.width + flow * (0.26 + 0.98 * h)
    foot = np.clip((0.945 - y) * 32, 0, 1)
    tip = np.clip((y - 0.05) * 5.5, 0, 1)
    return np.clip(heat * 1.24, 0, 1) * foot * tip


def flame(n: int, count: int, seed: int, p: Flame) -> list[Mask]:
    return [flame_frame(n, seed, i / count, p) for i in range(count)]


def _advect(fields: Mask, x: Mask, y: Mask) -> Mask:
    """Semi-Lagrangian backtrace with bilinear sampling of all three fields."""
    n = fields.shape[-1]
    sx = np.clip(x - fields[0], 0, n - 1.01)
    sy = np.clip(y - fields[1], 0, n - 1.01)
    i, j = sx.astype(np.int32), sy.astype(np.int32)
    sx -= i
    sy -= j
    top = fields[:, j, i] * (1 - sx) + fields[:, j, i + 1] * sx
    bottom = fields[:, j + 1, i] * (1 - sx) + fields[:, j + 1, i + 1] * sx
    return top * (1 - sy) + bottom * sy


def _forces(u: Mask, v: Mask, density: Mask, p: Smoke) -> None:
    v -= p.buoyancy * density
    curl = np.gradient(v, axis=1) - np.gradient(u, axis=0)
    ny, nx = np.gradient(np.abs(curl))
    strength = curl * p.confinement / (np.hypot(nx, ny) + 1e-5)
    u += ny * strength
    v -= nx * strength
    divergence = np.gradient(u, axis=1) + np.gradient(v, axis=0)
    pressure = np.zeros_like(u)
    for _ in range(10):
        pressure[1:-1, 1:-1] = 0.25 * (
            pressure[2:, 1:-1] + pressure[:-2, 1:-1]
            + pressure[1:-1, 2:] + pressure[1:-1, :-2] - divergence[1:-1, 1:-1]
        )
    u -= np.gradient(pressure, axis=1)
    v -= np.gradient(pressure, axis=0)


def smoke(n: int, count: int, seed: int, p: Smoke) -> list[Mask]:
    if not 0 <= p.buoyancy <= 0.2 or not 0 <= p.confinement <= 1 or not 0 < p.impulse <= 5:
        raise ValueError("invalid fluid settings")
    side = 112
    y, x = np.indices((side, side), dtype=np.float32)
    dx, dy = x - side / 2, y - side * 0.62
    rng = np.random.default_rng(seed)
    density = 0.82 * np.exp(-(dx**2 + dy**2) / 70)
    u, v = np.zeros_like(x), np.zeros_like(y)
    for angle in np.linspace(0, 2 * np.pi, 7, endpoint=False).tolist():
        tx, ty = np.cos(angle).item(), np.sin(angle).item()
        blob = np.exp(-((dx - tx * 10)**2 + (dy - ty * 10)**2) / rng.uniform(14, 42))
        density = np.maximum(density, blob * rng.uniform(0.65, 1.15))
        push = p.impulse * blob * rng.uniform(0.7, 1.4)
        u += tx * push
        v += (ty - 0.48) * push
        # Shed a vortex along the edge of each expanding lobe.
        ox, oy = dx - tx * 17, dy - ty * 17
        spin = np.exp(-(ox**2 + oy**2) / 85) * (0.31 if tx > 0 else -0.31)
        u -= oy * spin
        v += ox * spin
    u += fbm(x / side, y / side, seed, Noise(7, 3)) * 1.6
    v += fbm(x / side, y / side, seed + 10, Noise(7, 3)) * 1.6
    density += 0.25 * fbm(x / side, y / side, seed + 100, Noise(11, 3))
    density = np.clip(density, 0, 1) * np.exp(-((dx**2 + dy**2) / 330)**3)
    fields = np.stack([u, v, density])
    frames = []
    step = 0
    # Fixed simulation timeline, independent of playback frame count.
    for phase in np.linspace(0, 1, count).tolist():
        while step < round(phase * 48):
            fields = _advect(fields, x, y)
            if step < 5:
                fields[2] = np.maximum(fields[2], density * (1 - step / 12))
            _forces(*fields, p)
            fields[:2] *= 0.98
            fields[:, [0, -1], :] = fields[:, :, [0, -1]] = 0
            step += 1
        value = np.clip(fields[2] * 1.18 - phase**2 * 0.5, 0, 1) * (1 - phase**4)
        frame = Image.fromarray(value).resize((n, n), Image.Resampling.BICUBIC)
        frames.append(np.clip(np.asarray(frame), 0, 1))
    return frames


def stylize(frame: Mask, steps: int, threshold: float) -> Mask:
    value = np.clip((frame - threshold) / (1 - threshold), 0, 1)
    return np.rint(np.sqrt(value) * (steps - 1)) / (steps - 1)


def generate(preset: str, size: int, seed: int, grid: str = "4x4", **params) -> Mask:
    if grid not in GRIDS:
        raise ValueError("unsupported grid")
    p = replace(PRESETS[preset], **params)
    valid_steps = isinstance(p.stylize, int) and (p.stylize == 0 or 2 <= p.stylize <= 256)
    if not valid_steps or not 0 <= p.threshold < 1:
        raise ValueError("stylize must be 0 or 2–256 and threshold in [0, 1)")
    cols, rows = map(int, grid.split("x"))
    n = size // max(cols, rows)
    animator = {
        "lightning": lightning, "smoke": smoke, "flame": flame, "burst": burst,
        "detonation": detonation,
    }[preset]
    frames = animator(n, cols * rows, seed, p)
    for i, frame in enumerate(frames):
        if p.stylize:
            frame = stylize(frame, p.stylize, p.threshold)
        frame[:2] = frame[-2:] = frame[:, :2] = frame[:, -2:] = 0
        frames[i] = frame
    return atlas(frames, cols, rows).astype(np.float32)
