"""Floating widget objects: frameless cutouts (transparent WebP) per theme.

Source art: Microsoft Fluent Emoji 3D (MIT). 'color' keeps the art, upscaled;
'chrome' / 'gold' / 'pearl' re-light its shape as polished metal with the
icon engine's 3D renderer, like a chrome ornament floating on the screen.
Out: Resources/Cutouts/<theme>_c1.webp, _c2.webp
Run: python3 tools/cutouts/make_cutouts.py [theme ...]
"""
import os, sys, urllib.parse, urllib.request
import numpy as np, cv2
from PIL import Image, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, 'tools', 'iconpacks'))
import render3d as r3
CACHE = os.path.join(HERE, 'cache'); OUT = os.path.join(ROOT, 'Resources', 'Cutouts')
N = 512

def fetch(name):
    f = os.path.join(CACHE, name.replace(' ', '_') + '.png')
    if not os.path.exists(f):
        os.makedirs(CACHE, exist_ok=True)
        base = 'https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/assets/%s/3D/%s_3d.png'
        for slug in (name.lower().replace(' ', '_'), name.lower().replace(' ', '_').replace('-', '_')):
            try: urllib.request.urlretrieve(base % (urllib.parse.quote(name), slug), f); break
            except Exception as e: err = e
        else: raise err
    return Image.open(f).convert('RGBA')

ENV = {  # hi, lo for metal looks
    'chrome': ('FFFFFF', '3A3A42'), 'gold': ('FFF1B8', '7A4A0A'), 'pearl': ('FFFFFF', 'B9A6E0'),
    'rose': ('FFE4EC', '9A4A62'), 'ice': ('FFFFFF', '4A8AC0'),
}

def metalize(im, mode):
    big = im.resize((N, N), Image.LANCZOS)
    a = np.array(big)[..., 3].astype(np.float32) / 255
    lum = np.array(big.convert('L')).astype(np.float32) / 255
    m = (a > 0.5).astype(np.uint8) * 255
    d = cv2.distanceTransform(m, cv2.DIST_L2, 5)
    h = r3.smooth(d / 26) * 0.7 + np.clip(d / 140, 0, 1) * 0.5 + cv2.GaussianBlur(lum, (0, 0), 2.2) * 0.55
    h = cv2.GaussianBlur(h.astype(np.float32), (0, 0), 1.4)
    n = r3.normals(h, 14)
    hi, lo = ENV[mode]
    yy = np.linspace(0, 1, N)[:, None] * np.ones((1, N))
    base = r3.hx(hi) * (1 - yy[..., None] * 0.4) + r3.hx(lo) * yy[..., None] * 0.4
    col = r3.shade(n, base, metal=0.9, spec=1.0, power=90, sky=r3.hx(hi), ground=r3.hx(lo),
                   horizon=r3.hx(lo) * 0.6 + r3.hx(hi) * 0.4, ypos=yy)
    col = np.clip(col, 0, 1)
    rgba = np.dstack([(col * 255).astype(np.uint8), (a * 255).astype(np.uint8)])
    return Image.fromarray(rgba, 'RGBA')

def colorize(im):
    big = im.resize((N, N), Image.LANCZOS)
    return big.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))

def with_shadow(obj):
    """Pad and bake a soft floor shadow so the object floats."""
    W = int(N * 1.12); c = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    a = obj.split()[3]
    sh = Image.new('RGBA', obj.size, (0, 0, 0, 0)); sh.putalpha(a.point(lambda v: int(v * 0.55)))
    sh = sh.resize((N, int(N * 0.9))).filter(ImageFilter.GaussianBlur(14))
    off = (W - N) // 2
    c.alpha_composite(sh, (off + 8, off + int(N * 0.12)))
    c.alpha_composite(obj, (off, off - 6))
    return c.resize((384, 384), Image.LANCZOS)

