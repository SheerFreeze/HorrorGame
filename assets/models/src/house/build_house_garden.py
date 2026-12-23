"""Builds the beds along the back of the house and the two side walls behind the porch: a low curb, mulch and bushes.
Run build_house_walls.py first (it makes the leaves' pictures), then:
    blender --background --factory-startup --python build_house_garden.py
Writes house_garden.blend next to this file and ../../house/house_garden.glb. It goes in the game at 0,0,0.
Looks only: nothing here is solid. The list BEDS says where the beds are; bushes are spread along them by themselves,
low ones under windows. Windows and the back door are read from the floor scenes."""
import bpy, bmesh, os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
DEEP = 1.5                 # how far a bed comes out from the wall
WALL = PROUD + 0.02        # where a bed starts, just clear of the board along the wall's bottom
CURB_W, CURB_TOP = 0.13, 0.11
MULCH_Y = 0.045
PORCH_BACK = 7.3152 - 0.03 # the side beds stop where the porch floor begins
# Each bed: side of the house, from and to along that wall (metres), and whether each end has a curb across it.
BEDS = [("back", -DEEP - WALL, 18.45, True, True), ("back", 21.05, LX + DEEP + WALL, True, True),
        ("left", WALL, PORCH_BACK, False, True), ("right", WALL, PORCH_BACK, False, True)]
holes = openings()
rng = np.random.default_rng(88)


# ---------------------------------------------------------------- pictures
def mulch_textures():
    """Bark chips, one metre square."""
    r = np.random.default_rng(71); s = 1024
    y, x = np.mgrid[0:s, 0:s] / s
    chips = np.zeros((s, s)); edge = np.zeros((s, s))
    for cells, weight in ((38, 1.0), (61, 0.6)):                    # two sizes of chip laid over each other
        wx = (x + 0.035 * (fbm(s, 6, 3, r) - 0.5) * 4) * cells; wy = (y + 0.035 * (fbm(s, 6, 3, r) - 0.5) * 4) * cells * 0.45
        grid = r.random((cells, cells))
        cell = grid[np.floor(wy).astype(int) % cells, np.floor(wx).astype(int) % cells]
        fx, fy = wx % 1.0, wy % 1.0
        rim = 1 - step(np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)), 0.0, 0.16)
        chips += cell * weight; edge = np.maximum(edge, rim * weight)
    chips = unit(chips); fibre = smear(fbm(s, 256, 2, r), 1, 120, 12)
    colour = np.array([0.20, 0.12, 0.07])[None, None, :] * (0.45 + 0.9 * chips)[..., None] * (0.8 + 0.4 * fibre)[..., None] * (1 - 0.55 * edge)[..., None]
    height = chips - 0.8 * edge + 0.1 * fibre
    return (make_image("garden_mulch_color", np.clip(colour, 0, 1)), make_image("garden_mulch_orm", orm_from(0.9 + 0 * chips), "Non-Color"),
            make_image("garden_mulch_normal", normal_from(height, 3.0), "Non-Color"))


def curb_textures():
    """Cast concrete edging, one metre square: pitted, with a little moss."""
    r = np.random.default_rng(72); s = 1024
    cloud = fbm(s, 5, 5, r); grit = fbm(s, 200, 2, r)
    pits = step(fbm(s, 90, 2, r), 0.66, 0.74)
    moss = step(fbm(s, 9, 4, r), 0.60 - 0.2 * WEAR, 0.72 - 0.2 * WEAR)
    colour = np.array([0.42, 0.41, 0.38])[None, None, :] * (0.8 + 0.3 * cloud + 0.12 * grit - 0.35 * pits)[..., None]
    colour = colour * (1 - moss[..., None]) + np.array([0.13, 0.19, 0.08])[None, None, :] * (0.6 + 0.8 * grit)[..., None] * moss[..., None]
    height = 0.3 * grit - pits + 0.4 * moss
    return (make_image("garden_curb_color", np.clip(colour, 0, 1)), make_image("garden_curb_orm", orm_from(0.86 + 0 * cloud), "Non-Color"),
            make_image("garden_curb_normal", normal_from(height, 2.0), "Non-Color"))


