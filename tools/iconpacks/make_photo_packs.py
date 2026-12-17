"""Photo icon packs: every app gets its own real photo from the theme, with the app's logo set on it.

Each icon is a different crop of a different theme photo (never the same spot twice in a pack),
graded to the theme, with the white logo lifted off it by a soft shadow and a dark centre wash.
Output: Resources/IconPacks/<theme>/p/<app>.jpg (180 px).
Run: python3 tools/iconpacks/make_photo_packs.py [theme ...]
"""
import os, sys, glob, json, zlib
import numpy as np
from PIL import Image, ImageFilter, ImageOps, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
PHOTOS = os.path.join(ROOT, 'Resources', 'Photos')
OUT = os.path.join(ROOT, 'Resources', 'IconPacks')
sys.path.insert(0, HERE)
from make_packs import glyph_src, APPS, PACKS  # noqa: E402

S, W = 180, 360


def pool(t):
    ps = sorted(glob.glob(os.path.join(PHOTOS, t + '_w*.jpg')))
    wp = os.path.join(PHOTOS, t + '.jpg')
    ims = [Image.open(p).convert('RGB') for p in ps]
    if os.path.exists(wp): ims.append(Image.open(wp).convert('RGB'))
    # keep photos with something in them; a flat one makes a blank tile
    busy = [im for im in ims if np.array(im.convert('L'), np.float32).std() > 26]
    return busy or ims


def crops(im, n, seed):
    """n different square windows over a photo, spread out so neighbours don't repeat."""
    rng = np.random.default_rng(seed); w, h = im.size; out = []
    for k in range(n):
        side = int(min(w, h) * rng.uniform(0.42, 0.78))
        x = int(rng.uniform(0, w - side)); y = int(rng.uniform(0, h - side))
        out.append(im.crop((x, y, x + side, y + side)))
    return out


def tile(crop, app):
    bg = crop.resize((W, W), Image.LANCZOS)
    bg = ImageEnhance.Contrast(ImageEnhance.Color(bg).enhance(1.12)).enhance(1.06)
    a = np.array(bg, np.float32)
    yy, xx = np.mgrid[0:W, 0:W] / W
    lum = (a @ [0.299, 0.587, 0.114]).mean()
    # dark wash behind the logo, stronger on bright photos so white always reads
    r = np.sqrt((xx - .5) ** 2 + (yy - .5) ** 2)
    wash = np.clip(1 - r / 0.55, 0, 1) ** 1.6 * (0.30 + 0.35 * max(0, (lum - 90) / 165))
    a *= (1 - wash)[..., None]
    a *= (1 - 0.18 * np.clip((r - .45) / .3, 0, 1))[..., None]          # light vignette
    bg = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert('RGBA')
    g = int(W * 0.50); m = glyph_src(app).resize((g, g), Image.LANCZOS)
    gm = Image.new('L', (W, W), 0); gm.paste(m, ((W - g) // 2, (W - g) // 2))
    sh = gm.filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * 0.75))
    shl = Image.new('RGBA', (W, W), (0, 0, 0, 0)); shl.putalpha(sh)
    bg.alpha_composite(shl, (0, 6))
    rim = gm.filter(ImageFilter.MaxFilter(5)).point(lambda v: int(v * 0.35))
    rl = Image.new('RGBA', (W, W), (0, 0, 0, 0)); rl.putalpha(rim); bg.alpha_composite(rl)
    wl = Image.new('RGBA', (W, W), (255, 255, 255, 0)); wl.putalpha(gm); bg.alpha_composite(wl)
    # thin glass rim so the tile reads as an icon, not a photo scrap
    edge = Image.new('L', (W, W), 0)
    from PIL import ImageDraw
    ImageDraw.Draw(edge).rounded_rectangle((3, 3, W - 4, W - 4), int(W * 0.225), outline=70, width=4)
    el = Image.new('RGBA', (W, W), (255, 255, 255, 0)); el.putalpha(edge); bg.alpha_composite(el)
    return bg.convert('RGB').resize((S, S), Image.LANCZOS)


def build(t):
    ims = pool(t)
    if not ims: return 0
    seed = zlib.crc32(t.encode())
    per = -(-len(APPS) // len(ims))
    windows = [c for i, im in enumerate(ims) for c in crops(im, per, seed + i)]
    order = np.random.default_rng(seed).permutation(len(windows))
    out = os.path.join(OUT, t, 'p'); os.makedirs(out, exist_ok=True)
    for i, app in enumerate(APPS):
        tile(windows[order[i % len(windows)]], app).save(os.path.join(out, app + '.jpg'), quality=78, optimize=True)
    return len(APPS)


if __name__ == '__main__':
    for t in sys.argv[1:] or list(PACKS):
        print(t, build(t), flush=True)
