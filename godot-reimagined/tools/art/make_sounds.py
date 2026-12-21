#!/usr/bin/env python3
"""Synthesises every sound effect. Nothing is sampled: paper is grains of filtered noise, metal and
glass are decaying partials, engines are shaped noise.   python3 tools/art/make_sounds.py [name...]
"""
import os, sys
import wave as wavfile
import numpy as np
from scipy.signal import butter, sosfilt, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "sound")
S = {}


def sfx(f): S[f.__name__] = f; return f
def T(d): return np.arange(int(SR * d)) / SR
def env(t, a, d, p=1.0): return np.clip(t / max(a, 1e-4), 0, 1) * np.exp(-np.maximum(t - a, 0) / d) ** p
def noise(n, r): return r.uniform(-1, 1, n)
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [max(20, lo), min(hi, SR * .49)], "band", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, min(f, SR * .49), "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def tone(t, f, ph=0.0): return np.sin(2 * np.pi * (np.cumsum(np.broadcast_to(f, t.shape)) / SR) + ph)
def sweep(t, f0, f1, k=1.0): return f0 * (f1 / f0) ** (np.clip(t / t[-1], 0, 1) ** k)
def pad(x, n): return np.pad(x, (0, max(0, n - len(x))))[:n]
def mix(*xs):
    n = max(len(x) for x in xs); return sum(pad(x, n) for x in xs)
def at(x, s): return np.concatenate([np.zeros(int(SR * s)), x])
def soft(x, k=1.5): return np.tanh(x * k) / np.tanh(k)


def paper(r, d, rate=420, lo=900, hi=9000, shape=None, grain=.0035):
    """Rustle: a random train of tiny crackles, coloured like stiff card."""
    n = int(SR * d); x = np.zeros(n)
    t = 0.0
    while t < d:
        k = shape(t / d) if shape else 1 - t / d
        t += r.exponential(1.0 / max(1.0, rate * (.25 + k)))
        i = int(t * SR); m = int(SR * grain * r.uniform(.4, 2.2))
        if i + m >= n: break
        x[i:i + m] += noise(m, r) * np.exp(-np.arange(m) / (m * .28)) * r.uniform(.2, 1) * k
    return bp(x, lo, hi) * 2.2


def bell(f, d, parts=((1, 1, 1), (2.76, .5, .5), (5.4, .22, .28), (8.9, .1, .16)), a=.001):
    t = T(d * 3.2); y = np.zeros_like(t)
    for m, amp, dec in parts:
        if f * m < SR * .45: y += np.sin(2 * np.pi * f * m * t) * amp * np.exp(-t / (d * dec))
    return y * np.clip(t / a, 0, 1)


def thump(f0, f1, d, a=.002): t = T(d * 4); return tone(t, f1 + (f0 - f1) * np.exp(-t / (d * .28))) * env(t, a, d)
def click(r, f=3200, d=.004): t = T(.03); return bp(noise(len(t), r), f * .6, f * 1.7) * np.exp(-t / d) * 1.6
def whoosh(r, d, f0, f1, q=.5, k=1.0):
    n = int(SR * d); t = np.arange(n) / SR; x = noise(n, r); out = np.zeros(n); step = 512
    zi = None
    for i in range(0, n, step):
        f = f0 * (f1 / f0) ** ((i / n) ** k)
        sos = butter(1, [max(30, f * (1 - q)), min(SR * .48, f * (1 + q))], "band", fs=SR, output="sos")
        if zi is None: zi = np.zeros((sos.shape[0], 2))
        out[i:i + step], zi = sosfilt(sos, x[i:i + step], zi=zi)
    return out * np.sin(np.pi * np.clip(t / d, 0, 1) ** .7) * 2.4


