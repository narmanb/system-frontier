#!/usr/bin/env python3
"""Draws the project's own typefaces from stroke skeletons.

  Desk Regular / Desk Bold   interface sans, in the spirit of 1990s desktop lettering
  Scissor                    heavy display face with faceted, scissor-cut curves

Every glyph is defined below as centre lines and expanded with shapely, so no outline is taken
from an existing font.   python3 tools/art/make_fonts.py
"""
import math, os, random, sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from shapely.geometry import LineString, Polygon, Point, box, MultiPolygon
from shapely.ops import unary_union
from shapely.affinity import scale as sscale, translate as stranslate

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "fonts")
CAP, XH, ASC, DESC = 700, 522, 742, 190
STEPS = 7


class Pen:
    """Stroke environment for one glyph: width w, half stroke h, soft corner radius."""

    def __init__(self, w, h, soft):
        self.w, self.h, self.soft = w, h, soft
        self.parts = []
        self.cuts = []
        self.L, self.R = 0, w                    # outer edges
        self.l, self.r = h, w - h                # stem centres
        self.m = w / 2
        self.B, self.b = 0, h
        self.C, self.c = CAP, CAP - h
        self.X, self.x = XH, XH - h
        self.A, self.a = ASC, ASC - h
        self.D, self.d = -DESC, -DESC + h

    def line(self, *pts, r=0.0, cap="flat", join="mitre", h=None):
        pts = _round(pts, r)
        g = LineString(pts).buffer(h or self.h, cap_style={"flat": 2, "round": 1, "square": 3}[cap],
                                   join_style={"mitre": 2, "round": 1, "bevel": 3}[join], mitre_limit=6)
        self.parts.append(g)
        return g

    def ring(self, x0, y0, x1, y1, r, h=None):
        """Closed bowl through a rounded rectangle of centre lines."""
        k = 0.0
        pts = _arc_rect(x0, y0, x1, y1, r)
        ls = LineString(pts + [pts[0], pts[1]])
        self.parts.append(ls.buffer(h or self.h, cap_style=2, join_style=1))

    def dot(self, x, y, s=None):
        s = s or self.h * 1.16
        self.parts.append(box(x - s, y - s, x + s, y + s))

    def poly(self, *pts):
        self.parts.append(Polygon(pts))

    def shape(self, clip=None):
        g = unary_union(self.parts)
        if clip:
            g = g.intersection(box(-2000, clip[0], 4000, clip[1]))
        return g


def _round(pts, r):
    pts = [tuple(p) for p in pts]
    if r <= 0 or len(pts) < 3:
        return [p[:2] for p in pts]
    out = [pts[0][:2]]
    for i in range(1, len(pts) - 1):
        a, b, c = pts[i - 1][:2], pts[i][:2], pts[i + 1][:2]
        rad = pts[i][2] if len(pts[i]) > 2 else r
        la, lc = math.dist(a, b), math.dist(b, c)
        t = min(rad, la * (0.5 if i > 1 else 1.0), lc * (0.5 if i < len(pts) - 2 else 1.0))
        if t < 1:
            out.append(b)
            continue
        p0 = (b[0] + (a[0] - b[0]) / la * t, b[1] + (a[1] - b[1]) / la * t)
        p3 = (b[0] + (c[0] - b[0]) / lc * t, b[1] + (c[1] - b[1]) / lc * t)
        k = 0.56
        p1 = (p0[0] + (b[0] - p0[0]) * k, p0[1] + (b[1] - p0[1]) * k)
        p2 = (p3[0] + (b[0] - p3[0]) * k, p3[1] + (b[1] - p3[1]) * k)
        for s in range(STEPS + 1):
            u = s / STEPS
            q = [(1 - u) ** 3 * p0[j] + 3 * (1 - u) ** 2 * u * p1[j] + 3 * (1 - u) * u * u * p2[j] + u ** 3 * p3[j] for j in (0, 1)]
            out.append(tuple(q))
    out.append(pts[-1][:2])
    return out


def _arc_rect(x0, y0, x1, y1, r):
    rx, ry = min(r, (x1 - x0) / 2), min(r * 1.12, (y1 - y0) / 2)
    out = []
    for cx, cy, a0 in ((x1 - rx, y0 + ry, -90), (x1 - rx, y1 - ry, 0), (x0 + rx, y1 - ry, 90), (x0 + rx, y0 + ry, 180)):
        for s in range(STEPS + 2):
            a = math.radians(a0 + 90 * s / (STEPS + 1))
            # slightly squared curve
            c, sn = math.cos(a), math.sin(a)
            e = 0.92
            out.append((cx + rx * math.copysign(abs(c) ** e, c), cy + ry * math.copysign(abs(sn) ** e, sn)))
    return out


# ---------------------------------------------------------------- glyphs
G = {}


def glyph(ch, w, lsb="s", rsb="s", clip=None):
    def deco(f):
        G[ch] = (w, f, lsb, rsb, clip)
        return f
    return deco


CLIP = (0, CAP)
XCLIP = (0, XH)

