"""c29 = an advent calendar board, 1024 x 480: a framed card in the theme's own colour with 12 big blank doors
in 6 x 2 cells. The widget shows twelve days at a time (1-12, then 13-24), prints the numbers itself, and only
an opened door shows a photo, so the board stays calm and readable. Door layout must match AdventFace in
Shared/Cutouts.swift."""
import os, sys, json
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic
from make_shelf import plank, WOODS, OUT
from materials import material, _mix
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH

W, H, M = 1024, 480, 38
COLS, ROWS, GAP = 6, 2, 12
COL = json.load(open(os.path.join(os.path.dirname(__file__), 'theme_colors.json')))


def cell(i):
    c, r = i % COLS, i // COLS
    cw, ch = (W - 2 * M) / COLS, (H - 2 * M) / ROWS
    return M + c * cw + GAP / 2, M + r * ch + GAP / 2, M + (c + 1) * cw - GAP / 2, M + (r + 1) * ch - GAP / 2


def hx(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def lum(c): return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
def sat(c): return 0 if max(c) == 0 else (max(c) - min(c)) / max(c)


XMAS_FROST = {'northPole', 'silentNight', 'skiLodge'}


def card_colour(t):
    """The theme's richest mid colour (Christmas red, koi orange...), or its darkest colour lifted a little."""
    cols = [hx(h) for h in COL.get(t, {}).get('pal', []) + [COL.get(t, {}).get('acc', '8A2A2A')]]
    mids = sorted([c for c in cols if 40 < lum(c) < 170 and sat(c) > 0.35], key=sat, reverse=True)
    if mids: c = mids[0]
    else:
        c = min(cols, key=lum); k = 62 / max(lum(c), 4); c = tuple(min(255, v * k) for v in c)
    k = min(1.0, 120 / max(lum(c), 1))  # keep it deep enough for cream numbers
    return tuple(int(v * k) for v in c)


def board(t):
    """A wooden (or painted) frame around a matte card in the theme colour, with twelve die-cut doors: a dark
    cut line, a light bevel on the top-left edge, nothing else."""
    seed = sum(map(ord, t)); f = FINISH.get(t, 'white')
    frame = {'lights': (150, 28, 34), 'frost': (150, 28, 34), 'rose': (236, 206, 206), 'neon': (30, 30, 38),
             'slime': (30, 30, 38), 'gold': (96, 28, 30), 'chrome': (60, 62, 70)}.get(f)
    if f == 'frost' and t not in XMAS_FROST: frame = (178, 196, 212)  # ice themes get frosted silver, not Christmas red
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 22, fill=255)
    card = card_colour(t)
    if frame is not None and sum(abs(a - b) for a, b in zip(frame, card)) < 160:
        frame = tuple(int(v * 0.42) for v in frame)  # a red frame on a red card would vanish: go deep
    if frame is None:
        out.alpha_composite(plank(W, H, WOODS[seed % len(WOODS)], seed)); out.putalpha(m)
    else:
        out.alpha_composite(_plastic(m, frame, bevel=14, gloss=0.25, seed=seed))
    base = np.array(card, np.float32)
    pw, phh = W - 2 * (M - 12), H - 2 * (M - 12)
    yy, xx = np.mgrid[0:phh, 0:pw].astype(np.float32)
    shade = 1.06 - 0.16 * (((xx / pw - 0.45) ** 2 + (yy / phh - 0.35) ** 2) ** 0.5)  # soft light from the upper left
    rng = np.random.default_rng(seed)
    grain = rng.normal(0, 2.2, (phh, pw))[..., None] + cv_blur(rng.normal(0, 6, (phh, pw)))[..., None]
    a = base[None, None] * shade[..., None] + grain
    card = Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA')
    inner = Image.new('L', card.size, 0); ImageDraw.Draw(inner).rounded_rectangle((0, 0, pw - 1, phh - 1), 10, fill=255); card.putalpha(inner)
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0)); sm = Image.new('L', (W, H), 0)
    ImageDraw.Draw(sm).rounded_rectangle((M - 12, M - 10, W - M + 12, H - M + 16), 12, fill=170); sh.putalpha(sm.filter(ImageFilter.GaussianBlur(6)))
    out.alpha_composite(sh); out.alpha_composite(card, (M - 12, M - 12))
    hi = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(hi)
    lo = Image.new('RGBA', (W, H), (0, 0, 0, 0)); e = ImageDraw.Draw(lo)
    for i in range(COLS * ROWS):
        x0, y0, x1, y1 = cell(i)
        e.rounded_rectangle((x0, y0, x1, y1), 9, outline=(0, 0, 0, 150), width=3)              # the cut
        d.rounded_rectangle((x0 + 3, y0 + 3, x1 - 1, y1 - 1), 8, outline=(255, 255, 255, 46), width=2)  # bevel light
    out.alpha_composite(lo.filter(ImageFilter.GaussianBlur(0.8))); out.alpha_composite(hi)
    return out


def cv_blur(a):
    return np.array(Image.fromarray(((a + 30) * 4).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(18)), np.float32) / 4 - 30


if __name__ == '__main__':
    for t in sys.argv[1:]:
        board(t).save(os.path.join(OUT, f'{t}_c29.webp'), 'WEBP', quality=86, method=5); print(t, flush=True)
