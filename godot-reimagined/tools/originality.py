#!/usr/bin/env python3
"""Keeps the asset register honest. Run from godot-reimagined/.

  python3 tools/originality.py           fails when a file in art/ is missing from the register or
                                         differs from it, when a res:// path leads nowhere, or when
                                         a file or colour is shared with the original game next door
  python3 tools/originality.py --write   refreshes docs/assets.csv after a generator was run
"""
import csv, hashlib, os, re, sys

HERE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ORIGINAL = os.path.dirname(HERE)                    # the repository root holds the original game
REGISTER = os.path.join(HERE, "docs", "assets.csv")
TEXT = {"gd", "json", "html", "js", "css", "cfg", "tscn", "tres", "godot", "py", "gdshader", "svg"}
MADE_BY = [("art/fonts/", "tools/art/make_fonts.py"), ("art/music/", "tools/art/make_music.py"), ("art/sound/", "tools/art/make_sounds.py"),
           ("art/textures/", "tools/art/make_textures.py"), ("art/ui/icons", "tools/art/make_icons.py"), ("art/ui/faces", "tools/art/make_faces.py"),
           ("art/ui/app_icon", "tools/icon.tscn (renders the game's own models)"), ("art/ui/", "tools/art/make_ui_textures.py")]


def walk(root, skip):
    for at, dirs, names in os.walk(root):
        dirs[:] = [d for d in dirs if d not in skip and not (at == root and d in skip)]
        for n in names:
            yield os.path.relpath(os.path.join(at, n), root).replace(os.sep, "/")


def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def assets():
    rows = []
    for f in sorted(walk(HERE, {".godot", "build"})):
        if f.startswith("art/") and not f.endswith((".import", ".uid")):
            by = next((m for p, m in MADE_BY if f.startswith(p)), "")
            rows.append([f, by, os.path.getsize(os.path.join(HERE, f)), sha(os.path.join(HERE, f))])
    return rows


def texts(root, names):
    return {f: open(os.path.join(root, f), encoding="utf-8", errors="ignore").read() for f in names if f.rsplit(".", 1)[-1] in TEXT}


def colours(docs):
    out = {}
    for f, t in docs.items():
        for c in re.findall(r"#[0-9a-fA-F]{6}\b", t):
            out.setdefault(c.lower(), set()).add(f)
    return out


bad = []
rows = assets()
if "--write" in sys.argv:
    with open(REGISTER, "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["file", "made by", "bytes", "sha256"])
        w.writerows(rows)
known = {r["file"]: r["sha256"] for r in csv.DictReader(open(REGISTER))} if os.path.exists(REGISTER) else {}
for f, by, _n, h in rows:
    if not by: bad.append("no generator is known for " + f)
    if known.get(f) != h: bad.append("the register does not match " + f)
bad += ["registered but missing: " + f for f in known if f not in {r[0] for r in rows}]

mine = [f for f in walk(HERE, {".godot", "build", "__pycache__", "docs"})]
docs = texts(HERE, mine)
for f, t in docs.items():
    for m in re.findall(r'res://[A-Za-z0-9_/.\-]+\.[a-z0-9]+', t):
        if not os.path.exists(os.path.join(HERE, m[6:])) and not m.startswith("res://build"): bad.append("%s points to nothing: %s" % (f, m))

theirs = [f for f in walk(ORIGINAL, {".git", ".godot", "build", os.path.basename(HERE)}) if f != ".github/workflows/reimagined.yml"]
if any(f.startswith("legacy/") for f in theirs):
    seen = {sha(os.path.join(ORIGINAL, f)): f for f in theirs if os.path.getsize(os.path.join(ORIGINAL, f))}
    same = [(f, seen[sha(os.path.join(HERE, f))]) for f in mine if os.path.getsize(os.path.join(HERE, f)) and sha(os.path.join(HERE, f)) in seen]
    bad += ["%s is identical to the original's %s" % s for s in same]
    a, b = colours(docs), colours(texts(ORIGINAL, theirs))
    shared = sorted((set(a) & set(b)) - {"#ffffff", "#000000"})
    bad += ["%s is also a colour of the original (%s)" % (c, ", ".join(sorted(a[c])[:3])) for c in shared]
    print("compared with the original: %d files against %d, %d colours against %d" % (len(mine), len(theirs), len(a), len(b)))
else:
    print("the original game is not here: comparison skipped")
for b_ in bad: print("BAD", b_)
print("assets: %d registered, %d problems" % (len(rows), len(bad)))
sys.exit(1 if bad else 0)
