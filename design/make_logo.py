from PIL import Image, ImageDraw, ImageFilter, ImageChops
import math, sys
S = 4096
def lerp(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
def hexc(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))
# Background: diagonal gradient navy -> deep blue
bg = Image.new("RGB",(S,S))
top, bot = hexc("05081A"), hexc("101E57")
grad = Image.linear_gradient("L").resize((S,S))
bg = Image.composite(Image.new("RGB",(S,S),bot), Image.new("RGB",(S,S),top), grad)
def glow(img, color, cx, cy, r, alpha):
    layer = Image.new("RGB",(S,S),(0,0,0)); m = Image.new("L",(S,S),0)
    d = ImageDraw.Draw(m); d.ellipse([cx-r,cy-r,cx+r,cy+r], fill=alpha)
    m = m.filter(ImageFilter.GaussianBlur(r*0.55))
    layer.paste(Image.new("RGB",(S,S),color),(0,0),m)
    return ImageChops.screen(img, layer)
bg = glow(bg, hexc("00B8E6"), int(S*0.85), int(S*0.95), int(S*0.55), 150)
bg = glow(bg, hexc("4B2BC9"), int(S*0.05), int(S*0.05), int(S*0.5), 110)

# Mark: plug body + prongs + bolt cutout
mark = Image.new("L",(S,S),0); d = ImageDraw.Draw(mark)
cx = S//2
bw, bh = int(S*0.40), int(S*0.36)
by = int(S*0.40)
body = [cx-bw//2, by, cx+bw//2, by+bh]
d.rounded_rectangle(body, radius=int(S*0.11), fill=255)
# prongs
pw, ph = int(S*0.062), int(S*0.17)
for off in (-int(S*0.095), int(S*0.095)):
    d.rounded_rectangle([cx+off-pw//2, by-ph+int(S*0.03), cx+off+pw//2, by+int(S*0.04)], radius=pw//2, fill=255)
# cord
cw = int(S*0.075)
d.rounded_rectangle([cx-cw//2, by+bh-int(S*0.03), cx+cw//2, int(S*0.90)], radius=cw//2, fill=255)
# bolt cutout
bolt = [(0.14,-0.95),(-0.46,0.14),(-0.05,0.14),(-0.18,0.95),(0.46,-0.18),(0.06,-0.18)]
bs = S*0.135
bcx, bcy = cx, by+bh*0.52
pts = [(bcx+x*bs, bcy+y*bs) for x,y in bolt]
cut = Image.new("L",(S,S),0); ImageDraw.Draw(cut).polygon(pts, fill=255)
cut = cut.filter(ImageFilter.MaxFilter(1))
mark = ImageChops.subtract(mark, cut)

lime = hexc("7CFF4F"); cyan = hexc("00E0FF")
# fill gradient for the mark (lime top -> cyan bottom)
mg = Image.composite(Image.new("RGB",(S,S),cyan), Image.new("RGB",(S,S),lime), Image.linear_gradient("L").resize((S,S)))
# glow
g1 = mark.filter(ImageFilter.GaussianBlur(S*0.035))
g2 = mark.filter(ImageFilter.GaussianBlur(S*0.012))
out = bg.copy()
glowlayer = Image.new("RGB",(S,S),(0,0,0)); glowlayer.paste(Image.new("RGB",(S,S),lime),(0,0),g1.point(lambda v:int(v*0.85)))
out = ImageChops.screen(out, glowlayer)
glowlayer2 = Image.new("RGB",(S,S),(0,0,0)); glowlayer2.paste(mg,(0,0),g2.point(lambda v:int(v*0.6)))
out = ImageChops.screen(out, glowlayer2)
out.paste(mg,(0,0),mark)
# smooth top sheen on the body
sheen = Image.linear_gradient("L").resize((S,S)).point(lambda v: max(0, 60 - v))  # bright at top, fades by ~25%
sheen = ImageChops.multiply(sheen, mark)
out.paste(Image.new("RGB",(S,S),(255,255,255)),(0,0),sheen)
# solid dark bolt with soft inner glow edge
boltfill = Image.new("RGB",(S,S),hexc("071034"))
out.paste(boltfill,(0,0),cut)
edge = ImageChops.subtract(cut.filter(ImageFilter.MaxFilter(9)), cut.filter(ImageFilter.MinFilter(25)))
icon = out.resize((1024,1024), Image.LANCZOS)
icon.save(sys.argv[1])
# preview with iOS-like mask
m = Image.new("L",(1024,1024),0); ImageDraw.Draw(m).rounded_rectangle([0,0,1023,1023], radius=230, fill=255)
prev = Image.new("RGB",(1200,1200),(242,242,247)); prev.paste(icon,(88,88),m)
prev.save(sys.argv[2])
