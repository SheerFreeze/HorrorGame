"""Builds the walkways round the house: flagstones set in the ground.
    blender --background --factory-startup --python build_house_walkways.py
Writes house_walkways.blend next to this file and ../../house/house_walkways.glb. It goes in the game at 0,0,0.
Looks only: the stones lie on the property's ground and are not solid. The two lists below say where the walks are,
as points on the ground (X, Z): PAVED walks are laid close, edge to edge; STEPPING walks are single stones a pace apart.
Where they start and end is taken from the gray-box property (the turnaround, the garage's side door, the service
road) and the porch's openings: if those move, change the points and build again."""
import bpy, os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
TOP_Y, SKIRT_Y = 0.0, -0.04        # the ground's top is -0.02: the stones stand 2 cm proud of it
# name: (points along the middle, width)
PAVED = {"front": ([(30.72, 39.56), (30.72, 46.75)], 1.9),             # porch opening at the front door to the turnaround
         "mudroom": ([(64.42, 27.4), (70.5, 27.4)], 1.5),               # porch opening at the mudroom door to the service road
         "back_landing": ([(19.75, -0.20), (19.75, -2.7)], 2.4)}        # outside the back door, between the two beds
STEPPING = {"garage": [(-25.2, 50.0), (-17.0, 48.6), (-4.0, 44.6), (12.0, 42.9), (24.0, 43.0), (29.7, 43.6)],   # garage side door to the front walk
            "back": [(19.75, -3.1), (26.0, -4.6), (45.0, -4.9), (62.0, -4.6), (72.2, -3.2)]}                    # back landing to the service road
rng = np.random.default_rng(93)


def stone_textures():
    """Split stone, one metre square: layered, a little rust, lichen in spots."""
    r = np.random.default_rng(74); s = 1024
    layers = fbm(s, 5, 6, r); steps = np.floor(layers * 9) / 9
    ridge = step(np.abs((layers * 9) % 1.0 - 0.5), 0.42, 0.5)                # the edge of each split layer
    grit = fbm(s, 180, 2, r); cloud = fbm(s, 3, 4, r)
    rust = step(fbm(s, 7, 4, r), 0.58, 0.75)
    lichen = step(fbm(s, 40, 3, r) * 0.6 + 0.4 * fbm(s, 6, 3, r), 0.63 - 0.1 * WEAR, 0.68 - 0.1 * WEAR)
    colour = np.array([0.50, 0.49, 0.47])[None, None, :] * (0.72 + 0.35 * steps + 0.14 * grit + 0.12 * cloud - 0.25 * ridge)[..., None]
    colour = colour * (1 - 0.35 * rust[..., None] * np.array([0.2, 0.55, 0.9]))
    colour = colour * (1 - lichen[..., None]) + np.array([0.33, 0.37, 0.24])[None, None, :] * (0.7 + 0.5 * grit)[..., None] * lichen[..., None]
    height = steps * 1.2 + 0.15 * grit - 0.3 * ridge
    return (make_image("walk_stone_color", np.clip(colour, 0, 1)), make_image("walk_stone_orm", orm_from(0.78 + 0.1 * cloud), "Non-Color"),
            make_image("walk_stone_normal", normal_from(height, 3.0), "Non-Color"))


STONE = material("walk_stone_vcol", *stone_textures())
walk = Part()
stones = 0


