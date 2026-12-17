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

REAL_OBJ = {'blockBuilder', 'bloom', 'candyCane', 'candyPop', 'carbon', 'catppuccinLatte', 'ember', 'gingerbread',
            'goldRush', 'hotCocoa', 'jellyfish', 'paperWhite', 'rainyDay', 'rosePine', 'stickerBomb', 'lavaLamp'}

def _hist(im):
    a = np.array(im.convert('RGBA').resize((160, 160)))
    keep = (a[..., 3] > 200) & (a[..., :3].min(2) < 235)
    hsv = cv2.cvtColor(a[..., :3], cv2.COLOR_RGB2HSV)
    h = cv2.calcHist([hsv], [0, 1], keep.astype(np.uint8) * 255, [18, 8], [0, 180, 0, 256]); return cv2.normalize(h, h).flatten()

def side_frame(t, avoid, src):
    """Small wood-framed print of the theme's photo least like what is already on the shelf."""
    from make_widgets import photo, P
    from cutlib import gilt_frame
    ws = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f.endswith('.jpg') and f[:-4] != src]
    ah = [_hist(a.crop((a.width // 4, a.height // 4, a.width * 3 // 4, a.height * 3 // 4))) for a in avoid] + [_hist(photo(src))]
    from make_board import RELATED
    if t in RELATED: ws = RELATED[t][:1]
    best = min(ws, key=lambda w: max(cv2.compareHist(_hist(photo(w)), h, cv2.HISTCMP_CORREL) for h in ah)) if ws else src
    fr = gilt_frame(photo(best), metal=(34, 33, 36), mat=(244, 242, 236), size=420, tilt=-4 if sum(map(ord, t)) % 2 else 4, seed=3)
    return trim(fr)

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
    # real images only: the theme's framed photo plus one real thing beside it (its real object cutout, or a
    # second photo of the theme in a small wood frame). No drawn props.
    c3 = Image.open(os.path.join(OUT, f'{t}_c3.webp')).convert('RGBA')
    if t in HERO_ON_SHELF:
        big = Image.open(os.path.join(OUT, f'{t}_c1.webp')).convert('RGBA'); side = side_frame(t, [c3], spec.S[t][0])
    elif t in REAL_OBJ and t not in __import__('make_board').RELATED:
        big = c3; side = trim(solid(Image.open(os.path.join(OUT, f'{t}_c1.webp')).convert('RGBA')))
    else:
        big = c3; side = side_frame(t, [c3], spec.S[t][0])
    big = trim(solid(big))
    sd = sum(map(ord, t)); left = sd % 2 == 0
    objs = [side, big] if left else [big, side]
    rel = [0.62, 1.0] if left else [1.0, 0.62]
    slots_ = [0.22, 0.6] if left else [0.4, 0.78]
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
    slots = slots_
    hmax = top_y + 14 - 12
    for o, cx, r in zip(objs, slots, rel):
        al = np.array(o)[..., 3]; ys, xs = np.where(al > 120)   # body box (props keep their soft glow uncut)
        bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1; bw, bh = bx1 - bx0, by1 - by0
        s = min(hmax * r / bh, (pw * (0.5 if r == 1.0 else 0.3)) / bw)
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
