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
    objs = [Image.open(os.path.join(OUT, f'{t}_c{n}.webp')).convert('RGBA') for n in (3,) if os.path.exists(os.path.join(OUT, f'{t}_c{n}.webp'))]
    try:
        from make_widgets import shelf_extra
        ex = shelf_extra(t)
    except Exception as e:
        print('extra failed', t, e); ex = None
    if ex is None and os.path.exists(os.path.join(OUT, f'{t}_c1.webp')): ex = Image.open(os.path.join(OUT, f'{t}_c1.webp')).convert('RGBA')
    if ex is not None: objs.insert(0, ex.convert('RGBA'))
    try:   # a pop-out card reads as a black box on a shelf: stand a second real object there instead
        import spec
        from make_widgets import alt_look
        if spec.S[t][1] in ('grab', 'grabr', 'stk', 'ink') and ex is not None:
            k1 = alt_look.last
            o2 = alt_look(t, salt='c4b', pick_photo=0, skip=(k1, 'window', 'polaroid'))
            if o2 is None:   # no other busy photo: the subject photo in a frame still differs from the cut-out on top
                from make_widgets import photo as _ph, seed as _sd
                from cutlib import gilt_frame
                o2 = gilt_frame(_ph(spec.S[t][3] if t in HERO_ON_SHELF else spec.S[t][0]), seed=_sd(t), tilt=-3)   # hero on the shelf: frame a different photo
            objs = objs[:1] + [o2.convert('RGBA')]
    except Exception as e:
        print('second shelf object failed', t, e)
    if t in HERO_ON_SHELF and os.path.exists(os.path.join(OUT, f'{t}_c1.webp')):   # the real studio object stands on the left
        objs = [Image.open(os.path.join(OUT, f'{t}_c1.webp')).convert('RGBA')] + objs[-1:]
    objs = [trim(solid(o)) for o in objs]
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
    slots = [0.33, 0.72] if len(objs) == 2 else [0.5]
    hmax = top_y + 14 - 12
    for o, cx in zip(objs, slots):
        s = min(hmax / o.height, (pw * 0.42) / o.width); o = o.resize((int(o.width * s), int(o.height * s)), Image.LANCZOS)
        if o is objs[-1] and len(objs) == 2: o = o.resize((int(o.width * 0.86), int(o.height * 0.86)), Image.LANCZOS)
        ox = int(x0 + pw * cx - o.width / 2); oy = top_y + 16 - o.height
        cs = Image.new('L', (W, H), 0); ImageDraw.Draw(cs).ellipse((ox + o.width * 0.12, top_y + 8, ox + o.width * 0.88, top_y + 24), fill=170)
        csi = Image.new('RGBA', (W, H), (0, 0, 0, 0)); csi.putalpha(cs.filter(ImageFilter.GaussianBlur(6))); out.alpha_composite(csi)
        out.alpha_composite(o, (ox, oy))
    out.alpha_composite(plank(pw, 30, col, seed), (x0, top_y + 22))
    return out

if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        shelf(t).save(os.path.join(OUT, t + '_c4.webp'), 'WEBP', quality=84, method=5); print(t, flush=True)
