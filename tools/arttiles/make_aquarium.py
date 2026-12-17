"""c33/c34/c35 = fish tank (no brand): hood, rims and stand with a see-through tank, the glass shading and the
water mask, 512 x 512. The Fish tank widget fills the water with the theme photo, plants, bubbles and live fish."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, _shade, drop_shadow
from make_tv import see_through
from make_shelf import OUT
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH

TRIM = {'chrome': (190, 192, 200), 'gold': (206, 166, 84), 'rose': (224, 176, 168), 'holo': (200, 196, 226),
        'frost': (236, 240, 246), 'lights': (150, 28, 34), 'comic': (214, 40, 40), 'pixel': (60, 60, 70)}
STAND = {'neon': (30, 28, 36), 'slime': (30, 34, 30), 'ink': (26, 26, 30), 'chrome': (70, 72, 80), 'frost': (232, 234, 238),
         'rose': (240, 222, 220), 'gold': (60, 34, 30), 'holo': (226, 222, 240), 'pixel': (46, 46, 56)}


def tank(photo, trim=(34, 34, 38), stand=(118, 76, 44), size=512):
    W, H = 640, 500; im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    def shape(box, r=0, w=W, h=H):
        m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle(box, r, fill=255); return m
    gx0, gy0, gx1, gy1 = 24, 58, W - 24, 410
    # water: the photo sits behind the glass
    ph = photo.convert('RGB').resize((gx1 - gx0, gy1 - gy0)); im.paste(ph, (gx0, gy0))
    d = ImageDraw.Draw(im)
    # glass streaks and the far-corner seams, drawn over the water so the glass layer keeps them
    for x0, w0, a0 in ((gx0 + 30, 26, 70), (gx0 + 70, 8, 50), (gx1 - 60, 14, 40)):
        lay = Image.new('RGBA', (W, H), (0, 0, 0, 0)); ImageDraw.Draw(lay).polygon(
            [(x0, gy0 + 8), (x0 + w0, gy0 + 8), (x0 + w0 - 30, gy1 - 8), (x0 - 30, gy1 - 8)], fill=(255, 255, 255, a0))
        im.alpha_composite(lay)
    for x in (gx0 + 2, gx1 - 3):
        d.line([(x, gy0), (x, gy1)], fill=(20, 30, 30, 160), width=5)
    d.line([(gx0 + 40, gy0 + 4), (gx0 + 40, gy1)], fill=(0, 0, 0, 40), width=2)
    d.line([(gx1 - 40, gy0 + 4), (gx1 - 40, gy1)], fill=(0, 0, 0, 40), width=2)
    # hood with a lamp strip, and bottom rim
    im.alpha_composite(_plastic(shape((6, 0, W - 7, 70), 16), trim, bevel=10, gloss=0.45))
    d = ImageDraw.Draw(im); d.rounded_rectangle((60, 58, W - 61, 66), 4, fill=(255, 246, 214, 255))
    im.alpha_composite(_plastic(shape((14, gy1 - 6, W - 15, gy1 + 20), 6), trim, bevel=5, gloss=0.3))
    # stand
    st = _shade(W, H - gy1 - 20, stand, top=1.12, bot=0.7, noise=4)
    m = shape((0, 0, W - 1, H - gy1 - 21), 10, w=W, h=H - gy1 - 20); st.putalpha(m)
    im.alpha_composite(st, (0, gy1 + 20))
    d = ImageDraw.Draw(im); d.line([(0, gy1 + 22), (W, gy1 + 22)], fill=(255, 255, 255, 60), width=2)
    d.rounded_rectangle((W // 2 - 50, gy1 + 48, W // 2 + 50, gy1 + 56), 3, fill=(0, 0, 0, 70))
    return drop_shadow(im, blur=0.03, off=0.02, op=0.5, size=size)


def tank_for(photo, t):
    f = FINISH.get(t, '')
    return tank(photo, trim=TRIM.get(f, (34, 34, 38)), stand=STAND.get(f, (118, 76, 44)))


if __name__ == '__main__':
    for t in sys.argv[1:]:
        ims, scr = see_through(lambda p: tank_for(p, t))
        for n, im in zip((33, 34, 35), ims):
            im.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=86, method=5)
        ys, xs = np.nonzero(scr); H, W = scr.shape
        print(t, 'water', round(xs.min() / W, 4), round(ys.min() / H, 4), round(xs.max() / W, 4), round(ys.max() / H, 4), flush=True)
