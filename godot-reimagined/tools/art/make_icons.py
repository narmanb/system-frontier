#!/usr/bin/env python3
"""Cuts the interface icons out of coloured card: every icon is a stack of shapes on a 32 x 32
grid, given an ink outline, a paper edge light and a soft shadow.  Writes art/ui/icons.png (atlas)
and art/ui/icons.json (names).   python3 tools/art/make_icons.py
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from shapely.geometry import Polygon, Point, LineString, box, MultiPolygon
from shapely.ops import unary_union
from shapely import affinity as af

HERE = os.path.dirname(__file__)
OUT = os.path.join(HERE, "..", "..", "art", "ui")
CELL, SS = 128, 4
U = CELL * SS / 32.0
INK = "#23232e"
RED, ORG, YEL, GRN, TEAL, BLU, NAVY, PUR, PNK = "#e2483d", "#f08a3c", "#f6c445", "#46a86b", "#27b3b0", "#3f86dc", "#1f3b86", "#7a4fd0", "#ff5a8a"
WHT, CRM, GRY, DGY, BRN, SKY = "#fbf7ec", "#efe3c4", "#b9b8b4", "#6e6f78", "#a8713f", "#9fd8f2"


def rect(x0, y0, x1, y1): return box(x0, y0, x1, y1)
def poly(*p): return Polygon(p)
def circ(x, y, r): return Point(x, y).buffer(r, 24)
def ell(x, y, rx, ry): return af.scale(circ(x, y, 1), rx, ry, origin=(x, y))
def line(w, *p, cap=2, join=2): return LineString(p).buffer(w / 2, cap_style=cap, join_style=join)
def rot(g, a, o=(16, 16)): return af.rotate(g, a, origin=o)
def move(g, x, y): return af.translate(g, x, y)
def arc(x, y, r, a0, a1, w, n=24):
    return LineString([(x + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, y + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)]).buffer(w / 2, cap_style=2)
def star(x, y, R, r, n=5, a=-90):
    return Polygon([(x + math.cos(math.radians(a + i * 180 / n)) * (R if i % 2 == 0 else r), y + math.sin(math.radians(a + i * 180 / n)) * (R if i % 2 == 0 else r)) for i in range(2 * n)])
def gear(x, y, R, r, n, hole):
    g = circ(x, y, r)
    for i in range(n):
        g = g.union(af.rotate(box(x - R * .2, y - R, x + R * .2, y), i * 360 / n, origin=(x, y)))
    return g.difference(circ(x, y, hole))
def blob(x, y, r, seed=1, n=9, k=.24):
    rng = np.random.default_rng(seed); pts = []
    for i in range(n * 2):
        a = math.pi * i / n; q = r * (1 + (k if i % 2 == 0 else -k * .5) * rng.uniform(.5, 1.2)); pts.append((x + math.cos(a) * q, y + math.sin(a) * q))
    return Polygon(pts).buffer(1.2, 8).buffer(-1.0, 8)


def ship(o=(16, 16), a=0, body=RED, wing=WHT):
    def t(g): return af.rotate(af.translate(g, o[0] - 16, o[1] - 16), a, origin=o)
    return [(t(poly((16, 9), (29, 24), (22, 25), (16, 21), (10, 25), (3, 24))), wing), (t(poly((16, 2), (20, 16), (19, 27), (13, 27), (12, 16))), body), (t(poly((16, 8), (18, 15), (16, 18), (14, 15))), SKY)]


page = poly((7, 3), (19, 3), (25, 9), (25, 29), (7, 29))
fold = poly((19, 3), (25, 9), (19, 9))
I = {}
I["file"] = [(page, WHT), (fold, GRY), (unary_union([rect(10, y, 22, y + 1.6) for y in (13, 17, 21, 25)]), BLU)]
I["person"] = [(poly((6, 29), (6, 24), (10, 19), (22, 19), (26, 24), (26, 29)), ORG), (circ(16, 11, 7), CRM), (poly((9, 11), (9.6, 6), (16, 3), (22.4, 6), (23, 11), (20, 9), (12, 9)), BRN)]
I["wrench"] = [(rot(unary_union([rect(13.4, 10, 18.6, 30), circ(16, 8, 7)]).difference(rect(13.6, 0, 18.4, 8)), 42), GRY)]
I["flag"] = [(rect(6, 3, 9, 30), BRN), (poly((9, 4), (27, 4), (23, 11), (27, 18), (9, 18)), RED), (unary_union([rect(9, 4, 14, 8.7), rect(14, 8.7, 19, 13.4), rect(9, 13.4, 14, 18), rect(19, 4, 24, 8.7), rect(19, 13.4, 24.7, 18)]).intersection(poly((9, 4), (27, 4), (23, 11), (27, 18), (9, 18))), WHT)]
I["mail"] = [(rect(3, 7, 29, 26), WHT), (poly((3, 7), (29, 7), (16, 18)), CRM), (circ(16, 17.5, 3.2), RED)]
I["hole"] = [(circ(16, 16, 13.5), PUR), (circ(16.6, 16.6, 10), NAVY), (circ(17.2, 17.2, 6.4), "#14142a"), (star(9, 8, 2.8, 1.1, 4), YEL)]
I["lens"] = [(rot(rect(13.8, 19, 18.2, 32), -42, (16, 16)), BRN), (circ(13, 13, 10), GRY), (circ(13, 13, 7), SKY), (arc(13, 13, 4.6, 190, 260, 1.8), WHT)]
def sword(a, c): return [(rot(poly((14.4, 22), (14.4, 4), (16, 1), (17.6, 4), (17.6, 22)), a), c), (rot(rect(10.5, 20.5, 21.5, 23.3), a), YEL), (rot(rect(14.4, 23, 17.6, 30), a), BRN)]
I["swords"] = sword(45, WHT) + sword(-45, SKY)
I["blocks"] = [(rect(3, 17, 15, 29), BLU), (rect(17, 17, 29, 29), GRN), (rect(10, 3, 22, 15), YEL)]
I["blot"] = [(blob(16, 16, 11.5, 4, 8, .34), "#b0266e"), (circ(12, 15, 2.6), WHT), (circ(20, 15, 2.6), WHT), (circ(12.6, 15.6, 1.1), INK), (circ(20.6, 15.6, 1.1), INK)]
I["bin"] = [(poly((6, 9), (26, 9), (23.5, 30), (8.5, 30)), TEAL), (unary_union([line(1.8, (x, 13), (16 + (x - 16) * .8, 27)) for x in (11, 16, 21)]), "#157573"), (rect(4, 5.6, 28, 9.4), "#57d0cb"), (rect(12.5, 2.6, 19.5, 5.8), "#57d0cb")]
I["info"] = [(circ(16, 16, 13.5), BLU), (rect(14, 13.4, 18, 24.5), WHT), (circ(16, 9, 2.5), WHT)]
I["help"] = [(circ(16, 16, 13.5), YEL), (unary_union([LineString([(11, 12), (11.6, 8.4), (16, 6.6), (20.6, 8.4), (21, 12.4), (16, 15.8), (16, 19.6)]).buffer(1.9, cap_style=2, join_style=1), circ(16, 24, 2.3)]), NAVY)]
I["law"] = [(rect(14.6, 4, 17.4, 27), YEL), (rect(4, 7, 28, 9.6), YEL), (rect(9, 26, 23, 29.5), YEL), (poly((2, 18), (12, 18), (10, 22), (4, 22)), BLU), (poly((20, 18), (30, 18), (28, 22), (22, 22)), BLU), (unary_union([line(1.2, (7, 9), (3, 18)), line(1.2, (7, 9), (11, 18)), line(1.2, (25, 9), (21, 18)), line(1.2, (25, 9), (29, 18))]), INK)]
I["gate"] = [(circ(16, 16, 13.8).difference(circ(16, 16, 9.4)), TEAL), (circ(16, 16, 9.4), NAVY), (star(16, 16, 7.4, 2.4, 4), YEL)] + [(rot(rect(14, 1, 18, 6.6), a), WHT) for a in (0, 90, 180, 270)]
I["dart"] = [(rot(poly((16, 1), (24, 27), (16, 22), (8, 27)), 45), WHT), (rot(poly((16, 1), (24, 27), (16, 22)), 45), GRY), (rot(poly((14.5, 22.5), (16, 31), (17.5, 22.5)), 45), ORG)]
I["alarm"] = [(poly((16, 2), (31, 29), (1, 29)), YEL), (unary_union([poly((14, 11), (18, 11), (17.3, 21), (14.7, 21)), circ(16, 24.6, 2)]), INK)]
I["box"] = [(poly((3, 11), (16, 5), (29, 11), (16, 17)), "#d9a566"), (poly((3, 11), (16, 17), (16, 30), (3, 24)), BRN), (poly((29, 11), (16, 17), (16, 30), (29, 24)), "#8a5a30"), (poly((9, 8.2), (12, 6.8), (25, 12.8), (22, 14.2)), CRM)]
I["clip"] = [(LineString([(21, 9), (21, 23), (16, 27.5), (11, 23), (11, 8), (14.6, 4.6), (18, 8), (18, 21), (16, 22.6), (14.4, 21), (14.4, 11)]).buffer(1.25, cap_style=2, join_style=1), GRY)]
I["fuel"] = [(rect(5, 8, 23, 30), RED), (rect(8, 11.5, 20, 18), WHT), (rect(7, 3, 14, 8), DGY), (LineString([(23, 13), (27, 15), (27, 25), (29, 26)]).buffer(1.3, cap_style=2), DGY), (poly((14, 20), (17, 25), (14, 28), (11, 25)), YEL)]
I["shield"] = [(poly((16, 2), (28, 6), (27, 18), (16, 30), (5, 18), (4, 6)), BLU), (poly((16, 6), (16, 26), (24, 17), (24.6, 8.8)), SKY)]
I["gun"] = [(rect(13, 2, 19, 20), GRY), (rect(7, 8, 11, 22), DGY), (rect(21, 8, 25, 22), DGY), (poly((5, 19), (27, 19), (24, 30), (8, 30)), RED), (rect(14.6, 2, 17.4, 7), YEL)]
I["star"] = [(star(16, 17, 14.6, 6.4), YEL), (star(16, 17, 7.6, 3.4), "#fff0ae")]
I["alloy"] = [(poly((8, 9), (24, 9), (30, 25), (2, 25)), "#b7c6d6"), (poly((8, 9), (24, 9), (26, 14), (6, 14)), WHT)]
I["circuits"] = [(rect(6, 6, 26, 26), GRN), (rect(11, 11, 21, 21), INK), (unary_union([rect(x, y0, x + 2.4, y1) for x in (9, 14.8, 20.6) for y0, y1 in ((1.6, 6), (26, 30.4))] + [rect(x0, y, x1, y + 2.4) for y in (9, 14.8, 20.6) for x0, x1 in ((1.6, 6), (26, 30.4))]), YEL), (rect(13.4, 13.4, 18.6, 18.6), TEAL)]
I["data"] = [(ell(16, 25, 12, 5), "#4b2f96"), (rect(4, 9, 28, 25), PUR), (ell(16, 9, 12, 5), "#b99bff"), (unary_union([arc(16, 13, 12, 25, 155, 1.6), arc(16, 19, 12, 25, 155, 1.6)]).intersection(rect(4, 12, 28, 30)), WHT)]
I["disk"] = [(poly((3, 3), (26, 3), (29, 6), (29, 29), (3, 29)), "#e9b22f"), (rect(9, 3, 23, 12), WHT), (rect(18, 4.6, 21, 10.4), INK), (rect(7, 16, 25, 29), "#fff3c8"), (star(16, 22.4, 5.4, 2.4), RED)]
I["save"] = [(poly((3, 3), (26, 3), (29, 6), (29, 29), (3, 29)), BLU), (rect(9, 3, 23, 12), GRY), (rect(18, 4.6, 21, 10.4), INK), (rect(7, 16, 25, 29), WHT), (unary_union([rect(10, y, 22, y + 1.4) for y in (19, 22.4, 25.6)]), GRY)]
I["hull"] = [(poly((16, 2), (21, 15), (30, 23), (21, 24), (19, 30), (13, 30), (11, 24), (2, 23), (11, 15)), RED), (poly((16, 7), (18.4, 15), (16, 19), (13.6, 15)), SKY)]
I["heat"] = [(rect(13, 3, 19, 20), WHT), (circ(16, 24, 6.4), RED), (rect(14.8, 9, 17.2, 22), RED), (unary_union([rect(21, y, 26, y + 1.8) for y in (5, 10, 15)]), INK)]
I["menu"] = [(circ(16, 16, 14), NAVY), (af.rotate(ell(16, 17, 13.4, 5.2).difference(ell(16, 17, 10.4, 3.2)), -24, origin=(16, 17)), YEL), (rot(poly((16, 2), (24, 24), (16, 20), (8, 24)), 38), WHT), (rot(poly((16, 2), (24, 24), (16, 20)), 38), RED), (star(8.6, 9.6, 2.6, 1, 4), YEL)]
I["pause"] = [(rect(7, 5, 13.4, 27), NAVY), (rect(18.6, 5, 25, 27), NAVY)]
I["play"] = [(poly((7, 4), (27, 16), (7, 28)), GRN)]
I["gear"] = [(gear(16, 16, 14.4, 10.6, 8, 4.4), GRY)]
I["screen"] = [(rect(3, 4, 29, 23), GRY), (rect(6, 7, 26, 20), TEAL), (poly((12, 23), (20, 23), (23, 29), (9, 29)), GRY), (poly((8, 18), (13, 12), (17, 16), (20, 13), (24, 18)), NAVY)]
I["sound"] = [(poly((3, 12), (9, 12), (17, 4), (17, 28), (9, 20), (3, 20)), GRY), (arc(17, 16, 6, -50, 50, 2.4), BLU), (arc(17, 16, 11, -50, 50, 2.4), BLU)]
I["mute"] = [(poly((3, 12), (9, 12), (17, 4), (17, 28), (9, 20), (3, 20)), GRY), (unary_union([line(3.2, (20.5, 11.5), (29, 20.5)), line(3.2, (29, 11.5), (20.5, 20.5))]), RED)]
I["note"] = [(unary_union([ell(9, 25, 5, 3.8), ell(23, 22, 5, 3.8), rect(11.6, 6, 14, 25), rect(25.6, 3, 28, 22), poly((11.6, 6), (28, 3), (28, 8), (11.6, 11))]), NAVY)]
I["pad"] = [(poly((7, 9), (25, 9), (30, 20), (28, 26), (24, 25), (20, 20), (12, 20), (8, 25), (4, 26), (2, 20)), DGY), (unary_union([rect(8, 13, 13.4, 15.4), rect(9.5, 11.5, 11.9, 16.9)]), WHT), (circ(20, 15.5, 1.7), RED), (circ(24, 13, 1.7), YEL)]
I["hand"] = [(poly((12, 15), (12, 4.6), (14, 3), (16, 4.6), (16, 13), (25, 15.6), (26, 19), (24, 29), (12, 29), (5, 20), (7, 17), (10, 19)), CRM), (rect(11, 27, 25, 31), BLU)]
I["keys"] = [(rect(2, 8, 30, 25), GRY), (unary_union([rect(5 + i * 4.6, 11, 8.4 + i * 4.6, 14) for i in range(5)] + [rect(5 + i * 4.6, 15.4, 8.4 + i * 4.6, 18.4) for i in range(5)] + [rect(9.6, 19.8, 22.4, 22.6)]), WHT)]
I["folder"] = [(poly((3, 6), (13, 6), (16, 9), (29, 9), (29, 27), (3, 27)), "#d99c2b"), (rect(3, 12, 29, 27), YEL)]
I["folder_open"] = [(poly((3, 6), (13, 6), (16, 9), (27, 9), (27, 27), (3, 27)), "#d99c2b"), (poly((8, 14), (31, 14), (26, 27), (3, 27)), YEL)]
I["folder_lock"] = [(poly((3, 6), (13, 6), (16, 9), (29, 9), (29, 27), (3, 27)), DGY), (rect(3, 12, 29, 27), GRY), (rect(12, 18, 20, 25), YEL), (arc(16, 18, 2.8, 180, 360, 1.7), INK)]
I["drive"] = [(poly((6, 9), (26, 9), (30, 17), (2, 17)), WHT), (rect(2, 17, 30, 26), GRY), (rect(5, 20, 18, 22.4), INK), (circ(25, 21.4, 1.7), "#5cf08a")]
I["planet"] = [(circ(16, 16, 9.6), ORG), (circ(16, 16, 9.6).intersection(poly((4, 12), (28, 9), (28, 13), (4, 17))), YEL), (af.rotate(ell(16, 16, 15.2, 5).difference(ell(16, 16, 11.6, 3)).difference(rect(6.4, 8, 25.6, 16)), -18, origin=(16, 16)), WHT)]
I["network"] = [(unary_union([line(2, (8, 22), (16, 10)), line(2, (24, 22), (16, 10)), line(2, (8, 24), (24, 24))]), INK), (circ(16, 9, 6), RED), (circ(8, 23, 6), YEL), (circ(24, 23, 6), TEAL)]
I["ship"] = ship()
I["ships"] = ship((11, 12), -28, BLU, SKY)[:2] + ship((20, 19), 24)
I["paint"] = [(rot(rect(13.4, 1, 18.6, 15), 38, (16, 16)), BRN), (rot(rect(11.6, 13, 20.4, 18), 38, (16, 16)), GRY), (rot(poly((11.6, 18), (20.4, 18), (19, 26), (16, 31), (13, 26)), 38, (16, 16)), PNK)]
I["exit"] = [(rect(4, 3, 20, 29), BRN), (poly((4, 3), (15, 7), (15, 31), (4, 29)), "#d9a566"), (circ(12.6, 18, 1.3), YEL), (poly((18, 13), (24, 13), (24, 8.6), (31, 16), (24, 23.4), (24, 19), (18, 19)), GRN)]
I["left"] = [(poly((22, 4), (22, 28), (7, 16)), NAVY)]
I["right"] = [(poly((10, 4), (10, 28), (25, 16)), NAVY)]
I["up"] = [(poly((4, 22), (28, 22), (16, 7)), NAVY)]
I["down"] = [(poly((4, 10), (28, 10), (16, 25)), NAVY)]
I["check"] = [(poly((3, 17), (7.4, 12.4), (13, 18), (24.6, 4.6), (29, 9), (13, 27)), GRN)]
I["cross"] = [(rot(unary_union([rect(13.2, 2.4, 18.8, 29.6), rect(2.4, 13.2, 29.6, 18.8)]), 45), RED)]
I["lock"] = [(arc(16, 13, 6.4, 180, 360, 3.4), GRY), (unary_union([rect(7.9, 12.6, 11.3, 17), rect(20.7, 12.6, 24.1, 17)]), GRY), (rect(5, 15, 27, 29), YEL), (unary_union([circ(16, 21, 2.2), rect(15, 21, 17, 26)]), INK)]
I["fold"] = [(poly((2, 22), (12, 8), (12, 24), (2, 30)), BLU), (poly((12, 8), (20, 16), (20, 30), (12, 24)), SKY), (poly((20, 16), (30, 3), (30, 18), (20, 30)), BLU)]
I["burst"] = [(star(16, 16, 15, 8, 9), ORG), (star(16, 16, 9, 5, 9), YEL)]
I["compass"] = [(circ(16, 16, 13.8), BRN), (circ(16, 16, 10.6), WHT), (rot(poly((16, 6.6), (19, 16), (13, 16)), 32), RED), (rot(poly((16, 25.4), (19, 16), (13, 16)), 32), NAVY), (circ(16, 16, 1.6), YEL)]
I["tinker"] = [(poly((3, 15), (16, 4), (29, 15)), RED), (poly((11.6, 15), (16, 4), (20.4, 15)), WHT), (rect(5, 15, 27, 29), CRM), (rect(12, 19, 20, 29), BRN), (unary_union([rect(21.6, 18, 25.4, 22)]), SKY)]
I["map"] = [(poly((2, 7), (11, 4), (11, 26), (2, 29)), CRM), (poly((11, 4), (21, 7), (21, 29), (11, 26)), "#d8c79a"), (poly((21, 7), (30, 4), (30, 26), (21, 29)), CRM), (unary_union([line(1.8, (6, 22), (10, 15)), line(1.8, (13, 13), (18, 17)), line(1.8, (21.5, 14), (24.6, 11))]), RED), (star(25.6, 10, 3.6, 1.5), YEL)]
I["chip"] = I["circuits"]
I["system"] = [(rect(4, 3, 28, 21), GRY), (rect(7, 6, 25, 18), NAVY), (star(20, 10, 3, 1.2, 4), YEL), (circ(12, 14.6, 2.6), ORG), (rect(2, 22, 30, 29), GRY), (rect(18, 24.6, 27, 26.6), INK), (circ(6, 25.6, 1.3), "#5cf08a")]
I["trophy"] = [(unary_union([arc(9, 10, 4.6, 90, 270, 2.2), arc(23, 10, 4.6, -90, 90, 2.2)]), YEL), (poly((8, 4), (24, 4), (22, 16), (18, 20), (14, 20), (10, 16)), YEL), (rect(14.4, 20, 17.6, 25), ORG), (rect(9, 25, 23, 29.5), BRN)]
I["clock"] = [(circ(16, 16, 13.6), GRY), (circ(16, 16, 10.6), WHT), (unary_union([line(2.2, (16, 16), (16, 8.4)), line(2.2, (16, 16), (21.6, 18.6))]), INK)]
I["error"] = [(circ(16, 16, 13.8), RED), (rot(unary_union([rect(14, 6.4, 18, 25.6), rect(6.4, 14, 25.6, 18)]), 45), WHT)]
I["warn"] = I["alarm"]
I["book"] = [(poly((3, 6), (15, 8), (15, 28), (3, 26)), PUR), (poly((29, 6), (17, 8), (17, 28), (29, 26)), PUR), (poly((5, 5), (15.4, 8), (15.4, 26), (5, 23)), WHT), (poly((27, 5), (16.6, 8), (16.6, 26), (27, 23)), CRM)]
I["target"] = [(circ(16, 16, 13.6).difference(circ(16, 16, 10)), RED), (circ(16, 16, 10).difference(circ(16, 16, 5.4)), WHT), (circ(16, 16, 5.4), RED)]
I["home"] = [(poly((2, 16), (16, 3), (30, 16)), RED), (rect(6, 16, 26, 29), CRM), (rect(13, 20, 19, 29), BRN)]
I["trash_full"] = [(poly((8, 9), (11, 2), (17, 5), (21, 1), (25, 9)), WHT)] + I["bin"][:2] + [(rect(4, 8, 28, 11.4), "#57d0cb")]
I["bolt"] = [(poly((19, 1), (6, 18), (14.6, 18), (12, 31), (26, 13), (17, 13)), YEL)]
I["cloud"] = [(unary_union([circ(10, 19, 6.4), circ(17, 13.6, 7.6), circ(23.4, 19.4, 5.8), rect(10, 18, 23.6, 25.2)]), "#5b3a92")]


def paint(layers):
    n = int(CELL * SS)
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    # soft shadow below the whole stack
    whole = unary_union([g for g, _ in layers]).buffer(0.75)
    sh = Image.new("L", (n, n), 0); _fill(ImageDraw.Draw(sh), move(whole, 0.7, 1.0), 120)
    sh = sh.filter(ImageFilter.GaussianBlur(U * .55))
    img.paste((18, 16, 36, 255), (0, 0), sh)
    for g, col in layers:
        s = Image.new("L", (n, n), 0); _fill(ImageDraw.Draw(s), move(g, 0.35, 0.6).buffer(.35), 90)
        base = np.array(img)[..., 3]
        s = Image.fromarray((np.array(s.filter(ImageFilter.GaussianBlur(U * .3))).astype(float) * (base / 255.0)).astype("uint8"))
        img.paste((18, 16, 36, 255), (0, 0), s)
        d = ImageDraw.Draw(img)
        _fill(d, g.buffer(0.62, join_style=2), INK)
        _fill(d, g, col)
        hi = Image.new("L", (n, n), 0); _fill(ImageDraw.Draw(hi), g.difference(move(g, .85, .85)), 120)
        img.paste((255, 255, 255, 255), (0, 0), hi)
        lo = Image.new("L", (n, n), 0); _fill(ImageDraw.Draw(lo), g.difference(move(g, -.85, -.85)), 62)
        img.paste((10, 6, 40, 255), (0, 0), lo)
    return img.resize((CELL, CELL), Image.LANCZOS)


def _fill(d, g, col):
    if g.is_empty: return
    for p in (g.geoms if hasattr(g, "geoms") else [g]):
        if p.geom_type != "Polygon" or p.area < .02: continue
        if p.interiors:
            m = Image.new("L", d.im.size, 0); md = ImageDraw.Draw(m)
            md.polygon([(x * U, y * U) for x, y in p.exterior.coords], fill=255)
            for i in p.interiors: md.polygon([(x * U, y * U) for x, y in i.coords], fill=0)
            d.bitmap((0, 0), m, fill=col)
        else:
            d.polygon([(x * U, y * U) for x, y in p.exterior.coords], fill=col)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = list(I)
    cols = 10
    rows = math.ceil(len(names) / cols)
    sheet = Image.new("RGBA", (cols * CELL, rows * CELL), (0, 0, 0, 0))
    for k, n in enumerate(names):
        sheet.paste(paint(I[n]), ((k % cols) * CELL, (k // cols) * CELL))
    # bleed colour into transparent texels so scaled edges stay clean
    a = np.array(sheet).astype(np.float32)
    mask = a[..., 3:4] > 8
    rgb = np.where(mask, a[..., :3], 35)
    sheet = Image.fromarray(np.concatenate([rgb, a[..., 3:4]], axis=2).astype("uint8"), "RGBA")
    sheet.save(os.path.join(OUT, "icons.png"), optimize=True)
    json.dump({"cell": CELL, "cols": cols, "names": names}, open(os.path.join(OUT, "icons.json"), "w"))
    print(len(names), "icons", sheet.size, os.path.getsize(os.path.join(OUT, "icons.png")) // 1024, "KB")
