"""Christmas prop icons: every app becomes a different Christmas object, with a small brand hint on it.
Sample for northPole. Run: python3 tools/iconpacks/props_xmas.py"""
import os, sys, math, random
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_packs import W, S, hexc, glyph_src, plate, finish, OUT

def gmask(app, size, cx, cy):
    """Brand glyph as an L mask of `size`, placed at centre (cx, cy) on a WxW canvas."""
    g = glyph_src(app).resize((int(size), int(size)), Image.LANCZOS)
    m = Image.new('L', (W, W), 0); m.paste(g, (int(cx - size / 2), int(cy - size / 2))); return m

def shade_sphere(base, cx, cy, r, col, hi=(255, 255, 255)):
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
    dx, dy = (xx - cx) / r, (yy - cy) / r; d2 = dx * dx + dy * dy
    inside = d2 <= 1
    z = np.sqrt(np.clip(1 - d2, 0, 1))
    lx, ly, lz = -0.45, -0.6, 0.66
    diff = np.clip(dx * lx + dy * ly + z * lz, 0, 1)
    c = np.array(hexc(col)[:3], float)
    rgb = c * (0.28 + 0.85 * diff)[..., None]
    spec = np.clip(diff, 0, 1) ** 40
    rgb = rgb + np.array(hi, float) * spec[..., None] * 0.9
    rim = np.clip((d2 - 0.75) / 0.25, 0, 1) * (dx > 0.2)
    rgb = rgb + c * 0.35 * rim[..., None]
    a = (inside * 255).astype(np.uint8); a = cv2.GaussianBlur(a, (0, 0), 1.2)
    base.alpha_composite(Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), a])))

def drop_shadow(base, mask, off=(10, 18), blur=14, alpha=0.55):
    a = np.array(mask.filter(ImageFilter.GaussianBlur(blur))) * alpha
    sh = Image.new('RGBA', (W, W), (0, 0, 0, 0)); sh.putalpha(Image.fromarray(a.astype(np.uint8)))
    base.alpha_composite(sh, off)

def paint(base, mask, rgba):
    lay = Image.new('RGBA', (W, W), rgba); lay.putalpha(ImageChops_mul(mask, rgba[3])); base.alpha_composite(lay)

def ImageChops_mul(mask, a):
    return Image.fromarray((np.array(mask).astype(np.float32) * a / 255).astype(np.uint8))

def emboss_glyph(base, m, col=(255, 236, 190, 255), depth=3):
    """Gold-foil glyph printed on an object."""
    dark = Image.new('RGBA', (W, W), (60, 30, 0, 160)); dark.putalpha(ImageChops_mul(m, 140))
    base.alpha_composite(dark, (depth, depth))
    arr = np.array(m).astype(np.float32)
    h = cv2.GaussianBlur(arr, (0, 0), 3); gy = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=5)
    shade = np.clip(0.85 - gy / (np.abs(gy).max() + 1e-6) * 0.5, 0.4, 1.3)
    c = np.array(col[:3], float) * shade[..., None]
    base.alpha_composite(Image.fromarray(np.dstack([np.clip(c, 0, 255).astype(np.uint8), arr.astype(np.uint8)])))

def cap_and_hook(base, cx, top):
    d = ImageDraw.Draw(base)
    d.ellipse([cx - 22, top - 62, cx + 22, top - 18], outline=(200, 170, 90, 255), width=8)
    d.rounded_rectangle([cx - 46, top - 30, cx + 46, top + 18], 10, fill=(214, 178, 92, 255))
    for x in range(int(cx - 40), int(cx + 41), 14): d.line([(x, top - 26), (x, top + 14)], fill=(150, 115, 45, 255), width=4)
    d.line([(cx - 40, top - 22), (cx + 40, top - 22)], fill=(255, 235, 170, 255), width=4)

