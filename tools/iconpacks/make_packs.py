"""Builds Plugd's per-theme icon packs: every app glyph rebuilt from the theme's own material.

Each style is a different construction, not a recolor:
  lights  - glyph traced as a wire with glowing bulbs along it (Christmas)
  neon    - glyph traced as a glowing glass tube
  chrome  - glyph outline embossed in polished metal
  comic   - thick ink outline, halftone fill, hard drop shadow
  pixel   - glyph rebuilt from bevelled blocks
  chalk   - glyph sketched in rough chalk strokes on slate
  stitch  - glyph cut from felt, sewn on with a dashed stitch
Run: python3 tools/iconpacks/make_packs.py [theme ...]   (needs numpy, opencv-python-headless, Pillow)
"""
import os, sys, math, random, glob
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GLYPHS = os.path.join(ROOT, 'Resources', 'Glyphs')
OUT = os.path.join(ROOT, 'Resources', 'IconPacks')
S = 180          # output size (60pt @3x)
W = 720          # working size (4x for smooth strokes)

def hexc(h, a=255):
    h = h.lstrip('#'); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

EXTRA = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'extra')

def glyph_src(app):
    p = os.path.join(GLYPHS, app + '.png')
    if os.path.exists(p): return Image.open(p).convert('LA').split()[1]
    return Image.open(os.path.join(EXTRA, app + '.png')).convert('L')

