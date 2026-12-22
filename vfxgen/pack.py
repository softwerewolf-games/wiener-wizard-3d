"""Lossless mask encoding, channel packing and atlas layout."""
import json
import struct
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

from .noise import Mask


def atlas(frames: list[Mask], cols: int, rows: int) -> Mask:
    if len(frames) != cols * rows:
        raise ValueError("frame count must match the grid")
    h, w = frames[0].shape
    tiles = np.stack(frames).reshape(rows, cols, h, w)
    return tiles.transpose(0, 2, 1, 3).reshape(h * rows, w * cols)


def rgb(masks: list[Mask]) -> Mask:
    if len(masks) != 3 or any(m.ndim != 2 or m.shape != masks[0].shape for m in masks):
        raise ValueError("packing requires three equally sized grayscale masks")
    return np.stack(masks, axis=-1)


def _chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


def _write_multichannel16(path: Path, data: np.ndarray) -> None:
    # Pillow's RGB(A) modes only preserve 8 bits per channel. Emit big-endian
    # samples and one PNG filter byte (None) per row for these two modes.
    h, w, channels = data.shape
    header = struct.pack(">IIBBBBB", w, h, 16, {3: 2, 4: 6}[channels], 0, 0, 0)
    raw = data.astype(">u2").view(np.uint8).reshape(h, -1)
    scanlines = np.pad(raw, ((0, 0), (1, 0))).tobytes()
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", header)
        + _chunk(b"IDAT", zlib.compress(scanlines)) + _chunk(b"IEND", b"")
    )


def save(path: Path, mask: Mask, recipe: dict) -> None:
    bits, mode = recipe["bits"], recipe["mode"]
    if bits not in (8, 16) or mode not in ("gray", "rgba", "rgb"):
        raise ValueError("invalid output format")
    if mode == "rgba":
        alpha = np.ones((*mask.shape, 4), dtype=np.float32)
        alpha[..., 3] = mask
        mask = alpha
    data = np.rint(np.clip(mask, 0, 1) * (2**bits - 1)).astype(f"uint{bits}")
    path.parent.mkdir(parents=True, exist_ok=True)
    if bits == 16 and data.ndim == 3:
        _write_multichannel16(path, data)
    else:
        Image.fromarray(data).save(path)
    path.with_suffix(".json").write_text(
        json.dumps(recipe, indent=2, allow_nan=False) + "\n", encoding="utf-8"
    )
