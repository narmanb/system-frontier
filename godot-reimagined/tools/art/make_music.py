#!/usr/bin/env python3
"""Composes and renders the original score: a punched-paper music box, plucked card, soft pads, a
small brass choir and drums made of folded board. Everything is synthesised here, note by note.
In-flight pieces come as two synchronised layers (calm + combat).   python3 tools/art/make_music.py [name...]
"""
import os, subprocess, sys, wave as wavfile
from functools import lru_cache
import numpy as np
from scipy.signal import butter, sosfilt, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "music")
NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def m(n):
    if isinstance(n, (int, float)): return n
    return NAMES[n[:-1]] + 12 * (int(n[-1]) + 1)
def hz(n): return 440.0 * 2 ** ((m(n) - 69) / 12)
def lp(x, f, o=2): return sosfilt(butter(o, min(f, SR * .48), "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def bp(x, a, b, o=2): return sosfilt(butter(o, [a, min(b, SR * .48)], "band", fs=SR, output="sos"), x)
RNG = np.random.default_rng(5)


# ------------------------------------------------------------- instruments (mono in, stereo by pan)
@lru_cache(None)
def box(n, d=1.0):
    f = hz(n); L = 2.6 if f < 700 else 1.9; t = np.arange(int(SR * L)) / SR; y = np.zeros_like(t)
    for r, a, q in ((1, 1, .62), (2.0, .16, .4), (3.98, .28, .16), (6.9, .12, .07), (10.3, .05, .03)):
        if f * r < 17000: y += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (q * (600 / max(300, f)) ** .35))
    k = np.exp(-t / .004) * RNG.uniform(-1, 1, len(t)) * .10
    return (y + bp(k, 2500, 9000)) * np.clip(t / .0012, 0, 1) * .34


@lru_cache(None)
def pluck(n, d=1.0, bright=.5):
    f = hz(n); N = int(SR * 2.2); p = SR / f; k = int(p); fr = p - k
    x = np.zeros(N); b = RNG.uniform(-1, 1, k + 1); b = lp(b, 1200 + 5200 * bright, 1); x[:k + 1] = b
    g = .9965 if f < 200 else .994
    a = np.zeros(k + 3); a[0] = 1; w = .5
    a[k] -= g * (1 - fr) * w; a[k + 1] -= g * ((1 - fr) * (1 - w) + fr * w); a[k + 2] -= g * fr * (1 - w)
    y = lfilter([1], a, x); t = np.arange(N) / SR
    y = y / (np.max(np.abs(y)) + 1e-9)
    return hp(y * np.exp(-t / 1.1), 40, 1) * .42


@lru_cache(None)
def marimba(n, d=1.0):
    f = hz(n); t = np.arange(int(SR * 1.1)) / SR
    y = np.sin(2 * np.pi * f * t) * np.exp(-t / .22) + .34 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t / .055) + .10 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t / .02)
    return y * np.clip(t / .0015, 0, 1) * .42


@lru_cache(None)
def bass(n, d=.5, grit=.3):
    f = hz(n); t = np.arange(int(SR * (d + .18))) / SR
    y = np.sin(2 * np.pi * f * t) + .45 * np.sin(4 * np.pi * f * t) * np.exp(-t / .25) + grit * sum(np.sin(2 * np.pi * f * k * t) / k for k in (3, 4, 5, 6)) * np.exp(-t / .12)
    e = np.clip(t / .005, 0, 1) * np.where(t < d, .55 + .45 * np.exp(-t / .22), (.55 + .45 * np.exp(-d / .22)) * np.exp(-(t - d) / .05))
    return np.tanh(y * 1.1) * e * .42


@lru_cache(None)
def pad(n, d=4.0, bright=1500, att=.9, rel=1.3):
    f = hz(n); t = np.arange(int(SR * (d + rel))) / SR; y = np.zeros_like(t)
    for det in (-.0045, -.0016, .0021, .0052):
        ph = RNG.uniform(0, 2 * np.pi)
        for k in range(1, 9):
            if f * k > 9000: break
            y += np.sin(2 * np.pi * f * k * (1 + det) * t + ph * k) / k ** 1.45 * (1 / (1 + (f * k / bright) ** 2))
    e = np.clip(t / att, 0, 1) ** 1.2 * np.where(t < d, 1, np.exp(-(t - d) / (rel * .35)))
    return y * e * .07


