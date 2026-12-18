#!/usr/bin/env python3
"""Shrinks Resources/ without touching a single pixel. Safe to rerun after regenerating art.

  python3 tools/optimize_assets.py            # dedupe cutouts + lossless JPEG/PNG passes, prints MB saved
  python3 tools/optimize_assets.py --restore  # put deduped cutouts back as real files (before running an art tool)

1. Cutouts: byte-identical .webp files are kept once; the rest go into Resources/Cutouts/aliases.json
   ("arcade_c16": "alpine_c16"). StockArt.cutoutURL() follows the alias at run time.
2. JPEG: jpegtran -optimize (Huffman tables only, decoded pixels identical; progressive files stay progressive).
3. PNG: Pillow re-save with optimize=True, same mode, kept only when smaller and pixel-identical.
Needs jpegtran (apt install libjpeg-turbo-progs) and Pillow.
"""
import hashlib, json, os, subprocess, sys, tempfile
from PIL import Image, ImageChops

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Resources")
CUT = os.path.join(ROOT, "Cutouts")
ALIASES = os.path.join(CUT, "aliases.json")


def load_aliases():
    return json.load(open(ALIASES)) if os.path.exists(ALIASES) else {}


def restore():
    al = load_aliases()
    for dup, keep in al.items():
        with open(os.path.join(CUT, keep + ".webp"), "rb") as s, open(os.path.join(CUT, dup + ".webp"), "wb") as d:
            d.write(s.read())
    if os.path.exists(ALIASES):
        os.remove(ALIASES)
    print(f"restored {len(al)} cutouts")


def dedupe_cutouts():
    al = load_aliases()
    by_hash = {}
    saved = 0
    for f in sorted(os.listdir(CUT)):
        if not f.endswith(".webp"):
            continue
        p = os.path.join(CUT, f)
        h = hashlib.sha256(open(p, "rb").read()).hexdigest()
        name = f[:-5]
        if h in by_hash:
            al[name] = by_hash[h]
            saved += os.path.getsize(p)
            os.remove(p)
        else:
            by_hash[h] = name
    # An alias of an alias would never resolve in one hop: flatten.
    for k, v in list(al.items()):
        while v in al:
            v = al[v]
        al[k] = v
    assert all(os.path.exists(os.path.join(CUT, v + ".webp")) for v in al.values()), "alias target missing"
    json.dump(dict(sorted(al.items())), open(ALIASES, "w"), indent=0, separators=(",", ":"))
    return saved


def same_pixels(a, b):
    with Image.open(a) as x, Image.open(b) as y:
        if x.mode != y.mode or x.size != y.size:
            return False
        return ImageChops.difference(x.convert("RGBA"), y.convert("RGBA")).getbbox() is None


def is_progressive(path):
    d = open(path, "rb").read()
    i = 2
    while i < len(d) - 4 and d[i] == 0xFF:
        m = d[i + 1]
        if m == 0xC2:
            return True
        if m in (0xC0, 0xC1):
            return False
        i += 2 + int.from_bytes(d[i + 2:i + 4], "big")
    return False


def optimize(ext, make):
    saved = 0
    tmp = tempfile.mkdtemp()
    for r, _, fs in os.walk(ROOT):
        for f in fs:
            if not f.lower().endswith(ext):
                continue
            p = os.path.join(r, f)
            out = os.path.join(tmp, "o" + ext)
            if not make(p, out):
                continue
            a, b = os.path.getsize(p), os.path.getsize(out)
            if b < a and same_pixels(p, out):
                os.replace(out, p)
                saved += a - b
    return saved


def jpeg(src, dst):
    args = ["jpegtran", "-copy", "none", "-optimize"] + (["-progressive"] if is_progressive(src) else []) + ["-outfile", dst, src]
    return subprocess.run(args).returncode == 0


def png(src, dst):
    with Image.open(src) as im:
        im.save(dst, optimize=True)
    return True


if __name__ == "__main__":
    if "--restore" in sys.argv:
        restore()
        sys.exit()
    total = 0
    for label, fn in [("cutout dupes", dedupe_cutouts), ("jpeg", lambda: optimize(".jpg", jpeg)), ("png", lambda: optimize(".png", png))]:
        s = fn()
        total += s
        print(f"{label}: {s / 1e6:.2f} MB")
    print(f"total: {total / 1e6:.2f} MB")
