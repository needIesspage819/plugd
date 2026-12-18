#!/usr/bin/env python3
"""Packs each icon pack into one file, so the app ships 164 files instead of ~20,000 tiny JPEGs.

  python3 tools/pack_iconpacks.py           # IconPacks/<theme>/*.jpg -> IconPacks/<theme>.pack, <theme>/p/*.jpg -> <theme>_p.pack
  python3 tools/pack_iconpacks.py --unpack  # back to loose JPEGs (to edit or regenerate a pack), then pack again

Same JPEG bytes, nothing re-encoded. Saves ~40 MB on the phone (each tiny file filled a whole 4 KB disk block)
and ~9 MB in the IPA (zip and code-signature entries per file). StockArt.Pack reads it; loose JPEGs still load
as a fallback, so freshly generated packs work before they're packed.
Format: UInt32 little-endian JSON length, JSON {"app": [offset, length]}, then the JPEGs back to back.
"""
import json, os, struct, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Resources", "IconPacks")


def pack():
    files = 0
    for theme in sorted(os.listdir(ROOT)):
        tdir = os.path.join(ROOT, theme)
        if not os.path.isdir(tdir):
            continue
        for sub, suffix in (("", ""), ("p", "_p")):
            d = os.path.join(tdir, sub)
            jpgs = sorted(f for f in os.listdir(d) if f.endswith(".jpg")) if os.path.isdir(d) else []
            if not jpgs:
                continue
            out = os.path.join(ROOT, theme + suffix + ".pack")
            old = read(out) if os.path.exists(out) else {}  # loose files win over an older pack
            blobs = dict(old)
            for f in jpgs:
                blobs[f[:-4]] = open(os.path.join(d, f), "rb").read()
            write(out, blobs)
            assert read(out) == blobs, out
            for f in jpgs:
                os.remove(os.path.join(d, f))
            files += len(jpgs)
        for sub in ("p", ""):
            d = os.path.join(tdir, sub)
            if os.path.isdir(d) and not os.listdir(d):
                os.rmdir(d)
    print(f"packed {files} files")


def write(path, blobs):
    index, body = {}, bytearray()
    for name in sorted(blobs):
        index[name] = [len(body), len(blobs[name])]
        body += blobs[name]
    head = json.dumps(index, separators=(",", ":")).encode()
    with open(path, "wb") as f:
        f.write(struct.pack("<I", len(head)) + head + body)


def read(path):
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[:4])[0]
    index = json.loads(d[4:4 + n])
    base = 4 + n
    return {k: d[base + o:base + o + l] for k, (o, l) in index.items()}


def unpack():
    files = 0
    for f in sorted(os.listdir(ROOT)):
        if not f.endswith(".pack"):
            continue
        theme, photo = (f[:-7], True) if f.endswith("_p.pack") else (f[:-5], False)
        d = os.path.join(ROOT, theme, "p") if photo else os.path.join(ROOT, theme)
        os.makedirs(d, exist_ok=True)
        for name, b in read(os.path.join(ROOT, f)).items():
            open(os.path.join(d, name + ".jpg"), "wb").write(b)
            files += 1
        os.remove(os.path.join(ROOT, f))
    print(f"unpacked {files} files")


if __name__ == "__main__":
    unpack() if "--unpack" in sys.argv else pack()
