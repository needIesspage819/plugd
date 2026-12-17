"""c30/c31/c32 = retro handheld game console (no brand): shell with a see-through screen, the screen's glass,
and the screen mask, 512 x 512. Moulded plastic in the theme's colours. The Handheld widget puts a pixelated
theme photo with a little game HUD on the screen."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, drop_shadow
from make_tv import see_through
from make_widgets import seed, OUT
from materials import material, _mix
from make_widgets import COL
from cutlib import hx


def console(photo, shell=(200, 200, 194), btn=(150, 26, 70), dark=(40, 40, 46), size=512, tilt=4, sd=0):
    W, H = 380, 600; im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    def shape(box, r=0, ell=False, poly=None, w=W, h=H):
        m = Image.new('L', (w, h), 0); d = ImageDraw.Draw(m)
        if poly: d.polygon(poly, fill=255)
        elif ell: d.ellipse(box, fill=255)
        else: d.rounded_rectangle(box, r, fill=255)
        return m
    body = shape((0, 0, W - 1, H - 1), 28); bd = ImageDraw.Draw(body)
    bd.rectangle((W - 90, H - 90, W, H), fill=0); bd.pieslice((W - 180, H - 180, W - 1, H - 1), 0, 90, fill=255)
    im.alpha_composite(_plastic(body, shell, bevel=22, gloss=0.4, seed=sd))
    im.alpha_composite(_plastic(shape((26, 30, W - 26, 318), 20), dark, bevel=6, gloss=0.25, inset=True, seed=sd + 1))
    ImageDraw.Draw(im).ellipse((44, 152, 56, 164), fill=(230, 40, 60, 255))
    # screen
    sw, sh = 232, 212; ph = photo.convert('RGB').resize((sw, sh))
    scr = Image.new('RGBA', (sw, sh)); scr.paste(ph); m = shape((0, 0, sw - 1, sh - 1), 6, w=sw, h=sh); scr.putalpha(m)
    im.alpha_composite(scr, (82, 62))
    # d-pad, A/B, start/select, speaker
    cx, cy = 98, 412
    cross = Image.new("L", (W, H), 0); cd = ImageDraw.Draw(cross)
    cd.rounded_rectangle((cx - 50, cy - 16, cx + 50, cy + 16), 6, fill=255); cd.rounded_rectangle((cx - 16, cy - 50, cx + 16, cy + 50), 6, fill=255)
    im.alpha_composite(_plastic(shape((cx - 56, cy - 56, cx + 56, cy + 56), ell=True), _mix(shell, (0, 0, 0), 0.18), bevel=8, inset=True, gloss=0.1, seed=sd))
    im.alpha_composite(_plastic(cross, (34, 34, 40), bevel=7, gloss=0.5, seed=sd + 2))
    for k, (bx, by) in enumerate(((W - 70, 388), (W - 138, 422))):
        im.alpha_composite(_plastic(shape((bx - 34, by - 34, bx + 34, by + 34), ell=True), _mix(shell, (0, 0, 0), 0.2), bevel=8, inset=True, gloss=0.1))
        im.alpha_composite(_plastic(shape((bx - 27, by - 27, bx + 27, by + 27), ell=True), btn, dome=True, gloss=0.7, seed=sd + 3 + k))
    for sx in (118, 186):
        im.alpha_composite(_plastic(shape((sx, 498, sx + 54, 512), 7), (110, 110, 118), bevel=5, gloss=0.4))
    sp = Image.new('L', (W, H), 0); spd = ImageDraw.Draw(sp)
    for k in range(6): spd.line((W - 112 + k * 14, H - 38, W - 72 + k * 14, H - 78), fill=255, width=6)
    im.alpha_composite(_plastic(sp, _mix(shell, (0, 0, 0), 0.45), bevel=3, inset=True, gloss=0))
    return drop_shadow(im.rotate(tilt, resample=Image.BICUBIC, expand=True), blur=0.03, off=0.025, op=0.55, size=size)


def colours(t):
    kind, dcol, shell, band = material(t)
    acc = hx(COL.get(t, {}).get('acc', 'C03070'))
    body = shell if kind == 'plastic' else _mix(shell, acc, 0.15)
    if sum(body) > 690: body = _mix(body, (190, 192, 186), 0.5)
    return dict(shell=body, btn=_mix(acc, (0, 0, 0), 0.15))


if __name__ == '__main__':
    for t in sys.argv[1:]:
        ims, _ = see_through(console, sd=seed(t) % 1000, **colours(t))
        for n, im in zip((30, 31, 32), ims):
            im.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
