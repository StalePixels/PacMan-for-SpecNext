#!/usr/bin/env python3
"""Pac-Man core card: the lit marquee as a light box in front of the wall.
Shapes are drawn 8x large, reduced, and set to the Next's 3-bit levels; small
details go on afterwards as single pixels."""
import math, os
from PIL import Image, ImageDraw
W, H, S = 258, 108, 8
LV = [0, 36, 72, 109, 145, 182, 218, 255]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
GLOW = [(36, 36, 109), (72, 72, 145), (109, 109, 182), (145, 145, 218), (182, 182, 218)]
WALL, FLOOR = (36, 36, 109), (0, 0, 72)
BLACK, WHITE = (0, 0, 0), (255, 255, 255)
YEL, RED, BLUE = (255, 218, 0), (218, 0, 0), (109, 218, 255)
# light box, and the lit panel in it (inclusive)
BX0, BY0, BX1, BY1 = 20, 5, 237, 79
PX0, PY0, PX1, PY1 = 24, 9, 233, 75

def level(v, x, y):
    """One channel value to a 3-bit level with ordered dither."""
    v = max(0, min(255, v)) * 7 / 255
    n = int(v + 1e-6)
    return LV[min(7, n + (v - n > (BAYER[y % 4][x % 4] + .5) / 16))]

def near(v): return LV[round(max(0, min(255, v)) * 7 / 255)]

# ---------------------------------------------------------------- vector help
def rot(pts, a, cx, cy):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts]

