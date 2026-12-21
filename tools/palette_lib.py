"""Deckhold 팔레트 공용 모듈 — master64 읽기, OKLab 변환, 가장 가까운 색 찾기.
spec_check.py · quantize_to_master.py · build_palette.py 가 함께 씀 (네트워크 사용 없음)."""
import json
import os

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
PALETTE_DIR = os.path.join(ROOT, 'game', 'data', 'palette')
PALETTE_JSON = os.path.join(PALETTE_DIR, 'palette.json')

_M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                [0.2119034982, 0.6806995451, 0.1073969566],
                [0.0883024619, 0.2817188376, 0.6299787005]])
_M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                [1.9779984951, -2.4285922050, 0.4505937099],
                [0.0259040371, 0.7827717662, -0.8086757660]])


def hex_to_rgb(h):
    h = h.strip().lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgb_to_hex(rgb):
    return '%02x%02x%02x' % tuple(int(v) for v in rgb)


def oklab(rgb):
    """sRGB 0..255 (..., 3) → OKLab (..., 3)."""
    c = np.asarray(rgb, dtype=float) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return np.cbrt(c @ _M1.T) @ _M2.T


def load_palette(path=PALETTE_JSON):
    """palette.json → list of dicts (index, hex, group, bright16, ...)."""
    with open(path, encoding='utf-8') as f:
        return json.load(f)['colors']


def palette_rgb(colors):
    return np.array([hex_to_rgb(c['hex']) for c in colors], dtype=np.uint8)


def nearest_index(lab_pixels, lab_palette):
    """lab_pixels (N,3), lab_palette (K,3) → (N,) index of nearest palette colour."""
    out = np.empty(len(lab_pixels), dtype=np.int64)
    step = 65536
    for s in range(0, len(lab_pixels), step):
        chunk = lab_pixels[s:s + step]
        d = ((chunk[:, None, :] - lab_palette[None, :, :]) ** 2).sum(-1)
        out[s:s + step] = d.argmin(1)
    return out
