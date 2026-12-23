"""The second lot of cabinets, each fitted to its placeholder scene in scenes/props/furniture/: kitchen counter, sink,
island and wall cabinet, china cabinet, bedroom desk, vanity, filing cabinet, bath cabinet, linen shelf.
Run: blender --background --factory-startup --python build_cabinets2.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *
import stores
from stores import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material(); made = {}
SOAPSTONE, WHITE, IRONC = (0.20, 0.215, 0.21), (0.92, 0.90, 0.82), (1.3, 1.25, 1.2)
AGED, STEEL = (0.74, 0.71, 0.61), (0.36, 0.40, 0.36)


def out(c, name, parts=()):
    made[name] = finish(c, name, MAT, keep_blend=False, parts=parts)


def top(c, x0, x1, y0, y1, z0, z1, ends=("x-", "x+")):
    """A stone top with a softened front edge."""
    s = tuple(e for e in ("x-", "x+") if e not in ends); k = c.tone(SOAPSTONE, 0.05); e = 0.008
    c.slab((x0, y0, z0), (x1, y1 - e, z1), GLAZE, shade(k, 0.8), grain=0, skip=s + ("y+",))
    c.slab((x0, y1 - e, z0), (x1, y1, z1 - e), GLAZE, k, grain=0, skip=s + ("y-", "z+"))
    c.quad([(x0, y1 - e, z1), (x1, y1 - e, z1), (x1, y1, z1 - e), (x0, y1, z1 - e)], (0, 1, 1), GLAZE, shade(k, 1.35), 0)


# the kitchen counter: 1.5 wide, 1.15 tall, two drawers over a cupboard
c = Cabinet(401); t = c.carcass(0.75, 0.0, 1.10, -0.40, 0.328)
c.slab((-0.72, 0.82, -0.38), (0.72, 0.85, 0.326), WOOD, shade(t, 0.8), skip=("x-", "x+", "z-"))
c.slab((-0.015, 0.85, -0.38), (0.015, 1.07, 0.326), WOOD, shade(t, 0.8), grain=1, skip=("y-", "y+", "z-"))
c.slab((-0.72, 0.44, -0.38), (0.72, 0.46, 0.153), WOOD, shade(t, 0.6), skip=("x-", "x+", "z-"))
top(c, -0.75, 0.75, 1.10, 1.15, -0.4125, 0.4125); out(c, "counter")
c = Cabinet(402); c.drawer(0.693, 0.208, 0.60); out(c, "counter_drawer")
for k, side in enumerate(("left", "right")):
    c = Cabinet(403 + k); c.door(0.714, 0.778, hinge_right=k == 1); out(c, "counter_door_" + side)

# the sink: a farmhouse trough of white glazed clay between two pieces of counter, an old gooseneck tap
c = Cabinet(405); t = c.carcass(0.75, 0.0, 0.875, -0.40, 0.328)
for sx in (-1, 1):
    c.slab((sx * 0.375, 0.875, -0.40), (sx * 0.75, 1.10, 0.328), WOOD, t, grain=0, skip=("y-", "y+"))
    x0, x1 = sorted((sx * 0.405, sx * 0.72)); c.raised(x0, 0.895, x1, 1.08, 0.330, c.tone(), 0, rim=0.03)
    x0, x1 = sorted((sx * 0.375, sx * 0.75)); top(c, x0, x1, 1.10, 1.15, -0.4125, 0.4125)
c.slab((-0.375, 1.10, -0.4125), (0.375, 1.15, -0.2625), GLAZE, SOAPSTONE, grain=0, skip=("x-", "x+"))
W = (0.375, 1.155, 0.4125, -0.2625); lip = 0.035
c.slab((-0.375, 0.875, W[3]), (0.375, 0.925, 0.375), GLAZE, shade(WHITE, 0.6), grain=0)
c.slab((-0.375, 0.875, 0.3125 + 0.04), (0.375, W[1] - 0.012, W[2]), GLAZE, WHITE, grain=0, skip=("y+",))
c.slab((-0.367, W[1] - 0.012, 0.3125 + 0.048), (0.367, W[1], W[2] - 0.008), GLAZE, shade(WHITE, 1.05), grain=0, skip=("y-",))
for sx in (-1, 1):
    c.slab((sx * 0.375, 0.925, W[3]), (sx * (0.375 - lip), W[1], 0.36), GLAZE, WHITE, grain=2, skip=("y-",))
c.slab((-0.375 + lip, 0.925, W[3]), (0.375 - lip, W[1], W[3] + lip), GLAZE, WHITE, grain=0, skip=("y-", "x-", "x+"))
c.lathe((0.0, 0.925, 0.04), [(0.040, 0.0), (0.036, 0.003), (0.012, 0.001)], TIN, (0.8, 0.8, 0.8), seg=12)
z = -0.3375; pts = [(0.0, 1.15, z), (0.0, 1.38, z), (0.0, 1.46, z + 0.03), (0.0, 1.50, z + 0.09), (0.0, 1.49, z + 0.16), (0.0, 1.44, z + 0.195), (0.0, 1.40, z + 0.20)]
for a, b in zip(pts, pts[1:]):
    c.bar(a, b, (0.026, 0.026), (0.026, 0.026), TIN, (0.75, 0.70, 0.58), cap=b is pts[-1])
c.lathe((0.0, 1.15, z), [(0.034, 0.0), (0.030, 0.012), (0.020, 0.03)], TIN, (0.7, 0.65, 0.54), seg=12, cap=False)
for sx in (-1, 1):
    c.lathe((sx * 0.11, 1.15, z), [(0.024, 0.0), (0.014, 0.02), (0.012, 0.055), (0.020, 0.062), (0.016, 0.075)], TIN, (0.7, 0.65, 0.54), seg=10)
    c.bar((sx * 0.11 - 0.036, 1.213, z), (sx * 0.11 + 0.036, 1.213, z), (0.012, 0.012), (0.012, 0.012), GLAZE, WHITE); c.bar((sx * 0.11, 1.213, z - 0.036), (sx * 0.11, 1.213, z + 0.036), (0.012, 0.012), (0.012, 0.012), GLAZE, WHITE)
out(c, "counter_sink")
for k, side in enumerate(("left", "right")):
    c = Cabinet(406 + k); c.door(0.714, 0.803, hinge_right=k == 1); out(c, "counter_sink_door_" + side)

# the island: 3.17 by 1.52, four drawers over two cupboards, boarded at the back
c = Cabinet(408); t = c.carcass(1.452, 0.0, 1.10, -0.613, 0.605)
c.boards(-1.452, 1.452, 0.0, 1.10, -0.627, -1, 14, 0.95)
c.slab((-1.422, 0.835, -0.59), (1.422, 0.865, 0.603), WOOD, shade(t, 0.8), skip=("x-", "x+", "z-"))
c.slab((-0.015, 0.03, -0.59), (0.015, 1.07, 0.603), WOOD, shade(t, 0.8), grain=1, skip=("y-", "y+", "z-"))
for sx in (-1, 1):
    c.slab((sx * 0.015, 0.43, -0.59), (sx * 1.422, 0.45, 0.48), WOOD, shade(t, 0.6), grain=0, skip=("x-", "x+", "z-"))
    c.slab((sx * 0.705, 0.865, 0.45), (sx * 0.717, 1.07, 0.603), WOOD, shade(t, 0.8), grain=1, skip=("y-", "y+", "z-"))
top(c, -1.584, 1.584, 1.10, 1.1625, -0.759, 0.759); out(c, "kitchen_island")
c = Cabinet(409); c.drawer(0.699, 0.208, 0.62); out(c, "kitchen_island_drawer")
for k, side in enumerate(("left", "right")):
    c = Cabinet(410 + k); c.door(0.705, 0.808, hinge_right=k == 1); out(c, "kitchen_island_door_" + side)

# the wall cabinet over the counter: 1.5 wide, from 1.81 to 2.75
c = Cabinet(412); t = c.carcass(0.75, 1.8125, 2.75, -0.2187, 0.1968)
c.slab((-0.72, 2.2712, -0.20), (0.72, 2.2912, 0.07), WOOD, shade(t, 0.6), skip=("x-", "x+", "z-"))
c.slab((-0.75, 2.725, 0.1968), (0.75, 2.75, 0.206), WOOD, shade(t, 1.1), grain=0, skip=("z-",)); out(c, "wall_cabinet")
for k, side in enumerate(("left", "right")):
    c = Cabinet(413 + k); c.door(0.714, 0.8655, hinge_right=k == 1); out(c, "wall_cabinet_door_" + side)

# the bedroom desk: 1.95 wide, 1.125 tall, one long shallow drawer
c = Cabinet(415); t = c.tone()
c.slab((-0.975, 1.093, -0.4875), (0.975, 1.125, 0.4875), WOOD, shade(t, 1.12), grain=0); c.slab((-0.955, 1.065, -0.468), (0.955, 1.093, 0.468), WOOD, shade(t, 0.7), grain=0)
for sx in (-1, 1):
    for sz in (-1, 1):
        x, z = sx * 0.9225, sz * 0.435
        c.bar((x, 0.0, z), (x, 0.84, z), (0.052, 0.052), (0.096, 0.096), WOOD, t, cap=False, feet=0.4); c.bar((x, 0.84, z), (x, 1.066, z), (0.096, 0.096), (0.096, 0.096), WOOD, t, cap=False)
    c.slab((sx * 0.935, 0.90, -0.388), (sx * 0.912, 1.066, 0.388), WOOD, t, grain=2, skip=("y+", "z-", "z+"))
    c.slab((sx * 0.50, 0.90, 0.442), (sx * 0.876, 1.066, 0.465), WOOD, t, grain=0, skip=("y+",)); c.slab((sx * 0.50, 0.90, -0.075), (sx * 0.47, 1.066, 0.453), WOOD, shade(t, 0.8), grain=2, skip=("y+",))
c.slab((-0.876, 0.90, -0.465), (0.876, 1.066, -0.442), WOOD, t, grain=0, skip=("x-", "x+", "y+")); c.slab((-0.47, 0.90, -0.075), (0.47, 0.93, 0.453), WOOD, shade(t, 0.6), grain=0, skip=("x-", "x+")); c.slab((-0.47, 0.93, -0.075), (0.47, 1.066, -0.045), WOOD, shade(t, 0.5), grain=0, skip=("x-", "x+", "y+"))
out(c, "desk"); c = Cabinet(416); c.drawer(0.928, 0.123, 0.448); out(c, "desk_drawer")

# the vanity: two pillars of three drawers, a mirror that has lost some of its silver
c = Cabinet(417)
for cx in (-0.52, 0.52):
    t = c.carcass(0.16, 0.0, 0.855, -0.25, 0.228, cx=cx)
    for y in (0.59, 0.32):
        c.slab((cx - 0.13, y - 0.015, -0.23), (cx + 0.13, y + 0.015, 0.226), WOOD, shade(t, 0.8), grain=0, skip=("x-", "x+", "z-"))
c.slab((-0.36, 0.76, -0.235), (0.36, 0.855, -0.215), WOOD, t, grain=0, skip=("x-", "x+", "y+"))
c.slab((-0.69, 0.855, -0.27), (0.69, 0.873, 0.266), WOOD, shade(t, 0.7), grain=0); c.slab((-0.70, 0.873, -0.275), (0.70, 0.905, 0.275), WOOD, shade(t, 1.12), grain=0)
for sx in (-1, 1):
    c.slab((sx * 0.34, 0.905, -0.26), (sx * 0.40, 1.86, -0.215), WOOD, t, grain=1); c.lathe((sx * 0.37, 1.86, -0.238), [(0.020, 0.0), (0.012, 0.012), (0.024, 0.034), (0.016, 0.052), (0.004, 0.06)], WOOD, shade(t, 1.1), seg=10)
c.slab((-0.34, 0.905, -0.26), (0.34, 0.965, -0.217), WOOD, t, grain=0, skip=("x-", "x+")); c.slab((-0.34, 1.80, -0.26), (0.34, 1.86, -0.217), WOOD, t, grain=0, skip=("x-", "x+")); c.slab((-0.20, 1.86, -0.256), (0.20, 1.895, -0.221), WOOD, shade(t, 1.05), grain=0); c.slab((-0.10, 1.895, -0.254), (0.10, 1.92, -0.223), WOOD, shade(t, 1.1), grain=0)
G = (0.34, 0.37, 0.38); xs = (-0.34, -0.29, 0.0, 0.29, 0.34); ys = (0.965, 1.02, 1.38, 1.74, 1.80); dim = lambda i, j: shade(G, c.rng.uniform(0.25, 0.45) if i in (0, 4) or j in (0, 4) else c.rng.uniform(0.9, 1.1))
g = [[dim(i, j) for j in range(5)] for i in range(5)]
m = Piece(4171)            # the glass is a mesh of its own, its origin in its middle: the entity shows things in it by the name MirrorGlass
MID = ((ys[0] + ys[-1]) / 2, -0.228)
for i in range(4):
    for j in range(4):
        m.quad([(xs[i], ys[j] - MID[0], 0.0), (xs[i + 1], ys[j] - MID[0], 0.0), (xs[i + 1], ys[j + 1] - MID[0], 0.0), (xs[i], ys[j + 1] - MID[0], 0.0)], (0, 0, 1), GLAZE, [g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]], 1)
glass = m.done("MirrorGlass", MAT, auto_smooth=40); glass.location = (0.0, -MID[1], MID[0])      # Blender's axes: Z up, -Y to the front
out(c, "vanity", (glass,))
c = Cabinet(418); c.drawer(0.248, 0.258, 0.398, knobs=1); out(c, "vanity_drawer"); c = Cabinet(419); c.drawer(0.248, 0.278, 0.398, knobs=1); out(c, "vanity_drawer_low")

# the filing cabinet: painted steel, four drawers with a card in a holder
c = Cabinet(420, TIN, STEEL); t = c.carcass(0.28, 0.0, 1.60, -0.36, 0.348, panels=False)
for y in (1.185, 0.80, 0.415):
    c.slab((-0.25, y - 0.015, -0.34), (0.25, y + 0.015, 0.346), TIN, shade(t, 0.75), grain=0, skip=("x-", "x+", "z-"))
out(c, "filing_cabinet")
c = Cabinet(421, TIN, STEEL); c.drawer(0.488, 0.373, 0.62, knobs=0); c.slab((-0.075, 0.075, 0.008), (0.075, 0.125, 0.011), IRON, IRONC, skip=("z-",)); c.slab((-0.068, 0.081, 0.011), (0.068, 0.119, 0.0125), PAPER, CREAM, skip=("z-",))
c.bar((-0.08, 0.018, 0.026), (0.08, 0.018, 0.026), (0.014, 0.010), (0.014, 0.010), IRON, IRONC)
for sx in (-1, 1):
    c.slab((sx * 0.066, 0.011, 0.008), (sx * 0.078, 0.025, 0.024), IRON, IRONC, skip=("z-",))
out(c, "filing_cabinet_drawer")

# the bath cabinet: worn milk paint, two pairs of doors
c = Cabinet(422, PAINT, AGED); t = c.carcass(0.35, 0.0, 2.0, -0.21, 0.188)
c.slab((-0.32, 0.905, -0.19), (0.32, 0.935, 0.186), PAINT, shade(t, 0.85), grain=0, skip=("x-", "x+", "z-"))
for y in (0.475, 1.445):
    c.slab((-0.32, y - 0.01, -0.19), (0.32, y + 0.01, 0.063), PAINT, shade(t, 0.6), grain=0, skip=("x-", "x+", "z-"))
out(c, "bath_cabinet")
for n, h, seed in (("bath_cabinet_door_", 1.038, 423), ("bath_cabinet_door_low_", 0.878, 425)):
    for k, side in enumerate(("left", "right")):
        c = Cabinet(seed + k, PAINT, AGED); c.door(0.314, h, hinge_right=k == 1); out(c, n + side)


# four linen shelves, each with its own things on it
def folded(*cols, w=0.24, d=0.165):
    """A pile of folded sheets or towels, each with a soft edge."""
    def put(x, y):
        c = stores.c; at = y
        for col in cols:
            h = U(0.045, 0.062); ww, dd = w * U(0.95, 1.02), d * U(0.94, 1.03); v = tone(col, 0.05)
            for a, b in ((0.0, 0.5), (0.5, 1.0)):
                c.lathe((x + U(-0.006, 0.006), at + a * h, U(-0.006, 0.006)), [(0.95, 0.0), (1.0, h * 0.15), (1.0, h * 0.36), (0.95, h * 0.5)], CLOTH, [shade(v, 0.5), v, v, shade(v, 0.95)], seg=16, squash=(ww, dd), power=0.18)
            at += h
    return w * 2 + 0.05, put


def rolled(n, *cols):
    """Rolled towels lying side by side, a second row on top."""
    def put(x, y):
        c = stores.c; r = 0.062; k = 0
        for row in range(2):
            for i in range(n - row):
                v = tone(cols[k % len(cols)], 0.06); k += 1
                c.lathe((x + (i - (n - row - 1) / 2) * 0.128, y + r + row * 0.110, -0.155), [(r * 0.94, 0.0), (r, 0.012), (r, 0.298), (r * 0.90, 0.31), (r * 0.62, 0.300), (r * 0.60, 0.308), (r * 0.30, 0.300), (r * 0.28, 0.307)], CLOTH, [shade(v, q) for q in (0.6, 1.0, 1.0, 0.95, 0.35, 0.85, 0.35, 0.8)], seg=12, forward=True)
    return 0.13 * n + 0.02, put


def rolls(n):
    """Spare paper for the bathroom."""
    def put(x, y):
        for k in range(n):
            px, py = x + ((k % 3) - 1) * 0.118, y + (k // 3) * 0.105
            stores.c.lathe((px, py, U(-0.02, 0.03)), [(0.055, 0.0), (0.056, 0.004), (0.056, 0.098), (0.054, 0.102), (0.022, 0.102), (0.021, 0.06)], PAPER, [shade(CREAM, q) for q in (0.6, 1.0, 1.0, 1.05, 0.9, 0.2)], seg=12, cap=False)
    return 0.37, put


WARM, SAGE, WASHED = (0.66, 0.56, 0.42), (0.36, 0.42, 0.33), (0.30, 0.36, 0.44)
LINENS = [
    lambda: ([basket(cloth=LINEN), gap(0.1), folded(WARM, CREAM, WARM)], [folded(CREAM, CREAM, LINEN, CREAM), gap(0.1), folded(CREAM, LINEN), jars(CREAM)], [rolled(4, SAGE, CREAM), gap(0.1), folded(SAGE, SAGE, CREAM)], [folded(RED, RED, w=0.29), gap(0.3), rolls(5)]),
    lambda: ([rolls(6), gap(0.1), basket(cloth=WASHED), gap(0.1)], [folded(WASHED, CREAM, WASHED, WASHED), rolled(3, CREAM, WASHED)], [folded(LINEN, LINEN), gap(0.15), folded(CREAM, CREAM, CREAM, LINEN)], [gap(0.5), folded(BLUE, WARM, w=0.29)]),
    lambda: ([folded(BROWN, WARM, BROWN, w=0.29), gap(0.1), crock(1.0, GREEN)], [rolled(5, CREAM, LINEN), gap(0.1), basket(cloth=CREAM)], [bottles(BROWN, GREEN, BROWN), canisters(2), folded(CREAM, SAGE, CREAM)], [folded(CREAM, LINEN), gap(0.35), folded(WASHED)]),
    lambda: ([basket(cloth=RED), basket(cloth=LINEN), gap(0.15)], [folded(CREAM), gap(0.5), folded(LINEN, CREAM, LINEN)], [folded(RED, CREAM, RED), gap(0.1), rolls(3), bottles(GREEN, BROWN)], [rolled(3, RED, CREAM), gap(0.4), folded(LINEN, LINEN, LINEN)]),
]
def translate_new(c, first, dz):
    c.bm.verts.ensure_lookup_table(); bmesh.ops.translate(c.bm, verts=c.bm.verts[first:], vec=P(0, 0, dz))
for k, rows in enumerate(LINENS):
    c = stores.c = Cabinet(430 + k); t = c.tone()
    for sx in (-1, 1):
        c.slab((sx * 0.825, 0.0, -0.23), (sx * 0.875, 2.262, 0.222), WOOD, t, grain=1, skip=("y-", "y+")); c.slab((sx * 0.832, 0.0, 0.222), (sx * 0.868, 2.262, 0.23), WOOD, shade(t, 1.12), grain=1, skip=("y-", "y+", "z-"))
    for y in (0.2, 0.75, 1.3, 1.8):
        v = c.tone(); c.slab((-0.825, y - 0.02, -0.215), (0.825, y + 0.02, 0.212), WOOD, v, grain=0, skip=("x-", "x+", "z-")); c.slab((-0.825, y - 0.026, 0.212), (0.825, y + 0.02, 0.226), WOOD, shade(v, 1.12), grain=0, skip=("x-", "x+"))
    c.boards(-0.825, 0.825, 0.18, 2.262, -0.213, 1, 9, 0.6); c.quad([(-0.825, 0.18, -0.229), (0.825, 0.18, -0.229), (0.825, 2.262, -0.229), (-0.825, 2.262, -0.229)], (0, 0, -1), WOOD, shade(t, 0.5), 1)
    c.slab((-0.875, 2.262, -0.23), (0.875, 2.30, 0.23), WOOD, shade(t, 1.05), grain=0); c.slab((-0.825, 0.10, 0.19), (0.825, 0.18, 0.21), WOOD, shade(t, 0.75), grain=0, skip=("x-", "x+", "y+"))
    stock(rows(), (0.22, 0.77, 1.32, 1.82), 1.62); out(c, "linen_shelf" if k == 0 else "linen_shelf_%02d" % (k + 1))


# two china cabinets, set out differently
def standing(n, *cols):
    """Plates standing on edge against the back."""
    def put(x, y):
        for k in range(n):
            col = cols[k % len(cols)]; r = 0.15; rim = shade(BLUE, 1.5) if k % 2 == 0 else shade(col, 0.9)
            stores.c.lathe((x + (k - (n - 1) / 2) * 0.33, y + r + 0.002, -0.10), [(0.09, 0.0), (r * 0.97, 0.016), (r, 0.020), (r * 0.86, 0.018), (r * 0.62, 0.008), (0.002, 0.007)], GLAZE, [shade(col, 0.6), rim, shade(rim, 1.1), col, shade(col, 0.75), col], seg=20, cap=False, forward=True)
    return 0.33 * n, put


def cups(n, col=ENAMEL):
    def put(x, y):
        c = stores.c
        for k in range(n):
            px, z = x + (k - (n - 1) / 2) * 0.135, U(-0.02, 0.04)
            c.lathe((px, y, z), [(0.055, 0.004), (0.062, 0.010), (0.030, 0.008)], GLAZE, shade(col, 0.9), seg=14, cap=False); c.lathe((px, y + 0.008, z), [(0.020, 0.0), (0.036, 0.025), (0.040, 0.062), (0.036, 0.061), (0.026, 0.02), (0.002, 0.012)], GLAZE, [shade(col, q) for q in (0.7, 1.0, 1.1, 0.8, 0.4, 0.5)], seg=14, cap=False)
            c.bar((px + 0.036, y + 0.060, z), (px + 0.062, y + 0.048, z), (0.008, 0.010), (0.008, 0.010), GLAZE, col, cap=False); c.bar((px + 0.062, y + 0.052, z), (px + 0.036, y + 0.028, z), (0.008, 0.010), (0.008, 0.010), GLAZE, col, cap=False)
    return 0.14 * n, put


CHINA = [
    lambda: ([bowls(2, BLUE), gap(0.15), cups(4), jug(ENAMEL, BLUE)], [standing(4, ENAMEL, CREAM)], [bowls(1), gap(0.1), plates(7), gap(0.1), jug()]),
    lambda: ([canisters(4, BLUE), gap(0.1), plates(9, BLUE), gap(0.1), crock(0.8, BLUE)], [cups(3, GREEN), gap(0.1), standing(3, CREAM, ENAMEL)], [standing(2, ENAMEL), gap(0.1), bowls(3, ENAMEL), cups(2)]),
]
for k, rows in enumerate(CHINA):
    c = stores.c = Cabinet(440 + k); t = c.carcass(0.85, 0.0, 1.0, -0.275, 0.253)
    c.slab((-0.82, 0.49, -0.255), (0.82, 0.51, 0.128), WOOD, shade(t, 0.6), grain=0, skip=("x-", "x+", "z-"))
    c.slab((-0.85, 0.985, 0.253), (0.85, 1.0, 0.268), WOOD, shade(t, 1.12), grain=0, skip=("z-",))
    for sx in (-1, 1):
        c.slab((sx * 0.81, 1.0, -0.25), (sx * 0.85, 2.40, 0.142), WOOD, t, grain=1, skip=("y-", "y+")); c.slab((sx * 0.80, 1.0, 0.142), (sx * 0.85, 2.40, 0.15), WOOD, shade(t, 1.12), grain=1, skip=("y-", "y+", "z-"))
    c.boards(-0.81, 0.81, 1.0, 2.40, -0.238, 1, 10, 0.75); c.quad([(-0.85, 1.0, -0.254), (0.85, 1.0, -0.254), (0.85, 2.40, -0.254), (-0.85, 2.40, -0.254)], (0, 0, -1), WOOD, shade(t, 0.5), 1)
    for y in (1.45, 1.92):
        v = c.tone(); c.slab((-0.81, y - 0.015, -0.238), (0.81, y + 0.015, 0.098), WOOD, v, grain=0, skip=("x-", "x+", "z-")); c.slab((-0.81, y - 0.020, 0.098), (0.81, y + 0.022, 0.110), WOOD, shade(v, 1.12), grain=0, skip=("x-", "x+"))
    c.slab((-0.80, 2.32, 0.130), (0.80, 2.40, 0.146), WOOD, shade(t, 0.95), grain=0, skip=("x-", "x+", "y+"))
    for y0, y1, d in ((2.40, 2.425, 0.0), (2.425, 2.455, 0.022), (2.455, 2.48, 0.045)):
        c.slab((-0.855 - d, y0, -0.28 + (0.045 - d) * 0.5), (0.855 + d, y1, 0.170 + d), WOOD, shade(t, 0.9 + d * 5), grain=0)
    c.bm.verts.ensure_lookup_table(); first = len(c.bm.verts); stock(rows(), (1.0, 1.465, 1.935), 1.56); translate_new(c, first, -0.07)
    out(c, "china_cabinet" if k == 0 else "china_cabinet_02")
for k, side in enumerate(("left", "right")):
    c = Cabinet(443 + k); c.door(0.814, 0.928, hinge_right=k == 1); out(c, "china_cabinet_door_" + side)


# set out for the pictures: the kitchen in front, the rest behind
for n in made:
    made[n].location = P(0, 0, -90)
def copy(name, *at, turn=0.0):
    o = made[name].copy(); bpy.context.scene.collection.objects.link(o); o.location = P(*at); o.rotation_euler = (0, 0, math.radians(turn))
def set_out(body, x, z, *moving):
    made[body].location = P(x, 0, z)
    for n, dx, y, dz, turn in moving:
        copy(n, x + dx, y, z + dz, turn=turn)
pair = lambda n, w, y, z, turn=0: ((n + "_left", -w, y, z, -turn), (n + "_right", w, y, z, 0))
set_out("counter", 0.0, 0, ("counter_drawer", -0.3675, 0.96, 0.35, 0), ("counter_drawer", 0.3675, 0.96, 0.60, 0), *pair("counter_door", 0.72, 0.425, 0.35, 60))
set_out("counter_sink", 1.5, 0, *pair("counter_sink_door", 0.72, 0.4375, 0.35)); set_out("wall_cabinet", 0.0, -0.18, *pair("wall_cabinet_door", 0.72, 2.2812, 0.2188))
set_out("kitchen_island", 4.6, 0, *[("kitchen_island_drawer", x, 0.96, 0.627, 0) for x in (-1.0665, -0.3555, 0.3555, 1.0665)], *[("kitchen_island_door_" + ("left", "right")[i % 2], x, 0.44, 0.627, 0) for i, x in enumerate((-1.422, -0.003, 0.003, 1.422))])
for k, n in enumerate(("china_cabinet", "china_cabinet_02")):
    set_out(n, k * 1.95, -20, *pair("china_cabinet_door", 0.82, 0.5, 0.275))
set_out("bath_cabinet", 3.5, -20, *pair("bath_cabinet_door", 0.32, 1.445, 0.21), *pair("bath_cabinet_door_low", 0.32, 0.475, 0.21))
set_out("filing_cabinet", 4.4, -20, *[("filing_cabinet_drawer", 0, y, 0.37 + (0.2 if y > 1.2 else 0), 0) for y in (1.3775, 0.9925, 0.6075, 0.2225)])
set_out("desk", 5.95, -20, ("desk_drawer", 0, 0.9975, 0.475, 0))
set_out("vanity", 7.9, -20, *[(n, x, y, 0.25, 0) for x in (-0.52, 0.52) for n, y in (("vanity_drawer", 0.725), ("vanity_drawer", 0.455), ("vanity_drawer_low", 0.175))])
for k in range(4):
    made["linen_shelf" if k == 0 else "linen_shelf_%02d" % (k + 1)].location = P(k * 1.95, 0, -40)
save_blend("cabinets2")