@glyph("A", 650, "d", "d", CLIP)
def _(p):
    p.line((p.L - p.h * 0.55 + p.h, -40), (p.m, CAP + p.h * 0.9), (p.R + p.h * 0.55 - p.h, -40))
    p.line((p.w * 0.2, 205), (p.w * 0.8, 205))
    p.poly((p.w * 0.36, CAP - 4), (p.w * 0.64, CAP - 4), (p.w * 0.6, CAP - 90), (p.w * 0.4, CAP - 90))

@glyph("B", 575, "s", "o")
def _(p):
    p.line((p.l, 0), (p.l, CAP))
    p.line((p.l, p.c), (p.r - 26, p.c), (p.r - 26, 372), (p.l, 372), r=150)
    p.line((p.l, 372), (p.r, 372), (p.r, p.b), (p.l, p.b), r=165)

@glyph("C", 600, "o", "c")
def _(p):
    p.line((p.R - 14, CAP * .735), (p.r, CAP * .755), (p.r, p.c), (p.l, p.c), (p.l, p.b), (p.r, p.b), (p.r, CAP * .245), (p.R - 14, CAP * .265), r=225)

@glyph("D", 625, "s", "o")
def _(p):
    p.line((p.l, 0), (p.l, CAP))
    p.line((p.l, p.c), (p.r, p.c), (p.r, p.b), (p.l, p.b), r=245)

@glyph("E", 510, "s", "c")
def _(p):
    p.line((p.R, p.c), (p.l, p.c), (p.l, p.b), (p.R, p.b))
    p.line((p.l, 362), (p.R - 45, 362))

@glyph("F", 490, "s", "c")
def _(p):
    p.line((p.R, p.c), (p.l, p.c), (p.l, 0))
    p.line((p.l, 350), (p.R - 45, 350))

@glyph("G", 635, "o", "s")
def _(p):
    p.line((p.R - 20, CAP * .745), (p.r, CAP * .765), (p.r, p.c), (p.l, p.c), (p.l, p.b), (p.r, p.b), (p.r, 335), r=228)
    p.line((p.m + 20, 318), (p.R, 318))
    p.line((p.r, 0), (p.r, 340))

@glyph("H", 615, "s", "s")
def _(p):
    p.line((p.l, 0), (p.l, CAP)); p.line((p.r, 0), (p.r, CAP)); p.line((p.l, 360), (p.r, 360))

@glyph("I", 0, "s", "s")
def _(p):
    p.line((p.m, 0), (p.m, CAP))

@glyph("J", 430, "c", "s")
def _(p):
    p.line((p.r, CAP), (p.r, p.b), (p.l, p.b), (p.l, 235), r=165)

@glyph("K", 600, "s", "d", CLIP)
def _(p):
    p.line((p.l, 0), (p.l, CAP))
    p.line((p.l + p.h * .4, 255), (p.R - p.h * 0.9, CAP + 40))
    p.line((p.w * .36, 392), (p.R - p.h * 0.35, -50))

@glyph("L", 475, "s", "c")
def _(p):
    p.line((p.l, CAP), (p.l, p.b), (p.R, p.b))

@glyph("M", 755, "s", "s", CLIP)
def _(p):
    p.line((p.l, 0), (p.l, CAP)); p.line((p.r, 0), (p.r, CAP))
    p.line((p.l + p.h * 0.2, CAP + 20), (p.m, 215), (p.r - p.h * 0.2, CAP + 20))

@glyph("N", 630, "s", "s", CLIP)
def _(p):
    p.line((p.l, 0), (p.l, CAP)); p.line((p.r, 0), (p.r, CAP))
    p.line((p.l + p.h * 0.1, CAP + 10), (p.r - p.h * 0.1, -10))

@glyph("O", 665, "o", "o")
def _(p):
    p.ring(p.l, p.b, p.r, p.c, 262)

@glyph("P", 565, "s", "o")
def _(p):
    p.line((p.l, 0), (p.l, CAP))
    p.line((p.l, p.c), (p.r, p.c), (p.r, 300), (p.l, 300), r=180)

@glyph("Q", 665, "o", "o")
def _(p):
    p.ring(p.l, p.b, p.r, p.c, 262)
    p.line((p.w * .56, 190), (p.R + 6, -62))

@glyph("R", 610, "s", "d", CLIP)
def _(p):
    p.line((p.l, 0), (p.l, CAP))
    p.line((p.l, p.c), (p.r - 26, p.c), (p.r - 26, 322), (p.l, 322), r=170)
    p.line((p.w * .47, 330), (p.R - p.h * 0.55, -40))

@glyph("S", 560, "o", "o")
def _(p):
    p.line((p.R - 22, CAP * .765), (p.r, CAP * .79), (p.r, p.c), (p.l, p.c, 185), (p.l, 372, 150), (p.r, 340, 150), (p.r, p.b, 185), (p.l, p.b), (p.l, CAP * .21), (p.L + 22, CAP * .235), r=185, join="round")

@glyph("T", 565, "d", "d")
def _(p):
    p.line((0, p.c), (p.w, p.c)); p.line((p.m, 0), (p.m, CAP))