def glyph_mask(app, scale=0.62):
    """Glyph alpha at working size, centred, as a uint8 array."""
    im = glyph_src(app)
    g = int(W * scale)
    im = im.resize((g, g), Image.LANCZOS)
    m = Image.new('L', (W, W), 0); m.paste(im, ((W - g) // 2, (W - g) // 2))
    a = np.array(m); a = cv2.GaussianBlur(a, (0, 0), 2.0)
    return (a > 110).astype(np.uint8) * 255

def contours(mask, simplify=1.5, minlen=0.05):
    cs, hier = cv2.findContours(mask, cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
    out = []
    for c in cs:
        if cv2.arcLength(c, True) < W * minlen: continue
        c = cv2.approxPolyDP(c, simplify, True)
        out.append([tuple(map(float, p[0])) for p in c])
    return out

def resample(poly, step):
    """Points every `step` px along a closed polyline."""
    pts = poly + [poly[0]]; res = []; carry = 0.0
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        d = math.hypot(x1 - x0, y1 - y0); t = carry
        while t < d:
            res.append((x0 + (x1 - x0) * t / d, y0 + (y1 - y0) * t / d)); t += step
        carry = t - d
    return res

def plate(color1, color2=None, noise=0, vignette=0.0, seed=0):
    c2 = color2 or color1
    g = Image.new('RGBA', (W, W))
    top, bot = np.array(hexc(color1)[:3], float), np.array(hexc(c2)[:3], float)
    t = np.linspace(0, 1, W)[:, None, None]
    arr = (top * (1 - t) + bot * t) * np.ones((W, W, 3))
    if vignette:
        yy, xx = np.mgrid[0:W, 0:W]; r = np.hypot(xx - W / 2, yy - W / 2) / (W * 0.7)
        arr *= (1 - vignette * r ** 2)[..., None]
    if noise:
        rng = np.random.default_rng(seed); arr += rng.normal(0, noise, (W, W, 1))
    g = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert('RGBA')
    return g

def glow_layer(draw_fn, radius, strength=1.0):
    lay = Image.new('RGBA', (W, W), (0, 0, 0, 0)); draw_fn(ImageDraw.Draw(lay))
    g = lay.filter(ImageFilter.GaussianBlur(radius))
    if strength != 1.0:
        a = np.array(g); a[..., 3] = np.clip(a[..., 3] * strength, 0, 255); g = Image.fromarray(a)
    return g

def finish(img):
    return img.convert('RGB').resize((S, S), Image.LANCZOS)

# ---------------- styles ----------------

def st_lights(app, p):
    m = glyph_mask(app, 0.66); cs = contours(m, 2.0, 0.22)
    base = plate(p['plate'], p.get('plate2'), noise=6, vignette=0.35, seed=hash(app) & 0xffff)
    # velvet sheen
    wire = Image.new('RGBA', (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(wire)
    for c in cs: d.line(c + [c[0]], fill=hexc(p['wire']), width=12, joint='curve')
    for c in cs: d.line(c + [c[0]], fill=hexc('8FB38A', 120), width=3, joint='curve')
    shadow = wire.filter(ImageFilter.GaussianBlur(6)); sa = np.array(shadow); sa[..., :3] = 0; sa[..., 3] = (sa[..., 3] * 0.6).astype(np.uint8)
    base.alpha_composite(Image.fromarray(sa), (4, 8)); base.alpha_composite(wire)
    rng = random.Random(app); bulbs = []
    for c in cs:
        for i, pt in enumerate(resample(c, p.get('step', 80))):
            bulbs.append((pt, p['bulbs'][rng.randrange(len(p['bulbs']))]))
    def big(dd):
        for (x, y), col in bulbs: dd.ellipse([x - 34, y - 34, x + 34, y + 34], fill=hexc(col, 150))
    base.alpha_composite(glow_layer(big, 24))
    def mid(dd):
        for (x, y), col in bulbs: dd.ellipse([x - 17, y - 17, x + 17, y + 17], fill=hexc(col, 255))
    base.alpha_composite(glow_layer(mid, 5))
    d = ImageDraw.Draw(base)
    for (x, y), col in bulbs:
        d.ellipse([x - 12, y - 14, x + 12, y + 14], fill=hexc(col))
        d.ellipse([x - 6, y - 10, x + 3, y - 1], fill=(255, 255, 240, 230))
    return finish(base)

def st_neon(app, p):
    m = glyph_mask(app, 0.58); cs = contours(m)
    base = plate(p['plate'], p.get('plate2'), noise=4, vignette=0.5, seed=1)
    # brick/wall texture hint
    col = p['tube']
    def tube(width, a):
        def f(dd):
            for c in cs: dd.line(c + [c[0]], fill=hexc(col, a), width=width, joint='curve')
        return f
    base.alpha_composite(glow_layer(tube(40, 200), 30))
    base.alpha_composite(glow_layer(tube(20, 255), 8))
    core = Image.new('RGBA', (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(core)
    for c in cs: d.line(c + [c[0]], fill=hexc(col), width=13, joint='curve')
    for c in cs: d.line(c + [c[0]], fill=(255, 255, 255, 235), width=5, joint='curve')
    base.alpha_composite(core.filter(ImageFilter.GaussianBlur(1.2)))
    return finish(base)

def st_chrome(app, p):
    m = glyph_mask(app, 0.62); cs = contours(m)
    base = plate(p['plate'], p.get('plate2'), noise=3, vignette=0.25, seed=2)
    ring = np.zeros((W, W), np.uint8)
    for c in cs: cv2.polylines(ring, [np.array(c, np.int32)], True, 255, p.get('width', 24), cv2.LINE_AA)
    ring = cv2.GaussianBlur(ring, (0, 0), 1.2)
    # bevel from a blurred height map
    h = cv2.GaussianBlur(ring.astype(np.float32), (0, 0), 6)
    gx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=5); gy = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=5)
    light = (-gx * 0.6 - gy * 0.8); light = light / (np.abs(light).max() + 1e-6)
    yy = np.linspace(0, 1, W)[:, None] * np.ones((1, W))
    band = 0.5 + 0.5 * np.sin(yy * math.pi * 3 + 0.6)       # environment reflection bands
    hi, lo = np.array(hexc(p['metal_hi'])[:3], float), np.array(hexc(p['metal_lo'])[:3], float)
    t = np.clip(0.35 + 0.4 * light + 0.35 * band, 0, 1)[..., None]
    rgb = lo * (1 - t) + hi * t
    a = ring
    metal = Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), a]))
    sh = Image.fromarray(np.dstack([np.zeros((W, W, 3), np.uint8), (a * 0.55).astype(np.uint8)])).filter(ImageFilter.GaussianBlur(7))
    base.alpha_composite(sh, (0, 10)); base.alpha_composite(metal)
    return finish(base)

def st_comic(app, p):
    m = glyph_mask(app, 0.6)
    base = plate(p['plate'], noise=0)
    # halftone burst background
    d = ImageDraw.Draw(base); step = 30
    for y in range(0, W + step, step):
        for x in range(0, W + step, step):
            xo = x + (step / 2 if (y // step) % 2 else 0); r = 9 * math.hypot(xo - W / 2, y - W / 2) / (W * 0.7)
            d.ellipse([xo - r, y - r, xo + r, y + r], fill=hexc(p['dots']))
    k = np.ones((3, 3), np.uint8)
    outline = cv2.dilate(m, k, iterations=14)
    shadow = Image.fromarray(outline).convert('L')
    blk = Image.new('RGBA', (W, W), (0, 0, 0, 255))
    base.paste(blk, (22, 22), shadow)
    base.paste(blk, (0, 0), shadow)
    fill = Image.new('RGBA', (W, W), hexc(p['fill']))
    # halftone shading inside glyph
    fd = ImageDraw.Draw(fill)
    for y in range(0, W, 18):
        for x in range(0, W, 18):
            r = 7 * (y / W); fd.ellipse([x - r, y - r, x + r, y + r], fill=hexc(p['shade']))
    base.paste(fill, (0, 0), Image.fromarray(m))
    return finish(base)

def st_pixel(app, p):
    n = p.get('grid', 16)
    im = glyph_src(app)
    small = np.array(im.resize((n, n), Image.BOX)) > 90
    base = plate(p['plate'], p.get('plate2'))
    d = ImageDraw.Draw(base); pad = W * 0.16; cell = (W - 2 * pad) / n
    for y in range(n):
        for x in range(n):
            if not small[y, x]: continue
            x0, y0 = pad + x * cell, pad + y * cell
            d.rectangle([x0, y0, x0 + cell, y0 + cell], fill=hexc(p['block']))
            b = cell * 0.18
            d.rectangle([x0, y0, x0 + cell, y0 + b], fill=hexc(p['hi']))
            d.rectangle([x0, y0, x0 + b, y0 + cell], fill=hexc(p['hi']))
            d.rectangle([x0, y0 + cell - b, x0 + cell, y0 + cell], fill=hexc(p['lo']))
            d.rectangle([x0 + cell - b, y0, x0 + cell, y0 + cell], fill=hexc(p['lo']))
    return finish(base)

def st_chalk(app, p):
    m = glyph_mask(app, 0.6); cs = contours(m, 2.5)
    base = plate(p['plate'], p.get('plate2'), noise=10, vignette=0.3, seed=3)
    rng = random.Random(app)
    lay = Image.new('RGBA', (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(lay)
    for rep in range(3):
        for c in cs:
            pts = [(x + rng.uniform(-4, 4), y + rng.uniform(-4, 4)) for x, y in resample(c, 10)]
            if len(pts) > 1: d.line(pts + [pts[0]], fill=hexc(p['chalk'], 235), width=10)
    a = np.array(lay); grain = np.random.default_rng(7).random((W, W)) > 0.3
    a[..., 3] = (a[..., 3] * grain).astype(np.uint8)
    lay = Image.fromarray(a).filter(ImageFilter.GaussianBlur(0.8))
    # light dusty fill
    fill = Image.new('RGBA', (W, W), hexc(p['chalk'], 90))
    fa = np.array(fill); fa[..., 3] = (fa[..., 3] * (np.random.default_rng(9).random((W, W)) > 0.5)).astype(np.uint8)
    base.paste(Image.fromarray(fa), (0, 0), Image.fromarray((m * 0.25).astype(np.uint8)))
    base.alpha_composite(lay)
    return finish(base)

def st_stitch(app, p):
    m = glyph_mask(app, 0.56); cs = contours(m)
    base = plate(p['plate'], p.get('plate2'), noise=12, seed=4)
    felt = cv2.dilate(m, np.ones((3, 3), np.uint8), iterations=8)
    fl = Image.new('RGBA', (W, W), hexc(p['felt']))
    fa = np.array(fl).astype(float); fa[..., :3] += np.random.default_rng(5).normal(0, 9, (W, W, 1)); fl = Image.fromarray(np.clip(fa, 0, 255).astype(np.uint8))
    sh = Image.new('RGBA', (W, W), (0, 0, 0, 120))
    base.paste(sh, (6, 10), Image.fromarray(cv2.GaussianBlur(felt, (0, 0), 5)))
    base.paste(fl, (0, 0), Image.fromarray(felt))
    d = ImageDraw.Draw(base)
    inner = cv2.erode(felt, np.ones((3, 3), np.uint8), iterations=1)
    for c in contours(felt):
        pts = resample(c, 14)
        for i in range(0, len(pts) - 1, 2):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            # inset the stitch toward the centre
            cx, cy = W / 2, W / 2
            k = 0.97
            d.line([(cx + (x0 - cx) * k, cy + (y0 - cy) * k), (cx + (x1 - cx) * k, cy + (y1 - cy) * k)], fill=hexc(p['thread']), width=5)
    return finish(base)


def _fillmask(base, m, rgba_img):
    base.paste(rgba_img, (0, 0), Image.fromarray(m))

def emboss_light(m, blur=6):
    h = cv2.GaussianBlur(m.astype(np.float32), (0, 0), blur)
    gx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=5); gy = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=5)
    l = (-gx * 0.6 - gy * 0.8); return l / (np.abs(l).max() + 1e-6)

def st_frost(app, p):
    m = glyph_mask(app, 0.6)
    base = plate(p['plate'], p.get('plate2'), noise=5, vignette=0.2, seed=6)
    rng = np.random.default_rng(11)
    # frosted crystals on the plate
    cr = (rng.random((W // 6, W // 6)) > 0.93).astype(np.uint8) * 255
    cr = cv2.resize(cr, (W, W), interpolation=cv2.INTER_NEAREST); cr = cv2.GaussianBlur(cr, (0, 0), 2)
    base.alpha_composite(Image.fromarray(np.dstack([np.full((W, W, 3), 255, np.uint8), (cr * 0.25).astype(np.uint8)])))
    l = emboss_light(m, 5)
    top, bot = np.array(hexc(p['ice_hi'])[:3], float), np.array(hexc(p['ice_lo'])[:3], float)
    t = np.linspace(0, 1, W)[:, None, None]
    rgb = top * (1 - t) + bot * t + (l[..., None] * 70) + rng.normal(0, 8, (W, W, 1))
    ice = Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), m]))
    glow = Image.fromarray(np.dstack([np.full((W, W, 3), 255, np.uint8), m])).filter(ImageFilter.GaussianBlur(14))
    ga = np.array(glow); ga[..., 3] = (ga[..., 3] * 0.55).astype(np.uint8)
    base.alpha_composite(Image.fromarray(ga)); base.alpha_composite(ice)
    rim = cv2.morphologyEx(m, cv2.MORPH_GRADIENT, np.ones((5, 5), np.uint8))
    base.alpha_composite(Image.fromarray(np.dstack([np.full((W, W, 3), 255, np.uint8), (rim * 0.8).astype(np.uint8)])))
    return finish(base)

def st_sticker(app, p):
    m = glyph_mask(app, 0.56)
    base = plate(p['plate'], p.get('plate2'), noise=3, seed=8)
    rng = random.Random(app); ang = rng.uniform(-9, 9)
    border = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 41)))
    lay = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    lay.paste(Image.new('RGBA', (W, W), (255, 255, 255, 255)), (0, 0), Image.fromarray(border))
    col = p['fills'][rng.randrange(len(p['fills']))]
    l = emboss_light(m, 4)
    c = np.array(hexc(col)[:3], float) * (0.85 + 0.25 * l[..., None])
    lay.paste(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert('RGBA'), (0, 0), Image.fromarray(m))
    lay = lay.rotate(ang, resample=Image.BICUBIC)
    sh = np.array(lay); sh[..., :3] = 0; sh[..., 3] = (sh[..., 3] * 0.45).astype(np.uint8)
    base.alpha_composite(Image.fromarray(sh).filter(ImageFilter.GaussianBlur(9)), (6, 14)); base.alpha_composite(lay)
    # glossy sheen across the sticker
    gm = Image.new('L', (W, W), 0); ImageDraw.Draw(gm).polygon([(0, 0), (W * 0.62, 0), (0, W * 0.62)], fill=50)
    gm = ImageChops.multiply(gm, lay.split()[3])
    base.alpha_composite(Image.merge('RGBA', [Image.new('L', (W, W), 255)] * 3 + [gm]))
    return finish(base)

