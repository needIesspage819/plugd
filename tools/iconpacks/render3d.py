"""Lit 3D material renderer for Plugd icon packs.

Glyph and tile each get a height map, normals and real lighting
(diffuse, specular, environment reflection), so icons read as
physical objects: polished chrome, glossy enamel, pearl, impasto
paint, snow-capped frost, web-laced tiles, fairy-light strings.
"""
import math
import numpy as np, cv2
from PIL import Image

R = 540  # render size; downsampled to 180 at the end


def hx(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def smooth(x):
    x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)


def rr_mask(size, rad):
    m = np.zeros((size, size), np.uint8)
    r = int(rad)
    cv2.rectangle(m, (r, 0), (size - 1 - r, size - 1), 255, -1)
    cv2.rectangle(m, (0, r), (size - 1, size - 1 - r), 255, -1)
    for cx, cy in ((r, r), (size - 1 - r, r), (r, size - 1 - r), (size - 1 - r, size - 1 - r)):
        cv2.circle(m, (cx, cy), r, 255, -1)
    return m


def height_from_mask(m, width, dome=0.0):
    d = cv2.distanceTransform((m > 127).astype(np.uint8), cv2.DIST_L2, 5)
    h = smooth(d / width)
    if dome: h = h + dome * np.clip(d / (width * 5), 0, 1)
    return cv2.GaussianBlur(h.astype(np.float32), (0, 0), 1.2)


def normals(h, k):
    gx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3) * k
    gy = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3) * k
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    return n / np.linalg.norm(n, axis=2, keepdims=True)


LIGHT = np.array([-0.45, -0.75, 0.65]); LIGHT /= np.linalg.norm(LIGHT)
HALF = LIGHT + np.array([0, 0, 1.0]); HALF /= np.linalg.norm(HALF)


def env_map(n, sky, ground, horizon=None, ypos=None):
    """Studio reflection: bright sky above, dark band at horizon, warm ground."""
    rv = 2 * n[..., 2:3] * n - np.array([0, 0, 1.0])  # reflect view
    t = 0.5 - rv[..., 1] * 0.9
    if ypos is not None: t = t + (ypos - 0.5) * 0.7
    t = np.clip(t, 0, 1)[..., None]
    hz = horizon if horizon is not None else ground * 0.25
    up = sky * (1 - smooth(t / 0.5)) + hz * smooth(t / 0.5)
    dn = hz * (1 - smooth((t - 0.5) / 0.5)) + ground * smooth((t - 0.5) / 0.5)
    return np.where(t < 0.5, up, dn)


def shade(n, base, metal=0.0, spec=0.6, power=60, ambient=0.45, sky=None, ground=None, horizon=None, ypos=None, rough=None):
    diff = np.clip((n * LIGHT).sum(2), 0, 1)[..., None]
    sp = np.clip((n * HALF).sum(2), 0, 1) ** power
    if rough is not None: sp = sp * (1 - rough)
    col = base * (ambient + (1 - ambient) * diff)
    if metal > 0:
        e = env_map(n, sky if sky is not None else base * 1.4 + 0.2,
                    ground if ground is not None else base * 0.35, horizon, ypos)
        col = col * (1 - metal) + e * base.clip(0.35, 1) * 0 + e * metal
    rim = (1 - n[..., 2]) ** 2 * 0.15
    return col + sp[..., None] * spec + rim[..., None] * 0.0


# ---------- textures ----------

def impasto_height(seed, strokes=260, size=R):
    rng = np.random.default_rng(seed)
    h = np.zeros((size, size), np.float32)
    for _ in range(strokes):
        x, y = rng.uniform(-20, size + 20, 2)
        ang = rng.normal(-0.35, 0.5); ln = rng.uniform(40, 130); w = rng.uniform(22, 48)
        x2, y2 = x + math.cos(ang) * ln, y + math.sin(ang) * ln
        lay = np.zeros_like(h)
        cv2.line(lay, (int(x), int(y)), (int(x2), int(y2)), 1.0, int(w), cv2.LINE_AA)
        lay = cv2.GaussianBlur(lay, (0, 0), 6)
        h = np.maximum(h * 0.92, lay * rng.uniform(0.5, 1.0)) if rng.random() < 0.6 else h + lay * 0.35
    h += cv2.GaussianBlur(rng.normal(0, 1, (size, size)).astype(np.float32), (0, 0), 1.0) * 0.04
    return h