@glyph("U", 615, "s", "s")
def _(p):
    p.line((p.l, CAP), (p.l, p.b), (p.r, p.b), (p.r, CAP), r=225)

@glyph("V", 630, "d", "d", CLIP)
def _(p):
    p.line((p.L + p.h * 0.45, CAP + 40), (p.m, -p.h * 0.9), (p.R - p.h * 0.45, CAP + 40))
    p.poly((p.w * 0.36, 4), (p.w * 0.64, 4), (p.w * 0.6, 90), (p.w * 0.4, 90))

@glyph("W", 890, "d", "d", CLIP)
def _(p):
    h = p.h
    p.line((h * 0.65, CAP + 40), (p.w * .27, -h * 0.7), (p.m, CAP * .92), (p.w * .73, -h * 0.7), (p.w - h * 0.65, CAP + 40))
    for c in (.27, .73):
        p.poly((p.w * c - h, 3), (p.w * c + h, 3), (p.w * c + h * .7, 80), (p.w * c - h * .7, 80))

@glyph("X", 610, "d", "d", CLIP)
def _(p):
    p.line((p.h * .85, -30), (p.w - p.h * .95, CAP + 30)); p.line((p.h * .95, CAP + 30), (p.w - p.h * .85, -30))

@glyph("Y", 600, "d", "d", CLIP)
def _(p):
    p.line((p.h * 0.6, CAP + 40), (p.m, 300), (p.w - p.h * 0.6, CAP + 40)); p.line((p.m, 0), (p.m, 330))

@glyph("Z", 555, "c", "c")
def _(p):
    p.line((0, p.c), (p.R, p.c)); p.line((0, p.b), (p.R, p.b))
    p.poly((p.R - p.h * 2.75, CAP - p.h), (p.R, CAP - p.h * 0.6), (p.R, CAP - p.h * 1.7), (p.h * 2.75, p.h), (0, p.h * 0.6), (0, p.h * 1.7))

# lowercase ------------------------------------------------------
@glyph("a", 485, "o", "s")
def _(p):
    p.line((p.l + 4, XH * .80), (p.l + 14, p.x), (p.r, p.x), (p.r, 0), r=150)
    p.line((p.r, 312), (p.l, 312), (p.l, p.b), (p.r, p.b, 160), (p.r, 260), r=125)

@glyph("b", 520, "s", "o")
def _(p):
    p.line((p.l, 0), (p.l, ASC)); p.ring(p.l, p.b, p.r, p.x, 195)

@glyph("c", 460, "o", "c")
def _(p):
    p.line((p.R - 10, XH * .70), (p.r, XH * .72), (p.r, p.x), (p.l, p.x), (p.l, p.b), (p.r, p.b), (p.r, XH * .28), (p.R - 10, XH * .30), r=180)

@glyph("d", 520, "o", "s")
def _(p):
    p.line((p.r, 0), (p.r, ASC)); p.ring(p.l, p.b, p.r, p.x, 195)

@glyph("e", 500, "o", "o")
def _(p):
    p.line((p.l, 272), (p.r, 272), (p.r, p.x, 190), (p.l, p.x, 190), (p.l, p.b, 190), (p.r - 2, p.b, 150), (p.r - 2, 168), r=1)

@glyph("f", 325, "c", "c")
def _(p):
    s = p.w * .36
    p.line((s, 0), (s, p.a), (p.R + 14, p.a), r=140); p.line((0, XH - p.h * .92), (p.R - 4, XH - p.h * .92), h=p.h * .92)

@glyph("g", 520, "o", "s")
def _(p):
    p.ring(p.l, p.b, p.r, p.x, 195); p.line((p.r, XH), (p.r, p.d), (p.l + 20, p.d), (p.l + 10, -DESC * .42), r=150)

@glyph("h", 505, "s", "s")
def _(p):
    p.line((p.l, 0), (p.l, ASC)); p.line((p.l, 250), (p.l, p.x), (p.r, p.x), (p.r, 0), r=170)

@glyph("i", 0, "s", "s")
def _(p):
    p.line((p.m, 0), (p.m, XH)); p.dot(p.m, 682)

@glyph("j", 200, "c", "s")
def _(p):
    p.line((p.r, XH), (p.r, p.d), (p.L - 10, p.d), r=120); p.dot(p.r, 682)

@glyph("k", 480, "s", "d", (0, ASC))
def _(p):
    p.line((p.l, 0), (p.l, ASC))
    p.parts.append(LineString([(p.l + p.h * .3, 185), (p.R - p.h * 1.1, XH + 40)]).buffer(p.h, cap_style=2).intersection(box(0, 0, 2000, XH)))
    p.line((p.w * .36, 300), (p.R - p.h * .45, -46))

@glyph("l", 0, "s", "s")
def _(p):
    p.line((p.m, 0), (p.m, ASC))

@glyph("m", 785, "s", "s")
def _(p):
    p.line((p.l, 0), (p.l, XH))
    p.line((p.l, 250), (p.l, p.x), (p.m, p.x), (p.m, 0), r=150)
    p.line((p.m, 250), (p.m, p.x), (p.r, p.x), (p.r, 0), r=150)

