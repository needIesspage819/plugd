"""Shared fish tank art: four shaded tropical fish (shared_fish0..3) and a gravel floor with plants
(shared_tankfloor), all transparent webp. Drawn, not photos: no brand, no known character."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from make_shelf import OUT

S = 4  # supersample


def fish(body, belly, fin, stripe=None, spots=False, long_fins=False, seed=0):
    W, H = 200 * S, 120 * S; rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    cx, cy, rx, ry = 112 * S, 60 * S, 64 * S, 34 * S
    u, v = (xx - cx) / rx, (yy - cy) / ry
    # body: egg shape, nose to the right
    hw = np.where(u < 0, 1 - 0.62 * np.clip(-u, 0, 1) ** 1.6, 1 - 0.08 * u)
    egg = u ** 2 + (v / np.maximum(hw, 0.05)) ** 2
    m_body = (egg < 1).astype(np.float32)
    # tail and fins
    fins = Image.new('L', (W, H), 0); d = ImageDraw.Draw(fins)
    tl = 40 if not long_fins else 62
    tx = 54
    d.polygon([(tx * S, 60 * S), ((tx - tl) * S, (20 if long_fins else 30) * S), ((tx - tl * 0.55) * S, 60 * S), ((tx - tl) * S, (100 if long_fins else 90) * S)], fill=200)
    d.polygon([(84 * S, 34 * S), (100 * S, (4 if long_fins else 14) * S), (136 * S, 28 * S), (140 * S, 34 * S)], fill=180)
    d.polygon([(92 * S, 86 * S), (104 * S, (116 if long_fins else 104) * S), (124 * S, 90 * S)], fill=160)
    d.polygon([(124 * S, 66 * S), (110 * S, 80 * S), (132 * S, 72 * S)], fill=150)
    fins = np.array(fins.filter(ImageFilter.GaussianBlur(S)), np.float32) / 255
    ray = 0.7 + 0.3 * np.sin((np.arctan2(yy - 60 * S, xx - 70 * S)) * 46)
    finc = np.array(fin, np.float32) / 255
    col = np.zeros((H, W, 3), np.float32); a = np.zeros((H, W), np.float32)
    col += fins[..., None] * finc * ray[..., None]; a = np.maximum(a, fins * 0.7)
    # body colour: back darker, belly lighter, rounded shading
    t = np.clip((v + 1) / 2, 0, 1)[..., None]
    bc = np.array(body, np.float32) / 255 * (1 - t) + np.array(belly, np.float32) / 255 * t
    nz = np.sqrt(np.clip(1 - egg, 0, 1))[..., None]
    bc = bc * (0.55 + 0.55 * nz)
    if stripe is not None:
        sc = np.array(stripe, np.float32) / 255
        for s0 in (-0.35, 0.3):
            band = np.clip(1 - np.abs(u - s0 - 0.08 * v) / 0.09, 0, 1)[..., None]
            bc = bc * (1 - band) + sc * (0.6 + 0.4 * nz) * band
    if spots:
        sp = np.zeros((H, W), np.float32)
        for _ in range(18):
            x = rng.uniform(cx - rx * .7, cx + rx * .5); y = rng.uniform(cy - ry * .6, cy + ry * .6)
            cv2.circle(sp, (int(x), int(y)), int(rng.uniform(3, 6) * S), 1, -1)
        sp = cv2.GaussianBlur(sp, (0, 0), S)[..., None]
        bc = bc * (1 - 0.5 * sp) + 0.5 * sp
    # scales shimmer and top gloss
    sc = 0.94 + 0.06 * np.sin(xx / (5 * S)) * np.sin(yy / (5 * S))
    bc = bc * sc[..., None]
    gl = np.exp(-(((u + 0.05) / 0.5) ** 2 + ((v + 0.55) / 0.2) ** 2))[..., None]
    bc = bc + 0.45 * gl * (1 - bc)
    col = col * (1 - m_body[..., None]) + bc * m_body[..., None]; a = np.maximum(a, m_body)
    im = Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')
    d = ImageDraw.Draw(im)
    ex, ey, er = 148 * S, 52 * S, 6 * S
    d.ellipse((ex - er, ey - er, ex + er, ey + er), fill=(250, 250, 245, 255))
    d.ellipse((ex - er * .55 + S, ey - er * .55, ex + er * .55 + S, ey + er * .55), fill=(14, 14, 18, 255))
    d.ellipse((ex - 2 * S + 2 * S, ey - 4 * S, ex + 2 * S + 2 * S, ey), fill=(255, 255, 255, 230))
    d.arc((168 * S, 58 * S, 178 * S, 66 * S), 90, 200, fill=(0, 0, 0, 90), width=S)  # gill line
    im = im.resize((W // S, H // S), Image.LANCZOS)
    return im


def floor(W=600, H=170, seed=3, plants=True):
    rng = np.random.default_rng(seed)
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    # plants at the back
    pl = Image.new('RGBA', (W, H), (0, 0, 0, 0)); pd = ImageDraw.Draw(pl)
    for k in range(26 if plants else 0):
        x0 = rng.uniform(10, W - 10); h = rng.uniform(60, 160); g = rng.uniform(0.5, 1)
        base = (int(20 + 40 * g), int(80 + 70 * g), int(34 + 30 * g))
        if rng.random() < 0.18: base = (int(150 + 50 * g), int(50 + 20 * g), int(40 + 20 * g))   # a red stem plant
        elif rng.random() < 0.3: base = (int(60 + 40 * g), int(120 + 50 * g), int(30 + 10 * g))
        for b in range(rng.integers(3, 7)):
            ang = rng.uniform(-0.5, 0.5); hh = h * rng.uniform(0.6, 1)
            pts = []
            for i in range(12):
                tt = i / 11; x = x0 + np.sin(ang + tt * 1.4) * hh * 0.25 * tt; y = H - 30 - hh * tt
                pts.append((x, y))
            wdt = rng.uniform(5, 10)
            for i in range(11):
                (xa, ya), (xb, yb) = pts[i], pts[i + 1]; ww = wdt * (1 - i / 12)
                shade = 0.7 + 0.3 * (i / 11)
                pd.line([(xa, ya), (xb, yb)], fill=(int(base[0] * shade), int(base[1] * shade), int(base[2] * shade), 235), width=max(1, int(ww)))
    pl = pl.filter(ImageFilter.GaussianBlur(0.6))
    if plants: im.alpha_composite(pl)
    # gravel bed
    gh = 46; gy = H - gh
    yy, xx = np.mgrid[0:gh, 0:W].astype(np.float32)
    top = 8 + 5 * np.sin(xx / 70) + 3 * np.sin(xx / 23 + 1)
    m = (yy > top).astype(np.float32)
    base = np.array([196, 176, 140], np.float32) / 255
    n = cv2.GaussianBlur(rng.normal(0, 1, (gh, W)).astype(np.float32), (0, 0), 1.2)
    col = base[None, None] * (0.75 + 0.18 * n[..., None]) * (0.75 + 0.35 * np.clip((yy - top) / 30, 0, 1))[..., None]
    gimg = Image.fromarray((np.dstack([np.clip(col, 0, 1), m]) * 255).astype(np.uint8), 'RGBA')
    gd = ImageDraw.Draw(gimg)
    for _ in range(700):
        x = rng.uniform(0, W); y = rng.uniform(10, gh); r = rng.uniform(1.5, 4.2)
        if y < top[0, int(min(W - 1, x))] + 2: continue
        c = rng.choice([[222, 210, 186], [150, 130, 104], [110, 100, 92], [236, 228, 214], [176, 150, 116]])
        gd.ellipse((x - r, y - r * .75, x + r, y + r * .75), fill=(*[int(v) for v in c], 255))
        gd.ellipse((x - r * .5, y - r * .6, x, y - r * .1), fill=(255, 255, 255, 70))
    im.alpha_composite(gimg, (0, gy))
    # a stone
    st = Image.new('RGBA', (W, H), (0, 0, 0, 0)); sd = ImageDraw.Draw(st)
    sw, sh = int(W * .2), 52; yy2, xx2 = np.mgrid[0:sh, 0:sw].astype(np.float32)
    uu, vv = (xx2 / sw - .5) * 2, (yy2 / sh - .6) * 1.7
    rr = uu ** 2 + vv ** 2; m2 = (rr < 1).astype(np.float32) * (yy2 < sh - 8)
    nz2 = np.sqrt(np.clip(1 - rr, 0, 1)); lt = np.clip(0.45 + 0.6 * nz2 - 0.35 * uu - 0.45 * vv, 0.2, 1.2)
    tex = 0.9 + 0.1 * cv2.GaussianBlur(rng.normal(0, 1, (sh, sw)).astype(np.float32), (0, 0), 1.5)
    sc = np.array([112, 108, 104], np.float32) / 255 * (lt * tex)[..., None]
    stone = Image.fromarray((np.dstack([np.clip(sc, 0, 1), cv2.GaussianBlur(m2, (0, 0), 0.8)]) * 255).astype(np.uint8), 'RGBA')
    im.alpha_composite(stone, (int(W * .66), H - 70))
    return im


if __name__ == '__main__':
    kinds = [dict(body=(240, 110, 20), belly=(255, 190, 90), fin=(255, 140, 50), stripe=(250, 250, 245)),
             dict(body=(30, 90, 210), belly=(120, 200, 255), fin=(255, 214, 40), long_fins=True),
             dict(body=(200, 30, 60), belly=(255, 120, 140), fin=(220, 60, 100), long_fins=True, spots=True),
             dict(body=(60, 60, 70), belly=(210, 210, 214), fin=(240, 230, 120), stripe=(250, 220, 40))]
    for i, k in enumerate(kinds):
        fish(seed=i, **k).save(os.path.join(OUT, f'shared_fish{i}.webp'), 'WEBP', quality=90, method=5)
    floor().save(os.path.join(OUT, 'shared_tankfloor.webp'), 'WEBP', quality=88, method=5)
    print('ok')
