"""QA fixes (v0.6.50): real studio photos (ElevenLabs) replace weak or wrong hero objects.

Sources: src/el_sheetA.png (white background) and src/el_sheetB.png (black background).
"""
import os, sys, numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import grab_cut, lum_cut, drop_shadow, up, trim
import make_widgets as mw

HERE = os.path.dirname(__file__); OUT = os.path.join(HERE, '..', '..', 'Resources', 'Cutouts')
A = Image.open(os.path.join(HERE, 'src', 'el_sheetA.png')).convert('RGB')
B = Image.open(os.path.join(HERE, 'src', 'el_sheetB.png')).convert('RGB')

def piece(sheet, box, how='grab', pad=24):
    x0, y0, x1, y1 = box; W, H = sheet.size
    im = sheet.crop((max(0, x0 - pad), max(0, y0 - pad), min(W, x1 + pad), min(H, y1 + pad)))
    im = up(im, 1.6)
    if how == 'lum': c = lum_cut(im, lo=0.06, hi=0.38)
    else: c = grab_cut(im)
    return drop_shadow(c, op=0.0 if how == 'lum' else 0.45)

def save(img, t, n):
    img.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=88, method=5); print('wrote', t, n)

FROG = piece(A, (100, 75, 365, 292))
LOCKET = piece(A, (548, 40, 724, 302))
LAVENDER = piece(A, (880, 6, 1180, 345))
CACTUS = piece(A, (128, 336, 316, 682))
FLOAT = piece(A, (506, 368, 772, 672))
PENCILS = piece(A, (916, 360, 1156, 682))
JELLY = piece(B, (24, 96, 392, 692), 'lum')
EMBER = piece(B, (456, 86, 752, 540), 'lum')
MASK = piece(B, (828, 236, 1264, 484))

if __name__ == '__main__':
    save(FROG, 'rainforest', 1); save(LOCKET, 'crush', 1); save(LAVENDER, 'lavenderHaze', 1)
    save(CACTUS, 'desertNight', 1); save(JELLY, 'jellyfish', 1); save(EMBER, 'ember', 1)
    save(FLOAT, 'oceanDeep', 3); save(PENCILS, 'sketchbook', 3); save(MASK, 'heroSplash', 3)
    # second looks that were the same object again on a plain card: a real photo look instead
    for t in ('rainforest', 'jellyfish', 'lavenderHaze', 'desertNight', 'carbon'):
        c = mw.alt_look(t)
        if c is not None: save(c, t, 3)