def st_stars(app, p):
    m = glyph_mask(app, 0.62); cs = contours(m, 3.0, 0.2)
    base = plate(p['plate'], p.get('plate2'), noise=3, vignette=0.4, seed=9)
    rng = random.Random(app); d = ImageDraw.Draw(base)
    fm = Image.fromarray((m * 0.22).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
    base.alpha_composite(Image.merge('RGBA', [Image.new('L', (W, W), v) for v in hexc(p['line'])[:3]] + [fm]))
    for _ in range(40):
        x, y, r = rng.uniform(0, W), rng.uniform(0, W), rng.choice([1.5, 2, 2, 3])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, rng.randint(70, 200)))
    lines = Image.new('RGBA', (W, W), (0, 0, 0, 0)); ld = ImageDraw.Draw(lines); stars = []
    for c in cs:
        pts = resample(c, p.get('step', 92))
        if len(pts) < 2: continue
        ld.line(pts + [pts[0]], fill=hexc(p['line'], 200), width=5)
        stars += pts
    base.alpha_composite(lines)
    def g(dd):
        for x, y in stars: dd.ellipse([x - 26, y - 26, x + 26, y + 26], fill=hexc(p['star'], 140))
    base.alpha_composite(glow_layer(g, 16))
    d = ImageDraw.Draw(base)
    for x, y in stars:
        r = rng.choice([7, 9, 11])
        d.polygon([(x, y - r * 2.2), (x + r * 0.35, y), (x, y + r * 2.2), (x - r * 0.35, y)], fill=(255, 255, 255, 255))
        d.polygon([(x - r * 2.2, y), (x, y - r * 0.35), (x + r * 2.2, y), (x, y + r * 0.35)], fill=(255, 255, 255, 255))
        d.ellipse([x - r * 0.6, y - r * 0.6, x + r * 0.6, y + r * 0.6], fill=hexc(p['star']))
    return finish(base)