# ---------------- objects ----------------
def ornament(app, col, glyph_col=(255, 236, 190, 255)):
    def f(base):
        cx, cy, r = W / 2, W * 0.56, W * 0.3
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
        drop_shadow(base, m); shade_sphere(base, cx, cy, r, col)
        emboss_glyph(base, ImageChops_mul(gmask(app, r * 1.0, cx, cy + 6), 255), glyph_col)
        cap_and_hook(base, cx, cy - r + 6)
    return f

def gift(app, box, ribbon):
    def f(base):
        x0, y0, x1, y1 = W * 0.2, W * 0.36, W * 0.8, W * 0.84
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).rectangle([x0, y0, x1, y1], fill=255); drop_shadow(base, m)
        d = ImageDraw.Draw(base)
        # box body with side shading
        yy = np.linspace(0, 1, int(y1 - y0))[:, None]; xx = np.linspace(0, 1, int(x1 - x0))[None, :]
        c = np.array(hexc(box)[:3], float) * (1.05 - 0.35 * xx - 0.15 * yy)[..., None]
        base.alpha_composite(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert('RGBA'), (int(x0), int(y0)))
        d.rectangle([x0 - 16, y0 - 34, x1 + 16, y0 + 30], fill=hexc(box)); d.rectangle([x0 - 16, y0 + 18, x1 + 16, y0 + 30], fill=tuple(int(v * 0.6) for v in hexc(box)[:3]))
        cx = W / 2; rb = hexc(ribbon)
        d.rectangle([cx - 26, y0 - 34, cx + 26, y1], fill=rb)
        d.rectangle([cx - 26, y0 - 34, cx - 14, y1], fill=tuple(min(255, int(v * 1.25)) for v in rb[:3]))
        # bow
        dk = tuple(int(v * 0.6) for v in rb[:3]) + (255,)
        for s in (-1, 1):
            bx = [cx - 130, y0 - 118, cx - 14, y0 - 30] if s < 0 else [cx + 14, y0 - 118, cx + 130, y0 - 30]
            d.ellipse(bx, fill=rb); d.ellipse([bx[0] + 26, bx[1] + 24, bx[2] - 26, bx[3] - 22], fill=dk)
            d.polygon([(cx, y0 - 40), (cx + s * 70, y0 + 40), (cx + s * 30, y0 + 50)], fill=rb)
        d.ellipse([cx - 30, y0 - 66, cx + 30, y0 - 14], fill=rb)
        # tag with the brand glyph
        tx, ty = x0 + 38, y0 + 70
        d.rounded_rectangle([tx, ty, tx + 150, ty + 150], 22, fill=(250, 244, 228, 255))
        d.line([(tx + 75, ty), (cx - 26, y0 + 30)], fill=(120, 90, 60, 255), width=4)
        g = gmask(app, 108, tx + 75, ty + 78)
        paint(base, g, hexc(box) if sum(hexc(box)[:3]) < 600 else rb)
    return f

def bell(app, col):
    def f(base):
        cx = W / 2; top, bot = W * 0.2, W * 0.76
        poly = [(cx - 60, top + 40), (cx - 90, top + 140), (cx - 118, bot - 60), (cx - 175, bot), (cx + 175, bot), (cx + 118, bot - 60), (cx + 90, top + 140), (cx + 60, top + 40)]
        m = Image.new('L', (W, W), 0); md = ImageDraw.Draw(m); md.polygon(poly, fill=255); md.ellipse([cx - 60, top, cx + 60, top + 90], fill=255)
        drop_shadow(base, m)
        xx = np.linspace(-1, 1, W)[None, :] * np.ones((W, 1))
        c = np.array(hexc(col)[:3], float) * (0.55 + 0.6 * np.cos(np.clip(xx * 2.2 + 0.7, -3, 3)) ** 2)[..., None]
        base.alpha_composite(Image.fromarray(np.dstack([np.clip(c, 0, 255).astype(np.uint8), np.array(m)])))
        d = ImageDraw.Draw(base)
        d.ellipse([cx - 175, bot - 22, cx + 175, bot + 22], fill=tuple(int(v * 0.7) for v in hexc(col)[:3]) + (255,))
        d.ellipse([cx - 34, bot - 4, cx + 34, bot + 58], fill=hexc(col))
        # holly on top
        for s in (-1, 1): d.ellipse([cx + s * 60 - 55, top - 30, cx + s * 60 + 55, top + 20], fill=(30, 110, 50, 255))
        for dx in (-18, 0, 18): d.ellipse([cx + dx - 16, top - 22, cx + dx + 16, top + 10], fill=(220, 30, 40, 255))
        emboss_glyph(base, gmask(app, 150, cx, W * 0.53), (255, 250, 230, 255))
    return f

