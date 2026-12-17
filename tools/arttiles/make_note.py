"""c13 = sticky note (small widget, 512px): a square paper note in a pale theme colour, tilted -3 degrees,
with a lifted bottom-right corner and a strip of washi tape at the top. The widget writes the user's text on it."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import hx
from make_widgets import COL, seed, OUT

S = 512


def note(t):
    acc = np.array(hx(COL.get(t, {}).get('acc', 'F2C94C')), np.float32)
    rng = np.random.default_rng(seed(t))
    paper = acc * 0.32 + np.array([252, 248, 232]) * 0.68
    N = 400
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N
    # paper: soft fibre noise, light falling off toward the lifted corner, a faint curl highlight
    fib = cv2.GaussianBlur(rng.normal(0, 1, (N, N)).astype(np.float32), (0, 0), 1.2) * 3
    lift = np.clip((xx + yy - 1.45) / 0.55, 0, 1)
    shade = 1 - 0.10 * yy - 0.16 * lift ** 1.5 + 0.06 * np.exp(-((xx + yy - 1.62) / 0.06) ** 2)
    col = paper[None, None] * shade[..., None] + fib[..., None]
    # cut the corner as a gentle curve so it reads as lifted
    m = Image.new('L', (N, N), 0); ImageDraw.Draw(m).polygon([(0, 0), (N, 0), (N, N - 40), (N - 18, N - 12), (N - 46, N), (0, N)], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(0.8))
    pap = Image.fromarray(np.dstack([col.clip(0, 255), np.array(m)]).astype(np.uint8), 'RGBA')
    # shadow: tight under the body, wider under the lifted corner
    sh = Image.new('L', (N + 80, N + 80), 0); sd = ImageDraw.Draw(sh)
    sd.polygon([(44, 50), (N + 40, 50), (N + 52, N + 30), (N + 6, N + 62), (40, N + 46)], fill=120)
    sh = sh.filter(ImageFilter.GaussianBlur(14))
    card = Image.new('RGBA', (N + 80, N + 80), (0, 0, 0, 0)); sl = Image.new('RGBA', card.size, (0, 0, 0, 255)); sl.putalpha(sh)
    card.alpha_composite(sl); card.alpha_composite(pap, (40, 40))
    # washi tape: translucent accent strip with tiny stripes and torn ends
    tw, th = 170, 52
    tape = np.zeros((th, tw, 4), np.float32); tc = acc * 0.6 + 255 * 0.4
    tape[..., :3] = tc; stripes = (np.sin(np.arange(tw) / 5.0) > 0.6).astype(np.float32)
    tape[..., :3] *= (1 - 0.12 * stripes)[None, :, None]; tape[..., 3] = 170
    for x in (0, tw - 1):
        for y in range(th):
            k = int(abs(np.sin(y * 1.7 + x)) * 6)
            if x == 0: tape[y, :k, 3] = 0
            else: tape[y, tw - k:, 3] = 0
    ti = Image.fromarray(tape.clip(0, 255).astype(np.uint8), 'RGBA').rotate(4, Image.BICUBIC, expand=True)
    card.alpha_composite(ti, (40 + N // 2 - ti.width // 2, 40 - 24))
    card = card.rotate(-3, Image.BICUBIC, expand=True)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    k = S / card.width * 0.98; card = card.resize((int(card.width * k), int(card.height * k)), Image.LANCZOS)
    out.alpha_composite(card, ((S - card.width) // 2, (S - card.height) // 2))
    return out


if __name__ == '__main__':
    for t in sys.argv[1:]:
        note(t).save(os.path.join(OUT, t + '_c13.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
