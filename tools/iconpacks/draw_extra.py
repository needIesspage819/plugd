"""Simple hand-drawn masks for the built-in apps that have no brand glyph (Phone, Mail, Clock ...)."""
import math, os
from PIL import Image, ImageDraw
N = 640; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'extra')
def new(): im = Image.new('L', (N, N), 0); return im, ImageDraw.Draw(im)
def save(im, n): im.resize((160, 160), Image.LANCZOS).save(os.path.join(OUT, n + '.png'))
c = N / 2
# phone handset
im, d = new()
d.arc([90, 90, 550, 550], 100, 170, fill=255, width=95)
d.rounded_rectangle([95, 220, 225, 330], 40, fill=255); im = im.rotate(-12, resample=Image.BICUBIC)
im2, d2 = new(); d2.arc([90, 90, 550, 550], 100, 170, fill=255, width=95)
im = Image.new('L', (N, N)); d = ImageDraw.Draw(im)
d.arc([60, 60, 580, 580], 95, 175, fill=255, width=100)
d.rounded_rectangle([40, 210, 190, 380], 55, fill=255)
d.rounded_rectangle([260, 440, 430, 590], 55, fill=255)
save(im.rotate(-45, resample=Image.BICUBIC, center=(c, c)), 'phone')
# messages bubble
im, d = new(); d.ellipse([90, 130, 550, 470], fill=255); d.polygon([(170, 400), (120, 540), (290, 450)], fill=255); save(im, 'messages')
# mail envelope
im, d = new(); d.rounded_rectangle([90, 160, 550, 480], 40, outline=255, width=46); d.line([(110, 185), (c, 350), (530, 185)], fill=255, width=46, joint='curve'); save(im, 'mail')
# camera
im, d = new(); d.rounded_rectangle([80, 190, 560, 500], 60, fill=255); d.rounded_rectangle([230, 130, 410, 220], 30, fill=255)
d.ellipse([c - 120, 225, c + 120, 465], fill=0); d.ellipse([c - 80, 265, c + 80, 425], fill=255); save(im, 'camera')
# settings gear
im, d = new(); R1, R2 = 240, 175
pts = []
for i in range(48):
    a = i / 48 * 2 * math.pi; r = R1 if (i % 6) in (0, 1, 2) else R2
    pts.append((c + r * math.cos(a), c + r * math.sin(a)))
d.polygon(pts, fill=255); d.ellipse([c - 85, c - 85, c + 85, c + 85], fill=0); save(im, 'settings')
# clock
im, d = new(); d.ellipse([90, 90, 550, 550], outline=255, width=48); d.line([(c, c), (c, 180)], fill=255, width=44); d.line([(c, c), (440, 380)], fill=255, width=44)
d.ellipse([c - 32, c - 32, c + 32, c + 32], fill=255); save(im, 'clock')
# calendar
im, d = new(); d.rounded_rectangle([100, 130, 540, 530], 50, outline=255, width=44); d.rectangle([100, 130, 540, 230], fill=255)
for x in (210, 430): d.rounded_rectangle([x - 22, 80, x + 22, 180], 20, fill=255)
for yy in (300, 410):
    for xx in (200, 320, 440): d.rounded_rectangle([xx - 35, yy - 30, xx + 35, yy + 30], 10, fill=255)
save(im, 'calendar')
# weather: sun peeking over a cloud
im, d = new(); sx, sy = 400, 220
d.ellipse([sx - 95, sy - 95, sx + 95, sy + 95], fill=255)
for i in range(8):
    a = i / 8 * 2 * math.pi; d.line([(sx + 130 * math.cos(a), sy + 130 * math.sin(a)), (sx + 175 * math.cos(a), sy + 175 * math.sin(a))], fill=255, width=32)
cl = [(80, 300, 300, 520), (190, 210, 450, 470), (330, 310, 560, 530)]
for b in cl: d.ellipse([b[0] - 28, b[1] - 28, b[2] + 28, b[3] + 28], fill=0)
d.rectangle([150, 400, 480, 548], fill=0)
for b in cl: d.ellipse(b, fill=255)
d.rectangle([190, 420, 450, 520], fill=255); save(im, 'weather')
# notes
im, d = new(); d.rounded_rectangle([130, 90, 510, 550], 40, outline=255, width=44)
for y in (230, 320, 410): d.line([(200, y), (440, y)], fill=255, width=34)
save(im, 'notes')
# music note
im, d = new(); d.ellipse([110, 380, 290, 530], fill=255); d.ellipse([350, 330, 530, 480], fill=255)
d.rectangle([245, 130, 290, 460], fill=255); d.rectangle([485, 90, 530, 410], fill=255); d.polygon([(245, 130), (530, 70), (530, 170), (245, 230)], fill=255); save(im, 'music')
# maps pin
im, d = new(); d.ellipse([170, 80, 470, 380], fill=255); d.polygon([(185, 290), (c, 570), (455, 290)], fill=255); d.ellipse([c - 65, 165, c + 65, 295], fill=0); save(im, 'maps')
# photos flower
im, d = new()
for i in range(8):
    a = i / 8 * 2 * math.pi; x, y = c + 135 * math.cos(a), c + 135 * math.sin(a)
    d.ellipse([x - 95, y - 95, x + 95, y + 95], outline=255, width=30)
save(im, 'photos')
# plugd bolt
im, d = new(); d.polygon([(360, 70), (150, 360), (300, 360), (250, 570), (490, 260), (335, 260)], fill=255); save(im, 'plugd')
print('ok')
