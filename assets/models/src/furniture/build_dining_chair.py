"""The dining chair: a farmhouse ladder-back with a woven rush seat. Fits the placeholder
(scenes/props/furniture/dining/dining_chair.tscn): seat 0.61 m square with its top at 0.63, back to 1.32.
Run: blender --background --factory-startup --python build_dining_chair.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
c = Piece(101)
STAIN = (0.34, 0.215, 0.14)         # the tint of the stained wood: dark walnut
SEAT_Y, TOP_Y = 0.60, 1.32
FX, FZ, BZ = 0.262, 0.262, -0.262   # legs: half the width, the front, the back
tone = lambda k=0.08: (lambda f: tuple(v * f for v in STAIN))(1 + c.rng.uniform(-k, k))

# front legs: straight, a little thinner at the foot; back posts: one piece from the floor to the top, leaning back above the seat
for sx in (-1, 1):
    c.bar((sx * FX, 0.0, FZ), (sx * FX, SEAT_Y, FZ), (0.040, 0.040), (0.052, 0.052), WOOD, tone(), feet=0.35)
    c.bar((sx * FX, 0.0, BZ), (sx * FX, SEAT_Y, BZ), (0.040, 0.040), (0.050, 0.050), WOOD, tone(), cap=False, feet=0.35)
    c.bar((sx * FX, SEAT_Y, BZ), (sx * FX * 1.03, TOP_Y, BZ - 0.075), (0.050, 0.050), (0.038, 0.038), WOOD, tone(), cap=True)
# stretchers: two each side, one front, one back
for sx in (-1, 1):
    for y in (0.17, 0.36):
        c.bar((sx * FX, y, BZ), (sx * FX, y, FZ), (0.026, 0.026), (0.026, 0.026), WOOD, tone(), cap=False)
for z, ys in ((FZ, (0.24, 0.42)), (BZ, (0.20,))):
    for y in ys:
        c.bar((-FX, y, z), (FX, y, z), (0.026, 0.026), (0.026, 0.026), WOOD, tone(), cap=False)
# the seat: four rails with rush woven over them, a little hollow in the middle
for z in (FZ, BZ):
    c.bar((-FX, SEAT_Y - 0.01, z), (FX, SEAT_Y - 0.01, z), (0.034, 0.034), (0.034, 0.034), WOOD, tone(), cap=False)
for sx in (-1, 1):
    c.bar((sx * FX, SEAT_Y - 0.01, BZ), (sx * FX, SEAT_Y - 0.01, FZ), (0.034, 0.034), (0.034, 0.034), WOOD, tone(), cap=False)
# Rush is wound round the rails from the outside in, so the strands lie along each rail and the four sides meet on the
# diagonals; the middle sags a little.
half = 0.288; top, under = SEAT_Y + 0.022, SEAT_Y - 0.032
rush = (0.80, 0.72, 0.56); span = BAND - 2 * EDGE
centre = (0.0, top - 0.016, 0.0)
corners = [(-half, top, half), (half, top, half), (half, top, -half), (-half, top, -half)]
for i in range(4):
    a, b = corners[i], corners[(i + 1) % 4]
    run = 0 if abs(a[0] - b[0]) > 0.1 else 2                       # the axis this side's rail runs along
    v = lambda p, ax=2 - run: RUSH * BAND + EDGE + span * (1 - abs(p[ax]) / half) * 0.95
    edge = tuple(c * 0.86 for c in rush)
    c.face([a, b, centre], (0, 1, 0), [(p[run] / 0.5, v(p)) for p in (a, b, centre)], [edge, edge, tuple(c * 0.7 for c in rush)], smooth=True)
    lo_a, lo_b = (a[0], under, a[2]), (b[0], under, b[2])
    want = (0, 0, a[2]) if run == 0 else (a[0], 0, 0)
    c.face([a, b, lo_b, lo_a], want, [(p[run] / 0.5, RUSH * BAND + EDGE + span * (0.02 + 0.18 * (top - p[1]) / (top - under))) for p in (a, b, lo_b, lo_a)], tuple(c * 0.72 for c in rush))
    under_c = (0.0, under, 0.0)
    c.face([lo_a, lo_b, under_c], (0, -1, 0), [(p[run] / 0.5, v(p)) for p in (lo_a, lo_b, under_c)], tuple(c * 0.45 for c in rush))
# the ladder back: three slats bowed backward, the top one tallest
for y, tall in ((0.80, 0.060), (0.98, 0.065), (1.18, 0.085)):
    lean = (y - SEAT_Y) / (TOP_Y - SEAT_Y) * 0.075
    seg = 5; t = tone(0.06); shift = (c.rng.random(), c.rng.random())
    def at(i, front, top):
        f = i / seg; x = -FX + 2 * FX * f
        z = BZ - lean - 0.030 * math.sin(math.pi * f) + (0.008 if front else -0.008)
        return (x, y + (tall / 2 if top else -tall / 2) + (0.012 * math.sin(math.pi * f) if top else 0.0), z)
    for i in range(seg):
        for pts, want in (([at(i, 1, 0), at(i + 1, 1, 0), at(i + 1, 1, 1), at(i, 1, 1)], (0, 0, 1)), ([at(i, 0, 0), at(i + 1, 0, 0), at(i + 1, 0, 1), at(i, 0, 1)], (0, 0, -1)),
                          ([at(i, 1, 1), at(i + 1, 1, 1), at(i + 1, 0, 1), at(i, 0, 1)], (0, 1, 0)), ([at(i, 1, 0), at(i + 1, 1, 0), at(i + 1, 0, 0), at(i, 0, 0)], (0, -1, 0))):
            flat = abs(want[1]) > 0.5
            c.face(pts, want, [c.place_uv(WOOD, p[0], (p[2] - BZ + 0.12) if flat else (p[1] - y + tall), 0.016 if flat else tall * 2, shift) for p in pts], t, smooth=not flat)

finish(c, "dining_chair", MAT)
