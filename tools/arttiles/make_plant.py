"""c38 = ceramic plant pot with soil in the theme's glaze, 512 x 512, and shared_plant0..4: a leafy plant
in five growth stages (sprout to full and trailing), drawn to stand in that pot. The Plant widget grows a
stage each two days you water it and droops if you forget."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import hx
from make_widgets import COL, OUT
from materials import _mix
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH

S = 512; SS = 2
RIM_Y, PX0, PX1, FOOT_Y = 0.60, 0.29, 0.71, 0.93   # pot: rim centre row, rim left/right, foot row


def glaze(t):
    acc = hx(COL.get(t, {}).get('acc', 'D8B25A')); f = FINISH.get(t, '')
    if f in ('carved', 'gold', 'ember'): return (184, 104, 70)          # terracotta
    if f == 'frost': return (236, 240, 246)
    if f in ('chalk', 'ink'): return (240, 236, 228)
    if f in ('neon', 'slime'): return _mix(acc, (20, 20, 26), 0.55)
    return _mix(acc, (240, 236, 228), 0.45)


def pot(col, seed=0):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = S / 2; hw_top = (PX1 - PX0) / 2 * S; hw_bot = hw_top * 0.74
    y0, y1 = RIM_Y * S, FOOT_Y * S
    frac = np.clip((yy - y0) / (y1 - y0), 0, 1)
    hw = hw_top + (hw_bot - hw_top) * frac
    nx = np.clip((xx - cx) / hw, -1, 1); nz = np.sqrt(np.clip(1 - nx ** 2, 0, 1))
    ery = hw * 0.16
    body = (np.abs(xx - cx) <= hw) & (yy >= y0) & (yy <= y1 + ery * nz)
    c = np.array(col, np.float32) / 255
    light = np.clip(-0.5 * nx + 0.85 * nz, 0, 1)
    colb = c * (0.5 + 0.6 * light[..., None]) + 0.16 * np.exp(-((nx + 0.42) / 0.16) ** 2)[..., None] * (0.6 + 0.4 * (1 - frac))[..., None]
    colb = colb + 0.05 * np.exp(-((nx - 0.6) / 0.12) ** 2)[..., None]
    colb = colb * (0.97 + 0.03 * cv2.GaussianBlur(rng.normal(0, 1, (S, S)).astype(np.float32), (0, 0), 2)[..., None])
    # a rolled rim band
    band = (yy >= y0) & (yy <= y0 + S * 0.045 + ery * nz)
    colb = np.where(band[..., None], colb * 1.08, colb)
    edge = (np.abs(yy - (y0 + S * 0.045 + ery * nz)) < 1.6) & (np.abs(xx - cx) < hw)
    colb = np.where(edge[..., None], colb * 0.75, colb)
    a = cv2.GaussianBlur(body.astype(np.float32), (0, 0), 0.7)
    im = Image.fromarray((np.dstack([np.clip(colb, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')
    # top: inner wall and soil
    d = ImageDraw.Draw(im)
    d.ellipse((cx - hw_top, y0 - hw_top * 0.16, cx + hw_top, y0 + hw_top * 0.16), fill=tuple(int(v * 255 * 0.8) for v in c) + (255,))
    soil = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sd = ImageDraw.Draw(soil)
    k = 0.9; sd.ellipse((cx - hw_top * k, y0 - hw_top * 0.14 * k + 4, cx + hw_top * k, y0 + hw_top * 0.14 * k + 4), fill=(62, 42, 30, 255))
    sa = np.array(soil, np.float32); grain = rng.normal(0, 14, sa.shape[:2]); sa[..., :3] = np.clip(sa[..., :3] + grain[..., None] * (sa[..., 3:] > 0), 0, 255)
    im.alpha_composite(Image.fromarray(sa.astype(np.uint8)))
    # shadow under the foot
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sh = Image.new('L', (S, S), 0)
    ImageDraw.Draw(sh).ellipse((cx - hw_bot * 1.25, y1 - 6, cx + hw_bot * 1.25, y1 + hw_bot * 0.16 + 18), fill=120)
    out.putalpha(sh.filter(ImageFilter.GaussianBlur(10))); out.alpha_composite(im)
    return out


def leaf(L, Wd, col, rng):
    """One heart-shaped leaf pointing up, L long, with shading, a midrib and a gloss streak (RGBA)."""
    W, H = int(Wd * 2.2) + 8, int(L * 1.1) + 8
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    v = 1 - (yy - 4) / L; u = (xx - W / 2) / Wd       # v: 0 at the stem end (bottom), 1 at the tip
    prof = np.clip(np.sin(np.clip(v, 0, 1) ** 0.75 * np.pi), 0, 1) ** 0.9 * (1 + 0.5 * np.clip(0.3 - v, 0, 1))   # wide near the base
    m = (np.abs(u) < prof) & (v > -0.02) & (v < 1)
    c = np.array(col, np.float32) / 255 * rng.uniform(0.85, 1.1)
    side = np.where(u < 0, 1.03, 0.94)
    shade = (0.82 + 0.22 * np.clip(1 - np.abs(u) / np.maximum(prof, 1e-3), 0, 1) ** 0.6) * side * (0.9 + 0.15 * np.clip(v, 0, 1))
    colv = c * shade[..., None]
    rib = np.exp(-(u / 0.035) ** 2) * (v > 0) * (v < 0.95)
    colv = colv * (1 - 0.25 * rib[..., None]) + 0.25 * rib[..., None] * np.array([0.8, 0.95, 0.6])
    for k in range(1, 5):   # side veins
        vv = k * 0.19
        vein = np.exp(-((v - vv - 0.25 * np.abs(u)) / 0.012) ** 2) * (np.abs(u) < prof * 0.85)
        colv = colv * (1 - 0.12 * vein[..., None])
    gl = np.exp(-(((u + 0.35) / 0.15) ** 2 + ((v - 0.55) / 0.25) ** 2))
    colv = colv + 0.22 * gl[..., None] * (1 - colv)
    a = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 0.8)
    return Image.fromarray((np.dstack([np.clip(colv, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')


def plant(stage, seed=4):
    rng = np.random.default_rng(seed)
    W = S * SS; im = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    base = np.array([S / 2, RIM_Y * S + 2]) * SS
    n_stems = [2, 4, 7, 10, 13][stage]; reach = [0.10, 0.2, 0.3, 0.4, 0.46][stage] * S * SS
    trail = stage >= 3
    greens = [(70, 150, 60), (90, 170, 70), (52, 120, 52), (110, 176, 84)]
    stems = Image.new('RGBA', (W, W), (0, 0, 0, 0)); sd = ImageDraw.Draw(stems)
    leaves = []
    for i in range(n_stems):
        ang = (i / max(1, n_stems - 1) - 0.5) * (1.3 if stage < 2 else 2.0) + rng.normal(0, 0.12)
        hanging = trail and i in (0, n_stems - 1, 1) and rng.random() < 0.9
        length = reach * rng.uniform(0.6, 1.0)
        pts = []
        for k in range(16):
            tt = k / 15
            if hanging:
                x = base[0] + np.sign(ang) * (length * 0.45 * np.sin(tt * 1.6))
                y = base[1] - length * 0.18 * np.sin(tt * 2.2) + length * 0.55 * tt ** 2
            else:
                x = base[0] + np.sin(ang) * length * tt + rng.normal(0, 0.4)
                y = base[1] - np.cos(ang) * length * tt * (1 - 0.15 * tt)
            pts.append((x, y))
        sd.line(pts, fill=(78, 120, 54, 255), width=int(3.2 * SS), joint='curve')
        nl = 2 + int(length / (40 * SS))
        for j in range(nl):
            k = int(15 * (0.35 + 0.65 * (j + 1) / nl)); k = min(15, k)
            (x, y) = pts[k]; (xp, yp) = pts[max(0, k - 1)]
            dirn = np.degrees(np.arctan2(x - xp, -(y - yp)))
            Ls = rng.uniform(34, 48) * SS * (0.7 if stage == 0 else 1.0)
            lf = leaf(Ls, Ls * 0.42, greens[rng.integers(0, len(greens))], rng)
            rot = -(dirn + rng.choice([-1, 1]) * rng.uniform(25, 55))
            lf = lf.rotate(rot, resample=Image.BICUBIC, expand=True)
            leaves.append((lf, x, y, rot))
    stems = stems.filter(ImageFilter.GaussianBlur(0.6 * SS)); im.alpha_composite(stems)
    for lf, x, y, rot in leaves:
        # pin the leaf's stem end on the stem
        r = np.radians(rot); ox = -np.sin(r) * lf.height * 0.0; oy = 0
        sh = Image.new('RGBA', lf.size, (0, 0, 0, 0)); sh.putalpha(lf.split()[3].point(lambda v: int(v * 0.25)))
        im.alpha_composite(sh, (int(x - lf.width / 2 + 3 * SS), int(y - lf.height / 2 + 5 * SS)))
        im.alpha_composite(lf, (int(x - lf.width / 2 + ox), int(y - lf.height / 2 + oy)))
    return im.resize((S, S), Image.LANCZOS)


if __name__ == '__main__':
    args = sys.argv[1:]
    if args and args[0] == 'plants':
        for st in range(5):
            plant(st).save(os.path.join(OUT, f'shared_plant{st}.webp'), 'WEBP', quality=88, method=5)
        print('plants'); args = args[1:]
    for t in args:
        pot(glaze(t), seed=len(t)).save(os.path.join(OUT, f'{t}_c38.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