MULCH = material("garden_mulch_vcol", *mulch_textures())
CURB = material("garden_curb_vcol", *curb_textures())
LEAF = material("garden_leaf_vcol", *load_images("house_vine"))
mulch, curb, bushes = Part(), Part(), Part()


def bed_point(side, u, d, y):
    """A point in a bed: u along the wall, d out from the wall's middle line."""
    return place(side, u, y, d)


# ---------------------------------------------------------------- curbs and mulch
def grey(p):
    low = math.exp(-max(p[1] - BOTTOM, 0) / 0.05)
    return (1 - 0.3 * low, 1 - 0.27 * low, 1 - 0.33 * low)


for side, u0, u1, cap0, cap1 in BEDS:
    d0, d1 = WALL, WALL + DEEP
    # the curb along the outside, and across the ends that have one
    curb.box(bed_point(side, u0, d1 - CURB_W, BOTTOM - 0.05), bed_point(side, u1, d1, CURB_TOP), grey)
    for cap, a, b in ((cap0, u0, u0 + CURB_W), (cap1, u1 - CURB_W, u1)):
        if cap:
            curb.box(bed_point(side, a, d0, BOTTOM - 0.05), bed_point(side, b, d1 - CURB_W, CURB_TOP), grey)
    # the mulch, cut small and heaped a little toward the middle
    nu = max(1, round((u1 - u0) / 0.5)); nd = 4
    def top(i, j):
        u = u0 + (u1 - u0) * i / nu; d = d0 + (d1 - CURB_W - d0) * j / nd
        heap = 0.05 * math.sin(math.pi * j / nd) + 0.012 * math.sin(u * 3.1 + j) + 0.01 * math.sin(u * 7.7 + j * 2.3)
        return u, d, MULCH_Y + heap
    for i in range(nu):
        for j in range(nd):
            c = [top(i, j), top(i + 1, j), top(i + 1, j + 1), top(i, j + 1)]
            tone = [0.75 + 0.25 * math.sin(u * 1.7 + d * 4.1) ** 2 for u, d, y in c]
            mulch.face([bed_point(side, u, d, y) for u, d, y in c], (0, 1, 0), [(u, d) for u, d, y in c], [(t, t * 0.97, t * 0.93) for t in tone])

# ---------------------------------------------------------------- bushes
# kind: (height from, to), (width from, to), leaf size, colour
KINDS = {"round": ((0.55, 0.85), (0.8, 1.15), 0.055, (0.55, 0.80, 0.45)), "tall": ((1.2, 1.9), (0.8, 1.2), 0.075, (0.62, 0.78, 0.50)),
         "low": ((0.35, 0.55), (1.0, 1.5), 0.065, (0.80, 0.92, 0.50))}
KITE = [(0.0, 0.0), (0.5, 0.4), (0.0, 1.0), (-0.5, 0.4)]
bush_count = 0


