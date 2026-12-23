"""The ceiling fan, the wall switch and the outlet, for scenes/props/lights/. The fan is in four pieces, because the game
stretches its rod and turns its blades; the glass bowl stays the scene's own, because it glows.
Run: blender --background --factory-startup --python build_lights.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material(); made = {}
BRONZE, IVORY, DARK = (1.5, 1.25, 0.95), (0.78, 0.72, 0.56), (0.10, 0.075, 0.055)
g = lambda k: shade(BRONZE, k)


def out(c, name, shadow=True):
    made[name] = finish(c, name, MAT, keep_blend=False, mesh_name=name + ("" if shadow else "_NoShadow"))


c = Cabinet(501); c.lathe((0, -0.075, 0), [(0.022, 0.0), (0.045, 0.006), (0.070, 0.022), (0.092, 0.050), (0.100, 0.060), (0.100, 0.075)], IRON, [g(k) for k in (0.6, 0.9, 1.0, 1.1, 1.3, 1.0)], seg=20, cap=False); out(c, "ceiling_fan_canopy", False)
c = Cabinet(502); c.lathe((0, -0.5, 0), [(0.016, 0.0), (0.016, 1.0)], IRON, g(1.0), seg=10, cap=False); out(c, "ceiling_fan_rod", False)
c = Cabinet(503)                                           # the motor, the ring that holds the bowl, and the pull chain
c.lathe((0, -0.185, 0), [(0.150, 0.0), (0.157, 0.006), (0.157, 0.020), (0.120, 0.034), (0.118, 0.060), (0.160, 0.072), (0.164, 0.084), (0.164, 0.120), (0.150, 0.136), (0.085, 0.166), (0.045, 0.176), (0.036, 0.205), (0.018, 0.215)], IRON, [g(k) for k in (0.6, 1.3, 1.1, 0.6, 0.6, 1.0, 1.4, 1.1, 1.3, 1.0, 1.0, 1.2, 1.0)], seg=24, cap=False)
for k in range(14):
    y = -0.265 - k * 0.0478; c.lathe((0.1, y - 0.034, 0), [(0.0015, 0.0), (0.0045, 0.010), (0.0045, 0.030), (0.0015, 0.040)], IRON, g(1.4), seg=5, cap=False)
c.lathe((0.1, -0.970, 0), [(0.004, 0.0), (0.016, 0.012), (0.018, 0.026), (0.010, 0.050), (0.005, 0.062)], WOOD, shade(STAIN, 1.2), seg=10, cap=False)
out(c, "ceiling_fan_motor", False)
c = Cabinet(504); a = math.radians(12)                     # five boards on iron arms, tilted 12 degrees
side = [(0.215, 0.050), (0.235, 0.062), (0.55, 0.076), (0.80, 0.082), (0.855, 0.070), (0.88, 0.040)]
outline = [(x, w) for x, w in side] + [(x, -w) for x, w in reversed(side)]
for k in range(5):
    turn = math.radians(72 * k); t = c.tone(k=0.12); shift = (c.rng.random(), 0.0)
    def at(x, y, z, tilt=True):
        if tilt:
            y, z = y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)
        return (x * math.cos(turn) + z * math.sin(turn), y, -x * math.sin(turn) + z * math.cos(turn))
    for s in (1, -1):
        c.face([at(x, s * 0.006, w) for x, w in outline], at(0, s, 0), [c.place_uv(WOOD, x, w + 0.082, 0.164, shift) for x, w in outline], shade(t, 1.0 if s > 0 else 0.9))
    n = len(outline)
    for i in range(n):
        (x0, w0), (x1, w1) = outline[i], outline[(i + 1) % n]
        c.face([at(x0, -0.006, w0), at(x1, -0.006, w1), at(x1, 0.006, w1), at(x0, 0.006, w0)], at(w1 - w0 if False else (x0 + x1) / 2 - 0.55, 0, (w0 + w1) * 2), [c.place_uv(WOOD, x0, 0, 0.02, shift), c.place_uv(WOOD, x1, 0, 0.02, shift), c.place_uv(WOOD, x1, 0.02, 0.02, shift), c.place_uv(WOOD, x0, 0.02, 0.02, shift)], shade(t, 0.6))
    for pts, y in (([(0.10, 0.022), (0.19, 0.012), (0.24, 0.045), (0.31, 0.030), (0.33, 0.0)], -0.0105),):   # the arm: a flat iron leaf under the board
        shape = pts + [(x, -w) for x, w in reversed(pts[:-1])]
        for s in (1, -1):
            c.face([at(x, y + s * 0.004, w, x > 0.2) for x, w in shape], at(0, s, 0), [c.place_uv(IRON, x, w + 0.045, 0.09, shift) for x, w in shape], g(1.2))
        for i in range(len(shape)):
            (x0, w0), (x1, w1) = shape[i], shape[(i + 1) % len(shape)]
            c.face([at(x0, y - 0.004, w0, x0 > 0.2), at(x1, y - 0.004, w1, x1 > 0.2), at(x1, y + 0.004, w1, x1 > 0.2), at(x0, y + 0.004, w0, x0 > 0.2)], at(0.3 * (1 if (x0 + x1) / 2 > 0.3 else 0), 0, w0 + w1), [c.place_uv(IRON, q, 0, 0.02, shift) for q in (x0, x1, x1, x0)], g(1.0))
out(c, "ceiling_fan_blades")


def plate(c, hw, hh, d, screws):
    e = 0.006; r = [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)]; q = [(-hw + e, -hh + e), (hw - e, -hh + e), (hw - e, hh - e), (-hw + e, hh - e)]; t = c.tone(IVORY, 0.03)
    for i in range(4):
        j = (i + 1) % 4; o = ((0, -1), (1, 0), (0, 1), (-1, 0))[i]; ax = 0 if i % 2 == 0 else 1
        c.quad([(*r[i], 0.0), (*r[j], 0.0), (*r[j], d * 0.45), (*r[i], d * 0.45)], (*o, 0), PAPER, shade(t, 0.55), ax)
        c.quad([(*r[i], d * 0.45), (*r[j], d * 0.45), (*q[j], d), (*q[i], d)], (*o, 1), PAPER, [shade(t, 0.75)] * 2 + [t] * 2, ax)
    c.quad([(*p, d) for p in q], (0, 0, 1), PAPER, t, 1)
    for y in screws:
        c.lathe((0, y, d), [(0.0055, 0.0), (0.0045, 0.0015)], TIN, (0.7, 0.62, 0.45), seg=8, forward=True); c.slab((-0.004, y - 0.0006, d + 0.0014), (0.004, y + 0.0006, d + 0.0018), IRON, (0.4, 0.4, 0.4), skip=("z-",))


c = Cabinet(505); plate(c, 0.055, 0.085, 0.012, (-0.055, 0.055)); c.slab((-0.013, -0.024, 0.012), (0.013, 0.024, 0.0135), IRON, (0.35, 0.33, 0.3), skip=("z-",)); out(c, "wall_switch_plate", False)
c = Cabinet(506); c.bar((0, 0, 0.0), (0, 0, 0.037), (0.020, 0.034), (0.013, 0.022), GLAZE, DARK); out(c, "wall_switch_lever", False)
c = Cabinet(507); plate(c, 0.0375, 0.060, 0.008, (0.0,))
for x, y0, y1 in ((-0.008, -0.036, -0.022), (0.008, -0.036, -0.022)):
    c.slab((x - 0.0014, y0, 0.008), (x + 0.0014, y1, 0.0084), IRON, (0.2, 0.2, 0.2), skip=("z-",))
c.bar((0, 0.028, 0.008), (0, 0.028, 0.030), (0.032, 0.036), (0.024, 0.026), GLAZE, DARK)
pts = [(0, 0.026, 0.026), (0, 0.010, 0.032), (0, -0.030, 0.028), (0, -0.12, 0.022), (0.004, -0.25, 0.018)]
for a0, b0 in zip(pts, pts[1:]):
    c.bar(a0, b0, (0.008, 0.008), (0.008, 0.008), GLAZE, DARK, cap=False)
out(c, "outlet", False)

for n, at in (("ceiling_fan_canopy", (0, 2.6, 0)), ("ceiling_fan_motor", (0, 2.25, 0)), ("ceiling_fan_blades", (0, 2.16, 0)), ("wall_switch_plate", (1.5, 1.9, 0.3)), ("wall_switch_lever", (1.5, 1.9, 0.31)), ("outlet", (1.8, 1.9, 0.3))):
    made[n].location = P(*at)
made["ceiling_fan_rod"].location = P(0, 2.425, 0); made["ceiling_fan_rod"].scale = (1, 1, 0.35)
save_blend("lights")
