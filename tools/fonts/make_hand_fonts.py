"""Builds the three clock-hand fonts that make widget clocks live without the old clock-hand effect.

A widget's `Text(ref, style: .timer)` counts up every second on its own. With `ref` set to midnight the day
before, it reads "HH:MM:SS" (hours 24-47). These fonts draw every digit and colon as nothing, and use
OpenType rules to swap the right digits for one picture of a hand at the right angle:
  PlugdSecond: SS -> second hand (60 frames)    PlugdMinute: MM -> minute hand (60 frames)
  PlugdHour:   HH:M -> hour hand (72 frames, every 10 minutes)
Each font's em square is the hand's square, centre at the middle, 12 o'clock up.
"""
import math, os, sys, tempfile
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString

EM = 1000
C = EM / 2
DIG = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
POS = ["h1", "h2", "m1", "m2", "s1", "s2"]

def capsule(w, y0, y1, n=12):
    """Points of a capsule of width w along the y axis from y0 (tail) to y1 (tip), centred x=0."""
    r = w / 2
    pts = []
    for i in range(n + 1):  # top cap
        a = math.pi * i / n
        pts.append((r * math.cos(a), y1 - r + r * math.sin(a)))
    for i in range(n + 1):  # bottom cap
        a = math.pi + math.pi * i / n
        pts.append((r * math.cos(a), y0 + r + r * math.sin(a)))
    return pts

def circle(cx, cy, r, n=24):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]

def rot(pts, deg):
    a = -math.radians(deg)  # clockwise
    ca, sa = math.cos(a), math.sin(a)
    return [(round(C + x * ca - y * sa), round(C + x * sa + y * ca)) for x, y in pts]

def draw(shapes, deg):
    pen = TTGlyphPen(None)
    for pts in shapes:
        p = rot(pts, deg)
        pen.moveTo(p[0])
        for q in p[1:]:
            pen.lineTo(q)
        pen.closePath()
    return pen.glyph()

def empty():
    return TTGlyphPen(None).glyph()

# Hand shapes in em units (y up, centre 0,0), matching ClockFace's hands with em = dial side.
HANDS = {
    "PlugdHour":   [capsule(50, -10, 250)],
    "PlugdMinute": [capsule(30, -10, 360)],
    "PlugdSecond": [capsule(12, -100, 360), circle(0, 300, 17.5)],
}

def build(name, out):
    frames = {}
    lig = []
    if name == "PlugdSecond":
        for a in range(10):
            for b in range(10):
                lig.append(f"sub s1_{a} s2_{b} by f{(10*a+b) % 60:02d};")
        for k in range(60):
            frames[f"f{k:02d}"] = k * 6
    elif name == "PlugdMinute":
        for a in range(10):
            for b in range(10):
                lig.append(f"sub m1_{a} m2_{b} by f{(10*a+b) % 60:02d};")
        for k in range(60):
            frames[f"f{k:02d}"] = k * 6
    else:
        for a in range(10):
            for b in range(10):
                for c in range(10):
                    k = ((10 * a + b) % 12) * 6 + min(c, 5)
                    lig.append(f"sub h1_{a} h2_{b} colon m1_{c} by f{k:02d};")
        for k in range(72):
            frames[f"f{k:02d}"] = k * 5

    order = [".notdef", "space", "colon"] + DIG + [f"{p}_{d}" for p in POS for d in range(10)] + sorted(frames)
    glyphs, metrics = {}, {}
    for g in order:
        if g in frames:
            glyphs[g] = draw(HANDS[name], frames[g]); metrics[g] = (EM, 0)
        else:
            glyphs[g] = empty(); metrics[g] = (0, 0)
    cmap = {0x20: "space", 0x3A: "colon", 0x2236: "colon"}
    for i, d in enumerate(DIG):
        cmap[0x30 + i] = d

    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({g: (metrics[g][0], glyphs[g].xMin if hasattr(glyphs[g], "xMin") and glyphs[g].numberOfContours else 0) for g in order})
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    fb.setupNameTable({"familyName": name, "styleName": "Regular", "psName": name, "fullName": name, "uniqueFontIdentifier": name + "-1"})
    fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0, usWinAscent=EM, usWinDescent=0, fsType=0)
    fb.setupPost()
    fb.setupMaxp()

    to = "\n".join(f"lookup TO_{p} {{ sub [{' '.join(DIG)}] by [{' '.join(f'{p}_{d}' for d in range(10))}]; }} TO_{p};" for p in POS)
    D = "@D"
    fea = f"""
languagesystem DFLT dflt;
languagesystem latn dflt;
@D = [{' '.join(DIG)}];
{to}
lookup MARK {{
  sub @D' lookup TO_h1 @D colon @D @D colon @D @D;
  sub @D' lookup TO_h2 colon @D @D colon @D @D;
  sub @D' lookup TO_m1 @D colon @D @D;
  sub @D' lookup TO_m2 colon @D @D;
  sub @D' lookup TO_s1 @D;
  sub @D' lookup TO_s2;
}} MARK;
lookup LIG {{
  {chr(10).join(lig)}
}} LIG;
feature ccmp {{ lookup MARK; lookup LIG; }} ccmp;
feature calt {{ lookup MARK; lookup LIG; }} calt;
feature liga {{ lookup MARK; lookup LIG; }} liga;
feature rlig {{ lookup MARK; lookup LIG; }} rlig;
feature tnum {{ lookup MARK; lookup LIG; }} tnum;
feature pnum {{ lookup MARK; lookup LIG; }} pnum;
feature lnum {{ lookup MARK; lookup LIG; }} lnum;
"""
    addOpenTypeFeaturesFromString(fb.font, fea)
    fb.save(out)

if __name__ == "__main__":
    outdir = sys.argv[1] if len(sys.argv) > 1 else "Resources/Fonts"
    os.makedirs(outdir, exist_ok=True)
    for n in HANDS:
        build(n, os.path.join(outdir, n + ".ttf"))
        print("built", n)
