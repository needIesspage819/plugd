"""c21/c22/c23 = snow globe widget: wooden base with an empty glass dome (c21), the dome's glass and glints (c22)
and the dome's shape as a mask (c23). The widget puts a theme photo inside and draws its own snow, which swirls
up each time you tap the globe."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import snow_globe
from make_widgets import seed, OUT
from materials import material
from make_tv import see_through


def base(t):
    kind, dcol, shell, band = material(t)
    c = dcol if kind == 'wood' else tuple(int(v * 0.55) for v in (shell if sum(dcol) > 600 else dcol))
    return '%02X%02X%02X' % tuple(max(0, min(255, int(v))) for v in c)


if __name__ == '__main__':
    for t in sys.argv[1:]:
        ims, scr = see_through(snow_globe, base=base(t), seed=seed(t), snow_n=0, refl=False)
        for n, im in zip((21, 22, 23), ims):
            im.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=86, method=5)
        ys, xs = np.nonzero(scr); H, W = scr.shape
        print(t, 'dome', round(xs.min() / W, 3), round(ys.min() / H, 3), round(xs.max() / W, 3), round(ys.max() / H, 3), flush=True)
