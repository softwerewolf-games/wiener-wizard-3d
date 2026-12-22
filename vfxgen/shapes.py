"""Signed distance masks. Distances are in units of half the canvas width."""
import math
from dataclasses import dataclass, replace

import numpy as np
from PIL import Image

from .noise import Mask, Noise, fbm


@dataclass(frozen=True)
class Shape:
    radius: float = 0.82
    inner: float = 0.34
    points: int = 5
    thickness: float = 0.1
    rotation: float = 0.0
    hardness: float = 1.0
    outline: bool = False
    breakup: float = 0.0
    curve: str = "smoothstep"
    samples: int = 3


PRESETS = {
    "circle": Shape(),
    "ring": Shape(thickness=0.12),
    "star": Shape(radius=0.91),
    "starburst": Shape(radius=0.93, points=24, inner=0.18),
    "polygon": Shape(points=6),
    "cross": Shape(thickness=0.34),
    "flare": Shape(radius=0.92, thickness=0.067, inner=0.255),
    "glow": Shape(radius=0.94),
    "claw": Shape(points=3, thickness=0.1, rotation=32),
    "triangle": Shape(points=3),
    "splat": Shape(points=11, radius=0.88),
    "crown": Shape(points=7, radius=0.9),
    "drop": Shape(radius=0.87),
    "bubble": Shape(radius=0.83, thickness=0.11),
    "shard": Shape(radius=0.91),
    "ribbon": Shape(radius=0.92),
    "spark": Shape(radius=0.91),
}


def variant(preset: str, seed: int) -> Shape:
    """Vary geometry as well as random detail, even for clean primitives."""
    base = PRESETS[preset]
    if seed == 1:
        return base
    rng = np.random.default_rng(seed)
    counts = {"star": (4, 10), "starburst": (14, 36), "polygon": (4, 10), "claw": (2, 5)}
    points = int(rng.integers(*counts[preset])) if preset in counts else base.points
    return replace(
        base,
        points=points,
        radius=base.radius * rng.uniform(0.83, 1.01),
        inner=base.inner * rng.uniform(0.56, 1.22),
        thickness=base.thickness * rng.uniform(0.52, 1.45),
        rotation=base.rotation + (rng.uniform(-24, 24) if preset != "flare" else 0),
    )


