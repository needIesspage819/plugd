"""c20 = checklist notepad (small widget, 512px, untilted so the widget can line text up with the rules): a spiral
notepad page in a pale theme tint with blue rules and a red margin. The widget writes tickable to-dos on the
rules and tilts the whole thing a little. Rules: y = 160 + 62 * i (i = 0...4), margin x = 108, page x 56...456."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import hx, _plastic
from make_widgets import COL, seed, OUT

S = 512
X0, X1, Y0, Y1 = 56, 456, 58, 492


def page(t):
    acc = np.array(hx(COL.get(t, {}).get('acc', 'F2C94C')), np.float32)
    rng = np.random.default_rng(seed(t))
    W, H = X1 - X0, Y1 - Y0
    paper = acc * 0.10 + np.array([253, 251, 244]) * 0.90
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    fib = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.1) * 2.6
    shade = 1 - 0.07 * (yy / H) - 0.04 * (xx / W)
    col = paper[None, None] * shade[..., None] + fib[..., None]
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    # shadow
    sh = Image.new('L', (S, S), 0); ImageDraw.Draw(sh).rounded_rectangle((X0 + 6, Y0 + 12, X1 + 8, Y1 + 10), 10, fill=130)
    sl = Image.new('RGBA', (S, S), (0, 0, 0, 255)); sl.putalpha(sh.filter(ImageFilter.GaussianBlur(12))); out.alpha_composite(sl)
    # a second page peeking under the first
    under = Image.new('L', (S, S), 0); ImageDraw.Draw(under).rounded_rectangle((X0 + 5, Y0 + 6, X1 + 5, Y1 + 5), 8, fill=255)
    ul = Image.new('RGBA', (S, S), tuple(int(c * 0.9) for c in paper) + (255,)); ul.putalpha(under); out.alpha_composite(ul)
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, W - 1, H - 1), 8, fill=255)
    pg = Image.fromarray(np.dstack([col.clip(0, 255), np.array(m)]).astype(np.uint8), 'RGBA')
    d = ImageDraw.Draw(pg)
    for i in range(5):
        y = 160 + 62 * i - Y0
        d.line((6, y, W - 6, y), fill=(120, 160, 210, 150), width=2)
    d.line((108 - X0, 92 - Y0, 108 - X0, H - 4), fill=(222, 90, 96, 170), width=2)
    # punched holes under the spiral
    for k in range(9):
        cx = 30 + k * (W - 60) / 8
        d.ellipse((cx - 7, 24 - 7, cx + 7, 24 + 7), fill=(0, 0, 0, 0))
    out.alpha_composite(pg, (X0, Y0))
    # spiral rings (metal)
    metal = tuple(int(v) for v in (acc * 0.25 + np.array([196, 198, 204]) * 0.75))
    for k in range(9):
        cx = X0 + 30 + k * (W - 60) / 8
        rm = Image.new('L', (S, S), 0); ImageDraw.Draw(rm).arc((cx - 11, Y0 - 22, cx + 11, Y0 + 34), 200, 340 + 160, fill=255, width=6)
        out.alpha_composite(_plastic(rm, metal, bevel=3, gloss=0.9))
    # a strip of washi tape in the theme colour on the bottom corner
    tw, th = 120, 40
    tape = np.zeros((th, tw, 4), np.float32); tape[..., :3] = acc * 0.65 + 255 * 0.35; tape[..., 3] = 175
    stripes = (np.sin(np.arange(tw) / 4.0) > 0.5).astype(np.float32); tape[..., :3] *= (1 - 0.12 * stripes)[None, :, None]
    ti = Image.fromarray(tape.clip(0, 255).astype(np.uint8), 'RGBA').rotate(38, Image.BICUBIC, expand=True)
    out.alpha_composite(ti, (X1 - ti.width + 34, Y1 - ti.height + 30))
    return out


if __name__ == '__main__':
    for t in sys.argv[1:]:
        page(t).save(os.path.join(OUT, t + '_c20.webp'), 'WEBP', quality=86, method=5)
        print(t, flush=True)