@glyph("n", 505, "s", "s")
def _(p):
    p.line((p.l, 0), (p.l, XH)); p.line((p.l, 250), (p.l, p.x), (p.r, p.x), (p.r, 0), r=170)

@glyph("o", 525, "o", "o")
def _(p):
    p.ring(p.l, p.b, p.r, p.x, 205)

@glyph("p", 520, "s", "o")
def _(p):
    p.line((p.l, -DESC), (p.l, XH)); p.ring(p.l, p.b, p.r, p.x, 195)

@glyph("q", 520, "o", "s")
def _(p):
    p.line((p.r, -DESC), (p.r, XH)); p.ring(p.l, p.b, p.r, p.x, 195)

@glyph("r", 330, "s", "c")
def _(p):
    p.line((p.l, 0), (p.l, XH)); p.line((p.l, 230), (p.l, p.x), (p.R + 8, p.x), r=165)

@glyph("s", 445, "o", "o")
def _(p):
    p.line((p.R - 20, XH * .74), (p.r - 4, XH * .78), (p.r - 4, p.x), (p.l, p.x, 125), (p.l, 285, 105), (p.r, 244, 105), (p.r, p.b, 125), (p.l + 2, p.b), (p.l + 2, XH * .22), (p.L + 18, XH * .26), r=125, join="round")

@glyph("t", 330, "c", "c")
def _(p):
    s = p.w * .36
    p.line((s, 668), (s, p.b), (p.R, p.b), r=130); p.line((0, XH - p.h * .92), (p.R - 8, XH - p.h * .92), h=p.h * .92)

@glyph("u", 505, "s", "s")
def _(p):
    p.line((p.r, 0), (p.r, XH)); p.line((p.l, XH), (p.l, p.b), (p.r, p.b), (p.r, 272), r=170)

@glyph("v", 490, "d", "d", XCLIP)
def _(p):
    p.line((p.h * .5, XH + 40), (p.m, -p.h * .8), (p.w - p.h * .5, XH + 40))
    p.poly((p.m - p.h, 3), (p.m + p.h, 3), (p.m + p.h * .7, 70), (p.m - p.h * .7, 70))

@glyph("w", 735, "d", "d", XCLIP)
def _(p):
    h = p.h
    p.line((h * .65, XH + 40), (p.w * .27, -h * .6), (p.m, XH * .95), (p.w * .73, -h * .6), (p.w - h * .65, XH + 40))
    for c in (.27, .73):
        p.poly((p.w * c - h, 3), (p.w * c + h, 3), (p.w * c + h * .7, 66), (p.w * c - h * .7, 66))

@glyph("x", 485, "d", "d", XCLIP)
def _(p):
    p.line((p.h * .85, -30), (p.w - p.h * .95, XH + 30)); p.line((p.h * .95, XH + 30), (p.w - p.h * .85, -30))

@glyph("y", 490, "d", "d", (-DESC, XH))
def _(p):
    p.line((p.h * .5, XH + 40), (p.m + p.h * .1, 0)); p.line((p.w - p.h * .5, XH + 40), (p.w * .30, -DESC - 40))

@glyph("z", 440, "c", "c")
def _(p):
    p.line((0, p.x), (p.R, p.x)); p.line((0, p.b), (p.R, p.b))
    p.poly((p.R - p.h * 2.7, XH - p.h), (p.R, XH - p.h * .6), (p.R, XH - p.h * 1.6), (p.h * 2.7, p.h), (0, p.h * .6), (0, p.h * 1.6))

# digits ---------------------------------------------------------
@glyph("0", 530, "o", "o")
def _(p):
    p.ring(p.l, p.b, p.r, p.c, 215)

@glyph("1", 530, "o", "o")
def _(p):
    x = p.w * .56
    p.line((x, 0), (x, CAP)); p.line((p.w * .20, 520), (x, CAP - p.h * 1.1), join="round")
    p.line((p.w * .20, p.b), (p.w * .92, p.b))

@glyph("2", 530, "o", "o")
def _(p):
    p.line((p.L + 8, CAP * .70), (p.l, CAP * .74), (p.l, p.c), (p.r, p.c), (p.r, 380, 150), (p.l + 6, 120, 60), (p.l + 6, p.b), r=185, join="round")
    p.line((p.L + 6, p.b), (p.R, p.b))

@glyph("3", 530, "o", "o")
def _(p):
    p.line((p.L + 14, CAP * .75), (p.l, CAP * .79), (p.l, p.c), (p.r - 14, p.c), (p.r - 14, 374), (p.w * .36, 374), r=170)
    p.line((p.w * .36, 374), (p.r, 374), (p.r, p.b), (p.l, p.b), (p.l, CAP * .21), (p.L + 12, CAP * .25), r=175)

@glyph("4", 530, "o", "o", CLIP)
def _(p):
    x = p.w * .70
    p.line((x, 0), (x, CAP)); p.line((p.L, 190), (p.R + 4, 190))
    p.line((x - p.h * .2, CAP + 10), (p.L + p.h * .75, 170))

