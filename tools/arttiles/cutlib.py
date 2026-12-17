import os
"""Real-photo cutouts without ML: glow subjects on black, and subjects on plain backgrounds."""
import numpy as np, cv2, math
from PIL import Image, ImageFilter, ImageDraw, ImageOps, ImageEnhance

def up(im, scale):
    if scale == 1: return im
    w, h = im.size; im = im.resize((int(w * scale), int(h * scale)), Image.LANCZOS)
    return im.filter(ImageFilter.UnsharpMask(2, 60, 2))

def lum_cut(im, lo=0.10, hi=0.45, gamma=1.0):
    """Bright subject on dark (fire, neon, lightning, fireworks, galaxies). Alpha from brightness, colour un-darkened."""
    a = np.array(im.convert('RGB'), np.float32) / 255
    v = a.max(axis=2)
    al = np.clip((v - lo) / (hi - lo), 0, 1) ** gamma
    al = cv2.GaussianBlur(al, (0, 0), 0.8)
    rgb = np.clip(a / np.maximum(al[..., None], 0.04), 0, 1)
    return Image.fromarray(np.dstack([rgb, al]).__mul__(255).clip(0, 255).astype(np.uint8), 'RGBA')

def border_color(a):
    b = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
    return np.median(b, axis=0)

def refine_alpha(a, m, feather=1.2, band=5):
    """Closed-form matting in a thin band around the edge; falls back to a soft blur."""
    try:
        from pymatting import estimate_alpha_cf
        k = np.ones((3, 3), np.uint8)
        fg = cv2.erode(m, k, iterations=band); bgk = cv2.dilate(m, k, iterations=band)
        tri = np.full(m.shape, 0.5); tri[fg > 0] = 1; tri[bgk == 0] = 0
        al = estimate_alpha_cf(a.astype(np.float64) / 255, tri)
        al = cv2.GaussianBlur(al.astype(np.float32), (0, 0), 0.6)
        return np.clip(al, 0, 1)
    except Exception as e:
        print('matting fallback', e)
        return cv2.GaussianBlur(m.astype(np.float32), (0, 0), feather)

_AI = []
def ai_alpha(im):
    """Alpha from rembg's isnet model if it is installed and its weights are on disk, else None."""
    if not os.environ.get('PLUGD_AI_CUT'): return None   # opt-in: on these 300px photos it was not a clear win
    try:
        if not _AI:
            from rembg import new_session
            if not os.path.exists(os.path.expanduser('~/.u2net/isnet-general-use.onnx')): _AI.append(None)
            else: _AI.append(new_session('isnet-general-use'))
        if _AI[0] is None: return None
        from rembg import remove
        return np.array(remove(im.convert('RGB'), session=_AI[0], only_mask=True), np.float32) / 255
    except Exception as e:
        print('ai cut off:', e); _AI[:] = [None]; return None

def grab_cut(im, rect=None, iters=6, feather=1.2, keep_largest=True):
    """Subject on a fairly plain background."""
    a = np.array(im.convert('RGB')); H, W = a.shape[:2]
    bg = border_color(a.astype(np.float32))
    dist = np.linalg.norm(a.astype(np.float32) - bg, axis=2)
    mask = np.full((H, W), cv2.GC_PR_BGD, np.uint8)
    mask[dist > 60] = cv2.GC_PR_FGD
    if rect:
        x0, y0, x1, y1 = [int(v * s) for v, s in zip(rect, (W, H, W, H))]
        outside = np.ones((H, W), bool); outside[y0:y1, x0:x1] = False; mask[outside] = cv2.GC_BGD
    else:
        mask[:3] = mask[-3:] = cv2.GC_BGD; mask[:, :3] = mask[:, -3:] = cv2.GC_BGD
    bgm = np.zeros((1, 65), np.float64); fgm = np.zeros((1, 65), np.float64)
    cv2.grabCut(a, mask, None, bgm, fgm, iters, cv2.GC_INIT_WITH_MASK)
    m = np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 1, 0).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    if keep_largest:
        n, lab, st, _ = cv2.connectedComponentsWithStats(m)
        if n > 1:
            keep = [i for i in range(1, n) if st[i, cv2.CC_STAT_AREA] > 0.12 * st[1:, cv2.CC_STAT_AREA].max()]
            m = np.isin(lab, keep).astype(np.uint8)
    # fill holes
    ff = m.copy(); h2 = np.zeros((H + 2, W + 2), np.uint8); cv2.floodFill(ff, h2, (0, 0), 1)
    holes = (1 - ff).astype(np.uint8); n, lab, st, _ = cv2.connectedComponentsWithStats(holes)
    small = [i for i in range(1, n) if st[i, cv2.CC_STAT_AREA] < 0.006 * max(1, m.sum())]
    m = m | np.isin(lab, small).astype(np.uint8)   # only fill pin-holes; keep real gaps see-through
    # smooth jagged steps: blur the hard mask, re-threshold, then matte a thin edge band
    sm = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 2.2) > 0.5
    al = refine_alpha(a, sm.astype(np.uint8), feather)
    ra = ai_alpha(im)   # a real segmentation model when it is installed: cleaner hair, fur, petals and glass
    if ra is not None and 0.04 < (ra > 0.5).mean() < 0.85 and ((ra > 0.5) & sm).sum() > 0.5 * sm.sum():
        al = ra; sm = ra > 0.5
    # subject cut by a photo edge: fade it out on that side instead of a hard straight line
    rows = np.where(sm.any(1))[0]; cols = np.where(sm.any(0))[0]
    if len(rows):
        def fade(n, lo, hi, at_end):
            r = np.ones(n, np.float32); L = max(2, int(0.11 * (hi - lo)))
            if at_end: r[hi - L:] = np.linspace(1, 0, n - (hi - L)) ** 1.4
            else: r[:lo + L] = np.linspace(0, 1, lo + L) ** 1.4
            return r
        t = lambda e: e.mean() > 0.10   # only when a real stretch of the subject is cut by that edge
        if t(sm[-7:].any(0)): al = al * fade(H, rows[0], rows[-1], True)[:, None]
        if t(sm[:7].any(0)): al = al * fade(H, rows[0], rows[-1], False)[:, None]
        if t(sm[:, -7:].any(1)): al = al * fade(W, cols[0], cols[-1], True)[None, :]
        if t(sm[:, :7].any(1)): al = al * fade(W, cols[0], cols[-1], False)[None, :]
    # decontaminate edge colour from background
    af = a.astype(np.float32) / 255; bgf = bg / 255; alc = np.clip(al, 0.05, 1)[..., None]
    fg = np.where(alc < 0.98, np.clip((af - bgf * (1 - alc)) / alc, 0, 1), af)
    return Image.fromarray(np.dstack([fg, al]).__mul__(255).clip(0, 255).astype(np.uint8), 'RGBA')

def trim(im, pad=0.04):
    b = im.split()[3].point(lambda v: 255 if v > 20 else 0).getbbox()
    if not b: return im
    im = im.crop(b); w, h = im.size; p = int(max(w, h) * pad)
    out = Image.new('RGBA', (w + 2 * p, h + 2 * p), (0, 0, 0, 0)); out.paste(im, (p, p)); return out

def drop_shadow(im, blur=0.03, off=0.025, op=0.5, size=512):
    im = trim(im); w, h = im.size; s = size / max(w, h) * 0.86
    im = im.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    w, h = im.size; out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    x, y = (size - w) // 2, (size - h) // 2
    sh = Image.new('RGBA', (size, size), (0, 0, 0, 0)); a = Image.new('L', (size, size), 0)
    a.paste(im.split()[3], (x, y + int(size * off)))
    a = a.filter(ImageFilter.GaussianBlur(size * blur)).point(lambda v: int(v * op)); sh.putalpha(a)
    out = Image.alpha_composite(out, sh); layer = Image.new('RGBA', (size, size), (0, 0, 0, 0)); layer.paste(im, (x, y))
    return Image.alpha_composite(out, layer)

def polaroid(photo, caption=None, font=None, tilt=-6, ink='333333', size=512, tape=True, paper=(250, 248, 242)):
    """Real photo printed as an instant photo, slightly tilted, with handwritten caption and tape."""
    P = 400; ph = ImageOps.fit(photo.convert('RGB'), (P, P), Image.LANCZOS)
    m = 22; bot = 90 if caption else 40
    card = Image.new('RGBA', (P + 2 * m, P + m + bot), paper + (255,))
    # faint paper grain
    g = np.array(card, np.float32); g[..., :3] += np.random.default_rng(3).normal(0, 3, g.shape[:2])[..., None]
    card = Image.fromarray(g.clip(0, 255).astype(np.uint8), 'RGBA')
    card.paste(ph, (m, m))
    d = ImageDraw.Draw(card)
    if caption and font:
        b = font.getbbox(caption); d.text(((card.width - (b[2] - b[0])) / 2 - b[0], P + m + (bot - (b[3] - b[1])) / 2 - b[1] - 4), caption, font=font, fill=tuple(int(ink[i:i+2], 16) for i in (0, 2, 4)))
    if tape:
        t = Image.new('RGBA', (150, 40), (240, 232, 205, 170)); t = t.rotate(-tilt * 0.6 + 4, expand=True)
        card2 = Image.new('RGBA', (card.width, card.height + 20), (0, 0, 0, 0)); card2.paste(card, (0, 20))
        card2.alpha_composite(t, ((card.width - t.width) // 2, 0)); card = card2
    card = card.rotate(tilt, resample=Image.BICUBIC, expand=True)
    return drop_shadow(card, blur=0.025, off=0.02, op=0.55, size=size)

def sticker(cut, border=14, size=512):
    """Die-cut sticker: white border around a cutout."""
    cut = trim(cut, 0.08); a = np.array(cut.split()[3])
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (border * 2 + 1, border * 2 + 1))
    d = cv2.dilate((a > 100).astype(np.uint8) * 255, k); d = cv2.GaussianBlur(d, (0, 0), 1.2)
    base = Image.new('RGBA', cut.size, (255, 255, 255, 0)); base.putalpha(Image.fromarray(d))
    return drop_shadow(Image.alpha_composite(base, cut), size=size)

def ink_cut(im, dark_lum=80):
    """Comic/printed art: the subject is whatever sits inside its black ink outline."""
    a = np.array(im.convert('RGB')); g = cv2.cvtColor(a, cv2.COLOR_RGB2GRAY); H, W = g.shape
    ff = cv2.dilate((g < dark_lum).astype(np.uint8), np.ones((3, 3), np.uint8))
    m2 = np.zeros((H + 2, W + 2), np.uint8)
    for p in [(0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)]:
        if ff[p[1], p[0]] == 0: cv2.floodFill(ff, m2, p, 2)
    fg = (ff != 2).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(fg)
    if n > 1: fg = (lab == 1 + np.argmax(st[1:, cv2.CC_STAT_AREA])).astype(np.uint8)
    fg = (cv2.GaussianBlur(fg.astype(np.float32), (0, 0), 2) > 0.5).astype(np.uint8)
    al = refine_alpha(a, fg)
    return Image.fromarray(np.dstack([a, (al * 255).astype(np.uint8)]), 'RGBA')

def stamp(photo, label, value, font_l, font_v, tilt=5, ink='2B2B2B', size=512, postmark=True):
    """Real photo as a perforated postage stamp, with a wavy ink postmark over one corner."""
    W, H = 380, 470; m = 22; P = (W - 2 * m, H - 2 * m - 46)
    rng = np.random.default_rng(len(label) * 31 + H)
    paper = np.full((H, W, 3), (248, 245, 236), np.float32)
    paper += cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.2)[..., None] * 5
    paper += cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 25)[..., None] * 6
    card = Image.fromarray(paper.clip(0, 255).astype(np.uint8)).convert('RGBA')
    pr = np.array(ImageOps.fit(photo.convert('RGB'), P, Image.LANCZOS), np.float32)   # printed look: soft grain, paper shows in highlights
    pr = pr * 0.94 + 10 + rng.normal(0, 4, pr.shape)
    card.paste(Image.fromarray(pr.clip(0, 255).astype(np.uint8)), (m, m))
    d = ImageDraw.Draw(card); c = tuple(int(ink[i:i+2], 16) for i in (0, 2, 4))
    d.rectangle((m - 1, m - 1, m + P[0], m + P[1]), outline=c + (90,), width=1)
    d.text((m, H - m - 34), label.upper(), font=font_l, fill=c)
    b = font_v.getbbox(value); d.text((W - m - (b[2] - b[0]) - b[0], H - m - 44), value, font=font_v, fill=c)
    # perforations: punch half-circles out of every edge
    a = np.array(card.split()[3]); r = 9; step = 2 * r + 7
    for x in range(r, W, step): cv2.circle(a, (x, 0), r, 0, -1, cv2.LINE_AA); cv2.circle(a, (x, H - 1), r, 0, -1, cv2.LINE_AA)
    for y in range(r, H, step): cv2.circle(a, (0, y), r, 0, -1, cv2.LINE_AA); cv2.circle(a, (W - 1, y), r, 0, -1, cv2.LINE_AA)
    card.putalpha(Image.fromarray(a))
    big = Image.new('RGBA', (W + 160, H + 80), (0, 0, 0, 0)); big.alpha_composite(card, (20, 60))
    if postmark:   # cancellation: ring + wavy lines, semi-transparent ink, overlapping the edge like a real one
        pm = Image.new('RGBA', big.size, (0, 0, 0, 0)); pd = ImageDraw.Draw(pm); cx, cy = W - 60, 110
        pd.ellipse((cx - 70, cy - 70, cx + 70, cy + 70), outline=c + (150,), width=5)
        pd.ellipse((cx - 52, cy - 52, cx + 52, cy + 52), outline=c + (120,), width=2)
        for k in range(5):
            pts = [(cx - 160 + x, cy - 40 + k * 20 + 7 * math.sin(x / 13)) for x in range(0, 150, 3)]
            pd.line(pts, fill=c + (140,), width=4)
        pm = pm.filter(ImageFilter.GaussianBlur(0.6)); pa = np.array(pm, np.float32)
        paper_a = np.zeros(pa.shape[:2], np.float32); paper_a[60:60 + H, 20:20 + W] = np.array(card.split()[3], np.float32) / 255
        broken = np.clip(0.55 + 0.6 * cv2.GaussianBlur(rng.normal(0, 1, pa.shape[:2]).astype(np.float32), (0, 0), 2.0), 0, 1)
        pa[..., 3] *= paper_a * broken                          # ink only lands on the paper, unevenly
        big.alpha_composite(Image.fromarray(pa.clip(0, 255).astype(np.uint8)))
    big = big.rotate(tilt, resample=Image.BICUBIC, expand=True)
    return drop_shadow(big, blur=0.02, off=0.015, op=0.5, size=size)

