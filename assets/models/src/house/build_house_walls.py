"""Builds the outside of the house's walls: lap siding on all four sides and the three gable ends, and the trim:
window and door surrounds, sills, the window sashes, corner boards, the board along the bottom and the one under the eaves.
Also the ivy that grows up the walls (the list VINES says where).
Run build_porch.py first (it makes the white paint's pictures), then:
    blender --background --factory-startup --python build_house_walls.py
Writes house_walls.blend next to this file and ../../house/house_walls.glb.

It is a skin over the gray-box walls, which stay for walking into and for the inside. Where the windows and outside
doors are is read from scenes/levels/house/ground_floor.tscn and upper_floor.tscn, so after a window moves there,
build again. The walls' own measures are in house_lib.py, under "the house's measures". It goes in the game at 0,0,0."""
import bpy, os, re, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house_lib import *

AGE = 0.5      # how far the paint has gone toward the style board's grey, flaking clapboard: 0 fresh, 1 bare
FLAKING = (0.1, 0.25, 0.5, 0.8, 1.0, 1.3, 1.7, 2.4)   # each strip of the picture against the average
DIRT = 0.7     # dirtier than house_lib's: the board's walls are streaked

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- pictures
def siding_textures():
    """Painted lap siding: 32 boards up the picture (3.68 m), 7.36 m across, so the wall can pick its boards from many. Each board leans out at its lower edge."""
    rng = np.random.default_rng(41); s = 2048
    course = (np.arange(s) / s)[:, None] * 32 * np.ones((1, s))
    within = course % 1.0                       # 0 at a board's lower edge, 1 where it goes under the next one up
    row = np.floor(course).astype(int)
    grain = smear(fbm(s, 256, 2, rng), 1, 300, 30)
    cloud = fbm(s, 4, 4, rng)
    shadow = step(within, 0.88, 1.0)            # under the lip of the board above
    lip = 1 - step(within, 0.0, 0.05)
    tone = (0.95 - 0.16 * AGE + (0.07 + 0.12 * AGE) * rng.random(32))[row]                                   # no two boards quite alike
    across = (np.arange(s) / s)[None, :] * np.ones((s, 1))
    joint = 1 - step(np.abs(((across - rng.random(32)[row]) + 0.5) % 1.0 - 0.5), 0.00015, 0.00055)    # a butt joint
    joint = joint * (rng.random(32) < 0.6)[row]                                  # on some boards only
    runs = step(smear(fbm(s, 32, 2, rng), 0, 420, 20), 0.55, 0.70)              # dirt carried down by rain
    chalk = step(fbm(s, 6, 4, rng), 0.35, 0.75)                                 # paint worn thin: the grey of the wood comes through
    paint = (np.array([0.76, 0.75, 0.70]) * (1 - 0.5 * AGE) + np.array([0.60, 0.62, 0.61]) * 0.5 * AGE)[None, None, :] * (1 - 0.44 * AGE)   # old paint is grey, not white: a lamp must not wash it out * (tone * (0.94 + 0.06 * cloud) * (1 - 0.42 * shadow) * (1 + 0.05 * lip) * (1 - 0.5 * joint))[..., None]
    paint = paint * (1 - 0.14 * AGE * chalk * (0.6 + 0.8 * grain))[..., None]
    paint = paint * (1 - (0.04 + 0.16 * WEAR + 0.18 * AGE) * runs[..., None] * np.array([0.6, 0.8, 1.0]))
    flake = 0.45 * fbm(s, 9, 6, rng) + 0.20 * fbm(s, 40, 3, rng) + 0.35 * smear(fbm(s, 12, 3, rng), 1, 240, 10)
    # How much has lost its paint differs down the picture: its eight strips of four boards go from hardly any to a lot,
    # and the wall takes sheltered strips for sheltered places (boards() below).
    order = np.empty(flake.size); order[np.argsort(flake, axis=None)] = np.arange(flake.size) / flake.size
    order = order.reshape(flake.shape)
    bare = (0.005 + 0.065 * AGE + 0.35 * WEAR) * np.array(FLAKING)[row // 4]
    peel = step(order, 1 - bare, 1 - bare * 0.9)
    peel = peel * (0.75 + 0.25 * step(within, 0.0, 0.5))                        # flakes start at a board's lower edge
    wood = (np.array([0.25, 0.22, 0.19]) * (1 - AGE) + np.array([0.52, 0.52, 0.50]) * AGE)[None, None, :]   # old bare wood goes silver * (0.55 + 0.9 * grain)[..., None]
    colour = paint * (1 - peel[..., None]) + wood * peel[..., None]
    height = (1 - within) * 1.0 - 0.5 * joint + 0.04 * grain - 0.15 * peel
    rough = 0.50 + 0.14 * AGE * chalk + 0.10 * cloud + 0.36 * peel + 0.15 * shadow
    return (make_image("house_siding_color", np.clip(colour, 0, 1)), make_image("house_siding_orm", orm_from(rough), "Non-Color"),
            make_image("house_siding_normal", normal_from(height, 1.6), "Non-Color"))


SIDING = material("house_siding_vcol", *siding_textures())
TRIM = material("house_trim_vcol", *load_images("porch_paint"))


def dirt(point):
    """Rain splashes the bottom of the wall; it is a little darker up under the eaves."""
    y = point[1]
    low = math.exp(-max(y - BOTTOM, 0.0) / 0.35)
    shade = (1 - (0.16 + 0.34 * WEAR) * low) * (1 - 0.10 * min(1.0, max(0.0, (y - 7.6) / 0.9)))
    g = min(1.0, low * (0.4 + 0.8 * WEAR))
    return (shade * (1 - 0.20 * g), shade * (1 - 0.17 * g), shade * (1 - 0.36 * g))


# ---------------------------------------------------------------- the siding
siding = Part()
holes = openings()
U_TILE, V_TILE = 7.36, 3.68
STRIP = 0.46                       # four boards: each strip of wall takes its own four boards from the picture


def lattice(seed, cells):
    """Soft blotches: a grid of random numbers read smoothly. Returns f(a, b) for a and b in grid cells."""
    grid = np.random.default_rng(seed).random((cells, cells))

    def at(a, b):
        i, j = int(math.floor(a)), int(math.floor(b)); fa, fb = a - i, b - j
        fa, fb = fa * fa * (3 - 2 * fa), fb * fb * (3 - 2 * fb)
        g = lambda x, y: grid[x % cells, y % cells]
        return (g(i, j) * (1 - fa) + g(i + 1, j) * fa) * (1 - fb) + (g(i, j + 1) * (1 - fa) + g(i + 1, j + 1) * fa) * fb
    return at


def grime(side, cut):
    """The dirt painted into a side: blotches, long runs down the wall, streaks under the sills' ends, the splash at
    the bottom and the damp under the eaves."""
    seed = list(SIDES).index(side)
    blotch, runs, fine = lattice(100 + seed, 64), lattice(200 + seed, 256), lattice(300 + seed, 128)
    worn, worn_fine = lattice(400 + seed, 64), lattice(450 + seed, 128)
    eave_deep, eave_much, drip, drip_long = lattice(500 + seed, 64), lattice(550 + seed, 64), lattice(600 + seed, 256), lattice(650 + seed, 256)
    sills = [(e, o[2]) for o in cut if not o[4] for e in (o[0] - CASING, o[1] + CASING)]

    def at(u, y, under=None):
        """under: how far below the roof's edge the point is (a gable's edge slopes)."""
        under = max(0.0, TOP - y if under is None else under)
        d = 0.30 * max(0.0, blotch(u / 3.1, y / 2.3) - 0.35) / 0.65                 # big soft patches
        d += 0.30 * max(0.0, runs(u / 0.35, y / 9.0) - 0.55) / 0.45                 # runs: narrow across, long down
        d += 0.10 * fine(u / 1.5, y / 1.1)
        for su, sy in sills:                                                        # water off the ends of a sill
            if y < sy and abs(u - su) < 0.5:
                d += 0.55 * math.exp(-abs(u - su) / 0.10) * math.exp(-(sy - y) / 1.1)
        low = math.exp(-max(y - BOTTOM, 0.0) / 0.45)
        # damp under the roof: a band that is deep in one place and hardly there in the next, and dark runs that start at
        # the roof's edge and trail down, some short and some a third of the way down the wall
        damp = (0.25 + 0.75 * eave_much(u / 1.7, 0.0)) * math.exp(-under / (0.25 + 1.5 * eave_deep(u / 2.9, 0.0)))
        run = max(0.0, drip(u / 0.55, 0.0) - 0.55) / 0.45
        damp += 1.3 * run * math.exp(-under / (0.6 + 3.2 * drip_long(u / 0.55, 0.0)))
        d += 0.75 * low + 0.70 * min(1.0, damp)
        d = min(1.0, d * (DIRT + 0.8 * WEAR))
        green = min(1.0, low * 1.2 + 0.25 * d)
        shade = 1 - 0.62 * d
        # paint worn thin in big uneven patches, no two alike along the wall, so the picture's repeat does not show
        thin = max(0.0, min(1.0, (0.7 * worn(u / 3.4, y / 2.2) + 0.3 * worn_fine(u / 1.7, y / 1.3) - 0.38) / 0.40))
        thin = thin * thin * (3 - 2 * thin)
        shade *= 1 - 0.24 * AGE * thin
        return (shade * (1 - 0.16 * green), shade * (1 - 0.10 * green), shade * (1 - 0.34 * green))
    return at


def boards(seed, side, gable=False):
    """Where each strip of four boards finds itself in the picture: one of its eight strips, slid along by any amount.
    The picture's strips flake more the higher their number, so a strip the rain never reaches (under the porch roof)
    takes a low one and a strip under the eaves a high one. Returns f(u, y, strip)."""
    pick = np.random.default_rng(seed)
    slide = pick.random(64)

    def weather(k):
        y = (k + 0.5) * STRIP
        if gable:
            return 0.65
        if side != "back" and y < 4.95:
            return 0.08
        return 0.9 if TOP - y < 1.4 else 0.55 if side == "back" else 0.45
    which = [int(min(7, max(0, round(weather(k) * 7 + pick.uniform(-1.6, 1.6))))) for k in range(64)]
    return lambda u, y, k: (u / U_TILE + slide[k % 64], (y / STRIP - k + which[k % 64]) / 8.0)


def split(edges, most):
    """The same edges with more put between, so no piece is wider than most."""
    out = []
    for a, b in zip(edges, edges[1:]):
        n = max(1, math.ceil((b - a) / most - 1e-6))
        out += [a + (b - a) * i / n for i in range(n)]
    return out + [edges[-1]]


def sheet(side, u0, u1, cut):
    """Siding over a whole side, with the windows and doors left open. Cut small enough to carry the dirt, and each
    band of eight boards is slid along by its own amount so the boards' joints never line up in a pattern."""
    dirt_at = grime(side, cut)
    uv = boards(500 + list(SIDES).index(side), side)
    us = split(sorted({u0, u1} | {e for o in cut for e in o[:2]}), 0.36)
    bands = [STRIP * k for k in range(0, 40) if BOTTOM < STRIP * k < TOP]
    ys = split(sorted({BOTTOM, TOP} | set(bands) | {e for o in cut for e in o[2:4]}), 0.46)
    for ua, ub in zip(us, us[1:]):
        for ya, yb in zip(ys, ys[1:]):
            mu, my = (ua + ub) / 2, (ya + yb) / 2
            if any(o[0] < mu < o[1] and o[2] < my < o[3] for o in cut):
                continue
            k = int(math.floor(my / STRIP)) + 1
            corners = [(ua, ya), (ub, ya), (ub, yb), (ua, yb)]
            siding.face([place(side, u, y, SKIN) for u, y in corners], outward(side),
                        [uv(u, y, k - 1) for u, y in corners], [dirt_at(u, y) for u, y in corners])


def clip(poly, n, c):
    """Keeps the part of a flat shape where n . p <= c."""
    out = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        da, db = n[0] * a[0] + n[1] * a[1] - c, n[0] * b[0] + n[1] * b[1] - c
        if da <= 0:
            out.append(a)
        if (da < 0) != (db < 0) and abs(da - db) > 1e-12:
            t = da / (da - db); out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def gable(side, u0, u1, top):
    """The triangle of wall under a roof's end."""
    mid = (u0 + u1) / 2
    pts = [place(side, u0, TOP, SKIN), place(side, u1, TOP, SKIN), place(side, mid, top, SKIN)]
    dirt_at = grime(side, []); half = (u1 - u0) / 2; rise = (top - TOP) / half
    edge = lambda u: top - rise * abs(u - mid)                # the roof's edge above a point
    us = split([u0, mid, u1], 0.36)
    ys = sorted({TOP, top} | {STRIP * k for k in range(0, 60) if TOP < STRIP * k < top}); uv = boards(700 + list(SIDES).index(side), side, True)
    for ua, ub in zip(us, us[1:]):
        for ya, yb in zip(ys, ys[1:]):
            poly = [(ua, ya), (ub, ya), (ub, yb), (ua, yb)]
            poly = clip(poly, (rise, 1.0), top + rise * mid)      # under the right-hand slope
            poly = clip(poly, (-rise, 1.0), top - rise * mid)     # under the left-hand slope
            if len(poly) >= 3:
                siding.face([place(side, u, y, SKIN) for u, y in poly], outward(side), [uv(u, y, int(math.floor((ya + yb) / 2 / STRIP))) for u, y in poly],
                            [dirt_at(u, y, (edge(u) - y) * 0.8) for u, y in poly])


for side, (run, at, out, length) in SIDES.items():
    sheet(side, -SKIN, length + SKIN, holes[side])
gable("left", -SKIN, LZ + SKIN, RIDGE + SKIN * 6.5 / 16.0934)
gable("right", -SKIN, LZ + SKIN, RIDGE + SKIN * 6.5 / 16.0934)
gable("front", FRONT_GABLE[0], FRONT_GABLE[1], FRONT_GABLE[2])
siding_obj = siding.done("HouseSiding", SIDING)

# ---------------------------------------------------------------- the trim
trim = Part()
E = 0.004           # trim faces stand this far into an opening, so they never lie in the gray-box wall's own faces


def board(side, u0, u1, y0, y1, d0, d1, skip=()):
    a, b = place(side, u0, y0, d0), place(side, u1, y1, d1)
    trim.box(a, b, dirt, skip)


for side, (run, at, out, length) in SIDES.items():
    doors = []
    for u0, u1, y0, y1, door in holes[side]:
        # the boards round it, the head one wider with a cap that throws the rain off
        board(side, u0 - CASING, u0 + E, y0, y1, SKIN - 0.01, PROUD)
        board(side, u1 - E, u1 + CASING, y0, y1, SKIN - 0.01, PROUD)
        board(side, u0 - CASING - 0.02, u1 + CASING + 0.02, y1 - E, y1 + 0.14, SKIN - 0.01, PROUD + 0.005)
        board(side, u0 - CASING - 0.05, u1 + CASING + 0.05, y1 + 0.14, y1 + 0.165, SKIN - 0.01, PROUD + 0.035)
        # the sides of the opening itself, from the siding back to the glass
        board(side, u0 - 0.02, u0 + E, y0, y1, 0.02, SKIN)
        board(side, u1 - E, u1 + 0.02, y0, y1, 0.02, SKIN)
        board(side, u0, u1, y1 - E, y1 + 0.02, 0.02, SKIN)
        if door:
            doors.append((u0 - CASING, u1 + CASING))
            continue
        # the sill, sticking out, and the board under it
        board(side, u0 - CASING - 0.03, u1 + CASING + 0.03, y0 - 0.05, y0 + E, 0.02, PROUD + 0.045)
        board(side, u0 - CASING, u1 + CASING, y0 - 0.16, y0 - 0.05, SKIN - 0.01, PROUD - 0.008)
        # the sash: a frame at the glass, a rail across the middle where the two halves meet, one bar up each half
        mid_u, mid_y = (u0 + u1) / 2, (y0 + y1) / 2
        board(side, u0 + E, u0 + 0.055, y0 + E, y1 - E, -0.022, 0.022)
        board(side, u1 - 0.055, u1 - E, y0 + E, y1 - E, -0.022, 0.022)
        board(side, u0 + 0.055, u1 - 0.055, y1 - 0.055, y1 - E, -0.022, 0.022)
        board(side, u0 + 0.055, u1 - 0.055, y0 + E, y0 + 0.075, -0.022, 0.022)
        board(side, u0 + 0.055, u1 - 0.055, mid_y - 0.025, mid_y + 0.025, -0.026, 0.026)
        board(side, mid_u - 0.012, mid_u + 0.012, y0 + 0.075, mid_y - 0.025, -0.014, 0.014)
        board(side, mid_u - 0.012, mid_u + 0.012, mid_y + 0.025, y1 - 0.055, -0.014, 0.014)
    # corner boards: the front and back ones wrap the corner, the side ones butt against them
    reach = PROUD if run == "x" else SKIN - 0.01
    board(side, -reach, 0.045, 0.225, 8.27, SKIN - 0.01, PROUD)
    board(side, length - 0.045, length + reach, 0.225, 8.27, SKIN - 0.01, PROUD)
    # the board along the bottom with its cap, broken at the doors
    edges = [-(reach + 0.01)] + [e for d in sorted(doors) for e in d] + [length + reach + 0.01]
    for a, b in zip(edges[0::2], edges[1::2]):
        board(side, a, b, BOTTOM, 0.20, SKIN - 0.01, PROUD + 0.01)
        board(side, a, b, 0.20, 0.225, SKIN - 0.01, PROUD + 0.03)
    # the board under the eaves
    board(side, -(reach + 0.005), length + reach + 0.005, 8.27, 8.52, SKIN - 0.01, PROUD + 0.005)
trim_obj = trim.done("HouseTrim", TRIM)

# ---------------------------------------------------------------- the vines
# Ivy grown up the walls from the ground: each one starts at a place below and climbs, branching, round the windows.
# (side, metres along the wall, how high it gets, how much it spreads). Add, move or drop lines to change them.
VINES = [("back", 1.2, 7.8, 1.0), ("back", 9.4, 4.2, 0.8), ("back", 22.6, 6.4, 1.0), ("back", 38.2, 3.4, 0.7),
         ("back", 55.9, 8.4, 1.0), ("left", 2.6, 6.6, 1.0), ("left", 5.6, 3.6, 0.7), ("right", 3.2, 7.4, 1.0)]
LEAVES_PER_METRE = 16


def vine_texture():
    """Left half: one ivy leaf's surface with its ribs. Right half: bark."""
    rng = np.random.default_rng(61); s = 512
    y = (np.arange(s) / s)[:, None] * np.ones((1, s)); x = (np.arange(s) / s)[None, :] * np.ones((s, 1))
    lx = x / 0.5 - 0.5                                             # across the leaf, -0.5 to 0.5
    rib = np.maximum(1 - step(np.abs(lx), 0.0, 0.035), 0)
    for k in (0.25, 0.5, 0.72):                                    # side ribs running up and out
        rib = np.maximum(rib, 1 - step(np.abs(y - k - np.abs(lx) * 0.55), 0.0, 0.022))
    cloud = fbm(s, 8, 4, rng)
    leaf = np.array([0.10, 0.21, 0.06])[None, None, :] * (0.75 + 0.5 * cloud)[..., None] * (1 + 0.55 * rib[..., None])
    bark = np.array([0.20, 0.15, 0.10])[None, None, :] * (0.6 + 0.8 * smear(fbm(s, 128, 2, rng), 0, 200, 20))[..., None]
    colour = np.where((x < 0.5)[..., None], leaf, bark)
    height = np.where(x < 0.5, 0.5 * rib + 0.2 * cloud, 0.5 * smear(fbm(s, 128, 2, rng), 0, 200, 20))
    rough = np.where(x < 0.5, 0.42 + 0.2 * cloud, 0.85)
    return (make_image("house_vine_color", np.clip(colour, 0, 1)), make_image("house_vine_orm", orm_from(rough), "Non-Color"),
            make_image("house_vine_normal", normal_from(height, 1.5), "Non-Color"))


VINE = material("house_vine_vcol", *vine_texture())
vines = Part()
LEAF = [(0.0, 0.0), (0.5, 0.25), (0.3, 0.75), (0.0, 1.0), (-0.3, 0.75), (-0.5, 0.25)]      # across, along from the stalk
grow = np.random.default_rng(77)
leaf_count = 0


def off_wall(side, u, y):
    """How far out a stem lies: on the siding, or on the trim where there is some."""
    length = SIDES[side][3]
    on_trim = y < 0.24 or y > 8.25 or u < 0.06 or u > length - 0.06
    return (PROUD + 0.04 if on_trim else SKIN + 0.018)


def leaf(side, u, y, d, size, tint):
    global leaf_count
    turn = math.radians(grow.uniform(-75, 75)); tilt = math.radians(grow.uniform(4, 38)); roll = grow.uniform(-0.3, 0.3)
    du, dy = math.sin(turn), -math.cos(turn)                        # the leaf hangs tip down, turned a little
    au, ay = -dy, du
    pts = []
    for a, b in LEAF:
        a, b = a * size, b * size * 1.15
        pts.append(place(side, u + a * au + b * du * math.cos(tilt), y + a * ay + b * dy * math.cos(tilt), d + b * math.sin(tilt) + a * roll))
    vines.face(pts, outward(side), [(0.02 + 0.46 * (a + 0.5), 0.02 + 0.96 * b) for a, b in LEAF], tint)
    leaf_count += 1


def stem(side, a, b, ra, rb):
    """A three-sided stem from one point to the next; a and b are (u, y, d)."""
    du, dy = b[0] - a[0], b[1] - a[1]; n = math.hypot(du, dy) or 1.0
    pu, py = -dy / n, du / n
    rings = []
    for (u, y, d), r in ((a, ra), (b, rb)):
        rings.append([(u + pu * r * math.cos(t), y + py * r * math.cos(t), d + r * math.sin(t)) for t in (math.radians(90), math.radians(210), math.radians(330))])
    for i in range(3):
        j = (i + 1) % 3
        quad = [rings[0][i], rings[0][j], rings[1][j], rings[1][i]]
        mid = [sum(q[k] for q in quad) / 4 - (a[k] + b[k]) / 2 for k in range(3)]
        want = [p - q for p, q in zip(place(side, mid[0], mid[1], mid[2]), place(side, 0, 0, 0))]
        vines.face([place(side, *q) for q in quad], tuple(want), [(0.6, a[1]), (0.9, a[1]), (0.9, b[1]), (0.6, b[1])], (0.9, 0.9, 0.9))


def climb(side, u, y, angle, left, depth, top, spread, cut):
    """One shoot: wanders upward, drops leaves, throws side shoots, and goes round windows and doors."""
    length = SIDES[side][3]; STEP = 0.10
    radius = max(0.004, 0.013 - 0.003 * depth)
    while left > 0:
        angle = angle * 0.90 + grow.normal(0, 0.16 * spread)
        for attempt in range(6):
            nu, ny = u + math.sin(angle) * STEP, y + math.cos(angle) * STEP
            blocked = any(o[0] - CASING - 0.04 < nu < o[1] + CASING + 0.04 and o[2] - 0.20 < ny < o[3] + 0.20 for o in cut)
            if not blocked:
                break
            angle += math.radians(35) * (1 if grow.random() < 0.5 else -1) * (attempt + 1) / 2
        else:
            return
        if not (-0.02 < nu < length + 0.02) or ny > top or ny < BOTTOM:
            return
        if depth < 2:                                                # only the thicker stems are worth their triangles
            stem(side, (u, y, off_wall(side, u, y)), (nu, ny, off_wall(side, nu, ny)), radius, radius)
        thin = 1.0 + 0.5 * depth
        for _ in range(grow.poisson(LEAVES_PER_METRE * STEP * thin)):
            lu, ly = nu + grow.normal(0, 0.05 + 0.02 * depth), ny + grow.normal(0, 0.04)
            g = grow.uniform(0.55, 1.0); dry = grow.random() < 0.06 + 0.25 * WEAR
            tint = (g * 1.5, g * 1.05, g * 0.5) if dry else (g * grow.uniform(0.8, 1.1), g, g * grow.uniform(0.7, 1.0))
            leaf(side, lu, ly, off_wall(side, lu, ly) + grow.uniform(0.004, 0.03), grow.uniform(0.06, 0.115), tint)
        u, y = nu, ny; left -= STEP
        if depth < 4 and grow.random() < 0.045 * spread:
            climb(side, u, y, angle + math.radians(grow.uniform(25, 75)) * (1 if grow.random() < 0.5 else -1),
                  left * grow.uniform(0.3, 0.65), depth + 1, top, spread, cut)


for side, u, high, spread in VINES:
    for shoot in range(3):                                           # a few shoots from each root
        climb(side, u + grow.normal(0, 0.12), BOTTOM, grow.normal(0, 0.25), (high - BOTTOM) * grow.uniform(0.75, 1.25), 0,
              min(high, TOP - 0.05), spread, holes[side])
print("LEAVES", leaf_count)
vines_obj = vines.done("HouseVines", VINE)

save_and_export("house_walls", "house_walls", [siding_obj, trim_obj, vines_obj], [SIDING, TRIM, VINE])