def st_ember(app, p):
    m = glyph_mask(app, 0.6)
    base = plate(p['plate'], p.get('plate2'), noise=6, vignette=0.45, seed=10)
    rng = np.random.default_rng(abs(hash(app)) % 9999)
    n = cv2.resize(rng.random((24, 24)).astype(np.float32), (W, W), interpolation=cv2.INTER_CUBIC)
    n2 = cv2.resize(rng.random((90, 90)).astype(np.float32), (W, W), interpolation=cv2.INTER_CUBIC)
    heat = np.clip(0.55 * n + 0.45 * n2, 0, 1)
    dist = cv2.distanceTransform((m > 0).astype(np.uint8), cv2.DIST_L2, 5); dist = np.clip(dist / 22, 0, 1)
    t = np.clip(heat * 0.6 + dist * 0.6, 0, 1)[..., None]
    a, b, c = np.array(hexc(p['hot'])[:3], float), np.array(hexc(p['mid'])[:3], float), np.array(hexc(p['cool'])[:3], float)
    rgb = np.where(t > 0.5, b + (a - b) * (t - 0.5) * 2, c + (b - c) * t * 2)
    # cracks
    cracks = (np.abs(n2 - 0.5) < 0.025)
    rgb[cracks] *= 0.35
    glow = Image.fromarray(np.dstack([np.tile(np.array(hexc(p['mid'])[:3], np.uint8), (W, W, 1)), m])).filter(ImageFilter.GaussianBlur(22))
    base.alpha_composite(glow)
    base.alpha_composite(Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), m])))
    d = ImageDraw.Draw(base); r = random.Random(app)
    for _ in range(18):
        x, y = r.uniform(W * 0.15, W * 0.85), r.uniform(W * 0.05, W * 0.5); s = r.uniform(2, 5)
        d.ellipse([x - s, y - s, x + s, y + s], fill=hexc(p['hot'], r.randint(120, 255)))
    return finish(base)

def st_ascii(app, p):
    """Code themes: glyph glowing on a little terminal window, CRT scanlines."""
    m = glyph_mask(app, 0.5)
    m = np.roll(m, int(W * 0.05), axis=0)
    base = plate(p['plate'], p.get('plate2'), noise=2, seed=12)
    d = ImageDraw.Draw(base)
    # window bar with traffic-light dots
    d.rectangle([0, 0, W, W * 0.18], fill=hexc(p['plate2'] if 'plate2' in p else p['plate']))
    for i, c in enumerate(['FF5F57', 'FEBC2E', '28C840']):
        x = W * 0.2 + i * W * 0.1; d.ellipse([x - 18, W * 0.09 - 18, x + 18, W * 0.09 + 18], fill=hexc(c))
    ink = np.array(hexc(p['ink'])[:3], np.uint8)
    lines = (np.arange(W) % 9 < 6).astype(np.uint8)[:, None] * np.ones((1, W), np.uint8)
    a = (m * lines).astype(np.uint8)
    glow = Image.fromarray(np.dstack([np.tile(ink, (W, W, 1)), m])).filter(ImageFilter.GaussianBlur(16))
    base.alpha_composite(glow)
    base.alpha_composite(Image.fromarray(np.dstack([np.tile(np.array([255, 60, 90], np.uint8), (W, W, 1)), (np.roll(a, 4, axis=1) * 0.35).astype(np.uint8)])))
    base.alpha_composite(Image.fromarray(np.dstack([np.tile(ink, (W, W, 1)), a])))
    try:
        from PIL import ImageFont
        font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf', 70)
        d.text((W * 0.08, W * 0.82), '>_', fill=hexc(p['ink'], 200), font=font)
    except Exception:
        pass
    return finish(base)