@glyph("5", 530, "o", "o")
def _(p):
    p.line((p.R - 18, p.c), (p.l + 16, p.c), (p.l + 4, 372))
    p.line((p.l - 6, 398), (p.l + 60, 440, 60), (p.r, 440), (p.r, p.b), (p.l, p.b), (p.l, CAP * .21), (p.L + 10, CAP * .25), r=185)

@glyph("6", 530, "o", "o")
def _(p):
    p.ring(p.l, p.b, p.r, 432, 185)
    p.line((p.l, 240), (p.l, p.c), (p.r - 10, p.c), (p.r - 8, CAP * .80), r=205)

@glyph("7", 530, "o", "o", CLIP)
def _(p):
    p.line((p.L + 6, p.c), (p.R, p.c)); p.line((p.R - p.h * 1.1, CAP - p.h), (p.w * .36, -40))

@glyph("8", 530, "o", "o")
def _(p):
    p.ring(p.l + 18, 372, p.r - 18, p.c, 150); p.ring(p.l, p.b, p.r, 372, 172)

@glyph("9", 530, "o", "o")
def _(p):
    p.ring(p.l, CAP - 432, p.r, p.c, 185)
    p.line((p.r, CAP - 240), (p.r, p.b), (p.l + 10, p.b), (p.l + 8, CAP * .20), r=205)

# punctuation ----------------------------------------------------
def simple(ch, w, lsb="c", rsb="c", clip=None):
    return glyph(ch, w, lsb, rsb, clip)

@simple(".", 0, "s", "s")
def _(p): p.dot(p.m, p.h * 1.16)
@simple(",", 0, "s", "s")
def _(p):
    s = p.h * 1.16; p.dot(p.m, s); p.poly((p.m - s * .1, 6), (p.m + s, 6), (p.m + s, -20), (p.m + s * .1, -130), (p.m - s * .8, -130))
@simple(":", 0, "s", "s")
def _(p): p.dot(p.m, p.h * 1.16); p.dot(p.m, 420)
@simple(";", 0, "s", "s")
def _(p):
    s = p.h * 1.16; p.dot(p.m, s); p.dot(p.m, 420); p.poly((p.m - s * .1, 6), (p.m + s, 6), (p.m + s, -20), (p.m + s * .1, -130), (p.m - s * .8, -130))
@simple("!", 0, "s", "s")
def _(p): p.dot(p.m, p.h * 1.16); p.poly((p.m - p.h * 1.08, CAP), (p.m + p.h * 1.08, CAP), (p.m + p.h * .8, 210), (p.m - p.h * .8, 210))
@simple("?", 470, "o", "o")
def _(p):
    p.line((p.L + 8, CAP * .72), (p.l, CAP * .76), (p.l, p.c), (p.r, p.c), (p.r, 410), (p.m, 340, 90), (p.m, 195), r=165); p.dot(p.m, p.h * 1.16)
@simple("'", 0, "s", "s")
def _(p): p.poly((p.m - p.h, CAP), (p.m + p.h, CAP), (p.m + p.h * .75, 470), (p.m - p.h * .75, 470))
@simple('"', 250, "s", "s")
def _(p):
    for x in (p.l, p.r): p.poly((x - p.h, CAP), (x + p.h, CAP), (x + p.h * .75, 470), (x - p.h * .75, 470))
@simple("-", 320)
def _(p): p.line((0, 285), (p.w, 285))
@simple("_", 560, "z", "z")
def _(p): p.line((0, -110), (p.w, -110))
@simple("+", 520)
def _(p): p.line((0, 325), (p.w, 325)); p.line((p.m, 325 - p.m), (p.m, 325 + p.m))
@simple("=", 520)
def _(p): p.line((0, 225), (p.w, 225)); p.line((0, 425), (p.w, 425))
@simple("/", 380, "d", "d", (-90, 760))
def _(p): p.line((p.h * .7, -120), (p.w - p.h * .7, 790))
@simple("\\", 380, "d", "d", (-90, 760))
def _(p): p.line((p.h * .7, 790), (p.w - p.h * .7, -120))
@simple("|", 0, "s", "s")
def _(p): p.line((p.m, -150), (p.m, 780))
@simple("(", 235, "o", "c")
def _(p): p.line((p.R + 10, 762), (p.l, 600, 170), (p.l, 20, 170), (p.R + 10, -142), r=220, join="round")
@simple(")", 235, "c", "o")
def _(p): p.line((p.L - 10, 762), (p.r, 600, 170), (p.r, 20, 170), (p.L - 10, -142), r=220, join="round")
@simple("[", 235, "s", "c")
def _(p): p.line((p.R, 750), (p.l, 750), (p.l, -130), (p.R, -130))
@simple("]", 235, "c", "s")
def _(p): p.line((p.L, 750), (p.r, 750), (p.r, -130), (p.L, -130))
@simple("{", 290, "c", "c")
def _(p): p.line((p.R, 750), (p.m, 750), (p.m, 310), (p.L, 310), r=80); p.line((p.R, -130), (p.m, -130), (p.m, 310), (p.L, 310), r=80)
@simple("}", 290, "c", "c")
def _(p): p.line((p.L, 750), (p.m, 750), (p.m, 310), (p.R, 310), r=80); p.line((p.L, -130), (p.m, -130), (p.m, 310), (p.R, 310), r=80)
@simple("<", 460, "c", "c")
def _(p): p.line((p.R, 560), (p.L + p.h, 325), (p.R, 90))
@simple(">", 460, "c", "c")
def _(p): p.line((p.L, 560), (p.R - p.h, 325), (p.L, 90))
@simple("*", 380, "c", "c")
def _(p):
    for a in (90, 210, 330):
        c, n = math.cos(math.radians(a)) * 180, math.sin(math.radians(a)) * 180
        p.line((p.m - c, 520 - n), (p.m + c, 520 + n), h=p.h * .8)
