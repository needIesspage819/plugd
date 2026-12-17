"""c12 = instant camera (small widget, 512px): a boxy moulded camera seen from the front with a big glass lens,
flash window, viewfinder, shutter button and a stripe in the theme colour. The print slot sits at the bottom edge
of the body; the widget slides a print of a theme photo out from under it (changes every hour)."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, _glass_sphere, hx
from make_widgets import COL, seed, OUT
from make_clock import torus
from materials import material

S = 512
BX0, BY0, BX1, BY1 = 60, 34, 452, 300   # body box; slot at BY1 - 22 (the widget uses 0.545 of the height)


def lens_glass(D):
    yy, xx = (np.mgrid[0:D, 0:D] / (D - 1) - 0.5) * 2; r = np.hypot(xx, yy)
    v = 0.06 + 0.10 * np.cos(r * 14) ** 2 * (r < 0.8) + 0.18 * (r > 0.92)
    col = np.dstack([v * 0.8, v * 0.85, v * 1.25])
    return Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))


def camera(t):
    acc = hx(COL.get(t, {}).get('acc', 'D8B25A'))
    rng = np.random.default_rng(seed(t))
    _, _, shell, lowc = material(t)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    # body with a darker lower half, like a two-tone moulding
    m = Image.new('L', (S, S), 0); ImageDraw.Draw(m).rounded_rectangle((BX0, BY0, BX1, BY1), 46, fill=255)
    body = _plastic(m, shell, bevel=22, gloss=0.45, seed=seed(t))
    lower = Image.new('L', (S, S), 0); ImageDraw.Draw(lower).rectangle((0, 190, S, S), fill=255)
    low = _plastic(m, lowc, bevel=22, gloss=0.35)
    low.putalpha(Image.fromarray(np.minimum(np.array(m), np.array(lower))))
    sh = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sm = m.filter(ImageFilter.GaussianBlur(14)).point(lambda v: v * 120 // 255)
    sh.putalpha(Image.fromarray(np.roll(np.array(sm), 14, 0))); out.alpha_composite(sh)
    out.alpha_composite(body); out.alpha_composite(low)
    d = ImageDraw.Draw(out)
    # theme stripe down the middle
    stripe = Image.new('L', (S, S), 0); ImageDraw.Draw(stripe).rectangle((236, BY0 + 2, 276, 190), fill=255)
    out.alpha_composite(_plastic(stripe, acc, bevel=4, gloss=0.6))
    # lens: chrome barrel, black ring, glass
    D = 168; cx, cy = 256, 168
    out.alpha_composite(torus(D, 0.62, (176, 176, 184), gloss=1.0), (cx - D // 2, cy - D // 2))
    d2 = int(D * 0.66); ring = torus(d2, 0.0, (30, 30, 34), gloss=0.6); out.alpha_composite(ring, (cx - d2 // 2, cy - d2 // 2))
    d3 = int(D * 0.5); out.alpha_composite(_glass_sphere(lens_glass(d3), d3, tint=acc), (cx - d3 // 2, cy - d3 // 2))
    # flash window (top left) with a faceted reflector
    fm = Image.new('L', (S, S), 0); ImageDraw.Draw(fm).rounded_rectangle((92, 58, 186, 108), 10, fill=255)
    fl = _plastic(fm, (222, 226, 232), bevel=6, gloss=0.9, inset=True)
    a = np.array(fl, np.float32); yy, xx = np.mgrid[0:S, 0:S]
    a[..., :3] *= (0.86 + 0.14 * np.sin(xx * 0.9))[..., None]; out.alpha_composite(Image.fromarray(a.clip(0, 255).astype(np.uint8)))
    # viewfinder (top right): dark glass with a glint
    vm = Image.new('L', (S, S), 0); ImageDraw.Draw(vm).rounded_rectangle((352, 62, 412, 104), 9, fill=255)
    out.alpha_composite(_plastic(vm, (28, 30, 36), bevel=5, gloss=1.0, inset=True))
    d.line((362, 70, 376, 70), fill=(255, 255, 255, 120), width=3)
    # shutter button on the front left, in the theme colour
    bm = Image.new('L', (S, S), 0); ImageDraw.Draw(bm).ellipse((100, 206, 140, 246), fill=255)
    out.alpha_composite(_plastic(bm, tuple(min(255, c + 20) for c in acc), bevel=10, gloss=0.9, dome=True))
    # print slot along the bottom edge
    slot = Image.new('L', (S, S), 0); ImageDraw.Draw(slot).rounded_rectangle((128, BY1 - 30, 384, BY1 - 16), 7, fill=255)
    out.alpha_composite(_plastic(slot, (14, 14, 16), bevel=4, gloss=0.2, inset=True))
    return out


if __name__ == '__main__':
    for t in sys.argv[1:]:
        camera(t).save(os.path.join(OUT, t + '_c12.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
