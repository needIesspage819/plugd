"""Real-image widgets: c1 = floating real cutout / instant photo, c2 = art tile (real photo + bold type)."""
import os, sys, json, hashlib
import numpy as np
from PIL import Image, ImageDraw, ImageOps, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from tiles import *; from cutlib import *; import spec, fetch
ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
P = os.path.join(ROOT, 'Resources', 'Photos'); OUT = os.path.join(ROOT, 'Resources', 'Cutouts')
COL = json.load(open(os.path.join(os.path.dirname(__file__), 'theme_colors.json')))
def photo(n):
    if n == '$BILL': return Image.open(fetch.path('File:US one dollar bill, obverse, series 2009.jpg')).convert('RGB')
    return Image.open(os.path.join(P, n + '.jpg')).convert('RGB')
def lum(h): r, g, b = hx(h); return (0.3 * r + 0.59 * g + 0.11 * b) / 255
def contrast(a, b):
    la, lb = sorted([lum(a), lum(b)]); return (lb + 0.05) / (la + 0.05)
def text_on(bg, pal, acc):
    for c in [acc] + sorted(pal, key=lambda c: -contrast(c, bg)):
        if contrast(c, bg) >= 3.2: return c
    return 'FFFFFF' if lum(bg) < 0.5 else '111111'
def seed(t): return int(hashlib.md5(t.encode()).hexdigest()[:6], 16)

def make_c1(t):
    src, m, cap, *_ = spec.S[t]; im = photo(src)
    if m == 'pol':
        tilt = [-7, -4, 5, 8, -9, 6][seed(t) % 6]
        return polaroid(im, cap, font('caveat', 50), tilt=tilt)
    big = up(im, 1.7)
    if m == 'lum': return drop_shadow(lum_cut(big), op=0.0)
    c = grab_cut(big)
    return sticker(c) if m == 'stk' else drop_shadow(c)

def rounded(im, r):
    m = Image.new('L', im.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width - 1, im.height - 1), r, fill=255)
    im = im.convert('RGBA'); im.putalpha(m); return im

def make_c2(t, W=900, H=420):
    src, m, cap, tile, lines, fname = spec.S[t]
    c = COL.get(t, dict(pal=['111111', '333333', '777777', 'DDDDDD'], acc='FFFFFF')); pal = c['pal']; acc = c['acc']
    dark = min(pal, key=lum); light = max(pal, key=lum)
    s = seed(t); left = s % 2 == 0
    if tile == '$BILL':   # full-bleed real bill, Money talks
        b = crop(photo(tile), W, H, 0.52, 0.5, 1.7)
        b = grade(b, '1E3A26', 0.35, 1.2, 0.8, 0.9); b = grain(vignette(shade(b, 'left', 0.75, '0B140D'), 0.55), 6)
        tl = text_layer((W, H), lines, fname, 'F3E6BE', (44, 50, 470, 370), 'left', 0.75)
        return rounded(compose(b, tl), int(H * 0.16))
    ph = photo(tile); PS = H
    p = ImageOps.fit(ph, (PS, PS), Image.LANCZOS, centering=(0.5, 0.5))
    p = up(p, 1.0); p = grade(p, None, 0, 1.06, 1.08)
    # panel: theme dark with soft gradient toward accent
    panel = Image.new('RGB', (W, H), hx(dark))
    g = np.linspace(0, 1, W)[None, :, None] * np.ones((H, 1, 1))
    if left: g = g[:, ::-1]
    pa = np.array(panel, np.float32) * (1 - 0.22 * g) + np.array(hx(pal[1] if len(pal) > 1 else dark), np.float32) * 0.22 * g
    panel = Image.fromarray(pa.clip(0, 255).astype(np.uint8))
    px = W - PS if left else 0
    # photo bleeds into panel with a soft edge
    mask = Image.new('L', (PS, PS), 255); md = np.array(mask, np.float32)
    ramp = np.clip(np.linspace(0, 1, PS) / 0.22, 0, 1)
    md *= (ramp[None, ::-1] if not left else ramp[None, :]) if False else 1
    edge = np.ones(PS, np.float32); k = int(PS * 0.25)
    if left: edge[:k] = np.linspace(0, 1, k)
    else: edge[-k:] = np.linspace(1, 0, k)
    mask = Image.fromarray((np.ones((PS, PS)) * edge[None, :] * 255).astype(np.uint8))
    panel.paste(p, (px, 0), mask)
    textc = text_on(dark, pal, acc)
    tx0 = 40 if left else PS - 10; tx1 = W - PS + 30 if left else W - 40
    big = len(lines) == 1
    tl = text_layer((W, H), lines, fname, textc, (tx0, 70 if big else 56, tx1, H - (110 if big else 92)), 'left', 0.55)
    sub = text_layer((W, H), [spec_name(t).upper()], 'bebas', 'FFFFFF' if lum(dark) < 0.5 else '222222', (tx0, H - 72, tx0 + 260, H - 38), 'left', 0.0)
    im = compose(grain(panel, 5, s), tl, sub)
    return rounded(im, int(H * 0.16))

