"""c26/c27/c28 = lava lamp body (cone cap and base), glass shading and the glass mask, 512 x 512.
The Lava lamp widget pours its own moving wax into the mask, so the lamp is a live object, not a picture."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import lava_lamp
from make_tv import see_through
from make_shelf import OUT
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'iconpacks'))
from make_photo_packs import FINISH

METAL = {'gold': (212, 172, 92), 'ember': (180, 110, 60), 'carved': (150, 112, 74), 'neon': (44, 44, 52),
         'slime': (44, 44, 52), 'rose': (226, 180, 170), 'lights': (200, 60, 60), 'holo': (200, 196, 226),
         'pixel': (60, 60, 70), 'comic': (220, 40, 40), 'ink': (30, 30, 34)}

if __name__ == '__main__':
    for t in sys.argv[1:]:
        ims, _ = see_through(lava_lamp, metal=METAL.get(FINISH.get(t, ''), (196, 198, 206)))
        for n, im in zip((26, 27, 28), ims):
            im.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
