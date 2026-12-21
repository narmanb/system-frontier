#!/usr/bin/env python3
"""Small interface textures: a tiling card grain, a soft drop shadow and the dither used to dim
the desktop. All generated from numbers.   python3 tools/art/make_ui_textures.py"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui")


def blur(a, r):
    k = np.exp(-0.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2); k /= k.sum()
    for ax in (0, 1):
        a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, 3 * r, mode="wrap"), k, "valid"), ax, a)
    return a


def grain(n=192, seed=5):
    rng = np.random.default_rng(seed)
    fine = blur(rng.standard_normal((n, n)), 1)
    soft = blur(rng.standard_normal((n, n)), 5)
    fibre = np.zeros((n, n))
    for _ in range(150):
        x, y = rng.uniform(0, n, 2); a = rng.uniform(0, np.pi); s = rng.choice([-1, 1])
        for t in range(int(rng.uniform(5, 16))):
            a += rng.normal(0, 0.12)
            fibre[int(y) % n, int(x) % n] += s * 0.8
            x += np.cos(a); y += np.sin(a)
    v = fine / fine.std() * 0.60 + soft / soft.std() * 0.10 + blur(fibre, 1) * 2.6
    v = np.clip(v / 3.0, -1, 1)
    out = np.zeros((n, n, 4), np.uint8)
    out[..., :3] = np.where(v[..., None] > 0, 255, 20)
    out[..., 3] = (np.abs(v) * 30).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "grain.png"))


def shadow(n=96, m=34):
    a = np.zeros((n, n)); a[m:n - m, m:n - m] = 1
    k = np.exp(-0.5 * (np.arange(-33, 34) / 11.0) ** 2); k /= k.sum()
    for ax in (0, 1):
        a = np.apply_along_axis(lambda v: np.convolve(v, k, "same"), ax, a)
    a = a / a.max()
    out = np.zeros((n, n, 4), np.uint8); out[..., :3] = (10, 8, 24); out[..., 3] = (a * 150).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "shadow.png"))


def dither():
    out = np.zeros((4, 4, 4), np.uint8); out[..., :3] = (16, 14, 34)
    for y in range(4):
        for x in range(4):
            out[y, x, 3] = 200 if (x // 2 + y // 2) % 2 == 0 else 70
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "dither.png"))


grain(); shadow(); dither()
print("ui textures written")