def spline(p, closed=True, n=10):
    out, m = [], len(p)
    for i in range(m if closed else m - 1):
        g = (lambda k: p[k % m]) if closed else (lambda k: p[max(0, min(m - 1, k))])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for t in (j / n for j in range(n)):
            out.append(tuple(.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t
                                   + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    if not closed: out.append(p[-1])
    return out

big = Image.new('RGB', (W * S, H * S), WHITE)
D = ImageDraw.Draw(big)
def sc(p): return [(x * S, y * S) for x, y in p]
def line(p, w=1.0, c=BLACK):
    D.line(sc(p), fill=c, width=round(w * S), joint='curve')
    r = w / 2
    for x, y in (p[0], p[-1]): D.ellipse(sc([(x - r, y - r), (x + r, y + r)]), fill=c)
def shape(p, fill, w=1.1, c=BLACK):
    D.polygon(sc(p), fill=fill)
    if w: line(p + [p[0], p[1]], w, c)
def disc(x, y, r, c, ry=None):
    ry = ry or r
    D.ellipse(sc([(x - r, y - ry), (x + r, y + ry)]), fill=c)

# ------------------------------------------------------------------ lettering
def arc(cx, cy, r, a0, a1, n=24):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]

P = [(-11, 15), (-11, -14)] + arc(2.5, -4.5, 9.5, -90, 90) + [(1, 5), (1, 15)]
A = [(-16, 14), (0, -16), (16, 14)]
C = [(4, 0)] + arc(0, 0, 15, 37, 323, 48)
M = [(-14, 14), (-14, -16), (0, -1), (14, -16), (14, 14)]
N = [(-12, 14), (-12, -16), (3, -1), (3, -14), (12, -14), (12, 14)]
#          shape cx cy turn  dot         inner line
LETTERS = [(P, 43, 37.5, -10, (1.5, -4.5), [(-8, 12.3), (-1.8, 12.3), (-1.8, 7)]),
           (A, 69, 33.5, -8, (0, 4.5), [(3, 11.2), (11, 11.2), (7.6, 4.8)]),
           (C, 97, 29.5, 0, None, [(4.6, 3.6), (9.6, 7.6), (6, 11)]),
           (M, 146, 31, 3, None, [(4, 11.2), (11.2, 11.2), (11.2, 3)]),
           (A, 178, 35.5, 8, (0, 4.5), [(3, 11.2), (11, 11.2), (7.6, 4.8)]),
           (N, 211, 40, 11, None, [(3, 11.2), (9.2, 11.2), (9.2, 2)])]

# speed lines first, everything else covers them
for a, b in [((29, 19), (52, 13)), ((44, 19), (72, 12)),
             ((184, 14), (214, 20)), ((196, 12), (229, 19))]:
    line([a, b], .8)
def sweep(x0, y0, x1, y1, w):
    line(spline([(x0, y0), ((x0 + x1) / 2, (y0 + y1) / 2 - 1.5), (x1, y1)], False), w)
for q in [(56, 60, 100, 51, .9), (47, 65, 100, 55, .9), (66, 66, 100, 60, 1.6), (52, 71, 100, 64, .9),
          (158, 51, 200, 57, .9), (160, 55, 218, 64, .9)]:
    sweep(*q)

for off, col in (((-3, -2.4), BLUE), ((3, 3), RED), ((0, 0), YEL)):
    for g, cx, cy, a, dot, inner in LETTERS:
        shape(rot(g, a, cx + off[0], cy + off[1]), col, 1.15)
        if col == YEL:
            if dot:
                x, y = rot([dot], a, cx, cy)[0]
                disc(x, y, 1.7, BLACK)
            if inner: line(rot(inner, a, cx, cy), .75)

# ---------------------------------------------------------------------- ghost
gx, gy = 111, 58.5
def at(p, x=gx, y=gy): return [(x + a, y + b) for a, b in p]
shape(spline(at([(-13, 11), (-12.5, 2), (-11.5, -6), (-6, -12.5), (1, -14), (7, -10.5), (9, -4), (12, 2), (15, 9),
                 (10.5, 9), (7.5, 12.5), (3, 11), (-1, 14.5), (-5.5, 11.5)])), BLUE, 1.3)
shape(spline(at([(-7, 2.5), (-2, 3.5), (3, 1.5), (7, 2), (11, .5), (12.5, 6), (8, 6), (5, 9.5), (0, 8.5), (-3.5, 11.5), (-6.5, 7)])), RED, 1.1)
for x, y in ((-.5, -3), (5.2, -3.8)):
    disc(gx + x, gy + y, 3.1, BLACK, 4.1); disc(gx + x, gy + y, 2.2, YEL, 3.2)
    disc(gx + x + 1, gy + y + .8, 1.2, BLACK, 1.7)
line(at([(-5.5, -8.5), (-2, -8.6), (2.6, -6)]), 1.3)
line(at([(2.6, -6), (4, -8.6), (7, -9.4)]), 1.3)

# -------------------------------------------------------------------- Pac-Man
px, py = 145, 58.5
def pp(p): return at(p, px, py)
shape(spline(pp([(-10, 7), (-14, 8), (-15, 10.5), (-10, 13.5), (-4, 13), (2, 14.5), (8, 14.5), (6, 9), (0, 5)])), YEL, 1.2)
shape(spline(pp([(5, 7), (9, 10), (12, 8), (13.5, 2), (15.5, -4), (18, -4), (18, 2), (16, 9), (12, 14), (7, 12)])), YEL, 1.2)
shape(spline(pp([(-12.5, -3), (-9, -10), (-2, -13.5), (5, -12), (9, -5), (9, 3), (5.5, 9), (-1, 11), (-8, 9), (-12, 4)])), YEL, 1.2)
D.polygon(sc(spline(pp([(-6, 7), (0, 6), (5, 7), (6, 11), (2, 13), (-6, 11)]))), fill=YEL)
for x, y, r in ((5.6, -8, 4.4), (-3.4, -4.6, 5)):
    disc(px + x, py + y, r, BLACK); disc(px + x, py + y, r - 1, RED)
line(spline(pp([(-8.5, 3), (-5, 5.6), (0, 5.4), (5, 2)]), False), 1.1)

art = big.resize((W, H), Image.BOX)

# ---------------------------------------------------------------- composition
im = Image.new('RGB', (W, H), WALL)
px_ = im.load()
def put(x, y, c):
    if 0 <= x < W and 0 <= y < H: px_[x, y] = c

for y in range(H):
    for x in range(W):
        if y < 82:                      # wall with the glow of the box
            dx, dy = max(BX0 - x, 0, x - BX1), max(BY0 - y, 0, y - BY1)
            g = max(0, 1 - math.hypot(dx, dy * 1.2) / 16) ** 1.4
            n = g * (len(GLOW) - 1)
            put(x, y, GLOW[int(n) + (n % 1 > (BAYER[y % 4][x % 4] + .5) / 16)])
        else:                           # floor with a soft shadow
            put(x, y, FLOOR)
            q = math.hypot((x - 128.5) / 108, (y - 87) / 6)
            if q < 1 and (1 - q) * 2.0 > (BAYER[y % 4][x % 4] + .5) / 16: put(x, y, (0, 0, 36))

# the box: black metal, rounded corners, light on the top edge
for y in range(BY0, BY1 + 1):
    for x in range(BX0, BX1 + 1):
        if (x in (BX0, BX1)) and (y in (BY0, BY1)): continue
        c = (36, 36, 36)
        if y == BY0: c = (145, 145, 145)
        elif y == BY0 + 1: c = (72, 72, 72)
        elif x == BX0: c = (109, 109, 109)
        elif y == BY1 or x == BX1: c = BLACK
        put(x, y, c)
for y in range(PY0 - 1, PY1 + 2):
    for x in range(PX0 - 1, PX1 + 2): put(x, y, BLACK)
for x in (30, 80, 128, 177, 227):       # screws
    for y in (BY0 + 2, BY1 - 2):
        put(x, y, (182, 182, 182)); put(x + 1, y, (109, 109, 109))

# the panel, brightest along the tube, dimmer at the edges
src = art.load()
for y in range(PY0, PY1 + 1):
    for x in range(PX0, PX1 + 1):
        r, g, b = src[x, y]
        e = min(x - PX0, PX1 - x, y - PY0, PY1 - y)
        if min(r, g, b) > 245: put(x, y, [(182, 182, 182), (218, 218, 218), (255, 255, 218)][e] if e < 3 else WHITE)
        else: put(x, y, (near(r), near(g), near(b)))

# a lit upper-left edge and a darker lower-right edge inside the outlines
def dark(x, y): return sum(px_[x, y]) < 240 and px_[x, y][0] < 110
edge = {}
for y in range(PY0 + 1, PY1):
    for x in range(PX0 + 1, PX1):
        for base, hi, lo in ((YEL, (255, 255, 109), (255, 182, 0)), (BLUE, (182, 255, 255), (72, 182, 218)),
                             (RED, (255, 36, 0), (182, 0, 0))):
            if px_[x, y] == base and (base != BLUE or (y > 43 and 96 < x < 128)):
                if dark(x + 1, y + 1) or dark(x, y + 1): edge[x, y] = lo
                elif dark(x - 1, y - 1) or dark(x, y - 1): edge[x, y] = hi
for p, c in edge.items(): put(*p, c)

# Pac-Man's pupils, looking at the ghost, each with a glint
for x, y in ((138, 53), (148, 49)):
    for j in range(3):
        for i in range(3): put(x + i, y + j, BLACK)
    put(x, y, WHITE)

# the dash, square to the pixels
for x0, y0, c in ((114, 23, BLUE), (118, 27, RED), (116, 25, YEL)):
    for y in range(y0, y0 + 7):
        for x in range(x0, x0 + 9): put(x, y, c if x0 < x < x0 + 8 and y0 < y < y0 + 6 else BLACK)

# MIDWAY, bold letters by hand
F = {'M': ('1100011', '1110111', '1111111', '1101011', '1100011', '1100011'), 'I': ('11',) * 6,
     'D': ('11110', '11011', '11011', '11011', '11011', '11110'),
     'W': ('1100011', '1100011', '1101011', '1111111', '1110111', '1100011'),
     'A': ('01110', '11011', '11011', '11111', '11011', '11011'),
     'Y': ('110011', '110011', '011110', '001100', '001100', '001100')}
x = 177
for ch in 'MIDWAY':
    for j, row in enumerate(F[ch]):
        for i, b in enumerate(row):
            if b == '1': put(x + i, 65 + j, BLACK)
    x += len(F[ch][0]) + 1

# two rods up to the ceiling, with a collar on the box
for cx in (52, 205):
    for y in range(BY0):
        w = 3 if y >= BY0 - 2 else 1
        for x in range(cx - w + 1, cx + w + 1):
            put(x, y, (218, 218, 218) if x == cx - w + 1 else (36, 36, 36) if x == cx + w else (109, 109, 109))

im.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'card.png'))
