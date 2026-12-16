# Makes 3 Plugd app icon concepts (1024 px) and a home screen preview sheet.
import math, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops, ImageFont
S = 2048
out = sys.argv[1]
def hexc(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))
def vgrad(c1, c2, angle=90):
    y, x = np.mgrid[0:S,0:S].astype(np.float32)/S
    a = math.radians(angle); t = (x*math.cos(a) + y*math.sin(a)); t = (t-t.min())/(t.max()-t.min())
    c1, c2 = np.array(c1,np.float32), np.array(c2,np.float32)
    img = c1[None,None,:]*(1-t[...,None]) + c2[None,None,:]*t[...,None]
    return Image.fromarray(img.astype(np.uint8))
def solid(c): return Image.new("RGB",(S,S),c)
def bolt_pts(cx, cy, s):
    b = [(0.14,-0.95),(-0.46,0.14),(-0.05,0.14),(-0.18,0.95),(0.46,-0.18),(0.06,-0.18)]
    return [(cx+x*s, cy+y*s) for x,y in b]

# ---------- 1: Charge Ring ----------
def ring():
    img = vgrad(hexc("16161D"), hexc("050507"), 90)
    cx = cy = S/2; R = S*0.30; W = S*0.105
    track = Image.new("L",(S,S),0); d = ImageDraw.Draw(track)
    d.ellipse([cx-R-W/2, cy-R-W/2, cx+R+W/2, cy+R+W/2], fill=255)
    d.ellipse([cx-R+W/2, cy-R+W/2, cx+R-W/2, cy+R-W/2], fill=0)
    img.paste(solid((40,40,48)),(0,0),track)
    # conic gradient
    y, x = np.mgrid[0:S,0:S].astype(np.float32)
    ang = (np.degrees(np.arctan2(y-cy, x-cx)) + 90) % 360  # 0 at top, clockwise
    sweep = 300
    t = np.clip(ang/sweep, 0, 1)
    c1, c2 = np.array(hexc("B8FF3C"),np.float32), np.array(hexc("22E1FF"),np.float32)
    conic = Image.fromarray((c1*(1-t[...,None]) + c2*t[...,None]).astype(np.uint8))
    arcm = Image.fromarray(((ang <= sweep)*255).astype(np.uint8))
    arcm = ImageChops.multiply(arcm, track)
    d2 = ImageDraw.Draw(arcm)
    glow = arcm.filter(ImageFilter.GaussianBlur(S*0.03))
    gl = Image.new("RGB",(S,S),(0,0,0)); gl.paste(conic,(0,0),glow.point(lambda v:int(v*0.55)))
    img = ImageChops.screen(img, gl)
    img.paste(conic,(0,0),arcm)
    for a, col in ((0, c1), (sweep, c2)):  # round caps in the right color
        r = math.radians(a-90); px, py = cx+R*math.cos(r), cy+R*math.sin(r)
        ImageDraw.Draw(img).ellipse([px-W/2, py-W/2, px+W/2, py+W/2], fill=tuple(int(v) for v in col))
    bm = Image.new("L",(S,S),0); ImageDraw.Draw(bm).polygon(bolt_pts(cx, cy, S*0.15), fill=255)
    img.paste(solid((255,255,255)),(0,0),bm)
    return img

# ---------- 2: Liquid P ----------
def liquid():
    img = vgrad(hexc("FF8A5B"), hexc("6A2BF2"), 60)
    # soft light blob
    bl = Image.new("L",(S,S),0); ImageDraw.Draw(bl).ellipse([S*0.05,-S*0.2,S*0.75,S*0.45], fill=120)
    bl = bl.filter(ImageFilter.GaussianBlur(S*0.12))
    img.paste(solid((255,214,170)),(0,0),bl)
    P = Image.new("L",(S,S),0); d = ImageDraw.Draw(P)
    br = S*0.195; sw = S*0.165; top, bot = S*0.19, S*0.81
    total = sw*0.5 + br*2.1
    x0 = S/2 - total/2; x1 = x0 + sw
    d.rounded_rectangle([x0, top, x1, bot], radius=sw/2, fill=255)
    d.rounded_rectangle([x0, top, x1 + br*1.55, top + 2*br], radius=br, fill=255)
    d.rectangle([x0, top, x0+br*1.05, top+br], fill=255)
    cin = br*0.40
    cut = Image.new("L",(S,S),0); ImageDraw.Draw(cut).rounded_rectangle([x1, top+br-cin, x1 + br*1.55 - (br-cin), top+br+cin], radius=cin, fill=255)
    P = ImageChops.subtract(P, cut)
    # liquid line
    yy, xx = np.mgrid[0:S,0:S].astype(np.float32)
    wave = S*0.52 + S*0.02*np.sin(xx/S*2*math.pi*1.6 + 0.6)
    liq = Image.fromarray(((yy > wave)*255).astype(np.uint8))
    liqP = ImageChops.multiply(liq, P)
    # glass top part
    shadow = P.filter(ImageFilter.GaussianBlur(S*0.025)).point(lambda v:int(v*0.35))
    img.paste(solid((60,10,90)),(int(S*0.0),int(S*0.02)),shadow)
    img.paste(solid((255,255,255)),(0,0),P.point(lambda v:int(v*0.28)))
    edge = ImageChops.subtract(P, P.filter(ImageFilter.MinFilter(13)))
    img.paste(solid((255,255,255)),(0,0),edge.point(lambda v:int(v*0.8)))
    img.paste(solid((255,255,255)),(0,0),liqP)
    return img

