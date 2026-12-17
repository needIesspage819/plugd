"""Adds theme-pack icons for extra apps without touching the ones already made.
Run: python3 tools/iconpacks/add_photo_apps.py app1 app2 ...   (all themes)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_photo_packs as mp

def add(t, apps):
    out = os.path.join(mp.OUT, t, 'p')
    if not os.path.isdir(out): return 0
    kind = mp.FINISH.get(t, 'white'); acc = mp.hexrgb(mp.COL.get(t, {}).get('acc', 'FFFFFF'))
    back = mp.backdrop(t, kind, acc)
    for app in apps:
        mp.tile(back, app, kind, acc).save(os.path.join(out, app + '.jpg'), quality=82, optimize=True)
    return len(apps)

if __name__ == '__main__':
    apps = sys.argv[1:]
    for t in mp.PACKS: print(t, add(t, apps), flush=True)