NAMES = {}
def spec_name(t):
    if not NAMES:
        import re
        for f in ('Shared/Theme.swift', 'Shared/ThemePacks.swift'):
            s = open(os.path.join(ROOT, f)).read()
            for m in re.finditer(r'(?:id: |T\()"(\w+)", (?:name: )?"([^"]+)"', s): NAMES[m.group(1)] = m.group(2)
    return NAMES.get(t, t)


def layout_dump(t, W=900, H=420):
    """Photo dump: three real instant photos scattered across the widget."""
    src, m, cap, tile, lines, fname = spec.S[t]
    base = t + '_w'; names = [base + str(i) for i in (1, 2, 3) if os.path.exists(os.path.join(P, base + str(i) + '.jpg'))]
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0)); tilts = [-8, 4, -3]; xs = [0.2, 0.5, 0.8]
    caps = [lines[0].lower() if len(lines) else '', '', ' '.join(lines).lower()]
    for i, n in enumerate(names[:3]):
        pz = polaroid(photo(n), None, None, tilt=tilts[i] + (seed(t) % 5 - 2), tape=(i != 1), size=int(H * 1.0))
        out.alpha_composite(pz, (int(W * xs[i] - pz.width / 2), (H - pz.height) // 2 + [10, -6, 8][i]))
    return out

def layout_behind(t, W=900, H=420):
    """Huge word behind a real cut-out subject (magazine cover trick)."""
    src, m, cap, tile, lines, fname = spec.S[t]
    c = COL.get(t); pal = c['pal']; acc = c['acc']; dark = min(pal, key=lum); light = max(pal, key=lum)
    bg = Image.new('RGB', (W, H), hx(dark)); g = np.linspace(0, 1, H)[:, None, None]
    bga = np.array(bg, np.float32) * (1 - 0.35 * g) + np.array(hx(pal[1]), np.float32) * 0.35 * g
    bg = grain(Image.fromarray(bga.clip(0, 255).astype(np.uint8)), 5, seed(t))
    word = ' '.join(lines).upper() if fname not in ('pacifico', 'caveat', 'serifi') else ' '.join(lines)
    right = seed(t) % 2 == 1
    tl = text_layer((W, H), lines if len(lines) > 1 else [word], fname, text_on(dark, pal, acc),
                    (40, 50, W * 0.62, H - 50) if right else (W * 0.38, 50, W - 40, H - 50), 'left' if right else 'right', 0.4)
    cut = trim(grab_cut(up(photo(src), 1.7)) if m != 'lum' else lum_cut(up(photo(src), 1.7)))
    s = min(H * 0.95 / cut.height, W * 0.5 / cut.width); cut = cut.resize((int(cut.width * s), int(cut.height * s)), Image.LANCZOS)
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0)); a = Image.new('L', (W, H), 0); x = int(W * 0.97 - cut.width) if right else int(W * 0.03)
    a.paste(cut.split()[3], (x + 8, H - cut.height + 14)); sh.putalpha(a.filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.6)))
    im = Image.alpha_composite(Image.alpha_composite(bg.convert('RGBA'), tl), sh); im.alpha_composite(cut, (x, H - cut.height + 6))
    return rounded(im.convert('RGB'), int(H * 0.16))

def layout_full(t, W=900, H=420):
    """Full-bleed real photo, toned to the theme, with big type."""
    src, m, cap, tile, lines, fname = spec.S[t]
    c = COL.get(t); pal = c['pal']; acc = c['acc']; dark = min(pal, key=lum); light = max(pal, key=lum)
    wall = photo(t) if os.path.exists(os.path.join(P, t + '.jpg')) else photo(t + '_p')
    b = crop(wall, W, H, 0.5, 0.78, 1.25)   # lower part of the wallpaper, toned: reads as a print, not a copy
    b = grade(b, dark, 0.18, 1.12, 1.05)
    side = 'left' if seed(t) % 2 else 'right'
    b = vignette(grain(shade(b, side, 0.7, dark), 6, seed(t)), 0.45)
    box = (44, 54, W * 0.6, H - 54) if side == 'left' else (W * 0.4, 54, W - 44, H - 54)
    tl = text_layer((W, H), lines, fname, text_on(dark, pal, acc), box, side, 0.6)
    return rounded(compose(b, tl), int(H * 0.16))

LAYOUT = {}
def pick_layout(t):
    src, m, cap, tile, lines, fname = spec.S[t]
    if tile == '$BILL': return make_c2
    if m in ('grab', 'stk'): return layout_behind if seed(t) % 2 == 0 else make_c2
    return [make_c2, layout_dump, layout_full, make_c2, layout_dump][seed(t) % 5]

if __name__ == '__main__':
    ids = sys.argv[1:] or list(spec.S)
    os.makedirs(OUT, exist_ok=True)
    for t in ids:
        make_c1(t).save(os.path.join(OUT, t + '_c1.webp'), 'WEBP', quality=84, method=5)
        pick_layout(t)(t).save(os.path.join(OUT, t + '_c2.webp'), 'WEBP', quality=84, method=5)
        print(t, flush=True)
