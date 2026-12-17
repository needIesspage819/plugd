"""Real-image widgets: c1 = floating real cutout / instant photo, c2 = art tile (real photo + bold type)."""
import os, sys, json, hashlib
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageOps, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from tiles import *; from cutlib import *; import spec, fetch
ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
P = os.path.join(ROOT, 'Resources', 'Photos'); OUT = os.path.join(ROOT, 'Resources', 'Cutouts')
COL = json.load(open(os.path.join(os.path.dirname(__file__), 'theme_colors.json')))
def photo(n):
    if n == '$BILL': return Image.open(fetch.path('File:US one dollar bill, obverse, series 2009.jpg')).convert('RGB')
    return Image.open(os.path.join(P, n + '.jpg')).convert('RGB')
def lum(h): r, g, b = hx(h); return (0.3 * r + 0.59 * g + 0.11 * b) / 255
def contrast(a, b):
    la, lb = sorted([lum(a), lum(b)]); return (lb + 0.05) / (la + 0.05)
def text_on(bg, pal, acc):
    for c in [acc] + sorted(pal, key=lambda c: -contrast(c, bg)):
        if contrast(c, bg) >= 3.2: return c
    return 'FFFFFF' if lum(bg) < 0.5 else '111111'
def seed(t): return int(hashlib.md5(t.encode()).hexdigest()[:6], 16)

STAMP = {'alpine', 'nord', 'tropical', 'sunsetDrive', 'poolDay'}
WINDOW = {'cherryBlossom': ((246, 244, 238), None, False), 'koiPond': ((60, 40, 32), None, False), 'matcha': ((232, 226, 210), (120, 150, 96), False),
          'kanagawa': ((40, 36, 34), None, False), 'skiLodge': ((150, 40, 36), (200, 30, 40), True), 'arctic': ((230, 236, 242), None, True)}
FRAME = {'maple': ((196, 150, 70), False), 'harvest': ((150, 92, 46), True), 'goldenHour': ((206, 160, 80), False),
         'forest': ((120, 76, 42), True), 'everforest': ((92, 70, 48), True)}
TAROT = {'dracula', 'villainHour', 'haunt'}
LAPTOP = {'oneDark': [(198, 120, 221), (152, 195, 121), (97, 175, 239), (229, 192, 123)],
          'gruvbox': [(251, 73, 52), (184, 187, 38), (250, 189, 47), (131, 165, 152)],
          'solarized': [(38, 139, 210), (133, 153, 0), (181, 137, 0), (211, 54, 130)],
          'catppuccin': [(203, 166, 247), (166, 227, 161), (137, 180, 250), (249, 226, 175)],
          'tokyoNight': [(187, 154, 247), (158, 206, 106), (122, 162, 247), (224, 175, 104)]}
PIN = set()
CRT = {'arcade', 'synthwave84', 'vaporwave'}
HANDHELD = {'handheldGreen': ((15, 56, 15), (155, 188, 15)), 'pixelQuest': None}
NEON = {'cyberRed', 'tokyoNeon', 'neonVolt'}
PHONE = {'brainrot', 'auraFarm'}
GLOBE = {'silentNight', 'citySnow', 'northPole', 'twinkle', 'evergreen', 'frostbite', 'countdown'}
PORT = {'oceanDeep', 'milkyWay', 'borealis', 'midnightGlass', 'deepSpace'}
COIN = set()
FILM = {'monoNoir'}
CARD = {'thunder', 'volcano'}