# ---- interface
@sfx
def ui_click(r): return mix(click(r, 2600, .003) * .8, at(click(r, 1500, .004) * .5, .022), thump(420, 210, .012) * .35)
@sfx
def ui_move(r): return click(r, 3600, .0022) * .55
@sfx
def ui_open(r): return mix(paper(r, .16, 700, 1500, 9000, lambda k: np.sin(np.pi * k)) * .7, at(click(r, 2200, .004) * .8, .11), at(bell(880, .06) * .12, .11))
@sfx
def ui_close(r): return mix(paper(r, .12, 700, 1200, 7000) * .7, at(thump(300, 140, .02) * .5, .05))
@sfx
def ui_deny(r): return mix(thump(210, 150, .05) * .9, at(thump(170, 110, .07) * .9, .10), click(r, 900, .01) * .5)
@sfx
def ui_buy(r): return mix(click(r, 1800, .005), at(bell(1175, .10) * .4, .05), at(bell(1568, .16) * .4, .11), paper(r, .1, 500) * .4)
@sfx
def boot(r):
    notes = [(0, 294), (.16, 440), (.32, 554), (.52, 740), (.74, 988), (1.02, 880)]
    y = np.zeros(int(SR * 3.4))
    for s, f in notes: y = mix(y, at(bell(f, .55) * .34, s))
    t = T(3.4); p = sum(tone(t, f * d) for f in (147, 220, 277, 370) for d in (.998, 1.003)) * .035
    return mix(y, p * np.clip(t / .5, 0, 1) * np.clip((3.4 - t) / 1.8, 0, 1), at(paper(r, .4, 500, 1200, 8000, lambda k: np.sin(np.pi * k)) * .4, .0))
@sfx
def shutdown(r):
    y = np.zeros(int(SR * 2.2))
    for s, f in [(0, 740), (.18, 554), (.36, 440), (.58, 294)]: y = mix(y, at(bell(f, .5) * .34, s))
    return y

# ---- guns
@sfx
def staple(r): return mix(click(r, 2500, .0045) * 1.0, thump(520, 170, .016) * .8, at(whoosh(r, .09, 4200, 1500, .4) * .55, .006), at(click(r, 4200, .002) * .35, .035))
@sfx
def punch(r): return mix(click(r, 3300, .003) * .9, thump(700, 260, .010) * .6, at(whoosh(r, .05, 5200, 2600, .4) * .4, .004))
@sfx
def heavy(r): return mix(thump(230, 62, .055) * 1.2, click(r, 1200, .012) * .9, at(bell(310, .05, ((1, 1, 1), (1.83, .6, .7), (3.1, .4, .4))) * .3, .008), whoosh(r, .16, 1800, 500, .5) * .5)
@sfx
def dart(r): return mix(click(r, 1700, .006) * .7, whoosh(r, .42, 700, 3600, .45, .6) * .9, paper(r, .2, 500, 1500, 8000) * .4, thump(260, 120, .03) * .5)
@sfx
def pulse(r):
    t = T(.7); z = tone(t, sweep(t, 1900, 90, .5)) * np.sign(tone(t, 47)) * env(t, .002, .16)
    return mix(z * .35, paper(r, .55, 1600, 2500, 12000, lambda k: (1 - k) ** 2) * .9, thump(180, 40, .13) * 1.1)
@sfx
def foe_shot(r): return mix(click(r, 1500, .005) * .6, thump(330, 140, .020) * .7, at(whoosh(r, .08, 2300, 900, .4) * .4, .004))
@sfx
def foe_heavy(r): return mix(thump(190, 80, .05) * .9, whoosh(r, .16, 1200, 420, .5) * .5, click(r, 900, .01) * .5)
@sfx
def glob(r):
    t = T(.22); return mix(tone(t, 190 + 240 * np.exp(-t / .03) + 60 * np.sin(t * 70)) * env(t, .004, .06) * .8, lp(noise(len(t), r), 900) * env(t, .002, .04) * .8)
@sfx
def feather(r): return mix(whoosh(r, .26, 5200, 1900, .5) * .7, paper(r, .24, 900, 2500, 11000, lambda k: np.sin(np.pi * k)) * .7)
@sfx
def dry(r): return mix(click(r, 1900, .003) * .8, at(click(r, 1300, .003) * .5, .05))
@sfx
def jam(r):
    t = T(.62); h = hp(noise(len(t), r), 3200) * env(t, .01, .18) * .5
    return mix(thump(160, 90, .05) * .9, click(r, 800, .01), h, at(click(r, 1100, .006) * .7, .09))
