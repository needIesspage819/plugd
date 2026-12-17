"""QA round 3: hero objects (_c1) whose cut-out was sliced by the photo's own edge (owl, toy car, pumpkins,
hands) become a real stamp, instant photo or framed print instead. Usage: fix_c1_frames.py"""
import os
import make_widgets as mw
from cutlib import polaroid, stamp, gilt_frame
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'Resources', 'Cutouts')
# theme: (c1 photo, kind, c3 photo or None, c3 kind)
FIX = {'nightOwl': ('nightOwl_w1', 'stamp', None, None),
       'toyBox': ('toyBox_w3', 'stamp', 'toyBox_w2', 'polaroid'),
       'pumpkinNight': ('pumpkinNight_w1', 'polaroid', None, None),
       'espresso': ('espresso_w1', 'woodframe', None, None)}
def make(t, ph, k, tilt):
    im = mw.photo(ph); mood = mw.MOOD.get(t, t); s = mw.seed(t + k)
    if k == 'stamp': return stamp(im, mood.upper(), '26', mw.font('bebas', 30), mw.font('serif', 40), tilt=tilt)
    if k == 'polaroid': return polaroid(im, mood, mw.font('caveat', 50), tilt=tilt)
    return gilt_frame(im, metal=(92, 70, 48), wood=True, seed=s, tilt=tilt // 2)
if __name__ == '__main__':
    for t, (p1, k1, p3, k3) in FIX.items():
        make(t, p1, k1, -5).save(os.path.join(OUT, f'{t}_c1.webp'), quality=90)
        if p3: make(t, p3, k3, 6).save(os.path.join(OUT, f'{t}_c3.webp'), quality=90)
        print(t)