def stocking(app, col):
    def f(base):
        pts = [(W * 0.38, W * 0.2), (W * 0.66, W * 0.2), (W * 0.66, W * 0.55), (W * 0.62, W * 0.72), (W * 0.48, W * 0.84), (W * 0.24, W * 0.86), (W * 0.2, W * 0.74), (W * 0.32, W * 0.62), (W * 0.38, W * 0.52)]
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).polygon(pts, fill=255); m = m.filter(ImageFilter.GaussianBlur(6)).point(lambda v: 255 if v > 128 else 0)
        drop_shadow(base, m)
        rng = np.random.default_rng(3)
        c = np.array(hexc(col)[:3], float) + rng.normal(0, 10, (W, W, 1))
        knit = (np.sin(np.mgrid[0:W, 0:W][1] / 6.0) * 10)[..., None]
        base.alpha_composite(Image.fromarray(np.dstack([np.clip(c + knit, 0, 255).astype(np.uint8), np.array(m)])))
        d = ImageDraw.Draw(base)
        d.rounded_rectangle([W * 0.33, W * 0.13, W * 0.71, W * 0.28], 30, fill=(250, 248, 240, 255))
        d.ellipse([W * 0.2, W * 0.73, W * 0.33, W * 0.87], fill=(250, 248, 240, 255))
        emboss_glyph(base, gmask(app, 120, W * 0.52, W * 0.46), (255, 250, 235, 255))
    return f

def snowglobe(app, col):
    def f(base):
        cx, cy, r = W / 2, W * 0.46, W * 0.27
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255); drop_shadow(base, m)
        d = ImageDraw.Draw(base)
        d.polygon([(cx - r * 0.95, W * 0.68), (cx + r * 0.95, W * 0.68), (cx + r * 1.1, W * 0.84), (cx - r * 1.1, W * 0.84)], fill=(110, 60, 30, 255))
        d.rectangle([cx - r * 1.1, W * 0.8, cx + r * 1.1, W * 0.84], fill=(80, 40, 20, 255))
        inside = Image.new('RGBA', (W, W), (0, 0, 0, 0)); idr = ImageDraw.Draw(inside)
        idr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=hexc(col, 255))
        idr.ellipse([cx - r * 1.1, cy + r * 0.45, cx + r * 1.1, cy + r * 1.6], fill=(245, 248, 255, 255))
        inside.putalpha(m); base.alpha_composite(inside)
        gm = gmask(app, r * 1.0, cx, cy - 6); paint(base, gm, (255, 255, 255, 255))
        rr = random.Random(app); d = ImageDraw.Draw(base)
        for _ in range(40):
            a, t = rr.uniform(0, 6.28), rr.uniform(0, 0.9) * r
            x, y = cx + t * math.cos(a), cy + t * math.sin(a); s = rr.uniform(2, 5)
            d.ellipse([x - s, y - s, x + s, y + s], fill=(255, 255, 255, 220))
        # glass highlight
        hl = Image.new('L', (W, W), 0); ImageDraw.Draw(hl).arc([cx - r * 0.82, cy - r * 0.82, cx + r * 0.82, cy + r * 0.82], 200, 260, fill=200, width=16)
        base.alpha_composite(Image.merge('RGBA', [Image.new('L', (W, W), 255)] * 3 + [hl.filter(ImageFilter.GaussianBlur(3))]))
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 255, 255, 120), width=5)
    return f