@sfx
def cool(r): return mix(click(r, 2400, .003) * .7, at(bell(1320, .05) * .25, .03))
@sfx
def charge(r):
    t = T(1.35); f = sweep(t, 160, 1250, 1.4)
    return (tone(t, f) * .4 + tone(t, f * 1.503) * .2 + tone(t, f * 2.01) * .12) * (t / t[-1]) ** 1.3 * (1 + .3 * np.sin(2 * np.pi * (8 + 22 * t) * t)) * np.clip((1.35 - t) / .02, 0, 1)
@sfx
def beam(r):
    t = T(1.9); f = 98 + 3 * np.sin(2 * np.pi * 5.2 * t)
    z = sum(tone(t, f * k * d) / k for k in range(1, 9) for d in (.996, 1.004)) * .16
    return (z + bp(noise(len(t), r), 1800, 6500) * .16) * np.clip(t / .02, 0, 1) * np.clip((1.9 - t) / .18, 0, 1)

# ---- impacts
@sfx
def hit(r): return mix(paper(r, .07, 1500, 1400, 9000, lambda k: (1 - k) ** 2) * 1.0, thump(360, 150, .014) * .7, click(r, 2000, .004) * .5)
@sfx
def hit_rock(r): return mix(thump(260, 120, .02) * .8, paper(r, .09, 900, 500, 4200, lambda k: (1 - k) ** 2) * 1.1)
@sfx
def shield(r): return mix(bell(1480, .10, ((1, 1, 1), (1.51, .7, .8), (2.4, .4, .5), (4.1, .2, .3))) * .42, whoosh(r, .12, 3500, 6500, .4) * .25)
@sfx
def shield_down(r):
    y = np.zeros(int(SR * .7))
    for i in range(9): y = mix(y, at(bell(r.uniform(900, 3600), .05 + .06 * r.random()) * .22, r.uniform(0, .16)))
    return mix(y, thump(300, 70, .08) * .8, paper(r, .3, 900, 2500, 12000) * .6)
@sfx
def hurt(r): return mix(thump(170, 58, .07) * 1.2, paper(r, .24, 1500, 700, 6500, lambda k: (1 - k) ** 2) * 1.3, click(r, 700, .012) * .7)
@sfx
def bump(r): return mix(thump(210, 90, .04) * 1.0, paper(r, .14, 900, 500, 4500) * .9)
def _boom(r, size):
    d = .45 + .5 * size
    crum = paper(r, d, 1500 - 350 * size, 450, 6500 - 1200 * size, lambda k: (1 - k) ** 1.7, .005) * 1.35
    t = T(d); puff = lp(noise(len(t), r), 900 - 250 * size) * env(t, .004, .10 + .13 * size) * 1.5
    return soft(mix(thump(150 - 40 * size, 42 - 8 * size, .10 + .11 * size) * 1.4, crum, puff, click(r, 1400, .008) * .8), 1.4)
@sfx
def boom_s(r): return _boom(r, .15)
@sfx
def boom_m(r): return _boom(r, .55)
@sfx
def boom_l(r): return mix(_boom(r, 1.2), at(_boom(r, .5) * .6, .16), at(_boom(r, .3) * .5, .30), at(paper(r, 1.0, 380, 1500, 9000, lambda k: (1 - k)) * .5, .3))
@sfx
def burst(r): return mix(_boom(r, .3) * .9, at(paper(r, .5, 520, 2500, 11000, lambda k: (1 - k)) * .6, .05))
@sfx
def crack(r): return mix(_boom(r, .25) * .8, thump(320, 90, .03) * .6, at(click(r, 1200, .01), .02))
@sfx
def scratch(r): return paper(r, .12, 1300, 2200, 9500, lambda k: 1) * .8
@sfx
def shred(r):
    t = T(.7); m = .5 + .5 * np.sign(np.sin(2 * np.pi * 46 * t))
    return mix(bp(noise(len(t), r), 900, 7000) * m * env(t, .01, .3) * .7, paper(r, .7, 900) * .7, tone(t, 92) * env(t, .02, .3) * .3)
@sfx
def ink(r):
    t = T(.4); return mix(lp(noise(len(t), r), 700) * env(t, .01, .09) * 1.6, tone(t, 95 + 160 * np.exp(-t / .05) + 26 * np.sin(t * 60)) * env(t, .004, .10) * .8, at(glob(r) * .5, .09))