@simple("#", 600, "c", "c")
def _(p):
    h = p.h * .8
    p.line((p.w * .26, 0), (p.w * .40, CAP), h=h); p.line((p.w * .60, 0), (p.w * .74, CAP), h=h); p.line((0, 235), (p.w - 24, 235), h=h); p.line((24, 465), (p.w, 465), h=h)
@simple("%", 760, "o", "o")
def _(p):
    h = p.h * .8
    p.ring(h, 372, 300 - h, CAP - h, 110, h=h); p.ring(p.w - 300 + h, h, p.w - h, 328, 110, h=h); p.line((p.w * .26, 0), (p.w * .74, CAP), h=h)
@simple("&", 660, "o", "d", (0, CAP))
def _(p):
    p.line((p.R - 6, -30), (p.w * .23, 470), (p.w * .23, p.c), (p.w * .62, p.c), (p.w * .62, 440, 120), (p.l, 270, 150), (p.l, p.b), (p.w * .62, p.b, 190), (p.w * .90, 330), r=150, join="round")
@simple("@", 830, "o", "o")
def _(p):
    h = p.h * .78
    p.line((p.w * .74, 20), (p.w * .60, -90 + h), (h, -90 + h), (h, p.c), (p.w - h, p.c), (p.w - h, 150), (p.w * .70, 150), (p.w * .70, 480), r=240, h=h)
    p.ring(p.w * .30, 160, p.w * .70, 480, 140, h=h)
@simple("$", 560, "o", "o")
def _(p):
    p.line((p.R - 22, CAP * .755), (p.r, CAP * .78), (p.r, p.c - 24), (p.l, p.c - 24, 170), (p.l, 370, 145), (p.r, 340, 145), (p.r, p.b + 24, 170), (p.l, p.b + 24), (p.l, CAP * .22), (p.L + 22, CAP * .245), r=170, join="round")
    p.line((p.m, -80), (p.m, CAP + 80), h=p.h * .8)
@simple("^", 440, "c", "c", (0, CAP))
def _(p): p.line((p.h * .6, 420), (p.m, CAP - p.h * .8), (p.w - p.h * .6, 420))
@simple("~", 520, "c", "c")
def _(p): p.line((p.L + 6, 250), (p.l, 400), (p.m, 400), (p.m, 262), (p.r, 262), (p.R - 6, 410), r=95)
@simple("`", 260, "c", "c")
def _(p): p.poly((0, 760), (130, 760), (230, 610), (130, 610))
@simple("\u2013", 520)
def _(p): p.line((0, 285), (p.w, 285))
@simple("\u2014", 820)
def _(p): p.line((0, 285), (p.w, 285))
@simple("\u2026", 640, "s", "s")
def _(p):
    s = p.h * 1.16
    for x in (s, p.m, p.w - s): p.dot(x, s)
@simple("\u00b7", 0, "s", "s")
def _(p): p.dot(p.m, 325)
@simple("\u2022", 260, "s", "s")
def _(p): p.parts.append(Point(p.m, 325).buffer(125, 10))
@simple("\u00d7", 420, "c", "c")
def _(p): p.line((p.h * .7, 325 - 210 + p.h * .7), (p.w - p.h * .7, 325 + 210 - p.h * .7), cap="square", h=p.h * .9); p.line((p.h * .7, 325 + 210 - p.h * .7), (p.w - p.h * .7, 325 - 210 + p.h * .7), cap="square", h=p.h * .9)
@simple("\u00b0", 300, "o", "o")
def _(p): p.ring(p.h * .75, 450, p.w - p.h * .75, CAP - p.h * .4, 120, h=p.h * .75)
@simple("\u2019", 0, "s", "s")
def _(p):
    s = p.h * 1.16; p.dot(p.m, CAP - s); p.poly((p.m - s * .1, CAP - s * 1.9), (p.m + s, CAP - s * 1.9), (p.m + s, CAP - s * 2.2), (p.m + s * .1, 470), (p.m - s * .8, 470))
@simple("\u201c", 300, "s", "s")
def _(p):
    s = p.h * 1.1
    for x in (s, p.w - s): p.dot(x, 470 + s); p.poly((x + s * .1, 470 + s * 1.9), (x - s, 470 + s * 1.9), (x - s, 470 + s * 2.2), (x - s * .1, CAP), (x + s * .8, CAP))
