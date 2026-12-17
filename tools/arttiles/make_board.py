"""c7 = cork board (large widget): framed cork with the theme's real photos pinned and taped on it,
a handwritten note card and a ticket stub. Baked whole; no live text."""
import os, sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFilter, ImageOps
sys.path.insert(0, os.path.dirname(__file__))
from cutlib import _plastic, hx, polaroid, drop_shadow
from tiles import font
import spec
from make_widgets import photo, COL, seed, OUT, spec_name, P, mood

S = 1024

def cork(W, H, rng):
    base = np.array((176, 128, 82), np.float32)
    n1 = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.0)
    n2 = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 3.0)
    grains = (rng.random((H, W)) < 0.012).astype(np.float32); grains = cv2.GaussianBlur(grains, (0, 0), 1.4) * 6
    a = base[None, None] * (1 + 0.10 * n1[..., None] + 0.10 * n2[..., None] - 0.25 * grains[..., None])
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    a *= (1 - 0.25 * (((xx / W - 0.45) ** 2 + (yy / H - 0.4) ** 2)))[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA')

def pushpin(col, r=18):
    m = Image.new('L', (2 * r, 2 * r), 0); ImageDraw.Draw(m).ellipse((0, 0, 2 * r - 1, 2 * r - 1), fill=255)
    p = _plastic(m, col, bevel=r, gloss=1.0, dome=True)
    out = Image.new('RGBA', (2 * r + 16, 2 * r + 16), (0, 0, 0, 0))
    sh = Image.new('L', out.size, 0); ImageDraw.Draw(sh).ellipse((10, 12, 2 * r + 12, 2 * r + 14), fill=140)
    s2 = Image.new('RGBA', out.size, (0, 0, 0, 0)); s2.putalpha(sh.filter(ImageFilter.GaussianBlur(4))); out.alpha_composite(s2)
    out.alpha_composite(p, (4, 4)); return out

def print_photo(im, w, h, border=14, tilt=0):
    ph = ImageOps.fit(im.convert('RGB'), (w, h), Image.LANCZOS)
    card = Image.new('RGBA', (w + 2 * border, h + 2 * border), (248, 246, 240, 255)); card.paste(ph, (border, border))
    return card.rotate(tilt, Image.BICUBIC, expand=True)

def soft_shadow(card, op=110, blur=8, off=(6, 9)):
    a = card.split()[3]; sh = Image.new('RGBA', (card.width + 40, card.height + 40), (0, 0, 0, 0))
    m = Image.new('L', sh.size, 0); m.paste(a, (20 + off[0], 20 + off[1])); m = m.point(lambda v: v * op // 255)
    sh.putalpha(m.filter(ImageFilter.GaussianBlur(blur))); sh.alpha_composite(card, (20, 20)); return sh

# A related subject from a sister theme, for themes whose own photos all show the same thing (three owls,
# three lattes). Night sky with the owl, beans with the latte, and so on.
RELATED = {'nightOwl': ['dracula_w1', 'haunt_w1'], 'catppuccinLatte': ['espresso_w3', 'gingerbread_w3'],
           'espresso': ['catppuccinLatte_w3', 'gingerbread_w1'], 'hotCocoa': ['gingerbread_w1', 'northPole_w1'],
           'gingerbread': ['hotCocoa_w3', 'evergreen_w3'], 'jellyfish': ['oceanDeep_w1', 'oceanDeep_w2'],
           'candyCane': ['evergreen_w3', 'gingerbread_w2'], 'campfire': ['desertNight_w2', 'forest_w1'],
           'ember': ['volcano_w1', 'volcano_w2'], 'cyberRed': ['tokyoNeon_w1', 'lightTrails_w2'],
           'neonVolt': ['lightTrails_w2', 'tokyoNeon_w3'], 'twinkle': ['silentNight_w3', 'citySnow_w1'],
           'bloom': ['cherryBlossom_w2', 'rosePine_w2'], 'paperWhite': ['rosePineDawn_w2', 'loveLetter_w2']}

def pic(p):
    """A photo, or (name, corner) for a close-up of one corner of it."""
    if isinstance(p, str): return photo(p)
    im = photo(p[0]); W, H = im.size; w, h = int(W * 0.55), int(H * 0.55)
    x, y = {'tl': (0, 0), 'br': (W - w, H - h), 'tr': (W - w, 0)}[p[1]]
    return im.crop((x, y, x + w, y + h))

def board(t):
    rng = np.random.default_rng(seed(t)); src, m, cap, tile, *_ = spec.S[t]
    acc = hx(COL.get(t, {}).get('acc', 'D04040'))
    pics = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f.endswith('.jpg')]
    # No print may repeat what else is on the board: the subject photo is already there as the cut-out object,
    # and the wallpaper is the Home Screen itself. With fewer photos the board simply holds fewer prints.
    has_obj = os.path.exists(os.path.join(OUT, t + '_c1.webp'))
    pics = [p for p in pics if p != src or not has_obj]
    # themes whose photos all show the same subject get one related photo from a sister theme instead
    if t in RELATED: pics = list(RELATED[t]) if has_obj else pics[:1] + RELATED[t]
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    fw = 34; x0, y0, x1, y1 = 24, 24, S - 24, S - 24
    # wooden frame
    fm = Image.new('L', (x1 - x0, y1 - y0), 0); ImageDraw.Draw(fm).rounded_rectangle((0, 0, x1 - x0 - 1, y1 - y0 - 1), 22, fill=255)
    frame = _plastic(fm, (120, 80, 48), bevel=fw, gloss=0.35)
    fa = np.array(frame, np.float32); H_, W_ = fa.shape[:2]
    gr = cv2.GaussianBlur(rng.normal(0, 1, (H_, W_)).astype(np.float32), (0, 0), sigmaX=40, sigmaY=1.2)
    gc = cv2.GaussianBlur(rng.normal(0, 1, (H_, W_)).astype(np.float32), (0, 0), sigmaX=1.2, sigmaY=40)
    yy0, xx0 = np.mgrid[0:H_, 0:W_]; vert = (np.minimum(xx0, W_ - xx0) < np.minimum(yy0, H_ - yy0))
    fa[..., :3] *= (1 + 0.16 * np.where(vert, gc, gr) * 3)[..., None].clip(0.7, 1.3)
    frame = Image.fromarray(fa.clip(0, 255).astype(np.uint8))
    shm = Image.new('L', (S, S), 0); ImageDraw.Draw(shm).rounded_rectangle((x0 + 8, y0 + 16, x1 + 8, y1 + 16), 26, fill=150)
    shi = Image.new('RGBA', (S, S), (0, 0, 0, 0)); shi.putalpha(shm.filter(ImageFilter.GaussianBlur(14))); out.alpha_composite(shi)
    out.alpha_composite(frame, (x0, y0))
    cw, ch = x1 - x0 - 2 * fw, y1 - y0 - 2 * fw; ck = cork(cw, ch, rng)
    # inner shadow from the frame onto the cork
    ia = np.array(ck, np.float32); yy, xx = np.mgrid[0:ch, 0:cw].astype(np.float32)
    edge = np.minimum(np.minimum(xx, cw - xx), np.minimum(yy, ch - yy)); ia[..., :3] *= (0.62 + 0.38 * np.clip(edge / 26, 0, 1))[..., None]
    out.alpha_composite(Image.fromarray(ia.clip(0, 255).astype(np.uint8)), (x0 + fw, y0 + fw))
    ox, oy = x0 + fw, y0 + fw
    pins = [(214, 40, 40), (40, 110, 214), (240, 196, 40), (40, 170, 90), acc]
    # 1: big print top-left, pinned
    if pics:
        sparse = len(pics) < 3
        c = soft_shadow(print_photo(pic(pics[0]), *((480, 360) if sparse else (400, 300)), tilt=-4))
        out.alpha_composite(c, (ox + 20, oy + 24)); out.alpha_composite(pushpin(pins[rng.integers(5)]), (ox + 20 + c.width // 2 - 26, oy + 38))
    # 2: instant photo right, taped
    if len(pics) > 1:
        pol = polaroid(pic(pics[1]), cap if str(pics[1]).startswith(t + '_') else None, font('caveat', 50), tilt=6, size=430)
        out.alpha_composite(pol, (ox + cw - 450, oy + (90 if len(pics) < 3 else 6)))
    # 3: small square bottom-right with pin
    if len(pics) > 2:
        c = soft_shadow(print_photo(pic(pics[2]), 280, 280, tilt=5))
        out.alpha_composite(c, (ox + cw - c.width - 10, oy + ch - c.height - 4)); out.alpha_composite(pushpin(pins[rng.integers(5)]), (ox + cw - c.width // 2 - 40, oy + ch - c.height + 10))
    elif COL.get(t, {}).get('pal'):
        # not enough photos: a paint-chip card in the theme's own colours takes the corner instead
        pal = [hx(c) for c in COL[t]['pal']] + [acc]; seen = []
        for c in pal:
            if all(sum(abs(a - b) for a, b in zip(c, d)) > 40 for d in seen): seen.append(c)
        n = len(seen); cw_, chh = 220, 64 * n + 36
        chip = Image.new('RGBA', (cw_, chh), (250, 248, 242, 255)); cd = ImageDraw.Draw(chip)
        for i, c in enumerate(seen):
            cd.rounded_rectangle((16, 16 + i * 64, cw_ - 16, 16 + i * 64 + 56), 6, fill=c + (255,))
            cd.line((16, 16 + i * 64 + 56, cw_ - 16, 16 + i * 64 + 56), fill=(0, 0, 0, 40), width=2)
        c = soft_shadow(chip.rotate(-6, Image.BICUBIC, expand=True))
        cx_, cy_ = ox + 40, oy + 440
        out.alpha_composite(c, (cx_, cy_)); out.alpha_composite(pushpin(pins[rng.integers(5)]), (cx_ + c.width // 2 - 26, cy_ + 14))
    # 4: wide strip bottom-left
    if len(pics) > 3:
        c = soft_shadow(print_photo(pic(pics[3]), 400, 250, tilt=3))
        out.alpha_composite(c, (ox + 24, oy + 370))
        tp = Image.new('RGBA', (130, 34), acc + (170,)).rotate(-28, expand=True); out.alpha_composite(tp, (ox + 14, oy + 360))
        tp = Image.new('RGBA', (130, 34), acc + (170,)).rotate(28, expand=True); out.alpha_composite(tp, (ox + c.width - 90, oy + 360))
    # the theme's own object leans in the free bottom-left corner
    from make_shelf import trim, solid
    cp = os.path.join(OUT, t + '_c1.webp')
    if os.path.exists(cp):
        o = trim(solid(Image.open(cp).convert('RGBA')))
        big = len(pics) < 3; k = min((300 if big else 230) / o.height, (330 if big else 280) / o.width); o = o.resize((int(o.width * k), int(o.height * k)), Image.LANCZOS)
        px = ox + 330 - o.width // 2 + 60 if big else ox + 10
        out.alpha_composite(soft_shadow(o, op=120, blur=10), (px, oy + ch - o.height - 30))
    # note card with the theme name, handwritten
    note = Image.new('RGBA', (300, 150), (255, 246, 170, 255)); nd = ImageDraw.Draw(note)
    na = np.array(note, np.float32); na[..., :3] *= np.linspace(1.0, 0.9, 150)[:, None, None]; note = Image.fromarray(na.astype(np.uint8)); nd = ImageDraw.Draw(note)
    title = mood(t); f = font('caveat', 64)
    while nd.textlength(title, font=f) > 260 and f.size > 30: f = font('caveat', f.size - 4)
    nd.text((150, 70), title, font=f, fill=(46, 40, 90), anchor='mm')
    nd.line((40, 112, 260, 112), fill=(46, 40, 90), width=3)
    note = soft_shadow(note.rotate(-5, Image.BICUBIC, expand=True))
    nx = ox + cw - note.width - 30 if len(pics) < 3 else ox + 330
    out.alpha_composite(note, (nx, oy + ch - 190))
    out.alpha_composite(pushpin(pins[rng.integers(5)], 15), (nx + note.width // 2 - 20, oy + ch - 180))
    return out

if __name__ == '__main__':
    for t in sys.argv[1:] or list(spec.S):
        board(t).save(os.path.join(OUT, t + '_c7.webp'), 'WEBP', quality=82, method=5); print(t, flush=True)