def make_c1(t):
    src, m, cap, *_ = spec.S[t]; im = photo(src)
    if m == 'pol':
        tilt = [-7, -4, 5, 8, -9, 6][seed(t) % 6]
        if t in WINDOW:
            p_, c_, s_ = WINDOW[t]; return window_view(im, paint=p_, curtain=c_, snow=s_, seed=seed(t))
        if t in FRAME:
            m_, w_ = FRAME[t]; return gilt_frame(im, metal=m_, wood=w_, seed=seed(t), tilt=[-3, 2, 0, 3, -2][seed(t) % 5])
        if t in TAROT: return tarot_card(im, mood(t).upper(), font('bebas', 40), seed=seed(t), tilt=tilt // 2, num=['XIII', 'XV', 'XVIII'][seed(t) % 3])
        if t in LAPTOP: return laptop(im, code=LAPTOP[t], seed=seed(t), shell={'gruvbox': (88, 80, 70), 'solarized': (30, 70, 84), 'catppuccin': (176, 170, 190), 'tokyoNight': (44, 46, 66)}.get(t, (58, 60, 66)), tilt=[-3, 2, 0, -2, 3][seed(t) % 5])
        if t in STAMP:
            return stamp(im, mood(t).upper(), '26', font('bebas', 30), font('serif', 40), tilt=tilt)
        if t in PIN:
            c = COL.get(t, {}); return pin(im, rim=min(c.get('pal', ['1A1A1A']), key=lum))
        if t in GLOBE:
            c = COL.get(t, {}); return snow_globe(im, base='4A2716', trim_c=c.get('acc', 'D8B25A'), seed=seed(t))
        if t == 'goldRush': return bill_fan(photo('$BILL'))
        if t in CRT: return crt_tv2(im, body={'arcade': (60, 58, 66), 'synthwave84': (120, 74, 40), 'vaporwave': (214, 186, 226)}.get(t, (120, 74, 40)), tilt=tilt // 2, seed=seed(t))
        if t in HANDHELD: return handheld2(im, screen_tint=HANDHELD[t], tilt=tilt // 2)
        if t in NEON: return neon_sign(im, col=hx(COL.get(t, {}).get('acc', 'FF2D78')), tilt=tilt // 3)
        if t in PHONE: return smartphone(im, tilt=tilt)
        if t == 'crush': return heart_locket(im, tilt=tilt // 2)
        if t == 'blockBuilder': return toy_brick(im, col=hx(COL.get(t, {}).get('acc', 'D62828')))
        if t == 'popArt': return comic_panel(im, 'POW!', font('bungee', 44), tilt=tilt)
        if t in ('candyCane', 'gingerbread'): return ornament2(im, cap=(212, 175, 55) if t == 'gingerbread' else (200, 200, 210), tilt=tilt)
        if t == 'lavaLamp': return lava_lamp(im)
        if t in PORT: return porthole(im)
        if t in COIN: return coin(im, label='IN GOLD WE TRUST', font=font('bebas', 34))
        if t == 'campfire': return mason_jar(im, seed=seed(t))
        if t in FILM: return film_strip2(im, tilt=tilt)
        if t in CARD:
            return holo_card(im, mood(t).upper(), font('bebas', 36), font('bebas', 22), sub=cap, tilt=tilt, seed=seed(t) % 7, num=f'{list(spec.S).index(t) + 1:03d}/{len(spec.S):03d}')
        if t == 'chalkboard': return slate(im, None, None)
        if t == 'sketchbook': return notebook(im, cap, font('caveat', 40))
        if t == 'rosePineDawn': return gift_tag(im, cap, font('caveat', 40), col=(246, 222, 214))
        return polaroid(im, cap, font('caveat', 50), tilt=tilt)
    big = up(im, 1.7)
    if m == 'lum': return drop_shadow(lum_cut(big), op=0.0)
    if m == 'ink': return sticker(ink_cut(big))
    c = grab_cut(big, rect=(0.08, 0.08, 0.92, 0.92)) if m == 'grabr' else grab_cut(big)
    return sticker(c) if m == 'stk' else drop_shadow(c)

def wall_hero(name):
    """Die-cut sticker of the comic hero on a flat blue halftone wallpaper (floats like a character)."""
    a = np.array(Image.open(os.path.join(P, name + '.jpg')).convert('RGB')).astype(np.float32)
    m = ((a[..., 2] - np.maximum(a[..., 0], a[..., 1])) < 70).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)); m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m); k = 1 + np.argmax(st[1:, cv2.CC_STAT_AREA]); m = (lab == k).astype(np.uint8)
    ff = m.copy(); cv2.floodFill(ff, np.zeros((m.shape[0] + 2, m.shape[1] + 2), np.uint8), (0, 0), 1); m = m | (1 - ff)
    al = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 1.2)
    return sticker(Image.fromarray(np.dstack([a, al * 255]).clip(0, 255).astype(np.uint8), 'RGBA'), border=12)

def alt_look(t, salt='c3', pick_photo=0, skip=()):
    """A different object from the theme's other photo, in a style the first look doesn't use."""
    src, m, cap, tile, *_ = spec.S[t]
    others = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f[:-4] not in (src, tile)]
    if not others: others = [f[:-4] for f in sorted(os.listdir(P)) if f.startswith(t + '_w') and f[:-4] != src]
    if not others: return None
    others.sort(key=lambda o: -np.array(photo(o).convert('L'), np.float32).std())
    im = photo(tile if pick_photo and tile in [f[:-4] for f in os.listdir(P)] else others[0])
    if np.array(im.convert('L'), np.float32).std() < 30: return None   # only plain photos left: keep the first look
    tilt = [6, -5, 8, -7][seed(t + salt) % 4]
    kind = ('stamp' if t in STAMP else 'globe' if t in GLOBE else 'card' if t in CARD else 'window' if t in WINDOW else
            'frame' if t in FRAME else 'tarot' if t in TAROT else 'laptop' if t in LAPTOP else 'tv' if t in CRT else 'other')
    pal = COL.get(t, {}).get('pal', ['1A1A1A']); acc = COL.get(t, {}).get('acc', 'D8B25A')
    dark = np.array(im.convert('L'), np.float32).mean() < 90
    # QA round 3: fewer frames (they read samey), no drawn windows or paper lanterns; instant photos, stamps and jars lead
    pool = ['polaroid', 'stamp', 'jar' if not dark else 'polaroid', 'polaroid', 'stamp', 'frame']
    pool = [k for k in pool if k != kind and k not in skip] or ['polaroid']
    pick = pool[seed(t + salt) % len(pool)]
    alt_look.last = pick
    if pick == 'frame' and seed(t + salt) % 2: return gilt_frame(im, metal=[(120, 76, 42), (92, 70, 48), (150, 92, 46)][seed(t) % 3], wood=True, seed=seed(t), tilt=tilt // 2)
    if pick == 'frame': return gilt_frame(im, seed=seed(t), tilt=tilt // 2)
    if pick == 'window': return window_view(im, paint=[(244, 242, 236), (40, 36, 34), (120, 80, 50), (70, 90, 80)][seed(t) % 4], seed=seed(t))
    if pick == 'jar': return mason_jar(im, seed=seed(t), sparks=False)
    if pick == 'lantern': return paper_lantern(im, glow=hx(acc), seed=seed(t))
    if pick == 'stamp': return stamp(im, mood(t).upper(), '26', font('bebas', 30), font('serif', 40), tilt=tilt)
    return polaroid(im, cap, font('caveat', 50), tilt=tilt)
alt_look.last = None

def shelf_extra(t):
    """Third object only the shelf shows: another photo, another kind than the second look."""
    alt_look(t)  # find what c3 used
    used = (alt_look.last,) if spec.S[t][1] not in ('grab', 'grabr', 'stk', 'ink') else ()
    return alt_look(t, salt='c4', pick_photo=1, skip=used + ('window', 'polaroid'))

def make_c3(t):
    """Second look. Pop-out: the real photo in a frame, its subject breaking out over the top."""
    if t == 'heroSplash': return wall_hero('heroSplash')
    if spec.S[t][1] not in ('grab', 'grabr', 'stk', 'ink'): return alt_look(t)
    src, m, *_ = spec.S[t]; big = up(photo(src), 1.7)
    c = grab_cut(big, rect=(0.08, 0.08, 0.92, 0.92)) if m == 'grabr' else (ink_cut(big) if m == 'ink' else grab_cut(big))
    pal = COL.get(t, {}).get('pal', ['111111', 'FFFFFF']); fc = hx(max(pal, key=lum)) if lum(max(pal, key=lum)) > 0.7 else (246, 244, 238)
    return pop_out(big, c, frame_col=fc, backdrop=photo(spec.S[t][3]))

def rounded(im, r):
    m = Image.new('L', im.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width - 1, im.height - 1), r, fill=255)
    im = im.convert('RGBA'); im.putalpha(m); return im

def make_c2(t, W=900, H=420):
    src, m, cap, tile, lines, fname = spec.S[t]
    c = COL.get(t, dict(pal=['111111', '333333', '777777', 'DDDDDD'], acc='FFFFFF')); pal = c['pal']; acc = c['acc']
    dark = min(pal, key=lum); light = max(pal, key=lum)
    s = seed(t); left = s % 2 == 0
    if tile == '$BILL':   # full-bleed real bill, Money talks
        b = crop(photo(tile), W, H, 0.52, 0.5, 1.7)
        b = grade(b, '1E3A26', 0.35, 1.2, 0.8, 0.9); b = grain(vignette(shade(b, 'left', 0.75, '0B140D'), 0.55), 6)
        tl = text_layer((W, H), lines, fname, 'F3E6BE', (44, 50, 470, 370), 'left', 0.75)
        return rounded(compose(b, tl), int(H * 0.16))
    # full-bleed: same real photo, sharp on one side, melting into a blurred, toned copy of itself
    ph = photo(tile); PS = int(H * 1.12)
    bg = crop(ph, W, H, 0.5 if left else 0.5, 0.5, 1.0).filter(ImageFilter.GaussianBlur(16))
    bg = grade(bg, dark, 0.35, 1.05, 1.15, 0.8)
    p = up(ImageOps.fit(ph, (PS, PS), Image.LANCZOS), 1.0); p = grade(p, None, 0, 1.08, 1.1)
    ml = np.array(p.convert('L')).mean() / 255
    if ml < 0.2:   # near-black photos (deep sea, night sky): lift so the subject actually shows
        k2 = min(2.2, 0.3 / max(ml, 0.05)); p = grade(p, None, 0, 1.15, 1.15, k2); bg = grade(bg, None, 0, 1.0, 1.0, min(1.8, k2))
    k = int(PS * 0.55); edge = np.ones(PS, np.float32)
    if left: edge[:k] = np.linspace(0, 1, k) ** 1.6
    else: edge[-k:] = np.linspace(1, 0, k) ** 1.6
    mask = Image.fromarray((np.ones((PS, PS)) * edge[None, :] * 255).astype(np.uint8))
    px = W - PS if left else 0; py = (H - PS) // 2
    bg.paste(p, (px, py), mask)
    bg = shade(bg, 'left' if left else 'right', 0.74, dark)
    bg = vignette(grain(bg, 6, s), 0.4)
    tx0_ = 44 if left else W - int(W * 0.58); tx1_ = int(W * 0.58) if left else W - 44
    under = '%02X%02X%02X' % tuple(int(v) for v in np.array(bg)[50:H - 40, tx0_:tx1_].reshape(-1, 3).mean(0))
    cands = [c for c in [acc] + sorted(pal, key=lambda c: -contrast(c, under)) if (lum(c) > 0.6) == (lum(under) < 0.55)]
    textc = next((c for c in cands if contrast(c, under) >= 4.5),
                 'FFFFFF' if lum(under) < 0.45 else '111111')
    big = len(lines) == 1
    # big text only: no small theme-name caption under it (user, Dec 17)
    # long words (DIFFERENT, OVERRIDE) came out tiny in a 58% box: give the text more room until it reads big
    for fr in (0.58, 0.66, 0.74, 0.84):
        tx0 = 44 if left else W - int(W * fr); tx1 = int(W * fr) if left else W - 44
        box = (tx0, 64 if big else 54, tx1, H - (64 if big else 54))
        sz = min(fit_font(fname, ln, tx1 - tx0, (box[3] - box[1]) / len(lines) * 0.98).size for ln in lines)
        if sz >= H * 0.27: break
    if fr > 0.58: bg = shade(bg, 'left' if left else 'right', 0.86, dark)
    tl = text_layer((W, H), lines, fname, textc, box, 'left' if left else 'right', 0.7)
    if fname in ('caveat', 'monoton', 'pacifico') or lum(textc) < 0.5:
        # thin script or dark letters on a photo: a soft scrim right under the words so they never sink in
        a = tl.split()[3].filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(int(H * 0.06)))
        scr = Image.new('RGBA', (W, H), hx('000000' if lum(textc) > 0.5 else 'FFFFFF') + (0,)); scr.putalpha(a.point(lambda v: int(v * 0.55)))
        return rounded(compose(bg, scr, tl), int(H * 0.16))
    return rounded(compose(bg, tl), int(H * 0.16))

