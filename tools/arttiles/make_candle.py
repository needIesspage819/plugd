"""c36 = candle holder (front piece, the candle's footprint cut out), c37 = full-height wax pillar, 512 x 512,
and shared_flame.webp. The Candle widget burns the pillar down to the battery level and lights the flame."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _turned, hx
from make_widgets import COL, OUT
from materials import _mix
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH

S = 512
X0, X1, TOP, BASE = 0.38, 0.62, 0.12, 0.80   # pillar box (CandleFace in Swift uses the same numbers)
METAL = {'gold': (212, 172, 92), 'ember': (150, 96, 56), 'carved': (150, 112, 74), 'neon': (40, 40, 48), 'slime': (40, 40, 48),
         'rose': (232, 196, 186), 'lights': (200, 166, 90), 'holo': (204, 200, 226), 'pixel': (60, 60, 70), 'comic': (220, 40, 40),
         'ink': (30, 30, 34), 'frost': (214, 222, 232), 'chrome': (196, 198, 206)}


def wax_colour(t):
    acc = hx(COL.get(t, {}).get('acc', 'D8B25A')); f = FINISH.get(t, '')
    if f == 'lights': return (168, 26, 36)
    if f == 'frost': return (240, 244, 250)
    if f in ('gold', 'chalk', 'ink', 'chrome'): return (242, 234, 214)
    if f == 'rose': return (236, 178, 186)
    if f == 'ember': return (196, 92, 44)
    return _mix(acc, (244, 236, 218), 0.62)


def pillar(wax, seed=0):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    x0, x1, y0, y1 = X0 * S, X1 * S, TOP * S, BASE * S
    cx, hw = (x0 + x1) / 2, (x1 - x0) / 2
    nx = np.clip((xx - cx) / hw, -1, 1); nz = np.sqrt(np.clip(1 - nx ** 2, 0, 1))
    inside = (np.abs(xx - cx) <= hw) & (yy >= y0) & (yy <= y1 + hw * 0.16 * nz)
    c = np.array(wax, np.float32) / 255
    light = np.clip(-0.5 * nx + 0.8 * nz, 0, 1)
    # wax lets light through: soft falloff, warm subsurface glow near the top, faint vertical pour marks
    sss = np.exp(-np.clip(yy - y0, 0, None) / (S * 0.09))[..., None] * np.array([1.0, 0.72, 0.38]) * 0.35
    marks = cv2.GaussianBlur(rng.normal(0, 1, (S, S)).astype(np.float32), (0, 0), sigmaX=1.2, sigmaY=14) * 0.05
    col = c * (0.5 + 0.55 * light[..., None]) + sss + marks[..., None] + 0.16 * np.exp(-((nx + 0.42) / 0.12) ** 2)[..., None]
    a = cv2.GaussianBlur(inside.astype(np.float32), (0, 0), 0.7)
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')


def holder(metal):
    W, H = 340, 150; im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    # dish: a wide shallow tray with a rolled lip, then a small foot
    half = lambda y: np.where(y < 26, 160 - 4 * np.abs(y - 13) / 13, np.where(y < 52, 150 - (y - 26) * 3.0, np.where(y < 62, 72 + 0 * y, 84 - np.abs(y - 68) * 0.8))) * (y < 76)
    part = _turned(W, 76, half, metal, spec=0.8, seed=1)
    top = Image.new('RGBA', (W, 60), (0, 0, 0, 0)); td = ImageDraw.Draw(top)
    m = np.array(metal, np.float32)
    td.ellipse((10, 4, W - 10, 56), fill=tuple(int(v) for v in (m * 0.62)) + (255,))
    td.ellipse((26, 12, W - 26, 50), fill=tuple(int(v) for v in np.clip(m * 0.85, 0, 255)) + (255,))
    ox, oy = (S - W) // 2, int(BASE * S) - 30
    im.alpha_composite(part, (ox, oy + 20)); im.alpha_composite(top, (ox, oy))
    # finger ring on the right
    ring = Image.new('RGBA', (S, S), (0, 0, 0, 0)); rd = ImageDraw.Draw(ring)
    rx, ry = ox + W - 20, oy + 50
    rd.ellipse((rx - 6, ry - 34, rx + 60, ry + 34), outline=tuple(int(v) for v in m) + (255,), width=12)
    rd.arc((rx - 6, ry - 34, rx + 60, ry + 34), 200, 320, fill=(255, 255, 255, 120), width=4)
    im = Image.alpha_composite(ring, im)
    # the candle stands in the dish: cut its footprint out of the back half of the top
    a = np.array(im); yy, xx = np.mgrid[0:S, 0:S]
    cx, hw = (X0 + X1) / 2 * S, (X1 - X0) / 2 * S
    nz = np.sqrt(np.clip(1 - ((xx - cx) / hw) ** 2, 0, 1))
    cut = (np.abs(xx - cx) <= hw) & (yy <= BASE * S + hw * 0.16 * nz)
    a[..., 3] = np.where(cut, 0, a[..., 3])
    out = Image.fromarray(a)
    # shadow the candle casts on the dish
    sh = Image.new('L', (S, S), 0); ImageDraw.Draw(sh).ellipse((cx - hw * 1.25, BASE * S - 6, cx + hw * 1.35, BASE * S + 22), fill=110)
    sh = sh.filter(ImageFilter.GaussianBlur(7)); sa = np.minimum(np.array(sh), a[..., 3])
    dark = Image.new('RGBA', (S, S), (0, 0, 0, 0)); dark.putalpha(Image.fromarray(sa.astype(np.uint8)))
    out.alpha_composite(dark)
    return out


def flame():
    W, H = 120, 260; yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    u = (xx - W / 2) / (W * 0.32); v = (yy - H * 0.72) / (H * 0.62)      # tip at the top
    shape = u ** 2 / np.clip((1 - np.clip(-v, 0, 1)) ** 1.2 * (1 + 0.6 * np.clip(v, 0, 1)), 1e-3, None) + np.clip(v * 3.2, 0, None) ** 2
    outer = np.clip(1 - shape, 0, 1) ** 0.7
    core = np.clip(1 - (u ** 2 * 6 + ((yy - H * 0.66) / (H * 0.2)) ** 2), 0, 1)
    base = np.clip(1 - (u ** 2 * 3 + ((yy - H * 0.86) / (H * 0.07)) ** 2), 0, 1)
    col = np.zeros((H, W, 3), np.float32)
    col += outer[..., None] * np.array([1.0, 0.62, 0.18])
    col += core[..., None] * np.array([0.0, 0.38, 0.75])
    col = col * (1 - base[..., None] * 0.7) + base[..., None] * 0.7 * np.array([0.25, 0.45, 1.0])
    a = np.clip(outer * 1.1 + base * 0.6, 0, 1)
    col = np.clip(col / np.maximum(a[..., None], 1e-3), 0, 1)
    im = Image.fromarray((np.dstack([col, a]) * 255).astype(np.uint8), 'RGBA').filter(ImageFilter.GaussianBlur(1.6))
    return im


if __name__ == '__main__':
    args = sys.argv[1:]
    if args and args[0] == 'flame':
        flame().save(os.path.join(OUT, 'shared_flame.webp'), 'WEBP', quality=92, method=5); print('flame'); args = args[1:]
    for t in args:
        holder(METAL.get(FINISH.get(t, ''), (190, 150, 80))).save(os.path.join(OUT, f'{t}_c36.webp'), 'WEBP', quality=86, method=5)
        pillar(wax_colour(t), seed=len(t)).save(os.path.join(OUT, f'{t}_c37.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
