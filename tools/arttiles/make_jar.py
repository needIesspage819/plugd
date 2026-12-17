"""c10/c11 = power jar (small battery widget): one glass mason jar drawn twice with the same geometry.
c10 is the empty jar (dim, clear glass); c11 is the jar full of the theme photo with glowing specks.
The widget stacks c11 over c10 and masks it from the bottom to the battery level."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import mason_jar, hx
from make_widgets import photo, COL, seed, OUT, P


def jar_pair(t):
    acc = hx(COL.get(t, {}).get('acc', 'D8B25A'))
    pics = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f.endswith('.jpg')]
    if not pics: return None
    full_ph = photo(pics[0])
    lid = tuple(int(0.55 * a + 0.45 * g) for a, g in zip(acc, (196, 170, 110)))
    full = mason_jar(full_ph, lid=lid, tilt=0, seed=seed(t), sparks=True)
    e = full_ph.convert('RGB').filter(ImageFilter.GaussianBlur(40))
    e = ImageEnhance.Color(e).enhance(0.25); e = ImageEnhance.Brightness(e).enhance(0.42)
    empty = mason_jar(Image.new('RGB', (64, 64), (118, 124, 128)), lid=lid, tilt=0, seed=seed(t), sparks=False)
    # clear glass: let the wallpaper show through the body, keep the streaks, rim and base opaque
    em = np.array(empty, np.float32); lum = em[..., :3].mean(2)
    k = 0.30 + 0.70 * np.clip((lum - 128) / 70, 0, 1)
    rows = np.arange(em.shape[0])[:, None] >= int(em.shape[0] * 0.235)
    em[..., 3] = np.where(rows, em[..., 3] * k, em[..., 3])
    em[..., :3] = np.where(rows[..., None], em[..., :3] * 1.08, em[..., :3])
    empty = Image.fromarray(em.clip(0, 255).astype(np.uint8), 'RGBA')
    return empty, full


if __name__ == '__main__':
    for t in sys.argv[1:]:
        r = jar_pair(t)
        if r:
            r[0].save(os.path.join(OUT, t + '_c10.webp'), 'WEBP', quality=84, method=5)
            r[1].save(os.path.join(OUT, t + '_c11.webp'), 'WEBP', quality=84, method=5)
        print(t, flush=True)
