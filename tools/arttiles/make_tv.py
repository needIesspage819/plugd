"""c14/c15/c16 = retro TV accessory widget. c14 is the cabinet with a see-through tube, c15 the tube's glass
(dark vignette + scanlines + glare, drawn over the photo), c16 the tube's shape as a mask. The widget puts an
hourly theme photo behind the cabinet, masked by c16, so the TV 'changes channel' every hour."""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import crt_tv2
from make_widgets import seed, OUT
from materials import material


def tv(t):
    kind, dcol, shell, band = material(t)
    body = dcol if kind == 'wood' else shell if sum(dcol) > 600 else dcol
    return see_through(crt_tv2, body=body, tilt=-3, seed=seed(t), grain=(kind == 'wood'))


def see_through(fn, **kw):
    """Draw an object twice (black and white photo) to split it into cabinet with a clear hole, glass overlay
    and hole mask, so the widget can put any live photo in the hole."""
    blk = np.array(fn(Image.new('RGB', (64, 64), (0, 0, 0)), **kw), np.float32)
    wht = np.array(fn(Image.new('RGB', (64, 64), (255, 255, 255)), **kw), np.float32)
    diff = np.abs(wht[..., :3] - blk[..., :3]).max(2)
    scr = (diff > 6) & (wht[..., 3] > 200)
    # grow the mask by a pixel so no seam shows at the tube edge
    from scipy.ndimage import binary_dilation, binary_fill_holes
    scr = binary_fill_holes(binary_dilation(scr, iterations=1))
    body_im = blk.copy(); body_im[..., 3] = np.where(scr, 0, body_im[..., 3])
    f = np.clip(wht[..., :3].mean(2) / 255, 0, 1); g = np.clip(blk[..., :3].mean(2) / 255, 0, 1)
    glass = np.zeros_like(blk)
    da = np.clip(1 - f, 0, 1); ga = np.clip(g * 1.4, 0, 1)
    a = da + ga * (1 - da)
    col = np.where(a[..., None] > 1e-3, (255 * ga / np.maximum(a, 1e-3))[..., None], 0)
    glass[..., :3] = np.repeat(col, 3, 2); glass[..., 3] = np.where(scr, a * 255, 0)
    mask = np.zeros_like(blk); mask[..., :3] = 255; mask[..., 3] = scr * 255.0
    return [Image.fromarray(x.clip(0, 255).astype(np.uint8), 'RGBA') for x in (body_im, glass, mask)], scr


if __name__ == '__main__':
    for t in sys.argv[1:]:
        ims, scr = tv(t)
        for n, im in zip((14, 15, 16), ims):
            im.save(os.path.join(OUT, f'{t}_c{n}.webp'), 'WEBP', quality=86, method=5)
        ys, xs = np.nonzero(scr); H, W = scr.shape
        print(t, 'screen', round(xs.min() / W, 3), round(ys.min() / H, 3), round(xs.max() / W, 3), round(ys.max() / H, 3), W, H, flush=True)