NAMES = {}
# Short handwritten mood word per theme, used on objects instead of the theme name (no name labels on widgets).
MOOD = {'alpine': 'fresh air', 'arcade': 'insert coin', 'arctic': 'stay frosty', 'auraFarm': 'main character', 'blockBuilder': 'build it', 'bloom': 'in bloom', 'borealis': 'look up', 'brainrot': 'no thoughts', 'campfire': 'cozy night', 'candyCane': 'sweet', 'candyPop': 'sugar rush', 'carbon': 'lock in', 'catppuccin': 'soft hours', 'catppuccinLatte': 'slow morning', 'chalkboard': 'class is in', 'cherryBlossom': 'spring', 'citySnow': 'first snow', 'countdown': 'almost', 'crush': 'xoxo', 'cyberRed': 'overdrive', 'deepSpace': 'drift', 'desertNight': 'quiet sky', 'dracula': 'after dark', 'ember': 'warm', 'espresso': 'one more cup', 'everforest': 'wander', 'evergreen': 'deck the halls', 'forest': 'breathe', 'frostbite': 'chill', 'gingerbread': 'bake day', 'goldRush': 'money talks', 'goldenHour': 'glow', 'gruvbox': 'retro', 'handheldGreen': 'press start', 'harvest': 'gather', 'haunt': 'boo', 'heroSplash': 'kapow', 'hotCocoa': 'marshmallows', 'jellyfish': 'float', 'kanagawa': 'the wave', 'koiPond': 'calm', 'lavaLamp': 'groovy', 'lavenderHaze': 'dreamy', 'lightTrails': 'full speed', 'loveLetter': 'with love', 'maple': 'crisp', 'matcha': 'matcha time', 'midnightGlass': 'night shift', 'milkyWay': 'stargaze', 'monoNoir': 'noir', 'neonVolt': 'charged', 'nightOwl': 'up late', 'nord': 'north', 'northPole': 'nice list', 'oceanDeep': 'dive', 'oneDark': 'focus', 'paperWhite': 'simple', 'pixelQuest': 'level up', 'poolDay': 'cannonball', 'popArt': 'pop', 'pumpkinNight': 'trick or treat', 'rainforest': 'wild', 'rainyDay': 'stay in', 'rosePine': 'slow down', 'rosePineDawn': 'soft light', 'sakuraNight': 'hanami', 'silentNight': 'all is calm', 'sketchbook': 'doodle', 'skiLodge': 'apres ski', 'solarized': 'sunny', 'stickerBomb': 'stick it', 'sunsetDrive': 'cruise', 'synthwave84': 'rewind', 'thunder': 'storm', 'tokyoNeon': 'city lights', 'tokyoNight': 'midnight', 'toyBox': 'play', 'tropical': 'island time', 'twinkle': 'twinkle', 'vaporwave': 'aesthetic', 'villainHour': 'villain era', 'volcano': 'heat'}


