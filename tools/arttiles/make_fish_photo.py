"""Real photo fish and plants for the Fish tank widget: shared_fish0..3 (goldfish, neon tetra, betta,
angelfish, each facing right) and shared_tankfloor (real plant clumps behind a gravel bed and stone).
Sources are photo-real images made in Canva for this app (src/canva_*.png), cut off their white backdrop here."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageFilter, ImageEnhance
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import grab_cut
from make_fish import floor
from make_widgets import OUT
SRC = os.path.join(os.path.dirname(__file__), 'src')


def up(im, k=3):
    im = im.resize((im.width * k, im.height * k), Image.LANCZOS)
    return im.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))


def tight(im, pad=6):
    b = im.split()[3].point(lambda v: 255 if v > 24 else 0).getbbox(); im = im.crop(b)
    out = Image.new('RGBA', (im.width + 2 * pad, im.height + 2 * pad), (0, 0, 0, 0)); out.paste(im, (pad, pad)); return out


def fishes():
    sheet = Image.open(os.path.join(SRC, 'canva_fish_sheet.png')).convert('RGB')
    W, H = sheet.size
    for i, (x, y) in enumerate([(0, 0), (1, 0), (0, 1), (1, 1)]):
        q = up(sheet.crop((x * W // 2, y * H // 2, (x + 1) * W // 2, (y + 1) * H // 2)))
        rect = (0.02, 0.02, 0.98, 0.72) if i == 1 else (0.02, 0.02, 0.98, 0.98)  # the angelfish fin pokes into the tetra's square
        cut = tight(grab_cut(q, rect=rect, feather=1.0))
        cut = ImageEnhance.Color(cut).enhance(1.08)
        k = 240 / max(cut.size); cut = cut.resize((int(cut.width * k), int(cut.height * k)), Image.LANCZOS)
        cut.save(os.path.join(OUT, f'shared_fish{i}.webp'), 'WEBP', quality=90, method=5)
        print('fish', i, cut.size)


def plant_cut():
    p = up(Image.open(os.path.join(SRC, 'canva_aqua_plant.png')).convert('RGB'))
    return tight(grab_cut(p, feather=1.0), 0)


def red(im):
    """Same plant, leaves turned to a red stem-plant colour (hue rotate greens only)."""
    a = np.array(im); hsv = cv2.cvtColor(a[..., :3], cv2.COLOR_RGB2HSV).astype(np.int16)
    g = (hsv[..., 0] > 25) & (hsv[..., 0] < 95)
    hsv[..., 0] = np.where(g, (hsv[..., 0] + 128) % 180, hsv[..., 0]); hsv[..., 1] = np.where(g, np.clip(hsv[..., 1] * 1.1, 0, 255), hsv[..., 1])
    a[..., :3] = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB); return Image.fromarray(a, 'RGBA')


def tankfloor(W=600, H=170):
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    pc = plant_cut()
    # back to front: (centre x, height, flip, red, darken)
    for cx, h, flip, rd, dk in [(0.10, 150, False, False, 0.72), (0.33, 118, True, True, 0.8), (0.86, 160, True, False, 0.75),
                                (0.62, 104, False, False, 0.88), (0.20, 96, True, False, 1.0), (0.95, 90, False, True, 0.95)]:
        p = pc.transpose(Image.FLIP_LEFT_RIGHT) if flip else pc
        if rd: p = red(p)
        k = h / p.height; p = p.resize((int(p.width * k), h), Image.LANCZOS)
        p = ImageEnhance.Brightness(p).enhance(dk)
        out.alpha_composite(p, (int(cx * W - p.width / 2), H - 34 - h))
    out.alpha_composite(floor(W, H, plants=False))
    return out


if __name__ == '__main__':
    fishes()
    tankfloor().save(os.path.join(OUT, 'shared_tankfloor.webp'), 'WEBP', quality=88, method=5)
    print('floor ok')
