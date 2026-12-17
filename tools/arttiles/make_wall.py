"""c25 = a lit wall (brick, painted brick or concrete) for the Neon sign widget, 1024 x 480.
The wall's kind and colour follow the theme's finish, so neon hangs on a different wall in each family."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from materials import material
from make_shelf import OUT
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH


def _noise(rng, H, W, s, k):
    n = rng.normal(0, 1, (H // s + 2, W // s + 2)).astype(np.float32)
    im = Image.fromarray(((n * 40) + 128).clip(0, 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    return (np.array(im, np.float32) - 128) / 40 * k


def brick(W, H, base, mortar, rng, bw=150, bh=52, gap=7, var=0.13):
    a = np.zeros((H, W, 3), np.float32); a[:] = mortar
    a += _noise(rng, H, W, 6, 6)[..., None]; a *= 0.82
    for r, y in enumerate(range(-bh // 2, H, bh + gap)):
        off = (r % 2) * (bw + gap) // 2 - rng.integers(0, 40)
        for x in range(off - bw, W, bw + gap):
            c = np.array(base, np.float32) * (1 + rng.uniform(-var, var)) * (1 + rng.uniform(-0.03, 0.03, 3))
            y0, y1, x0, x1 = max(0, y), min(H, y + bh), max(0, x), min(W, x + bw)
            if y1 <= y0 or x1 <= x0: continue
            blk = np.ones((y1 - y0, x1 - x0, 3), np.float32) * c
            blk += (_noise(rng, y1 - y0 + 8, x1 - x0 + 8, 9, 9) + _noise(rng, y1 - y0 + 8, x1 - x0 + 8, 2, 3))[:y1 - y0, :x1 - x0, None]
            if rng.random() < 0.12: blk *= 0.88  # a few soot-dark bricks
            blk[:3] *= 1.07; blk[-4:] *= 0.78; blk[:, :2] *= 1.04; blk[:, -3:] *= 0.86
            a[y0:y1, x0:x1] = blk
    return a


def concrete(W, H, base, rng):
    """Board-formed architectural concrete: panels that differ a little in tone, fine grain and pores,
    faint rain streaks, bevelled seams and recessed tie holes."""
    a = np.zeros((H, W, 3), np.float32); a[:] = base
    for px in range(0, W, 512):          # each cast panel its own shade
        for py in range(0, H, 160):
            a[py:py + 160, px:px + 512] *= 1 + rng.uniform(-0.05, 0.05)
    a += (_noise(rng, H, W, 80, 5) + _noise(rng, H, W, 14, 2.5) + _noise(rng, H, W, 1, 3.5))[..., None]
    st = np.clip(_noise(rng, 8, W, 3, 1)[:1], 0, None)            # streaks run down from the seams
    yy = np.arange(H, dtype=np.float32)[:, None] % 160 / 160
    a -= (st * (1 - yy) * 7)[..., None]
    pores = Image.new('L', (W, H), 0); dp = ImageDraw.Draw(pores)
    for _ in range(900):
        x, y, r = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0.6, 1.8)
        dp.ellipse((x - r, y - r, x + r, y + r), fill=int(rng.uniform(60, 140)))
    a -= np.array(pores.filter(ImageFilter.GaussianBlur(0.6)), np.float32)[..., None] * 0.22
    dk = Image.new('L', (W, H), 0); lt = Image.new('L', (W, H), 0); dd, dl = ImageDraw.Draw(dk), ImageDraw.Draw(lt)
    for y in range(160, H, 160): dd.line((0, y, W, y), fill=110, width=2); dl.line((0, y + 2, W, y + 2), fill=70, width=1)
    for x in range(512, W, 512): dd.line((x, 0, x, H), fill=80, width=2); dl.line((x + 2, 0, x + 2, H), fill=50, width=1)
    for x in (256, 768):
        for y in (80, 240, 400):
            dd.ellipse((x - 9, y - 9, x + 9, y + 9), fill=120)          # recess
            dd.ellipse((x - 6, y - 7, x + 6, y + 5), fill=210)          # deep centre, lit from above
            dl.arc((x - 10, y - 8, x + 10, y + 11), 20, 160, fill=110, width=2)   # lower lip catches light
    a -= np.array(dk.filter(ImageFilter.GaussianBlur(1.0)), np.float32)[..., None] * 0.3
    a += np.array(lt.filter(ImageFilter.GaussianBlur(0.8)), np.float32)[..., None] * 0.25
    return a


def wall(t, W=1024, H=480):
    seed = sum(map(ord, t)); rng = np.random.default_rng(seed)
    f = FINISH.get(t, 'white')
    if f in ('chrome', 'glass', 'holo'):
        a = concrete(W, H, (128, 128, 130), rng)
    elif f in ('rose', 'lights', 'frost', 'chalk', 'ink', 'pixel', 'comic'):
        a = brick(W, H, (226, 222, 214), (200, 196, 188), rng, var=0.05)  # white painted brick
    elif f in ('neon', 'slime'):
        a = brick(W, H, (58, 46, 50), (34, 30, 32), rng)
    else:
        a = brick(W, H, (150, 66, 46), (120, 112, 100), rng)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    lit = 0.55 + 0.6 * np.exp(-(((xx - W / 2) / (W * 0.55)) ** 2 + ((yy - H * 0.45) / (H * 0.8)) ** 2))
    a *= lit[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA')


if __name__ == '__main__':
    for t in sys.argv[1:]:
        wall(t).save(os.path.join(OUT, f'{t}_c25.webp'), 'WEBP', quality=84, method=5); print(t, flush=True)
