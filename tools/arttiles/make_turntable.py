"""c9 = record player (medium widget): a wooden turntable seen from above with the theme photo as the
record label, chrome tonearm, and the album sleeve leaning beside it with another theme photo as cover art."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter, ImageOps
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, hx
from tiles import font
import spec
from make_widgets import photo, COL, seed, OUT, P, spec_name
from make_board import soft_shadow
from make_clock import torus, circle_mask, body_color
from materials import material

W, H = 1024, 480


def wood_block(w, h, rng, col=(122, 80, 48), r=26):
    m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), r, fill=255)
    b = np.array(_plastic(m, col, bevel=14, gloss=0.35), np.float32)
    g = cv2.GaussianBlur(rng.normal(0, 1, (h, w)).astype(np.float32), (0, 0), sigmaX=60, sigmaY=1.4)
    rings = np.sin(np.linspace(0, 1, h)[:, None] * 40 + g * 9)
    b[..., :3] *= (1 + 0.10 * rings + 0.08 * g * 3)[..., None].clip(0.75, 1.25)
    return Image.fromarray(b.clip(0, 255).astype(np.uint8))


def record(D, label_img, rng, sheen_on=True):
    yy, xx = np.mgrid[0:D, 0:D].astype(np.float32); c = D / 2
    r = np.hypot(xx - c, yy - c) / c; ang = np.arctan2(yy - c, xx - c)
    grooves = 0.5 + 0.5 * np.sin(r * 340)
    sheen = 0.5 + 0.5 * np.cos(2 * ang - 0.9)           # the light catches two opposite wedges
    v = 16 + 10 * grooves + (46 * sheen ** 6 * (r > 0.36) if sheen_on else 0)
    a = cv2.GaussianBlur((r <= 1).astype(np.float32), (0, 0), 0.8)
    rgb = np.dstack([v, v, v + 2])
    out = Image.fromarray(np.dstack([rgb.clip(0, 255), a * 255]).astype(np.uint8), 'RGBA')
    L = int(D * 0.36)
    lab = ImageOps.fit(label_img.convert('RGB'), (L, L), Image.LANCZOS).convert('RGBA'); lab.putalpha(circle_mask(L))
    out.alpha_composite(lab, ((D - L) // 2, (D - L) // 2))
    d = ImageDraw.Draw(out); h = D * 0.018
    d.ellipse((c - h, c - h, c + h, c + h), fill=(210, 210, 214, 255))      # spindle
    return out


def sheen_layer(D):
    """The light on the vinyl stays put while the record turns, so it lives on its own still layer."""
    yy, xx = np.mgrid[0:D, 0:D].astype(np.float32); c = D / 2
    r = np.hypot(xx - c, yy - c) / c; ang = np.arctan2(yy - c, xx - c)
    s = (0.5 + 0.5 * np.cos(2 * ang - 0.9)) ** 6 * (r > 0.37) * (r < 0.995)
    a = (s * 52).clip(0, 255)
    return Image.fromarray(np.dstack([np.full_like(a, 255)] * 3 + [a]).astype(np.uint8), 'RGBA')


def tonearm(col, rng):
    out = Image.new('RGBA', (300, 380), (0, 0, 0, 0))
    base = torus(96, 0.0, (60, 60, 66), gloss=0.9); out.alpha_composite(base, (190, 10))
    d = ImageDraw.Draw(out)
    pts = [(238, 58), (230, 196), (128, 300)]
    for wdt, c in ((16, (90, 90, 96, 255)), (10, tuple(col) + (255,)), (3, (255, 255, 255, 150))):
        d.line(pts, fill=c, width=wdt, joint='curve')
    hm = Image.new('L', (60, 40), 0); ImageDraw.Draw(hm).rounded_rectangle((0, 0, 59, 39), 8, fill=255)
    head = _plastic(hm, (40, 40, 44), bevel=8, gloss=0.8).rotate(38, Image.BICUBIC, expand=True)
    out.alpha_composite(head, (86, 276))
    return out


def turntable(t, layers=False):
    rng = np.random.default_rng(seed(t) + 9); src, m, cap, tile, *_ = spec.S[t]
    acc = hx(COL.get(t, {}).get('acc', 'D8B25A'))
    pics = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f.endswith('.jpg')]
    if not pics: return None
    cover = photo(pics[0]); label = photo(pics[1 % len(pics)])
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    # album sleeve, leaning a little, with the theme name in small caps at the bottom
    sl = 330
    sleeve = ImageOps.fit(cover.convert('RGB'), (sl, sl), Image.LANCZOS).convert('RGBA')
    g = np.array(sleeve, np.float32); yy = np.linspace(0, 1, sl)[:, None]
    g[..., :3] *= (1 - 0.35 * np.clip((yy - 0.62) / 0.38, 0, 1))[..., None]
    sleeve = Image.fromarray(g.clip(0, 255).astype(np.uint8))
    edge = Image.new('L', (sl, sl), 0); ImageDraw.Draw(edge).rectangle((0, 0, sl - 1, sl - 1), outline=90, width=3)
    el = Image.new('RGBA', (sl, sl), (255, 255, 255, 0)); el.putalpha(edge); sleeve.alpha_composite(el)
    sleeve = soft_shadow(sleeve.rotate(-5, Image.BICUBIC, expand=True), op=150, blur=10, off=(8, 12))
    # turntable
    bw, bh = 560, 420
    kind, dcol, _, _ = material(t)
    if kind == 'wood': blk = wood_block(bw, bh, rng, col=dcol)
    else:
        mm = Image.new('L', (bw, bh), 0); ImageDraw.Draw(mm).rounded_rectangle((0, 0, bw - 1, bh - 1), 26, fill=255)
        blk = _plastic(mm, dcol, bevel=14, gloss=0.55, seed=seed(t))
    deck = soft_shadow(blk, op=150, blur=12, off=(8, 14))
    out.alpha_composite(deck, (W - bw - 40 - 20, (H - bh) // 2 - 20))
    ox, oy = W - bw - 40, (H - bh) // 2
    D = 372
    plat = torus(D + 16, 0.0, (150, 150, 158), gloss=0.9)
    out.alpha_composite(plat, (ox + 24, oy + (bh - D - 16) // 2))
    rx, ry = ox + 24 + 8 - 20, oy + (bh - D) // 2 - 20
    if layers:
        recimg = record(D, label, rng, sheen_on=False)
        sh = soft_shadow(recimg, op=110, blur=5, off=(3, 5)); sa = np.array(sh); sa[20:20 + D, 20:20 + D, 3] = np.where(np.array(recimg)[..., 3] > 8, 0, sa[20:20 + D, 20:20 + D, 3])
        out.alpha_composite(Image.fromarray(sa), (rx, ry))       # the record's shadow stays on the base
        spin = Image.new('RGBA', (W, H), (0, 0, 0, 0)); spin.alpha_composite(recimg, (rx + 20, ry + 20))
        base = out; out = Image.new('RGBA', (W, H), (0, 0, 0, 0)); out.alpha_composite(sheen_layer(D), (rx + 20, ry + 20))
    else:
        rec = soft_shadow(record(D, label, rng), op=110, blur=5, off=(3, 5))
        out.alpha_composite(rec, (rx, ry))
    arm = soft_shadow(tonearm(body_color(t), rng), op=110, blur=5, off=(6, 9))
    out.alpha_composite(arm, (ox + bw - 318, oy + 4 - 20))
    # power light in the theme colour
    lx, ly = ox + bw - 46, oy + bh - 44
    gl = Image.new('RGBA', (W, H), (0, 0, 0, 0)); ImageDraw.Draw(gl).ellipse((lx - 18, ly - 18, lx + 18, ly + 18), fill=tuple(acc) + (150,))
    out.alpha_composite(gl.filter(ImageFilter.GaussianBlur(8)))
    ImageDraw.Draw(out).ellipse((lx - 6, ly - 6, lx + 6, ly + 6), fill=tuple(min(255, c + 70) for c in acc) + (255,))
    # sleeve last, overlapping the deck's left edge
    if layers:
        base.alpha_composite(sleeve, (8, (H - sleeve.height) // 2 + 6))
        return base, spin, out, ((rx + 20 + D / 2) / W, (ry + 20 + D / 2) / H)
    out.alpha_composite(sleeve, (8, (H - sleeve.height) // 2 + 6))
    return out


if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        im = turntable(t)
        if im is None: continue
        im.save(os.path.join(OUT, t + '_c9.webp'), 'WEBP', quality=84, method=5)
        base, spin, top, ctr = turntable(t, layers=True)      # live widget: base, turning record, still sheen + arm
        for n, L in ((39, base), (40, spin), (41, top)): L.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=84, method=5)
        print(t, flush=True)
