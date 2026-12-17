"""Art tile widgets: real photo / public-domain painting + bold themed type ("Money talks" style)."""
import os, math, random
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance
F = os.path.join(os.path.dirname(__file__), 'fonts')
FONTS = dict(anton='Anton-Regular', bebas='BebasNeue-Regular', abril='AbrilFatface-Regular', press='PressStart2P-Regular',
             monoton='Monoton-Regular', pacifico='Pacifico-Regular', bungee='Bungee-Regular', rubik='RubikMonoOne-Regular',
             serif='DMSerifDisplay-Regular', serifi='DMSerifDisplay-Italic', caveat='Caveat', creep='Creepster-Regular',
             vt='VT323-Regular', righteous='Righteous-Regular')
def font(name, size): return ImageFont.truetype(os.path.join(F, FONTS[name] + '.ttf'), size)
def hx(h): h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def crop(im, W, H, cx=0.5, cy=0.5, zoom=1.0):
    w, h = im.size; s = max(W / w, H / h) * zoom
    im = im.resize((max(W, int(w * s)), max(H, int(h * s))), Image.LANCZOS)
    w, h = im.size; x = int((w - W) * cx); y = int((h - H) * cy)
    return im.crop((x, y, x + W, y + H))

def paint(im, amt=1.0):
    a = np.array(im.convert('RGB'))
    s = cv2.stylization(a, sigma_s=30 + 30 * amt, sigma_r=0.25 + 0.15 * amt)
    d = cv2.detailEnhance(s, sigma_s=8, sigma_r=0.12)
    return Image.fromarray(d)

def grade(im, tint=None, amt=0.0, contrast=1.08, sat=1.1, bright=1.0):
    im = ImageEnhance.Contrast(im).enhance(contrast); im = ImageEnhance.Color(im).enhance(sat)
    im = ImageEnhance.Brightness(im).enhance(bright)
    if tint and amt:
        g = np.array(im.convert('L'), np.float32)[..., None] / 255
        t = np.array(hx(tint), np.float32)
        duo = (g * (255 * 0.55 + t * 0.6)).clip(0, 255)
        a = np.array(im, np.float32) * (1 - amt) + duo * amt
        im = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    return im

def duotone(im, dark, light):
    g = np.array(im.convert('L'), np.float32)[..., None] / 255
    a = np.array(hx(dark), np.float32) * (1 - g) + np.array(hx(light), np.float32) * g
    return Image.fromarray(a.astype(np.uint8))

def halftone(im, cell=9, ink='111111', paper=None):
    W, H = im.size; g = np.array(im.convert('L'), np.float32) / 255
    out = Image.new('RGB', (W, H), paper or (255, 255, 255)) if paper else im.copy()
    d = ImageDraw.Draw(out)
    for y in range(0, H, cell):
        for x in range(0, W, cell):
            v = 1 - g[min(H-1, y + cell // 2), min(W-1, x + cell // 2)]
            r = cell * 0.62 * math.sqrt(v)
            if r > 0.6: d.ellipse((x + cell/2 - r, y + cell/2 - r, x + cell/2 + r, y + cell/2 + r), fill=hx(ink))
    return out

def grain(im, amt=10, seed=1):
    a = np.array(im, np.float32); rng = np.random.default_rng(seed)
    a += rng.normal(0, amt, a.shape[:2])[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))

def vignette(im, amt=0.45):
    W, H = im.size; y, x = np.mgrid[0:H, 0:W]
    r = np.sqrt(((x - W/2) / (W/2)) ** 2 + ((y - H/2) / (H/2)) ** 2)
    m = (1 - amt * np.clip(r - 0.35, 0, 1) ** 1.6)[..., None]
    return Image.fromarray((np.array(im, np.float32) * m).clip(0, 255).astype(np.uint8))

def shade(im, side='bottom', amt=0.65, color='000000'):
    W, H = im.size; c = np.array(hx(color), np.float32)
    if side == 'bottom': t = np.linspace(0, 1, H)[:, None] * np.ones((1, W))
    elif side == 'top': t = np.linspace(1, 0, H)[:, None] * np.ones((1, W))
    elif side == 'left': t = np.ones((H, 1)) * np.linspace(1, 0, W)[None]
    else: t = np.ones((H, 1)) * np.linspace(0, 1, W)[None]
    t = (np.clip(t - 0.25, 0, 1) / 0.75) ** 1.5 * amt
    a = np.array(im, np.float32) * (1 - t[..., None]) + c * t[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))

def fit_font(name, text, maxw, maxh, start=400):
    s = start
    while s > 8:
        f = font(name, s); b = f.getbbox(text)
        if b[2] - b[0] <= maxw and b[3] - b[1] <= maxh: return f
        s = int(s * 0.94)
    return font(name, 8)

def text_layer(size, lines, fname, color, box, align='left', shadow=0.55, stroke=0, stroke_color='000000', spacing=0.02, glow=None, tracking=0):
    """lines placed inside box=(x0,y0,x1,y1); each line fills width where possible."""
    W, H = size; x0, y0, x1, y1 = box
    layer = Image.new('RGBA', size, (0, 0, 0, 0)); d = ImageDraw.Draw(layer)
    n = len(lines); lh = (y1 - y0) / n
    fonts = [fit_font(fname, t, x1 - x0, lh * (1 - spacing) * 1.0) for t in lines]
    smin = min(f.size for f in fonts)
    fonts = [font(fname, smin) for _ in lines]   # same size every line
    heights = [f.getbbox(t)[3] - f.getbbox(t)[1] for f, t in zip(fonts, lines)]
    total = sum(heights) + spacing * H * (n - 1)
    y = y0 + ((y1 - y0) - total) * (1.0 if align.endswith('bottom') else 0.0 if align.endswith('top') else 0.5)
    for f, t, h in zip(fonts, lines, heights):
        b = f.getbbox(t); w = b[2] - b[0]
        x = x0 if align.startswith('left') else x1 - w if align.startswith('right') else (x0 + x1 - w) / 2
        d.text((x - b[0], y - b[1]), t, font=f, fill=hx(color) + (255,), stroke_width=stroke, stroke_fill=hx(stroke_color) + (255,))
        y += h + spacing * H
    out = Image.new('RGBA', size, (0, 0, 0, 0))
    if glow:
        g = layer.split()[3].filter(ImageFilter.GaussianBlur(smin * 0.12))
        gl = Image.new('RGBA', size, hx(glow) + (0,)); gl.putalpha(g.point(lambda v: min(255, int(v * 1.6))))
        out = Image.alpha_composite(out, gl)
    if shadow:
        a = layer.split()[3].filter(ImageFilter.GaussianBlur(max(2, smin * 0.05)))
        sh = Image.new('RGBA', size, (0, 0, 0, 0)); sh.putalpha(a.point(lambda v: int(v * shadow)))
        out = Image.alpha_composite(out, sh.transform(size, Image.AFFINE, (1, 0, -smin * 0.02, 0, 1, -smin * 0.035)))
    return Image.alpha_composite(out, layer)

def compose(base, *layers):
    im = base.convert('RGBA')
    for l in layers: im = Image.alpha_composite(im, l)
    return im.convert('RGB')
