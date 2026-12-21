#!/usr/bin/env python3
"""Authors every raster texture used by System Frontier: Reimagined.

    python3 tools/art/make_textures.py            (run from godot-reimagined/)

Everything is computed here from noise and geometry with numpy; no source image is read.
Outputs go to art/textures/.
"""
import pathlib
import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[2] / "art" / "textures"


def tile_noise(n, beta, seed, lo=1.0, hi=None):
    """Tileable noise with a 1/f^beta spectrum, band-limited to [lo, hi] cycles per tile."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n))
    k[0, 0] = 1
    amp = k ** -beta
    amp[k < lo] = 0
    if hi:
        amp *= np.exp(-(k / hi) ** 4)
    amp[0, 0] = 0
    out = np.real(np.fft.ifft2(f * amp))
    return out / out.std()


def fibres(n, count, seed, length=(10, 46), width=0.8):
    """Curved, tileable paper fibres splatted as soft lines."""
    rng = np.random.default_rng(seed)
    img = np.zeros((n, n))
    yy, xx = np.mgrid[-2:3, -2:3]
    for _ in range(count):
        x, y = rng.uniform(0, n, 2)
        a = rng.uniform(0, 2 * np.pi)
        curl = rng.normal(0, 0.035)
        s = rng.choice([-1, 1]) * rng.uniform(0.35, 1.0)
        for t in range(int(rng.uniform(*length))):
            x += np.cos(a)
            y += np.sin(a)
            a += curl + rng.normal(0, 0.03)
            ix, iy = int(np.floor(x)), int(np.floor(y))
            g = np.exp(-(((xx + ix - x) ** 2 + (yy + iy - y) ** 2) / (2 * width ** 2)))
            img[(yy + iy) % n, (xx + ix) % n] += g * s * 0.35
    return np.clip(img, -1, 1)


def norm01(a, k=2.6):
    return np.clip(a / (2 * k) + 0.5, 0, 1)


def paper_grain():
    n = 512
    fine = tile_noise(n, 0.35, 11, 24, 220)
    mid = tile_noise(n, 1.2, 12, 4, 60)
    fib = fibres(n, 900, 13)
    h = fine * 0.42 + mid * 0.45 + fib * 1.5
    h /= h.std()
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    blot = tile_noise(n, 1.7, 14, 1, 14)          # slow stains, for ageing and cloud shadow
    rgba = np.stack([norm01(h), norm01(gx, 1.6), norm01(gy, 1.6), norm01(blot)], -1)
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "paper_grain.png")


def ink_noise():
    """R: fine turbulent noise, G: billowy noise, B: cellular edges, A: value ramp noise."""
    n = 256
    r = norm01(tile_noise(n, 1.35, 21, 2, 90))
    g = norm01(np.abs(tile_noise(n, 1.6, 22, 1, 40)) - 0.8, 1.2)
    rng = np.random.default_rng(23)
    pts = rng.uniform(0, n, (46, 2))
    yy, xx = np.mgrid[0:n, 0:n]
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    for px, py in pts:
        dx = np.abs(xx - px); dx = np.minimum(dx, n - dx)
        dy = np.abs(yy - py); dy = np.minimum(dy, n - dy)
        d = np.hypot(dx, dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        d1 = np.where(closer, d, d1)
    b = np.clip((d2 - d1) / 18, 0, 1)
    a = norm01(tile_noise(n, 1.9, 24, 1, 10))
    rgba = np.stack([r, g, b, a], -1)
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "ink_noise.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    paper_grain()
    ink_noise()
    print("textures written to", OUT)
