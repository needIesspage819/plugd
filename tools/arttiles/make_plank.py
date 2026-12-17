"""c24 = an empty floating wall shelf (plank, brackets and wall shadow) in the theme's wood, 1024 x 200.
The Shelf wall widget stands live objects (TV, snow globe, jar, record player) on it. The plank's top face
starts at y = 40 of 200."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic
from make_shelf import plank, WOODS, OUT


def empty_shelf(t, W=1024, H=200):
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    seed = sum(map(ord, t)); col = WOODS[seed % len(WOODS)]
    top_y = 40; pw = W - 60; x0 = 30
    topf = Image.new('RGBA', (pw, 26), tuple(int(min(255, c * 1.18)) for c in col) + (255,))
    tf = np.array(topf, np.float32); tf[..., :3] *= np.linspace(0.85, 1.05, 26)[:, None, None]
    topf = Image.fromarray(tf.clip(0, 255).astype(np.uint8))
    sh = Image.new('L', (W, H), 0); ImageDraw.Draw(sh).rectangle((x0 + 10, top_y + 26, x0 + pw - 10, top_y + 70), fill=120)
    shim = Image.new('RGBA', (W, H), (0, 0, 0, 0)); shim.putalpha(sh.filter(ImageFilter.GaussianBlur(18))); out.alpha_composite(shim)
    for bx in (x0 + 110, x0 + pw - 140):
        bm = Image.new('L', (30, 60), 0); ImageDraw.Draw(bm).polygon([(0, 0), (29, 0), (29, 8), (8, 59), (0, 59)], fill=255)
        out.alpha_composite(_plastic(bm, (40, 40, 44), bevel=4, gloss=0.6), (bx, top_y + 48))
    out.alpha_composite(topf, (x0, top_y))
    out.alpha_composite(plank(pw, 30, col, seed), (x0, top_y + 22))
    return out


if __name__ == '__main__':
    for t in sys.argv[1:]:
        empty_shelf(t).save(os.path.join(OUT, f'{t}_c24.webp'), 'WEBP', quality=86, method=5); print(t, flush=True)