def _star(x: Mask, y: Mask, p: Shape, seed: int, burst: bool) -> Mask:
    # Fold into half a spoke and measure distance to the tip-to-valley segment.
    half = math.pi / p.points
    angle = np.arctan2(x, -y)
    sector = np.rint(angle / (2 * half))
    theta = np.abs(angle - sector * (2 * half))
    radius = np.hypot(x, y)
    tip = p.radius
    if burst:
        lengths = np.random.default_rng(seed).uniform(0.44, 1, p.points)
        tip = p.radius * lengths.astype(np.float32)[sector.astype(int) % p.points]
    u, v = radius * np.cos(theta) - tip, radius * np.sin(theta)
    dx, dy = p.inner * math.cos(half) - tip, p.inner * math.sin(half)
    t = np.clip((u * dx + v * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(u - t * dx, v - t * dy) * np.sign(u * dy - v * dx)


def _box(x: Mask, y: Mask, width: float, height: float) -> Mask:
    a, b = np.abs(x) - width, np.abs(y) - height
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0)


def _distance(preset: str, x: Mask, y: Mask, p: Shape, seed: int) -> Mask:
    r = np.hypot(x, y)
    if preset in {"splat", "crown"}:
        return _liquid(preset, x / p.radius, y / p.radius, p.points, seed) * p.radius
    if preset == "drop":
        return np.hypot(x / np.maximum(0.1, 0.54 - y * 0.43), y) - p.radius
    if preset == "bubble":
        ring = np.abs(r - p.radius + p.thickness / 2) - p.thickness / 2
        arc = np.maximum(np.abs(r - p.radius * 0.66) - 0.062, x + y + p.radius * 0.73)
        return np.minimum(np.minimum(ring, arc), np.hypot(x - 0.19, y + 0.5) - 0.071)
    if preset == "shard":
        return np.maximum.reduce([
            x * 1.85 - y * 0.78, -x * 2.25 - y * 1.12,
            x * 0.72 + y, -x * 1.25 + y * 0.71, -y,
        ]) - p.radius
    if preset == "spark":
        return np.maximum(np.abs(x) * 3.4 - y * 0.95, np.abs(x) * 1.42 + y * 1.6) - p.radius
    if preset == "ribbon":
        # U runs from the projectile to the trailing end, as in ribbon.gdshader.
        u = np.clip(0.5 + x / (2 * p.radius), 0, 1)
        wave = fbm(x * 0.23, y * 0.55, seed, Noise(5, 4))
        width = 0.51 * (1 - u)**0.76 * np.sqrt(np.minimum(u * 10, 1))
        return np.maximum(np.abs(y + 0.46 * u * wave) - width, np.abs(x) - p.radius)
    if preset == "ring":
        return np.abs(r - p.radius + p.thickness / 2) - p.thickness / 2
    if preset in {"star", "starburst"}:
        return _star(x, y, p, seed, preset == "starburst")
    if preset in {"polygon", "triangle"}:
        half = math.pi / (3 if preset == "triangle" else p.points)
        theta = np.arctan2(x, -y) % (2 * half) - half
        a = r * np.cos(theta) - p.radius * math.cos(half)
        b = np.abs(r * np.sin(theta)) - p.radius * math.sin(half)
        return np.hypot(a, np.maximum(b, 0)) * np.sign(a)
    if preset == "cross":
        return np.minimum(_box(x, y, p.radius, p.thickness / 2),
                          _box(y, x, p.radius, p.thickness / 2))
    if preset == "claw":
        d = np.ones_like(x)
        for i in range(p.points):
            pos = i - (p.points - 1) / 2
            length = p.radius * (1 - 0.115 * abs(pos))
            t = y / length
            mid = pos * (0.21 - 0.04 * t) + 0.235 * t**2 - 0.1
            width = p.thickness * (1 - t**2) * (0.53 - 0.26 * t)
            d = np.minimum(d, np.maximum(np.abs(x - mid) - width, np.abs(y) - length))
        return d
    if preset == "flare":
        streak = np.abs(x) / p.radius + np.abs(y) / p.thickness
        return (np.minimum(streak, r / p.inner) - 1) * p.inner
    return r - p.radius


def _liquid(preset: str, x: Mask, y: Mask, count: int, seed: int) -> Mask:
    rng = np.random.default_rng(seed)
    if preset == "splat":
        d = np.hypot(x, y) - 0.59
        for i in range(count):
            angle = (i + rng.uniform(-0.25, 0.25)) * math.tau / count
            c, s = math.cos(angle), math.sin(angle)
            u, v = x * c + y * s, y * c - x * s
            width, length = rng.uniform(0.05, 0.16), rng.uniform(0.14, 0.32)
            finger = np.hypot((u - 0.6) * width / length, v) - width
            # Smooth union keeps the puddle and its fingers connected.
            d = np.minimum(d, finger) - np.maximum(0.1 - np.abs(d - finger), 0)**2 / 0.4
            if i % 2:
                d = np.minimum(d, np.hypot(u - 0.97, v - 0.09) - width * 0.36)
        return d
    # Curled spray with a scalloped sheet at the foot of the jets.
    t = (0.74 - y) / 1.58
    curve = np.clip(t, 0, 1)
    d = np.hypot(x, (y - 0.63) * 2.7) - 0.55
    for i in range(count):
        side = (2 * i + 1) / count - 1
        height = rng.uniform(0.41, 0.96)
        bend = rng.uniform(-0.23, 0.23)
        axis = side * (0.38 + 0.72 * curve) + bend * np.sin(curve * 4)
        width = rng.uniform(0.12, 0.23) * (1 - curve / height)**2 + 0.032
        jet = np.maximum(np.abs(x - axis) - width, np.abs(t - height / 2) - height / 2)
        bulb = np.hypot(x - axis, y - (0.74 - 1.58 * height)) - rng.uniform(0.048, 0.096)
        d = np.minimum(d, np.minimum(jet, bulb))
    d += 0.054 * fbm(x / 2, y / 2, seed, Noise(7, 3))
    return d


def generate(preset: str, size: int, seed: int, **params) -> Mask:
    p = replace(variant(preset, seed), **params)
    if not (2 <= p.samples <= 4 and 0 < p.radius < 1 and 0 < p.inner < 1
            and p.thickness > 0 and 0 <= p.hardness <= 1 and 0 <= p.breakup <= 1
            and 1 <= p.points <= 128 and p.curve in {"linear", "smoothstep", "exponential"}):
        raise ValueError("invalid shape dimensions, curve or sampling")
    if preset in {"star", "starburst", "polygon"} and p.points < 3:
        raise ValueError("at least three points required")
    n = size * p.samples
    t = (np.arange(n, dtype=np.float32) + 0.5) * (2 / n) - 1
    c, s = math.cos(math.radians(p.rotation)), math.sin(math.radians(p.rotation))
    x = c * t + s * t[:, None]
    y = c * t[:, None] - s * t
    d = _distance(preset, x, y, p, seed)
    if p.breakup:
        d += p.breakup * fbm(x / 2, y / 2, seed, Noise(9, 4))
    if p.outline:
        d = np.abs(d + p.thickness / 2) - p.thickness / 2
    if preset in {"drop", "splat", "crown", "shard", "ribbon", "spark"} and not p.outline:
        # Reserve gray bands for the ramp, retaining a hard outer contour.
        values = np.clip(-d * (3.8 if preset == "crown" else 2.1), 0, 1)
        if preset == "shard":
            values = 0.2 + 0.39 * (x > y * 0.2) + 0.28 * (y < -0.38 + x)
            values = np.where(d > -0.07, 1.0, values)
        elif preset == "crown":
            crest = np.clip(0.46 - 0.59 * y - 0.87 * d, 0, 1)
            values = np.floor(crest * 4) * 0.25
        elif preset == "ribbon":
            values = np.clip(values * 1.35 - x * 0.2, 0, 1)
        elif preset == "splat":
            values = 0.25 + 0.45 * (d > -0.1) + 0.3 * (d > -0.035)
        alpha = np.clip(0.5 - d / max(0.0001, (1 - p.hardness) * 0.32), 0, 1)
        value = (alpha * (0.26 + 0.74 * values)).astype(np.float32)
    elif preset in {"glow", "flare"} and not p.outline:
        value = np.clip(-d / (p.radius if preset == "glow" else p.inner), 0, 1)
        if p.curve == "smoothstep":
            value = value**2 * (3 - 2 * value)
        elif p.curve == "exponential":
            value = np.expm1(4 * value) / math.expm1(4)
        value **= 2 - p.hardness
    elif p.hardness == 1:
        value = (d <= 0).astype(np.float32)
    else:
        value = np.clip(0.5 - d / ((1 - p.hardness) * 0.32), 0, 1)
        value = value**2 * (3 - 2 * value)
    result = Image.fromarray(value).resize((size, size), Image.Resampling.LANCZOS)
    mask = np.clip(np.asarray(result), 0, 1)
    mask[:3] = mask[-3:] = mask[:, :3] = mask[:, -3:] = 0
    return mask / max(mask.max(), 1e-7)