@lru_cache(None)
def strings(n, d=.2, bright=3200):
    f = hz(n); t = np.arange(int(SR * (d + .16))) / SR; y = np.zeros_like(t)
    vib = 1 + .003 * np.sin(2 * np.pi * 5.3 * t) * np.clip(t / .3, 0, 1)
    for det in (-.004, .0, .0045):
        ph = np.cumsum(f * (1 + det) * vib) / SR + RNG.uniform(0, 1); y += 2 * (ph % 1) - 1
    y = lp(y, bright, 2) + bp(RNG.uniform(-1, 1, len(t)), 2500, 7000) * .12 * np.exp(-t / .02)
    e = np.clip(t / .012, 0, 1) * np.where(t < d, 1, np.exp(-(t - d) / .045))
    return hp(y, 120, 1) * e * .13


@lru_cache(None)
def brass(n, d=.6, bright=1.0):
    f = hz(n); t = np.arange(int(SR * (d + .22))) / SR; y = np.zeros_like(t)
    b = np.clip(t / .09, 0, 1) * (.65 + .35 * np.exp(-t / .5))
    vib = 1 + .0035 * np.sin(2 * np.pi * 5.0 * t) * np.clip((t - .25) / .3, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib * (1 - .02 * np.exp(-t / .02))) / SR
    for k in range(1, 15):
        if f * k > 11000: break
        y += np.sin(ph * k) / k ** 1.05 * np.exp(-k * .34 * (1.35 - b * bright))
    e = np.clip(t / .035, 0, 1) * np.where(t < d, 1, np.exp(-(t - d) / .07))
    return y * e * .20


@lru_cache(None)
def choir(n, d=2.0):
    f = hz(n); t = np.arange(int(SR * (d + .8))) / SR; y = np.zeros_like(t)
    for det in (-.006, -.002, .003, .007):
        v = 1 + .004 * np.sin(2 * np.pi * (4.7 + det * 60) * t + det * 900)
        ph = np.cumsum(f * (1 + det) * v) / SR + RNG.uniform(0, 1); y += 2 * (ph % 1) - 1
    y = bp(y, 480, 820) * 1.0 + bp(y, 980, 1300) * .55 + bp(y, 2500, 3100) * .20 + lp(y, 300) * .25
    e = np.clip(t / .25, 0, 1) * np.where(t < d, 1, np.exp(-(t - d) / .28))
    return y * e * .11


@lru_cache(None)
def flute(n, d=1.0):
    f = hz(n); t = np.arange(int(SR * (d + .25))) / SR
    v = 1 + .005 * np.sin(2 * np.pi * 4.8 * t) * np.clip((t - .2) / .4, 0, 1); ph = 2 * np.pi * np.cumsum(f * v) / SR
    y = np.sin(ph) + .22 * np.sin(2 * ph) + .07 * np.sin(3 * ph) + bp(RNG.uniform(-1, 1, len(t)), f * .9, f * 2.4) * .22
    return y * np.clip(t / .07, 0, 1) * np.where(t < d, 1, np.exp(-(t - d) / .08)) * .20