def bush(centre, kind):
    """A lumpy green body with leaves standing off it all over."""
    global bush_count
    (h0, h1), (w0, w1), leaf_size, base = KINDS[kind]
    high, wide = rng.uniform(h0, h1), rng.uniform(w0, w1)
    hue = np.array(base) * rng.uniform(0.85, 1.1)
    lumps = [(rng.uniform(0, math.tau), rng.uniform(-0.6, 0.9), rng.uniform(0.08, 0.22)) for _ in range(7)]
    turn = rng.uniform(0, math.tau)

    def surface(lon, lat):
        """A point on the body and the way out from it there. lat from -0.35 (tucked under) to 1 (the top)."""
        up = math.sin(lat * math.pi / 2); flat = math.cos(lat * math.pi / 2)
        swell = 1.0 + sum(a * math.exp(-((math.atan2(math.sin(lon - l), math.cos(lon - l))) ** 2 + (up - m) ** 2) / 0.25) for l, m, a in lumps)
        n = (flat * math.cos(lon + turn), up, flat * math.sin(lon + turn))
        p = (centre[0] + n[0] * wide / 2 * swell, BOTTOM + high * (0.42 + 0.58 * up * swell), centre[2] + n[2] * wide / 2 * swell)
        return p, n

    def shade(p, light=1.0):
        t = min(1.0, max(0.0, (p[1] - BOTTOM) / high))
        k = (0.72 + 0.28 * t) * light
        return tuple(min(1.0, (0.45 + 0.55 * h / max(hue)) * k) for h in hue)      # light: the leaf's own picture is dark already

    seg, rings = 12, 6
    for i in range(seg):
        for j in range(rings):
            a0, a1 = math.tau * i / seg, math.tau * (i + 1) / seg
            l0, l1 = -0.35 + 1.35 * j / rings, -0.35 + 1.35 * (j + 1) / rings
            corners = [surface(a0, l0), surface(a1, l0), surface(a1, l1), surface(a0, l1)]
            want = tuple(sum(c[1][k] for c in corners) for k in range(3))
            pts = [c[0] for c in corners]
            if j == rings - 1:                                       # the top ring closes to a point
                pts = pts[:3]
            bushes.face(pts, want, [(0.70 + 0.12 * (k % 2), 0.05 + 0.12 * (k // 2)) for k in range(len(pts))], [tuple(q * w for q, w in zip(shade(p, 0.8), (0.55, 1.0, 0.5))) for p in pts], smooth=True)
    for _ in range(int(420 * wide * (high + 0.4) / 1.2)):
        p, n = surface(rng.uniform(0, math.tau), rng.uniform(-0.25, 1.0))
        t = np.cross(n, (0.3, 1.0, 0.2)); t = t / (np.linalg.norm(t) or 1.0); b = np.cross(n, t)
        ang = rng.uniform(0, math.tau); along = t * math.cos(ang) + b * math.sin(ang); across = np.cross(n, along)
        lift = rng.uniform(0.25, 0.8); size = leaf_size * rng.uniform(1.1, 2.0)
        start = np.array(p) + np.array(n) * rng.uniform(-0.01, 0.05)
        pts = [tuple(start + across * a * size + (along * (1 - lift * 0.5) + np.array(n) * lift) * c * size * 1.3) for a, c in KITE]
        dead = rng.random() < 0.03 + 0.3 * WEAR
        tint = (0.55, 0.42, 0.22) if dead else shade(p, rng.uniform(0.8, 1.25))
        bushes.face(pts, n, [(0.02 + 0.46 * (a + 0.5), 0.02 + 0.96 * c) for a, c in KITE], tint)
    bush_count += 1


for side, u0, u1, cap0, cap1 in BEDS:
    u = u0 + rng.uniform(0.7, 1.2)
    while u < u1 - 0.7:
        under_window = any(o[0] - 0.5 < u < o[1] + 0.5 and o[2] < 2.0 and not o[4] for o in holes[side])
        kind = "low" if under_window and rng.random() < 0.5 else ("round" if under_window or rng.random() < 0.55 else "tall")
        d = WALL + DEEP * rng.uniform(0.42, 0.6)
        bush(bed_point(side, u, d, 0.0), kind)
        u += rng.uniform(1.5, 3.2) * (1.25 if kind != "tall" else 1.0)
print("BUSHES", bush_count)

bmesh.ops.remove_doubles(bushes.bm, verts=bushes.bm.verts[:], dist=1e-5)      # so the bodies shade round
parts = [curb.done("GardenCurb", CURB), mulch.done("GardenMulch", MULCH), bushes.done("GardenBushes", LEAF, auto_smooth=70)]
save_and_export("house_garden", "house_garden", parts, [CURB, MULCH, LEAF])