# ---------- 3: Cable P ----------
def cable():
    img = vgrad(hexc("F6F2EA"), hexc("E6DFD1"), 90)
    ink = hexc("15130E"); orange = hexc("FF5A1F")
    w = S*0.088; sx = S*0.34; top = S*0.20; rc = S*0.07; br = S*0.17; bx = S*0.52
    pts = []
    def line(a, b, n=600):
        for i in range(n+1): t=i/n; pts.append((a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t))
    def arc(cx, cy, r, a0, a1, n=600):
        for i in range(n+1):
            a = math.radians(a0+(a1-a0)*i/n); pts.append((cx+r*math.cos(a), cy+r*math.sin(a)))
    line((sx, S*1.05), (sx, top+rc))
    arc(sx+rc, top+rc, rc, 180, 270)
    line((sx+rc, top), (bx, top))
    arc(bx, top+br, br, -90, 90)
    endx = sx + w/2 + S*0.16
    line((bx, top+2*br), (endx, top+2*br))
    m = Image.new("L",(S,S),0); d = ImageDraw.Draw(m)
    for x, y in pts: d.ellipse([x-w/2, y-w/2, x+w/2, y+w/2], fill=255)
    img.paste(solid(ink),(0,0),m)
    hy = top + 2*br
    o = ImageDraw.Draw(img)
    hw = S*0.075
    o.rounded_rectangle([endx-hw, hy-S*0.072, endx+S*0.0, hy+S*0.072], radius=S*0.024, fill=orange)
    for dy in (-0.032, 0.032):
        o.rounded_rectangle([sx+w/2+S*0.022, hy+dy*S-S*0.012, endx-hw+2, hy+dy*S+S*0.012], radius=S*0.012, fill=orange)
    return img

icons = {"1": ring(), "2": liquid(), "3": cable()}
names = {"1": "Charge Ring", "2": "Liquid P", "3": "Cable P"}
small = {}
for k, im in icons.items():
    i = im.resize((1024,1024), Image.LANCZOS); i.save(f"{out}/plugd-icon-{k}.png"); small[k] = i

# Home screen preview sheet
W, H = 1800, 1350
sheet = vgrad(hexc("1B2235"), hexc("0B0E16"), 90).resize((W,H))
def font(sz, bold=True):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]:
        try: return ImageFont.truetype(p, sz)
        except: pass
    return ImageFont.load_default()
dr = ImageDraw.Draw(sheet)
mask = Image.new("L",(440,440),0); ImageDraw.Draw(mask).rounded_rectangle([0,0,439,439], radius=100, fill=255)
for idx, k in enumerate(["1","2","3"]):
    x = 120 + idx*560; y = 300
    ic = small[k].resize((440,440), Image.LANCZOS)
    sh = Image.new("L",(W,H),0); ImageDraw.Draw(sh).rounded_rectangle([x, y+24, x+440, y+464], radius=100, fill=150)
    sh = sh.filter(ImageFilter.GaussianBlur(30)); sheet.paste((0,0,0),(0,0),sh)
    sheet.paste(ic,(x,y),mask)
    dr.text((x+220, y+510), "Plugd", font=font(46, False), fill=(235,238,245), anchor="mm")
    dr.text((x+220, y+600), f"{k}  {names[k]}", font=font(52), fill=(255,255,255), anchor="mm")
    # small size check
    ic2 = small[k].resize((120,120), Image.LANCZOS); m2 = Image.new("L",(120,120),0); ImageDraw.Draw(m2).rounded_rectangle([0,0,119,119], radius=27, fill=255)
    sheet.paste(ic2,(x+160, y+680),m2)
dr.text((W/2, 150), "Pick a Plugd icon: 1, 2 or 3", font=font(64), fill=(255,255,255), anchor="mm")
sheet.save(f"{out}/plugd-icon-options.png")