def grain(seed, amt, size=R, blur=0.8):
    rng = np.random.default_rng(seed)
    return cv2.GaussianBlur(rng.normal(0, 1, (size, size)).astype(np.float32), (0, 0), blur) * amt


def snow_cap(seed, depth=0.15, size=R, avoid=None):
    """Mask of snow lying on the tile's top edge with soft lumps and drips."""
    rng = np.random.default_rng(seed)
    xs = np.arange(size)
    edge = depth * size + sum(rng.uniform(4, 10) * np.sin(xs / size * math.pi * f + rng.uniform(0, 6)) for f in (2, 5, 11))
    m = np.zeros((size, size), np.uint8)
    for x in xs: m[:max(0, int(edge[x])), x] = 255
    for _ in range(5):  # drips
        x = int(rng.uniform(0.1, 0.9) * size); L = int(rng.uniform(0.03, 0.08) * size)
        if avoid is not None and avoid[: int(edge[x]) + L + 30, max(0, x - 14):x + 14].any(): continue
        y0 = int(edge[x]) - 4; r = int(rng.uniform(7, 12))
        cv2.line(m, (x, y0), (x, y0 + L), 255, r * 2 - 4); cv2.circle(m, (x, y0 + L), r, 255, -1)
    return cv2.GaussianBlur(m, (0, 0), 2)


