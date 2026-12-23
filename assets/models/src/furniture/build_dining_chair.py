"""The dining chair: a farmhouse ladder-back with a woven rush seat. Fits the placeholder
(scenes/props/furniture/dining/dining_chair.tscn): seat 0.61 m square with its top at 0.63, back to 1.32.
Run: blender --background --factory-startup --python build_dining_chair.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
c = Piece(101)
STAIN = (0.52, 0.36, 0.24)          # the tint of the stained wood: a worn mid brown
SEAT_Y, TOP_Y = 0.60, 1.32
FX, FZ, BZ = 0.262, 0.262, -0.262   # legs: half the width, the front, the back
tone = lambda k=0.08: tuple(v * (1 + c.rng.uniform(-k, k)) for v in STAIN)

# front legs: straight, a little thinner at the foot; back posts: one piece from the floor to the top, leaning back above the seat
for sx in (-1, 1):
    c.bar((sx * FX, 0.0, FZ), (sx * FX, SEAT_Y + 0.02, FZ), (0.040, 0.040), (0.052, 0.052), WOOD, tone(), feet=0.35)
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
half, lip, n = 0.292, 0.012, 6
rush = (0.95, 0.90, 0.78); worn = (0.70, 0.64, 0.52)
grid = [[(-half + 2 * half * i / n, SEAT_Y + 0.028 - 0.016 * math.sin(math.pi * i / n) * math.sin(math.pi * j / n), -half + 2 * half * j / n)
         for i in range(n + 1)] for j in range(n + 1)]
for j in range(n):
    for i in range(n):
        pts = [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
        mid = lambda p: 1 - max(abs(p[0]), abs(p[2])) / half
        c.face(pts, (0, 1, 0), [(p[0] / 0.5, RUSH * 0.25 + EDGE + (0.25 - 2 * EDGE) * (p[2] + half) / (2 * half)) for p in pts],
               [tuple(r * (1 - 0.5 * mid(p)) + w * 0.5 * mid(p) for r, w in zip(rush, worn)) for p in pts], smooth=True)
for a, b, want in (((-half, -half), (half, -half), (0, 0, -1)), ((half, half), (-half, half), (0, 0, 1)), ((-half, half), (-half, -half), (-1, 0, 0)), ((half, -half), (half, half), (1, 0, 0))):
    pts = [(a[0], SEAT_Y - 0.03, a[1]), (b[0], SEAT_Y - 0.03, b[1]), (b[0], SEAT_Y + 0.028, b[1]), (a[0], SEAT_Y + 0.028, a[1])]
    c.face(pts, want, [((p[0] + p[2]) / 0.5, RUSH * 0.25 + EDGE + (0.25 - 2 * EDGE) * (0.2 + 0.25 * (p[1] - SEAT_Y + 0.03) / 0.058)) for p in pts], tuple(v * 0.8 for v in rush))
c.face([(-half, SEAT_Y - 0.03, -half), (half, SEAT_Y - 0.03, -half), (half, SEAT_Y - 0.03, half), (-half, SEAT_Y - 0.03, half)], (0, -1, 0),
       [(p[0] / 0.5, RUSH * 0.25 + EDGE + (0.25 - 2 * EDGE) * (p[2] + half) / (2 * half)) for p in
        [(-half, 0, -half), (half, 0, -half), (half, 0, half), (-half, 0, half)]], tuple(v * 0.55 for v in rush))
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