def pin(photo, rim='1A1A1A', size=512):
    """Real photo printed on a round button badge: curled rim, glossy highlight."""
    D = 440; ph = ImageOps.fit(photo.convert('RGB'), (D, D), Image.LANCZOS)
    yy, xx = np.mgrid[0:D, 0:D] / (D - 1) - 0.5; r = np.sqrt(xx ** 2 + yy ** 2) * 2
    a = np.array(ph, np.float32) / 255
    edge = np.clip((r - 0.86) / 0.14, 0, 1)[..., None]           # rolled rim darkens toward the edge
    a = a * (1 - 0.55 * edge ** 1.5)
    gl = np.exp(-(((xx + 0.18) ** 2) / 0.03 + ((yy + 0.22) ** 2) / 0.012))[..., None]   # soft gloss streak
    a = a + 0.55 * gl * (1 - a)
    rimm = np.clip((r - 0.965) / 0.035, 0, 1)[..., None]; a = a * (1 - rimm) + np.array(hx(rim), np.float32) / 255 * rimm
    al = np.clip((1 - r) * D / 3, 0, 1)
    im = Image.fromarray((np.dstack([a, al]) * 255).clip(0, 255).astype(np.uint8), 'RGBA')
    return drop_shadow(im, blur=0.035, off=0.025, op=0.55, size=size)

