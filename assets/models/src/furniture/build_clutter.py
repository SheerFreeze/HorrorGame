"""Small things for walls and shelves, each one different: twelve landscapes, eight portraits, ten rows of books.
They fit scenes/props/clutter/picture_landscape.tscn (0.95 by 0.65), picture_portrait.tscn (0.5 by 0.68) and book_row.tscn.
Paintings are painted into the mesh as colours, so they need no pictures of their own.
Run: blender --background --factory-startup --python build_clutter.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
mix = lambda a, b, t: tuple(p + (q - p) * max(0.0, min(1.0, t)) for p, q in zip(a, b))
made = {}


def frame(c, hw, hh, tint, wide=0.05, gilt=False):
    """A moulded frame, mitred at the corners, lying against the wall at z = 0; the opening is left for the painting."""
    prof = [(0.0, 0.0), (0.0, 0.022), (0.010, 0.030), (wide * 0.62, 0.024), (wide - 0.006, 0.020), (wide, 0.012)]   # how far in, how far out
    for i in range(4):
        turn = lambda u, v: ((-u, -v), (v, -u), (u, v), (-v, u))[i]
        long, short = (hw, hh) if i % 2 == 0 else (hh, hw)
        for k in range(len(prof) - 1):
            (d0, z0), (d1, z1) = prof[k], prof[k + 1]
            pts = [(*turn(-(long - d0), short - d0), z0), (*turn(long - d0, short - d0), z0), (*turn(long - d1, short - d1), z1), (*turn(-(long - d1), short - d1), z1)]
            n = turn(0, z0 - z1 if k else 1.0) if False else turn(0, (z1 - z0) if k == 0 else (z0 - z1) * -1)
            col = shade(tint, (0.6, 1.1, 1.0, 0.9, 0.5)[k])
            if gilt and k in (1, 3):
                col = (0.62, 0.42, 0.14)
            c.quad(pts, (n[0], n[1], max(d1 - d0, 0.001)), WOOD, col, 0 if i % 2 == 0 else 1)


def canvas(c, hw, hh, colour, nx, ny, z=0.013):
    """The painted ground: a net of points, each given its colour by colour(x from 0 to 1, y from 0 to 1)."""
    v = [[c.bm.verts.new(P(-hw + 2 * hw * i / nx, -hh + 2 * hh * j / ny, z)) for i in range(nx + 1)] for j in range(ny + 1)]
    q = [[tuple(max(0.0, min(1.0, k * c.rng.uniform(0.92, 1.08))) for k in colour(i / nx, j / ny)) for i in range(nx + 1)] for j in range(ny + 1)]
    uv = lambda i, j: c.place_uv(CLOTH, i / nx * hw * 2, j / ny * hh * 2, hh * 2, (0.0, 0.0))
    for j in range(ny):
        for i in range(nx):
            ids = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            c.face([v[b][a] for a, b in ids], (0, 0, 1), [uv(a, b) for a, b in ids], [q[b][a] for a, b in ids], smooth=True)


class Brush:
    """Shapes laid over the ground, in the painting's own measure: x and y from 0 to 1."""

    def __init__(self, c, hw, hh, light=2.0):
        self.c, self.hw, self.hh, self.z = c, hw, hh, 0.0138; self.light = light

    def shape(self, pts, col, shade_to=None):
        self.z += 0.00012; pts = [(min(1.0, max(0.0, x)), min(1.0, max(0.0, y))) for x, y in pts]     # nothing leaves the frame
        w = [((x * 2 - 1) * self.hw, (y * 2 - 1) * self.hh, self.z) for x, y in pts]
        lo, hi = min(p[1] for p in pts), max(p[1] for p in pts)
        cols = [shade(mix(shade_to or col, col, (p[1] - lo) / max(1e-6, hi - lo)), self.light) for p in pts]
        self.c.face(w, (0, 0, 1), [self.c.place_uv(CLOTH, p[0], p[1] + self.hh, self.hh * 2, (0, 0)) for p in w], cols)

    def oval(self, x, y, rx, ry, col, low=None, n=18, wob=0.0):
        self.shape([(x + math.cos(k / n * 6.2832) * rx * (1 + self.c.rng.uniform(-wob, wob)), y + math.sin(k / n * 6.2832) * ry * (1 + self.c.rng.uniform(-wob, wob))) for k in range(n)], col, low)

    def box(self, x0, y0, x1, y1, col, low=None):
        self.shape([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col, low)

    def tree(self, x, y, s, leaf=(0.05, 0.075, 0.03), bare=False):
        trunk = (0.035, 0.022, 0.015)
        self.shape([(x - 0.008 * s, y), (x + 0.008 * s, y), (x + 0.004 * s, y + 0.20 * s), (x - 0.004 * s, y + 0.20 * s)], trunk)
        if bare:
            for a, r in ((-0.9, 0.15), (-0.45, 0.19), (0.1, 0.21), (0.5, 0.18), (1.0, 0.14)):
                dx, dy = math.sin(a) * r * s * 0.55, math.cos(a) * r * s
                self.shape([(x - 0.003 * s, y + 0.13 * s), (x + 0.003 * s, y + 0.13 * s), (x + dx, y + 0.16 * s + dy)], trunk)
        else:
            for dx, dy, r in ((0, 0.27, 0.075), (-0.045, 0.23, 0.055), (0.045, 0.22, 0.055), (0.01, 0.34, 0.05)):
                self.oval(x + dx * s, y + dy * s, r * s, r * s * 1.35, shade(leaf, 1.5), shade(leaf, 0.7), wob=0.12)

    def barn(self, x, y, s, wall=(0.24, 0.045, 0.03), roof=(0.10, 0.09, 0.085)):
        w, h = 0.085 * s, 0.13 * s
        self.box(x - w, y, x + w * 1.6, y + h, shade(wall, 0.75), shade(wall, 0.5))
        self.shape([(x - w, y), (x + w * 0.5, y), (x + w * 0.5, y + h), (x - w * 0.25, y + h * 1.65), (x - w, y + h)], wall, shade(wall, 0.7))
        self.shape([(x + w * 0.5, y + h), (x + w * 1.6, y + h), (x + w * 0.95, y + h * 1.65), (x - w * 0.25, y + h * 1.65)], roof)
        self.box(x - w * 0.5, y, x, y + h * 0.6, (0.02, 0.015, 0.012))

    def house(self, x, y, s, lit=False):
        w, h = 0.075 * s, 0.17 * s; wall = (0.42, 0.40, 0.34)
        self.box(x - w, y, x + w, y + h, wall, shade(wall, 0.6))
        self.shape([(x - w * 1.12, y + h), (x + w * 1.12, y + h), (x + w * 0.6, y + h * 1.55), (x - w * 0.6, y + h * 1.55)], (0.07, 0.07, 0.08))
        self.box(x + w * 0.3, y + h * 1.45, x + w * 0.5, y + h * 1.85, (0.20, 0.09, 0.06))
        for k, (dx, dy) in enumerate(((-0.55, 0.62), (0.0, 0.62), (0.55, 0.62), (-0.55, 0.18), (0.55, 0.18))):
            glow = (0.85, 0.50, 0.12) if lit and k == 2 else (0.03, 0.035, 0.045)
            self.box(x + (dx - 0.14) * w, y + dy * h, x + (dx + 0.14) * w, y + (dy + 0.24) * h, glow)
        self.box(x - 0.14 * w, y, x + 0.14 * w, y + 0.36 * h, (0.06, 0.03, 0.02))

    def church(self, x, y, s):
        wall = (0.48, 0.46, 0.41)
        self.box(x, y, x + 0.13 * s, y + 0.12 * s, shade(wall, 0.8), shade(wall, 0.5))
        self.shape([(x, y + 0.12 * s), (x + 0.135 * s, y + 0.12 * s), (x + 0.115 * s, y + 0.20 * s), (x, y + 0.20 * s)], (0.07, 0.07, 0.08))
        self.box(x - 0.035 * s, y, x + 0.012 * s, y + 0.25 * s, wall, shade(wall, 0.65))
        self.shape([(x - 0.04 * s, y + 0.25 * s), (x + 0.017 * s, y + 0.25 * s), (x - 0.0115 * s, y + 0.46 * s)], (0.06, 0.06, 0.07))

    def road(self, x0, x1, top, col=(0.30, 0.22, 0.13)):
        n = 8; left, right = [], []
        for k in range(n + 1):
            t = k / n; mid = x0 + (x1 - x0) * t + 0.10 * math.sin(t * 4.5) * (1 - t); w = 0.11 * (1 - t) ** 1.5 + 0.004
            left.append((mid - w, top * t)); right.append((mid + w, top * t))
        for k in range(n):
            self.shape([left[k], right[k], right[k + 1], left[k + 1]], shade(col, 0.8 + 0.2 * k / n))

    def fence(self, y, x0=0.0, x1=1.0, s=1.0, col=(0.06, 0.045, 0.035)):
        for k in range(int((x1 - x0) / (0.06 * s)) + 1):
            x = x0 + k * 0.06 * s; self.box(x - 0.004 * s, y - 0.035 * s, x + 0.004 * s, y + 0.055 * s, col)
        for dy in (0.005, 0.035):
            self.box(x0, y + dy * s, x1, y + dy * s + 0.008 * s, col)


def landscape(k, name, sky, hills, field, draw, line=0.42, rough=0.07, clouds=0.25, wood=STAIN, gilt=False):
    """sky: top and horizon; hills: far and near; field: far and near."""
    c = Cabinet(500 + k); hw, hh = 0.475, 0.325; iw, ih = hw - 0.05, hh - 0.05
    ph = [c.rng.uniform(0, 6.28) for _ in range(6)]
    ridge = lambda x, i: line + rough * (1.0 - 0.45 * i) + rough * (0.7 * math.sin(x * (4 + 2 * i) + ph[i]) + 0.35 * math.sin(x * (11 + 3 * i) + ph[i + 2])) - 0.04 * i
    def colour(x, y):
        s = mix(sky[1], sky[0], (y - line) / (1 - line) * 1.15)
        puff = math.sin(x * 9 + ph[4] + 3 * y) * math.sin(y * 21 + ph[5] + 2 * x)
        s = mix(s, mix(sky[1], (0.5, 0.5, 0.5), 0.3), clouds * max(0.0, puff))
        soft = lambda edge: max(0.0, min(1.0, (edge - y) / 0.05 + 0.5))      # the net is coarse: a hard edge would come out in steps
        s = mix(s, shade(hills[0], 0.85 + 0.3 * (y - line)), soft(ridge(x, 0))); s = mix(s, hills[1], soft(ridge(x, 1)))
        t = 1 - y / (line * 0.92)
        return shade(mix(s, shade(mix(field[0], field[1], t), 0.9 + 0.14 * math.sin(x * 34 + y * 50 + ph[0])), soft(line * 0.92)), 2.3)
    frame(c, hw, hh, wood, gilt=gilt); canvas(c, iw + 0.002, ih + 0.002, colour, 44, 30)
    draw(Brush(c, iw, ih)); made[name] = finish(c, name, MAT, keep_blend=False, mesh_name=name + "_NoShadow")


DUSK, GREY, GOLD, NIGHT, COLD = ((0.07, 0.09, 0.15), (0.42, 0.22, 0.12)), ((0.16, 0.19, 0.21), (0.36, 0.36, 0.32)), ((0.16, 0.22, 0.27), (0.56, 0.42, 0.20)), ((0.012, 0.018, 0.035), (0.06, 0.08, 0.11)), ((0.22, 0.26, 0.30), (0.50, 0.50, 0.48))
MOSS, HAY, SNOW, MUD, REED = ((0.12, 0.15, 0.06), (0.05, 0.07, 0.025)), ((0.42, 0.29, 0.09), (0.20, 0.12, 0.04)), ((0.50, 0.52, 0.54), (0.36, 0.39, 0.43)), ((0.15, 0.11, 0.07), (0.06, 0.04, 0.03)), ((0.20, 0.18, 0.09), (0.07, 0.07, 0.04))
FAR, PINE, BLUEHILL = ((0.13, 0.16, 0.17), (0.07, 0.10, 0.07)), ((0.05, 0.075, 0.07), (0.022, 0.035, 0.025)), ((0.14, 0.18, 0.23), (0.09, 0.12, 0.12))


def twelve():
    def a(b): b.road(0.35, 0.62, 0.36); b.barn(0.70, 0.33, 1.15); b.tree(0.87, 0.31, 0.9); b.fence(0.24, 0.0, 0.33)
    def d(b): b.church(0.55, 0.34, 1.0); b.tree(0.36, 0.30, 1.0); b.tree(0.80, 0.33, 0.6); b.road(0.70, 0.55, 0.35)
    def e(b): b.tree(0.62, 0.22, 2.1, bare=True); [b.shape([(x, y), (x + 0.018, y + 0.012), (x + 0.036, y + 0.002), (x + 0.018, y + 0.006)], (0.02, 0.02, 0.025)) for x, y in ((0.30, 0.80), (0.36, 0.75), (0.24, 0.74))]
    def f(b): b.oval(0.45, 0.20, 0.36, 0.10, (0.24, 0.27, 0.28), (0.08, 0.10, 0.12)); b.tree(0.80, 0.27, 1.3); b.tree(0.90, 0.24, 1.0); b.house(0.22, 0.34, 0.8)
    def g(b): [b.shape([(x - 0.07 * s, y), (x + 0.07 * s, y), (x + 0.055 * s, y + 0.10 * s), (x, y + 0.17 * s), (x - 0.055 * s, y + 0.10 * s)], (0.46, 0.31, 0.10), (0.16, 0.10, 0.04)) for x, y, s in ((0.76, 0.33, 0.6), (0.52, 0.26, 0.95), (0.23, 0.14, 1.5))]
    def h(b): b.road(0.5, 0.48, 0.42, (0.16, 0.12, 0.08)); [b.tree(x, y, s, (0.022, 0.035, 0.018)) for x, y, s in ((0.36, 0.34, 1.1), (0.62, 0.34, 1.1), (0.24, 0.24, 1.7), (0.76, 0.24, 1.7), (0.08, 0.08, 2.4), (0.93, 0.08, 2.4))]
    def i(b): b.house(0.60, 0.32, 1.35, lit=True); b.tree(0.34, 0.26, 1.5, bare=True); b.fence(0.18)
    def j(b): b.barn(0.30, 0.33, 1.0, (0.16, 0.045, 0.035), (0.55, 0.57, 0.60)); b.tree(0.62, 0.27, 1.5, bare=True); b.tree(0.80, 0.34, 0.8, bare=True); b.fence(0.18, 0.4, 1.0)
    def l(b): [b.tree(0.10 + 0.16 * n, 0.32 - 0.0 * n, 0.75, (0.07, 0.09, 0.03)) for n in range(6)]; [b.tree(0.02 + 0.24 * n, 0.14, 1.25, (0.06, 0.08, 0.025)) for n in range(5)]
    def m(b): b.shape([(0.0, 0.0), (0.42, 0.0), (0.50, 0.16), (0.56, 0.30), (0.60, 0.40), (0.55, 0.40), (0.44, 0.28), (0.28, 0.16)], (0.30, 0.33, 0.34), (0.10, 0.13, 0.15)); b.tree(0.74, 0.24, 1.6); b.tree(0.16, 0.30, 1.0)
    def n(b): b.shape([(0.44, 0.36), (0.50, 0.36), (0.49, 0.62), (0.45, 0.62)], (0.34, 0.32, 0.28), (0.18, 0.16, 0.14)); [b.shape([(0.47, 0.60), (0.47 + math.cos(t) * 0.12, 0.60 + math.sin(t) * 0.17), (0.47 + math.cos(t + 0.22) * 0.12, 0.60 + math.sin(t + 0.22) * 0.17)], (0.10, 0.08, 0.06)) for t in (0.6, 2.17, 3.74, 5.31)]; b.house(0.72, 0.33, 0.8)
    def o(b): b.oval(0.72, 0.80, 0.045, 0.07, (0.55, 0.56, 0.50)); b.well = b.box(0.40, 0.18, 0.54, 0.30, (0.16, 0.16, 0.16), (0.05, 0.05, 0.05)); b.box(0.405, 0.30, 0.417, 0.46, (0.03, 0.022, 0.016)); b.box(0.523, 0.30, 0.535, 0.46, (0.03, 0.022, 0.016)); b.shape([(0.375, 0.45), (0.565, 0.45), (0.47, 0.57)], (0.05, 0.035, 0.028)); b.tree(0.86, 0.26, 1.3, bare=True)
    return [(GOLD, FAR, MOSS, a, {}), (GREY, BLUEHILL, MOSS, d, dict(gilt=True)), (GREY, FAR, MUD, e, dict(line=0.36, clouds=0.5)), (DUSK, BLUEHILL, REED, f, {}),
            (GOLD, BLUEHILL, HAY, g, dict(gilt=True)), (GREY, PINE, MUD, h, dict(line=0.48, rough=0.10)), (NIGHT, PINE, ((0.05, 0.06, 0.05), (0.018, 0.022, 0.02)), i, {}),
            (COLD, BLUEHILL, SNOW, j, dict(gilt=True)), (GOLD, FAR, MOSS, l, {}), (COLD, FAR, MOSS, m, dict(rough=0.13, line=0.46)), (DUSK, FAR, HAY, n, dict(gilt=True, line=0.40)), (NIGHT, FAR, ((0.07, 0.08, 0.07), (0.02, 0.025, 0.02)), o, dict(clouds=0.4))]


number = lambda base, k: base if k == 0 else "%s_%02d" % (base, k + 1)
for k, (sky, hills, field, draw, more) in enumerate(twelve()):
    landscape(k, number("picture_landscape", k), sky, hills, field, draw, **more)


def portrait(k, coat, hair, style, skin=(0.42, 0.27, 0.18), ground=(0.085, 0.07, 0.05), gilt=True, age=0.0):
    """Somebody's forebear, looking straight out. style: what hair, beard, hat and collar."""
    c = Cabinet(600 + k); hw, hh = 0.25, 0.34; iw, ih = hw - 0.05, hh - 0.05
    frame(c, hw, hh, shade(STAIN, 0.8), gilt=gilt)
    canvas(c, iw + 0.002, ih + 0.002, lambda x, y: shade(ground, 0.8 + 3.2 * math.exp(-((x - 0.62) ** 2 * 5 + (y - 0.62) ** 2 * 4))), 14, 18)
    b = Brush(c, iw, ih); small = 0.86 if "child" in style else 1.0; fy = 0.63 if small == 1.0 else 0.56
    fx, fw, ft = 0.5 + c.rng.uniform(-0.015, 0.015), 0.152 * small, 0.152 * small
    dark = shade(skin, 0.35)
    if "long" in style:
        b.oval(fx, fy - 0.02, fw * 1.45, ft * 1.45, hair, shade(hair, 0.5))
    # shoulders and coat
    s = 0.40 * small
    b.shape([(fx - s, 0.0), (fx + s, 0.0), (fx + s * 0.98, 0.16 * small), (fx + s * 0.72, 0.285 * small + 0.02), (fx + 0.11, fy - ft - 0.03), (fx - 0.11, fy - ft - 0.03), (fx - s * 0.72, 0.285 * small + 0.02), (fx - s * 0.98, 0.16 * small)], shade(coat, 1.2), shade(coat, 0.5))
    b.shape([(fx - 0.062, fy - ft - 0.05), (fx + 0.062, fy - ft - 0.05), (fx + 0.058, fy - 0.08), (fx - 0.058, fy - 0.08)], shade(skin, 0.5), shade(skin, 0.4))
    linen = (0.50, 0.47, 0.40)
    if "lace" in style:
        b.oval(fx, fy - ft - 0.045, 0.125, 0.036, linen, shade(linen, 0.6), wob=0.08); b.oval(fx, fy - ft - 0.062, 0.018, 0.017, (0.30, 0.18, 0.06), (0.08, 0.04, 0.02))
    else:
        for sx in (-1, 1):
            b.shape([(fx, fy - ft - 0.13), (fx + sx * 0.085, fy - ft - 0.02), (fx + sx * 0.055, fy - ft + 0.012), (fx, fy - ft - 0.055)], linen, shade(linen, 0.7))
        b.shape([(fx - 0.018, fy - ft - 0.055), (fx + 0.018, fy - ft - 0.055), (fx + 0.028, fy - ft - 0.17), (fx, fy - ft - 0.20), (fx - 0.028, fy - ft - 0.17)], (0.03, 0.025, 0.03))
    for sx in (-1, 1):
        b.oval(fx + sx * fw * 1.0, fy - 0.01, 0.018, 0.034, shade(skin, 0.6), shade(skin, 0.4), n=10)
    # the head, lit from one side
    b.oval(fx, fy, fw, ft * 1.12, skin, shade(skin, 0.62), n=26)
    b.shape([(fx - fw * 0.99, fy + 0.02), (fx - fw * 0.9, fy - ft * 0.55), (fx - fw * 0.55, fy - ft * 0.95), (fx - fw * 0.42, fy - ft * 0.55), (fx - fw * 0.62, fy + 0.03), (fx - fw * 0.80, fy + ft * 0.62)], shade(skin, 0.55), shade(skin, 0.42))
    for sx in (-1, 1):                                       # eyes: a shadowed hollow, a dull white, a dark iris
        ex, ey = fx + sx * fw * 0.43, fy + ft * 0.13
        b.oval(ex, ey + 0.004, fw * 0.29, ft * 0.19, shade(skin, 0.45 - 0.12 * age), shade(skin, 0.55), n=14)
        b.oval(ex, ey, fw * 0.19, ft * 0.085, (0.36, 0.33, 0.28), n=12); b.oval(ex + 0.002, ey, fw * 0.085, ft * 0.085, (0.012, 0.010, 0.010), n=10)
        b.shape([(ex - fw * 0.27, ey + ft * 0.19), (ex + fw * 0.27, ey + ft * 0.19 + sx * -0.006), (ex + fw * 0.24, ey + ft * 0.25), (ex - fw * 0.24, ey + ft * 0.25)], mix(hair, dark, 0.4))
    b.shape([(fx - fw * 0.05, fy + ft * 0.14), (fx + fw * 0.04, fy + ft * 0.14), (fx + fw * 0.13, fy - ft * 0.27), (fx - fw * 0.15, fy - ft * 0.27)], shade(skin, 0.95), shade(skin, 0.60))
    b.shape([(fx - fw * 0.15, fy - ft * 0.27), (fx + fw * 0.15, fy - ft * 0.27), (fx + fw * 0.08, fy - ft * 0.33), (fx - fw * 0.09, fy - ft * 0.33)], dark)
    if "beard" in style:
        b.shape([(fx - fw * 0.98, fy - ft * 0.05), (fx - fw * 0.60, fy - ft * 0.38), (fx + fw * 0.60, fy - ft * 0.38), (fx + fw * 0.98, fy - ft * 0.05), (fx + fw * 0.80, fy - ft * 0.95), (fx + fw * 0.30, fy - ft * 1.65), (fx - fw * 0.25, fy - ft * 1.70), (fx - fw * 0.80, fy - ft * 0.95)], hair, shade(hair, 0.45))
    b.shape([(fx - fw * 0.34, fy - ft * 0.56), (fx, fy - ft * 0.62), (fx + fw * 0.34, fy - ft * 0.55), (fx, fy - ft * 0.51)], (0.17, 0.065, 0.05))
    if "moustache" in style or "beard" in style:
        for sx in (-1, 1):
            b.shape([(fx, fy - ft * 0.36), (fx + sx * fw * 0.30, fy - ft * 0.42), (fx + sx * fw * 0.56, fy - ft * 0.58), (fx + sx * fw * 0.24, fy - ft * 0.53), (fx, fy - ft * 0.49)], shade(hair, 1.15))
    if age > 0.4:
        for sx in (-1, 1):
            b.shape([(fx + sx * fw * 0.24, fy - ft * 0.28), (fx + sx * fw * 0.50, fy - ft * 0.62), (fx + sx * fw * 0.46, fy - ft * 0.64)], shade(skin, 0.45))
        for dy in (0.50, 0.62):
            b.shape([(fx - fw * 0.4, fy + ft * dy), (fx + fw * 0.4, fy + ft * dy), (fx, fy + ft * dy + 0.006)], shade(skin, 0.5))
    # the hair, or what covers it
    cap = [(fx + math.cos(t) * fw * 1.06, fy + ft * 0.14 + math.sin(t) * ft * 1.12) for t in [math.pi * q / 14 for q in range(15)]]
    if "hat" in style:
        b.shape([(fx - fw * 1.75, fy + ft * 0.62), (fx + fw * 1.75, fy + ft * 0.62), (fx + fw * 1.5, fy + ft * 0.80), (fx - fw * 1.5, fy + ft * 0.80)], (0.035, 0.028, 0.022), (0.012, 0.010, 0.008))
        b.shape([(fx - fw * 0.98, fy + ft * 0.78), (fx + fw * 0.98, fy + ft * 0.78), (fx + fw * 0.80, fy + ft * 1.70), (fx, fy + ft * 1.80), (fx - fw * 0.80, fy + ft * 1.70)], (0.05, 0.040, 0.032), (0.02, 0.016, 0.013))
    elif "bonnet" in style:
        b.shape([(fx + math.cos(t) * fw * r, fy + math.sin(t) * ft * r * 1.1) for r, q in ((1.42, range(15)), (0.98, range(14, -1, -1))) for t in [-0.5 + (math.pi + 1.0) * n / 14 for n in q]], shade(linen, 0.8), shade(linen, 0.4)) if False else None
        ring = [-0.5 + (math.pi + 1.0) * n / 12 for n in range(13)]
        for u, v in zip(ring, ring[1:]):
            b.shape([(fx + math.cos(u) * fw * 0.96, fy + math.sin(u) * ft * 1.06), (fx + math.cos(u) * fw * 1.42, fy + math.sin(u) * ft * 1.50), (fx + math.cos(v) * fw * 1.42, fy + math.sin(v) * ft * 1.50), (fx + math.cos(v) * fw * 0.96, fy + math.sin(v) * ft * 1.06)], shade(linen, 0.62 + 0.25 * math.sin(u * 7) ** 2))
    else:
        low = 0.46 if "bald" not in style else 0.86
        brow = [(fx - fw * 0.98, fy + ft * 0.14), (fx - fw * 0.72, fy + ft * (low + 0.02)), (fx - fw * 0.05, fy + ft * (low + 0.16)), (fx + fw * 0.72, fy + ft * low), (fx + fw * 0.98, fy + ft * 0.14)]
        for n in range(14):                                  # strips from the brow to the crown, so it is never a hollow shape
            q = lambda t: tuple(brow[min(3, int(t * 4))][i] + (brow[min(3, int(t * 4)) + 1][i] - brow[min(3, int(t * 4))][i]) * (t * 4 - min(3, int(t * 4))) for i in (0, 1))
            t0, t1 = 1 - n / 14, 1 - (n + 1) / 14
            b.shape([q(t0), cap[n], cap[n + 1], q(t1)], shade(hair, 0.8 + 0.35 * (n % 3) / 2))
        if "bun" in style:
            b.oval(fx, fy + ft * 1.36, fw * 0.42, ft * 0.32, hair, shade(hair, 0.5))
    name = number("picture_portrait", k); made[name] = finish(c, name, MAT, keep_blend=False, mesh_name=name + "_NoShadow")


INK, SOOT, GREYHAIR, CHESTNUT, FAIR = (0.045, 0.045, 0.055), (0.020, 0.016, 0.014), (0.30, 0.29, 0.27), (0.075, 0.035, 0.018), (0.24, 0.15, 0.06)
for k, args in enumerate(((INK, SOOT, ("moustache",)), ((0.10, 0.03, 0.035), CHESTNUT, ("bun", "lace")), (SOOT, GREYHAIR, ("beard", "bald")), ((0.05, 0.07, 0.06), FAIR, ("child", "long", "lace")),
                          ((0.07, 0.055, 0.04), CHESTNUT, ("beard", "hat")), ((0.035, 0.035, 0.045), GREYHAIR, ("bonnet", "lace")), ((0.06, 0.06, 0.08), CHESTNUT, ("child",)), ((0.03, 0.028, 0.03), SOOT, ("long", "lace")))):
    portrait(k, *args, gilt=k % 3 != 2, age=(0, 0, 1, 0, 0.3, 1, 0, 0.2)[k], skin=mix((0.42, 0.27, 0.18), (0.36, 0.29, 0.22), (0, 0.2, 0.7, 0.3, 0, 0.9, 0.2, 1.0)[k]))

LEATHER = tuple(shade(q, 2.0) for q in ((0.10, 0.030, 0.022), (0.035, 0.050, 0.030), (0.028, 0.036, 0.065), (0.14, 0.075, 0.032), (0.055, 0.030, 0.020), (0.26, 0.20, 0.12), (0.05, 0.045, 0.045), (0.09, 0.035, 0.055)))
for k in range(10):
    c = Cabinet(700 + k); x = -0.275; end = 0.275 if k % 3 else 0.17
    def book(x0, w, h, d, col, lean=0.0, flat_at=None):
        """One book, its spine toward the room; lean: how far it tips to the left; flat_at: lying down, at that height."""
        z1 = 0.095; cosl, sinl = math.cos(lean), math.sin(lean)
        def put(u, v, z):
            if flat_at is not None:
                return (x0 + v, flat_at + u, z)
            return (x0 + u * cosl + v * -sinl if lean else x0 + u, u * sinl + v * cosl if lean else v, z)
        way = lambda a, b, z: tuple(p - q for p, q in zip(put(a, b, z), put(0, 0, 0)))
        def side(pts, want, band, tint):
            shift = (c.rng.random(), c.rng.random() * 0.5); u = max(range(3), key=lambda i: max(p[i] for p in pts) - min(p[i] for p in pts)); r = [i for i in range(3) if i != u]
            s = max(r, key=lambda i: max(p[i] for p in pts) - min(p[i] for p in pts)); lo = min(p[s] for p in pts)
            c.face(pts, want, [c.place_uv(band, p[u], p[s] - lo, max(p[s] for p in pts) - lo, shift) for p in pts], tint)
        z0 = z1 - d
        side([put(0, 0, z1), put(w, 0, z1), put(w, h, z1), put(0, h, z1)], (0, 0, 1), CLOTH, col)
        side([put(0, 0, z0), put(0, 0, z1), put(0, h, z1), put(0, h, z0)], way(-1, 0, 0), CLOTH, shade(col, 0.8))
        side([put(w, 0, z0), put(w, 0, z1), put(w, h, z1), put(w, h, z0)], way(1, 0, 0), CLOTH, shade(col, 0.8))
        if lean or flat_at is not None:
            side([put(0, 0, z0), put(w, 0, z0), put(w, 0, z1), put(0, 0, z1)], way(0, -1, 0), CLOTH, shade(col, 0.8))
        side([put(0, h, z0), put(w, h, z0), put(w, h, z1), put(0, h, z1)], way(0, 1, 0), CLOTH, shade(col, 0.9))
        side([put(0.004, h + 0.0006, z0), put(w - 0.004, h + 0.0006, z0), put(w - 0.004, h + 0.0006, z1 - 0.007), put(0.004, h + 0.0006, z1 - 0.007)], way(0, 1, 0), PAPER, (0.50, 0.44, 0.32))
        gold = (0.80, 0.58, 0.22)
        for v, t in ((0.12, 0.006), (0.80, 0.006), (0.86, 0.004)):
            side([put(0, h * v, z1 + 0.0008), put(w, h * v, z1 + 0.0008), put(w, h * v + t, z1 + 0.0008), put(0, h * v + t, z1 + 0.0008)], (0, 0, 1), PAPER, gold)
        if w > 0.036:
            side([put(w * 0.12, h * 0.58, z1 + 0.0008), put(w * 0.88, h * 0.58, z1 + 0.0008), put(w * 0.88, h * 0.72, z1 + 0.0008), put(w * 0.12, h * 0.72, z1 + 0.0008)], (0, 0, 1), PAPER, shade((0.30, 0.10, 0.06) if sum(col) < 0.32 else (0.05, 0.035, 0.03), 1.0))
    run = 0; col = LEATHER[k % 8]; tall = 0.26
    if k % 3 == 1:                                            # a few lying flat at the left, one across them
        at = 0.0; wide = 0.26
        for q in range(int(c.rng.integers(3, 5))):
            t = c.rng.uniform(0.028, 0.045); book(x + c.rng.uniform(0, 0.012), t, wide * c.rng.uniform(0.85, 0.98), c.rng.uniform(0.17, 0.19), c.tone(LEATHER[int(c.rng.integers(8))], 0.2), flat_at=at); at += t
        x += wide + 0.015
    while x < end - 0.03:
        if run <= 0:                                         # sets of the same binding, and odd ones between
            run = int(c.rng.integers(1, 5)); col = LEATHER[int(c.rng.integers(8))]; tall = c.rng.uniform(0.21, 0.32); thick = c.rng.uniform(0.026, 0.056)
        w = thick * c.rng.uniform(0.92, 1.08); last = x + w * 2 + 0.05 > end - 0.03
        lean = -0.20 if last and k % 3 != 1 else 0.0
        if lean:
            book(x + 0.002 + tall * 0.9 * math.sin(0.17), w, tall * 0.9, 0.18, c.tone(col, 0.2), lean=0.17); break
        book(x, w, tall * c.rng.uniform(0.985, 1.015), c.rng.uniform(0.165, 0.19), c.tone(col, 0.14)); x += w + 0.0015; run -= 1
    name = number("book_row", k); made[name] = finish(c, name, MAT, keep_blend=False)

for k in range(12):
    made[number("picture_landscape", k)].location = P((k % 6) * 1.05 - 2.6, 2.0 if k < 6 else 1.25, 0)
for k in range(8):
    made[number("picture_portrait", k)].location = P((k % 8) * 0.62 + 6.0, 1.6, 0)
for k in range(10):
    made[number("book_row", k)].location = P((k % 5) * 0.66 + 14, 1.5 if k < 5 else 1.05, 0)
save_blend("clutter")