def st_wood(app, p):
    m = glyph_mask(app, 0.6)
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
    rng = np.random.default_rng(13)
    warp = cv2.resize(rng.random((8, 8)).astype(np.float32), (W, W), interpolation=cv2.INTER_CUBIC) * 40
    rings = 0.5 + 0.5 * np.sin((yy + warp + 6 * np.sin(xx / 60)) / 9.0)
    a, b = np.array(hexc(p['wood_lo'])[:3], float), np.array(hexc(p['wood_hi'])[:3], float)
    rgb = a + (b - a) * rings[..., None] + rng.normal(0, 6, (W, W, 1))
    base = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).convert('RGBA')
    l = emboss_light(m, 4)
    burn = np.array(hexc(p['burn'])[:3], float) * (1 + 0.5 * (-l)[..., None]) + rng.normal(0, 10, (W, W, 1))
    edge = cv2.GaussianBlur(cv2.dilate(m, np.ones((9, 9), np.uint8)), (0, 0), 7)
    base.alpha_composite(Image.fromarray(np.dstack([np.tile(np.array(hexc(p['burn'])[:3], np.uint8), (W, W, 1)), (edge * 0.5).astype(np.uint8)])))
    base.alpha_composite(Image.fromarray(np.dstack([np.clip(burn, 0, 255).astype(np.uint8), m])))
    return finish(base)

def st_glass(app, p):
    m = glyph_mask(app, 0.6)
    base = plate(p['plate'], p.get('plate2'), noise=3, vignette=0.2, seed=14)
    # soft colour blobs behind the glass
    bl = Image.new('RGBA', (W, W), (0, 0, 0, 0)); bd = ImageDraw.Draw(bl); r = random.Random(app)
    for col in p['blobs']:
        x, y, s = r.uniform(W * 0.2, W * 0.8), r.uniform(W * 0.2, W * 0.8), r.uniform(W * 0.2, W * 0.35)
        bd.ellipse([x - s, y - s, x + s, y + s], fill=hexc(col, 200))
    bl = bl.filter(ImageFilter.GaussianBlur(70)); base.alpha_composite(bl)
    l = emboss_light(m, 6)
    rgb = np.full((W, W, 3), 255.0); a = (m * (0.32 + 0.35 * np.clip(l, 0, 1))).astype(np.uint8)
    base.alpha_composite(Image.fromarray(np.dstack([rgb.astype(np.uint8), a])))
    rim = cv2.morphologyEx(m, cv2.MORPH_GRADIENT, np.ones((5, 5), np.uint8))
    base.alpha_composite(Image.fromarray(np.dstack([np.full((W, W, 3), 255, np.uint8), (rim * 0.9).astype(np.uint8)])))
    return finish(base)

