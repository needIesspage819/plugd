"""c29 = an advent calendar board, 1024 x 480: a framed wooden (or painted) box with 24 numbered doors in
6 x 4 cells, all shut. The Advent calendar widget opens one door a day in December and shows a piece of the
theme's photo behind each open door. Door layout must match AdventFace in Shared/Cutouts.swift."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic
from make_shelf import plank, WOODS, OUT
from materials import material, _mix
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH

# Door number in each cell, reading order (shuffled like a real calendar). Same list in Swift.
ORDER = [7, 19, 2, 13, 24, 10, 15, 4, 21, 9, 1, 17, 11, 22, 6, 18, 3, 14, 20, 5, 16, 8, 23, 12]
W, H, M = 1024, 480, 38
FONT = '/usr/share/fonts/truetype/crosextra/Caladea-Bold.ttf'
PHOTOS = os.path.join(os.path.dirname(__file__), '..', '..', 'Resources', 'Photos')


def cell(i):
    c, r = i % 6, i // 6
    cw, ch = (W - 2 * M) / 6, (H - 2 * M) / 4
    return M + c * cw + 7, M + r * ch + 7, M + (c + 1) * cw - 7, M + (r + 1) * ch - 7


def board(t):
    """The theme's own picture printed on card, doors cut into it (dashed perforation, number, little tab),
    in a wooden or painted frame, like a real picture advent calendar."""
    seed = sum(map(ord, t)); f = FINISH.get(t, 'white')
    frame = {'lights': (150, 28, 34), 'frost': (150, 28, 34), 'rose': (236, 206, 206), 'neon': (30, 30, 38),
             'slime': (30, 30, 38), 'gold': (96, 28, 30), 'chrome': (60, 62, 70)}.get(f)
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 22, fill=255)
    if frame is None:
        out.alpha_composite(plank(W, H, WOODS[seed % len(WOODS)], seed)); out.putalpha(m)
    else:
        out.alpha_composite(_plastic(m, frame, bevel=14, gloss=0.25, seed=seed))
    ph = Image.open(os.path.join(PHOTOS, f'{t}.jpg')).convert('RGB')
    pw, phh = W - 2 * (M - 12), H - 2 * (M - 12)
    k = max(pw / ph.width, phh / ph.height); ph = ph.resize((int(ph.width * k) + 1, int(ph.height * k) + 1), Image.LANCZOS)
    ph = ph.crop(((ph.width - pw) // 2, int((ph.height - phh) * 0.42), (ph.width - pw) // 2 + pw, int((ph.height - phh) * 0.42) + phh))
    # printed card: a touch warmer and softer than the photo, with paper grain
    a = np.array(ph, np.float32) * 0.92 + 10
    a += np.random.default_rng(seed).normal(0, 3, a.shape[:2])[..., None]
    card = Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA')
    inner = Image.new('L', card.size, 0); ImageDraw.Draw(inner).rounded_rectangle((0, 0, pw - 1, phh - 1), 10, fill=255); card.putalpha(inner)
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0)); sm = Image.new('L', (W, H), 0)
    ImageDraw.Draw(sm).rounded_rectangle((M - 12, M - 10, W - M + 12, H - M + 16), 12, fill=170); sh.putalpha(sm.filter(ImageFilter.GaussianBlur(6)))
    out.alpha_composite(sh); out.alpha_composite(card, (M - 12, M - 12))
    ov = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(ov); font = ImageFont.truetype(FONT, 44)
    for i, n in enumerate(ORDER):
        x0, y0, x1, y1 = cell(i)
        # perforation: short dashes, dark then light, so it reads on any picture
        for off, col in ((1, (0, 0, 0, 120)), (0, (255, 250, 238, 230))):
            for (ax, ay, bx, by) in ((x0, y0, x1, y0), (x1, y0, x1, y1), (x1, y1, x0, y1), (x0, y1, x0, y0)):
                L = max(abs(bx - ax), abs(by - ay)); steps = int(L // 9)
                for k in range(0, steps, 2):
                    u0, u1 = k / steps, min(1, (k + 1) / steps)
                    d.line((ax + (bx - ax) * u0 + off, ay + (by - ay) * u0 + off, ax + (bx - ax) * u1 + off, ay + (by - ay) * u1 + off), fill=col, width=2)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        # number on a soft round seal so it stays readable
        d.ellipse((cx - 27, cy - 27, cx + 27, cy + 27), fill=(0, 0, 0, 60))
        d.text((cx, cy + 1), str(n), font=font, fill=(255, 244, 214), anchor='mm', stroke_width=3, stroke_fill=(90, 24, 24))
    out.alpha_composite(ov)
    return out


if __name__ == '__main__':
    for t in sys.argv[1:]:
        board(t).save(os.path.join(OUT, f'{t}_c29.webp'), 'WEBP', quality=86, method=5); print(t, flush=True)
