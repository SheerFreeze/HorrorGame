"""The pantry shelf: dark walnut boards with a plank back, stocked with a farmhouse's stores. Fits the placeholder
(scenes/props/furniture/kitchen/pantry_shelf.tscn): 1.85 wide, 2.2 tall, 0.42 deep, shelves at the same heights.
Run: blender --background --factory-startup --python build_pantry_shelf.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
c = Piece(202)
STAIN = (0.34, 0.215, 0.14)
shade = lambda col, k: tuple(v * k for v in col)
tone = lambda col=STAIN, k=0.08: shade(col, c.rng.uniform(1 - k, 1 + k))
SHELVES = (0.15, 0.68, 1.18, 1.66, 2.12)
F, B = 0.21, -0.21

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


# bottom shelf: a flour sack slumped on itself, tied at the neck, and an iron stew pot
y = top(0)
c.lathe((-0.50, y, 0.0), [(0.215, 0), (0.24, 0.05), (0.235, 0.17), (0.19, 0.26), (0.07, 0.305), (0.055, 0.32), (0.10, 0.375), (0.06, 0.38)],
        CLOTH, [shade(LINEN, k) for k in (0.55, 0.85, 1.0, 1.0, 0.62, 0.5, 0.95, 0.7)], seg=12, squash=(1.0, 0.68), power=0.75)
c.lathe((-0.50, y, 0.0), [(0.066, 0.303), (0.070, 0.312), (0.062, 0.322)], RUSH, (0.7, 0.55, 0.35), seg=8, cap=False)
c.lathe((0.35, y, 0.0), [(0.125, 0.0), (0.165, 0.04), (0.172, 0.12), (0.155, 0.185), (0.168, 0.192)], IRON, [(0.8,) * 3, (1.2,) * 3, (1.4,) * 3, (1.2,) * 3, (1.6,) * 3], seg=14, cap=False)
c.lathe((0.35, y, 0.0), [(0.168, 0.192), (0.150, 0.208), (0.05, 0.226), (0.018, 0.228), (0.026, 0.245)], IRON, (1.3, 1.3, 1.3), seg=14)
for sx in (-1, 1):
    c.slab((0.35 + sx * 0.160, y + 0.140, -0.035), (0.35 + sx * 0.200, y + 0.155, 0.035), IRON, (1.3, 1.3, 1.3))

# second shelf: preserves, and a rush basket with a cloth over it
y = top(1); BEET, HONEY, BEANS = (0.30, 0.055, 0.045), (0.62, 0.34, 0.08), (0.20, 0.23, 0.09)
GINGHAM = (0.50, 0.12, 0.10)
for x, z, food, cloth in ((-0.76, 0.03, BEET, GINGHAM), (-0.60, -0.02, HONEY, None), (-0.44, 0.04, BEET, GINGHAM), (-0.27, 0.00, BEANS, None),
                          (0.03, 0.02, HONEY, LINEN), (0.20, -0.02, BEANS, None)):
    jar(x, y, z, food, cloth, h=0.20 * c.rng.uniform(0.96, 1.04))
basket = (0.62, 0.48, 0.32)
c.lathe((0.60, y, 0.0), [(0.155, 0), (0.185, 0.06), (0.20, 0.19), (0.208, 0.20), (0.195, 0.205)], RUSH, [shade(basket, k) for k in (0.55, 0.85, 1.0, 1.1, 0.8)], seg=14, squash=(1.0, 0.80), power=0.85, cap=False)
c.lathe((0.60, y, 0.0), [(0.196, 0.195), (0.17, 0.235), (0.09, 0.262), (0.02, 0.258)], CLOTH, [shade(LINEN, k) for k in (0.65, 0.95, 1.05, 1.0)], seg=14, squash=(1.0, 0.80), power=0.85)

# third shelf: a row of enamel canisters from large to small, two paper bags folded over at the top
y = top(2); ENAMEL = (0.80, 0.78, 0.68); GREEN = (0.24, 0.32, 0.26)
for x, r, h in ((-0.73, 0.072, 0.215), (-0.565, 0.064, 0.19), (-0.415, 0.057, 0.165), (-0.28, 0.050, 0.14)):
    canister(x, y, 0.01, r, h, tone(ENAMEL, 0.04))
for x, z, tall, col, turn in ((0.10, 0.01, 0.30, KRAFT, 0.012), (0.38, -0.02, 0.27, shade(CREAM, 0.72), -0.010)):
    t = tone(col, 0.05); wide, deep = 0.115, 0.05
    c.bar((x, y, z), (x + turn, y + tall * 0.86, z), (wide * 2, deep * 2), (wide * 1.96, deep * 1.5), PAPER, t, feet=0.25)
    c.bar((x + turn, y + tall * 0.86, z + 0.01), (x + turn, y + tall, z + 0.022), (wide * 1.96, 0.030), (wide * 1.94, 0.018), PAPER, shade(t, 0.86))
    c.slab((x - 0.062, y + tall * 0.30, z + 0.046), (x + 0.062, y + tall * 0.62, z + 0.0505), PAPER, CREAM if col is KRAFT else GREEN, grain=0, skip=("z-",))
c.lathe((0.68, y, 0.0), [(0.095, 0), (0.12, 0.03), (0.125, 0.12), (0.13, 0.125), (0.115, 0.12), (0.10, 0.05)], GLAZE, [shade(GREEN, k) for k in (0.7, 1.0, 1.2, 1.5, 0.8, 0.5)], seg=14)   # a mixing bowl

# fourth shelf: a stoneware crock, brown over cream, and a slatted crate
y = top(3); CLAY, BROWN = (0.70, 0.62, 0.48), (0.26, 0.13, 0.07)
c.lathe((-0.50, y, 0.0), [(0.118, 0), (0.13, 0.02), (0.132, 0.15), (0.132, 0.155), (0.122, 0.205), (0.128, 0.225)], GLAZE, [shade(CLAY, 0.6), CLAY, CLAY, BROWN, BROWN, shade(BROWN, 1.5)], seg=14, cap=False)
c.lathe((-0.50, y, 0.0), [(0.128, 0.225), (0.115, 0.237), (0.03, 0.242), (0.026, 0.262)], GLAZE, BROWN, seg=14)
cx, hw, hd = 0.35, 0.34, 0.155; RAW = (0.50, 0.42, 0.33)
for sx in (-1, 1):
    for z in (-hd + 0.012, hd - 0.012):
        c.slab((cx + sx * hw, y, z - 0.012), (cx + sx * (hw - 0.024), y + 0.195, z + 0.012), WOOD, tone(RAW), grain=1, skip=("y-",))
for k in range(3):
    y0 = y + 0.008 + k * 0.064
    for z0, z1 in ((hd, hd + 0.010), (-hd - 0.010, -hd)):
        c.slab((cx - hw, y0, z0), (cx + hw, y0 + 0.050, z1), WOOD, tone(RAW, 0.14), grain=0)
    for sx in (-1, 1):
        c.slab((cx + sx * hw, y0, -hd), (cx + sx * (hw + 0.010), y0 + 0.050, hd), WOOD, tone(RAW, 0.14), grain=2)
c.slab((cx - hw, y + 0.004, -hd), (cx + hw, y + 0.012, hd), WOOD, shade(RAW, 0.5), grain=0, skip=("y-", "x-", "x+", "z-", "z+"))
for k in range(11):                                        # potatoes
    r = c.rng.uniform(0.038, 0.050); px = cx - 0.27 + 0.054 * k; pz = (-0.075, 0.07, 0.0)[k % 3]
    c.lathe((px, y + 0.07 + 0.022 * (k % 2), pz), [(r * 0.55, 0), (r, r * 0.55), (r * 0.98, r * 1.1), (r * 0.5, r * 1.6), (r * 0.05, r * 1.7)],
            PAPER, tone((0.50, 0.35, 0.20), 0.15), seg=7, cap=False, squash=(1.35, 1.0))

finish(c, "pantry_shelf", MAT)