def mood(t): return MOOD.get(t, '')


def spec_name(t):
    if not NAMES:
        import re
        for f in ('Shared/Theme.swift', 'Shared/ThemePacks.swift'):
            s = open(os.path.join(ROOT, f)).read()
            for m in re.finditer(r'(?:id: |T\()"(\w+)", (?:name: )?"([^"]+)"', s): NAMES[m.group(1)] = m.group(2)
    return NAMES.get(t, t)


def layout_dump(t, W=900, H=420):
    """Photo dump: three real instant photos scattered across the widget."""
    src, m, cap, tile, lines, fname = spec.S[t]
    base = t + '_w'; names = [base + str(i) for i in (1, 2, 3) if os.path.exists(os.path.join(P, base + str(i) + '.jpg'))]
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0)); tilts = [-8, 4, -3]; xs = [0.2, 0.5, 0.8]
    caps = [lines[0].lower() if len(lines) else '', '', ' '.join(lines).lower()]
    for i, n in enumerate(names[:3]):
        pz = polaroid(photo(n), None, None, tilt=tilts[i] + (seed(t) % 5 - 2), tape=(i != 1), size=int(H * 1.0))
        out.alpha_composite(pz, (int(W * xs[i] - pz.width / 2), (H - pz.height) // 2 + [10, -6, 8][i]))
    return out

def layout_behind(t, W=900, H=420):
    """Huge word behind a real cut-out subject (magazine cover trick)."""
    src, m, cap, tile, lines, fname = spec.S[t]
    c = COL.get(t); pal = c['pal']; acc = c['acc']; dark = min(pal, key=lum); light = max(pal, key=lum)
    # backdrop: the theme's own real photo, deep blurred and toned, so the cut-out pops off a real scene
    bg = crop(photo(tile), W, H, 0.5, 0.5, 1.0).filter(ImageFilter.GaussianBlur(22))
    bg = vignette(grain(grade(bg, dark, 0.55, 1.0, 1.05, 0.55), 5, seed(t)), 0.5)
    word = ' '.join(lines).upper() if fname not in ('pacifico', 'caveat', 'serifi') else ' '.join(lines)
    right = seed(t) % 2 == 1
    tl = text_layer((W, H), lines if len(lines) > 1 else [word], fname, text_on(dark, pal, acc),
                    (40, 50, W * 0.47, H - 50) if right else (W * 0.53, 50, W - 40, H - 50), 'left' if right else 'right', 0.4)
    cut = trim(grab_cut(up(photo(src), 1.7)) if m != 'lum' else lum_cut(up(photo(src), 1.7)))
    s = min(H * 0.95 / cut.height, W * 0.5 / cut.width); cut = cut.resize((int(cut.width * s), int(cut.height * s)), Image.LANCZOS)
    sh = Image.new('RGBA', (W, H), (0, 0, 0, 0)); a = Image.new('L', (W, H), 0); x = int(W * 0.97 - cut.width) if right else int(W * 0.03)
    a.paste(cut.split()[3], (x + 8, H - cut.height + 14)); sh.putalpha(a.filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.6)))
    im = Image.alpha_composite(Image.alpha_composite(bg.convert('RGBA'), tl), sh); im.alpha_composite(cut, (x, H - cut.height + 6))
    return rounded(im.convert('RGB'), int(H * 0.16))

