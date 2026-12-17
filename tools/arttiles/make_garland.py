"""c8 = photo garland (medium widget): the theme's real photos as instant prints, clipped with wooden pegs
to a sagging twine with tiny glowing bulbs between them. Baked whole, transparent background."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter, ImageOps
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, hx
import spec
from make_widgets import photo, COL, seed, OUT, P
from make_board import soft_shadow

W, H = 1024, 480


def string_y(x, sag=56, top=44):
    u = x / W * 2 - 1
    return top + sag * (1 - u * u)


def instant(im, w, h, tilt, centering):
    """Instant-film print: thin sides, deeper bottom border, a touch of gloss."""
    ph = ImageOps.fit(im.convert('RGB'), (w, h), Image.LANCZOS, centering=centering)
    b, bb = 12, 40
    card = Image.new('RGBA', (w + 2 * b, h + b + bb), (247, 245, 239, 255)); card.paste(ph, (b, b))
    g = np.array(card, np.float32); yy = np.linspace(0, 1, card.height)[:, None]
    g[..., :3] += (18 * np.clip(1 - np.abs(yy - 0.22) / 0.2, 0, 1))[..., None]         # soft gloss band
    card = Image.fromarray(g.clip(0, 255).astype(np.uint8))
    return card.rotate(tilt, Image.BICUBIC, expand=True)


def peg(rng):
    """Wooden clothes peg with a steel spring."""
    m = Image.new('L', (26, 70), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, 25, 69), 5, fill=255)
    wood = np.array(_plastic(m, (196, 156, 104), bevel=6, gloss=0.25), np.float32)
    gr = cv2.GaussianBlur(rng.normal(0, 1, (70, 26)).astype(np.float32), (0, 0), sigmaX=0.8, sigmaY=14)
    wood[..., :3] *= (1 + 0.18 * gr * 3)[..., None].clip(0.75, 1.25)
    p = Image.fromarray(wood.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(p); d.line((13, 2, 13, 68), fill=(120, 86, 52, 160), width=1)
    sm = Image.new('L', (30, 10), 0); ImageDraw.Draw(sm).rounded_rectangle((0, 0, 29, 9), 4, fill=255)
    p2 = Image.new('RGBA', (30, 70), (0, 0, 0, 0)); p2.alpha_composite(p, (2, 0))
    p2.alpha_composite(_plastic(sm, (178, 182, 190), bevel=4, gloss=0.9), (0, 26))
    return p2


def garland(t):
    rng = np.random.default_rng(seed(t) + 8); src, m, cap, tile, *_ = spec.S[t]
    acc = hx(COL.get(t, {}).get('acc', 'FFC060'))
    pics = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f.endswith('.jpg')]
    if src not in pics and os.path.exists(os.path.join(P, src + '.jpg')): pics.append(src)
    if not pics: return None
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    # twine with its shadow
    xs = np.arange(-20, W + 21, 4); pts = [(int(x), int(string_y(x))) for x in xs]
    sh = Image.new('L', (W, H), 0); ImageDraw.Draw(sh).line([(x + 4, y + 10) for x, y in pts], fill=110, width=5)
    shi = Image.new('RGBA', (W, H), (0, 0, 0, 0)); shi.putalpha(sh.filter(ImageFilter.GaussianBlur(5))); out.alpha_composite(shi)
    d = ImageDraw.Draw(out); d.line(pts, fill=(150, 116, 78, 255), width=5)
    for i in range(0, len(pts) - 1, 2):   # twisted fibres
        (x, y) = pts[i]; d.line((x - 3, y - 2, x + 3, y + 2), fill=(108, 80, 52, 255), width=2)
    # prints
    slots = [0.18, 0.5, 0.82]; tilts = [-7, 3, 8]
    cents = [(0.5, 0.45), (0.5, 0.5), (0.5, 0.45)]
    for k, cx in enumerate(slots):
        im = photo(pics[k % len(pics)])
        if t == 'goldRush' and k == 1:   # Money talks: the real bill in the middle
            import fetch; im = Image.open(fetch.path('File:US one dollar bill, obverse, series 2009.jpg')).convert('RGB')
            cents[1] = (0.42, 0.5)
        if k >= len(pics): im = ImageOps.mirror(im)
        card = instant(im, 236, 236, tilts[k] + int(rng.integers(-2, 3)), cents[k])
        card = soft_shadow(card, op=120, blur=7, off=(5, 10))
        x = int(W * cx); y = int(string_y(x))
        out.alpha_composite(card, (x - card.width // 2, y - 20))
        pg = peg(rng).rotate(tilts[k] * 0.6, Image.BICUBIC, expand=True)
        out.alpha_composite(soft_shadow(pg, op=90, blur=3, off=(2, 4)), (x - pg.width // 2 - 20, y - 46))
    # tiny bulbs between the prints
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0)); bulbs = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    gd, bd = ImageDraw.Draw(glow), ImageDraw.Draw(bulbs)
    warm = (255, 214, 140)
    for cx in (0.02, 0.34, 0.66, 0.98):
        for dx in (-0.05, 0.05):
            x = W * (cx + dx); y = string_y(x) + 10
            col = acc if int(x) % 2 else warm
            gd.ellipse((x - 22, y - 22, x + 22, y + 22), fill=col + (120,))
            bd.ellipse((x - 7, y - 9, x + 7, y + 9), fill=tuple(min(255, c + 60) for c in col) + (255,))
            bd.ellipse((x - 3, y - 6, x + 1, y - 2), fill=(255, 255, 255, 230))
            bd.rectangle((x - 3, y - 15, x + 3, y - 8), fill=(70, 70, 76, 255))
    out.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10))); out.alpha_composite(bulbs)
    return out


if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        g = garland(t)
        if g is not None: g.save(os.path.join(OUT, t + '_c8.webp'), 'WEBP', quality=84, method=5)
        print(t, flush=True)