def stone(corners):
    """One flagstone from its corners on the ground (X, Z), in order round it."""
    global stones
    cx = sum(p[0] for p in corners) / len(corners); cz = sum(p[1] for p in corners) / len(corners)
    lean = (rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012)); lift = rng.uniform(-0.008, 0.008)      # none lies quite flat
    tone = rng.uniform(0.84, 1.0); warm = rng.uniform(-0.05, 0.05)
    tint = (tone * (1 + warm), tone, tone * (1 - warm))
    turn = rng.uniform(0, math.tau); ou, ov = rng.random(), rng.random()

    def top(p):
        return (p[0], TOP_Y + lift + (p[0] - cx) * lean[0] + (p[1] - cz) * lean[1], p[1])

    def uv(p):
        a, b = p[0] - cx, p[1] - cz
        return (ou + a * math.cos(turn) - b * math.sin(turn), ov + a * math.sin(turn) + b * math.cos(turn))
    edge = (tint[0] * 0.78, tint[1] * 0.81, tint[2] * 0.72)                    # damp and green at the edge
    centre = (cx, top((cx, cz))[1] + 0.006, cz)
    for a, b in zip(corners, corners[1:] + corners[:1]):
        walk.face([centre, top(a), top(b)], (0, 1, 0), [uv((cx, cz)), uv(a), uv(b)], [tint, edge, edge])
        out = (a[0] + b[0] - 2 * cx, 0, a[1] + b[1] - 2 * cz)
        walk.face([top(a), top(b), (b[0], SKIRT_Y, b[1]), (a[0], SKIRT_Y, a[1])], out, [uv(a), uv(b), uv(b), uv(a)], edge)
    stones += 1


def smooth(points, rounds=3):
    """Rounds a path's corners."""
    pts = [np.array(p, dtype=float) for p in points]
    for _ in range(rounds):
        new = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            new += [a * 0.75 + b * 0.25, a * 0.25 + b * 0.75]
        pts = new + [pts[-1]]
    return pts


def along(points, spacing):
    """Points every spacing metres along a path, each with the way the path runs there."""
    out = []; carry = 0.0
    for a, b in zip(points, points[1:]):
        seg = b - a; length = float(np.linalg.norm(seg))
        if length < 1e-6:
            continue
        d = seg / length; s = carry
        while s < length:
            out.append((a + d * s, d)); s += spacing
        carry = s - length
    return out


for name, (points, width) in PAVED.items():
    a, b = np.array(points[0]), np.array(points[1]); d = (b - a); length = float(np.linalg.norm(d)); d /= length
    side = np.array([-d[1], d[0]])
    rows = max(1, round(length / 0.62)); cols = max(2, round(width / 0.62))
    # a net of corners, each nudged, so no two stones are the same shape; then each stone is drawn in from its corners
    net = [[a + d * (length * i / rows) + side * (width * (j / cols - 0.5)) +
            (np.array([rng.uniform(-0.09, 0.09), rng.uniform(-0.09, 0.09)]) if 0 < j < cols and 0 < i < rows else
             d * (rng.uniform(-0.05, 0.05) if 0 < i < rows else 0) + side * (rng.uniform(-0.05, 0.05) if 0 < j < cols else rng.uniform(-0.04, 0.04)))
            for j in range(cols + 1)] for i in range(rows + 1)]
    for i in range(rows):
        for j in range(cols):
            quad = [net[i][j], net[i][j + 1], net[i + 1][j + 1], net[i + 1][j]]
            mid = sum(quad) / 4
            stone([tuple(mid + (q - mid) * (1 - 0.022 / max(0.15, float(np.linalg.norm(q - mid))))) for q in quad])

for name, points in STEPPING.items():
    for p, d in along(smooth(points), 0.74):
        side = np.array([-d[1], d[0]])
        c = p + side * rng.uniform(-0.07, 0.07)
        turn = rng.uniform(-0.3, 0.3); dd = d * math.cos(turn) + side * math.sin(turn); ss = np.array([-dd[1], dd[0]])
        n = int(rng.integers(5, 8)); long, wide = rng.uniform(0.21, 0.27), rng.uniform(0.27, 0.36)        # wider across the path than along it
        start = rng.uniform(0, math.tau)
        stone([tuple(c + dd * long * math.cos(start + math.tau * k / n) * rng.uniform(0.82, 1.1) + ss * wide * math.sin(start + math.tau * k / n) * rng.uniform(0.82, 1.1)) for k in range(n)])
print("STONES", stones)
save_and_export("house_walkways", "house_walkways", [walk.done("Walkways", STONE)], [STONE])