@sfx
def clean(r): return mix(whoosh(r, .22, 1500, 6200, .4) * .5, at(bell(1760, .12) * .3, .10), at(bell(2349, .16) * .3, .17), paper(r, .12, 600) * .4)

# ---- finding things
@sfx
def star(r): return mix(bell(1976, .085) * .34, at(bell(2637, .11) * .30, .045))
@sfx
def file(r): return mix(paper(r, .16, 900, 1600, 9000, lambda k: np.sin(np.pi * k)) * .9, at(bell(784, .16) * .32, .05), at(bell(1175, .20) * .32, .13), at(click(r, 1500, .005) * .6, .15))
@sfx
def fuel(r):
    y = np.zeros(int(SR * .5)); t = T(.09)
    for i in range(4): y = mix(y, at(tone(t, (300 + i * 70) + 260 * t / .09) * env(t, .008, .03) * .6, i * .07))
    return mix(y, at(bell(988, .10) * .22, .27))
@sfx
def tape(r): t = T(.42); return mix(bp(noise(len(t), r), 1700, 7500) * (.4 + .6 * r.random(len(t)) ** 3) * np.clip(t / .3, 0, 1) * np.clip((.42 - t) / .03, 0, 1) * 1.1, at(click(r, 1300, .008) * 1.1, .40), at(bell(880, .12) * .25, .40))
@sfx
def darts(r): return mix(*[at(mix(click(r, 1900, .004), thump(400, 200, .012) * .5), i * .07) for i in range(3)], at(bell(1175, .10) * .2, .2))
@sfx
def salvage(r): return mix(bell(622, .09, ((1, 1, 1), (2.1, .7, .6), (3.7, .5, .4), (5.9, .3, .3))) * .4, at(bell(932, .16) * .34, .07), click(r, 2600, .004) * .5)
@sfx
def disk(r):
    y = np.zeros(int(SR * 2.0))
    for i, f in enumerate((587, 740, 880, 1175, 1480, 1760)): y = mix(y, at(bell(f, .42) * .30, i * .085))
    t = T(1.8); p = sum(tone(t, f) for f in (294, 370, 440, 587)) * .06 * np.clip(t / .1, 0, 1) * np.exp(-t / .6)
    return mix(y, at(p, .45), paper(r, .3, 700) * .5)
@sfx
def cache(r): return mix(tape(r) * .7, at(salvage(r), .36))
@sfx
def hook(r): t = T(.3); return mix(tone(t, sweep(t, 420, 1650, .6)) * env(t, .01, .12) * .22, whoosh(r, .24, 900, 4200, .4) * .5, at(click(r, 1500, .006), .24), at(bell(1175, .16) * .25, .24))
@sfx
def stitch(r): return mix(click(r, 2300, .004) * .8, at(whoosh(r, .06, 1400, 3000, .4) * .4, .01), at(click(r, 1500, .004) * .6, .07))
@sfx
def mended(r): return mix(at(tape(r) * .5, 0), at(bell(784, .2) * .3, .30), at(bell(988, .2) * .3, .38), at(bell(1319, .32) * .3, .46))
@sfx
def ping(r): t = T(1.1); return (tone(t, 1245) + .3 * tone(t, 2490)) * env(t, .004, .24) * .45
@sfx
def scan(r): t = T(.5); return tone(t, 700 + 420 * np.sin(2 * np.pi * 6 * t) ** 2) * np.sin(np.pi * t / .5) * .22 + paper(r, .5, 300, 3000, 10000, lambda k: .6) * .3
@sfx
def link(r): return mix(thump(300, 180, .03) * .8, click(r, 1600, .006), at(bell(880, .22) * .4, .02), at(bell(1320, .24) * .25, .05))
@sfx
def ring(r): return mix(bell(1047, .22) * .36, at(bell(1568, .26) * .32, .06), whoosh(r, .3, 900, 5200, .4) * .4)
@sfx
def count(r): return mix(bell(587, .10) * .5, click(r, 1600, .005) * .6)
@sfx
def go(r): return mix(bell(1175, .30) * .4, bell(1480, .30) * .3, bell(880, .30) * .3, click(r, 1600, .006) * .7)

