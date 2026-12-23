"""The pantry shelves: dark walnut boards with a plank back, stocked with a farmhouse's stores. Thirteen of them, one per
shelf in the house, so no two hold the same things: 1 to 6 for the pantry, 7 to 13 for the root cellar (see SHELF). Fits the placeholder
(scenes/props/furniture/kitchen/pantry_shelf.tscn): 1.85 wide, 2.2 tall, 0.42 deep, shelves at the same heights.
Run: blender --background --factory-startup --python build_pantry_shelf.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
STAIN = (0.34, 0.215, 0.14)
shade = lambda col, k: tuple(v * k for v in col)
tone = lambda col=STAIN, k=0.08: shade(col, c.rng.uniform(1 - k, 1 + k))
SHELVES = (0.15, 0.68, 1.18, 1.66, 2.12)
F, B = 0.21, -0.21

def case():
    # the case: side boards standing on two feet, shelves with a lip in front, planks behind
    for sx in (-1, 1):
        x0, x1 = sx * 0.875, sx * 0.925; t = tone()
        c.slab((x0, 0.11, B), (x1, 2.2, F), WOOD, t, grain=1)
        for z0, z1 in ((B, B + 0.10), (F - 0.10, F)):
            c.slab((x0, 0.0, z0), (x1, 0.11, z1), WOOD, shade(t, 0.75), grain=1, skip=("y+",))
    for y in SHELVES:
        t = tone()
        c.slab((-0.875, y - 0.02, B + 0.014), (0.875, y + 0.02, F - 0.012), WOOD, t, grain=0, skip=("x-", "x+", "z-"))
        c.slab((-0.875, y - 0.028, F - 0.012), (0.875, y + 0.022, F), WOOD, shade(t, 1.12), grain=0, skip=("x-", "x+"))
    c.slab((-0.875, 0.04, F - 0.05), (0.875, 0.122, F - 0.03), WOOD, shade(tone(), 0.8), grain=0, skip=("x-", "x+", "y+"))
    n = 9; w = 1.75 / n
    for i in range(n):
        x = -0.875 + i * w; dark = shade(tone(k=0.16), 0.62)
        c.slab((x, 0.13, B), (x + w, 2.14, B + 0.010 + 0.005 * (i % 2)), WOOD, dark, grain=1, skip=("y-", "y+"))


LINEN, KRAFT, CREAM = (0.72, 0.64, 0.50), (0.60, 0.44, 0.28), (0.92, 0.88, 0.76)
top = lambda i: SHELVES[i] + 0.02


def jar(x, y, z, food, cloth=None, r=0.062, h=0.20):
    """A preserving jar: the food shows dark through the glass; a tin lid, or a cloth tied over it."""
    glass = shade(food, 1.0)
    c.lathe((x, y, z), [(r * 0.88, 0), (r, 0.012), (r, h * 0.70), (r * 0.74, h * 0.84), (r * 0.74, h * 0.88)],
            GLAZE, [shade(glass, 0.55), glass, glass, shade(glass, 1.7), shade(glass, 1.7)], cap=False)
    if cloth:
        c.lathe((x, y, z), [(r * 1.12, h * 0.76), (r * 0.80, h * 0.90), (r * 0.82, h * 0.97), (r * 0.6, h)], CLOTH, [shade(cloth, 0.7), shade(cloth, 0.6), cloth, cloth])
    else:
        c.lathe((x, y, z), [(r * 0.80, h * 0.86), (r * 0.80, h * 0.99), (r * 0.72, h)], TIN, (0.75, 0.66, 0.48))
    # a paper label on the front
    lw, y0, y1 = r * 0.62, y + h * 0.22, y + h * 0.52
    c.quad([(x - lw, y0, z + r * 0.86), (x, y0, z + r * 1.03), (x, y1, z + r * 1.03), (x - lw, y1, z + r * 0.86)], (-0.3, 0, 1), PAPER, CREAM, 0)
    c.quad([(x, y0, z + r * 1.03), (x + lw, y0, z + r * 0.86), (x + lw, y1, z + r * 0.86), (x, y1, z + r * 1.03)], (0.3, 0, 1), PAPER, CREAM, 0)


def canister(x, y, z, r, h, col, band=GLAZE):
    """An enamel tin with a lid and a knob."""
    c.lathe((x, y, z), [(r, 0), (r, h * 0.80)], band, [shade(col, 0.7), col], cap=False)
    c.lathe((x, y, z), [(r * 1.05, h * 0.78), (r * 1.05, h * 0.88), (r * 0.5, h * 0.94), (r * 0.16, h * 0.94), (r * 0.22, h)], band, shade(col, 0.88))



BEET, HONEY, BEANS, PEACH, PLUM, CORN = (0.30, 0.055, 0.045), (0.62, 0.34, 0.08), (0.20, 0.23, 0.09), (0.66, 0.30, 0.10), (0.10, 0.035, 0.08), (0.66, 0.50, 0.14)
RED, BLUE = (0.50, 0.12, 0.10), (0.16, 0.22, 0.34)
ENAMEL, GREEN = (0.80, 0.78, 0.68), (0.24, 0.32, 0.26)
CLAY, BROWN, RAW = (0.70, 0.62, 0.48), (0.26, 0.13, 0.07), (0.50, 0.42, 0.33)
POTATO, ONION, APPLE, CARROT, TURNIP = (0.50, 0.35, 0.20), (0.62, 0.34, 0.14), (0.46, 0.09, 0.06), (0.66, 0.27, 0.07), (0.62, 0.46, 0.50)
U = lambda a, b: c.rng.uniform(a, b)

# Each thing gives the room it needs along the shelf and what puts it there, its middle at x on the board y.


def jars(*foods, cloth=None):
    """A row of preserving jars; cloth: the colour tied over every other one."""
    def put(x, y):
        for k, food in enumerate(foods):
            jar(x + (k - (len(foods) - 1) / 2) * 0.158 + U(-0.008, 0.008), y, U(-0.04, 0.05), food, cloth if cloth and k % 2 == 0 else None, h=0.20 * U(0.95, 1.05))
    return 0.158 * len(foods), put


def sack(big=1.0, col=LINEN):
    def put(x, y):
        k = big * U(0.96, 1.04)
        c.lathe((x, y, 0.0), [(0.215 * k, 0), (0.24 * k, 0.05), (0.235 * k, 0.17), (0.19 * k, 0.26 * k), (0.07, 0.305 * k), (0.055, 0.32 * k), (0.10, 0.375 * k), (0.06, 0.38 * k)],
                CLOTH, [shade(col, q) for q in (0.55, 0.85, 1.0, 1.0, 0.62, 0.5, 0.95, 0.7)], seg=12, squash=(1.0, 0.68), power=U(0.70, 0.85))
        c.lathe((x, y, 0.0), [(0.066, 0.303 * k), (0.070, 0.312 * k), (0.062, 0.322 * k)], RUSH, (0.7, 0.55, 0.35), seg=8, cap=False)
    return 0.50 * big, put


def pot():
    def put(x, y):
        g = lambda k: (k, k, k)
        c.lathe((x, y, 0.0), [(0.125, 0.0), (0.165, 0.04), (0.172, 0.12), (0.155, 0.185), (0.168, 0.192)], IRON, [g(0.8), g(1.2), g(1.4), g(1.2), g(1.6)], seg=14, cap=False)
        c.lathe((x, y, 0.0), [(0.168, 0.192), (0.150, 0.208), (0.05, 0.226), (0.018, 0.228), (0.026, 0.245)], IRON, g(1.3), seg=14)
        for sx in (-1, 1):
            c.slab((x + sx * 0.160, y + 0.140, -0.035), (x + sx * 0.200, y + 0.155, 0.035), IRON, g(1.3))
    return 0.42, put


def lumps(x, y, col, spots, size, squash=(1.0, 1.0)):
    for dx, dy, dz in spots:
        r = U(*size)
        c.lathe((x + dx, y + dy, dz), [(r * 0.55, 0), (r, r * 0.55), (r * 0.98, r * 1.1), (r * 0.5, r * 1.6), (r * 0.05, r * 1.7)], PAPER, tone(col, 0.15), seg=7, cap=False, squash=squash)


def basket(full=None, big=1.0, cloth=LINEN):
    """A rush basket: a cloth over it, or full of something round."""
    def put(x, y):
        weave = shade((0.62, 0.48, 0.32), U(0.8, 1.15)); q, sq = big, (1.0, 0.80)
        c.lathe((x, y, 0.0), [(0.155 * q, 0), (0.185 * q, 0.06), (0.20 * q, 0.19 * q), (0.208 * q, 0.20 * q), (0.195 * q, 0.205 * q)], RUSH, [shade(weave, k) for k in (0.55, 0.85, 1.0, 1.1, 0.8)], seg=16, squash=sq, power=0.85, cap=False)
        if full:
            c.lathe((x, y, 0.0), [(0.196 * q, 0.16 * q), (0.01, 0.165 * q)], RUSH, shade(weave, 0.3), seg=16, squash=sq, power=0.85)
            lumps(x, y + 0.15 * q, full, [(math.cos(t) * r * q, 0.012 * (k % 2) + (0.045 if r < 0.08 else 0.0), math.sin(t) * r * 0.75 * q) for k, (t, r) in enumerate([(i * 0.785, 0.135) for i in range(8)] + [(0.4 + i * 1.57, 0.055) for i in range(4)])], (0.040, 0.050))
        else:
            c.lathe((x, y, 0.0), [(0.196 * q, 0.195 * q), (0.17 * q, 0.235 * q), (0.09 * q, 0.262 * q), (0.02, 0.258 * q)], CLOTH, [shade(cloth, k) for k in (0.65, 0.95, 1.05, 1.0)], seg=16, squash=sq, power=0.85)
    return 0.44 * big, put


def canisters(n, col=ENAMEL):
    def put(x, y):
        at = x - n * 0.148 / 2 + 0.074
        for k in range(n):
            canister(at + k * 0.148, y, U(-0.02, 0.03), 0.072 - 0.007 * k, 0.215 - 0.025 * k, tone(col, 0.04))
    return 0.15 * n, put


def bags(*cols):
    """Paper bags folded over at the top."""
    def put(x, y):
        for k, col in enumerate(cols):
            px = x + (k - (len(cols) - 1) / 2) * 0.26; z, tall, turn = U(-0.03, 0.03), U(0.25, 0.32), U(-0.014, 0.014)
            t = tone(col, 0.06); wide, deep = 0.112, 0.05
            c.bar((px, y, z), (px + turn, y + tall * 0.86, z), (wide * 2, deep * 2), (wide * 1.96, deep * 1.5), PAPER, t, feet=0.25)
            c.bar((px + turn, y + tall * 0.86, z + 0.01), (px + turn, y + tall, z + 0.022), (wide * 1.96, 0.030), (wide * 1.94, 0.018), PAPER, shade(t, 0.86))
            c.slab((px - 0.062, y + tall * 0.30, z + 0.046), (px + 0.062, y + tall * 0.62, z + 0.0505), PAPER, CREAM if sum(col) < 1.5 else GREEN, grain=0, skip=("z-",))
    return 0.26 * len(cols), put


def bowls(n=1, col=GREEN):
    """Mixing bowls, one in another."""
    def put(x, y):
        for k in range(n):
            q = 1.12 - 0.12 * k; t = col if k % 2 == 0 else ENAMEL
            c.lathe((x, y + 0.045 * k, 0.0), [(0.095 * q, 0), (0.12 * q, 0.03), (0.127 * q, 0.12), (0.132 * q, 0.125), (0.115 * q, 0.12), (0.10 * q, 0.05), (0.01, 0.045)], GLAZE, [shade(t, v) for v in (0.7, 1.0, 1.2, 1.4, 0.8, 0.5, 0.5)], seg=20, cap=False)
    return 0.31, put


def plates(n=6, col=ENAMEL):
    def put(x, y):
        for k in range(n):
            c.lathe((x + U(-0.004, 0.004), y + 0.014 * k, 0.0), [(0.07, 0), (0.125, 0.014), (0.128, 0.018), (0.08, 0.008), (0.01, 0.008)] if k == n - 1 else [(0.07, 0), (0.125, 0.014), (0.128, 0.018)], GLAZE, tone(col, 0.05), seg=18, cap=False)
    return 0.28, put


def crock(big=1.0, glaze=BROWN, lid=True):
    def put(x, y):
        q = big
        c.lathe((x, y, 0.0), [(0.118 * q, 0), (0.13 * q, 0.02), (0.132 * q, 0.15 * q), (0.132 * q, 0.155 * q), (0.122 * q, 0.205 * q), (0.128 * q, 0.225 * q)] + ([] if lid else [(0.112 * q, 0.222 * q), (0.105 * q, 0.10 * q), (0.01, 0.09 * q)]),
                GLAZE, [shade(CLAY, 0.6), CLAY, CLAY, glaze, glaze, shade(glaze, 1.5)] + ([] if lid else [glaze, shade(glaze, 0.3), shade(glaze, 0.3)]), seg=16, cap=False)
        if lid:
            c.lathe((x, y, 0.0), [(0.128 * q, 0.225 * q), (0.115 * q, 0.237 * q), (0.03, 0.242 * q), (0.026, 0.262 * q)], GLAZE, glaze, seg=16)
    return 0.29 * big, put


def jug(col=CLAY, top_col=BROWN):
    """A stoneware jug with a corked neck and a small handle."""
    def put(x, y):
        c.lathe((x, y, 0.0), [(0.095, 0), (0.105, 0.015), (0.107, 0.16), (0.105, 0.165), (0.075, 0.225), (0.030, 0.255), (0.027, 0.285), (0.034, 0.292)], GLAZE, [shade(col, 0.6), col, col, top_col, top_col, top_col, top_col, shade(top_col, 1.4)], seg=16)
        c.lathe((x, y + 0.29, 0.0), [(0.019, 0), (0.021, 0.022)], PAPER, (0.50, 0.36, 0.22), seg=8)
        s = 1 if U(0, 1) > 0.5 else -1
        for a, b in (((0.030, 0.272), (0.072, 0.268)), ((0.072, 0.268), (0.084, 0.215))):
            c.bar((x + s * a[0], y + a[1], 0.0), (x + s * b[0], y + b[1], 0.0), (0.014, 0.018), (0.014, 0.018), GLAZE, top_col)
    return 0.235, put


def bottles(*cols):
    """Corked bottles."""
    def put(x, y):
        for k, col in enumerate(cols):
            px, z, h = x + (k - (len(cols) - 1) / 2) * 0.105, U(-0.05, 0.05), U(0.94, 1.06)
            c.lathe((px, y, z), [(0.036, 0), (0.040, 0.01), (0.040, 0.17 * h), (0.015, 0.225 * h), (0.013, 0.285 * h), (0.017, 0.29 * h)], GLAZE, [shade(col, 0.6), col, col, shade(col, 1.6), shade(col, 1.6), col], seg=10)
            c.lathe((px, y + 0.29 * h, z), [(0.010, 0), (0.012, 0.018)], PAPER, (0.50, 0.36, 0.22), seg=6)
    return 0.105 * len(cols), put


def tins(n, col=(0.9, 0.86, 0.76), stacked=0):
    """Tins with paper round them; stacked: how many more stand on top."""
    def put(x, y):
        spots = [(x + (k - (n - 1) / 2) * 0.122, y) for k in range(n)] + [(x + (k - (stacked - 1) / 2) * 0.122, y + 0.142) for k in range(stacked)]
        for px, py in spots:
            z = U(-0.02, 0.03)
            c.lathe((px, py, z), [(0.052, 0), (0.054, 0.004), (0.054, 0.137), (0.050, 0.141)], TIN, (0.9, 0.88, 0.84), seg=12)
            c.lathe((px, py, z), [(0.0555, 0.018), (0.0555, 0.122)], PAPER, tone(col, 0.18), seg=12, cap=False)
    return 0.125 * n, put


def milk_can():
    def put(x, y):
        c.lathe((x, y, 0.0), [(0.115, 0), (0.12, 0.01), (0.12, 0.21), (0.068, 0.285), (0.068, 0.335), (0.088, 0.345), (0.088, 0.365), (0.03, 0.375)], TIN, [(k, k, k) for k in (0.6, 1.0, 1.05, 1.0, 0.8, 1.1, 1.1, 1.0)], seg=16)
    return 0.27, put


def linens(*cols):
    """A pile of folded cloths."""
    def put(x, y):
        at = y
        for col in cols:
            h, w, d = U(0.030, 0.045), U(0.150, 0.170), U(0.115, 0.135)
            c.slab((x - w, at, -d), (x + w, at + h * 0.46, d), CLOTH, tone(col, 0.05), grain=0); c.slab((x - w * 0.985, at + h * 0.5, -d), (x + w * 0.985, at + h, d * 0.98), CLOTH, tone(col, 0.05), grain=0)
            at += h
    return 0.36, put


def crate(full=None, wide=0.68, bottled=None):
    """A slatted crate with roots or fruit in it, or bottles standing in it, or nothing."""
    def put(x, y):
        hw, hd = wide / 2, 0.155; raw = shade(RAW, U(0.8, 1.15))
        for sx in (-1, 1):
            for z in (-hd + 0.012, hd - 0.012):
                c.slab((x + sx * hw, y, z - 0.012), (x + sx * (hw - 0.024), y + 0.195, z + 0.012), WOOD, tone(raw), grain=1, skip=("y-",))
        for k in range(3):
            y0 = y + 0.008 + k * 0.064
            for z0, z1 in ((hd, hd + 0.010), (-hd - 0.010, -hd)):
                c.slab((x - hw, y0, z0), (x + hw, y0 + 0.050, z1), WOOD, tone(raw, 0.14), grain=0)
            for sx in (-1, 1):
                c.slab((x + sx * hw, y0, -hd), (x + sx * (hw + 0.010), y0 + 0.050, hd), WOOD, tone(raw, 0.14), grain=2)
        c.slab((x - hw, y + 0.004, -hd), (x + hw, y + 0.012, hd), WOOD, shade(raw, 0.5), grain=0, skip=("y-", "x-", "x+", "z-", "z+"))
        if full:
            n = int((wide - 0.12) / 0.054)
            lumps(x, y, full, [((k - (n - 1) / 2) * 0.054, 0.07 + 0.022 * (k % 2), (-0.075, 0.07, 0.0)[k % 3]) for k in range(n)], (0.038, 0.050), (1.35, 1.0))
        if bottled:
            for k in range(int((wide - 0.08) / 0.10)):
                bottles(bottled)[1](x - hw + 0.09 + k * 0.10, y + 0.012)
    return wide + 0.03, put


def loose(col, n=7):
    """Roots lying on the shelf in a low heap."""
    def put(x, y):
        lumps(x, y, col, [((k - (n - 1) / 2) * 0.068, 0.0, U(-0.09, 0.09)) for k in range(n)] + [((k - (n - 3) / 2) * 0.075, 0.055, U(-0.03, 0.03)) for k in range(n - 2)], (0.038, 0.050), (1.3, 1.0))
    return 0.068 * n + 0.08, put


gap = lambda w: (w, lambda x, y: None)
# The stores, shelf by shelf from the bottom up, left to right.
SHELF = [
    # the pantry
    lambda: ([sack(), gap(0.25), pot()], [jars(BEET, HONEY, BEET, BEANS, cloth=RED), gap(0.04), jars(HONEY, BEANS), basket()], [canisters(4), bags(KRAFT, shade(CREAM, 0.72)), bowls()], [gap(0.05), crock(), gap(0.2), crate(POTATO)]),
    lambda: ([milk_can(), sack(0.85), crate(APPLE, 0.60)], [tins(4, stacked=3), gap(0.1), bags(KRAFT, KRAFT), jars(PEACH, PEACH)], [plates(8), bowls(3, BLUE), gap(0.12), crock(0.9, GREEN)], [basket(cloth=RED), gap(0.1), linens(CREAM, LINEN, BLUE, CREAM), bottles(GREEN, BEANS)]),
    lambda: ([crate(ONION, 0.62), gap(0.1), crock(1.35), crock(1.05, BLUE)], [canisters(3, GREEN), gap(0.06), jars(CORN, CORN, BEANS), bowls(1, ENAMEL)], [linens(RED, CREAM, CREAM, LINEN, BLUE), gap(0.1), tins(3), gap(0.1), jug()], [bags(shade(CREAM, 0.72), KRAFT, KRAFT), gap(0.2), pot()]),
    lambda: ([pot(), gap(0.1), sack(), sack(0.8, KRAFT)], [bottles(GREEN, BROWN, GREEN, GREEN), gap(0.15), plates(5, BLUE), bowls(2)], [jars(PLUM, PLUM, PEACH, HONEY, PLUM, cloth=BLUE), gap(0.12), canisters(3)], [crate(None, 0.55), basket(APPLE)]),
    lambda: ([basket(POTATO), gap(0.1), milk_can(), gap(0.05), crock(1.2, GREEN)], [bags(KRAFT, shade(CREAM, 0.72), KRAFT), gap(0.1), canisters(4, BLUE)], [jug(BROWN), jug(), gap(0.15), basket(cloth=BLUE), tins(2, stacked=1)], [bowls(2, BLUE), gap(0.1), jars(BEANS, CORN, BEET, HONEY, cloth=LINEN)]),
    lambda: ([sack(0.9), crate(None, 0.45, bottled=GREEN), pot()], [linens(CREAM, CREAM, LINEN), gap(0.1), jars(BEET, BEET, PEACH, cloth=RED), gap(0.06), crock(0.9)], [tins(5, stacked=4), gap(0.15), bags(shade(CREAM, 0.72), shade(CREAM, 0.72))], [plates(6), gap(0.2), canisters(2), basket()]),
    # the root cellar: roots, preserves and jugs, with gaps where things have been used up
    lambda: ([crate(POTATO), crate(CARROT)], [jars(BEET, BEET, BEET, BEET, PLUM, PLUM), gap(0.3), jars(BEET)], [jug(), jug(), gap(0.4), crock(1.1)], [crate(None, 0.55), gap(0.5)]),
    lambda: ([sack(1.0, KRAFT), sack(0.9, KRAFT), gap(0.3)], [loose(TURNIP, 8), gap(0.2), crock(1.1, GREEN, lid=False)], [jars(PEACH, PEACH, PEACH), gap(0.25), jars(CORN, CORN, BEANS, BEANS)], [gap(0.2), basket(ONION), gap(0.35), jug(BROWN)]),
    lambda: ([crock(1.45), crock(1.45), gap(0.1), crock(1.2, GREEN)], [crate(APPLE, 0.7), gap(0.3), bottles(GREEN, GREEN, BROWN)], [gap(0.3), jars(BEANS, BEANS, BEANS, BEANS), gap(0.3), pot()], [jug(), gap(0.5), basket(None, 0.9, KRAFT)]),
    lambda: ([crate(None, 0.60, bottled=BROWN), gap(0.2), milk_can(), milk_can()], [jars(HONEY, HONEY, HONEY, PEACH, PEACH), gap(0.4), jug()], [loose(ONION, 7), gap(0.2), loose(POTATO, 7)], [crock(), gap(0.3), crate(None, 0.5), gap(0.1)]),
    lambda: ([crate(TURNIP), gap(0.1), sack(0.95)], [gap(0.4), jug(BROWN), jug(BROWN), jug()], [jars(PLUM, BEET), gap(0.4), jars(PLUM, PLUM, BEET, BEET)], [basket(CARROT), gap(0.2), crate(None, 0.5, bottled=GREEN)]),
    lambda: ([sack(1.0), gap(0.3), basket(TURNIP, 1.05)], [crock(1.1, BLUE), gap(0.15), jars(CORN, CORN, CORN, CORN, cloth=LINEN), gap(0.2)], [bottles(BROWN, BROWN, GREEN, BROWN, GREEN, GREEN), gap(0.5), crock(0.9, lid=False)], [gap(0.6), crate(APPLE, 0.6)]),
    lambda: ([crate(CARROT, 0.6), gap(0.2), pot(), jug()], [basket(ONION, 0.95), gap(0.15), basket(POTATO, 0.95), gap(0.1)], [crock(1.0, GREEN), crock(1.0), gap(0.2), jars(BEANS, PEACH, BEET)], [jars(HONEY), gap(0.7), linens(KRAFT, LINEN, KRAFT)]),
]


def stock(shelves):
    """Sets out each shelf's row from side to side, sharing out what room is left."""
    for i, row in enumerate(shelves):
        room = 1.70 - sum(w for w, _ in row)
        assert room > -0.02, ("too full", i, room)
        at = -0.85; space = room / (len(row) + 1)
        for w, put in row:
            at += space; put(at + w / 2, top(i)); at += w


parts = []
for k, shelves in enumerate(SHELF):
    c = Piece(202 + k)
    case(); stock(shelves())
    o = finish(c, "pantry_shelf" if k == 0 else "pantry_shelf_%02d" % (k + 1), MAT, keep_blend=False)
    parts.append(o)
for k, o in enumerate(parts):                              # side by side for the pictures, pantry in front, cellar behind
    o.location = P((k % 7 if k < 6 else k - 6) * 1.95, 0, 0 if k < 6 else -30)
save_blend("pantry_shelf")
