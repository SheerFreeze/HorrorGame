"""House plants in clay pots, four kinds, for scenes/props/furniture/living/house_plant.tscn: a pot 0.42 tall and 0.22 round,
the plant to about 1.45. Leaves are faces on both sides, because the shared material shows one side only.
Run: blender --background --factory-startup --python build_house_plant.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material(); parts = []


def leaf(c, at, turn, rise, long, wide, droop, col, seg=4, fold=0.25, tip=0.15, fat=0.45):
    """A leaf from a point: turn is the way it goes, rise how steeply it starts, droop how far it bends down along its length."""
    out = (math.cos(turn), math.sin(turn)); across = (-out[1], out[0]); mid = []; x, y = 0.0, 0.0
    for k in range(seg + 1):
        mid.append((at[0] + out[0] * x, at[1] + y, at[2] + out[1] * x, rise - droop * k / seg)); a = rise - droop * (k + 0.5) / seg
        x += math.cos(a) * long / seg; y += math.sin(a) * long / seg
    rows = []
    for k, (px, py, pz, a) in enumerate(mid):
        t = k / seg; w = wide / 2 * (max(0.10, (math.sin(math.pi * min(1.0, t / (2 * fat))) if t < fat else 1 - (1 - tip) * ((t - fat) / (1 - fat)) ** 1.8)))
        up = w * fold; rows.append(((px + across[0] * w, py + up, pz + across[1] * w), (px, py, pz), (px - across[0] * w, py + up, pz - across[1] * w)))
    shift = (c.rng.random(), 0.0)
    for k in range(seg):
        a = mid[k][3]; n = (-math.sin(a) * out[0], math.cos(a), -math.sin(a) * out[1])
        for s in (0, 1):
            pts = [rows[k][s], rows[k][s + 1], rows[k + 1][s + 1], rows[k + 1][s]]
            uv = [c.place_uv(PAPER, q / seg * long, (e / 2) * wide, wide, shift) for q, e in ((k, s), (k, s + 1), (k + 1, s + 1), (k + 1, s))]
            tint = [shade(col, v * (0.72 if e == 1 else 1.0)) for v, e in ((0.65 + 0.4 * k / seg, s), (0.65 + 0.4 * k / seg, s + 1), (0.65 + 0.4 * (k + 1) / seg, s + 1), (0.65 + 0.4 * (k + 1) / seg, s))]
            c.face(pts, n, uv, tint, smooth=True); c.face([tuple(p[i] - n[i] * 0.0012 for i in range(3)) for p in pts], tuple(-q for q in n), uv, [shade(q, 0.7) for q in tint], smooth=True)   # a hair apart, or the two sides shade each other


def pot(c, col, band=PAPER):
    c.lathe((0, 0, 0), [(0.185, 0.0), (0.205, 0.006), (0.215, 0.030), (0.200, 0.032)], band, [shade(col, 0.5), shade(col, 0.8), shade(col, 0.95), shade(col, 0.5)], seg=18)
    c.lathe((0, 0.022, 0), [(0.140, 0.0), (0.190, 0.315), (0.216, 0.318), (0.219, 0.392), (0.205, 0.398), (0.196, 0.350)], band, [shade(col, k) for k in (0.6, 1.0, 0.8, 1.1, 1.15, 0.4)], seg=18, cap=False)
    c.lathe((0, 0.022, 0), [(0.196, 0.360), (0.06, 0.375)], PAPER, (0.05, 0.035, 0.025), seg=18)


U = lambda c, a, b: c.rng.uniform(a, b)
for k in range(4):
    c = Cabinet(800 + k); pot(c, ((0.40, 0.17, 0.09), (0.44, 0.42, 0.36), (0.30, 0.13, 0.075), (0.13, 0.19, 0.17))[k], PAPER if k % 2 == 0 else GLAZE)
    y0 = 0.39
    if k == 0:                                             # a rubber plant: broad dark leaves up two stalks
        for sx, top in ((-0.03, 1.40), (0.05, 1.18)):
            c.bar((sx, y0, 0.0), (sx * 1.6, top, 0.03), (0.022, 0.022), (0.010, 0.010), WOOD, (0.22, 0.17, 0.09)); n = int((top - 0.6) / 0.062)
            for i in range(n):
                h = 0.62 + i * 0.062; leaf(c, (sx * (1 + 0.6 * (h - y0) / (top - y0)), h, 0.03 * (h - y0) / (top - y0)), i * 2.4 + sx * 9, U(c, 0.35, 0.75), U(c, 0.24, 0.30) * (1.1 - 0.35 * i / n), 0.15, U(c, 0.7, 1.1), c.tone((0.075, 0.155, 0.055), 0.2))
    elif k == 1:                                           # snake plant: stiff upright blades
        for i in range(17):
            a = i * 2.4; r = 0.025 + 0.0075 * i; leaf(c, (math.cos(a) * r, y0, math.sin(a) * r), a, U(c, 1.32, 1.52), U(c, 0.55, 1.0), 0.066, U(c, -0.10, 0.18), c.tone((0.17, 0.24, 0.10), 0.25), fold=0.5, fat=0.5, tip=0.02)
    elif k == 2:                                           # a fern: many long fronds that arch over
        for i in range(34):
            a = i * 2.4 + U(c, -0.2, 0.2); leaf(c, (math.cos(a) * 0.04, y0, math.sin(a) * 0.04), a, U(c, 0.75, 1.5), U(c, 0.45, 0.72), 0.085, U(c, 1.7, 2.5), c.tone((0.14, 0.24, 0.07), 0.25), seg=6, fold=0.15, fat=0.35, tip=0.03)
    else:                                                  # a dying one: bare stalk, a few yellowed leaves hanging, two on the soil
        c.bar((0.0, y0, 0.0), (0.05, 0.95, 0.02), (0.024, 0.024), (0.014, 0.014), WOOD, (0.24, 0.19, 0.11)); c.bar((0.05, 0.95, 0.02), (0.01, 1.36, -0.03), (0.014, 0.014), (0.006, 0.006), WOOD, (0.22, 0.17, 0.10))
        for i in range(11):
            h = 0.78 + i * 0.055; leaf(c, (0.05 - 0.04 * max(0, h - 0.95) / 0.41, h, 0.02 - 0.05 * max(0, h - 0.95) / 0.41), i * 2.4, U(c, -0.2, 0.3), U(c, 0.20, 0.30), 0.085, U(c, 0.9, 1.3), c.tone(((0.34, 0.26, 0.08), (0.19, 0.20, 0.07), (0.26, 0.14, 0.06))[i % 3], 0.2), fold=0.6)
        for a in (0.7, 3.4):
            leaf(c, (math.cos(a) * 0.04, 0.402, math.sin(a) * 0.04), a, 0.02, 0.13, 0.06, 0.0, (0.16, 0.10, 0.05), fold=0.1)
    o = finish(c, "house_plant" if k == 0 else "house_plant_%02d" % (k + 1), MAT, keep_blend=False); o.location = P(k * 1.15, 0, 0); parts.append(o)
save_blend("house_plant")