# ---- space folding
@sfx
def fold(r): return mix(whoosh(r, .34, 420, 5200, .5, .7) * 1.0, paper(r, .20, 1600, 1200, 8500, lambda k: np.sin(np.pi * k)) * .9, at(mix(click(r, 1500, .008), thump(240, 90, .035) * .8), .02))
@sfx
def fold_ready(r): return mix(click(r, 2700, .003) * .4, at(bell(1568, .05) * .18, .01))
@sfx
def arrive(r): return mix(at(paper(r, .34, 1200, 900, 7500, lambda k: k ** 1.5) * 1.0, 0), at(mix(thump(260, 120, .05), click(r, 1500, .008), whoosh(r, .2, 3200, 900, .5) * .5), .31))
@sfx
def depart(r): return mix(paper(r, .30, 1200, 900, 7500, lambda k: 1 - k) * .9, whoosh(r, .42, 700, 5600, .5, .6) * .8, at(click(r, 2400, .004) * .8, .38))
@sfx
def gate_open(r):
    y = np.zeros(int(SR * 2.6))
    for i in range(6): y = mix(y, at(mix(paper(r, .12, 900, 1000, 7000) * .8, click(r, 1300, .008) * .8, thump(260 - i * 14, 110, .03) * .6), i * .11))
    for i, f in enumerate((294, 440, 587, 740, 880)): y = mix(y, at(bell(f, .8) * .22, .62 + i * .04))
    return y
@sfx
def gate_enter(r): return mix(whoosh(r, 1.3, 240, 6500, .55, .8) * 1.1, paper(r, 1.1, 900, 900, 8500, lambda k: k) * .9, at(mix(thump(160, 45, .16), click(r, 1300, .01)), 1.12))
@sfx
def hole(r):
    t = T(2.4); return mix(tone(t, sweep(t, 190, 36, .7)) * env(t, .05, .9) * .8, whoosh(r, 2.0, 2600, 120, .6) * .9, paper(r, 1.2, 900, 700, 6500) * .9)

# ---- people and law
def _chirp(r, base, steps, w=.055):
    y = np.zeros(int(SR * .5)); t = T(w)
    for i, s in enumerate(steps): y = mix(y, at((tone(t, base * 2 ** (s / 12)) * .8 + tone(t, base * 2 ** (s / 12) * 2.01) * .25) * np.sin(np.pi * t / w) ** .6 * .45, i * (w + .012)))
    return y