def layout_full(t, W=900, H=420):
    """Full-bleed real photo, toned to the theme, with big type."""
    src, m, cap, tile, lines, fname = spec.S[t]
    c = COL.get(t); pal = c['pal']; acc = c['acc']; dark = min(pal, key=lum); light = max(pal, key=lum)
    wall = photo(t) if os.path.exists(os.path.join(P, t + '.jpg')) else photo(t + '_p')
    b = crop(wall, W, H, 0.5, 0.78, 1.25)   # lower part of the wallpaper, toned: reads as a print, not a copy
    b = grade(b, dark, 0.18, 1.12, 1.05)
    side = 'left' if seed(t) % 2 else 'right'
    b = vignette(grain(shade(b, side, 0.7, dark), 6, seed(t)), 0.45)
    box = (44, 54, W * 0.6, H - 54) if side == 'left' else (W * 0.4, 54, W - 44, H - 54)
    tl = text_layer((W, H), lines, fname, text_on(dark, pal, acc), box, side, 0.6)
    return rounded(compose(b, tl), int(H * 0.16))

LAYOUT = {}
def pick_layout(t):
    src, m, cap, tile, lines, fname = spec.S[t]
    if tile == '$BILL': return make_c2
    if t in ('carbon', 'rosePine'): return layout_behind
    return make_c2

if __name__ == '__main__':
    ids = sys.argv[1:] or list(spec.S)
    os.makedirs(OUT, exist_ok=True)
    for t in ids:
        make_c1(t).save(os.path.join(OUT, t + '_c1.webp'), 'WEBP', quality=84, method=5)
        pick_layout(t)(t).save(os.path.join(OUT, t + '_c2.webp'), 'WEBP', quality=84, method=5)
        if True:
            c3 = make_c3(t)
            if c3 is not None: c3.save(os.path.join(OUT, t + '_c3.webp'), 'WEBP', quality=84, method=5)
        print(t, flush=True)