@lru_cache(None)
def drum(k, v=0):
    r = np.random.default_rng(100 + sum(map(ord, k)) + 7 * v)
    def T(d): return np.arange(int(SR * d)) / SR
    def nz(t): return r.uniform(-1, 1, len(t))
    if k == "kick": t = T(.42); return np.tanh((np.sin(2 * np.pi * np.cumsum(46 + 120 * np.exp(-t / .028)) / SR) * np.exp(-t / .13) + bp(nz(t), 1500, 5000) * np.exp(-t / .004) * .3) * 1.5) * .72
    if k == "snap": t = T(.26); return (bp(nz(t), 1100, 8500) * np.exp(-t / .055) * 1.1 + np.sin(2 * np.pi * 205 * t) * np.exp(-t / .045) * .5 + bp(nz(t), 2500, 9000) * np.exp(-((t - .012) % .013) / .003) * (t < .035) * .5) * .50
    if k == "hat": t = T(.07); return hp(nz(t), 6500) * np.exp(-t / .016) * .26
    if k == "open": t = T(.30); return hp(nz(t), 5800) * np.exp(-t / .09) * .22
    if k == "shake": t = T(.10); return bp(nz(t), 3800, 11000) * np.sin(np.pi * np.clip(t / .1, 0, 1)) ** 2 * .20
    if k == "brush": t = T(.22); return bp(nz(t), 1800, 7000) * np.sin(np.pi * np.clip(t / .22, 0, 1)) ** 1.5 * .16
    if k == "tom": t = T(.5); return np.tanh(np.sin(2 * np.pi * np.cumsum(82 + 70 * np.exp(-t / .04)) / SR) * np.exp(-t / .16) * 1.4) * .62
    if k == "tomh": t = T(.4); return np.tanh(np.sin(2 * np.pi * np.cumsum(132 + 90 * np.exp(-t / .035)) / SR) * np.exp(-t / .12) * 1.4) * .52
    if k == "boom": t = T(1.2); return np.tanh((np.sin(2 * np.pi * np.cumsum(38 + 60 * np.exp(-t / .06)) / SR) * np.exp(-t / .38) + lp(nz(t), 400) * np.exp(-t / .08)) * 1.5) * .8
    if k == "crash": t = T(1.8); return (hp(nz(t), 3500) * np.exp(-t / .42) + bp(nz(t), 1500, 4500) * np.exp(-t / .2) * .6) * .22
    if k == "tick": t = T(.05); return bp(nz(t), 2500, 6000) * np.exp(-t / .006) * .42
    raise KeyError(k)


# ------------------------------------------------------------- the tape loop
class Song:
    def __init__(self, bpm, beats):
        self.spb = 60.0 / bpm; self.beats = beats; self.n = int(round(SR * self.spb * beats))
        self.dry = np.zeros((2, self.n)); self.wet = np.zeros((2, self.n))

    def add(self, y, beat, g=1.0, pan=0.0, send=.25, hum=0.0):
        s = int(round((beat % self.beats) * self.spb * SR + (RNG.normal(0, hum) * SR if hum else 0))) % self.n
        a = (pan + 1) * np.pi / 4; lr = (np.cos(a) * 1.2, np.sin(a) * 1.2)
        idx = (s + np.arange(len(y))) % self.n
        for c in (0, 1):
            np.add.at(self.dry[c], idx, y * g * lr[c]) if len(y) > self.n else self._put(self.dry[c], s, y * g * lr[c])
            self._put(self.wet[c], s, y * g * lr[c] * send)

    def _put(self, buf, s, y):
        i = 0
        while i < len(y):
            k = min(len(y) - i, self.n - s); buf[s:s + k] += y[i:i + k]; i += k; s = 0

    def master(self, room=2.4, gain=1.0):
        t = np.arange(int(SR * min(room * 1.6, self.n / SR * .9))) / SR; out = []
        for c in (0, 1):
            r = np.random.default_rng(40 + c); ir = r.normal(0, 1, len(t)) * np.exp(-t / (room * .30)) * np.clip(t / .012, 0, 1)
            ir = lp(ir, 5200, 1); ir = hp(ir, 180, 1); ir /= np.sqrt(np.sum(ir ** 2))
            z = np.zeros(self.n); z[:len(ir)] = ir
            out.append(self.dry[c] + np.fft.irfft(np.fft.rfft(self.wet[c]) * np.fft.rfft(z), self.n) * .9)
        # small speakers first: trim the sub, lift the presence (filtered across the seam)
        x = np.array(out); x = hp(np.concatenate([x, x], axis=1), 42, 1); x = (x + .55 * hp(x, 1700, 1))[:, self.n:]
        return x * gain


