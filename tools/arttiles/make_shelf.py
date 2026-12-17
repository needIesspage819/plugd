"""c4 = floating wall shelf diorama: a shaded wood (or glass) plank on brackets with the theme's objects standing on it."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, hx
import spec
ROOT = os.path.join(os.path.dirname(__file__), '..', '..'); OUT = os.path.join(ROOT, 'Resources', 'Cutouts')
HERO_ON_SHELF = {'loveLetter', 'rainforest', 'lavenderHaze', 'desertNight', 'crush', 'sketchbook'}
WOODS = [(150, 98, 58), (96, 62, 40), (196, 160, 118), (60, 44, 34)]

def trim(im):
    a = np.array(im)[..., 3]; ys, xs = np.where(a > 20)
    return im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)) if len(xs) else im

def solid(im):
    """Object without its baked drop shadow: keep only fairly opaque pixels' alpha."""
    a = np.array(im, np.float32); al = a[..., 3]; rgb = a[..., :3]
    # baked shadows are dark and semi-transparent: drop alpha < 0.6 where the pixel is near black
    dark = rgb.max(2) < 40; al = np.where(dark & (al < 170), 0, al)
    a[..., 3] = al; return Image.fromarray(a.astype(np.uint8))

def plank(W, H, col, seed):
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 6, fill=255)
    p = _plastic(m, col, bevel=8, gloss=0.25, seed=seed); a = np.array(p, np.float32)
    rng = np.random.default_rng(seed); g = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), sigmaX=30, sigmaY=0.7)
    a[..., :3] *= (0.9 + 0.12 * np.sin(g * 4 + np.linspace(0, 6, W)[None, :]))[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))

def shelf(t, size=(1024, 480)):
    W, H = size; out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    # one photo item in the middle (no repeats possible), real 3D theme props either side
    n = 1 if t in HERO_ON_SHELF else 3
    mid = Image.open(os.path.join(OUT, f'{t}_c{n}.webp')).convert('RGBA')
    from make_props import PROPS
    keys = sorted(PROPS); sd = sum(map(ord, t)); k1 = keys[sd % 3]; k2 = keys[(sd // 3 + 1 + sd % 3) % 3]
    if k2 == k1: k2 = keys[(keys.index(k1) + 1) % 3]
    objs = [PROPS[k1][0](t), mid, PROPS[k2][0](t)]; rel = [PROPS[k1][1] * 0.78, 1.0, PROPS[k2][1] * 0.78]
    objs = [trim(solid(o)) if i == 1 else o for i, o in enumerate(objs)]
    seed = sum(map(ord, t)); col = WOODS[seed % len(WOODS)]
    top_y = H - 92; pw = W - 120; x0 = 60
    # top face (seen slightly from above) and front edge
    topf = Image.new('RGBA', (pw, 26), tuple(int(min(255, c * 1.18)) for c in col) + (255,))
    tf = np.array(topf, np.float32); tf[..., :3] *= np.linspace(0.85, 1.05, 26)[:, None, None]; topf = Image.fromarray(tf.clip(0, 255).astype(np.uint8))
    # wall shadow under the shelf
    sh = Image.new('L', (W, H), 0); ImageDraw.Draw(sh).rectangle((x0 + 10, top_y + 26, x0 + pw - 10, top_y + 70), fill=120)
    shim = Image.new('RGBA', (W, H), (0, 0, 0, 0)); shim.putalpha(sh.filter(ImageFilter.GaussianBlur(18))); out.alpha_composite(shim)
    for bx in (x0 + 90, x0 + pw - 120):   # brackets
        bm = Image.new('L', (30, 60), 0); ImageDraw.Draw(bm).polygon([(0, 0), (29, 0), (29, 8), (8, 59), (0, 59)], fill=255)
        out.alpha_composite(_plastic(bm, (40, 40, 44), bevel=4, gloss=0.6), (bx, top_y + 48))
    out.alpha_composite(topf, (x0, top_y))
    # objects stand on the top face
    slots = [0.15, 0.5, 0.85]
    hmax = top_y + 14 - 12
    for o, cx, r in zip(objs, slots, rel):
        al = np.array(o)[..., 3]; ys, xs = np.where(al > 120)   # body box (props keep their soft glow uncut)
        bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1; bw, bh = bx1 - bx0, by1 - by0
        s = min(hmax * r / bh, (pw * (0.44 if r == 1.0 else 0.26)) / bw)
        o = o.resize((max(1, int(o.width * s)), max(1, int(o.height * s))), Image.LANCZOS)
        bx0, by0, bw, bh = int(bx0 * s), int(by0 * s), int(bw * s), int(bh * s)
        ox = int(x0 + pw * cx - bw / 2); oy = top_y + 16 - bh
        cs = Image.new('L', (W, H), 0); ImageDraw.Draw(cs).ellipse((ox + bw * 0.12, top_y + 8, ox + bw * 0.88, top_y + 24), fill=170)
        csi = Image.new('RGBA', (W, H), (0, 0, 0, 0)); csi.putalpha(cs.filter(ImageFilter.GaussianBlur(6))); out.alpha_composite(csi)
        layer = Image.new('RGBA', (W, H), (0, 0, 0, 0)); layer.paste(o, (ox - bx0, oy - by0), o); out.alpha_composite(layer)
    out.alpha_composite(plank(pw, 30, col, seed), (x0, top_y + 22))
    return out

if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        shelf(t).save(os.path.join(OUT, t + '_c4.webp'), 'WEBP', quality=84, method=5); print(t, flush=True)