def candycane(app, col):
    def f(base):
        lay = Image.new('L', (W, W), 0); d = ImageDraw.Draw(lay)
        cx = W * 0.55
        d.arc([cx - 150, W * 0.16, cx + 50, W * 0.42], 180, 360, fill=255, width=60)
        d.line([(cx + 20, W * 0.29), (cx + 20, W * 0.86)], fill=255, width=60)
        drop_shadow(base, lay)
        stripes = np.zeros((W, W), np.uint8); yy, xx = np.mgrid[0:W, 0:W]; stripes[((xx + yy) // 34) % 2 == 0] = 255
        white = Image.new('RGBA', (W, W), (252, 250, 245, 255)); white.putalpha(lay); base.alpha_composite(white)
        red = Image.new('RGBA', (W, W), hexc(col)); red.putalpha(Image.fromarray((np.array(lay) & stripes))); base.alpha_composite(red)
        sh = Image.new('RGBA', (W, W), (255, 255, 255, 0)); shm = cv2.erode(np.array(lay), np.ones((5, 5), np.uint8), 6)
        # bow tag with glyph
        d2 = ImageDraw.Draw(base); tx, ty = W * 0.16, W * 0.52
        d2.ellipse([tx, ty, tx + 190, ty + 190], fill=(30, 110, 55, 255)); d2.ellipse([tx + 8, ty + 8, tx + 182, ty + 182], outline=(214, 178, 92, 255), width=6)
        paint(base, gmask(app, 120, tx + 95, ty + 95), (255, 255, 255, 255))
    return f

def wreath(app, col):
    def f(base):
        cx, cy = W / 2, W * 0.52
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).ellipse([cx - 240, cy - 240, cx + 240, cy + 240], fill=255); drop_shadow(base, m)
        d = ImageDraw.Draw(base); rr = random.Random(app)
        for i in range(160):
            a = rr.uniform(0, 6.283); t = rr.uniform(150, 225)
            x, y = cx + t * math.cos(a), cy + t * math.sin(a); g = rr.randint(60, 140)
            d.ellipse([x - 34, y - 16, x + 34, y + 16], fill=(20, g, 40, 255))
        for i in range(14):
            a = i / 14 * 6.283 + 0.2; x, y = cx + 190 * math.cos(a), cy + 190 * math.sin(a)
            d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=(215, 25, 35, 255)); d.ellipse([x - 8, y - 10, x, y - 2], fill=(255, 200, 200, 255))
        paint(base, gmask(app, 190, cx, cy), hexc(col))
        # bow at bottom
        by = cy + 210
        d.polygon([(cx, by), (cx - 90, by - 50), (cx - 90, by + 50)], fill=(200, 20, 30, 255))
        d.polygon([(cx, by), (cx + 90, by - 50), (cx + 90, by + 50)], fill=(200, 20, 30, 255))
        d.ellipse([cx - 26, by - 26, cx + 26, by + 26], fill=(230, 40, 50, 255))
    return f

def mug(app, col):
    def f(base):
        x0, y0, x1, y1 = W * 0.22, W * 0.32, W * 0.66, W * 0.82
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).rounded_rectangle([x0, y0, x1, y1], 40, fill=255); drop_shadow(base, m)
        d = ImageDraw.Draw(base)
        d.arc([x1 - 50, y0 + 70, x1 + 110, y0 + 230], 270, 90, fill=hexc(col), width=34)
        xx = np.linspace(0, 1, W)[None, :] * np.ones((W, 1))
        c = np.array(hexc(col)[:3], float) * (1.1 - 0.5 * np.abs(xx - 0.38))[..., None]
        base.alpha_composite(Image.fromarray(np.dstack([np.clip(c, 0, 255).astype(np.uint8), np.array(m)])))
        d.ellipse([x0, y0 - 30, x1, y0 + 30], fill=(250, 245, 235, 255))
        for i, (dx, dy) in enumerate([(-40, -20), (0, -36), (40, -18), (-10, -8), (24, 0)]):
            d.ellipse([(x0 + x1) / 2 + dx - 28, y0 + dy - 28, (x0 + x1) / 2 + dx + 28, y0 + dy + 28], fill=(255, 252, 248, 255))
        for k in range(3):
            sx = (x0 + x1) / 2 - 60 + k * 60
            d.arc([sx - 30, y0 - 200, sx + 30, y0 - 100], 90, 270, fill=(255, 255, 255, 110), width=10)
            d.arc([sx - 30, y0 - 120, sx + 30, y0 - 40], 270, 90, fill=(255, 255, 255, 110), width=10)
        emboss_glyph(base, gmask(app, 150, (x0 + x1) / 2, (y0 + y1) / 2 + 30), (255, 250, 235, 255))
    return f

