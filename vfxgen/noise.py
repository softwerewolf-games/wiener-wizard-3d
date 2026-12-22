"""Periodic fields in unit UV space. All warps are themselves periodic."""
from dataclasses import dataclass, replace

import numpy as np
from numpy.typing import NDArray

Mask = NDArray[np.float32]


@dataclass(frozen=True)
class Noise:
    scale: int = 5
    octaves: int = 5
    lacunarity: float = 2.0
    gain: float = 0.5
    warp: float = 0.0
    contrast: float = 1.0
    invert: bool = False
    stretch: float = 1.0
    bias: float = 0.0


PRESETS = {
    "perlin": Noise(6, 1),
    "clouds": Noise(4, 6, gain=0.54, contrast=1.2),
    "voronoi": Noise(9, 1, invert=True),
    "f1": Noise(8, 1),
    "f2": Noise(8, 1),
    "crackle": Noise(8, 1, contrast=1.35, invert=True),
    "cells": Noise(9, 1),
    "fiery": Noise(7, 5, warp=0.19, stretch=2.4, contrast=1.7, bias=-0.12),
    "wispy": Noise(12, 4, warp=0.13, stretch=4, contrast=1.4, bias=-0.14),
    "smoke": Noise(4, 5, gain=0.42, warp=0.12, contrast=1.25),
    "swirl": Noise(6, 5, warp=0.8, contrast=1.45),
    "cracks": Noise(6, 4, warp=0.067, contrast=1.25),
    "caustics": Noise(6, 3, warp=0.095, contrast=1.35),
    "anisotropic": Noise(16, 5, stretch=8, contrast=1.3),
    "directional": Noise(21, 4, stretch=7, warp=0.025, contrast=1.35),
    "grunge": Noise(9, 7, gain=0.8, contrast=1.9, bias=-0.08),
    "stars": Noise(19, 1),
}


def unit(a: Mask) -> Mask:
    return (a - a.min()) / max(np.ptp(a), 1e-7)


def uv(size: int) -> tuple[Mask, Mask]:
    # Sample both ends of one mathematical period for exact edge equality.
    t = np.linspace(0, 1, size, dtype=np.float32) % 1
    return np.meshgrid(t, t)


def perlin(x: Mask, y: Mask, nx: int, ny: int, seed: int) -> Mask:
    """Quintic interpolation between wrapped unit gradient vectors."""
    rng = np.random.default_rng(seed)
    angle = rng.random((ny, nx), dtype=np.float32) * (2 * np.pi)
    gx, gy = np.cos(angle), np.sin(angle)
    x, y = x * nx, y * ny
    ix, iy = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    x -= ix
    y -= iy
    ix %= nx
    iy %= ny
    jx, jy = (ix + 1) % nx, (iy + 1) % ny

    def fade(t: Mask) -> Mask:
        return t**3 * (t * (t * 6 - 15) + 10)

    u, v = fade(x), fade(y)
    a = gx[iy, ix] * x + gy[iy, ix] * y
    b = gx[iy, jx] * (x - 1) + gy[iy, jx] * y
    c = gx[jy, ix] * x + gy[jy, ix] * (y - 1)
    d = gx[jy, jx] * (x - 1) + gy[jy, jx] * (y - 1)
    return (a + u * (b - a)) * (1 - v) + (c + u * (d - c)) * v


def fbm(x: Mask, y: Mask, seed: int, p: Noise) -> Mask:
    value = np.zeros_like(x)
    for i in range(p.octaves):
        # Round each octave to integer cycles so fractional lacunarity also tiles.
        freq = p.scale * p.lacunarity**i
        if i and freq > x.shape[1] / 2:
            break
        field = perlin(x, y, round(freq), max(1, round(freq / p.stretch)), seed + i)
        value += p.gain**i * field
    return value


def cellular(x: Mask, y: Mask, scale: int, seed: int) -> tuple[Mask, Mask, Mask]:
    """Nearest two feature distances and a random value per Voronoi cell."""
    rng = np.random.default_rng(seed)
    px, py, values = rng.random((3, scale, scale), dtype=np.float32)
    x, y = x * scale, y * scale
    ix, iy = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    x -= ix
    y -= iy
    first = np.full_like(x, np.inf)
    second = first.copy()
    cells = np.zeros_like(x)
    # Two rings include second-nearest candidates outside the immediate 3x3.
    for j in range(-2, 3):
        for i in range(-2, 3):
            idx = ((iy + j) % scale, (ix + i) % scale)
            d = (x - i - px[idx]) ** 2 + (y - j - py[idx]) ** 2
            cells = np.where(d < first, values[idx], cells)
            second = np.minimum(second, np.maximum(d, first))
            first = np.minimum(d, first)
    return np.sqrt(first), np.sqrt(second), cells


def generate(preset: str, size: int, seed: int, **params) -> Mask:
    p = replace(PRESETS[preset], **params)
    if not (1 <= p.scale <= size and 1 <= p.octaves <= 12 and p.lacunarity >= 1
            and p.stretch >= 1 and 0 <= p.gain <= 1 and p.contrast > 0):
        raise ValueError("invalid noise frequency, gain, stretch or contrast")
    x, y = uv(size)
    if preset == "directional":
        x += y
    if preset == "swirl":
        dx, dy = x - 0.5, y - 0.5
        angle = p.warp * 10 * np.maximum(1 - 4 * (dx * dx + dy * dy), 0) ** 3
        x += dx * (np.cos(angle) - 1) - dy * np.sin(angle)
        y += dy * (np.cos(angle) - 1) + dx * np.sin(angle)
    elif p.warp:
        q = replace(p, scale=3, stretch=1, octaves=min(4, p.octaves), gain=0.48)
        u = fbm(x, y, seed + 101, q)
        v = fbm(x, y, seed + 201, q)
        x += p.warp * u
        y += p.warp * v
    if preset in {"voronoi", "f1", "f2", "crackle", "cells", "cracks", "caustics", "stars"}:
        a, b, cells = cellular(x, y, p.scale, seed)
        field = a
        if preset == "f2":
            field = b
        elif preset == "cells":
            field = cells
        elif preset == "crackle":
            field = np.sqrt(b - a)
        elif preset == "cracks":
            field = np.exp(-((b - a) / 0.046) ** 2)
        elif preset == "caustics":
            field = np.exp(-6 * (b - a)) * (0.45 + a)
        elif preset == "stars":
            radius = np.maximum(0.035 + cells**6 * 0.09, 0.65 * p.scale / size)
            field = np.exp(-(a / radius) ** 2) * cells**2
    else:
        field = fbm(x, y, seed, p)
        if preset == "smoke":
            field = np.tanh(3.2 * field) - 0.5 * np.abs(field)
        elif preset == "fiery":
            field = np.tanh(3 * field) + 0.65 * np.exp(-np.abs(field) * 22)
        elif preset == "wispy":
            field = -np.abs(field) ** 0.55 + 0.35 * field
    value = np.clip((unit(field) - 0.5 + p.bias) * p.contrast + 0.5, 0, 1)
    return (1 - value if p.invert else value).astype(np.float32)
