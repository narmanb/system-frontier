#!/usr/bin/env python3
"""Cuts the comms portraits out of coloured card: twelve little light boxes, each a stack of
paper shapes on a 64 x 64 grid.  Writes art/ui/faces.png and faces.json.
   python3 tools/art/make_faces.py
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from shapely.geometry import LineString, box
from shapely.ops import unary_union
from shapely import affinity as af
from make_icons import rect, poly, circ, ell, line, rot, move, arc, star, gear, blob, OUT

CELL, SS = 256, 3
N = CELL * SS
U = N / 64.0
INK = "#201d2c"
WHT, CRM, GRY = "#fdf9ee", "#efe2c2", "#b9bcc6"


def fill(d, g, col):
    if g.is_empty: return
    for p in (g.geoms if hasattr(g, "geoms") else [g]):
        if p.geom_type != "Polygon" or p.area < .02: continue
        if p.interiors:
            m = Image.new("L", (N, N), 0); md = ImageDraw.Draw(m)
            md.polygon([(x * U, y * U) for x, y in p.exterior.coords], fill=255)
            for i in p.interiors: md.polygon([(x * U, y * U) for x, y in i.coords], fill=0)
            d.bitmap((0, 0), m, fill=col)
        else:
            d.polygon([(x * U, y * U) for x, y in p.exterior.coords], fill=col)


def paint(layers, rng):
    """layers: (shape, colour[, depth]).  depth 0 = printed flat, 1 = glued card, 2 = raised."""
    img = Image.new("RGBA", (N, N), "#000000ff")
    frame = box(-4, -4, 68, 68)
    for q in layers:
        g, col = q[0].intersection(frame), q[1]
        depth = q[2] if len(q) > 2 else 1
        d = ImageDraw.Draw(img)
        if depth == 0:
            fill(d, g, col); continue
        off, blur, dark = (0.9, .7, 120) if depth == 1 else (1.9, 1.5, 140)
        s = Image.new("L", (N, N), 0); fill(ImageDraw.Draw(s), move(g, off * .6, off).buffer(.3), dark)
        img.paste((10, 6, 28, 255), (0, 0), s.filter(ImageFilter.GaussianBlur(U * blur)))
        d = ImageDraw.Draw(img)
        fill(d, g, col)
        hi = Image.new("L", (N, N), 0); fill(ImageDraw.Draw(hi), g.difference(move(g, .62, .62)), 135)
        img.paste((255, 255, 255, 255), (0, 0), hi)
        lo = Image.new("L", (N, N), 0); fill(ImageDraw.Draw(lo), g.difference(move(g, -.7, -.7)), 70)
        img.paste((10, 6, 40, 255), (0, 0), lo)
    a = np.array(img.convert("RGB")).astype(np.float32)
    fibre = rng.normal(0, 1, (N // 3, N // 3)); fibre = np.kron(fibre, np.ones((3, 3)))
    a = np.clip(a + fibre[..., None] * 2.4, 0, 255).astype("uint8")
    return Image.fromarray(a).resize((CELL, CELL), Image.LANCZOS)


def sky(c0, c1, c2, c3, seed, glow=(32, 30)):
    """The box behind the sitter: contour-cut sheets with a lamp behind them."""
    out = [(rect(-4, -4, 68, 68), c3, 0)]
    for i, (c, r) in enumerate(((c2, 27), (c1, 34), (c0, 41))):
        out.append((rect(-4, -4, 68, 68).difference(blob(glow[0], glow[1], r, seed + i, 9, .16)), c, 2))
    rng = np.random.default_rng(seed)
    pins = [circ(rng.uniform(2, 62), rng.uniform(2, 40), rng.uniform(.3, .75)) for _ in range(16)]
    out.append((unary_union(pins), "#fff6d8", 0))
    return out


def eye(x, y, r=2.1, look=(0.3, 0.2), white=WHT, pupil=INK, k=.58):
    return [(circ(x, y, r), white, 1), (circ(x + look[0], y + look[1], r * k), pupil, 0), (circ(x + look[0] - r * .2, y + look[1] - r * .25, r * .2), "#ffffff", 0)]


def dash(points, w, on, off):
    l = LineString(points); out = []; t = 0
    while t < l.length:
        a, b = l.interpolate(t), l.interpolate(min(l.length, t + on))
        out.append(LineString([a, b]).buffer(w / 2, cap_style=2)); t += on + off
    return unary_union(out)


F = {}

# Menders: a field medic with a round cap, a needle and a kind, tired face
F["Menders"] = sky("#3b1428", "#6b2138", "#a83c4c", "#ffb08c", 3) + [
    (poly((8, 66), (12, 53), (24, 48), (40, 48), (52, 53), (56, 66)), "#f4ead2", 2), (poly((24, 48), (32, 60), (40, 48), (36, 46), (28, 46)), "#ef5d62", 1),
    (dash([(17, 52), (19, 66)], .8, 1.8, 1.4), "#c94452", 0), (dash([(47, 52), (45, 66)], .8, 1.8, 1.4), "#c94452", 0),
    (unary_union([circ(17.4, 32, 6), circ(46.6, 32, 6)]), "#cfc6cf", 1), (ell(32, 34, 13.6, 15.4), "#eab48c", 2),
    (unary_union([ell(24.5, 39, 3, 1.9), ell(39.5, 39, 3, 1.9)]), "#e78d76", 0),
    *eye(26.4, 33.6, 2.3), *eye(37.6, 33.6, 2.3), (unary_union([arc(26.4, 33.4, 3.2, 195, 345, 1.1), arc(37.6, 33.4, 3.2, 195, 345, 1.1)]), "#8a5a48", 0),
    (poly((32, 34), (34.2, 39.6), (30.4, 39.8)), "#d99a72", 1), (arc(32, 40, 5.4, 25, 155, 1.3), "#8c3b3b", 0),
    (unary_union([line(1.3, (22.6, 28.6), (28.6, 27.6)), line(1.3, (35.4, 27.6), (41.4, 28.6))]), "#a79aa6", 0),
    (poly((16, 25), (17, 13), (25, 7.4), (39, 7.4), (47, 13), (48, 25), (40, 22), (24, 22)), WHT, 2), (dash([(18, 20.4), (25, 17.6), (39, 17.6), (46, 20.4)], 1.1, 2.2, 1.5), "#ef5d62", 0),
    (circ(32, 12.6, 3), "#ef5d62", 1), (unary_union([circ(31, 11.8, .5), circ(33, 11.8, .5), circ(31, 13.6, .5), circ(33, 13.6, .5)]), INK, 0),
    (line(1.2, (47, 36), (55, 20)), GRY, 1), (LineString([(55, 20), (58, 26), (53, 31), (57, 37), (52, 44)]).buffer(.5), "#ef5d62", 0)]

# Tatterjacks: a salvage pirate, bandana and patch, one gold tooth
F["Tatterjacks"] = sky("#241226", "#4a2436", "#8a3b2e", "#ff9a4a", 11) + [
    (poly((5, 66), (9, 54), (15, 57), (20, 49), (32, 53), (44, 49), (49, 57), (55, 54), (59, 66)), "#5a3040", 2), (poly((22, 49), (32, 62), (42, 49)), "#d8c79a", 1),
    (poly((47, 18), (60, 11), (56, 19), (62, 24), (49, 23)), "#c14f22", 1), (ell(32, 34, 14, 15.6), "#c98a5e", 2),
    (poly((18.4, 37), (24, 42), (32, 41), (40, 42), (45.6, 37), (44, 47), (37, 53), (32, 51.4), (27, 53), (20, 47)), "#3a2a35", 1),
    (poly((25, 43.4), (39, 43.4), (36, 47.8), (28, 47.8)), "#7c2430", 0), (rect(27, 43.4, 30, 45.6), WHT, 0), (rect(30.4, 43.4, 33.2, 45.8), "#ffcf3a", 0), (rect(33.6, 43.4, 36.4, 45.4), WHT, 0),
    (poly((32, 33), (35.6, 40), (29.6, 40.4)), "#b47449", 1), *eye(25.6, 32.6, 2.7, (.7, .1)), (line(2, (20.8, 28), (29.4, 29.8)), "#3a2a35", 1),
    (poly((33.4, 28), (43.4, 27.4), (43, 34.4), (37.6, 37), (33.6, 34)), INK, 1), (line(1.3, (18.6, 24), (45.4, 32.6)), INK, 0),
    (poly((16.4, 27), (17.6, 13), (26, 6.4), (39, 6.6), (47.4, 14), (48, 25.4), (40, 21.4), (24, 22.6)), "#e0662f", 2),
    (unary_union([circ(24, 14, 1.7), circ(32, 10.6, 1.7), circ(40, 14, 1.7), circ(31.6, 17.6, 1.7)]), "#ffd9a0", 0), (circ(18, 42.4, 2.6).difference(circ(18, 42.4, 1.5)), "#ffcf3a", 1)]

# Silverfish: a many-segmented hunter with feelers and very large eyes
seg = [(ell(32, 60 - i * 5.0, 15.5 - i * 1.1, 5.4), ["#6b5bd0", "#8f7ff0"][i % 2], 1) for i in range(3)]
F["Silverfish"] = sky("#150f33", "#2a2058", "#4a3a92", "#c79bff", 21) + seg + [
    (unary_union([LineString([(25, 16), (18, 8), (10, 6), (4, 10)]).buffer(.9), LineString([(39, 16), (46, 8), (54, 6), (60, 10)]).buffer(.9)]), "#d9d0ff", 1),
    (poly((32, 8), (43, 15), (47, 28), (42, 42), (32, 50), (22, 42), (17, 28), (21, 15)).buffer(1.5), "#a99bff", 2),
    (poly((32, 8), (38, 14), (35, 24), (32, 27), (29, 24), (26, 14)), "#c9beff", 1),
    (af.rotate(ell(23.4, 29, 5.4, 7.6), 18, origin=(23.4, 29)), "#160f2c", 1), (af.rotate(ell(40.6, 29, 5.4, 7.6), -18, origin=(40.6, 29)), "#160f2c", 1),
    (unary_union([ell(21.6, 25.6, 1.7, 2.3), ell(38.8, 25.6, 1.7, 2.3)]), "#ffffff", 0), (unary_union([ell(25.2, 32.6, .9, 1.2), ell(42.2, 32.6, .9, 1.2)]), "#ff7ad0", 0),
    (poly((28, 42), (32, 44.6), (36, 42), (35, 48.6), (32.7, 46.2), (31.3, 46.2), (29, 48.6)), "#4a3a92", 1), (unary_union([line(.7, (25, 38.6), (39, 38.6)), line(.7, (26, 40.8), (38, 40.8))]), "#7a6ae0", 0)]

# Unbound: a kite drifter, goggles up, scarf in the solar wind
F["Unbound"] = sky("#0f1b3e", "#1d3470", "#2f64b0", "#ffd678", 32, (30, 28)) + [
    (poly((42, 50), (62, 40), (58, 48), (66, 52), (46, 60)), "#ffb02e", 1), (poly((10, 66), (15, 53), (26, 49), (38, 49), (50, 54), (54, 66)), "#2f4a86", 2),
    (poly((13, 24), (6, 16), (15, 17), (13, 7), (23, 11), (27, 3), (35, 9), (46, 5), (46, 14), (55, 17), (49, 26), (32, 20)), "#ff8a2e", 2),
    (ell(32, 34, 12.6, 14.8), "#8f5a3c", 2), (unary_union([ell(24.6, 39.4, 2.8, 1.6), ell(39.4, 39.4, 2.8, 1.6)]), "#a8653f", 0),
    *eye(26.6, 34.4, 2.4, (.7, -.2)), *eye(37.4, 34.4, 2.4, (.7, -.2)), (unary_union([line(1.5, (23, 29.8), (29.4, 30.2)), line(1.5, (34.8, 29.2), (41, 28.2))]), INK, 0),
    (poly((32, 35), (34.4, 40), (30, 40.4)), "#7a4a30", 1), (LineString([(26.6, 42.6), (31, 45), (37.8, 42)]).buffer(.75, cap_style=1), "#4a2420", 0), (poly((29, 44), (36, 43.2), (33, 45.6)), WHT, 0),
    (rect(17.4, 20, 46.6, 24.6), "#2b2836", 1), (unary_union([ell(25.6, 21.6, 6.4, 5.4), ell(38.4, 21.6, 6.4, 5.4)]), "#d8dde8", 1), (unary_union([ell(25.6, 21.6, 4.5, 3.6), ell(38.4, 21.6, 4.5, 3.6)]), "#ffb02e", 1),
    (unary_union([poly((22.6, 22.6), (25.6, 18.8), (27.4, 18.8), (24, 23.6)), poly((35.4, 22.6), (38.4, 18.8), (40.2, 18.8), (36.8, 23.6))]), "#fff2c4", 0),
    (poly((17, 50), (24, 46.6), (40, 46.6), (47, 50), (45, 56.6), (32, 59), (19, 56.6)), "#ffb02e", 2), (unary_union([line(1.4, (24, 48), (23, 57)), line(1.4, (32, 48.4), (32, 58.4)), line(1.4, (40, 48), (41, 57))]), "#d8483a", 0)]

# Pulpkin: a ribbed paper lantern with a smile lit from inside
ribs = [(ell(32, 35, 21, 18.6), "#f39a26", 2), (ell(32, 35, 17.4, 18.4), "#ffb53a", 1), (ell(32, 35, 12, 18.4), "#ffcb58", 1), (ell(32, 35, 6, 18.4), "#ffdd80", 1)]
F["Pulpkin"] = sky("#3a1a1c", "#6e341e", "#b4601f", "#ffee9e", 41, (32, 35)) + [(LineString([(32, 0), (32, 12)]).buffer(.8), "#5a3018", 1)] + ribs + [
    (unary_union([ell(23.6, 32, 4.2, 5.2), ell(40.4, 32, 4.2, 5.2)]), "#5a2410", 1), (unary_union([circ(22.4, 30, 1.6), circ(39.2, 30, 1.6)]), "#ffffff", 0), (unary_union([circ(25, 34.2, .8), circ(41.8, 34.2, .8)]), "#ffe9a0", 0),
    (unary_union([ell(17, 39.6, 3, 2), ell(47, 39.6, 3, 2)]), "#ff8a5a", 0),
    (poly((23.4, 40), (40.6, 40), (38, 47), (32, 49.6), (26, 47)), "#5a2410", 1), (poly((27.6, 45.4), (36.4, 45.4), (32, 48.6)), "#ff7a5a", 0), (poly((25, 40), (39, 40), (38, 41.8), (26, 41.8)), "#fff6d8", 0),
    (rect(23, 13, 41, 18), "#a8443a", 1), (rect(26, 9.6, 38, 13.6), "#c95a44", 1), (rect(23, 52, 41, 56.4), "#a8443a", 1),
    (unary_union([poly((30, 56.4), (34, 56.4), (36, 66), (28, 66))]), "#e8503a", 1)]

# Vellum: a star knight's great helm, gold rim, violet plume
F["Vellum"] = sky("#23123e", "#432368", "#6d43a0", "#ffe6a8", 52) + [
    (poly((34, 10), (43, 1), (58, 4), (63, 16), (60, 30), (54, 20), (45, 15)), "#8a4fd0", 2), (poly((36, 9), (44, 4), (55, 9), (57, 19), (48, 12)), "#b07ae8", 1),
    (poly((3, 66), (7, 54), (20, 48), (44, 48), (57, 54), (61, 66)), "#d9c79a", 2), (poly((3, 66), (6, 58), (17, 55), (18, 66)), "#e0a526", 1), (poly((61, 66), (58, 58), (47, 55), (46, 66)), "#e0a526", 1),
    (poly((17, 47), (16, 20), (22, 10), (32, 6.4), (42, 10), (48, 20), (47, 47), (38, 54), (26, 54)), "#f7ecd0", 2), (poly((32, 6.4), (42, 10), (48, 20), (47, 47), (38, 54), (32, 54)), "#e4d3ab", 1),
    (poly((16.4, 25.4), (47.6, 25.4), (47.4, 32), (35, 32.6), (34.4, 50), (29.6, 50), (29, 32.6), (16.6, 32)), "#e0a526", 1),
    (poly((18.8, 27.2), (45.2, 27.2), (45, 30.6), (33.6, 31), (33, 47), (31, 47), (30.4, 31), (19, 30.6)), "#18112e", 0),
    (unary_union([ell(24.6, 28.9, 2.5, 1.1), ell(39.4, 28.9, 2.5, 1.1)]), "#9fe8ff", 0), (unary_union([circ(23 + (i % 2) * 3.4 - 1.6, 37 + (i // 2) * 3.4, .8) for i in range(8)] + [circ(38.6 + (i % 2) * 3.4, 37 + (i // 2) * 3.4, .8) for i in range(8)]), "#8a7446", 0),
    (star(32, 15.6, 4.2, 1.7, 4), "#e0a526", 1)]

# Comet Post: a courier under a winged cap, grinning
F["Comet Post"] = sky("#0d2348", "#17468a", "#2a8fb4", "#d8fff2", 61) + [
    (poly((8, 66), (12, 54), (25, 49), (39, 49), (52, 54), (56, 66)), "#2f9f94", 2), (poly((13, 53.4), (19, 51), (47, 66), (36, 66)), "#a8623a", 1), (rect(27, 57.6, 33, 63), "#ffcf3a", 1),
    (unary_union([poly((16, 26), (12, 38), (19, 43), (21, 28)), poly((48, 26), (52, 38), (45, 43), (43, 28))]), "#7a3a26", 1), (ell(32, 35, 13, 14.6), "#f1c49c", 2),
    (unary_union([circ(23.6 + a, 39 + b, .55) for a, b in ((0, 0), (2, 1.2), (1, 2.6), (15, 0), (17, 1.2), (14, 2.6))]), "#c98a62", 0),
    *eye(26.4, 34, 2.7, (-.3, .1), WHT, "#1f5a4c"), *eye(37.6, 34, 2.7, (-.3, .1), WHT, "#1f5a4c"), (unary_union([line(1.3, (23, 29), (29, 28.4)), line(1.3, (35, 28.4), (41, 29))]), "#7a3a26", 0),
    (poly((32, 35.4), (34, 39.4), (30.2, 39.6)), "#dba57c", 1), (poly((25, 41.6), (39, 41.6), (36.4, 46.4), (27.6, 46.4)), "#7c2a34", 1), (poly((25.8, 41.6), (38.2, 41.6), (37.2, 43.6), (26.8, 43.6)), WHT, 0),
    (poly((14, 25.4), (32, 21.4), (50, 25.4), (47, 28.4), (32, 25.6), (17, 28.4)), "#134c78", 1), (poly((16.6, 24.4), (17.4, 13), (25, 7), (39, 7), (46.6, 13), (47.4, 24.4), (32, 20.8)), "#6fdcc0", 2),
    (poly((32, 16.6), (41, 10.4), (46, 11.6), (42, 13.6), (43.6, 15), (38, 16.4), (38.6, 18), (32, 19.4), (25.4, 18), (26, 16.4), (20.4, 15), (22, 13.6), (18, 11.6), (23, 10.4)), WHT, 1), (circ(32, 15.8, 2.2), "#e8443f", 1)]

# Registry: officers are rubber stamps in uniform. Nobody dares to mention it
F["Registry"] = sky("#0d1630", "#1c2c58", "#35579a", "#c8e4ff", 71) + [
    (poly((4, 66), (6, 56), (14, 52), (50, 52), (58, 56), (60, 66)), "#2c4684", 2), (rect(24, 45, 40, 55), GRY, 1), (unary_union([rect(24, 47.4, 40, 48.6), rect(24, 51, 40, 52.2)]), "#8088a0", 0),
    (poly((18, 40), (16.6, 29), (20, 19), (44, 19), (47.4, 29), (46, 40), (39, 47), (25, 47)).buffer(1), "#b8763e", 2), (poly((40, 19.4), (44, 19.4), (47.6, 29), (46, 40), (39.6, 46.6), (41, 32)), "#8f5628", 0), (poly((20.4, 22), (24, 21), (22, 38), (19, 34)), "#dca06a", 0),
    (unary_union([circ(25, 32, 5.2).difference(circ(25, 32, 4)), circ(39, 32, 5.2).difference(circ(39, 32, 4)), rect(30, 31.2, 34, 32.6)]), "#ffd977", 1), (unary_union([circ(25, 32, 4), circ(39, 32, 4)]), "#dff0ff", 0),
    (unary_union([rect(22.8, 31, 27.4, 33.4), rect(36.8, 31, 41.4, 33.4)]), INK, 0), (unary_union([line(1.6, (20.6, 26.2), (29, 28)), line(1.6, (43.4, 26.2), (35, 28))]), "#4a2a14", 0), (rect(27, 40.6, 37, 42.2), "#4a2a14", 0),
    (poly((11, 22), (32, 17.6), (53, 22), (48, 25.6), (32, 22.4), (16, 25.6)), "#16203c", 1), (poly((13.4, 20.6), (12.4, 9.4), (32, 3.4), (51.6, 9.4), (50.6, 20.6), (32, 16.6)), "#4a86e6", 2), (rect(13.4, 16.4, 50.6, 18.6).intersection(poly((13.4, 20.6), (12.4, 9.4), (32, 3.4), (51.6, 9.4), (50.6, 20.6), (32, 16.6))), "#ffd977", 0),
    (poly((32, 6.4), (36.6, 8), (36, 13), (32, 16), (28, 13), (27.4, 8)), "#eef4ff", 1), (star(32, 10.8, 2.6, 1.1), "#e8a01c", 0)]

# Tinker: the travelling repairman, all moustache and magnifiers
F["Tinker"] = sky("#2a1a22", "#5a3324", "#9a6230", "#ffe0a0", 83) + [
    (poly((8, 66), (12, 54), (24, 50), (40, 50), (52, 54), (56, 66)), "#6a7f5a", 2), (unary_union([rect(18, 52, 22, 66), rect(42, 52, 46, 66)]), "#a8713f", 1),
    (unary_union([circ(17.6, 35, 4.2), circ(46.4, 35, 4.2)]), "#e39c78", 1), (ell(32, 33, 14.4, 15.6), "#f0b48e", 2), (unary_union([ell(24, 37.4, 3, 2), ell(40, 37.4, 3, 2)]), "#ea8a72", 0),
    *eye(26, 32, 2.2, (.2, .3)), *eye(38, 32, 2.2, (.2, .3)), (unary_union([arc(26, 31.6, 3.4, 200, 340, 1), arc(38, 31.6, 3.4, 200, 340, 1)]), "#b46a4c", 0),
    (unary_union([poly((20.6, 27.4), (29, 25.4), (29.6, 28), (22, 29.6)), poly((43.4, 27.4), (35, 25.4), (34.4, 28), (42, 29.6))]), WHT, 1),
    (poly((32, 40), (25, 38.6), (17, 41.4), (10.4, 38.6), (14, 47.6), (24, 50.4), (32, 45.6), (40, 50.4), (50, 47.6), (53.6, 38.6), (47, 41.4), (39, 38.6)).buffer(.8), WHT, 2),
    (ell(32, 37.6, 3.6, 3.2), "#e88468", 1), (LineString([(26, 49.6), (32, 52), (38, 49.6)]).buffer(.7), "#8c3b3b", 0),
    (poly((17.4, 22.4), (19, 12), (32, 6), (45, 12), (46.6, 22.4), (32, 19)), "#c8412f", 2), (poly((28, 7.4), (32, 6), (36, 7.4), (36.6, 19.4), (32, 19), (27.4, 19.4)), "#f3e6c4", 1),
    (unary_union([circ(25.4, 18.4, 4.9), circ(38.6, 18.4, 4.9), rect(29, 17, 35, 19.6)]), "#8a5a30", 1), (unary_union([circ(25.4, 18.4, 3.4), circ(38.6, 18.4, 3.4)]), "#9fe0f0", 1), (unary_union([arc(25.4, 18.4, 2.2, 190, 260, 1), arc(38.6, 18.4, 2.2, 190, 260, 1)]), WHT, 0)]

# The Blot: ink that learned to look back
F["Blot"] = sky("#0c0616", "#240a2c", "#4a0f48", "#ff4f9a", 91) + [
    (blob(32, 35, 21, 6, 10, .26), "#1d0a26", 2), (blob(31, 34, 16.5, 14, 9, .2), "#3b1140", 1), (unary_union([line(4, (17, 50), (15.6, 62)), circ(15.6, 63, 3), line(3.4, (46, 50), (48, 58)), circ(48, 59, 2.6)]), "#1d0a26", 1),
    *eye(24, 28, 5.2, (1, .8), "#fff2f8", "#c0185e", .5), *eye(40, 26, 3.6, (-.6, .8), "#fff2f8", "#c0185e", .5), *eye(33.6, 18.4, 2.2, (0, .5), "#fff2f8", "#c0185e", .5), *eye(45, 35.4, 1.8, (-.4, 0), "#fff2f8", "#c0185e", .5),
    (poly((18, 39), (26, 41), (33, 40), (41, 41.6), (47, 38.6), (43, 48), (33, 52), (23, 48.6)), "#ff4f9a", 1), (poly((20.4, 40.6), (26, 42.4), (33, 41.6), (41, 43), (44.6, 41.4), (41, 47), (33, 50), (24.6, 47)), "#160510", 0),
    (unary_union([poly((23, 41.8), (26, 42.4), (24.8, 45.8)), poly((30, 42), (33.4, 41.7), (31.8, 45.4)), poly((38, 42.6), (41, 43), (39.4, 46.2)), poly((28, 48.4), (31, 49.4), (29.8, 46.2)), poly((35, 49.4), (38, 48.2), (36.2, 46))]), "#fff2f8", 0)]

# The Thousandth Crane: folded, patient, enormous
F["Crane"] = sky("#0a1c3a", "#173f6e", "#3a7fae", "#fdf6e0", 99, (36, 28)) + [
    (poly((-2, 66), (10, 40), (22, 66)), "#c9d8ea", 2), (poly((66, 66), (58, 34), (40, 66)), "#c9d8ea", 2), (poly((8, 66), (22, 46), (40, 66)), "#e8f0f8", 2), (poly((22, 46), (40, 66), (27, 66)), "#b4c8de", 0),
    (poly((26, 62), (30, 36), (22, 20), (32, 12), (42, 22), (40, 44), (44, 66)), "#fbfaf4", 2), (poly((32, 12), (42, 22), (40, 44), (44, 66), (36, 60), (35, 34)), "#cfdceb", 1),
    (poly((22, 20), (32, 12), (35, 27), (25, 28)), "#ffffff", 1), (poly((22, 20), (25, 28), (2, 35)), "#e0902c", 2), (poly((22, 20), (24, 24.6), (2, 35)), "#ffbe4a", 0),
    (poly((24, 17), (33, 6.6), (39, 16), (32, 16.8)), "#d8342c", 2), (poly((33, 6.6), (39, 16), (33.6, 16.4)), "#a8221f", 0), (ell(29, 21.4, 2.1, 1.7), INK, 1), (circ(28.4, 20.9, .6), "#ffd23f", 0),
    (unary_union([line(.6, (30, 36), (36, 60)), line(.6, (26, 62), (36, 60))]), "#9fb4cc", 0)]

# Nib: the ship's navigator, a small brass drafting robot with one bright eye
F["Nib"] = sky("#0c2440", "#164a68", "#2a8a92", "#c8fff0", 107) + [
    (poly((14, 66), (17, 56), (26, 52), (38, 52), (47, 56), (50, 66)), "#3a4a78", 2), (rect(28, 45, 36, 54), GRY, 1), (unary_union([rect(28, 47.4, 36, 48.4), rect(28, 50.4, 36, 51.4)]), "#8088a0", 0),
    (LineString([(32, 9), (32, 3), (38, 1)]).buffer(.8), GRY, 1), (circ(39, 1.8, 2.2), "#ff6a4a", 1),
    (poly((32, 8), (44, 15), (49, 27), (45, 38), (35, 46), (29, 46), (19, 38), (15, 27), (20, 15)).buffer(1), "#e8b848", 2), (poly((32, 8), (44, 15), (49, 27), (45, 38), (35, 46), (32, 46), (33, 27)), "#c8902c", 0), (poly((21, 17), (28, 12.6), (24, 22), (19, 28)), "#ffe49a", 0),
    (circ(32, 27, 10.4), "#24304e", 1), (circ(32, 27, 8.4), "#0f1830", 1), (circ(32, 27, 5.6), "#4fe0e8", 1), (circ(32, 27, 2.7), "#e8ffff", 0), (circ(29.6, 24.4, 1.3), "#ffffff", 0),
    (line(1.3, (32, 38.6), (32, 46)), "#5a3a10", 0), (unary_union([circ(18.6, 29, 2), circ(45.4, 29, 2)]), "#ff6a4a", 1)]


if __name__ == "__main__":
    names, cols = list(F), 4
    rows = math.ceil(len(names) / cols)
    sheet = Image.new("RGB", (cols * CELL, rows * CELL))
    for k, n in enumerate(names):
        sheet.paste(paint(F[n], np.random.default_rng(k + 5)), ((k % cols) * CELL, (k // cols) * CELL))
    sheet.save(os.path.join(OUT, "faces.png"), optimize=True)
    json.dump({"cell": CELL, "cols": cols, "names": names}, open(os.path.join(OUT, "faces.json"), "w"))
    print(len(names), "faces", sheet.size, os.path.getsize(os.path.join(OUT, "faces.png")) // 1024, "KB")
