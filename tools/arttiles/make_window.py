"""c17/c18/c19 = weather window widget: painted window frame with clear panes (c17), pane glass (c18) and pane
mask (c19). The widget shows a theme photo through the panes with live weather (rain, snow, sun) and the temperature."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import window_view
from make_widgets import seed, OUT
from materials import material
from make_tv import see_through


def paint(t):
    kind, dcol, shell, band = material(t)
    if kind == 'wood': return tuple(int(c * 1.05) for c in dcol)
    return shell if sum(dcol) > 600 or sum(dcol) < 120 else dcol


if __name__ == '__main__':
    for t in sys.argv[1:]:
        ims, scr = see_through(window_view, paint=paint(t), tilt=0, seed=seed(t))
        for n, im in zip((17, 18, 19), ims):
            im.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=86, method=5)
        ys, xs = np.nonzero(scr); H, W = scr.shape
        print(t, 'panes', round(xs.min() / W, 3), round(ys.min() / H, 3), round(xs.max() / W, 3), round(ys.max() / H, 3), flush=True)