def hx(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def _globe_base(W, H, wood, brass, ph, rng):
    """Turned wooden base with brass collar and foot: round shading, wood grain, metal glints, the globe reflected in it."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); cx = W / 2
    def half(y):   # profile: brass collar, flaring wood body, brass foot
        return np.where(y < 382, 128, np.where(y < 482, 128 + (y - 382) / 100 * 52 + 6 * np.sin((y - 382) / 100 * np.pi), 186))
    hw = half(yy); inside = (yy >= 358) & (yy <= 506) & (np.abs(xx - cx) <= hw)
    nx = np.clip((xx - cx) / hw, -1, 1); nz = np.sqrt(1 - nx ** 2)
    light = np.clip(-0.55 * nx + 0.8 * nz, 0, 1)                                   # light from the upper left
    spec = np.exp(-((nx + 0.42) / 0.09) ** 2)                                       # glint stripe
    noise = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 6) * 9
    grain = 0.5 + 0.5 * np.sin(yy * 0.55 + noise + np.sin(xx * 0.03) * 3)
    w = np.array(wood, np.float32) / 255
    woodc = w * (0.78 + 0.22 * grain[..., None]) * (0.35 + 0.8 * light[..., None]) + 0.25 * spec[..., None]
    b = np.array(brass, np.float32) / 255
    brassc = b * (0.3 + 0.9 * light[..., None]) + 0.9 * spec[..., None] + 0.25 * np.exp(-((nx - 0.55) / 0.12) ** 2)[..., None]
    isbrass = (yy < 382) | (yy >= 482)
    col = np.where(isbrass[..., None], brassc, woodc)
    groove = ((np.abs(yy - 382) < 2) | (np.abs(yy - 482) < 2) | (np.abs(yy - 430) < 1.5))
    col = np.where(groove[..., None], col * 0.45, col)
    # the globe's lower colors mirrored, faint, in the polished collar and the varnish
    ref = cv2.resize(np.flipud(ph[-120:, :, :]), (int(2 * 186), 148))
    refl = np.zeros((H, W, 3), np.float32); x0 = int(cx - 186); refl[358:506, x0:x0 + 372] = ref
    k = np.where(isbrass, 0.22, 0.05)[..., None] * nz[..., None]
    col = col * (1 - k) + refl * k
    shade = np.clip((yy - 358) / 26, 0, 1)[..., None]                               # the globe shades the top of the collar
    col = col * (0.55 + 0.45 * shade)
    alpha = cv2.GaussianBlur(inside.astype(np.float32), (0, 0), 0.8)
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), alpha]) * 255).astype(np.uint8), 'RGBA')

def snow_globe(photo, base='5A2E1A', trim_c='D8B25A', size=512, seed=0, snow_n=170, refl=True):
    """Real photo sealed inside a glass snow globe on a wooden base: lens bulge, falling snow, glass glints."""
    from PIL import ImageDraw, ImageFilter
    D = 400; W, H = 460, 520; rng = np.random.default_rng(seed)
    ph = np.array(ImageOps.fit(photo.convert('RGB'), (D, D), Image.LANCZOS), np.float32) / 255
    yy, xx = np.mgrid[0:D, 0:D] / (D - 1) - 0.5; r = np.sqrt(xx ** 2 + yy ** 2) * 2
    k = 1 - 0.28 * np.clip(r, 0, 1) ** 2                                   # lens bulge: center magnified
    sx = ((xx * k + 0.5) * (D - 1)).astype(np.float32); sy = ((yy * k + 0.5) * (D - 1)).astype(np.float32)
    a = cv2.remap(ph, sx, sy, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    a = a * (1 - 0.35 * np.clip((r - 0.7) / 0.3, 0, 1)[..., None] ** 2)     # darker toward the glass edge
    snow = np.zeros((D, D), np.float32)
    for _ in range(snow_n):
        x, y = rng.uniform(0.08, 0.92, 2) * D; rr = rng.uniform(1.2, 3.6)
        cv2.circle(snow, (int(x), int(y)), int(rr), float(rng.uniform(0.6, 1.0)), -1, cv2.LINE_AA)
    snow = cv2.GaussianBlur(snow, (0, 0), 0.8)[..., None]; a = a + snow * (1 - a)
    gl = np.exp(-(((xx + 0.2) ** 2) / 0.02 + ((yy + 0.24) ** 2) / 0.008))[..., None]     # big window glint
    gl2 = np.exp(-(((xx - 0.26) ** 2) / 0.004 + ((yy - 0.18) ** 2) / 0.02))[..., None] * 0.4
    a = a + (0.7 * gl + gl2) * (1 - a)
    fres = np.clip((r - 0.82) / 0.18, 0, 1)[..., None] ** 2                 # glass gets brighter toward its edge
    a = a + 0.38 * fres * (1 - a)
    crest = np.exp(-(((r - 0.93) / 0.025) ** 2))[..., None] * np.clip(-(xx + yy) * 2.2, 0, 1)[..., None]  # hard rim light, top-left
    a = a + 0.85 * crest * (1 - a)
    low = np.exp(-(((xx - 0.12) ** 2) / 0.03 + ((yy - 0.36) ** 2) / 0.003))[..., None] * 0.35      # bounce light near the bottom
    a = a + low * (1 - a)
    rimm = np.clip((r - 0.965) / 0.035, 0, 1)[..., None]; a = a * (1 - 0.6 * rimm) + 0.75 * rimm
    al = np.clip((1 - r) * D / 3, 0, 1)
    globe = Image.fromarray((np.dstack([a, al]) * 255).clip(0, 255).astype(np.uint8), 'RGBA')
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    out.alpha_composite(_globe_base(W, H, hx(base), hx('C9A253'), ph if refl else np.full_like(ph, 0.5), rng))   # real brass, whatever the theme
    out.alpha_composite(globe, (30, 0))
    return drop_shadow(out, blur=0.03, off=0.02, op=0.5, size=size)

def holo_card(photo, title, font_t, font_s, sub='', tilt=-5, size=512, seed=0, num='026/082'):
    """Real photo printed as a foil trading card: rainbow holo border, name bar, stat line."""
    from PIL import ImageDraw
    W, H = 380, 520; yy, xx = np.mgrid[0:H, 0:W] / np.array([H, W])[:, None, None]
    ang = (xx * 0.8 + yy * 1.2) * 6.28 * 1.4 + seed
    holo = np.dstack([0.55 + 0.45 * np.sin(ang), 0.55 + 0.45 * np.sin(ang + 2.1), 0.55 + 0.45 * np.sin(ang + 4.2)])
    holo = holo * 0.75 + 0.25 * np.exp(-((xx - yy * 0.6 - 0.2) ** 2) / 0.01)[..., None]
    card = Image.fromarray((holo.clip(0, 1) * 255).astype(np.uint8), 'RGB').convert('RGBA')
    d = ImageDraw.Draw(card)
    d.rounded_rectangle((14, 14, W - 14, H - 14), 16, fill=(16, 16, 22, 255))
    ph = ImageOps.fit(photo.convert('RGB'), (W - 52, 300), Image.LANCZOS)
    card.paste(ph, (26, 70)); d.rectangle((26, 70, W - 27, 369), outline=(255, 255, 255, 90), width=2)
    d.text((28, 26), title.upper(), font=font_t, fill=(245, 245, 245, 255))
    d.ellipse((W - 62, 24, W - 28, 58), outline=(255, 214, 102, 255), width=3)
    cx, cy = W - 45, 41; d.polygon([(cx + (11 if i % 2 == 0 else 4.5) * math.sin(i * math.pi / 5), cy - (11 if i % 2 == 0 else 4.5) * math.cos(i * math.pi / 5)) for i in range(10)], fill=(255, 214, 102, 255))
    d.text((28, 384), sub.upper(), font=font_s, fill=(200, 200, 210, 255))
    for i in range(5):
        d.rounded_rectangle((28 + i * 34, 430, 56 + i * 34, 446), 4, fill=(255, 214, 102, 255) if i < 4 else (70, 70, 80, 255))
    d.text((W - 28, 470), num, font=font_s, fill=(140, 140, 150, 255), anchor='rs')
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 22, fill=255); card.putalpha(m)
    card = card.rotate(tilt, Image.BICUBIC, expand=True)
    return drop_shadow(card, blur=0.03, off=0.025, op=0.55, size=size)

def _ring_metal(D, r0, r1, base, rng=None):
    """Brushed metal ring between radii r0..r1 (0-1 of D/2), lit from the top-left."""
    yy, xx = np.mgrid[0:D, 0:D] / (D - 1) - 0.5; r = np.sqrt(xx ** 2 + yy ** 2) * 2; th = np.arctan2(yy, xx)
    m = ((r >= r0) & (r <= r1)).astype(np.float32)
    mid = (r - r0) / max(r1 - r0, 1e-3)
    light = 0.62 + 0.38 * np.cos(th + 2.3) * np.cos((mid - 0.5) * 3.0)
    light = light + 0.06 * np.sin(th * 90)
    col = np.array(hx(base), np.float32) / 255 * light[..., None]
    col = col + 0.5 * np.exp(-((mid - 0.3) ** 2) / 0.01)[..., None] * np.clip(np.cos(th + 2.3), 0, 1)[..., None]
    return col.clip(0, 1), m, r, th

def porthole(photo, metal='B08D57', size=512, bolts=8):
    """Real photo seen through a brass ship porthole: thick ring, bolts, glass glare."""
    D = 460; ph = np.array(ImageOps.fit(photo.convert('RGB'), (D, D), Image.LANCZOS), np.float32) / 255
    col, ring, r, th = _ring_metal(D, 0.74, 1.0, metal)
    glass = (r < 0.74).astype(np.float32)
    a = ph * glass[..., None]
    yy, xx = np.mgrid[0:D, 0:D] / (D - 1) - 0.5
    gl = np.clip(1 - np.abs((xx + yy) * 3.2 + 0.6), 0, 1) ** 3 * 0.35
    a = a + (gl * glass)[..., None] * (1 - a)
    a = a * (1 - 0.45 * np.clip((r - 0.6) / 0.14, 0, 1) ** 2 * glass)[..., None]   # inner shadow
    a = a * (1 - ring[..., None]) + col * ring[..., None]
    img = (a * 255).clip(0, 255).astype(np.uint8)
    for i in range(bolts):
        t = i * 2 * math.pi / bolts + math.pi / bolts; cx = int(D / 2 + math.cos(t) * D * 0.435); cy = int(D / 2 + math.sin(t) * D * 0.435)
        cv2.circle(img, (cx + 2, cy + 3), 11, (30, 22, 12), -1, cv2.LINE_AA)
        cv2.circle(img, (cx, cy), 11, tuple(int(c * 0.75) for c in hx(metal)), -1, cv2.LINE_AA)
        cv2.circle(img, (cx - 3, cy - 3), 4, (250, 236, 200), -1, cv2.LINE_AA)
    al = np.clip((1 - r) * D / 3, 0, 1)
    im = Image.fromarray(np.dstack([img, (al * 255).astype(np.uint8)]), 'RGBA')
    return drop_shadow(im, blur=0.035, off=0.025, op=0.55, size=size)

def coin(photo, metal='D4AF37', size=512, label='', font=None):
    """Real photo struck into a gold coin: embossed relief from the photo, reeded rim, lettering."""
    from PIL import ImageDraw
    D = 460; g = np.array(ImageOps.fit(photo.convert('L'), (D, D), Image.LANCZOS), np.float32) / 255
    g = cv2.GaussianBlur(g, (0, 0), 1.2)
    gx = cv2.Sobel(g, cv2.CV_32F, 1, 0, ksize=3); gy = cv2.Sobel(g, cv2.CV_32F, 0, 1, ksize=3)
    relief = np.clip(0.62 + 0.9 * (-gx - gy) * 0.5 + 0.25 * (g - 0.5), 0, 1.2)
    col, ring, r, th = _ring_metal(D, 0.86, 1.0, metal)
    face = (r < 0.86).astype(np.float32)
    base = np.array(hx(metal), np.float32) / 255
    a = base * relief[..., None]
    reed = 0.75 + 0.25 * np.sign(np.sin(th * 120))
    a = a * (1 - ring[..., None]) + (col * reed[..., None]) * ring[..., None]
    rim2 = ((r > 0.8) & (r < 0.86)).astype(np.float32)[..., None]; a = a * (1 - 0.35 * rim2)
    yy, xx = np.mgrid[0:D, 0:D] / (D - 1) - 0.5
    a = a + 0.35 * np.exp(-(((xx + 0.2) ** 2) + ((yy + 0.22) ** 2)) / 0.03)[..., None] * (1 - a)
    al = np.clip((1 - r) * D / 3, 0, 1)
    im = Image.fromarray((np.dstack([a.clip(0, 1), al]) * 255).astype(np.uint8), 'RGBA')
    if label and font:
        d = ImageDraw.Draw(im); n = len(label); R = D * 0.355
        for i, ch in enumerate(label):
            t = math.pi * (1.25 + 0.5 * (i + 0.5) / n); x = D / 2 + R * math.cos(t); y = D / 2 + R * math.sin(t)
            L = Image.new('RGBA', (60, 60)); ImageDraw.Draw(L).text((30, 30), ch, font=font, fill=tuple(int(c * 0.45 * 255) for c in base) + (255,), anchor='mm')
            L = L.rotate(-math.degrees(t) - 90, Image.BICUBIC); im.alpha_composite(L, (int(x - 30), int(y - 30)))
    return drop_shadow(im, blur=0.035, off=0.025, op=0.55, size=size)

def film_strip(photo, size=512, tilt=-8, frames=3):
    """Real photo as a strip of 35mm film frames: sprocket holes, edge print."""
    from PIL import ImageDraw
    fw, fh = 300, 200; W = fw + 80; H = frames * (fh + 16) + 24
    strip = Image.new('RGBA', (W, H), (18, 16, 14, 255)); d = ImageDraw.Draw(strip)
    src = photo.convert('RGB'); sw, sh = src.size
    for i in range(frames):
        cx = 0.3 + 0.2 * i; crop = src.crop((int(sw * (cx - 0.3)), 0, int(sw * (cx + 0.3)) if cx + 0.3 <= 1 else sw, sh))
        fr = ImageOps.fit(crop, (fw, fh), Image.LANCZOS); y = 20 + i * (fh + 16); strip.paste(fr, (40, y))
    for y in range(10, H - 14, 26):
        for x in (12, W - 28): d.rounded_rectangle((x, y, x + 16, y + 14), 3, fill=(240, 236, 228, 0))
    a = np.array(strip); 
    holes = Image.new('L', (W, H), 255); hd = ImageDraw.Draw(holes)
    for y in range(10, H - 14, 26):
        for x in (12, W - 28): hd.rounded_rectangle((x, y, x + 16, y + 14), 3, fill=0)
    strip.putalpha(holes)
    strip = strip.rotate(tilt, Image.BICUBIC, expand=True)
    return drop_shadow(strip, blur=0.03, off=0.025, op=0.55, size=size)

def _bokeh(size, px, seed=0):
    rng = np.random.default_rng(seed); W, H = size
    c = px.mean(0) if len(px) else np.array([120, 120, 130.])
    c = c * (150 / max(c.max(), 1)) if c.max() < 150 else c
    yy = np.linspace(0, 1, H)[:, None, None]
    img = (c * 0.25) * (1 - yy) + (c * 0.6) * yy + np.zeros((H, W, 3))
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert('RGBA')
    lay = Image.new('RGBA', size, (0, 0, 0, 0)); d = ImageDraw.Draw(lay)
    for _ in range(14):
        r = int(rng.uniform(.04, .12) * W); x, y = rng.uniform(0, W), rng.uniform(H * .3, H)
        col = tuple(int(min(255, v * 1.3 + 60)) for v in c) + (int(rng.uniform(40, 110)),)
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    im.alpha_composite(lay.filter(ImageFilter.GaussianBlur(6)))
    return im.convert('RGB')

def pop_out(photo, cut, border=6, radius=18, size=512, top_at=0.42, tilt=0, frame_col=(250, 250, 248), backdrop=None):
    """Pop-out frame: the real photo sits in a rounded frame and its subject breaks out over the top edge."""
    from PIL import ImageDraw
    W, H = photo.size; al = np.array(cut.split()[3])
    ys, xs = np.where(al > 40)
    if not len(ys): return None
    y0, y1 = ys.min(), ys.max(); x0, x1 = xs.min(), xs.max()
    ft = int(y0 + (y1 - y0) * top_at)                         # frame top: subject's upper part pokes out
    fx0, fx1 = max(0, x0 - int(0.12 * W)), min(W, x1 + int(0.12 * W)); fy1 = H
    pad = border + 40; CW, CH = W + 2 * pad, H + 2 * pad
    out = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    fr = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); d = ImageDraw.Draw(fr)
    d.rounded_rectangle((pad + fx0 - border, pad + ft - border, pad + fx1 + border, pad + fy1 + border), radius + border, fill=tuple(frame_col) + (255,))
    m = Image.new('L', (CW, CH), 0); ImageDraw.Draw(m).rounded_rectangle((pad + fx0, pad + ft, pad + fx1, pad + fy1), radius, fill=255)
    ph = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    bgpx = np.array(photo.convert('L'), np.float32)[ft:, fx0:fx1][al[ft:, fx0:fx1] < 40]
    if backdrop is not None and bgpx.size and (bgpx.std() < 32):   # flat studio backdrop: put a real scene behind instead
        bd = ImageOps.fit(backdrop.convert('RGB'), photo.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(2))
        if np.array(bd.convert('L'), np.float32)[ft:, fx0:fx1].std() < 32:   # backdrop flat too: soft bokeh in the subject's colours
            bd = _bokeh(photo.size, np.array(photo.convert('RGB'))[al > 200], seed=int(al.sum()) % 997)
        ph.paste(bd, (pad, pad))
    else:
        ph.paste(photo.convert('RGB'), (pad, pad))
    fr.paste(ph, (0, 0), m)
    # frame shadow
    sh = fr.split()[3].filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.5))
    shl = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); shl.putalpha(sh)
    out.alpha_composite(shl, (0, 10)); out.alpha_composite(fr)
    # the subject on top, only above (and a little into) the frame so the photo inside stays untouched
    c = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); c.paste(cut, (pad, pad))
    # the cut-out matches the framed photo pixel for pixel, so it can be drawn whole; only its shadow
    # is kept to the part outside the frame, or it would darken the photo under the frame's top edge
    csh = np.array(c.split()[3].filter(ImageFilter.GaussianBlur(10)), np.float32) * 0.45
    csh *= np.clip((pad + ft - border - np.arange(CH) + 6) / 12.0, 0, 1)[:, None]
    cs = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); cs.putalpha(Image.fromarray(csh.astype(np.uint8)))
    out.alpha_composite(cs, (0, 8)); out.alpha_composite(c)
    if tilt: out = out.rotate(tilt, Image.BICUBIC, expand=True)
    return drop_shadow(out, blur=0.0, off=0.0, op=0.0, size=size)

def bill_fan(bill, n=5, size=512, spread=11):
    """A fanned stack of real bills, like cash spread in a hand."""
    b = bill.convert('RGBA'); w = 460; b = b.resize((w, int(w * b.height / b.width)), Image.LANCZOS)
    C = 900; out = Image.new('RGBA', (C, C), (0, 0, 0, 0))
    for i in range(n):
        ang = (i - (n - 1) / 2) * spread
        layer = Image.new('RGBA', (C, C), (0, 0, 0, 0)); layer.paste(b, ((C - w) // 2, C // 2 - b.height // 2 - 160))
        sh = layer.split()[3].filter(ImageFilter.GaussianBlur(6)).point(lambda v: int(v * 0.35))
        shl = Image.new('RGBA', (C, C), (0, 0, 0, 0)); shl.putalpha(sh)
        out.alpha_composite(shl.rotate(ang, Image.BICUBIC, center=(C // 2, C // 2 + 120)), (4, 6))
        out.alpha_composite(layer.rotate(ang, Image.BICUBIC, center=(C // 2, C // 2 + 120)))
    return drop_shadow(out, blur=0.03, off=0.02, op=0.45, size=size)

def notebook(photo, caption, font, size=512, tilt=-5, paper=(252, 249, 240), ink='3A3A3A'):
    """Spiral sketchbook page: the photo taped on ruled paper, wire rings along the top, a pencil across."""
    Wp, Hp = 420, 470; P = 330
    pg = Image.new('RGBA', (Wp, Hp + 30), (0, 0, 0, 0)); d = ImageDraw.Draw(pg)
    d.rounded_rectangle((0, 30, Wp - 1, Hp + 29), 10, fill=paper + (255,))
    for y in range(110, Hp + 20, 26): d.line((18, y, Wp - 18, y), fill=(178, 205, 228, 255), width=1)
    d.line((52, 40, 52, Hp + 22), fill=(232, 150, 150, 255), width=2)
    ph = ImageOps.fit(photo.convert('RGB'), (P, int(P * 0.82)), Image.LANCZOS)
    pg.paste(ph, ((Wp - P) // 2 + 8, 78))
    t = Image.new('RGBA', (90, 28), (240, 232, 205, 190))
    pg.alpha_composite(t.rotate(8, expand=True), ((Wp - P) // 2 - 10, 62)); pg.alpha_composite(t.rotate(-10, expand=True), ((Wp + P) // 2 - 60, 62))
    if caption and font:
        b = font.getbbox(caption); d.text(((Wp - (b[2] - b[0])) / 2 + 10 - b[0], 78 + int(P * 0.82) + 16 - b[1]), caption, font=font, fill=hx(ink))
    for x in range(30, Wp - 20, 28):        # wire rings
        d.ellipse((x, 14, x + 16, 48), outline=(120, 120, 128, 255), width=4)
        d.arc((x + 2, 16, x + 14, 46), 200, 320, fill=(235, 235, 240, 255), width=2)
        d.ellipse((x + 4, 38, x + 12, 46), fill=(60, 55, 50, 255))
    # pencil
    pc = Image.new('RGBA', (300, 22), (0, 0, 0, 0)); q = ImageDraw.Draw(pc)
    q.rectangle((30, 2, 260, 20), fill=(245, 196, 40, 255)); q.rectangle((30, 2, 260, 7), fill=(255, 220, 90, 255))
    q.rectangle((260, 2, 290, 20), fill=(232, 120, 130, 255)); q.rectangle((252, 1, 262, 21), fill=(190, 190, 196, 255))
    q.polygon([(30, 2), (0, 11), (30, 20)], fill=(236, 205, 160, 255)); q.polygon([(9, 8), (0, 11), (9, 14)], fill=(50, 50, 50, 255))
    pc = pc.rotate(-24, expand=True, resample=Image.BICUBIC)
    pg2 = Image.new('RGBA', (Wp + 40, Hp + 70), (0, 0, 0, 0)); pg2.alpha_composite(pg, (0, 0))
    pg2.alpha_composite(pc, (Wp - pc.width + 30, Hp - pc.height + 60))
    return drop_shadow(pg2.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.025, off=0.02, op=0.5, size=size)

def gift_tag(photo, caption, font, col=(244, 214, 210), size=512, tilt=8, ink='5B4A5E'):
    """Paper tag on twine: the photo in a notched card with a ringed hole and a bow of string."""
    Wt, Ht = 330, 470
    tg = Image.new('RGBA', (Wt, Ht), (0, 0, 0, 0)); d = ImageDraw.Draw(tg)
    d.polygon([(60, 0), (Wt - 60, 0), (Wt, 60), (Wt, Ht), (0, Ht), (0, 60)], fill=col + (255,))
    g = np.array(tg, np.float32); g[..., :3] += np.random.default_rng(5).normal(0, 3, g.shape[:2])[..., None]
    tg = Image.fromarray(g.clip(0, 255).astype(np.uint8), 'RGBA'); d = ImageDraw.Draw(tg)
    d.ellipse((Wt / 2 - 22, 26, Wt / 2 + 22, 70), fill=(214, 186, 120, 255)); d.ellipse((Wt / 2 - 12, 36, Wt / 2 + 12, 60), fill=(0, 0, 0, 0))
    P = 270; ph = ImageOps.fit(photo.convert('RGB'), (P, P), Image.LANCZOS)
    m = Image.new('L', (P, P), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, P - 1, P - 1), 16, fill=255)
    tg.paste(ph, ((Wt - P) // 2, 96), m)
    if caption and font:
        b = font.getbbox(caption); d.text(((Wt - (b[2] - b[0])) / 2 - b[0], 96 + P + 24 - b[1]), caption, font=font, fill=hx(ink))
    out = Image.new('RGBA', (Wt + 120, Ht + 120), (0, 0, 0, 0)); o = ImageDraw.Draw(out)
    cx, cy = Wt // 2 + 60, 108
    for dx, dy in [(-70, -100), (40, -110), (95, -70), (-110, -60)]:     # twine loops
        o.line((cx, cy, cx + dx, cy + dy), fill=(190, 160, 110, 255), width=5)
    out.alpha_composite(tg, (60, 60))
    o = ImageDraw.Draw(out); o.line((cx, cy, cx - 30, cy - 70), fill=(190, 160, 110, 255), width=5)
    return drop_shadow(out.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.025, off=0.02, op=0.45, size=size)

def slate(photo, caption, font, size=512, tilt=-4):
    """School slate: the chalkboard photo in a wooden frame with a chalk caption and chalk on the ledge."""
    P, f = 380, 30
    W, H = P + 2 * f, int(P * 0.8) + 2 * f + 40
    sl = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(sl)
    rng = np.random.default_rng(9)
    wood = np.zeros((H, W, 3), np.float32) + np.array([150, 98, 52], np.float32)
    wood += (np.sin(np.linspace(0, 40, W) + rng.normal(0, .3, W))[None, :, None] * 14)
    wood += rng.normal(0, 6, (H, W, 1))
    sl = Image.fromarray(wood.clip(0, 255).astype(np.uint8)).convert('RGBA')
    ph = ImageOps.fit(photo.convert('RGB'), (P, int(P * 0.8)), Image.LANCZOS)
    ph = ImageEnhance.Brightness(ph).enhance(0.8)
    sl.paste(ph, (f, f)); d = ImageDraw.Draw(sl)
    d.rectangle((f - 3, f - 3, f + P + 2, f + int(P * 0.8) + 2), outline=(90, 56, 26, 255), width=3)
    if caption and font:
        b = font.getbbox(caption); x = (W - (b[2] - b[0])) / 2 - b[0]; y = f + int(P * 0.8) - (b[3] - b[1]) - 22 - b[1]
        for k in range(3): d.text((x + rng.normal(0, .8), y + rng.normal(0, .8)), caption, font=font, fill=(245, 245, 238, 150))
    ly = f + int(P * 0.8) + 8
    d.rectangle((f, ly, f + P, ly + 14), fill=(120, 76, 38, 255))
    d.rounded_rectangle((f + 40, ly - 6, f + 110, ly + 6), 4, fill=(246, 246, 240, 255))
    d.rounded_rectangle((f + 130, ly - 5, f + 175, ly + 5), 4, fill=(250, 210, 225, 255))
    return drop_shadow(sl.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.025, off=0.02, op=0.5, size=size)

def _barrel(ph, k=0.12):
    """Bulge a photo like a curved CRT tube."""
    a = np.array(ph, np.float32); H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); x = xx / (W - 1) * 2 - 1; y = yy / (H - 1) * 2 - 1
    r2 = x * x + y * y; f = 1 - k * r2 + k * 0.5
    sx = ((x * f + 1) / 2 * (W - 1)).astype(np.float32); sy = ((y * f + 1) / 2 * (H - 1)).astype(np.float32)
    return Image.fromarray(cv2.remap(a, sx, sy, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT).clip(0, 255).astype(np.uint8))

def _screen(ph, w, h, rad, scan=True, glare=True):
    """Glass screen: bulge, scanlines, vignette, glare, rounded tube corners."""
    ph = _barrel(ImageOps.fit(ph.convert('RGB'), (w, h), Image.LANCZOS))
    a = np.array(ph, np.float32) / 255
    if scan: a *= (0.86 + 0.14 * (np.arange(h) % 4 < 2))[:, None, None]
    yy, xx = np.mgrid[0:h, 0:w]; vx = (xx / (w - 1) - .5) * 2; vy = (yy / (h - 1) - .5) * 2
    a *= (1 - 0.38 * np.clip(vx ** 2 * vy ** 2 + 0.18 * (vx ** 4 + vy ** 4), 0, 1))[..., None]
    if glare:
        g = np.exp(-(((vx + 0.35) ** 2) / 0.25 + ((vy + 0.55) ** 2) / 0.05))[..., None]; a = a + 0.32 * g * (1 - a)
    im = Image.fromarray((a * 255).clip(0, 255).astype(np.uint8)).convert('RGBA')
    m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), rad, fill=255); im.putalpha(m)
    return im

def _shade(W, H, base, top=1.18, bot=0.72, noise=3, seed=0):
    """Vertical lit-from-above plastic/wood gradient."""
    rng = np.random.default_rng(seed); g = np.linspace(top, bot, H)[:, None, None]
    a = np.array(base, np.float32)[None, None] * g + rng.normal(0, noise, (H, W, 1))
    return Image.fromarray(np.broadcast_to(a, (H, W, 3)).clip(0, 255).astype(np.uint8)).convert('RGBA')

def crt_tv(photo, body=(120, 74, 40), size=512, tilt=-3, seed=0):
    """Retro wood-grain CRT television with rabbit-ear antenna, knobs and speaker grille, the photo on the tube."""
    W, H, top = 600, 470, 110
    out = Image.new('RGBA', (W, H + top + 30), (0, 0, 0, 0)); d = ImageDraw.Draw(out)
    cx = W * 0.42
    for ang in (-32, 38):                                     # rabbit ears
        r = math.radians(ang); x2 = cx + math.sin(r) * 150; y2 = top + 10 - math.cos(r) * 130
        d.line((cx, top + 14, x2, y2), fill=(70, 70, 76, 255), width=7); d.ellipse((x2 - 8, y2 - 8, x2 + 8, y2 + 8), fill=(40, 40, 44, 255))
    d.ellipse((cx - 34, top - 14, cx + 34, top + 30), fill=(46, 46, 50, 255))
    wood = _shade(W, H, body, seed=seed); a = np.array(wood, np.float32)
    rng = np.random.default_rng(seed + 3)
    a[..., :3] += (np.sin(np.linspace(0, 28, H)[:, None] + np.cumsum(rng.normal(0, .02, W))[None, :]) * 12)[..., None]
    wood = Image.fromarray(a.clip(0, 255).astype(np.uint8)); m = Image.new('L', (W, H), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 38, fill=255); wood.putalpha(m)
    out.alpha_composite(wood, (0, top)); d = ImageDraw.Draw(out)
    sx0, sy0, sw, sh = 34, top + 34, 400, H - 68
    d.rounded_rectangle((sx0 - 14, sy0 - 14, sx0 + sw + 14, sy0 + sh + 14), 46, fill=(28, 26, 24, 255))
    out.alpha_composite(_screen(photo, sw, sh, 42), (sx0, sy0)); d = ImageDraw.Draw(out)
    px0 = sx0 + sw + 34; d.rounded_rectangle((px0 - 8, sy0 - 6, W - 26, sy0 + sh + 6), 16, fill=(52, 44, 36, 255))
    for i, ky in enumerate((sy0 + 52, sy0 + 150)):            # chunky dials
        kx = (px0 - 8 + W - 26) / 2
        d.ellipse((kx - 38, ky - 38, kx + 38, ky + 38), fill=(205, 196, 178, 255)); d.ellipse((kx - 30, ky - 30, kx + 30, ky + 30), fill=(176, 166, 148, 255))
        aa = math.radians(40 + 70 * i); d.line((kx, ky, kx + math.cos(aa) * 26, ky + math.sin(aa) * 26), fill=(60, 52, 44, 255), width=6)
    for j in range(7):
        yy_ = sy0 + 214 + j * 15; d.rounded_rectangle((px0 + 6, yy_, W - 40, yy_ + 6), 3, fill=(24, 20, 18, 255))
    for fx in (60, W - 90): d.rounded_rectangle((fx, top + H - 4, fx + 34, top + H + 24), 6, fill=(40, 30, 24, 255))
    return drop_shadow(out.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)

def handheld(photo, shell=(200, 200, 194), screen_tint=None, size=512, tilt=5):
    """Chunky retro handheld game console with the photo on its screen, d-pad and A/B buttons (no brand)."""
    W, H = 380, 600; im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    body = _shade(W, H, shell, 1.08, 0.86, 2); m = Image.new('L', (W, H), 0)
    md = ImageDraw.Draw(m); md.rounded_rectangle((0, 0, W - 1, H - 1), 26, fill=255)
    md.rectangle((W - 90, H - 90, W, H), fill=0); md.pieslice((W - 180, H - 180, W - 1, H - 1), 0, 90, fill=255)
    body.putalpha(m); im.alpha_composite(body); d = ImageDraw.Draw(im)
    d.rounded_rectangle((28, 34, W - 28, 314), 18, fill=(86, 88, 104, 255))
    d.ellipse((46, 150, 60, 164), fill=(220, 30, 50, 255))
    ph = photo.convert('RGB')
    if screen_tint:
        g = np.array(ImageOps.grayscale(ph), np.float32) / 255; q = np.floor(np.clip(g, 0, .999) * 4) / 3
        lo, hi = np.array(screen_tint[0], np.float32), np.array(screen_tint[1], np.float32)
        ph = Image.fromarray((lo + (hi - lo) * q[..., None]).astype(np.uint8))
    im.alpha_composite(_screen(ph, 230, 210, 8, scan=False), (84, 62)); d = ImageDraw.Draw(im)
    cx, cy = 98, 410                                            # d-pad
    d.rounded_rectangle((cx - 50, cy - 16, cx + 50, cy + 16), 6, fill=(34, 34, 38, 255))
    d.rounded_rectangle((cx - 16, cy - 50, cx + 16, cy + 50), 6, fill=(34, 34, 38, 255))
    d.ellipse((cx - 9, cy - 9, cx + 9, cy + 9), fill=(52, 52, 58, 255))
    for bx, by in ((W - 70, 386), (W - 136, 420)):
        d.ellipse((bx - 30, by - 30, bx + 30, by + 30), fill=(150, 26, 70, 255)); d.ellipse((bx - 22, by - 26, bx + 18, by + 10), fill=(180, 50, 96, 255))
    for sx in (118, 186): d.rounded_rectangle((sx, 500, sx + 52, 512), 6, fill=(120, 120, 128, 255))
    for k in range(6): d.line((W - 110 + k * 14, H - 40, W - 70 + k * 14, H - 80), fill=(140, 140, 134, 255), width=5)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)

def neon_sign(photo, col=(255, 40, 120), size=512, tilt=0):
    """Photo mounted inside a glowing neon tube frame with wall brackets."""
    P, pad = 380, 70; W = H = P + 2 * pad; im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    tube = Image.new('L', (W, H), 0); td = ImageDraw.Draw(tube); bx = (pad - 22, pad - 22, W - pad + 21, H - pad + 21)
    td.rounded_rectangle(bx, 46, outline=255, width=12)
    glow = np.array(tube.filter(ImageFilter.GaussianBlur(22)), np.float32) / 255 * 1.9 + np.array(tube.filter(ImageFilter.GaussianBlur(7)), np.float32) / 255 * 1.4
    g = Image.new('RGBA', (W, H), col + (0,)); g.putalpha(Image.fromarray((np.clip(glow, 0, 1) * 235).astype(np.uint8))); im.alpha_composite(g)
    ph = ImageOps.fit(photo.convert('RGB'), (P, P), Image.LANCZOS).convert('RGBA')
    m = Image.new('L', (P, P), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, P - 1, P - 1), 30, fill=255); ph.putalpha(m)
    im.alpha_composite(ph, (pad, pad))
    core = Image.new('RGBA', (W, H), tuple(int(c * .35 + 255 * .65) for c in col) + (0,)); core.putalpha(tube.filter(ImageFilter.GaussianBlur(1.2)))
    im.alpha_composite(core)
    hl = Image.new('L', (W, H), 0); ImageDraw.Draw(hl).rounded_rectangle((bx[0] - 3, bx[1] - 3, bx[2] - 3, bx[3] - 3), 46, outline=255, width=2)
    hl = Image.fromarray((np.array(hl, np.float32) * (np.array(tube, np.float32) / 255)).astype(np.uint8))   # glass highlight along the tube
    wl = Image.new('RGBA', (W, H), (255, 255, 255, 0)); wl.putalpha(hl.filter(ImageFilter.GaussianBlur(0.8))); im.alpha_composite(wl)
    for x, y in ((W // 2 - 90, pad - 30), (W // 2 + 90, pad - 30), (W // 2 - 90, H - pad + 18), (W // 2 + 90, H - pad + 18)):
        cm = Image.new('L', (20, 26), 0); ImageDraw.Draw(cm).rounded_rectangle((0, 0, 19, 25), 4, fill=255)
        im.alpha_composite(_plastic(cm, (165, 165, 172), bevel=4, gloss=0.8), (x - 10, y - 6))
        sm = Image.new('L', (8, 8), 0); ImageDraw.Draw(sm).ellipse((0, 0, 7, 7), fill=255)
        im.alpha_composite(_plastic(sm, (90, 90, 96), dome=True, gloss=0.6), (x - 4, y + 5))
    im = im.rotate(tilt, resample=Image.BICUBIC, expand=True)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0)); s = size / max(im.size); im = im.resize((int(im.width * s), int(im.height * s)), Image.LANCZOS)
    out.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2)); return out

def smartphone(photo, size=512, tilt=-8, frame=(30, 30, 34)):
    """Modern phone (no brand) showing the photo full screen with a status bar and notification pill."""
    W, H = 330, 660; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    fm = Image.new('L', (W, H), 0); ImageDraw.Draw(fm).rounded_rectangle((0, 0, W - 1, H - 1), 56, fill=255)
    im.alpha_composite(_plastic(fm, (170, 170, 178), bevel=7, gloss=0.9))
    for y0, y1 in ((120, 150), (170, 230), (240, 300)):
        bm = Image.new('L', (8, y1 - y0), 0); ImageDraw.Draw(bm).rounded_rectangle((0, 0, 7, y1 - y0 - 1), 3, fill=255)
        im.alpha_composite(_plastic(bm, (150, 150, 158), bevel=3, gloss=0.7), (0, y0))
    d = ImageDraw.Draw(im); d.rounded_rectangle((6, 6, W - 7, H - 7), 51, fill=frame + (255,))
    ph = ImageOps.fit(photo.convert('RGB'), (W - 30, H - 30), Image.LANCZOS).convert('RGBA')
    m = Image.new('L', ph.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, ph.width - 1, ph.height - 1), 42, fill=255); ph.putalpha(m)
    sh = Image.new('RGBA', ph.size, (0, 0, 0, 0)); sd = ImageDraw.Draw(sh)
    for y in range(90): sd.line((0, y, ph.width, y), fill=(0, 0, 0, int(110 * (1 - y / 90))))
    ph.alpha_composite(sh); im.alpha_composite(ph, (15, 15)); d = ImageDraw.Draw(im)
    d.rounded_rectangle((W // 2 - 52, 30, W // 2 + 52, 60), 15, fill=(0, 0, 0, 255))
    d.rounded_rectangle((40, 38, 72, 50), 4, fill=(255, 255, 255, 230))
    d.rounded_rectangle((W - 74, 37, W - 42, 51), 4, outline=(255, 255, 255, 230), width=2); d.rectangle((W - 71, 40, W - 52, 48), fill=(255, 255, 255, 230))
    d.rounded_rectangle((W // 2 - 60, H - 34, W // 2 + 60, H - 28), 3, fill=(255, 255, 255, 210))
    g = Image.new('RGBA', (W, H), (0, 0, 0, 0)); gd = ImageDraw.Draw(g); gd.polygon([(15, 15), (W * 0.55, 15), (15, H * 0.45)], fill=(255, 255, 255, 26))
    im.alpha_composite(g)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)

def rear_mirror(photo, size=512, tilt=-4):
    """Car rear-view mirror on its stem, the photo as the reflection."""
    W, H, top = 620, 230, 120; im = Image.new('RGBA', (W, H + top), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    sm = Image.new('L', im.size, 0); smd = ImageDraw.Draw(sm); smd.rounded_rectangle((W // 2 - 16, 10, W // 2 + 16, top + 30), 12, fill=255)
    im.alpha_composite(_plastic(sm, (44, 44, 48), bevel=10, gloss=0.4))
    bm = Image.new('L', im.size, 0); ImageDraw.Draw(bm).rounded_rectangle((W // 2 - 50, 0, W // 2 + 50, 26), 10, fill=255)
    im.alpha_composite(_plastic(bm, (34, 34, 38), bevel=8, gloss=0.3))
    hm_ = Image.new('L', (W, H), 0); ImageDraw.Draw(hm_).rounded_rectangle((0, 0, W - 1, H - 1), H // 2, fill=255)
    im.alpha_composite(_plastic(hm_, (32, 32, 36), bevel=20, gloss=0.5), (0, top))
    im_ = Image.new('L', (W - 12, H - 12), 0); ImageDraw.Draw(im_).rounded_rectangle((0, 0, W - 13, H - 13), H // 2 - 6, fill=255)
    im.alpha_composite(_plastic(im_, (120, 120, 128), bevel=6, inset=True, gloss=0.2), (6, top + 6)); d = ImageDraw.Draw(im)
    ph = ImageOps.mirror(ImageOps.fit(photo.convert('RGB'), (W - 40, H - 40), Image.LANCZOS))
    a = np.array(ph, np.float32) / 255; yy, xx = np.mgrid[0:H - 40, 0:W - 40]
    gl = np.clip(1 - np.abs((xx / (W - 40)) - (yy / (H - 40)) * 0.6 - 0.25) * 6, 0, 1)[..., None]; a = a + 0.22 * gl * (1 - a)
    ph = Image.fromarray((a * 255).astype(np.uint8)).convert('RGBA'); m = Image.new('L', ph.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, ph.width - 1, ph.height - 1), (H - 40) // 2, fill=255); ph.putalpha(m)
    im.alpha_composite(ph, (20, top + 20))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.03, op=0.55, size=size)

def _mask_fill(photo, mask, gloss=0.3, edge_dark=0.4):
    """Fill a shape mask with the photo, darker toward the edge and a soft gloss: reads as a curved surface."""
    W, H = mask.size; ph = np.array(ImageOps.fit(photo.convert('RGB'), (W, H), Image.LANCZOS), np.float32) / 255
    m = np.array(mask, np.float32) / 255
    dist = cv2.distanceTransform((m > .5).astype(np.uint8), cv2.DIST_L2, 5); dn = np.clip(dist / (max(W, H) * 0.12), 0, 1)[..., None]
    a = ph * (1 - edge_dark * (1 - dn) ** 2)
    yy, xx = np.mgrid[0:H, 0:W] / max(W, H)
    g = np.exp(-(((xx - 0.33) ** 2) / 0.012 + ((yy - 0.25) ** 2) / 0.006))[..., None]; a = a + gloss * g * (1 - a)
    return Image.fromarray((np.dstack([a, m]) * 255).clip(0, 255).astype(np.uint8), 'RGBA')

def heart_locket(photo, metal=(212, 175, 55), size=512, tilt=-6):
    """Gold heart locket on a chain, open, with the photo inside."""
    W, H = 520, 620; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    cm = Image.new('L', (W, 260), 0); cd = ImageDraw.Draw(cm)
    for k in range(29):                                       # chain links
        x = W / 2 + math.sin(k * .5) * 6; y = k * 8.4 + 4
        cd.ellipse((x - 7, y - 5, x + 7, y + 5), outline=255, width=4) if k % 2 == 0 else cd.line((x, y - 6, x, y + 6), fill=255, width=4)
    im.alpha_composite(_plastic(cm, metal, bevel=2, gloss=0.9)); d = ImageDraw.Draw(im)
    def heart(s):
        t = np.linspace(0, 2 * np.pi, 400); x = 16 * np.sin(t) ** 3; y = -(13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t))
        x = (x + 17) / 34 * s; y = (y + 13.5) / 30 * s
        m = Image.new('L', (s, s), 0); ImageDraw.Draw(m).polygon(list(zip(x, y)), fill=255); return m
    s = 480; hm = heart(s); rim = _plastic(hm, metal, bevel=34, gloss=0.9)
    ra = np.array(rim, np.float32); ra[..., :3] *= (0.88 + 0.22 * np.sin(np.linspace(0, 7, s))[None, :, None]); rim = Image.fromarray(ra.clip(0, 255).astype(np.uint8))
    im.alpha_composite(rim, ((W - s) // 2, 120)); inner = 420; ih = heart(inner)
    im.alpha_composite(_mask_fill(photo, ih, 0.35, 0.35), ((W - inner) // 2, 120 + 30))
    bl = Image.new('L', (36, 40), 0); ImageDraw.Draw(bl).ellipse((2, 2, 33, 37), outline=255, width=7)
    im.alpha_composite(_plastic(bl, metal, bevel=4, gloss=0.9), (int(W / 2 - 18), 232))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def _turned(W, H, half, color, spec=0.9, seed=0):
    """A lathe-turned part (metal cap, base) lit from the upper left: half(y) gives its half width at row y."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); cx = W / 2
    hw = np.maximum(half(yy), 1e-3); inside = np.abs(xx - cx) <= hw
    nx = np.clip((xx - cx) / hw, -1, 1); nz = np.sqrt(1 - nx ** 2)
    light = np.clip(-0.55 * nx + 0.8 * nz, 0, 1)
    c = np.array(color, np.float32) / 255
    col = c * (0.28 + 0.85 * light[..., None]) + spec * np.exp(-((nx + 0.45) / 0.08) ** 2)[..., None] \
        + 0.3 * spec * np.exp(-((nx - 0.6) / 0.1) ** 2)[..., None]
    brush = cv2.GaussianBlur(np.random.default_rng(seed).normal(0, 1, (H, W)).astype(np.float32), (0, 0), sigmaX=0.6, sigmaY=4) * 0.04
    col = col + brush[..., None]
    a = cv2.GaussianBlur(inside.astype(np.float32), (0, 0), 0.7)
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')

def _stud(r, col):
    """One round plastic stud seen from 3/4 above: lit cylinder wall, glossy top with a raised rim."""
    W, H = 2 * r + 4, int(2.2 * r) + 4; yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    c = np.array(col, np.float32) / 255; cx = W / 2; ry = r * 0.42; top = ry + 2; bot = H - ry - 2
    nx = np.clip((xx - cx) / r, -1, 1); wall = (np.abs(xx - cx) <= r) & (yy >= top) & (yy <= bot + ry * np.sqrt(np.clip(1 - nx ** 2, 0, 1)))
    lw = np.clip(-0.5 * nx + 0.75 * np.sqrt(1 - nx ** 2), 0, 1)
    wallc = c * (0.45 + 0.6 * lw[..., None]) + 0.5 * np.exp(-((nx + 0.5) / 0.1) ** 2)[..., None]
    e = ((xx - cx) / r) ** 2 + ((yy - top) / ry) ** 2; cap = e <= 1
    capc = c * (1.05 + 0.15 * np.clip(-(xx - cx) / r - (yy - top) / ry, -1, 1))[..., None]
    capc = capc + 0.55 * np.exp(-(((xx - cx + r * 0.35) / (r * 0.25)) ** 2 + ((yy - top + ry * 0.3) / (ry * 0.3)) ** 2))[..., None]
    rim = (e <= 1) & (e >= 0.72); capc = np.where(rim[..., None], capc * 1.12, capc * 0.97)
    col = np.where(cap[..., None], capc, wallc); a = (wall | cap).astype(np.float32)
    a = cv2.GaussianBlur(a, (0, 0), 0.6)
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')

def toy_brick(photo, col=(214, 40, 40), size=512, tilt=0):
    """2x4 toy building brick in 3/4 view: shaded plastic faces, round glossy studs, the photo printed on the front."""
    W, H, dep = 560, 260, 90; im = Image.new('RGBA', (W + dep, H + dep + 60), (0, 0, 0, 0))
    c = np.array(col, np.float32); oy = 60 + dep
    def face(w, h, a, b, axis):   # gradient plastic face, brightness a -> b along axis
        t = np.linspace(a, b, h if axis == 0 else w, dtype=np.float32)
        g = t[:, None] if axis == 0 else t[None, :]
        arr = np.clip(c[None, None, :] * np.broadcast_to(g, (h, w))[..., None], 0, 255)
        return Image.fromarray(arr.astype(np.uint8), 'RGB').convert('RGBA')
    top = face(W + dep, dep, 1.15, 1.32, 0); m = Image.new('L', top.size, 0)
    ImageDraw.Draw(m).polygon([(0, dep), (dep, 0), (W + dep, 0), (W, dep)], fill=255); top.putalpha(m); im.alpha_composite(top, (0, oy - dep))
    side = face(dep, H + dep, 0.62, 0.45, 0); m = Image.new('L', side.size, 0)
    ImageDraw.Draw(m).polygon([(0, dep), (dep, 0), (dep, H), (0, H + dep)], fill=255); side.putalpha(m); im.alpha_composite(side, (W, oy - dep))
    st = _stud(34, tuple(int(v) for v in c))
    for j in (1, 0):
        for i in range(4):
            fx = 75 + i * 135 + (j + .5) * dep / 2; fy = oy - (j + .5) * dep / 2
            im.alpha_composite(st, (int(fx - st.width / 2), int(fy - st.height + 26)))
    front = face(W, H, 0.98, 0.8, 0)
    ph = ImageOps.fit(photo.convert('RGB'), (W - 30, H - 30), Image.LANCZOS).convert('RGBA')
    gloss = Image.new('L', ph.size, 0); ImageDraw.Draw(gloss).polygon([(0, 0), (ph.width * .55, 0), (ph.width * .3, ph.height), (0, ph.height)], fill=38)
    gl = Image.new('RGBA', ph.size, (255, 255, 255, 0)); gl.putalpha(gloss.filter(ImageFilter.GaussianBlur(20))); ph.alpha_composite(gl)
    front.paste(ph, (15, 15)); d = ImageDraw.Draw(front)
    d.line([(0, 1), (W, 1)], fill=tuple(int(min(255, v * 1.5)) for v in c) + (255,), width=3)       # lit top edge
    d.rectangle((14, 14, W - 15, H - 15), outline=tuple(int(v * 0.55) for v in c) + (255,), width=2)
    im.alpha_composite(front, (0, oy))
    ImageDraw.Draw(im).line([(W, oy), (W + dep, oy - dep)], fill=tuple(int(min(255, v * 1.4)) for v in c) + (255,), width=2)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def comic_panel(photo, word, font, col=(255, 214, 0), size=512, tilt=-5):
    """Comic book panel: thick ink border, halftone dots over the photo and a burst caption."""
    W, H = 460, 420; im = Image.new('RGBA', (W, H), (255, 255, 255, 255))
    ph = ImageEnhance.Color(ImageEnhance.Contrast(ImageOps.fit(photo.convert('RGB'), (W - 36, H - 36), Image.LANCZOS)).enhance(1.35)).enhance(1.5)
    a = np.array(ph, np.float32); yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    dots = ((xx % 10 - 5) ** 2 + (yy % 10 - 5) ** 2 < 6)[..., None]; a = np.where(dots, a * 0.82, a)
    im.paste(Image.fromarray(a.astype(np.uint8)), (18, 18)); d = ImageDraw.Draw(im); d.rectangle((14, 14, W - 15, H - 15), outline=(10, 10, 10, 255), width=8)
    cx, cy, R = W - 120, 100, 92; pts = [(cx + math.cos(k * math.pi / 9) * (R if k % 2 else R * .62), cy + math.sin(k * math.pi / 9) * (R * .8 if k % 2 else R * .5)) for k in range(18)]
    d.polygon(pts, fill=col + (255,), outline=(10, 10, 10, 255)); d.line(pts + [pts[0]], fill=(10, 10, 10, 255), width=5)
    b = font.getbbox(word); d.text((cx - (b[2] - b[0]) / 2 - b[0], cy - (b[3] - b[1]) / 2 - b[1]), word, font=font, fill=(220, 20, 40, 255), stroke_width=3, stroke_fill=(10, 10, 10, 255))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.025, off=0.02, op=0.5, size=size)

