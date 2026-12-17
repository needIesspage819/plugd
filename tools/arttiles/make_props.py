"""Theme-coloured 3D props for shelves, baked from the same layers the live widgets use:
lava lamp (_c26-_c28), candle (_c36 holder, _c37 pillar, shared flame) and potted plant (_c38 + shared plant)."""
import os, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
D = os.path.dirname(__file__); OUT = os.path.join(D, '..', '..', 'Resources', 'Cutouts')
COL = json.load(open(os.path.join(D, 'theme_colors.json')))
S = 512

def L(t, n): return Image.open(os.path.join(OUT, f'{t}_c{n}.webp')).convert('RGBA').resize((S, S), Image.LANCZOS)
def sh(n): return Image.open(os.path.join(OUT, f'shared_{n}.webp')).convert('RGBA')
def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
def lum(h): c = rgb(h); return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
def sat(h): c = rgb(h); mx = c.max(); return 0 if mx == 0 else (mx - c.min()) / mx

def lava_colors(t):
    """Same first pair as LavaLampFace.pairs: a deep saturated liquid and the accent lifted to glow."""
    c = COL.get(t, {}); acc = c.get('acc', 'FF5090'); allc = c.get('pal', []) + [acc]
    far = lambda a, b: np.abs(rgb(a) - rgb(b)).sum() > 150
    bySat = sorted(allc, key=lambda h: -sat(h)); byLum = sorted(allc, key=lum)
    liquid = next((h for h in bySat if far(h, acc) and sat(h) > 0.3), byLum[0] if byLum else '101018')
    return rgb(liquid) * (70 / max(lum(liquid), 4)), rgb(acc) * max(1, 165 / max(lum(acc), 4))

def lava(t):
    lamp, glass, mask = L(t, 26), L(t, 27), L(t, 28)
    liq, wax = [np.clip(x, 0, 255) for x in lava_colors(t)]
    m = np.array(mask)[..., 3] / 255.
    wl = Image.new('L', (S, S), 0); d = ImageDraw.Draw(wl)
    d.ellipse((S * 0.37, S * 0.6, S * 0.63, S * 0.725), fill=255)
    for x, y, r in ((0.52, 0.45, 0.042), (0.47, 0.27, 0.055), (0.54, 0.13, 0.03)):
        d.ellipse((S * (x - r), S * (y - r * 1.3), S * (x + r), S * (y + r * 1.3)), fill=255)
    a = np.clip(0.5 + 14 * (np.array(wl.filter(ImageFilter.GaussianBlur(S * 0.018)), np.float32) / 255 - 0.5), 0, 1)
    yy = np.linspace(0, 1, S)[:, None, None]
    col = liq * (0.75 + 0.25 * yy) * np.ones((S, S, 1)); col = col * (1 - a[..., None]) + wax * a[..., None]
    col = col * (1 + np.linspace(0.18, -0.25, S)[None, :, None])
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    g = Image.new('RGBA', (S, S), tuple(int(v) for v in wax) + (0,))
    g.putalpha(mask.split()[3].filter(ImageFilter.GaussianBlur(S * 0.06)).point(lambda v: int(v * 0.5)))
    out.alpha_composite(g)
    out.alpha_composite(Image.fromarray(np.dstack([col.clip(0, 255), m * 255]).astype(np.uint8), 'RGBA'))
    out.alpha_composite(glass); out.alpha_composite(lamp)
    return out

def candle(t, lv=0.55):
    holder, pillar = L(t, 36), L(t, 37)
    top = S * (0.80 - (0.10 + 0.58 * lv)); w = S * 0.24; eh = w * 0.16
    p = np.array(pillar, np.float32); waxc = tuple(int(min(255, v * 1.1)) for v in p[S // 2, int(S * 0.47), :3])
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    glow = Image.new('L', (S, S), 0); ImageDraw.Draw(glow).ellipse((S * 0.2, top - S * 0.3, S * 0.8, top + S * 0.2), fill=80)
    gi = Image.new('RGBA', (S, S), (255, 170, 80, 0)); gi.putalpha(glow.filter(ImageFilter.GaussianBlur(S * 0.08))); out.alpha_composite(gi)
    p[:int(top), :, 3] = 0; out.alpha_composite(Image.fromarray(p.astype(np.uint8)))
    d = ImageDraw.Draw(out)
    d.ellipse((S * 0.5 - w / 2, top - eh, S * 0.5 + w / 2, top + eh), fill=waxc + (255,))
    d.line((S * 0.5, top, S * 0.503, top - S * 0.03), fill=(30, 22, 18, 255), width=3)
    fl = sh('flame'); fh = int(S * 0.17); fw = int(fh * 120 / 260); fl = fl.resize((fw, fh), Image.LANCZOS)
    fg = Image.new('RGBA', (S, S), (255, 176, 64, 0)); fm = Image.new('L', (S, S), 0); fm.paste(fl.split()[3], (int(S * 0.5 - fw / 2), int(top - S * 0.02 - fh * 0.9)))
    fg.putalpha(fm.filter(ImageFilter.GaussianBlur(S * 0.03))); out.alpha_composite(fg)
    out.alpha_composite(fl, (int(S * 0.5 - fw / 2), int(top - S * 0.02 - fh * 0.9)))
    out.alpha_composite(holder)
    return out

def plant(t, stage=3):
    out = L(t, 38); out.alpha_composite(sh(f'plant{stage}').resize((S, S), Image.LANCZOS)); return out

PROPS = {'lava': (lava, 1.0), 'candle': (candle, 0.62), 'plant': (plant, 0.78)}

if __name__ == '__main__':
    import sys
    ts = sys.argv[1:] or ['synthwave84', 'forest', 'loveLetter']
    W = Image.new('RGBA', (len(ts) * 3 * 260, 260), (60, 60, 66, 255))
    for i, t in enumerate(ts):
        for j, k in enumerate(PROPS):
            im = PROPS[k][0](t); im.thumbnail((256, 256)); W.alpha_composite(im, ((i * 3 + j) * 260, 2))
    W.convert('RGB').save('/tmp/props.jpg')