@simple("\u201d", 300, "s", "s")
def _(p):
    s = p.h * 1.1
    for x in (s, p.w - s): p.dot(x, CAP - s); p.poly((x - s * .1, CAP - s * 1.9), (x + s, CAP - s * 1.9), (x + s, CAP - s * 2.2), (x + s * .1, 470), (x - s * .8, 470))
@simple("\u2192", 700, "c", "c")
def _(p): p.line((0, 325), (p.w - p.h * 1.6, 325)); p.line((p.w - 290, 590), (p.w - p.h * 1.3, 325), (p.w - 290, 60))
@simple("\u2190", 700, "c", "c")
def _(p): p.line((p.w, 325), (p.h * 1.6, 325)); p.line((290, 590), (p.h * 1.3, 325), (290, 60))
@simple("\u25b6", 480, "c", "c")
def _(p): p.poly((0, 90), (0, 610), (p.w, 350))
@simple("\u25c0", 480, "c", "c")
def _(p): p.poly((p.w, 90), (p.w, 610), (0, 350))
@simple("\u25b2", 560, "c", "c")
def _(p): p.poly((0, 120), (p.w, 120), (p.m, 600))
@simple("\u25bc", 560, "c", "c")
def _(p): p.poly((0, 580), (p.w, 580), (p.m, 100))
@simple("\u2713", 620, "c", "c")
def _(p): p.line((p.h * .5, 330), (p.w * .36, 110), (p.w - p.h * .4, 620), h=p.h * 1.1)
@simple("\u2605", 700, "c", "c")
def _(p):
    pts = []
    for i in range(10):
        r = 370 if i % 2 == 0 else 158
        a = math.radians(90 + i * 36)
        pts.append((p.m + math.cos(a) * r, 330 + math.sin(a) * r))
    p.poly(*pts)

ACCENTS = {"é": ("e", "acute"), "è": ("e", "grave"), "á": ("a", "acute"), "à": ("a", "grave"), "í": ("i", "acute"), "ó": ("o", "acute"), "ú": ("u", "acute"),
           "ü": ("u", "uml"), "ö": ("o", "uml"), "ä": ("a", "uml"), "ñ": ("n", "tilde"), "É": ("E", "acute"), "Ö": ("O", "uml"), "Ü": ("U", "uml"), "Ä": ("A", "uml"), "ç": ("c", "ced")}


def accent(kind, cx, top, h):
    if kind == "acute": return Polygon([(cx - 60, top + 60), (cx + 40, top + 60), (cx + 130, top + 210), (cx + 10, top + 210)])
    if kind == "grave": return Polygon([(cx + 60, top + 60), (cx - 40, top + 60), (cx - 130, top + 210), (cx - 10, top + 210)])
    if kind == "uml":
        s = h * 1.05
        return unary_union([box(cx - 120 - s, top + 80, cx - 120 + s, top + 80 + 2 * s), box(cx + 120 - s, top + 80, cx + 120 + s, top + 80 + 2 * s)])
    if kind == "tilde": return LineString(_round([(cx - 140, top + 90), (cx - 110, top + 170), (cx, top + 170), (cx, top + 100), (cx + 110, top + 100), (cx + 140, top + 180)], 60)).buffer(h * .7, cap_style=2)
    return Polygon([(cx - 20, 5), (cx + 50, 5), (cx + 60, -150), (cx - 60, -150)])


SB = {"s": 74, "o": 50, "c": 42, "d": 16, "z": 0}