def candy_wrapper(photo, size=512, tilt=-14):
    """Wrapped candy: the photo printed on a glossy wrapper with twisted crinkle ends."""
    W, H = 640, 260; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    body = Image.new('L', (380, 220), 0); ImageDraw.Draw(body).rounded_rectangle((0, 0, 379, 219), 110, fill=255)
    for side in (0, 1):
        x0 = 0 if side == 0 else W - 150; tip = x0 if side == 0 else W - 1; base = x0 + 150 if side == 0 else x0
        for k in range(7):
            yy = 30 + k * 33; d.polygon([(base, H / 2 - 14), (tip, yy - 18), (tip, yy + 18)], fill=(240 - k * 8, 60 + k * 18, 70 + k * 10, 255))
        d.polygon([(base - (12 if side == 0 else -12), H / 2 - 26), (base + (14 if side == 0 else -14), H / 2), (base - (12 if side == 0 else -12), H / 2 + 26)], fill=(180, 30, 40, 255))
    im.alpha_composite(_mask_fill(photo, body, 0.55, 0.5), (130, 20))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def ornament(photo, cap=(212, 175, 55), size=512, tilt=8):
    """Glass Christmas bauble with the photo on it, metal cap and hanging loop."""
    D = 440; W, H = D, D + 120; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.arc((W / 2 - 26, 0, W / 2 + 26, 60), 180, 360, fill=cap + (255,), width=6); d.line((W / 2, 30, W / 2, 70), fill=(200, 200, 200, 255), width=3)
    m = Image.new('L', (D, D), 0); ImageDraw.Draw(m).ellipse((0, 0, D - 1, D - 1), fill=255)
    ph = np.array(ImageOps.fit(photo.convert('RGB'), (D, D), Image.LANCZOS), np.float32) / 255
    yy, xx = np.mgrid[0:D, 0:D] / (D - 1) - 0.5; r = np.sqrt(xx ** 2 + yy ** 2) * 2; k = 1 - 0.3 * np.clip(r, 0, 1) ** 2
    ph = cv2.remap(ph, ((xx * k + .5) * (D - 1)).astype(np.float32), ((yy * k + .5) * (D - 1)).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    ball = _mask_fill(Image.fromarray((ph * 255).astype(np.uint8)), m, 0.7, 0.55); im.alpha_composite(ball, (0, 110))
    capim = _shade(120, 56, cap, 1.3, 0.7, 2); cm = Image.new('L', (120, 56), 0); ImageDraw.Draw(cm).rounded_rectangle((0, 0, 119, 55), 10, fill=255); capim.putalpha(cm)
    im.alpha_composite(capim, (W // 2 - 60, 66)); d = ImageDraw.Draw(im)
    for i in range(6): d.line((W / 2 - 50 + i * 20, 70, W / 2 - 50 + i * 20, 118), fill=tuple(int(v * .7) for v in cap) + (255,), width=3)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def lava_lamp(photo, metal=(190, 190, 200), size=512, tilt=0):
    """Lava lamp: the photo glows inside the tapered glass, metal cone cap and base."""
    W, H = 300, 640; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    glass = Image.new('L', (W, H), 0); gd = ImageDraw.Draw(glass); gd.polygon([(W * .32, 90), (W * .68, 90), (W * .86, 440), (W * .14, 440)], fill=255)
    gd.ellipse((W * .14, 400, W * .86, 480), fill=255)
    gm = glass.crop((0, 90, W, 480)); im.alpha_composite(_mask_fill(ImageEnhance.Color(photo.convert('RGB')).enhance(1.4), gm, 0.6, 0.45), (0, 90))
    im.alpha_composite(_turned(W, 100, lambda y: W * (.1 + .09 * y / 96) * (y < 97), metal, seed=1), (0, 0))
    bh = lambda y: np.where(y < 85, W * (.36 - .16 * y / 85), W * (.2 + .26 * np.clip((y - 85) / 80, 0, 1))) * (y < 168)
    im.alpha_composite(_turned(W, 170, bh, metal, seed=2), (0, 466))
    d = ImageDraw.Draw(im); d.line([(W * .2, 466 + 85), (W * .8, 466 + 85)], fill=(70, 70, 80, 120), width=2)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.02, op=0.5, size=size)

def _bevel_frame(W, H, t, base, seed=0, gilt=False):
    """Moulded picture or window frame, t px thick: each rail shaded by its own slope, lit from the upper left."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dl, dr, dt, db = xx, W - 1 - xx, yy, H - 1 - yy
    d = np.minimum(np.minimum(dl, dr), np.minimum(dt, db)); inside = d < t
    side = np.argmin(np.stack([dl, dr, dt, db]), 0)          # which rail
    u = np.clip(d / t, 0, 1)                                   # 0 outer edge .. 1 inner edge
    prof = np.cos(u * np.pi * 2.0) * 0.5 + 0.5                 # two-bead moulding profile
    slope = np.sin(u * np.pi * 2.0)
    face = np.array([0.95, 0.62, 1.2, 0.5])[side]              # left, right, top, bottom light
    light = 0.55 + 0.35 * prof + 0.25 * slope * (face - 0.8)
    light = light * face ** 0.6
    c = np.array(base, np.float32) / 255
    col = c[None, None] * light[..., None]
    rng = np.random.default_rng(seed)
    if gilt:
        col = col + 0.45 * np.clip(light - 0.9, 0, 1)[..., None] * np.array([1, .9, .6])
        col = col * (0.92 + 0.08 * cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.2)[..., None])
    else:
        g = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), sigmaX=8, sigmaY=0.8)
        grain = np.where((side >= 2)[..., None], g[..., None], cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), sigmaX=0.8, sigmaY=8)[..., None])
        col = col * (0.9 + 0.12 * grain)
    a = cv2.GaussianBlur(inside.astype(np.float32), (0, 0), 0.6)
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')

def gilt_frame(photo, metal=(196, 150, 70), mat=(236, 230, 216), size=512, tilt=0, seed=0, wood=False):
    """Moulded gold (or wood) picture frame with a cream mat and inner bevel, the photo as the painting."""
    W, H, t, mt = 470, 560, 54, 34
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    m = Image.new('RGB', (W - 2 * t, H - 2 * t), mat); md = np.array(m, np.float32)
    md += np.random.default_rng(seed).normal(0, 2.5, md.shape); m = Image.fromarray(md.clip(0, 255).astype(np.uint8)).convert('RGBA')
    pw, ph_ = m.width - 2 * mt, m.height - 2 * mt
    ph = ImageOps.fit(photo.convert('RGB'), (pw, ph_), Image.LANCZOS).convert('RGBA')
    sh = Image.new('RGBA', ph.size, (0, 0, 0, 0)); sd = ImageDraw.Draw(sh)
    for k in range(10): sd.rectangle((k, k, ph.width - 1 - k, ph.height - 1 - k), outline=(0, 0, 0, int(60 * (1 - k / 10))))
    ph.alpha_composite(sh)
    d = ImageDraw.Draw(m)
    d.rectangle((mt - 4, mt - 4, mt + pw + 3, mt + ph_ + 3), fill=(255, 252, 244, 255))     # cut bevel of the mat
    d.line((mt - 4, mt + ph_ + 3, mt + pw + 3, mt + ph_ + 3), fill=(205, 198, 182, 255), width=3)
    d.line((mt + pw + 3, mt - 4, mt + pw + 3, mt + ph_ + 3), fill=(205, 198, 182, 255), width=3)
    m.alpha_composite(ph, (mt, mt)); im.alpha_composite(m, (t, t))
    fr = _bevel_frame(W, H, t, metal, seed=seed, gilt=not wood); im.alpha_composite(fr)
    inner = Image.new('RGBA', (W, H), (0, 0, 0, 0)); idr = ImageDraw.Draw(inner)
    for k in range(12): idr.rectangle((t + k, t + k, W - t - 1 - k, H - t - 1 - k), outline=(0, 0, 0, int(80 * (1 - k / 12))))
    im.alpha_composite(inner)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.035, off=0.03, op=0.55, size=size)

def window_view(photo, paint=(244, 242, 236), size=512, tilt=0, seed=0, curtain=None, snow=False):
    """Divided-light window: painted frame and muntins, glass reflection, a sill, optional curtains and snow on the panes."""
    W, H, t = 440, 540, 36; sill = 40
    im = Image.new('RGBA', (W + 40, H + sill), (0, 0, 0, 0))
    gw, gh = W - 2 * t, H - 2 * t
    view = ImageOps.fit(photo.convert('RGB'), (gw, gh), Image.LANCZOS)
    a = np.array(view, np.float32) / 255; yy, xx = np.mgrid[0:gh, 0:gw].astype(np.float32)
    streak = np.exp(-(((xx - yy * 0.6 - gw * 0.1) / (gw * 0.08)) ** 2)) * 0.18 + np.exp(-(((xx - yy * 0.6 - gw * 0.42) / (gw * 0.03)) ** 2)) * 0.12
    a = a + streak[..., None] * (1 - a)
    if snow:
        drift = (yy > gh - 30 - 10 * np.sin(xx / 23)).astype(np.float32)
        a = a * (1 - drift[..., None] * 0.9) + drift[..., None] * 0.95
        rng = np.random.default_rng(seed)
        frost = cv2.GaussianBlur(rng.random((gh, gw)).astype(np.float32), (0, 0), 6)
        edge = np.clip(1 - np.minimum(np.minimum(xx, gw - xx), np.minimum(yy, gh - yy)) / 60, 0, 1)
        a = a + (edge * (0.5 + frost))[..., None] * 0.35 * (1 - a)
    glass = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).convert('RGBA')
    im.alpha_composite(glass, (20 + t, t))
    fr = _bevel_frame(W, H, t, paint, seed=seed); im.alpha_composite(fr, (20, 0))
    d = ImageDraw.Draw(im); mx, my = 20 + W // 2, H // 2; mw = 14
    hi = tuple(min(255, int(c * 1.08)) for c in paint); lo = tuple(int(c * 0.7) for c in paint)
    d.rectangle((mx - mw // 2, t, mx + mw // 2, H - t), fill=paint + (255,)); d.line((mx + mw // 2, t, mx + mw // 2, H - t), fill=lo + (255,), width=3)
    d.line((mx - mw // 2, t, mx - mw // 2, H - t), fill=hi + (255,), width=2)
    d.rectangle((20 + t, my - mw // 2, 20 + W - t, my + mw // 2), fill=paint + (255,)); d.line((20 + t, my + mw // 2, 20 + W - t, my + mw // 2), fill=lo + (255,), width=3)
    d.line((20 + t, my - mw // 2, 20 + W - t, my - mw // 2), fill=hi + (255,), width=2)
    sl = _shade(W + 40, sill, paint, 1.12, 0.72, 1, seed); m = Image.new('L', sl.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W + 39, sill - 1), 6, fill=255)
    sl.putalpha(m); im.alpha_composite(sl, (0, H - 6))
    if curtain:
        for side in (0, 1):
            cw, ch = 120, H + 10; yy, xx = np.mgrid[0:ch, 0:cw].astype(np.float32)
            fold = 0.72 + 0.28 * np.sin(xx / cw * np.pi * 5 + (yy / ch) * 1.2) ** 2
            col = np.array(curtain, np.float32)[None, None] / 255 * fold[..., None]
            taper = (cw * (0.55 + 0.45 * np.abs(yy / ch - 0.62) / 0.62))
            alpha = (xx < taper).astype(np.float32) if side == 0 else (xx > cw - taper).astype(np.float32)
            c_im = Image.fromarray((np.dstack([np.clip(col, 0, 1), cv2.GaussianBlur(alpha, (0, 0), 1)]) * 255).astype(np.uint8), 'RGBA')
            im.alpha_composite(c_im, (0 if side == 0 else W + 40 - cw, 0))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.035, off=0.03, op=0.5, size=size)

def tarot_card(photo, title, font_t, gold=(212, 176, 92), ink=(24, 18, 30), size=512, tilt=-6, seed=0, num='XIII'):
    """Ornate tarot card: dark card stock, gold foil double border with corner stars, arched picture, numeral and title."""
    W, H = 380, 620; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, W - 1, H - 1), 22, fill=ink + (255,))
    rng = np.random.default_rng(seed); tex = np.array(im, np.float32); tex[..., :3] += rng.normal(0, 4, tex[..., :3].shape); im = Image.fromarray(tex.clip(0, 255).astype(np.uint8))
    foil = Image.new('L', (W, H), 0); fd = ImageDraw.Draw(foil)
    fd.rounded_rectangle((14, 14, W - 15, H - 15), 14, outline=255, width=4); fd.rounded_rectangle((24, 24, W - 25, H - 25), 10, outline=255, width=2)
    ax0, ay0, ax1, ay1 = 46, 80, W - 46, H - 120
    ph = ImageOps.fit(photo.convert('RGB'), (ax1 - ax0, ay1 - ay0), Image.LANCZOS).convert('RGBA')
    am = Image.new('L', ph.size, 0); amd = ImageDraw.Draw(am); r = ph.width // 2
    amd.pieslice((0, 0, ph.width - 1, 2 * r), 180, 360, fill=255); amd.rectangle((0, r, ph.width - 1, ph.height - 1), fill=255); ph.putalpha(am)
    im.alpha_composite(ph, (ax0, ay0))
    fd.arc((ax0 - 6, ay0 - 6, ax1 + 6, ay0 + 2 * r + 6), 180, 360, fill=255, width=4)
    fd.line((ax0 - 6, ay0 + r, ax0 - 6, ay1 + 6), fill=255, width=4); fd.line((ax1 + 6, ay0 + r, ax1 + 6, ay1 + 6), fill=255, width=4)
    fd.line((ax0 - 6, ay1 + 6, ax1 + 6, ay1 + 6), fill=255, width=4)
    for cx, cy in ((44, 44), (W - 44, 44), (44, H - 44), (W - 44, H - 44)):
        pts = [(cx + (11 if k % 2 == 0 else 4) * math.cos(k * math.pi / 4 - math.pi / 2), cy + (11 if k % 2 == 0 else 4) * math.sin(k * math.pi / 4 - math.pi / 2)) for k in range(8)]
        fd.polygon(pts, fill=255)
    fnum = font_t.font_variant(size=int(font_t.size * 0.8)) if hasattr(font_t, 'font_variant') else font_t
    fd.text((W / 2, 52), num, font=fnum, fill=255, anchor='mm')
    fd.text((W / 2, H - 70), title.upper(), font=font_t, fill=255, anchor='mm')
    fa = np.array(foil, np.float32) / 255; yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    sheen = 0.75 + 0.35 * np.sin((xx + yy) / 40) ** 2 + 0.25 * np.exp(-(((xx - yy * 0.5 - 60) / 60) ** 2))
    g = np.array(gold, np.float32) / 255 * sheen[..., None]
    fl = Image.fromarray((np.dstack([np.clip(g, 0, 1), fa]) * 255).astype(np.uint8), 'RGBA'); im.alpha_composite(fl)
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)

def laptop(photo, shell=(58, 60, 66), size=512, tilt=0, code=None, font=None, seed=0):
    """Open laptop in 3/4 view: lit screen with the photo (and optional code lines), keyboard deck and trackpad (no brand)."""
    W, Hs, Hb = 600, 380, 150; im = Image.new('RGBA', (W + 40, Hs + Hb + 20), (0, 0, 0, 0))
    lid = Image.new('RGBA', (W, Hs), shell + (255,)); m = Image.new('L', lid.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, Hs - 1), 20, fill=255); lid.putalpha(m)
    sw, sh = W - 40, Hs - 44
    scr = ImageOps.fit(photo.convert('RGB'), (sw, sh), Image.LANCZOS).convert('RGBA')
    if code:
        ov = Image.new('RGBA', scr.size, (0, 0, 0, 0)); od = ImageDraw.Draw(ov)
        od.rectangle((0, 0, int(sw * 0.56), sh), fill=(0, 0, 0, 170))
        rng = np.random.default_rng(seed)
        for i in range(13):
            y = 16 + i * 22; x = 14 + 18 * int(rng.integers(0, 4))
            for j in range(int(rng.integers(1, 4))):
                w = int(rng.integers(30, 110)); c = code[int(rng.integers(0, len(code)))]
                if x + w > sw * 0.54: break
                od.rounded_rectangle((x, y, x + w, y + 9), 4, fill=c + (235,)); x += w + 10
        scr.alpha_composite(ov)
    sm = Image.new('L', scr.size, 0); ImageDraw.Draw(sm).rounded_rectangle((0, 0, sw - 1, sh - 1), 6, fill=255); scr.putalpha(sm)
    lid.alpha_composite(scr, (20, 22))
    g = Image.new('RGBA', lid.size, (0, 0, 0, 0)); ImageDraw.Draw(g).polygon([(20, 22), (W * 0.48, 22), (W * 0.22, Hs - 22), (20, Hs - 22)], fill=(255, 255, 255, 22)); lid.alpha_composite(g)
    ImageDraw.Draw(lid).ellipse((W // 2 - 4, 8, W // 2 + 4, 16), fill=(20, 20, 22, 255))
    im.alpha_composite(lid, (20, 0))
    # base deck as a trapezoid seen from above-front
    base = _shade(W + 40, Hb, tuple(int(min(255, c * 1.35)) for c in shell), 1.18, 0.86, 1, seed)
    bm = Image.new('L', base.size, 0); ImageDraw.Draw(bm).polygon([(20, 0), (W + 20, 0), (W + 39, Hb - 14), (0, Hb - 14)], fill=255)
    ImageDraw.Draw(bm).rounded_rectangle((0, Hb - 24, W + 39, Hb - 1), 10, fill=255); base.putalpha(bm)
    bd = ImageDraw.Draw(base)
    for r in range(5):
        y0 = 10 + r * 17; inset = 44 - r * 4; n = 14
        kw = (W + 40 - 2 * inset) / n
        for k in range(n):
            x0 = inset + k * kw
            bd.rounded_rectangle((x0 + 2, y0, x0 + kw - 3, y0 + 12), 3, fill=tuple(int(c * 0.55) for c in shell) + (255,))
    bd.rounded_rectangle(((W + 40) / 2 - 90, 98, (W + 40) / 2 + 90, Hb - 30), 8, fill=tuple(int(min(255, c * 1.2)) for c in shell) + (255,), outline=tuple(int(c * 0.8) for c in shell) + (255,))
    bd.line((0, Hb - 24, W + 39, Hb - 24), fill=tuple(int(min(255, c * 1.7)) for c in shell) + (255,), width=2)
    im.alpha_composite(base, (0, Hs))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def _plastic(mask, color, bevel=14, gloss=0.35, dome=False, inset=False, seed=0):
    """Light any flat shape as moulded plastic: height from the distance to its edge, normals from that height, lit from the upper left."""
    m = (np.array(mask, np.float32) / 255 > 0.5).astype(np.uint8)
    dist = cv2.distanceTransform(m, cv2.DIST_L2, 5)
    h = np.clip(dist / bevel, 0, 1)
    h = np.sqrt(1 - (1 - h) ** 2) if not dome else np.sqrt(1 - (1 - np.clip(dist / max(dist.max(), 1), 0, 1)) ** 2)
    if inset: h = -h
    h = cv2.GaussianBlur(h.astype(np.float32), (0, 0), 1.0)
    gy, gx = np.gradient(h * bevel)
    n = np.dstack([-gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    L = np.array([-0.5, -0.6, 0.62]); L /= np.linalg.norm(L)
    diff = np.clip((n * L).sum(2), 0, 1)
    Hh = L + np.array([0, 0, 1.0]); Hh /= np.linalg.norm(Hh)
    spec = np.clip((n * Hh).sum(2), 0, 1) ** 40 * gloss
    c = np.array(color, np.float32) / 255
    col = c[None, None] * (0.35 + 0.78 * diff[..., None]) + spec[..., None]
    col = col + np.random.default_rng(seed).normal(0, 0.006, col.shape)
    a = np.array(mask, np.float32) / 255
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')

def _glass_sphere(photo, D, tint=None):
    """The photo wrapped on a glossy glass sphere: bulge, shading, fresnel rim, window highlight, bounce light."""
    ph = np.array(ImageOps.fit(photo.convert('RGB'), (D, D), Image.LANCZOS), np.float32) / 255
    yy, xx = (np.mgrid[0:D, 0:D] / (D - 1) - 0.5) * 2; r = np.sqrt(xx ** 2 + yy ** 2)
    z = np.sqrt(np.clip(1 - r ** 2, 0, 1)); k = 0.55 + 0.45 * z
    ph = cv2.remap(ph, ((xx * k / 2 + .5) * (D - 1)).astype(np.float32), ((yy * k / 2 + .5) * (D - 1)).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    if tint is not None: ph = ph * 0.8 + np.array(tint, np.float32)[None, None] / 255 * 0.2
    L = np.array([-0.45, -0.55, 0.7]); L /= np.linalg.norm(L)
    diff = np.clip(-0.45 * xx - 0.55 * yy + 0.7 * z, 0, 1)
    col = ph * (0.35 + 0.75 * diff[..., None])
    fres = np.clip(1 - z, 0, 1) ** 3
    col = col + fres[..., None] * 0.35 * (1 - col)
    hl = np.exp(-(((xx + 0.38) / 0.16) ** 2 + ((yy + 0.42) / 0.10) ** 2))
    win = ((np.abs(xx + 0.3) < 0.2) & (np.abs(yy + 0.36) < 0.13)).astype(np.float32)
    win = cv2.GaussianBlur(win, (0, 0), D * 0.012) * (z > 0.3)
    col = col + (0.85 * hl + 0.45 * win)[..., None] * (1 - col)
    bounce = np.exp(-(((xx - 0.35) / 0.35) ** 2 + ((yy - 0.72) / 0.14) ** 2)) * 0.25
    col = col + bounce[..., None] * (1 - col)
    a = cv2.GaussianBlur((r <= 1).astype(np.float32), (0, 0), 0.8)
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')

def ornament2(photo, cap=(212, 175, 55), size=512, tilt=8):
    """Glass Christmas bauble: the photo on a glossy sphere, a ridged turned-metal cap and a wire hanger."""
    D = 440; W, H = D, D + 130; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.arc((W / 2 - 24, 2, W / 2 + 24, 58), 190, 350, fill=(205, 205, 210, 255), width=4)
    d.line((W / 2 - 22, 32, W / 2 - 16, 80), fill=(185, 185, 190, 255), width=4); d.line((W / 2 + 22, 32, W / 2 + 16, 80), fill=(185, 185, 190, 255), width=4)
    im.alpha_composite(_glass_sphere(photo, D), (0, 120))
    cw, ch = 110, 62
    def half(y): return 40 + 15 * (y / ch) + 2.5 * (np.sin(y / ch * np.pi * 7) > 0)
    capim = _turned(cw, ch, half, cap, 0.8, 3)
    im.alpha_composite(capim, (W // 2 - cw // 2, 70))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def handheld2(photo, shell=(200, 200, 194), screen_tint=None, size=512, tilt=5, btn=(150, 26, 70)):
    """Retro handheld console moulded in plastic: bevelled shell, recessed screen bezel, domed buttons, cross pad, speaker slots (no brand)."""
    W, H = 380, 600; im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    m = Image.new('L', (W, H), 0); md = ImageDraw.Draw(m); md.rounded_rectangle((0, 0, W - 1, H - 1), 26, fill=255)
    md.rectangle((W - 90, H - 90, W, H), fill=0); md.pieslice((W - 180, H - 180, W - 1, H - 1), 0, 90, fill=255)
    im.alpha_composite(_plastic(m, shell, bevel=18, gloss=0.25))
    def part(box, shape, col, **kw):
        x0, y0, x1, y1 = box; pm = Image.new('L', (x1 - x0 + 1, y1 - y0 + 1), 0); pd = ImageDraw.Draw(pm)
        if shape == 'ell': pd.ellipse((0, 0, pm.width - 1, pm.height - 1), fill=255)
        elif shape == 'rr': pd.rounded_rectangle((0, 0, pm.width - 1, pm.height - 1), kw.pop('rad', 8), fill=255)
        elif shape == 'cross':
            w = pm.width; t = w // 3; pd.rounded_rectangle((0, t, w - 1, 2 * t), 5, fill=255); pd.rounded_rectangle((t, 0, 2 * t, w - 1), 5, fill=255)
        im.alpha_composite(_plastic(pm, col, **kw), (x0, y0))
    part((28, 34, W - 28, 314), 'rr', (86, 88, 104), rad=18, bevel=6, gloss=0.15)
    ph = photo.convert('RGB')
    if screen_tint:
        g = np.array(ImageOps.grayscale(ph), np.float32) / 255; q = np.floor(np.clip(g, 0, .999) * 4) / 3
        lo, hi = np.array(screen_tint[0], np.float32), np.array(screen_tint[1], np.float32)
        ph = Image.fromarray((lo + (hi - lo) * q[..., None]).astype(np.uint8))
    sc = _screen(ph, 230, 210, 8, scan=False); im.alpha_composite(sc, (84, 62))
    d = ImageDraw.Draw(im)
    for k in range(5): d.rectangle((84 - k, 62 - k, 84 + 229 + k, 62 + 209 + k), outline=(30, 30, 40, int(120 * (1 - k / 5))))
    d.ellipse((46, 150, 60, 164), fill=(230, 40, 60, 255)); d.ellipse((49, 152, 54, 157), fill=(255, 150, 160, 255))
    part((52, 368, 52 + 96, 368 + 96), 'cross', (34, 34, 40), bevel=6, gloss=0.3)
    for bx, by in ((W - 70, 386), (W - 136, 420)): part((bx - 30, by - 30, bx + 30, by + 30), 'ell', btn, dome=True, gloss=0.6, bevel=30)
    for sx in (118, 186): part((sx, 498, sx + 52, 512), 'rr', (120, 120, 128), rad=6, bevel=4, gloss=0.2)
    for k in range(6):
        sl = Image.new('L', (W, H), 0); ImageDraw.Draw(sl).line((W - 110 + k * 14, H - 40, W - 70 + k * 14, H - 80), fill=255, width=6)
        im.alpha_composite(_plastic(sl, tuple(int(c * 0.7) for c in shell), bevel=3, inset=True, gloss=0))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)

def crt_tv2(photo, body=(120, 74, 40), size=512, tilt=-3, seed=0, grain=True):
    """Retro CRT television: moulded cabinet with wood grain, recessed bezel, curved glowing tube, domed knobs, grille, chrome antenna."""
    W, H, top = 600, 470, 120
    out = Image.new('RGBA', (W, H + top + 34), (0, 0, 0, 0))
    cx = W * 0.42
    for ang in (-32, 38):
        r = math.radians(ang); x2 = cx + math.sin(r) * 160; y2 = top + 10 - math.cos(r) * 135
        am = Image.new('L', out.size, 0); ImageDraw.Draw(am).line((cx, top + 14, x2, y2), fill=255, width=8)
        out.alpha_composite(_plastic(am, (190, 190, 198), bevel=4, gloss=0.8))
        bm = Image.new('L', out.size, 0); ImageDraw.Draw(bm).ellipse((x2 - 9, y2 - 9, x2 + 9, y2 + 9), fill=255)
        out.alpha_composite(_plastic(bm, (60, 60, 66), dome=True, gloss=0.7))
    hm = Image.new('L', out.size, 0); ImageDraw.Draw(hm).ellipse((cx - 40, top - 18, cx + 40, top + 32), fill=255)
    out.alpha_composite(_plastic(hm, (46, 46, 52), dome=True, gloss=0.5))
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 40, fill=255)
    cab = _plastic(m, body, bevel=22, gloss=0.35, seed=seed); a = np.array(cab, np.float32)
    rng = np.random.default_rng(seed + 3)
    grain_ = np.sin(np.linspace(0, 34, H)[:, None] + np.cumsum(rng.normal(0, .025, W))[None, :] + cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 14) * 3)
    a[..., :3] *= (0.9 + 0.1 * grain_)[..., None] if grain else (0.985 + 0.015 * grain_)[..., None]
    out.alpha_composite(Image.fromarray(a.clip(0, 255).astype(np.uint8)), (0, top))
    sx0, sy0, sw, sh = 36, top + 36, 400, H - 72
    bz = Image.new('L', (sw + 32, sh + 32), 0); ImageDraw.Draw(bz).rounded_rectangle((0, 0, sw + 31, sh + 31), 50, fill=255)
    out.alpha_composite(_plastic(bz, (34, 32, 30), bevel=12, inset=True, gloss=0.2), (sx0 - 16, sy0 - 16))
    tube = _screen(photo, sw, sh, 42); ta = np.array(tube, np.float32)
    yy, xx = np.mgrid[0:sh, 0:sw]; glow = np.exp(-(((xx - sw / 2) / (sw * 0.6)) ** 2 + ((yy - sh / 2) / (sh * 0.6)) ** 2))
    ta[..., :3] = ta[..., :3] * (0.8 + 0.3 * glow[..., None]); out.alpha_composite(Image.fromarray(ta.clip(0, 255).astype(np.uint8)), (sx0, sy0))
    px0 = sx0 + sw + 32
    pn = Image.new('L', (W - 26 - px0, sh + 12), 0); ImageDraw.Draw(pn).rounded_rectangle((0, 0, pn.width - 1, pn.height - 1), 16, fill=255)
    out.alpha_composite(_plastic(pn, (56, 48, 40), bevel=6, inset=True, gloss=0.1), (px0, sy0 - 6))
    kx = px0 + pn.width / 2
    d = ImageDraw.Draw(out)
    for i, ky in enumerate((sy0 + 56, sy0 + 156)):
        km = Image.new('L', (80, 80), 0); ImageDraw.Draw(km).ellipse((0, 0, 79, 79), fill=255)
        out.alpha_composite(_plastic(km, (214, 206, 188), dome=True, gloss=0.6), (int(kx - 40), int(ky - 40)))
        aa = math.radians(40 + 70 * i); d = ImageDraw.Draw(out)
        d.line((kx, ky, kx + math.cos(aa) * 28, ky + math.sin(aa) * 28), fill=(70, 60, 50, 255), width=6)
        for t_ in range(12):
            b = t_ * math.pi / 6; d.line((kx + math.cos(b) * 44, ky + math.sin(b) * 44, kx + math.cos(b) * 50, ky + math.sin(b) * 50), fill=(200, 190, 170, 255), width=2)
    for j in range(7):
        gm = Image.new('L', (pn.width - 28, 8), 0); ImageDraw.Draw(gm).rounded_rectangle((0, 0, gm.width - 1, 7), 3, fill=255)
        out.alpha_composite(_plastic(gm, (20, 16, 14), bevel=3, inset=True, gloss=0), (px0 + 14, sy0 + 220 + j * 15))
    for fx in (60, W - 94):
        fm = Image.new('L', (34, 30), 0); ImageDraw.Draw(fm).rounded_rectangle((0, 0, 33, 29), 6, fill=255)
        out.alpha_composite(_plastic(fm, (40, 30, 24), bevel=5, gloss=0.2), (fx, top + H - 4))
    return drop_shadow(out.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)

def paper_lantern(photo, cap=(30, 26, 24), glow=(255, 190, 120), size=512, tilt=0, seed=0):
    """Glowing round paper lantern: the photo lit from inside through ribbed washi paper, lacquered caps and a cord."""
    W, H = 420, 470; P = 80; out = Image.new('RGBA', (W + 2 * P, H + 150), (0, 0, 0, 0)); d = ImageDraw.Draw(out)
    d.line((P + W / 2, 0, P + W / 2, 80), fill=(150, 30, 30, 255), width=4)
    ph = np.array(ImageOps.fit(photo.convert('RGB'), (W, H), Image.LANCZOS), np.float32) / 255
    yy, xx = (np.mgrid[0:H, 0:W] / np.array([H - 1, W - 1])[:, None, None] - 0.5) * 2
    r = np.sqrt(xx ** 2 + (yy * 1.0) ** 2); z = np.sqrt(np.clip(1 - r ** 2, 0, 1))
    k = 0.82 + 0.18 * z
    ph = cv2.remap(ph, ((xx * k / 2 + .5) * (W - 1)).astype(np.float32), ((yy * k / 2 + .5) * (H - 1)).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    g = np.array(glow, np.float32) / 255
    inner = np.exp(-(xx ** 2 + (yy - 0.1) ** 2) / 0.5)
    col = ph * 0.72 + g * 0.28; col = col * (0.55 + 0.75 * inner[..., None]) + 0.25 * inner[..., None] * g
    rng = np.random.default_rng(seed)
    fib = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.5); col = col * (0.95 + 0.05 * fib[..., None])
    ribs = np.abs(np.sin(np.arcsin(np.clip(yy, -1, 1)) * 9)) ** 30
    col = col * (1 - 0.35 * ribs[..., None])
    col = col * (0.62 + 0.38 * z ** 0.4)[..., None] + 0.12 * g * (1 - z)[..., None]
    a = cv2.GaussianBlur(((xx ** 2 + yy ** 2) <= 1).astype(np.float32), (0, 0), 0.8)
    body = Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')
    halo = Image.new('RGBA', out.size, glow + (0,)); hm = Image.new('L', out.size, 0)
    ImageDraw.Draw(hm).ellipse((P + 10, 90, P + W - 10, 80 + H - 10), fill=150)
    hb = np.array(hm.filter(ImageFilter.GaussianBlur(40)), np.float32); hh, ww = hb.shape
    ey = np.minimum(np.arange(hh), np.arange(hh)[::-1])[:, None]; ex = np.minimum(np.arange(ww), np.arange(ww)[::-1])[None, :]
    hb *= np.clip(np.minimum(ey, ex) / 70.0, 0, 1) ** 1.5             # fade to nothing before the canvas edge: no glow box
    halo.putalpha(Image.fromarray(hb.astype(np.uint8)))
    out.alpha_composite(halo); out.alpha_composite(body, (P, 80))
    cw, ch = 170, 34
    top = _turned(cw, ch, lambda y: 70 + 15 * (y / ch), cap, 0.5, 2); out.alpha_composite(top, (P + W // 2 - cw // 2, 70))
    bot = _turned(cw, ch, lambda y: 85 - 15 * (y / ch), cap, 0.5, 3); out.alpha_composite(bot, (P + W // 2 - cw // 2, 80 + H - 26))
    d = ImageDraw.Draw(out)
    for dx in (-14, 0, 14): d.line((P + W / 2 + dx, 80 + H + 8, P + W / 2 + dx * 1.6, 80 + H + 66), fill=(170, 34, 34, 255), width=3)
    return drop_shadow(out.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.02, op=0.35, size=size)

def mason_jar(photo, lid=(196, 160, 80), size=512, tilt=0, seed=0, sparks=True):
    """Glass mason jar holding the photo like a captured scene: cylinder refraction, glass streaks, thick base, threaded metal lid, glowing specks."""
    W, H = 360, 470; out = Image.new('RGBA', (W, H + 90), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); u = (xx / (W - 1) - .5) * 2
    shoulder = 44; rad = 40
    m = Image.new('L', (W, H), 0); md = ImageDraw.Draw(m); md.rounded_rectangle((0, shoulder - 10, W - 1, H - 1), rad, fill=255)
    md.rounded_rectangle((26, 0, W - 27, shoulder + 30), 30, fill=255)
    ph = np.array(ImageOps.fit(photo.convert('RGB'), (W, H), Image.LANCZOS), np.float32) / 255
    nz = np.sqrt(np.clip(1 - u ** 2, 0, 1)); sx = (np.arcsin(np.clip(u, -1, 1)) / (np.pi / 2) * 0.5 + 0.5) * (W - 1)
    ph = cv2.remap(ph, sx.astype(np.float32), yy, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    col = ph * (0.6 + 0.45 * nz[..., None])
    col = col * 0.88 + 0.12 * np.array([0.75, 0.9, 0.85])
    for c0, w0, s0 in ((-0.62, 0.07, 0.6), (-0.42, 0.025, 0.35), (0.7, 0.05, 0.3)):
        st = np.exp(-((u - c0) / w0) ** 2) * s0; col = col + st[..., None] * (1 - col)
    edge = np.clip(1 - nz, 0, 1) ** 2.5; col = col + edge[..., None] * 0.35 * (1 - col)
    base = np.clip((yy - (H - 36)) / 36, 0, 1); col = col * (1 - 0.3 * base[..., None]) + 0.25 * base[..., None] * np.array([0.7, 0.9, 0.85])
    if sparks:
        rng = np.random.default_rng(seed); sp = np.zeros((H, W), np.float32)
        for _ in range(26):
            x, y = rng.integers(40, W - 40), rng.integers(shoulder + 30, H - 50); sp[y, x] = rng.uniform(0.6, 1)
        sp = cv2.GaussianBlur(sp, (0, 0), 2.2) * 60 + cv2.GaussianBlur(sp, (0, 0), 8) * 120
        col = col + np.clip(sp, 0, 1)[..., None] * np.array([1, 0.85, 0.4]) * (1 - col)
    a = np.array(m, np.float32) / 255
    out.alpha_composite(Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA'), (0, 90))
    lw, lh = W - 40, 86
    def half(y): return lw / 2 - 2 - 4 * (np.sin(y / lh * np.pi * 9) > 0.2) * (y > 18)
    out.alpha_composite(_turned(lw, lh, half, lid, 0.8, seed), (20, 30))
    return drop_shadow(out.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)

def film_strip2(photo, size=512, tilt=-8, frames=3, base=(26, 22, 20)):
    """35mm film strip: frames cut along the photo, translucent base, sprocket holes, edge print and numbers, a gentle curl with a sheen."""
    fw, fh = 300, 200; W = fw + 84; H = frames * (fh + 18) + 30
    strip = Image.new('RGBA', (W, H), base + (236,)); d = ImageDraw.Draw(strip)
    src = photo.convert('RGB'); sw, sh = src.size
    for i in range(frames):
        cx = 0.3 + 0.2 * i; crop = src.crop((int(sw * max(cx - 0.3, 0)), 0, int(sw * min(cx + 0.3, 1)), sh))
        fr = ImageOps.fit(crop, (fw, fh), Image.LANCZOS).convert('RGBA'); y = 24 + i * (fh + 18)
        m = Image.new('L', fr.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, fw - 1, fh - 1), 6, fill=255); fr.putalpha(m)
        strip.alpha_composite(fr, (42, y))
        d.text((W - 16, y + fh - 4), f'{12 + i}', fill=(232, 170, 80, 230), anchor='rs')
        d.text((44, y + fh + 4), f'{12 + i}A  ▸', fill=(232, 170, 80, 200))
    d.text((W / 2, 8), 'SAFETY FILM  5063', fill=(232, 170, 80, 210), anchor='mt')
    holes = Image.new('L', (W, H), 255); hd = ImageDraw.Draw(holes)
    for y in range(12, H - 14, 24):
        for x in (12, W - 28): hd.rounded_rectangle((x, y, x + 16, y + 13), 3, fill=0)
    a = np.array(strip, np.float32); a[..., 3] *= np.array(holes, np.float32) / 255
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    sheen = 0.22 * np.exp(-(((xx - W * 0.3 - (yy - H / 2) * 0.15) / (W * 0.12)) ** 2)) + 0.12 * np.exp(-(((xx - W * 0.78) / (W * 0.05)) ** 2))
    a[..., :3] = a[..., :3] + sheen[..., None] * (255 - a[..., :3])
    curl = np.sin(yy / H * np.pi * 1.4) * 14                   # S-curl: shift rows sideways, darken the turned edge
    a[..., :3] *= (0.86 + 0.14 * np.cos(yy / H * np.pi * 1.4))[..., None]
    mapx = (xx - curl).astype(np.float32); out = cv2.remap(a, mapx, yy, cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
    pad = 20; o2 = np.zeros((H, W + 2 * pad, 4), np.float32); o2[:, pad:pad + W] = out
    mapx = (np.mgrid[0:H, 0:W + 2 * pad][1] - pad + 0).astype(np.float32)
    strip = Image.fromarray(o2.clip(0, 255).astype(np.uint8), 'RGBA')
    return drop_shadow(strip.rotate(tilt, Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.5, size=size)