def star(app, col):
    def f(base):
        cx, cy = W / 2, W * 0.52; pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5; r = 270 if i % 2 == 0 else 120
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).polygon(pts, fill=255); drop_shadow(base, m)
        glow = Image.new('RGBA', (W, W), hexc(col, 255)); glow.putalpha(m.filter(ImageFilter.GaussianBlur(30))); base.alpha_composite(glow)
        d = ImageDraw.Draw(base)
        for i in range(10):
            a, b = pts[i], pts[(i + 1) % 10]
            light = 1.15 if i in (8, 9, 0, 1) else 0.75
            c = tuple(min(255, int(v * light)) for v in hexc(col)[:3]) + (255,)
            d.polygon([(cx, cy), a, b], fill=c)
        paint(base, gmask(app, 120, cx, cy + 6), (120, 60, 0, 255))
    return f

def cookie(app, col):
    def f(base):
        cx, cy = W / 2, W * 0.52
        m = Image.new('L', (W, W), 0); md = ImageDraw.Draw(m)
        md.ellipse([cx - 90, W * 0.12, cx + 90, W * 0.38], fill=255)
        md.rounded_rectangle([cx - 120, W * 0.33, cx + 120, W * 0.72], 70, fill=255)
        md.rounded_rectangle([cx - 250, W * 0.36, cx + 250, W * 0.47], 50, fill=255)
        md.rounded_rectangle([cx - 140, W * 0.6, cx - 30, W * 0.88], 50, fill=255); md.rounded_rectangle([cx + 30, W * 0.6, cx + 140, W * 0.88], 50, fill=255)
        drop_shadow(base, m)
        rng = np.random.default_rng(5); c = np.array(hexc(col)[:3], float) + rng.normal(0, 12, (W, W, 1))
        base.alpha_composite(Image.fromarray(np.dstack([np.clip(c, 0, 255).astype(np.uint8), np.array(m)])))
        ed = cv2.morphologyEx(np.array(m), cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8))
        icing = cv2.erode(np.array(m), np.ones((3, 3), np.uint8), iterations=14); icing = cv2.morphologyEx(icing, cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8), iterations=3)
        wi = Image.new('RGBA', (W, W), (255, 255, 255, 255)); wi.putalpha(Image.fromarray(icing)); base.alpha_composite(wi)
        d = ImageDraw.Draw(base)
        for y in (W * 0.22,): d.ellipse([cx - 46, y - 10, cx - 22, y + 14], fill=(40, 20, 10, 255)); d.ellipse([cx + 22, y - 10, cx + 46, y + 14], fill=(40, 20, 10, 255))
        paint(base, gmask(app, 110, cx, W * 0.53), (255, 255, 255, 255))
    return f

