"""Scrapbook Lock Screen: the theme's real photos, objects and art tile pinned over a blurred copy of its wallpaper.
Saved as Resources/Photos/<theme>_k1.jpg, so the app lists it as the theme's second wallpaper."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
sys.path.insert(0, os.path.dirname(__file__))
import make_widgets as mw
from cutlib import polaroid, drop_shadow, hx

W, H = 720, 1560
CUT = mw.OUT


def tape(w=110, h=30, tilt=0, col=(238, 228, 196, 175)):
    t = Image.new('RGBA', (w, h), col)
    a = np.array(t); rng = np.random.default_rng(w * 7 + h)
    # torn ends
    for x in (0, w - 1):
        for y in range(h):
            if rng.random() < 0.5: a[y, max(0, x - 2):x + 3, 3] = 0
    return Image.fromarray(a).rotate(tilt, resample=Image.BICUBIC, expand=True)


def put(bg, im, cx, cy, w, tilt=0):
    k = w / im.width; im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    if tilt: im = im.rotate(tilt, resample=Image.BICUBIC, expand=True)
    bg.alpha_composite(im, (int(cx - im.width / 2), int(cy - im.height / 2)))
    return im


def load(n):
    p = os.path.join(CUT, n + '.webp')
    return Image.open(p).convert('RGBA') if os.path.exists(p) else None


def backdrop(t):
    wp = mw.photo(t).resize((W, H), Image.LANCZOS)
    b = wp.filter(ImageFilter.GaussianBlur(16))
    b = ImageEnhance.Brightness(b).enhance(0.62)
    acc = hx(mw.COL[t]['acc']) if t in mw.COL else (40, 40, 40)
    tint = Image.new('RGB', (W, H), acc)
    b = Image.blend(b, tint, 0.12)
    a = np.array(b, np.float32)
    a += np.random.default_rng(1).normal(0, 6, a.shape[:2])[..., None]      # film grain
    yy = np.linspace(0, 1, H)[:, None]
    a *= (1 - 0.35 * np.clip((yy - 0.75) / 0.25, 0, 1))[..., None]          # darker foot for the buttons
    return Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA'), wp


def wall_square(wp, band, top=False):
    """A square crop of the wallpaper away from the torn strip, so no photo shows twice."""
    import cv2
    g = np.abs(cv2.Laplacian(np.array(wp.convert('L').filter(ImageFilter.GaussianBlur(2)), np.float32), cv2.CV_32F)); S = 520
    ys = [y for y in range(0, H - S, 40) if (y + S <= band or y >= band + 300)] or [0]
    y = max(ys, key=lambda y: g[y:y + S].mean())
    return wp.crop(((W - S) // 2, y, (W + S) // 2, y + S))


def ticket(t, fname):
    """Admit-one ticket stub in the theme's colours, with its name in the theme's font."""
    pal = [hx(c) for c in mw.COL[t]['pal']] if t in mw.COL else [(30, 30, 30), (200, 200, 200)]
    acc = hx(mw.COL[t]['acc']) if t in mw.COL else (230, 60, 60)
    Wt, Ht = 460, 220
    base = max(pal, key=lambda c: abs(sum(c) - sum(acc)))
    im = Image.new('RGBA', (Wt, Ht), base + (255,)); d = ImageDraw.Draw(im)
    # notched corners and perforation
    for cx, cy in ((0, 0), (Wt, 0), (0, Ht), (Wt, Ht)): d.ellipse((cx - 26, cy - 26, cx + 26, cy + 26), fill=(0, 0, 0, 0))
    for y in range(14, Ht, 20): d.ellipse((Wt - 120 - 4, y - 4, Wt - 120 + 4, y + 4), fill=(0, 0, 0, 0))
    d.rectangle((18, 18, Wt - 140, Ht - 18), outline=acc + (255,), width=3)
    name = mw.spec_name(t).upper()
    f = mw.font(fname, 56)
    while f.getbbox(name)[2] - f.getbbox(name)[0] > Wt - 190 and f.size > 20: f = mw.font(fname, f.size - 4)
    b = f.getbbox(name); d.text(((Wt - 120) / 2 - (b[2] - b[0]) / 2 - b[0], Ht / 2 - (b[3] - b[1]) / 2 - b[1] + 8), name, font=f, fill=acc)
    sm = mw.font('bebas', 26)
    d.text((34, 26), 'ADMIT ONE', font=sm, fill=acc)
    no = f'No. {mw.seed(t) % 9000 + 1000}'
    st = Image.new('RGBA', (Ht, 120), (0, 0, 0, 0)); ImageDraw.Draw(st).text((Ht / 2, 60), no, font=sm, fill=acc, anchor='mm')
    im.alpha_composite(st.rotate(90, expand=True), (Wt - 120, 0))
    a = np.array(im, np.float32); a[..., :3] += np.random.default_rng(2).normal(0, 5, a.shape[:2])[..., None]
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
    return drop_shadow(im, size=512)


def collage(t):
    src, m, cap, tile, lines, fname = mw.spec.S[t]
    rng = np.random.default_rng(mw.seed(t))
    j = lambda a: float(rng.uniform(-a, a))
    bg, wp = backdrop(t)
    ws = [n for n in (f'{t}_w1', f'{t}_w2', f'{t}_w3') if os.path.exists(os.path.join(mw.P, n + '.jpg'))]
    c1, c2, c3 = load(t + '_c1'), load(t + '_c2'), load(t + '_c3')
    # back layer: a strip of the wallpaper itself, like a torn page
    g = np.array(wp.convert('L'), np.float32)
    y0 = max(range(0, H - 300, 40), key=lambda y: g[y:y + 300].std())   # busiest band of the wallpaper
    strip = wp.crop((0, y0, W, y0 + 300)).convert('RGBA')
    sa = np.full((300, W), 255, np.uint8)
    edge = (np.cumsum(rng.normal(0, 2.2, W)) % 14).astype(int)
    for x in range(W): sa[:edge[x] + 4, x] = 0; sa[300 - (13 - edge[x]) - 4:, x] = 0
    strip.putalpha(Image.fromarray(sa))
    put(bg, drop_shadow(strip, size=W), W / 2, 760 + j(20), W * 1.04, -4 + j(2))
    # photos and objects
    font = mw.font('caveat', 46)
    put(bg, polaroid(wall_square(wp, y0), None, None, tilt=0), 205 + j(15), 640 + j(15), 360, -9 + j(3))
    if c1 is not None:
        put(bg, c1, 500 + j(15), 610 + j(15), 400, 6 + j(3))
    if c2 is not None:
        tc = c2.copy(); put(bg, drop_shadow(tc, size=900), W / 2 + j(10), 1040 + j(10), 660, -2 + j(1.5))
        put(bg, tape(130, 34), W / 2 + 200, 900, 130, 18)
        put(bg, tape(130, 34), W / 2 - 230, 1180, 130, -12)
    # bottom row: the theme photo that no object or tile uses yet, and a second-look object if one is left over
    left = [n for n in ws if n not in (src, tile)]
    if left:
        left.sort(key=lambda n: -np.array(mw.photo(n).convert('L'), np.float32).std())
        put(bg, polaroid(mw.photo(left[0]), None, None, tilt=0), 175 + j(10), 1290 + j(10), 270, 8 + j(3))
    put(bg, ticket(t, fname), 520 + j(10), 1295 + j(10), 400, -8 + j(3))
    # handwritten label on tape near the top, under the clock
    if cap:
        lab = Image.new('RGBA', (360, 64), (0, 0, 0, 0)); d = ImageDraw.Draw(lab)
        d.rounded_rectangle((0, 6, 359, 58), 4, fill=(244, 238, 216, 225))
        f = mw.font('caveat', 40); b = f.getbbox(cap)
        d.text(((360 - (b[2] - b[0])) / 2 - b[0], 32 - (b[3] - b[1]) / 2 - b[1]), cap, font=f, fill=(40, 36, 32))
        put(bg, lab, W / 2 + j(40), 455 + j(6), 330, 3 + j(2))
    return bg.convert('RGB')


if __name__ == '__main__':
    ids = sys.argv[1:] or list(mw.spec.S)
    for t in ids:
        collage(t).save(os.path.join(mw.P, t + '_k1.jpg'), quality=86)
        print(t, flush=True)
