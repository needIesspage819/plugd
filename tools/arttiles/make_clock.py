"""c6 = twin-bell alarm clock with the theme photo printed on its dial. Hands are drawn live by the app.
Dial centre at canvas (0.5, 0.57), dial radius 0.255 of the canvas side."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter, ImageOps
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, hx
import spec
from make_widgets import photo, COL, seed, OUT

S = 640; CX, CY, R = S * 0.5, S * 0.57, S * 0.255
METALS = {'brass': (200, 160, 80), 'chrome': (196, 198, 206), 'red': (196, 40, 40), 'black': (44, 44, 48),
          'mint': (150, 206, 186), 'pink': (232, 160, 186), 'navy': (40, 56, 96), 'copper': (190, 110, 70)}

def body_color(t):
    acc = COL.get(t, {}).get('acc', 'D8B25A'); r, g, b = hx(acc)
    best = min(METALS.values(), key=lambda m: sum((a - b_) ** 2 for a, b_ in zip(m, (r, g, b))))
    return best

def circle_mask(D, pad=0):
    m = Image.new('L', (D, D), 0); ImageDraw.Draw(m).ellipse((pad, pad, D - 1 - pad, D - 1 - pad), fill=255); return m

def shade_height(h, a, color, gloss=0.8, scale=40.0):
    gy, gx = np.gradient(h * scale)
    n = np.dstack([-gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    L = np.array([-0.5, -0.6, 0.62]); L /= np.linalg.norm(L)
    diff = np.clip((n * L).sum(2), 0, 1); Hh = L + np.array([0, 0, 1.0]); Hh /= np.linalg.norm(Hh)
    spec = np.clip((n * Hh).sum(2), 0, 1) ** 30 * gloss
    c = np.array(color, np.float32) / 255
    col = c[None, None] * (0.3 + 0.8 * diff[..., None]) + spec[..., None]
    return Image.fromarray((np.dstack([np.clip(col, 0, 1), a]) * 255).astype(np.uint8), 'RGBA')

def torus(D, rin, color, gloss=0.8):
    yy, xx = np.mgrid[0:D, 0:D].astype(np.float32); r = np.hypot(xx - D / 2, yy - D / 2) / (D / 2)
    u = np.clip((r - rin) / (1 - rin), 0, 1); h = np.sin(np.pi * u) * (r <= 1)
    a = cv2.GaussianBlur(((r <= 1) & (r >= rin * 0.98)).astype(np.float32), (0, 0), 0.8)
    return shade_height(h, a, color, gloss, scale=D * 0.06)

def alarm_clock(t):
    rng = np.random.default_rng(seed(t)); src, m, cap, tile, *_ = spec.S[t]
    col = body_color(t); out = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(out)
    # floor shadow
    sh = Image.new('L', (S, S), 0); ImageDraw.Draw(sh).ellipse((CX - R * 1.25, S * 0.86, CX + R * 1.25, S * 0.93), fill=170)
    shi = Image.new('RGBA', (S, S), (0, 0, 0, 0)); shi.putalpha(sh.filter(ImageFilter.GaussianBlur(14))); out.alpha_composite(shi)
    # legs
    for sx in (-1, 1):
        lm = Image.new('L', (40, 90), 0); ImageDraw.Draw(lm).polygon([(14, 0), (30, 0), (40 if sx > 0 else 22, 86), (18 if sx > 0 else 0, 86)], fill=255)
        leg = _plastic(lm, col, bevel=6, gloss=0.6)
        out.alpha_composite(leg, (int(CX + sx * R * 0.72 - 20), int(CY + R * 0.78)))
    # bells: domes on stems, hammer between them
    for sx in (-1, 1):
        bx, by = CX + sx * R * 0.78, CY - R * 1.02
        st = Image.new('L', (16, 60), 0); ImageDraw.Draw(st).rectangle((4, 0, 11, 59), fill=255)
        out.alpha_composite(_plastic(st, col, bevel=4, gloss=0.6), (int(bx - 8 - sx * 10), int(by + 10)))
        bd = int(R * 0.78); bm = Image.new('L', (bd, bd // 2 + 6), 0); ImageDraw.Draw(bm).pieslice((0, 0, bd - 1, bd - 1), 180, 360, fill=255)
        ImageDraw.Draw(bm).rectangle((0, bd // 2 - 2, bd - 1, bd // 2 + 5), fill=255)
        bell = _plastic(bm, col, bevel=bd // 3, gloss=0.9, dome=True).rotate(-sx * 24, Image.BICUBIC, expand=True)
        out.alpha_composite(bell, (int(bx - bell.width / 2), int(by - bell.height / 2)))
    hm = Image.new('L', (12, 70), 0); ImageDraw.Draw(hm).rectangle((4, 0, 8, 69), fill=255); ImageDraw.Draw(hm).rectangle((0, 0, 11, 12), fill=255)
    out.alpha_composite(_plastic(hm, col, bevel=3, gloss=0.6), (int(CX - 6), int(CY - R * 1.32)))
    # case: thick ring
    D = int(R * 2.36); case = torus(D, 0.86, col)
    out.alpha_composite(case, (int(CX - D / 2), int(CY - D / 2)))
    # bezel ring (chrome) and dial
    D2 = int(R * 2.12); bez = torus(D2, 0.92, (214, 214, 220), gloss=1.0)
    out.alpha_composite(bez, (int(CX - D2 / 2), int(CY - D2 / 2)))
    Dd = int(R * 2); ph = ImageOps.fit(photo(tile if tile else src).convert('RGB'), (Dd, Dd), Image.LANCZOS)
    pa = np.array(ph, np.float32)
    yy, xx = np.mgrid[0:Dd, 0:Dd].astype(np.float32); rr = np.hypot(xx - Dd / 2, yy - Dd / 2) / (Dd / 2)
    pa = pa * (1 - 0.45 * np.clip(rr - 0.45, 0, 1)[..., None]) * 0.86                    # darker rim so ticks read
    dial = Image.fromarray(pa.clip(0, 255).astype(np.uint8)).convert('RGBA'); dd = ImageDraw.Draw(dial)
    for i in range(60):
        a = np.radians(i * 6); big = i % 5 == 0
        r0, r1 = Dd / 2 * (0.80 if big else 0.86), Dd / 2 * 0.92
        dd.line((Dd / 2 + r0 * np.sin(a), Dd / 2 - r0 * np.cos(a), Dd / 2 + r1 * np.sin(a), Dd / 2 - r1 * np.cos(a)),
                fill=(255, 255, 255, 240 if big else 170), width=6 if big else 2)
    dial.putalpha(circle_mask(Dd)); out.alpha_composite(dial, (int(CX - Dd / 2), int(CY - Dd / 2)))
    # glass: inner shadow at the top edge + a curved highlight
    g = Image.new('RGBA', (Dd, Dd), (0, 0, 0, 0)); gm = np.zeros((Dd, Dd), np.float32)
    sh2 = np.clip((rr - 0.82) / 0.18, 0, 1) * np.clip(0.5 - (yy / Dd - 0.5), 0, 1) * 140
    arc = Image.new('L', (Dd, Dd), 0); ImageDraw.Draw(arc).arc((Dd * 0.12, Dd * 0.12, Dd * 0.88, Dd * 0.88), 200, 290, fill=150, width=int(Dd * 0.05))
    arc = np.array(arc.filter(ImageFilter.GaussianBlur(5)), np.float32)
    ga = np.zeros((Dd, Dd, 4), np.float32); ga[..., :3] = 255; ga[..., 3] = arc * 0.7
    sha = np.zeros((Dd, Dd, 4), np.float32); sha[..., 3] = sh2
    mk = np.array(circle_mask(Dd), np.float32) / 255
    ga[..., 3] *= mk; sha[..., 3] *= mk
    out.alpha_composite(Image.fromarray(sha.astype(np.uint8)), (int(CX - Dd / 2), int(CY - Dd / 2)))
    out.alpha_composite(Image.fromarray(ga.clip(0, 255).astype(np.uint8)), (int(CX - Dd / 2), int(CY - Dd / 2)))
    return out

if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        alarm_clock(t).save(os.path.join(OUT, t + '_c6.webp'), 'WEBP', quality=84, method=5); print(t, flush=True)
