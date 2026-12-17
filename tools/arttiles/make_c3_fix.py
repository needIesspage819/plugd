"""QA round 2: replace weak second looks (_c3) - paper lanterns and plain pop-out cards - with a real-looking
stamp, instant photo or framed print of the theme's busiest other photo. Usage: make_c3_fix.py [theme ...]"""
import os, sys, numpy as np
import make_widgets as mw, spec
from cutlib import polaroid, stamp, gilt_frame, mason_jar
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'Resources', 'Cutouts')
WEAK = ['brainrot', 'campfire', 'lightTrails', 'milkyWay', 'tokyoNeon', 'villainHour',
        'bloom', 'catppuccinLatte', 'desertNight', 'espresso', 'hotCocoa', 'nightOwl', 'paperWhite',
        'pumpkinNight', 'rainyDay', 'rosePine', 'candyPop', 'lavenderHaze', 'stickerBomb']
def busy(n): return float(np.array(mw.photo(n).convert('L'), np.float32).std())
def make(t):
    src = spec.S[t][0]
    ws = [f[:-4] for f in sorted(os.listdir(mw.P)) if f.startswith(t + '_w') and f[:-4] != src]
    if not ws: return None
    ph = max(ws, key=busy); im = mw.photo(ph)
    s = mw.seed(t + 'c3fix'); tilt = [6, -5, 7, -6][s % 4]
    dark = float(np.array(im.convert('L'), np.float32).mean()) < 90
    kinds = ['stamp', 'polaroid', 'jar' if not dark else 'polaroid', 'woodframe', 'polaroid']
    if t in mw.STAMP: kinds.remove('stamp')
    if t in mw.FRAME: kinds = [k for k in kinds if 'frame' not in k]
    k = kinds[(WEAK.index(t) if t in WEAK else s) % len(kinds)]   # cycle so the set doesn't all turn out frames
    mood = mw.MOOD.get(t, t)
    if k == 'stamp': return stamp(im, mood.upper(), '26', mw.font('bebas', 30), mw.font('serif', 40), tilt=tilt)
    if k == 'polaroid': return polaroid(im, mood, mw.font('caveat', 50), tilt=tilt)
    if k == 'jar': return mason_jar(im, seed=s, sparks=False)
    if k == 'woodframe': return gilt_frame(im, metal=[(120, 76, 42), (92, 70, 48), (150, 92, 46)][s % 3], wood=True, seed=s, tilt=tilt // 2)
    return gilt_frame(im, seed=s, tilt=tilt // 2)
if __name__ == '__main__':
    for t in sys.argv[1:] or WEAK:
        im = make(t)
        if im is None: print('skip', t); continue
        im.save(os.path.join(OUT, f'{t}_c3.webp'), quality=90); print(t)