def save(name, x, ref=None):
    """`ref` lets both layers of a pair share one gain so they add up without clipping."""
    k = ref if ref else .80 / np.max(np.abs(x))
    y = np.tanh(x * k * 1.05) / 1.05
    os.makedirs(OUT, exist_ok=True); tmp = os.path.join(OUT, name + ".tmp.wav")
    with wavfile.open(tmp, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(y.T, -1, 1) * 32767).astype("<i2").tobytes())
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", ogg], check=True); os.remove(tmp)
    print("%-16s %5.1f s  %4d KB  rms %.3f peak %.2f" % (name, x.shape[1] / SR, os.path.getsize(ogg) // 1024, np.sqrt(np.mean(y ** 2)), np.max(np.abs(y))))


def play(song, inst, notes, start=0.0, g=1.0, pan=0.0, send=.3, up=0, hum=.004, **kw):
    """notes: list of (name or None, length in beats[, velocity])."""
    b = start
    for it in notes:
        n, d = it[0], it[1]; v = it[2] if len(it) > 2 else 1.0
        if n is not None:
            for q in (n if isinstance(n, (tuple, list)) else (n,)):
                song.add(inst(m(q) + up, **{**({"d": round(d * song.spb * .92, 3)} if inst not in (box, pluck, marimba) else {}), **kw}), b, g * v, pan, send, hum)
        b += d
    return b


C = {  # voicings
    "Dmaj7": ("D3", "A3", "C#4", "F#4"), "Bm7": ("B2", "F#3", "A3", "D4"), "Gmaj7": ("G2", "D3", "F#3", "B3"), "A7s": ("A2", "E3", "G3", "D4"), "A7": ("A2", "E3", "G3", "C#4"),
    "F#m7": ("F#2", "C#3", "E3", "A3"), "D/F#": ("F#2", "D3", "A3", "D4"), "Em7": ("E2", "B2", "G3", "D4"), "Dadd9": ("D3", "A3", "E4", "F#4"),
    "Bm9": ("B2", "F#3", "C#4", "D4"), "A6": ("A2", "E3", "F#3", "C#4"), "Em9": ("E2", "B2", "F#3", "G3"), "A": ("A2", "E3", "A3", "C#4"), "D": ("D3", "A3", "D4", "F#4"), "G": ("G2", "D3", "G3", "B3"),
    "F#m": ("F#2", "C#3", "F#3", "A3"), "G/F#": ("F#2", "D3", "G3", "B3"), "E/F#": ("F#2", "E3", "G#3", "B3"), "D/F#m": ("F#2", "D3", "F#3", "A3"), "C#7": ("C#3", "F3", "G#3", "B3"), "Bm": ("B2", "F#3", "B3", "D4"), "E": ("E2", "B2", "E3", "G#3")}


def desktop():
    """Menu: a slow music-box waltz. Its opening six notes are the game's motif."""
    s = Song(88, 96)
    ch = ["Dmaj7", "Bm7", "Gmaj7", "A7s", "Dmaj7", "F#m7", "Gmaj7", "A7", "Bm7", "Gmaj7", "D/F#", "Em7", "Gmaj7", "A7s", "Dadd9", "Dadd9"]
    mel = [("A4", 1), ("D5", 1), ("F#5", 1), ("E5", 2), ("D5", 1), ("B4", 1), ("D5", 1), ("G5", 1), ("F#5", 2), ("E5", 1), ("A4", 1), ("D5", 1), ("F#5", 1), ("A5", 2), ("F#5", 1),
           ("G5", 1), ("F#5", .5), ("E5", .5), ("D5", 1), ("E5", 3), ("F#5", 1), ("B5", 1), ("A5", 1), ("G5", 2), ("D5", 1), ("F#5", 1), ("A5", 1), ("F#5", 1), ("E5", 2), ("B4", 1),
           ("D5", 1), ("E5", 1), ("F#5", 1), ("G5", 1.5), ("F#5", .5), ("E5", 1), ("D5", 3), (None, 3)]
    for rep in (0, 1):
        o = rep * 48
        for i, c in enumerate(ch):
            v = C[c]; b = o + i * 3
            s.add(bass(m(v[0]) - (12 if m(v[0]) > 45 else 0), d=1.5, grit=.05), b, .55, 0, .15)
            for k, n in enumerate(v): s.add(pad(m(n) + (12 if k > 0 else 0), d=2.0), b, .62, (-.5, .5, -.25, .25)[k], .5)
            for j, q in enumerate((1, 3, 2) if i % 2 == 0 else (2, 3, 1)): s.add(pluck(m(v[q]) + 12, bright=.35), b + 1 + j * (.5 if j else 0) + (0 if j < 2 else .5), .20 + .05 * (j == 0), -.35 + .3 * j, .5, .006)
            for j in (1, 2): s.add(drum("brush"), b + j, .26, .3, .3, .004)
        play(s, box, mel, o, 1.0 if rep == 0 else .85, .06, .55)
        if rep == 1:
            play(s, flute, [(None, 6), ("F#5", 3), ("C#5", 3), (None, 3), ("C#6", 3), ("B5", 3), ("A5", 3), ("D6", 3), ("B5", 3), ("A5", 3), ("G5", 3), ("B5", 3), ("C#6", 3), ("A5", 6)], o, .42, -.25, .6)
            for i in range(0, 48, 3): s.add(box(m(C[ch[i // 3]][3]) + 24), o + i + 1.5, .16, .55, .7, .006)
    save("desktop", s.master(3.0))


def _arps(s, ch, per, inst, pat, step, g, pan, send, up=12, every=1, **kw):
    for i, c in enumerate(ch):
        v = sorted(m(n) for n in C[c])
        k = 0; b = i * per
        while b < (i + 1) * per - 1e-6:
            p = pat[k % len(pat)]
            if p is not None: s.add(inst(v[p % 4] + 12 * (p // 4) + up, **kw), b, g * (1.0 if k % 4 == 0 else .74), pan * (1 if k % 2 else -1), send, .004)
            k += 1; b += step


def space():
    """Deep space: patient and wide; the combat layer doubles the pulse."""
    bpm, beats = 110, 128
    prog = ["Bm9", "Gmaj7", "D/F#", "A6", "Bm9", "Gmaj7", "Em9", "F#m7"]
    ch = [c for c in prog for _ in range(1)] * 2          # 2 bars each, 16 changes
    calm, hot = Song(bpm, beats), Song(bpm, beats)
    for i, c in enumerate(ch):
        v = C[c]; b = i * 8
        for k, n in enumerate(v): calm.add(pad(m(n) + (12 if k else 0), d=4.1, att=1.3), b, .85, (-.6, .6, -.3, .3)[k], .6)
        calm.add(bass(m(v[0]) - (12 if m(v[0]) > 42 else 0), d=2.4, grit=.05), b, .55, 0, .2)
        calm.add(bass(m(v[0]) - (12 if m(v[0]) > 42 else 0), d=.8, grit=.05), b + 5, .35, 0, .2)
        calm.add(drum("boom"), b, .16, 0, .5)
        for q in (3.0, 6.5, 7.0): calm.add(drum("shake"), b + q, .30, .4, .4)
    _arps(calm, ch, 8, box, (4, None, 6, 5, None, 7, None, 6, 4, None, 7, None, 5, None, None, None), .5, .30, .45, .7, 0)
    motif = [("F#4", 1), ("B4", 1), ("D5", 2), ("C#5", 3), ("B4", 1), ("G4", 1), ("B4", 1), ("E5", 2), ("D5", 3), ("C#5", 1), ("F#4", 1), ("B4", 1), ("D5", 2), ("F#5", 4), ("E5", 2), ("D5", 2), ("C#5", 4)]
    play(calm, flute, motif, 64, .55, -.15, .7)
    play(calm, box, motif, 96, .55, .15, .7, up=12)
    for bar in range(beats // 4):
        b = bar * 4; v = C[ch[bar // 2]]; root = m(v[0]) - (12 if m(v[0]) > 42 else 0)
        for q in (0, 1.5, 2, 3.5) if bar % 2 else (0, 2, 2.5): hot.add(drum("kick"), b + q, .80, 0, .08)
        for q in (1, 3): hot.add(drum("snap", bar % 3), b + q, .74, -.05, .28)
        for q in range(16): hot.add(drum("hat" if q % 4 != 2 else "open"), b + q * .25, (.62, .30, .5, .34)[q % 4], .35, .1, .002)
        for q in range(8): hot.add(bass(root + (0, 0, 12, 0, 7, 0, 12, 10)[q], d=.20, grit=.7), b + q * .5, .74 if q % 2 == 0 else .6, 0, .06)
        up = sorted(m(n) for n in v)
        for q in range(16): hot.add(strings(up[(0, 2, 1, 3, 2, 1, 3, 2)[q % 8]] + 12, d=.09), b + q * .25, .52 if q % 4 == 0 else .36, -.45, .25, .003)
        if bar % 8 == 7:
            for q, k in ((2, "tomh"), (2.5, "tomh"), (3, "tom"), (3.5, "tom")): hot.add(drum(k), b + q, .7, .2, .25)
        if bar % 8 == 0: hot.add(drum("crash"), b, .7, .3, .4)
    horn = [("F#4", 1), ("B4", 1), ("D5", 2), ("C#5", 3), ("B4", 1), ("G4", 1), ("B4", 1), ("E5", 2), ("D5", 4), ("F#4", 1), ("B4", 1), ("D5", 2), ("A4", 3), ("F#4", 1), ("E4", 2), ("G4", 2), ("F#4", 4)]
    play(hot, brass, horn, 0, .62, .2, .4, up=-12); play(hot, brass, horn, 64, .60, .2, .4); play(hot, brass, horn, 64, .34, -.2, .4, up=-12)
    _pair("space", calm, hot)


def planet():
    """Planets: a sunny clockwork groove on kalimba and card pizzicato."""
    bpm, beats = 118, 128
    prog = ["Gmaj7", "A6", "F#m7", "Bm7", "Gmaj7", "A6", "D", "D/F#"]
    ch = prog * 2
    calm, hot = Song(bpm, beats), Song(bpm, beats)
    rif = (4, None, 5, None, 7, 6, None, 5, None, 4, None, 6, 5, None, 3, None)
    _arps(calm, ch, 8, marimba, rif, .5, .62, .3, .35, 0)
    _arps(calm, ch, 8, pluck, (None, 6, None, 5, None, 7, None, 5), .5, .20, .6, .4, 0, bright=.6)
    for i, c in enumerate(ch):
        v = C[c]; b = i * 8; r = m(v[0]) - (12 if m(v[0]) > 45 else 0)
        for k, n in enumerate(v): calm.add(pad(m(n) + (12 if k else 0), d=4.0, att=.7, bright=1900), b, .55, (-.6, .6, -.3, .3)[k], .5)
        for q, d, n in ((0, .8, 0), (1.5, .3, 0), (2.5, .5, 7), (4, .8, 0), (5.5, .3, 12), (6.5, .5, 7)): calm.add(bass(r + n, d=d, grit=.12), b + q, .62, 0, .1)
    for bar in range(beats // 4):
        b = bar * 4
        for q in range(8): calm.add(drum("shake"), b + q * .5 + (.04 if q % 2 else 0), .55 if q % 2 else .32, .45, .2)
        for q in (1, 3): calm.add(drum("tick"), b + q, .30, -.4, .3)
        if bar % 4 == 3: calm.add(drum("brush"), b + 3.5, .4, -.3, .3)
    tune = [("D5", 1.5), ("F#5", .5), ("A5", 2), ("E5", 1.5), ("F#5", .5), ("C#5", 2), ("A4", 1.5), ("C#5", .5), ("E5", 2), ("D5", 3), (None, 1), ("B4", 1), ("D5", 1), ("F#5", 2), ("E5", 1), ("C#5", 1), ("A4", 2), ("D5", 1), ("E5", 1), ("F#5", 1), ("A5", 1), ("F#5", 4)]
    play(calm, box, tune, 64, .72, .1, .55); play(calm, flute, tune, 96, .50, -.1, .55)
    for bar in range(beats // 4):
        b = bar * 4; v = C[ch[bar // 2]]; r = m(v[0]) - (12 if m(v[0]) > 45 else 0); up = sorted(m(n) for n in v)
        for q in (0, .75, 2, 2.75): hot.add(drum("kick"), b + q, .76, 0, .06)
        for q in (1, 3): hot.add(drum("snap", bar % 3), b + q, .72, .05, .25)
        if bar % 2: hot.add(drum("snap", 1), b + 3.75, .32, .05, .25)
        for q in range(16): hot.add(drum("hat"), b + q * .25, (.60, .26, .46, .30)[q % 4], .35, .1, .002)
        for q in range(8): hot.add(bass(r + (0, 12, 0, 7, 0, 12, 10, 7)[q], d=.18, grit=.75), b + q * .5, .70, 0, .05)
        for q, k in ((0, 0), (.75, 2), (1.5, 3), (2.25, 1), (3, 2), (3.5, 3)): hot.add(strings(up[k] + 12, d=.13), b + q, .55, -.4, .25, .003); hot.add(strings(up[(k + 2) % 4] + 12, d=.13), b + q, .40, .4, .25, .003)
        if bar % 8 == 7:
            for q in range(8): hot.add(drum("tomh" if q < 4 else "tom"), b + 2 + q * .25, .45 + .05 * q, .3 - q * .08, .2)
        if bar % 8 == 0: hot.add(drum("crash"), b, .6, -.3, .4)
    play(hot, brass, tune, 32, .52, .2, .35); play(hot, brass, tune, 96, .52, .2, .35); play(hot, brass, tune, 96, .34, -.2, .35, up=-12)
    _pair("planet", calm, hot)


def _pair(name, calm, hot):
    a, b = calm.master(2.8), hot.master(1.5)
    k = .86 / np.max(np.abs(a * .8 + b))
    save(name + "_calm", a, k * 1.15); save(name + "_combat", b, k)


def blot():
    """Boss: the motif in the minor, dragged through ink."""
    s = Song(142, 128)
    ch = ["F#m", "F#m", "G/F#", "G/F#", "F#m", "F#m", "E/F#", "D/F#m", "Bm", "Bm", "G", "G", "F#m", "F#m", "C#7", "C#7"] * 2
    for bar, c in enumerate(ch):
        b = bar * 4; v = C[c]; r = m(v[0]); r -= 12 if r > 42 else 0; up = sorted(m(n) for n in v)
        for q in (0, 1.5, 2.5) if bar % 2 == 0 else (0, .75, 1.5, 2.5, 3.25): s.add(drum("kick"), b + q, .85, 0, .08)
        for q in (1, 3): s.add(drum("snap", bar % 3), b + q, .80, 0, .3)
        for q in range(8): s.add(drum("hat" if q % 2 == 0 else "open"), b + q * .5, .5 if q % 2 == 0 else .3, .3, .1, .002)
        for q in range(16): s.add(strings(up[0] + (0, 0, 12, 0, 1, 0, 12, 0, 0, 7, 0, 12, 0, 1, 0, 7)[q], d=.08, bright=2300), b + q * .25, .72 if q % 4 == 0 else .5, -.3, .15, .002)
        for q in range(4): s.add(bass(r + (0, 0, 12, 0)[q], d=.32, grit=.9), b + q, .8, 0, .05)
        if bar % 2 == 0:
            for k, n in enumerate(v[1:]): s.add(choir(m(n) + 12, d=8 * s.spb * .9), b, .60, (-.5, 0, .5)[k], .6)
            s.add(drum("boom"), b, .6, 0, .3)
        if bar % 8 == 0: s.add(drum("crash"), b, .9, .3, .4)
        if bar % 8 == 7:
            for q in range(8): s.add(drum("tomh" if q < 4 else "tom"), b + 2 + q * .25, .6 + .05 * q, .3 - q * .08, .25)
    low = [("C#4", 1), ("F#4", 1), ("A4", 2), ("G#4", 3), ("F#4", 1), ("D4", 1), ("G4", 1), ("B4", 2), ("A4", 3), ("G4", 1), ("C#4", 1), ("F#4", 1), ("A4", 2), ("C#5", 4), ("B4", 2), ("G#4", 2), ("A4", 4)]
    hi = [("F#5", 2), ("E5", 1), ("D5", 1), ("B4", 4), ("D5", 2), ("C#5", 1), ("B4", 1), ("G4", 4), ("A4", 2), ("B4", 1), ("C#5", 1), ("F#5", 4), ("F5", 4), ("G#5", 4)]
    play(s, brass, low, 0, .70, .15, .35, up=-12); play(s, brass, hi, 32, .58, .1, .4); play(s, brass, hi, 32, .42, -.2, .4, up=-12)
    play(s, brass, low, 64, .66, .15, .35); play(s, brass, low, 64, .50, -.15, .35, up=-12); play(s, box, low, 64, .55, .4, .5, up=24)
    play(s, brass, hi, 96, .58, .1, .4); play(s, choir, hi, 96, .55, -.2, .5)
    save("blot", s.master(1.9))


def race():
    """Race and duel: brisk, plucky, a little out of breath."""
    s = Song(154, 128)
    ch = (["D", "D", "G", "A", "D", "D", "Em7", "A7"] + ["Bm7", "Bm7", "Gmaj7", "Gmaj7", "Em7", "Em7", "A7s", "A7"]) * 2
    for bar, c in enumerate(ch):
        b = bar * 4; v = C[c]; r = m(v[0]); r -= 12 if r > 47 else 0; up = sorted(m(n) for n in v)
        for q in (0, 2): s.add(drum("kick"), b + q, .74, 0, .06)
        for q in (1, 3): s.add(drum("snap", bar % 3), b + q, .60, 0, .2)
        for q in (1.75, 3.5, 3.75) if bar % 2 else (2.75,): s.add(drum("snap", 2), b + q, .24, 0, .2)
        for q in range(8): s.add(drum("shake" if q % 2 else "hat"), b + q * .5, .6, .35, .1, .002)
        walk = (0, 4 if c in ("D", "G", "A", "A7", "Gmaj7", "A7s") else 3, 7, 9 if c not in ("Bm7", "Em7") else 10)
        for q in range(4): s.add(bass(r + walk[q], d=.26, grit=.35), b + q, .74, 0, .06)
        for q, k in enumerate((0, 2, 3, 2, 1, 3, 2, 3)): s.add(pluck(up[k] + 12, bright=.85), b + q * .5, .36 if q % 2 == 0 else .28, -.4 + .1 * k, .2, .003)
        if bar % 2: s.add(strings(up[3] + 12, d=.1), b + 3, .5, .4, .25); s.add(strings(up[2] + 12, d=.1), b + 3.5, .5, .4, .25)
        if bar % 8 == 0: s.add(drum("crash"), b, .5, .3, .4)
    a = [("D5", .5), ("F#5", .5), ("A5", 1), ("F#5", .5), ("A5", .5), ("D6", 1), ("C#6", .5), ("A5", .5), ("F#5", 1), ("E5", 1), ("F#5", 1), ("G5", .5), ("B5", .5), ("D6", 1), ("B5", 1), ("G5", 1), ("A5", .5), ("G5", .5), ("F#5", 1), ("E5", 2)]
    z = [("B4", 1), ("D5", 1), ("F#5", 2), ("E5", 1), ("D5", 1), ("B4", 2), ("D5", 1), ("F#5", 1), ("B5", 2), ("A5", 1), ("G5", 1), ("F#5", 2), ("G5", 1), ("F#5", 1), ("E5", 2), ("B4", 1), ("E5", 1), ("G5", 2), ("F#5", 2), ("E5", 2), ("C#5", 1), ("E5", 1), ("A5", 2)]
    for rep in (0, 64):
        play(s, marimba, a, rep, .74, .1, .3); play(s, marimba, a, rep + 16, .74, .1, .3); play(s, box, a, rep + 16, .42, .35, .4)
        play(s, brass if rep else flute, z, rep + 32, .46 if rep else .62, .1, .4)
    save("race", s.master(1.3))


ALL = {f.__name__: f for f in (desktop, space, planet, blot, race)}
if __name__ == "__main__":
    want = sys.argv[1:]
    if len(want) == 1:
        ALL[want[0]]()
    else:
        ps = [subprocess.Popen([sys.executable, __file__, n]) for n in (want or ALL)]
        sys.exit(max(p.wait() for p in ps))