@sfx
def say_soft(r): return _chirp(r, 620, (0, 4, 2, 7))
@sfx
def say_rough(r): return soft(_chirp(r, 260, (0, -3, 2, -5), .07) * 1.6, 3) * .6
@sfx
def say_odd(r): return _chirp(r, 900, (0, 11, 1, 8, 3), .035)
@sfx
def say_law(r): return soft(_chirp(r, 440, (0, 0, -5), .09) * 1.4, 2) * .6
@sfx
def alert(r): return mix(bell(740, .12) * .5, at(bell(740, .12) * .5, .16), at(bell(988, .16) * .4, .32))
@sfx
def crime(r): return mix(thump(210, 95, .06) * 1.2, click(r, 900, .012), at(mix(thump(200, 90, .07) * 1.2, click(r, 900, .012)), .26))
@sfx
def low(r): return mix(bell(494, .10) * .45, at(bell(392, .14) * .45, .13))
@sfx
def note(r): return mix(click(r, 2300, .003) * .5, at(bell(1047, .10) * .25, .01))
@sfx
def horn(r):
    t = T(1.4); f = 147 * (1 + .004 * np.sin(2 * np.pi * 5 * t)); b = np.clip(t / .18, 0, 1)
    z = sum(tone(t, f * m * k) / k ** (1.9 - .7 * b[len(b) // 3]) for m in (1, 1.498) for k in range(1, 9)) * .22
    return soft(z * np.clip(t / .05, 0, 1) * np.clip((1.4 - t) / .5, 0, 1), 1.6)
@sfx
def roar(r):
    t = T(1.8); f = 62 + 30 * np.sin(np.pi * t / 1.8) + 7 * np.sin(2 * np.pi * 13 * t)
    z = sum(tone(t, f * k) / k for k in range(1, 14)) * .4
    return soft(lp(z + lp(noise(len(t), r), 1500) * .8, 1500) * np.sin(np.pi * np.clip(t / 1.8, 0, 1) ** .6) * 1.6, 2)
@sfx
def lunge(r): t = T(.3); return mix(tone(t, sweep(t, 220, 640)) * env(t, .02, .12) * .4, glob(r) * .6)
@sfx
def cry(r):
    t = T(1.0); f = 1250 * (1 + .25 * np.sin(np.pi * t) - .22 * t) * (1 + .02 * np.sin(2 * np.pi * 24 * t))
    return mix((tone(t, f) * .5 + tone(t, f * 2.005) * .28 + tone(t, f * 3.01) * .14) * np.sin(np.pi * np.clip(t, 0, 1)) ** .7 * .6, paper(r, .7, 700, 2500, 11000, lambda k: np.sin(np.pi * k)) * .4)
@sfx
def suck(r): return mix(whoosh(r, 2.6, 260, 900, .5) * 1.0, shred(r) * .3, tone(T(2.6), 74) * .25 * np.sin(np.pi * T(2.6) / 2.6))

# ---- loops (seamless)
def _loop(x, d):
    n = int(SR * d); f = int(SR * .25); y = x[:n].copy(); k = np.linspace(0, 1, f)
    y[:f] = y[:f] * np.sqrt(k) + x[n:n + f] * np.sqrt(1 - k); return y
@sfx
def engine_loop(r):
    n = int(SR * 2.3); t = np.arange(n) / SR; x = noise(n, r)
    z = lp(x, 520) * 1.7 + bp(x, 900, 2600) * .30 * (1 + .5 * np.sin(2 * np.pi * 31 * t)) + tone(t, 55.5) * .30 + tone(t, 111) * .14
    return _loop(z, 2.0) * .8
@sfx
def alarm_loop(r):
    y = np.zeros(int(SR * 1.2)); y = mix(y, bell(622, .10) * .4, at(bell(523, .10) * .4, .3)); return pad(y, int(SR * 1.2))

# ---- jingles
def _tune(notes, d=.45, g=.32, total=3.2):
    y = np.zeros(int(SR * total))
    for s, f, *l in notes: y = mix(y, at(bell(f, l[0] if l else d) * g, s))
    return y
@sfx
def win(r):
    y = _tune([(0, 587), (.13, 740), (.26, 880), (.42, 1175, .7), (.42, 740, .7), (.70, 988), (.84, 1175), (.98, 1480, .9), (.98, 880, .9), (.98, 587, .9)])
    t = T(3.0); p = sum(tone(t, f * k) for f in (147, 220, 294, 370) for k in (.998, 1.002)) * .03 * np.clip(t / .4, 0, 1) * np.exp(-np.maximum(t - 1.2, 0) / .7)
    return mix(y, at(p, .1), at(paper(r, .5, 500, 2000, 10000) * .5, .95))
@sfx
def lose(r): return mix(_tune([(0, 440), (.22, 392), (.44, 349), (.72, 294, .8), (.72, 175, .8)], .5), paper(r, .9, 700, 500, 5500, lambda k: 1 - k) * .8, thump(130, 45, .2) * .9)
@sfx
def wave(r): return mix(horn(r) * .8, at(thump(110, 48, .16), .0), at(thump(110, 48, .16), .3))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    want = sys.argv[1:] or list(S)
    total = 0
    for i, n in enumerate(want):
        x = S[n](np.random.default_rng(sum(map(ord, n))))
        if not n.endswith("_loop"):
            nz = np.nonzero(np.abs(x) > .0012 * np.max(np.abs(x)))[0]
            x = x[:min(len(x), nz[-1] + 400)]
            x[-300:] *= np.linspace(1, 0, 300)
        x = hp(x, 28, 1) if not n.endswith("_loop") else x
        peak = np.max(np.abs(x)); rms = np.sqrt(np.mean(x[:max(1, int(SR * .25))] ** 2))
        g = min(.92 / peak, .20 / max(rms, 1e-6))
        d = (np.clip(x * g, -1, 1) * 32767).astype("<i2")
        with wavfile.open(os.path.join(OUT, n + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())
        total += len(d) * 2
    print(len(want), "sounds", total // 1024, "KB")