C = 'color'
PLAN = {
 'northPole': [('Christmas tree', C), ('Wrapped gift', C)], 'twinkle': [('Star', 'gold'), ('Wrapped gift', C)],
 'silentNight': [('Crescent moon', 'gold'), ('Star', 'gold')], 'candyCane': [('Lollipop', C), ('Wrapped gift', C)],
 'evergreen': [('Evergreen tree', C), ('Snowflake', 'ice')], 'countdown': [('Party popper', C), ('Bottle with popping cork', C)],
 'gingerbread': [('Cookie', C), ('Hot beverage', C)], 'hotCocoa': [('Hot beverage', C), ('Cookie', C)],
 'skiLodge': [('Snowman', C), ('Skis', C)],
 'arctic': [('Snowflake', 'ice'), ('Penguin', C)], 'frostbite': [('Snowflake', 'ice'), ('Ice', C)],
 'alpine': [('Mountain', C), ('Snowman', C)], 'citySnow': [('Snowman', C), ('Snowflake', 'pearl')],
 'nord': [('Snowflake', 'ice'), ('Polar bear', C)],
 'goldRush': [('Crown', 'gold'), ('Gem stone', 'gold')], 'carbon': [('Gem stone', 'chrome'), ('Skull', 'chrome')],
 'midnightGlass': [('Spider', 'chrome'), ('Crown', 'chrome')], 'monoNoir': [('Rose', 'chrome'), ('Butterfly', 'chrome')],
 'matcha': [('Teacup without handle', C), ('Herb', C)], 'espresso': [('Hot beverage', 'gold'), ('Croissant', C)],
 'goldenHour': [('Sun', C), ('Butterfly', 'gold')],
 'villainHour': [('High voltage', 'chrome'), ('Skull', 'chrome')], 'thunder': [('Cloud with lightning', C), ('High voltage', 'pearl')],
 'lavenderHaze': [('Butterfly', 'pearl'), ('Sparkling heart', 'pearl')], 'oceanDeep': [('Tropical fish', C), ('Spiral shell', C)],
 'bloom': [('Cherry blossom', C), ('Butterfly', C)], 'rainyDay': [('Umbrella with rain drops', C), ('Cloud with rain', C)],
 'jellyfish': [('Tropical fish', C), ('Spiral shell', 'pearl')],
 'popArt': [('Spider', C), ('Collision', C)], 'heroSplash': [('Collision', C), ('High voltage', C)],
 'toyBox': [('Teddy bear', C), ('Kite', C)], 'stickerBomb': [('Alien monster', C), ('Fire', C)],
 'candyPop': [('Lollipop', C), ('Candy', C)], 'brainrot': [('Clown face', C), ('Moai', C)],
 'auraFarm': [('Crystal ball', C), ('Sparkles', C)], 'poolDay': [('Flamingo', C), ('Beach with umbrella', C)],
 'tropical': [('Palm tree', C), ('Pineapple', C)],
 'tokyoNeon': [('Japanese castle', C), ('Red paper lantern', C)], 'neonVolt': [('High voltage', C), ('Joystick', C)],
 'crush': [('Sparkling heart', C), ('Love letter', C)], 'cyberRed': [('Robot', C), ('Skull', 'chrome')],
 'synthwave84': [('Sunset', C), ('Racing car', C)], 'vaporwave': [('Moai', C), ('Dolphin', C)],
 'arcade': [('Joystick', C), ('Video game', C)], 'lightTrails': [('Racing car', C), ('Automobile', C)],
 'sunsetDrive': [('Automobile', C), ('Sunset', C)],
 'pixelQuest': [('Crossed swords', C), ('Shield', C)], 'handheldGreen': [('Video game', C), ('Joystick', C)],
 'blockBuilder': [('Pick', C), ('Brick', C)],
 'chalkboard': [('Books', C), ('Pencil', C)], 'sketchbook': [('Artist palette', C), ('Pencil', C)],
 'loveLetter': [('Love letter', C), ('Rose', C)],
 'milkyWay': [('Ringed planet', C), ('Rocket', C)], 'deepSpace': [('Rocket', C), ('Alien', C)],
 'borealis': [('Ringed planet', C), ('Comet', C)], 'nightOwl': [('Owl', C), ('Crescent moon', C)],
 'sakuraNight': [('Cherry blossom', C), ('Crescent moon', C)],
 'ember': [('Fire', C), ('Dragon', C)], 'volcano': [('Volcano', C), ('Fire', C)],
 'pumpkinNight': [('Jack-o-lantern', C), ('Bat', C)], 'haunt': [('Ghost', C), ('Skull', C)],
 'lavaLamp': [('Fire', C), ('Crystal ball', C)],
 'dracula': [('Bat', C), ('Laptop', C)], 'oneDark': [('Laptop', C), ('Keyboard', C)], 'gruvbox': [('Desktop computer', C), ('Hot beverage', C)],
 'catppuccin': [('Cat', C), ('Laptop', C)], 'catppuccinLatte': [('Cat', C), ('Hot beverage', C)],
 'solarized': [('Sun', C), ('Laptop', C)], 'tokyoNight': [('Japanese castle', C), ('Laptop', C)],
 'rosePine': [('Rose', C), ('Evergreen tree', C)], 'rosePineDawn': [('Rose', C), ('Hot beverage', C)],
 'everforest': [('Evergreen tree', C), ('Mushroom', C)],
 'kanagawa': [('Water wave', C), ('Japanese castle', C)], 'cherryBlossom': [('Cherry blossom', C), ('Bento box', C)],
 'koiPond': [('Fish', C), ('Lotus', C)],
 'campfire': [('Fire', C), ('Tent', C)], 'maple': [('Maple leaf', C), ('Fallen leaf', C)],
 'forest': [('Deciduous tree', C), ('Mushroom', C)], 'harvest': [('Jack-o-lantern', C), ('Ear of corn', C)],
 'rainforest': [('Parrot', C), ('Frog', C)], 'desertNight': [('Cactus', C), ('Camel', C)],
 'paperWhite': [('Memo', C), ('Fountain pen', C)],
}

def build(theme):
    os.makedirs(OUT, exist_ok=True)
    for i, (name, mode) in enumerate(PLAN[theme], 1):
        try: src = fetch(name)
        except Exception as e: print('  miss', theme, name, e); continue
        obj = colorize(src) if mode == C else metalize(src, mode)
        with_shadow(obj).save(os.path.join(OUT, '%s_c%d.webp' % (theme, i)), 'WEBP', quality=82, method=6)

if __name__ == '__main__':
    for t in sys.argv[1:] or PLAN: build(t); print('cut', t)