def sweater_ball(app, col):  # yarn ball
    def f(base):
        cx, cy, r = W / 2, W * 0.54, W * 0.3
        m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255); drop_shadow(base, m)
        shade_sphere(base, cx, cy, r, col, hi=(80, 80, 80))
        lines = Image.new('RGBA', (W, W), (0, 0, 0, 0)); ld = ImageDraw.Draw(lines)
        for k in range(14):
            a = k * 0.45
            ld.arc([cx - r * 1.4 + k * 8, cy - r * 0.9 - k * 3, cx + r * 0.6 + k * 8, cy + r * 1.1], 200 + k * 4, 340, fill=(255, 255, 255, 60), width=6)
        lines.putalpha(ImageChops_mul(lines.split()[3], 255)); 
        mm = Image.new('RGBA', (W, W), (0, 0, 0, 0)); mm.paste(lines, (0, 0), m); base.alpha_composite(mm)
        emboss_glyph(base, gmask(app, r * 1.0, cx, cy), (255, 250, 235, 255))
        d = ImageDraw.Draw(base); d.line([(cx + r * 0.7, cy + r * 0.7), (cx + r * 1.2, cy + r * 1.1), (cx + r * 1.4, cy + r * 0.95)], fill=hexc(col), width=12)
    return f

PROPS = {
    'instagram': ornament('instagram', 'C13584'),
    'tiktok':    candycane('tiktok', 'E5202E'),
    'snapchat':  snowglobe('snapchat', '3A7BD5'),
    'youtube':   gift('youtube', 'D7261E', 'F4D36B'),
    'whatsapp':  wreath('whatsapp', 'F6F1E3'),
    'spotify':   ornament('spotify', '1DB954'),
    'discord':   cookie('discord', 'B8763E'),
    'netflix':   stocking('netflix', 'C1121F'),
    'photos':    snowglobe('photos', '6A3FA0'),
    'camera':    ornament('camera', '9AA3AD', (40, 40, 40, 255)),
    'pinterest': star('pinterest', 'F4C542'),
    'reddit':    mug('reddit', 'E05420'),
    'phone':     candycane('phone', '1E8F3E'),
    'safari':    ornament('safari', '2C6FD6'),
    'messages':  gift('messages', '2E8B3A', 'E5202E'),
    'music':     bell('music', 'E2B23C'),
    'gmail':     gift('gmail', 'F4F1E8', 'D7261E'),
    'maps':      star('maps', 'E8C35A'),
    'x':         sweater_ball('x', '2B2B2B'),
    'roblox':    gift('roblox', '3A3A3A', 'E5202E'),
    'weather':   snowglobe('weather', '1E4F8A'),
    'notes':     mug('notes', 'F2C94C'),
    'settings':  cookie('settings', 'A86A35'),
    'clock':     wreath('clock', 'F4D36B'),
}

import re as _re
_SRC = open(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'App', 'Icons', 'AppCatalog.swift')).read()
BRAND = {''.join(ch for ch in n.lower() if ch.isalnum()): h for n, h in _re.findall(r'A\("([^"]+)",[^\n]*?"([0-9A-Fa-f]{6})"', _SRC)}

def prop_for(app):
    if app in PROPS: return PROPS[app]
    col = BRAND.get(app, 'C0392B')
    kinds = [lambda: ornament(app, col), lambda: gift(app, col, 'F4D36B'), lambda: snowglobe(app, col), lambda: mug(app, col),
             lambda: stocking(app, col), lambda: bell(app, col), lambda: star(app, col)]
    return kinds[sum(map(ord, app)) % len(kinds)]()

def render(app):
    base = plate('7A1218', '4A070C', noise=6, vignette=0.35, seed=1)
    # soft bokeh lights in the plate
    b = Image.new('RGBA', (W, W), (0, 0, 0, 0)); bd = ImageDraw.Draw(b); rr = random.Random(app + 'b')
    for _ in range(9):
        x, y, s = rr.uniform(0, W), rr.uniform(0, W), rr.uniform(20, 50)
        bd.ellipse([x - s, y - s, x + s, y + s], fill=(255, 210, 140, 60))
    base.alpha_composite(b.filter(ImageFilter.GaussianBlur(10)))
    prop_for(app)(base)
    return finish(base)

if __name__ == '__main__':
    out = os.path.join(OUT, 'northPole'); os.makedirs(out, exist_ok=True)
    from make_packs import APPS
    for a in (sys.argv[1:] or APPS):
        render(a).save(os.path.join(out, a + '.jpg'), quality=88, optimize=True)
    print('ok')