def build(name, style, half, widen, facet=0.0, jitter=0.0, sb_scale=1.0, soft=1.0, track=0, seed=7):
    rng = random.Random(seed)
    shapes = {}
    adv = {}
    for ch, (w, f, lb, rb, clip) in G.items():
        width = (2 * half if w == 0 else w * widen)
        if w == 0 and ch in ".,:;!": width = 2.32 * half
        p = Pen(width, half, soft)
        f(p)
        g = p.shape(clip)
        ls, rs = SB[lb] * sb_scale + track, SB[rb] * sb_scale + track
        if ch in "0123456789":
            ls = rs = 42 * sb_scale + track
        shapes[ch] = stranslate(g, ls, 0)
        adv[ch] = width + ls + rs
    for ch, (base, kind) in ACCENTS.items():
        g = shapes[base]
        if base == "i":
            g = g.intersection(box(-500, -500, 3000, XH + 5))
        top = CAP if base.isupper() else XH
        cx = (g.bounds[0] + g.bounds[2]) / 2
        shapes[ch] = unary_union([g, accent(kind, cx, top - (0 if base.isupper() else 6), half)])
        adv[ch] = adv[base]
    if facet > 0:
        for ch in shapes:
            shapes[ch] = _scissor(shapes[ch], facet, jitter, rng)
    names = {ch: "uni%04X" % ord(ch) for ch in shapes}
    order = [".notdef", "space"] + [names[c] for c in shapes]
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(order)
    cmap = {ord(c): n for c, n in names.items()}
    cmap[32] = "space"; cmap[0xA0] = "space"
    fb.setupCharacterMap(cmap)
    glyphs, metrics = {}, {}
    pen = TTGlyphPen(None)
    for ring in (box(60, 0, 440, 700), ):
        _draw(pen, ring.difference(box(120, 60, 380, 640)))
    glyphs[".notdef"] = pen.glyph(); metrics[".notdef"] = (500, 60)
    glyphs["space"] = TTGlyphPen(None).glyph(); metrics["space"] = (round(250 * widen + track), 0)
    for ch, g in shapes.items():
        pen = TTGlyphPen(None)
        _draw(pen, g)
        gl = pen.glyph()
        glyphs[names[ch]] = gl
        metrics[names[ch]] = (round(adv[ch]), round(g.bounds[0]))
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=930, descent=-250)
    fb.setupOS2(sTypoAscender=930, sTypoDescender=-250, sTypoLineGap=0, usWinAscent=960, usWinDescent=270, sxHeight=XH, sCapHeight=CAP, usWeightClass=700 if style == "Bold" else 400, fsType=0)
    fb.setupNameTable({"familyName": name, "styleName": style, "uniqueFontIdentifier": "SystemFrontier:%s-%s" % (name, style), "fullName": "%s %s" % (name, style),
                       "psName": "%s-%s" % (name.replace(" ", ""), style), "version": "Version 1.0", "copyright": "Drawn for System Frontier Reimagined"})
    fb.setupPost()
    fea = kerning(shapes, adv, names, sb_scale)
    if fea:
        addOpenTypeFeaturesFromString(fb.font, fea)
    os.makedirs(OUT, exist_ok=True)
    fn = os.path.join(OUT, "%s%s.ttf" % (name.lower().replace(" ", "_"), "" if style == "Regular" else "_" + style.lower()))
    fb.save(fn)
    print(fn, os.path.getsize(fn) // 1024, "KB", len(shapes), "glyphs")


def _scissor(g, tol, jit, rng):
    polys = list(g.geoms) if isinstance(g, MultiPolygon) else [g]
    out = []
    for p in polys:
        q = p.simplify(tol)
        def ring(r, k):
            pts = list(r.coords)[:-1]
            return [(x + rng.uniform(-jit, jit) * k, y + rng.uniform(-jit, jit) * k) for x, y in pts]
        n = Polygon(ring(q.exterior, 1), [ring(i, 0.7) for i in q.interiors if Polygon(i).area > 300])
        out.append(n if n.is_valid else q)
    return unary_union(out)


def _draw(pen, g):
    polys = list(g.geoms) if hasattr(g, "geoms") else [g]
    for p in polys:
        if p.is_empty or p.geom_type != "Polygon" or p.area < 40:
            continue
        p = p.simplify(0.8)
        ext = list(p.exterior.coords)[:-1]
        if p.exterior.is_ccw: ext.reverse()
        _contour(pen, ext)
        for i in p.interiors:
            pts = list(i.coords)[:-1]
            if not i.is_ccw: pts.reverse()
            _contour(pen, pts)


def _contour(pen, pts):
    q = []
    for x, y in pts:
        v = (round(x), round(y))
        if not q or q[-1] != v: q.append(v)
    if len(q) > 1 and q[0] == q[-1]: q.pop()
    if len(q) < 3: return
    pen.moveTo(q[0])
    for v in q[1:]: pen.lineTo(v)
    pen.closePath()


def kerning(shapes, adv, names, k):
    """Optical kerning: even out the white between letters, measured on scan lines."""
    letters = [c for c in shapes if c.isalpha() and ord(c) < 128] + list(".,-'/")
    lines = [40 + i * 47 for i in range(15)]
    prof = {}
    for c in letters:
        g = shapes[c]
        l, r = [], []
        for y in lines:
            s = g.intersection(LineString([(-900, y), (2600, y)]))
            if s.is_empty: l.append(None); r.append(None)
            else:
                b = s.bounds; l.append(b[0]); r.append(adv[c] - b[2])
        prof[c] = (l, r)
    out = []
    for a in letters:
        for b in letters:
            tall = a.isupper() or b.isupper() or a in "bdfhklt" or b in "bdfhklt"
            gaps = []
            for i, y in enumerate(lines):
                if y > (CAP if tall else XH): continue
                ra, lb = prof[a][1][i], prof[b][0][i]
                gaps.append(min(170, ra if ra is not None else 170) + min(170, lb if lb is not None else 170))
            mean = sum(gaps) / len(gaps)
            low = min(gaps)
            want = 172 * k
            kern = max(-95, min(0, (want - mean) * 0.62))
            if low + kern < 62 * k: kern = min(0, 62 * k - low)
            if kern < -12: out.append("  pos %s %s %d;" % (names[a], names[b], round(kern)))
    return "feature kern {\n%s\n} kern;" % "\n".join(out) if out else ""


if __name__ == "__main__":
    build("Desk", "Regular", 47, 0.91)
    build("Desk", "Bold", 71, 0.99, sb_scale=0.82)
    build("Scissor", "Regular", 98, 1.24, facet=13, jitter=5, sb_scale=0.62)
