"""Adds photo-pack icons for extra apps without touching the ones already made.
Run: python3 tools/iconpacks/add_photo_apps.py app1 app2 ...   (all themes)"""
import os, sys, zlib
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_photo_packs as mp

def add(t, apps):
    ims = mp.pool(t)
    if not ims: return 0
    seed = zlib.crc32(t.encode()) + 7919          # other windows than the first set
    per = -(-len(apps) // len(ims))
    windows = [c for i, im in enumerate(ims) for c in mp.crops(im, per, seed + i)]
    order = np.random.default_rng(seed).permutation(len(windows))
    out = os.path.join(mp.OUT, t, 'p')
    if not os.path.isdir(out): return 0
    kind = mp.FINISH.get(t, 'white'); acc = mp.hexrgb(mp.COL.get(t, {}).get('acc', 'FFFFFF'))
    for i, app in enumerate(apps):
        mp.tile(windows[order[i % len(windows)]], app, kind, acc).save(os.path.join(out, app + '.jpg'), quality=78, optimize=True)
    return len(apps)

if __name__ == '__main__':
    apps = sys.argv[1:]
    for t in mp.PACKS: print(t, add(t, apps), flush=True)
