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
COL = json.load(open(os.path.join(ROOT, 'tools', 'arttiles', 'theme_colors.json')))

# How the logo is finished on each theme's photo icons (default: clean white).
FINISH = {}
for t in ('goldRush', 'countdown', 'gingerbread', 'harvest', 'goldenHour', 'catppuccinLatte', 'espresso'): FINISH[t] = 'gold'
for t in ('cyberRed', 'tokyoNeon', 'neonVolt', 'synthwave84', 'vaporwave', 'arcade', 'lavaLamp', 'tokyoNight', 'brainrot', 'auraFarm', 'lightTrails'): FINISH[t] = 'neon'
for t in ('carbon', 'monoNoir', 'midnightGlass', 'nord', 'oneDark', 'villainHour'): FINISH[t] = 'chrome'
for t in ('arctic', 'frostbite', 'northPole', 'citySnow', 'skiLodge', 'alpine', 'silentNight'): FINISH[t] = 'frost'
for t in ('twinkle', 'evergreen', 'candyCane'): FINISH[t] = 'lights'
for t in ('handheldGreen', 'pixelQuest', 'blockBuilder'): FINISH[t] = 'pixel'
for t in ('popArt', 'heroSplash', 'stickerBomb'): FINISH[t] = 'comic'
for t in ('chalkboard', 'sketchbook'): FINISH[t] = 'chalk'
for t in ('borealis', 'jellyfish', 'lavenderHaze', 'candyPop', 'milkyWay', 'deepSpace', 'sakuraNight', 'catppuccin', 'rosePine', 'toyBox'): FINISH[t] = 'holo'
for t in ('ember', 'campfire', 'volcano', 'pumpkinNight', 'desertNight', 'sunsetDrive'): FINISH[t] = 'ember'
for t in ('rainyDay', 'poolDay', 'oceanDeep', 'koiPond', 'tropical'): FINISH[t] = 'glass'
for t in ('loveLetter', 'crush', 'bloom', 'cherryBlossom', 'hotCocoa'): FINISH[t] = 'rose'
for t in ('forest', 'matcha', 'maple', 'rainforest', 'everforest', 'gruvbox', 'kanagawa'): FINISH[t] = 'carved'
for t in ('haunt', 'blockNight', 'dracula', 'nightOwl'): FINISH[t] = 'slime'
FINISH['thunder'] = 'neon'
for t in ('paperWhite', 'solarized', 'rosePineDawn'): FINISH[t] = 'ink'


def hexrgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def finish_layer(gm, kind, acc):
    """RGBA logo layer for a finish: metal gradients, neon tube with glow, frost, or bulb dots."""
    yy = np.linspace(0, 1, W)[:, None]
    if kind == 'gold':
        band = 0.5 + 0.5 * np.cos((yy * 3.2 + 0.3) * np.pi)
        c = np.array([255, 236, 160]) * band[..., None] + np.array([176, 118, 30]) * (1 - band[..., None])
    elif kind == 'chrome':
        band = 0.5 + 0.5 * np.cos((yy * 2.6 + 0.15) * np.pi)
        c = np.array([250, 250, 255]) * band[..., None] + np.array([96, 100, 112]) * (1 - band[..., None])
    elif kind == 'frost':
        c = np.array([236, 246, 255]) * (1 - yy[..., None] * 0.25) + np.array([150, 200, 255]) * yy[..., None] * 0.25
    else:
        c = np.full((W, 1, 3), 255.0)
    c = np.broadcast_to(c, (W, W, 3)).astype(np.uint8)
    lay = Image.fromarray(c).convert('RGBA'); lay.putalpha(gm)
    out = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    if kind == 'holo':
        yy2, xx2 = np.mgrid[0:W, 0:W] / W
        h = (xx2 * 0.8 + yy2 * 0.6) % 1.0
        hsv = np.stack([h * 255, np.full_like(h, 110), np.full_like(h, 255)], -1).astype(np.uint8)
        hl = Image.fromarray(hsv, 'HSV').convert('RGBA')
        gl = Image.new('RGBA', (W, W), (255, 255, 255, 0)); gl.putalpha(gm.filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * 0.7))); out.alpha_composite(gl)
        hl.putalpha(gm); out.alpha_composite(hl)
        shine = np.clip(1 - np.abs(xx2 + yy2 - 0.8) * 7, 0, 1) * 200
        sl = Image.new('RGBA', (W, W), (255, 255, 255, 0)); sl.putalpha(Image.fromarray(np.minimum(shine, np.array(gm)).astype(np.uint8))); out.alpha_composite(sl)
        return out
    if kind == 'ember':
        for r, col, k in ((18, (255, 70, 0), 1.3), (7, (255, 150, 20), 1.2)):
            g = Image.new('RGBA', (W, W), col + (0,)); g.putalpha(gm.filter(ImageFilter.GaussianBlur(r)).point(lambda v, k=k: min(255, int(v * k)))); out.alpha_composite(g)
        c = np.array([255, 250, 200]) * (1 - yy[..., None]) + np.array([255, 120, 20]) * yy[..., None]
        f = Image.fromarray(np.broadcast_to(c, (W, W, 3)).astype(np.uint8)).convert('RGBA'); f.putalpha(gm); out.alpha_composite(f)
        return out
    if kind == 'glass':
        sh = Image.new('RGBA', (W, W), (0, 30, 60, 0)); sh.putalpha(gm.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.35))); out.alpha_composite(sh, (3, 5))
        c = np.array([255, 255, 255]) * (1 - yy[..., None]) + np.array([200, 235, 255]) * yy[..., None]
        f = Image.fromarray(np.broadcast_to(c, (W, W, 3)).astype(np.uint8)).convert('RGBA'); f.putalpha(gm.point(lambda v: int(v * 0.78))); out.alpha_composite(f)
        top = Image.new('RGBA', (W, W), (255, 255, 255, 0)); top.putalpha(Image.fromarray((np.array(gm, np.float32) * np.clip(0.62 - yy, 0, 1) * 0.9).astype(np.uint8))); out.alpha_composite(top)
        er = np.array(gm.filter(ImageFilter.MinFilter(5)), np.float32)
        rim = np.clip(np.array(gm, np.float32) - er, 0, 255)
        rl = Image.new('RGBA', (W, W), (255, 255, 255, 0)); rl.putalpha(Image.fromarray(rim.astype(np.uint8))); out.alpha_composite(rl)
        rng = np.random.default_rng(7); from PIL import ImageDraw
        d = ImageDraw.Draw(out); gma = np.array(gm)
        for _ in range(26):
            x, y = rng.integers(10, W - 10, 2); r = int(rng.integers(2, 6))
            if gma[y, x] > 120:
                d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 255, 255, 150)); d.ellipse((x - r // 2, y - r // 2, x, y), fill=(255, 255, 255, 255))
        return out
    if kind == 'rose':
        band = 0.5 + 0.5 * np.cos((yy * 3.0 + 0.2) * np.pi)
        c = np.array([255, 226, 222]) * band[..., None] + np.array([190, 110, 110]) * (1 - band[..., None])
        f = Image.fromarray(np.broadcast_to(c, (W, W, 3)).astype(np.uint8)).convert('RGBA')
        gl = Image.new('RGBA', (W, W), (255, 150, 180, 0)); gl.putalpha(gm.filter(ImageFilter.GaussianBlur(10)).point(lambda v: int(v * 0.6))); out.alpha_composite(gl)
        f.putalpha(gm); out.alpha_composite(f)
        from PIL import ImageDraw
        d = ImageDraw.Draw(out); rng = np.random.default_rng(11); gma = np.array(gm)
        for _ in range(5):
            for _t in range(40):
                x, y = rng.integers(20, W - 20, 2)
                if gma[y, x] > 140: break
            s2 = int(rng.integers(5, 10))
            d.polygon([(x, y - s2), (x + 2, y - 2), (x + s2, y), (x + 2, y + 2), (x, y + s2), (x - 2, y + 2), (x - s2, y), (x - 2, y - 2)], fill=(255, 255, 255, 235))
        return out
    if kind == 'carved':
        a = np.array(gm, np.float32) / 255
        dk = Image.new('RGBA', (W, W), (20, 12, 4, 0)); dk.putalpha(Image.fromarray((a * 115).astype(np.uint8))); out.alpha_composite(dk)
        sh = np.clip(a - np.roll(np.roll(a, 4, 0), 4, 1), 0, 1)   # top-left inner shadow
        hi = np.clip(a - np.roll(np.roll(a, -3, 0), -3, 1), 0, 1)  # bottom-right lip catches light
        sl = Image.new('RGBA', (W, W), (0, 0, 0, 0)); sl.putalpha(Image.fromarray((sh * 230).astype(np.uint8))); out.alpha_composite(sl)
        hl = Image.new('RGBA', (W, W), (255, 236, 200, 0)); hl.putalpha(Image.fromarray((hi * 220).astype(np.uint8))); out.alpha_composite(hl)
        return out
    if kind == 'slime':
        col = (120, 255, 90) if acc[1] >= acc[2] else (150, 120, 255)
        if acc[0] > 150 and acc[1] < 100: col = (255, 60, 80)
        a = np.array(gm, np.float32)
        drip = a.copy(); rng = np.random.default_rng(5)
        for x in rng.integers(0, W, 10):
            col_a = a[:, max(0, x - 3):x + 4].max(1); ys = np.nonzero(col_a > 150)[0]
            if not len(ys): continue
            y0 = ys.max(); L = int(rng.integers(12, 34)); w = int(rng.integers(3, 6))
            yy3, xx3 = np.mgrid[0:W, 0:W]
            m = (np.abs(xx3 - x) <= w * (1 - (yy3 - y0) / (L * 1.4))) & (yy3 >= y0) & (yy3 < y0 + L)
            drip[m] = 255
            bulb = (xx3 - x) ** 2 + (yy3 - (y0 + L)) ** 2 < (w + 1) ** 2; drip[bulb] = 255
        dm = Image.fromarray(drip.astype(np.uint8))
        g = Image.new('RGBA', (W, W), col + (0,)); g.putalpha(dm.filter(ImageFilter.GaussianBlur(12)).point(lambda v: min(255, int(v * 1.1)))); out.alpha_composite(g)
        f = Image.new('RGBA', (W, W), col + (0,)); f.putalpha(dm); out.alpha_composite(f)
        hl = Image.new('RGBA', (W, W), (255, 255, 255, 0)); hl.putalpha(Image.fromarray(np.clip(a - np.roll(a, 4, 0), 0, 255).astype(np.uint8)).point(lambda v: int(v * 0.6))); out.alpha_composite(hl)
        return out
    if kind == 'ink':
        rng = np.random.default_rng(9)
        a = np.array(gm.filter(ImageFilter.GaussianBlur(1.2)), np.float32)
        grain = 0.75 + 0.25 * rng.random((W, W))
        ink = (min(acc[0], 60), min(acc[1], 50), max(80, min(acc[2], 140))) if sum(acc) > 300 else acc
        f = Image.new('RGBA', (W, W), tuple(int(v) for v in ink) + (0,)); f.putalpha(Image.fromarray((a * grain * 0.9).astype(np.uint8)))
        pm = gm.filter(ImageFilter.MaxFilter(23)).filter(ImageFilter.GaussianBlur(1.2))
        sh = Image.new('RGBA', (W, W), (0, 0, 0, 0)); sh.putalpha(pm.filter(ImageFilter.GaussianBlur(6)).point(lambda v: int(v * 0.45))); out.alpha_composite(sh, (3, 6))
        pad = Image.new('RGBA', (W, W), (255, 252, 244, 0)); pad.putalpha(pm)
        out.alpha_composite(pad); out.alpha_composite(f); return out
    if kind == 'pixel':
        n = 22; px = gm.resize((n, n), Image.BOX).point(lambda v: 255 if v > 110 else 0).resize((W, W), Image.NEAREST)
        sh = Image.new('RGBA', (W, W), (0, 0, 0, 0)); sh.putalpha(px.point(lambda v: int(v * 0.8))); out.alpha_composite(sh, (6, 6))
        col = tuple(int(v * .45 + 255 * .55) for v in acc)
        p = Image.new('RGBA', (W, W), col + (0,)); p.putalpha(px); out.alpha_composite(p)
        grid = np.zeros((W, W), np.uint8); st = W // n
        grid[::st, :] = 60; grid[:, ::st] = 60
        gl = Image.new('RGBA', (W, W), (0, 0, 0, 0)); gl.putalpha(Image.fromarray(np.minimum(grid, np.array(px)))); out.alpha_composite(gl)
        return out
    if kind == 'comic':
        st = gm.filter(ImageFilter.MaxFilter(13)); blk = Image.new('RGBA', (W, W), (12, 12, 12, 0)); blk.putalpha(st); out.alpha_composite(blk, (5, 6)); out.alpha_composite(blk)
        fill = (255, 214, 0) if sum(acc) < 200 or acc[2] > acc[0] else acc
        f = Image.new('RGBA', (W, W), fill + (0,)); f.putalpha(gm); out.alpha_composite(f)
        yy2, xx2 = np.mgrid[0:W, 0:W]; dots = ((xx2 % 12 - 6) ** 2 + (yy2 % 12 - 6) ** 2 < 7).astype(np.uint8) * 70
        dl = Image.new('RGBA', (W, W), (255, 255, 255, 0)); dl.putalpha(Image.fromarray(np.minimum(dots, np.array(gm)))); out.alpha_composite(dl)
        return out
    if kind == 'chalk':
        rng = np.random.default_rng(3); noise = (rng.random((W, W)) > 0.28).astype(np.float32)
        m = np.array(gm.filter(ImageFilter.GaussianBlur(0.8)), np.float32) * noise * 0.92
        c = Image.new('RGBA', (W, W), (246, 246, 238, 0)); c.putalpha(Image.fromarray(m.astype(np.uint8))); out.alpha_composite(c)
        return out
    if kind == 'neon':
        for r, k in ((16, 1.0), (6, 1.0)):
            gl = Image.new('RGBA', (W, W), acc + (0,)); gl.putalpha(gm.filter(ImageFilter.GaussianBlur(r)).point(lambda v: min(255, int(v * 1.6 * k))))
            out.alpha_composite(gl)
        core = Image.new('RGBA', (W, W), tuple(int(v * .3 + 255 * .7) for v in acc) + (0,)); core.putalpha(gm); out.alpha_composite(core)
        return out
    if kind == 'frost':
        gl = Image.new('RGBA', (W, W), (170, 220, 255, 0)); gl.putalpha(gm.filter(ImageFilter.GaussianBlur(10)).point(lambda v: int(v * 0.9))); out.alpha_composite(gl)
    if kind == 'lights':
        import cv2
        from PIL import ImageDraw
        faint = lay.copy(); faint.putalpha(gm.point(lambda v: int(v * 0.22))); out.alpha_composite(faint)
        cs, _ = cv2.findContours((np.array(gm) > 120).astype(np.uint8), cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
        dots = Image.new('RGBA', (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(dots)
        cols = [(255, 70, 70), (255, 210, 80), (90, 230, 120), (90, 170, 255), (255, 140, 220)]; k = 0
        for c in cs:
            c = c[:, 0, :]; L = len(c)
            if L < 20: continue
            n = max(3, int(L / 15))
            for i in range(n):
                x, y = c[int(i * L / n)]; cc = cols[k % len(cols)]; k += 1
                d.ellipse((x - 5, y - 5, x + 5, y + 5), fill=cc + (255,)); d.ellipse((x - 2, y - 3, x + 1, y), fill=(255, 255, 255, 200))
        glow = dots.filter(ImageFilter.GaussianBlur(7)); out.alpha_composite(glow); out.alpha_composite(glow); out.alpha_composite(dots)
        return out
    out.alpha_composite(lay); return out


def pool(t):
    ps = sorted(glob.glob(os.path.join(PHOTOS, t + '_w*.jpg')))
    wp = os.path.join(PHOTOS, t + '.jpg')
    ims = [Image.open(p).convert('RGB') for p in ps]
    if os.path.exists(wp): ims.append(Image.open(wp).convert('RGB'))
    # keep photos with something in them; a flat one makes a blank tile
    busy = [im for im in ims if np.array(im.convert('L'), np.float32).std() > 26]
    if t == 'goldRush':   # Money talks: most icons are close-ups of a real bill
        sys.path.insert(0, os.path.join(ROOT, 'tools', 'arttiles')); import fetch
        bill = Image.open(fetch.path('File:US one dollar bill, obverse, series 2009.jpg')).convert('RGB')
        bill = ImageEnhance.Color(bill).enhance(1.25)
        busy = busy[:2] + [bill] * 4
    return busy or ims


def crops(im, n, seed):
    """n different square windows over a photo, spread out so neighbours don't repeat."""
    rng = np.random.default_rng(seed); w, h = im.size; out = []
    for k in range(n):
        side = int(min(w, h) * rng.uniform(0.42, 0.78))
        x = int(rng.uniform(0, w - side)); y = int(rng.uniform(0, h - side))
        out.append(im.crop((x, y, x + side, y + side)))
    return out


def tile(crop, app, kind='white', acc=(255, 255, 255)):
    bg = crop.resize((W, W), Image.LANCZOS)
    bg = ImageEnhance.Contrast(ImageEnhance.Color(bg).enhance(1.12)).enhance(1.06)
    a = np.array(bg, np.float32)
    yy, xx = np.mgrid[0:W, 0:W] / W
    lum = (a @ [0.299, 0.587, 0.114]).mean()
    # dark wash behind the logo, stronger on bright photos so white always reads
    r = np.sqrt((xx - .5) ** 2 + (yy - .5) ** 2)
    wash = np.clip(1 - r / 0.55, 0, 1) ** 1.6 * (0.30 + 0.35 * max(0, (lum - 90) / 165))
    if kind == 'lights': wash = np.clip(1 - r / 0.62, 0, 1) ** 1.4 * 0.55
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
    bg.alpha_composite(finish_layer(gm, kind, acc))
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
    kind = FINISH.get(t, 'white'); acc = hexrgb(COL.get(t, {}).get('acc', 'FFFFFF'))
    for i, app in enumerate(APPS):
        tile(windows[order[i % len(windows)]], app, kind, acc).save(os.path.join(out, app + '.jpg'), quality=78, optimize=True)
    return len(APPS)


if __name__ == '__main__':
    for t in sys.argv[1:] or list(PACKS):
        print(t, build(t), flush=True)