def st_ink(app, p):
    m = glyph_mask(app, 0.6)
    base = plate(p['plate'], p.get('plate2'), noise=7, seed=15)
    rng = np.random.default_rng(abs(hash(app)) % 9999)
    rough = cv2.resize(rng.random((W // 8, W // 8)).astype(np.float32), (W, W), interpolation=cv2.INTER_LINEAR)
    dist = cv2.distanceTransform(255 - m, cv2.DIST_L2, 5) - cv2.distanceTransform(m, cv2.DIST_L2, 5)
    ink = ((dist + (rough - 0.5) * 14) < 0).astype(np.uint8) * 255
    dry = (rng.random((W, W)) > 0.06).astype(np.uint8)
    ink = ink * dry
    sh = cv2.GaussianBlur(ink, (0, 0), 3)
    base.alpha_composite(Image.fromarray(np.dstack([np.tile(np.array(hexc(p['ink'])[:3], np.uint8), (W, W, 1)), sh])))
    return finish(base)

import render3d

def _mix(a, b, t):
    a, b = render3d.hx(a), render3d.hx(b); c = a * (1 - t) + b * t
    return '%02X%02X%02X' % tuple(int(v * 255) for v in c)

def m3d_params(kind, p, app):
    """Material presets: each kind is a physical material, lit in 3D."""
    if kind == 'chrome':
        hi, lo = p['metal_hi'], p['metal_lo']
        return dict(tile=p['plate'], tile2=p['plate2'], glyph=hi, glyph2=lo, metal=0.88, sky=hi, ground=lo,
                    horizon=_mix(lo, hi, 0.35), spec=1.0, power=90, bump=16, sheen=0.06)
    if kind == 'pearl':
        return dict(tile=p['plate'], tile2=p['plate2'], glyph=p.get('pearl', 'FFFFFF'), glyph2=p['tint'],
                    metal=0.3, sky='FFFFFF', ground=p['tint'], spec=0.9, sheen=0.16)
    if kind == 'frost':
        dark = _mix(p['ice_lo'], '000000', 0.55)
        return dict(tile=p['plate'], tile2=p['plate2'], glyph=p['ice_hi'], glyph2=p['ice_lo'], metal=0.55,
                    sky='FFFFFF', ground=dark, horizon=p['ice_lo'], snow=True, sheen=0.06, shadow=0.8,
                    outline=dark, outline_w=0.026, snow_depth=0.1)
    if kind == 'lights':
        # glyph reads first: a pale frosted shape, lights strung round its edge (not over it)
        g = p.get('glyph', _mix(p['plate'], 'FFF3DC', 0.93))
        return dict(tile=p['plate'], tile2=p['plate2'], glyph=g, glyph2=_mix(g, p['plate2'], 0.22), sky='FFFFFF', ground=_mix(g, '000000', 0.3),
                    metal=0.0, spec=0.6, bump=12, bulbs=p['bulbs'], wire=p.get('wire', 'B8933A'), shadow=0.8,
                    wire_w=4, bulb_step=max(0.13, p.get('bulb_step', 0.13)), bulb_r=0.013, bulb_glow=0.32, bulb_out=0.035)
    if kind == 'enamel':
        f = p['fills'][sum(map(ord, app)) % len(p['fills'])]
        return dict(tile=p['plate'], tile2=p['plate2'], glyph=_mix(f, 'FFFFFF', 0.15), glyph2=_mix(f, '000000', 0.25),
                    metal=0.15, sky='FFFFFF', ground=_mix(f, '000000', 0.5), spec=1.0, power=80,
                    outline=p.get('outline', 'FFFFFF'), sheen=0.12)
    if kind == 'web':
        return dict(tile=p['plate'], tile2=p['plate2'], web=p['web'], glyph=p.get('glyph', 'FFFFFF'),
                    glyph2=p.get('glyph2', 'D9D9D9'), outline=p.get('outline', '111111'), spec=0.6, bump=10)
    if kind == 'impasto':
        return dict(tile=p['plate'], tile2=p['plate2'], texture='impasto', tile_bump=14, glyph=p['hi'], glyph2=p['lo'],
                    metal=0.75, sky='FFFFFF', ground='2A2A2A', horizon='6A6A6A', spec=1.0, shadow=0.85,
                    outline='1E1E1E', outline_w=0.03, glyph_paint=False)
    raise KeyError(kind)

def _mask3d(app, scale=0.6):
    R = render3d.R; im = glyph_src(app); g = int(R * scale)
    im = im.resize((g, g), Image.LANCZOS)
    m = Image.new('L', (R, R), 0); m.paste(im, ((R - g) // 2, (R - g) // 2))
    a = cv2.GaussianBlur(np.array(m), (0, 0), 1.5); return ((a > 110) * 255).astype(np.uint8)

def st_m3d(app, p):
    return render3d.render(_mask3d(app, p.get('scale', 0.7)), m3d_params(p['kind'], p, app), seed=sum(map(ord, app)) % 97)

STYLES = dict(m3d=st_m3d, frost=st_frost, sticker=st_sticker, stars=st_stars, ember=st_ember, ascii=st_ascii, wood=st_wood, glass=st_glass, ink=st_ink, lights=st_lights, neon=st_neon, chrome=st_chrome, comic=st_comic, pixel=st_pixel, chalk=st_chalk, stitch=st_stitch)

PACKS = {
    'northPole':    ('m3d', dict(kind='lights', plate='8E1018', plate2='4A0509', glyph='F2D88F', bulbs=['FF3B30', 'FFD27A', '34C759', 'FFF2C4'])),
    'twinkle':      ('m3d', dict(kind='lights', plate='13233F', plate2='070D1C', glyph='D6EBFF', wire='2A2A2A', bulbs=['FF3B6E', '5AC8FA', 'FFD60A', '30D158', 'BF5AF2'])),
    'silentNight':  ('m3d', dict(kind='lights', plate='0F2547', plate2='050C1C', wire='1B2A3A', bulbs=['FFF4D6', 'FFE7A0', 'FFFFFF'], bulb_step=0.07)),
    'tokyoNeon':    ('neon', dict(plate='16101F', plate2='0A0710', tube='FF4FD8')),
    'neonVolt':     ('neon', dict(plate='070B16', plate2='03050B', tube='7CFF4F')),
    'crush':        ('neon', dict(plate='1A0510', plate2='0B0207', tube='FF2E88')),
    'cyberRed':     ('neon', dict(plate='140406', plate2='070102', tube='FF2A2A')),
    'synthwave84':  ('neon', dict(plate='1B0B2E', plate2='0C0418', tube='36F9F6')),
    'goldRush':     ('m3d', dict(kind='chrome', plate='2B2118', plate2='0E0905', metal_hi='FFF1B8', metal_lo='8A5A12')),
    'carbon':       ('m3d', dict(kind='chrome', plate='1C1D20', plate2='050506', metal_hi='FFFFFF', metal_lo='4A4F57')),
    'matcha':       ('m3d', dict(kind='chrome', plate='5E6E4F', plate2='3A4730', metal_hi='FFFFFF', metal_lo='7D8790')),
    'heroSplash':   ('comic', dict(plate='FFD400', dots='FF8A00', fill='E63946', shade='9D1B26')),
    'popArt':       ('m3d', dict(kind='web', plate='D8222A', plate2='8E0B12', web='E8E8E8')),
    'pixelQuest':   ('pixel', dict(plate='2B1B3D', plate2='1A1026', block='FFB86B', hi='FFE3B3', lo='B26A2A')),
    'handheldGreen':('pixel', dict(plate='9BBC0F', plate2='8BAC0F', block='306230', hi='8BAC0F', lo='0F380F')),
    'blockBuilder': ('pixel', dict(plate='6A4A2E', plate2='4E3521', block='5DB33A', hi='8FDB5F', lo='3A7A22', grid=12)),
    'chalkboard':   ('chalk', dict(plate='2F3B33', plate2='243029', chalk='F4F1E6')),
    'sketchbook':   ('chalk', dict(plate='F3EEE2', plate2='E6DFCD', chalk='3A3A3A')),
    'gingerbread':  ('stitch', dict(plate='B7773F', plate2='8E5A2C', felt='F5EBDD', thread='C0392B')),
    'skiLodge':     ('m3d', dict(kind='frost', plate='8A2E2E', plate2='5A1F1F', ice_hi='FFFFFF', ice_lo='C9B8A8')),
    'loveLetter':   ('stitch', dict(plate='F6C9D3', plate2='EBA9B9', felt='FFFFFF', thread='D6336C')),
    'candyCane':    ('m3d', dict(kind='lights', plate='F4F1EE', plate2='D7D0CB', glyph='E2242F', wire='1E3B1F', bulbs=['E5202E', '2E8B3A', 'FFD27A'])),
    'evergreen':    ('m3d', dict(kind='lights', plate='1B4A2C', plate2='0B2214', glyph='F6EBD0', wire='0A1A0E', bulbs=['FFD27A', 'FFF2C4', 'FF3B30'])),
    'countdown':    ('m3d', dict(kind='lights', plate='1A1A1A', plate2='000000', glyph='E9C46A', wire='222222', bulbs=['FFD700', 'FFFFFF', 'C0C0C0'], bulb_step=0.07)),
    'vaporwave':    ('m3d', dict(kind='chrome', plate='3A1466', plate2='12062A', metal_hi='9FF6FF', metal_lo='FF71CE')),
    'arcade':       ('neon', dict(plate='0A0A1A', plate2='04040C', tube='FFE234')),
    'lightTrails':  ('neon', dict(plate='0C0C14', plate2='050508', tube='FF8A3D')),
    'sunsetDrive':  ('m3d', dict(kind='enamel', plate='5A4560', plate2='241C2B', fills=['FF9BB3', 'F8D5CB', 'C9A7E8', 'FFC58F'])),
    'villainHour':  ('m3d', dict(kind='pearl', plate='2B4E8C', plate2='0E2552', tint='9FB0D0')),
    'monoNoir':     ('m3d', dict(kind='impasto', plate='D2D2D2', plate2='8A8A8A', hi='F4F4F4', lo='A9A9A9')),
    'espresso':     ('m3d', dict(kind='chrome', plate='3B2A20', plate2='1A100A', metal_hi='F7E1C0', metal_lo='8B5A2B')),
    'goldenHour':   ('m3d', dict(kind='chrome', plate='E9BE84', plate2='B8803F', metal_hi='FFFFFF', metal_lo='9C6A2E')),
    'toyBox':       ('m3d', dict(kind='enamel', plate='B9864F', plate2='7A5230', fills=['E63946', '2A9D8F', '457B9D', 'F4A261', '8E44AD'])),
    'stickerBomb':  ('m3d', dict(kind='enamel', plate='2B2D42', plate2='12131F', fills=['FF006E', 'FB5607', 'FFBE0B', '3A86FF', '8338EC'])),
    'candyPop':     ('m3d', dict(kind='enamel', plate='FFC4E1', plate2='FF8FC2', fills=['FF5FA2', '7AD3F5', 'B388FF', 'FFD166'])),
    'brainrot':     ('m3d', dict(kind='enamel', plate='7CFC00', plate2='2E9E12', fills=['FF00FF', '00FFFF', 'FF4500', 'FFFF00'], outline='111111')),
    'auraFarm':     ('m3d', dict(kind='enamel', plate='3C1420', plate2='12060A', fills=['FFD166', 'FF7A6B', 'FFFFFF'])),
    'poolDay':      ('m3d', dict(kind='enamel', plate='7FD8F5', plate2='2FAEE0', fills=['FF6B6B', 'FFD93D', 'FFFFFF', '6BCB77'])),
    'tropical':     ('m3d', dict(kind='enamel', plate='0FA3A3', plate2='066060', fills=['FF6F59', 'FFD23F', 'F7F7F7', 'EE4266'])),
    'arctic':       ('m3d', dict(kind='frost', plate='A9D4F0', plate2='6FAFDD', ice_hi='FFFFFF', ice_lo='7FB3DA')),
    'frostbite':    ('m3d', dict(kind='frost', plate='18344D', plate2='07121C', ice_hi='E8F8FF', ice_lo='4AA3D8')),
    'alpine':       ('ink', dict(plate='EEF1F3', plate2='D5DCE3', ink='1B2A3D', seal='6FA8DC')),
    'citySnow':     ('m3d', dict(kind='frost', plate='C9C2D6', plate2='9C92B0', ice_hi='F6F3FA', ice_lo='B7B0C8')),
    'nord':         ('m3d', dict(kind='frost', plate='3B4252', plate2='242933', ice_hi='ECEFF4', ice_lo='88C0D0')),
    'milkyWay':     ('stars', dict(plate='0B0B24', plate2='04040F', line='9FB4FF', star='CFE0FF')),
    'deepSpace':    ('stars', dict(plate='05070F', plate2='000000', line='7AA2FF', star='FFFFFF')),
    'borealis':     ('stars', dict(plate='06261F', plate2='030F10', line='5CFFB4', star='C9FFE9')),
    'nightOwl':     ('stars', dict(plate='011627', plate2='000B14', line='82AAFF', star='FFEB95')),
    'sakuraNight':  ('stars', dict(plate='1D1230', plate2='0D0718', line='FFB7D5', star='FFE4F0')),
    'ember':        ('ember', dict(plate='1A0A05', plate2='0A0302', hot='FFF1A8', mid='FF7A1A', cool='7A1203')),
    'volcano':      ('ember', dict(plate='140706', plate2='050202', hot='FFE27A', mid='FF4B1F', cool='5A0A04')),
    'pumpkinNight': ('ember', dict(plate='120B1F', plate2='06030D', hot='FFE59A', mid='FF8C1A', cool='8A2E05')),
    'haunt':        ('ember', dict(plate='0D1210', plate2='040605', hot='E9FFB5', mid='7CFF4F', cool='1E5A14')),
    'lavaLamp':     ('ember', dict(plate='0A1F3D', plate2='03101F', hot='E6F7FF', mid='3FA9FF', cool='0B3A7A')),
    'dracula':      ('ascii', dict(plate='282A36', plate2='1E1F29', ink='BD93F9')),
    'oneDark':      ('ascii', dict(plate='282C34', plate2='1E2127', ink='61AFEF')),
    'gruvbox':      ('wood', dict(wood_lo='5A3A1E', wood_hi='8F6A3A', burn='1D2021')),
    'catppuccin':   ('ascii', dict(plate='1E1E2E', plate2='181825', ink='CBA6F7')),
    'catppuccinLatte': ('ascii', dict(plate='EFF1F5', plate2='DCE0E8', ink='8839EF')),
    'solarized':    ('ascii', dict(plate='002B36', plate2='00212B', ink='2AA198')),
    'tokyoNight':   ('neon', dict(plate='1A1B26', plate2='101119', tube='7AA2F7')),
    'rosePine':     ('stitch', dict(plate='26233A', plate2='191724', felt='EBBCBA', thread='C4A7E7')),
    'rosePineDawn': ('ascii', dict(plate='FAF4ED', plate2='F2E9E1', ink='907AA9')),
    'everforest':   ('ascii', dict(plate='2D353B', plate2='232A2E', ink='A7C080')),
    'kanagawa':     ('ink', dict(plate='F2ECDC', plate2='E2D8BF', ink='1F2A44', seal='C8423A')),
    'cherryBlossom':('ink', dict(plate='FCEFF2', plate2='F5D9E1', ink='3A2A33', seal='E05A7A')),
    'koiPond':      ('ink', dict(plate='EDE6D3', plate2='DCD1B5', ink='1B3B4A', seal='E0602B')),
    'campfire':     ('wood', dict(wood_lo='6B3F1F', wood_hi='A0663A', burn='2A1408')),
    'maple':        ('m3d', dict(kind='enamel', plate='3B2416', plate2='1E120A', fills=['C8381E', 'E8862A', 'F2C14E', '9C2A1A'], outline='F5E6CC')),
    'forest':       ('wood', dict(wood_lo='7A6A48', wood_hi='B8A273', burn='1E2A14')),
    'harvest':      ('stitch', dict(plate='C9A56C', plate2='A7834B', felt='FFF4DC', thread='C8641E')),
    'hotCocoa':     ('stitch', dict(plate='5A3A2A', plate2='3D2519', felt='F3E5D0', thread='B23A48')),
    'midnightGlass':('m3d', dict(kind='chrome', plate='17171A', plate2='020203', metal_hi='FFFFFF', metal_lo='55555C')),
    'jellyfish':    ('neon', dict(plate='06121F', plate2='01050B', tube='A8DCFF')),
    'oceanDeep':    ('m3d', dict(kind='pearl', plate='0B4A6E', plate2='03203A', tint='8FD6E8')),
    'bloom':        ('stitch', dict(plate='1F3A2C', plate2='12241B', felt='FF6B70', thread='FFD7D0')),
    'lavenderHaze': ('m3d', dict(kind='pearl', plate='B79BE8', plate2='8A6BCB', tint='E7D9FF')),
    'rainyDay':     ('m3d', dict(kind='pearl', plate='52616F', plate2='26313B', tint='A9C1D9')),
    'thunder':      ('m3d', dict(kind='pearl', plate='8A3FD1', plate2='4A1680', tint='CDB3FF')),
    'rainforest':   ('stitch', dict(plate='1F4A2E', plate2='12301D', felt='CDE8B8', thread='F2C14E')),
    'desertNight':  ('stars', dict(plate='2A1A3A', plate2='120A1C', line='F4C27A', star='FFE7B8')),
    'paperWhite':   ('ink', dict(plate='FAFAF7', plate2='EDEDE6', ink='1A1A1A', seal='D23B2F')),
}


def build(theme, apps=None):
    style, p = PACKS[theme]; fn = STYLES[style]
    out = os.path.join(OUT, theme); os.makedirs(out, exist_ok=True)
    apps = apps or APPS
    for a in apps:
        if a == 'plugd':  # the real Plugd P, on this theme's own plate
            plugd_icon(fn, p).save(os.path.join(out, 'plugd.jpg'), quality=90)
            continue
        fn(a, p).save(os.path.join(out, a + '.jpg'), quality=86, optimize=True)

PLUGD_GLYPH = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'plugd_glyph.png')

def plugd_icon(fn, p):
    """Theme plate with nothing on it, then Plugd's own liquid-glass P with a soft shadow."""
    real = glyph_src
    globals()['glyph_src'] = lambda app: Image.new('L', (512, 512), 0) if app == '__blank__' else real(app)
    try: bg = fn('__blank__', p).convert('RGBA').resize((S, S), Image.LANCZOS)
    finally: globals()['glyph_src'] = real
    g = Image.open(PLUGD_GLYPH).convert('RGBA')
    if np.asarray(bg.convert('L')).mean() > 165:   # light plate: same P in dark ink so it reads
        al = g.split()[3].point(lambda v: min(255, int(v * 1.7)))
        g = Image.new('RGBA', g.size, (28, 26, 34, 255)); g.putalpha(al)
    h = int(S * 0.66); g = g.resize((int(g.width * h / g.height), h), Image.LANCZOS)
    x, y = (S - g.width) // 2, (S - h) // 2
    sh = Image.new('RGBA', g.size, (0, 0, 0, 0)); sh.putalpha(g.split()[3].point(lambda v: int(v * 0.45)))
    sh = sh.filter(ImageFilter.GaussianBlur(5))
    bg.alpha_composite(sh, (x, y + 4)); bg.alpha_composite(g, (x, y))
    return bg.convert('RGB')

LOGO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'App', 'Assets.xcassets', 'AppIcon.appiconset', 'icon-1024.png')

# Starter and popular apps; the rest fall back to the in-app engine.
APPS = sorted(set(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'apps.txt')).read().split()))

if __name__ == '__main__':
    themes = sys.argv[1:] or list(PACKS)
    for t in themes: build(t); print('built', t)
