"""c5 = blank tear-off desk calendar: binder rings, a printed photo header and a paper stack.
The app writes month, day and weekday on it live (canvas fractions: month y 0.236, day y 0.60, weekday y 0.80)."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter, ImageOps
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, hx
import spec
from make_widgets import photo, COL, seed, OUT

S = 640

def paper_tex(W, H, base, rng):
    a = np.ones((H, W, 3), np.float32) * np.array(base, np.float32)
    n = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.2) * 3.0
    fib = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), sigmaX=9, sigmaY=0.8) * 5.0
    a += (n + fib)[..., None]
    return a

def calpad(t):
    rng = np.random.default_rng(seed(t))
    src, m, cap, tile, *_ = spec.S[t]
    acc = hx(COL.get(t, {}).get('acc', 'C0392B'))
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    x0, y0, x1, y1 = 70, 70, S - 70, S - 50           # front page
    W, H = x1 - x0, y1 - y0
    # drop shadow under the whole pad
    sh = Image.new('L', (S, S), 0); ImageDraw.Draw(sh).rounded_rectangle((x0 + 6, y0 + 20, x1 + 8, y1 + 22), 18, fill=150)
    shi = Image.new('RGBA', (S, S), (0, 0, 0, 0)); shi.putalpha(sh.filter(ImageFilter.GaussianBlur(16))); out.alpha_composite(shi)
    # stacked pages under the front one (edges peek out at the bottom)
    for k in range(5, 0, -1):
        g = 236 - k * 7
        pg = Image.new('RGBA', (W, H), (g, g - 2, g - 6, 255)); pm = Image.new('L', (W, H), 0)
        ImageDraw.Draw(pm).rounded_rectangle((0, 0, W - 1, H - 1), 14, fill=255); pg.putalpha(pm)
        out.alpha_composite(pg, (x0, y0 + k * 3))
    # front page: paper with fibre, printed photo header
    a = paper_tex(W, H, (250, 247, 240), rng)
    yy = np.linspace(0, 1, H)[:, None]; xx = np.linspace(0, 1, W)[None, :]
    a *= (1 - 0.06 * ((xx - 0.5) ** 2 + (yy - 0.5) ** 2) * 2)[..., None]
    page = Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA')
    hh = int(H * 0.30)
    ph = ImageOps.fit(photo(tile if tile else src).convert('RGB'), (W, hh), Image.LANCZOS)
    pa = np.array(ph, np.float32)
    pa = pa * 0.72 + np.array(acc, np.float32) * 0.10      # printed: a little ink cast and darker for white text
    pa *= np.linspace(0.85, 1.0, hh)[::-1][:, None, None] * 0.95
    page.paste(Image.fromarray(pa.clip(0, 255).astype(np.uint8)), (0, 0))
    d = ImageDraw.Draw(page)
    d.rectangle((0, hh, W, hh + 6), fill=acc + (255,))                    # colour rule under the photo
    # faint ruled grid of the month at the bottom, like real pads
    for j, yv in enumerate((0.905, 0.94)):
        d.line((W * 0.1, H * yv, W * 0.9, H * yv), fill=(214, 208, 198, 255), width=2)
    pm = Image.new('L', (W, H), 0); ImageDraw.Draw(pm).rounded_rectangle((0, 0, W - 1, H - 1), 14, fill=255)
    # lifted bottom-right corner (page curl) shows the page beneath
    c = 70; poly = [(W - c, H), (W, H - c), (W, H)]
    ImageDraw.Draw(pm).polygon(poly, fill=0); page.putalpha(pm)
    out.alpha_composite(page, (x0, y0))
    curl = Image.new('RGBA', (c + 2, c + 2), (0, 0, 0, 0)); cd = ImageDraw.Draw(curl)
    cd.polygon([(0, c), (c, 0), (c * 0.30, c * 0.30)], fill=(232, 228, 220, 255))
    cs = np.array(curl, np.float32); g = np.linspace(0.78, 1.05, c + 2)[None, :]
    cs[..., :3] *= g[..., None]; curl = Image.fromarray(cs.clip(0, 255).astype(np.uint8))
    csh = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sm = Image.new('L', (S, S), 0)
    ImageDraw.Draw(sm).polygon([(x1 - c + 6, y1), (x1, y1 - c + 6), (x1 - c * 0.66, y1 - c * 0.66)], fill=110)
    csh.putalpha(sm.filter(ImageFilter.GaussianBlur(6))); out.alpha_composite(csh)
    out.alpha_composite(curl, (x1 - c, y1 - c))
    # binder holes + metal rings across the top
    for i in range(6):
        cx = int(x0 + W * (0.14 + 0.72 * i / 5))
        ImageDraw.Draw(out).ellipse((cx - 9, y0 + 12, cx + 9, y0 + 30), fill=(30, 26, 24, 255))
        rm = Image.new('L', (26, 64), 0); ImageDraw.Draw(rm).rounded_rectangle((0, 0, 25, 63), 12, fill=255)
        ImageDraw.Draw(rm).rounded_rectangle((7, 7, 18, 56), 6, fill=0)
        ring = _plastic(rm, (186, 186, 194), bevel=4, gloss=0.8, seed=i)
        rr = np.array(ring); rr[34:, :, 3] = 0                              # back half hides behind the page
        out.alpha_composite(Image.fromarray(rr), (cx - 13, y0 - 26))
    return out

if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        calpad(t).save(os.path.join(OUT, t + '_c5.webp'), 'WEBP', quality=84, method=5); print(t, flush=True)