def top_snow(glyph_m, thick=16, seed=0):
    """Snow resting on upward-facing glyph edges."""
    g = (glyph_m > 127).astype(np.uint8)
    shifted = np.zeros_like(g); shifted[thick:] = g[:-thick]
    lid = (g == 0) & (shifted == 1)  # area just above glyph top surfaces
    lid = lid.astype(np.uint8) * 255
    rng = np.random.default_rng(seed)
    noise = cv2.GaussianBlur(rng.uniform(0, 255, glyph_m.shape).astype(np.float32), (0, 0), 6)
    lid = np.where(noise > 110, lid, 0).astype(np.uint8)
    lid = cv2.morphologyEx(lid, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    lid = cv2.dilate(lid, np.ones((3, 3), np.uint8))
    return cv2.GaussianBlur(lid, (0, 0), 1.6)


def web_lines(size=R, cx=None, cy=None, spokes=10, rings=5, width=3):
    m = np.zeros((size, size), np.uint8)
    cx = size * 0.5 if cx is None else cx; cy = size * 0.5 if cy is None else cy
    angs = [i * 2 * math.pi / spokes + 0.2 for i in range(spokes)]
    L = size * 1.0
    for a in angs:
        cv2.line(m, (int(cx), int(cy)), (int(cx + math.cos(a) * L), int(cy + math.sin(a) * L)), 255, width, cv2.LINE_AA)
    for k in range(1, rings + 1):
        rr = size * 0.13 * k
        for a0, a1 in zip(angs, angs[1:] + [angs[0] + 2 * math.pi]):
            p0 = np.array([cx + math.cos(a0) * rr, cy + math.sin(a0) * rr])
            p1 = np.array([cx + math.cos(a1) * rr, cy + math.sin(a1) * rr])
            mid = (p0 + p1) / 2; c = np.array([cx, cy]); mid = mid + (c - mid) * 0.12  # sag inward
            pts = [p0 * (1 - t) ** 2 + 2 * mid * (1 - t) * t + p1 * t * t for t in np.linspace(0, 1, 12)]
            cv2.polylines(m, [np.int32(pts)], False, 255, width, cv2.LINE_AA)
    return m


def sparkles(img, seed, n=14, size=R, color=(1, 1, 1), area=None):
    rng = np.random.default_rng(seed)
    lay = np.zeros((size, size), np.float32)
    for _ in range(n):
        x, y = rng.uniform(0.05, 0.95, 2) * size
        if area is not None and area[int(y), int(x)] < 128: continue
        s = rng.uniform(5, 13)
        cv2.line(lay, (int(x - s), int(y)), (int(x + s), int(y)), 1.0, 2, cv2.LINE_AA)
        cv2.line(lay, (int(x), int(y - s)), (int(x), int(y + s)), 1.0, 2, cv2.LINE_AA)
        cv2.circle(lay, (int(x), int(y)), 2, 1.0, -1)
    lay = np.maximum(lay, cv2.GaussianBlur(lay, (0, 0), 3) * 1.5).clip(0, 1)
    return img * (1 - lay[..., None]) + np.array(color) * lay[..., None]


# ---------- main material render ----------

def render(glyph_m, p, seed=0):
    """glyph_m: uint8 RxR mask. p: material dict. Returns PIL RGB 180x180."""
    S = R
    yy = np.linspace(0, 1, S)[:, None] * np.ones((1, S))
    xx = np.ones((S, 1)) * np.linspace(0, 1, S)[None, :]
    gm = glyph_m.astype(np.float32) / 255

    # --- tile ---
    t1, t2 = hx(p['tile']), hx(p.get('tile2', p['tile']))
    tbase = t1 * (1 - yy[..., None]) + t2 * yy[..., None]
    th = np.zeros((S, S), np.float32)
    tex = p.get('texture')
    if tex == 'impasto':
        ih = impasto_height(seed=seed + 7); th = th + ih * 0.9
        tbase = tbase * (0.82 + 0.25 * ih[..., None])
    elif tex == 'brushed':
        rng = np.random.default_rng(3)
        bn = cv2.GaussianBlur(rng.normal(0, 1, (S, S)).astype(np.float32), (41, 1), 0) * 0.05
        th = th + bn
    th = th + grain(seed + 1, p.get('tile_grain', 0.004))
    tn = normals(th, p.get('tile_bump', 9))
    tile = shade(tn, tbase, metal=p.get('tile_metal', 0.0), spec=p.get('tile_spec', 0.35),
                 power=p.get('tile_power', 30), ambient=0.55, ypos=yy)
    # top gloss sheen
    if p.get('sheen', 0.12):
        sh = smooth((0.55 - yy) / 0.55) * p.get('sheen', 0.12)
        tile = tile + sh[..., None]

    if p.get('web'):
        wl = web_lines(width=p.get('web_w', 4)).astype(np.float32) / 255
        wl = cv2.GaussianBlur(wl, (0, 0), 0.8)
        wh = cv2.GaussianBlur(wl, (0, 0), 1.5)
        wn = normals(wh * 2.5, 6)
        wcol = shade(wn, hx(p['web']), spec=0.5, power=40, ambient=0.7)
        tile = tile * (1 - wl[..., None]) + wcol * wl[..., None]

    # --- glyph shadow + AO on tile ---
    sd = p.get('shadow', 0.55)
    sh_m = np.zeros_like(gm); off = int(S * 0.025); sh_m[off:, off // 2:] = gm[:-off, :S - off // 2]
    sh_m = cv2.GaussianBlur(sh_m, (0, 0), S * 0.02)
    ao = cv2.GaussianBlur(gm, (0, 0), S * 0.008)
    tile = tile * (1 - sd * sh_m[..., None]) * (1 - 0.35 * ao[..., None])

    # --- glyph ---
    gh = height_from_mask(glyph_m, S * p.get('bevel', 0.045), dome=p.get('dome', 0.5))
    if tex == 'impasto' and p.get('glyph_paint', True):
        gh = gh + impasto_height(seed=11, strokes=260) * 0.25 * gm
    gh = gh + grain(seed + 2, p.get('glyph_grain', 0.0012))
    gn = normals(gh, p.get('bump', 14))
    g1, g2 = hx(p['glyph']), hx(p.get('glyph2', p['glyph']))
    gbase = g1 * (1 - yy[..., None]) + g2 * yy[..., None]
    glyph = shade(gn, gbase, metal=p.get('metal', 0.0), spec=p.get('spec', 0.8), power=p.get('power', 70),
                  ambient=p.get('ambient', 0.5),
                  sky=hx(p['sky']) if 'sky' in p else None, ground=hx(p['ground']) if 'ground' in p else None,
                  horizon=hx(p['horizon']) if 'horizon' in p else None, ypos=yy)
    if p.get('outline'):
        ring = cv2.dilate(glyph_m, np.ones((int(S * p.get('outline_w', 0.022)),) * 2, np.uint8)).astype(np.float32) / 255
        ring = cv2.GaussianBlur(ring, (0, 0), 1.0)
        tile = tile * (1 - ring[..., None]) + hx(p['outline']) * ring[..., None]

    out = tile * (1 - gm[..., None]) + glyph * gm[..., None]

    # --- frost ---
    if p.get('snow'):
        snow = hx(p.get('snow_col', 'FFFFFF'))
        cap = snow_cap(seed + 5, depth=p.get('snow_depth', 0.15), avoid=glyph_m > 127).astype(np.float32) / 255
        lid = top_snow(glyph_m, thick=int(S * 0.03), seed=seed + 9).astype(np.float32) / 255
        both = np.maximum(cap, lid)
        sh2 = height_from_mask((both * 255).astype(np.uint8), S * 0.03, dome=0.6) + grain(seed + 4, 0.03, blur=1.2)
        sn = normals(sh2, 10)
        scol = shade(sn, snow, spec=0.5, power=25, ambient=0.85) + 0.08
        scol = scol * 0.92 + np.array([0.75, 0.85, 1.0]) * 0.08 * (1 - (sn[..., 2:3]))
        # soft shadow under snow
        ssh = cv2.GaussianBlur(np.roll(both, int(S * 0.012), 0), (0, 0), 4)
        out = out * (1 - 0.3 * ssh[..., None] * (1 - both[..., None]))
        out = out * (1 - both[..., None]) + scol * both[..., None]
        out = sparkles(out, seed + 3, n=p.get('sparkle_n', 9))

    # --- fairy lights traced round the glyph ---
    if p.get('bulbs'):
        out = string_lights(out, glyph_m, p, seed)

    if p.get('glow'):
        gl = cv2.GaussianBlur(gm, (0, 0), S * 0.03)
        out = out + hx(p['glow']) * gl[..., None] * 0.35

    # vignette + clip
    vg = 1 - 0.18 * (((xx - 0.5) ** 2 + (yy - 0.5) ** 2) * 2)
    out = np.clip(out * vg[..., None], 0, 1)
    img = Image.fromarray((out * 255).astype(np.uint8)).resize((180, 180), Image.LANCZOS)
    return img


def string_lights(out, glyph_m, p, seed):
    S = R
    o = max(5, int(S * p.get('bulb_out', 0.0)))   # string sits just outside the glyph edge
    ring = cv2.dilate(glyph_m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (o, o)))
    cs, _ = cv2.findContours(ring, cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
    wire = np.zeros((S, S), np.float32)
    bulbs = []
    step = S * p.get('bulb_step', 0.085)
    cols = [hx(c) for c in p['bulbs']]
    k = 0
    for c in cs:
        if cv2.arcLength(c, True) < S * 0.12: continue
        c = cv2.approxPolyDP(c, 1.2, True)
        pts = [tuple(map(float, q[0])) for q in c]
        cv2.polylines(wire, [np.int32(pts)], True, 1.0, p.get('wire_w', 5), cv2.LINE_AA)
        P = pts + [pts[0]]; carry = 0.0
        for (x0, y0), (x1, y1) in zip(P, P[1:]):
            d = math.hypot(x1 - x0, y1 - y0); t = carry
            while t < d:
                bulbs.append((x0 + (x1 - x0) * t / d, y0 + (y1 - y0) * t / d, cols[k % len(cols)])); k += 1; t += step
            carry = t - d
    wcol = hx(p.get('wire', '1E3B1F'))
    out = out * (1 - wire[..., None]) + wcol * wire[..., None]
    glow = np.zeros((S, S, 3), np.float32); core = np.zeros((S, S, 3), np.float32); cm = np.zeros((S, S), np.float32)
    rb = S * p.get('bulb_r', 0.012)
    for x, y, col in bulbs:
        cv2.circle(glow, (int(x), int(y)), int(rb * 2.2), tuple(map(float, col)), -1, cv2.LINE_AA)
        cv2.ellipse(core, (int(x), int(y)), (int(rb), int(rb * 1.25)), 0, 0, 360, tuple(map(float, col)), -1, cv2.LINE_AA)
        cv2.ellipse(cm, (int(x), int(y)), (int(rb), int(rb * 1.25)), 0, 0, 360, 1.0, -1, cv2.LINE_AA)
    glow = cv2.GaussianBlur(glow, (0, 0), rb * 1.8)
    out = out + glow * p.get('bulb_glow', 0.6)
    hot = core * 0.55 + 0.45  # bright centre
    out = out * (1 - cm[..., None]) + hot * cm[..., None]
    # specular dot on each bulb
    for x, y, _ in bulbs:
        cv2.circle(out, (int(x - rb * 0.35), int(y - rb * 0.45)), max(1, int(rb * 0.3)), (1, 1, 1), -1, cv2.LINE_AA)
    return out
