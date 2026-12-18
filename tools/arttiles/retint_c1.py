"""Re-tint a hero object (_c1) whose colour no longer fits its theme after a palette change (Dec 18 theme audit).
Only saturated pixels move, so chrome, glass and shadows keep their own light. Then rebuild its shelf and board:
python3 tools/arttiles/retint_c1.py lavaLamp && python3 tools/arttiles/make_shelf.py lavaLamp && python3 tools/arttiles/make_board.py lavaLamp
Already applied: each run tints again, so run it on the original art only."""
import os, sys
import numpy as np, cv2
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'Resources', 'Cutouts')
HUE = {'lavaLamp': 205}  # red/yellow wax -> the theme's blue lamp


def retint(im, hue, spread=0.25):
    a = np.array(im.convert('RGBA'))
    hsv = cv2.cvtColor(a[..., :3], cv2.COLOR_RGB2HSV).astype(np.float32)
    d = ((hsv[..., 0] * 2 + 180) % 360) - 180  # signed hue, red = 0
    hsv[..., 0] = ((hue + np.clip(d, -60, 90) * spread) % 360) / 2
    w = np.clip((hsv[..., 1] / 255 - 0.15) / 0.25, 0, 1)[..., None]  # greys stay put
    rgb = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB).astype(np.float32)
    out = a[..., :3] * (1 - w) + rgb * w
    return Image.fromarray(np.dstack([out.clip(0, 255).astype(np.uint8), a[..., 3]]), 'RGBA')


if __name__ == '__main__':
    for t in sys.argv[1:]:
        p = os.path.join(OUT, f'{t}_c1.webp')
        retint(Image.open(p), HUE[t]).save(p, 'WEBP', quality=84, method=5); print(t)
