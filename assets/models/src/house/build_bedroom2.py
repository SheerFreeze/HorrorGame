"""Builds the inside of the bedroom the player wakes in (Bedroom2, upstairs at the back): old wallpaper on its walls, plaster on its
ceiling, a plank floor, and the painted wood: skirting, a rail under the ceiling, and the boards round the two doors and
the window. A skin over the gray-box (scenes/levels/house/upper_floor.tscn), which stays for collision. Looks only.
Run: blender --background --factory-startup --python build_bedroom2.py [-- --rotten]
Makes bedroom2.blend here and assets/models/house/bedroom2.glb. Points are written as in Godot (X, Y up, Z)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- the room, from the gray-box
# Walls' middle lines: X 7.32 to 17.56, Z 0 to 10.24, with the closet taking the corner up to X 10.24, Z 3.66.
X0, X1, Z0, Z1 = 7.32 + HALF, 17.56 - HALF, 0.0 + HALF, 10.24 - HALF
CX, CZ = 10.24 + HALF, 3.66 + HALF            # the closet's two walls, on the room's side
Y0, Y1 = 4.8, 8.4                             # floor and ceiling
OFF = 0.008                                   # the plaster stands this far in front of the gray-box wall
LIFT = 0.006                                  # and the planks this far over the slab
WINDOW = (13.9 - 0.8001, 13.9 + 0.8001, 5.7, 7.7)        # in the back wall
HALL_DOOR = (8.41 - 0.6858, 8.41 + 0.6858, Y0, 7.3)      # in the right wall, along Z
CLOSET_DOOR = (8.78 - 0.5715, 8.78 + 0.5715, Y0, 7.1)    # in the closet's front wall
# run: the axis the wall runs along; at: where it stands; from, to along it; facing: which way the room is; openings
WALLS = [("x", Z0, CX, X1, 1, [WINDOW]), ("z", X1, Z0, Z1, -1, [HALL_DOOR]), ("x", Z1, X0, X1, -1, []),
         ("z", X0, CZ, Z1, 1, []), ("x", CZ, X0, CX + OFF, 1, [CLOSET_DOOR]), ("z", CX, Z0, CZ + OFF, 1, [])]     # these two meet at an outside corner


# ---------------------------------------------------------------- pictures
def plaster_textures():
    """Old painted plaster, 2.4 m a side: nearly plain, with the trowel's soft unevenness and a fine grain."""
    rng = np.random.default_rng(71); s = 1024
    cloud = fbm(s, 5, 4, rng); grain = fbm(s, 128, 3, rng); trowel = smear(fbm(s, 24, 3, rng), 1, 90, 12)
    tone = 0.95 + 0.05 * cloud + 0.02 * (grain - 0.5) + 0.02 * (trowel - 0.5)
    colour = np.array([0.70, 0.66, 0.56])[None, None, :] * tone[..., None]
    crack = step(np.abs(fbm(s, 7, 5, rng) - 0.5), 0.0, 0.004 + 0.004 * WEAR)          # hairlines, few when fresh
    crack = (1 - crack) * step(fbm(s, 3, 2, rng), 0.62 - 0.4 * WEAR, 0.70 - 0.4 * WEAR)
    colour = colour * (1 - 0.45 * crack[..., None])
    height = 0.25 * trowel + 0.08 * grain - 0.6 * crack
    rough = 0.78 + 0.08 * cloud
    return (make_image("room_plaster_color", np.clip(colour, 0, 1)), make_image("room_plaster_orm", orm_from(rough), "Non-Color"),
            make_image("room_plaster_normal", normal_from(height, 1.2), "Non-Color"))


def wallpaper_textures():
    """Old wallpaper, one roll wide (0.53 m) twice over: faded roses a hand wide with two leaves each, in columns with a thin
    line between, every other column half a step down. The print has rubbed thin in places."""
    rng = np.random.default_rng(74); s = 1024
    y, x = np.mgrid[0:s, 0:s] / s
    gx = x * 4; column = np.floor(gx); gy = y * 4 + 0.5 * (column % 2)
    fx, fy = gx % 1.0 - 0.5, gy % 1.0 - 0.5
    r, turn = np.hypot(fx, fy), np.arctan2(fy, fx)
    rose = 1 - step(r - 0.15 * (0.72 + 0.28 * np.cos(5 * turn + 0.6)), -0.012, 0.012)
    heart = 1 - step(r, 0.03, 0.05)
    leaf = np.zeros_like(r)
    for ox, oy, lean in ((-0.24, -0.20, 0.7), (0.24, -0.20, -0.7)):
        a, b = (fx - ox) * math.cos(lean) + (fy - oy) * math.sin(lean), -(fx - ox) * math.sin(lean) + (fy - oy) * math.cos(lean)
        leaf = np.maximum(leaf, 1 - step(np.hypot(a / 0.11, b / 0.045), 0.85, 1.0))
    line = 1 - step(np.abs(np.abs(fx) - 0.5), 0.004, 0.009)
    rubbed = 0.62 + 0.38 * fbm(s, 6, 4, rng)                                       # how much of the print is left
    fibre = fbm(s, 200, 2, rng); cloud = fbm(s, 4, 3, rng)
    ground = np.array([0.60, 0.57, 0.44])[None, None, :] * (0.95 + 0.05 * cloud + 0.03 * (fibre - 0.5))[..., None]
    colour = ground
    for mask, ink, much in ((leaf, (0.24, 0.31, 0.19), 0.85), (rose, (0.45, 0.18, 0.18), 0.88), (heart, (0.66, 0.52, 0.24), 0.9), (line, (0.36, 0.36, 0.24), 0.6)):
        k = (mask * much * rubbed)[..., None]
        colour = colour * (1 - k) + np.array(ink)[None, None, :] * k
    seam = 1 - step(np.minimum((x * 2) % 1.0, 1 - (x * 2) % 1.0), 0.0008, 0.0025)
    colour = colour * (1 - 0.18 * seam[..., None])
    height = 0.05 * fibre - 0.5 * seam + 0.03 * (rose + leaf)
    rough = 0.82 + 0.06 * cloud
    return (make_image("room_wallpaper_color", np.clip(colour, 0, 1)), make_image("room_wallpaper_orm", orm_from(rough), "Non-Color"),
            make_image("room_wallpaper_normal", normal_from(height, 1.0), "Non-Color"))


def paint_textures():
    """Indoor gloss paint on wood, 1 m a side: brush strokes along the board and the odd knock, no weather."""
    rng = np.random.default_rng(75); s = 512
    brush = smear(fbm(s, 160, 2, rng), 1, 200, 20); cloud = fbm(s, 4, 3, rng)
    knock = step(fbm(s, 24, 3, rng), 0.93 - 0.3 * WEAR, 0.96 - 0.3 * WEAR)
    colour = np.array([0.80, 0.78, 0.70])[None, None, :] * (0.95 + 0.05 * cloud + 0.03 * (brush - 0.5))[..., None]
    colour = colour * (1 - 0.35 * knock[..., None])
    return (make_image("room_paint_color", np.clip(colour, 0, 1)), make_image("room_paint_orm", orm_from(0.34 + 0.10 * cloud + 0.3 * knock), "Non-Color"),
            make_image("room_paint_normal", normal_from(0.06 * brush - 0.3 * knock, 1.0), "Non-Color"))


def floor_textures():
    """Wide dark planks, eight across the picture (1.44 m), 2.88 m along. Old varnish, worn dull in places."""
    rng = np.random.default_rng(72); s = 1024
    across = (np.arange(s) / s)[:, None] * 8 * np.ones((1, s))
    within = across % 1.0; row = np.floor(across).astype(int)
    along = (np.arange(s) / s)[None, :] * np.ones((s, 1))
    grain = smear(fbm(s, 200, 2, rng), 1, 360, 36); figure = smear(fbm(s, 14, 4, rng), 1, 160, 16)
    gap = 1 - step(np.minimum(within, 1 - within), 0.0, 0.035)
    joint = 1 - step(np.abs(((along - rng.random(8)[row]) + 0.5) % 1.0 - 0.5), 0.0006, 0.0022)
    tone = (0.80 + 0.35 * rng.random(8))[row]
    worn = step(fbm(s, 5, 4, rng), 0.45, 0.8)                                       # varnish gone dull and pale
    wood = np.array([0.30, 0.185, 0.105])[None, None, :] * (tone * (0.70 + 0.40 * grain + 0.25 * figure))[..., None]
    wood = wood * (1 + (0.04 + 0.5 * WEAR ** 2) * worn[..., None] * np.array([1.0, 1.05, 1.15]))
    colour = wood * (1 - 0.8 * np.maximum(gap, joint))[..., None]
    height = 0.10 * grain - 1.0 * np.maximum(gap, joint)
    rough = 0.40 + (0.10 + 0.2 * WEAR) * worn + 0.10 * grain + 0.3 * np.maximum(gap, joint)
    return (make_image("room_floor_color", np.clip(colour, 0, 1)), make_image("room_floor_orm", orm_from(rough), "Non-Color"),
            make_image("room_floor_normal", normal_from(height, 1.4), "Non-Color"))


PLASTER = material("room_plaster_vcol", *plaster_textures())
FLOOR = material("room_floor_vcol", *floor_textures())
WALLPAPER = material("room_wallpaper_vcol", *wallpaper_textures())
TRIM = material("room_paint_vcol", *paint_textures())


def lattice(seed, cells):
    """Soft blotches: a grid of random numbers read smoothly. Returns f(a, b) for a and b in grid cells."""
    grid = np.random.default_rng(seed).random((cells, cells))

    def at(a, b):
        i, j = int(math.floor(a)), int(math.floor(b)); fa, fb = a - i, b - j
        fa, fb = fa * fa * (3 - 2 * fa), fb * fb * (3 - 2 * fb)
        g = lambda x, y: grid[x % cells, y % cells]
        return (g(i, j) * (1 - fa) + g(i + 1, j) * fa) * (1 - fb) + (g(i, j + 1) * (1 - fa) + g(i + 1, j + 1) * fa) * fb
    return at


def split(edges, most):
    out = []
    for a, b in zip(edges, edges[1:]):
        n = max(1, math.ceil((b - a) / most - 1e-6))
        out += [a + (b - a) * i / n for i in range(n)]
    return out + [edges[-1]]


def point(run, at, u, y, d=0.0, facing=1):
    """A point on a wall: u along it, y up, d metres into the room."""
    return (u, y, at + facing * d) if run == "x" else (at + facing * d, y, u)


# ---------------------------------------------------------------- wallpaper on the walls, plaster on the ceiling
plaster = Part(); paper = Part()
for n, (run, at, a, b, facing, cuts) in enumerate(WALLS):
    blotch, damp_at = lattice(900 + n, 32), lattice(950 + n, 32)

    def shade(u, y):
        """Faintly uneven: a little yellowed up under the ceiling, a little grubby low down and round a door."""
        d = 0.10 * max(0.0, blotch(u / 2.1, y / 1.6) - 0.4) / 0.6
        d += (0.16 + 0.25 * WEAR) * damp_at(u / 1.9, 0.0) * math.exp(-(Y1 - y) / (0.3 + 0.9 * damp_at(u / 2.7, 3.0)))
        d += 0.06 * math.exp(-(y - Y0) / 0.5)
        for c in cuts:
            if c[2] <= Y0 + 0.01:                         # hands beside a door, at handle height
                near = min(abs(u - c[0]), abs(u - c[1]))
                d += 0.14 * math.exp(-near / 0.25) * math.exp(-abs(y - (Y0 + 1.05)) / 0.35)
        s = 1 - min(0.6, d)
        return (s, s * (1 - 0.10 * d), s * (1 - 0.45 * d))
    us = split(sorted({a, b} | {e for c in cuts for e in c[:2]}), 0.6)
    ys = split(sorted({Y0, Y1} | {e for c in cuts for e in c[2:4]}), 0.6)
    want = (0, 0, facing) if run == "x" else (facing, 0, 0)
    for ua, ub in zip(us, us[1:]):
        for ya, yb in zip(ys, ys[1:]):
            mu, my = (ua + ub) / 2, (ya + yb) / 2
            if any(c[0] < mu < c[1] and c[2] < my < c[3] for c in cuts):
                continue
            corners = [(ua, ya), (ub, ya), (ub, yb), (ua, yb)]
            paper.face([point(run, at, u, y, OFF, facing) for u, y in corners], want,
                       [(u / 1.06, (y - Y0) / 1.06) for u, y in corners], [shade(u, y) for u, y in corners])
stain = lattice(990, 32)
for xa, xb, za, zb in ((CX, X1, Z0, CZ), (X0, X1, CZ, Z1)):                 # the ceiling, in the room's two rectangles
    xs, zs = split([xa, xb], 0.8), split([za, zb], 0.8)
    for x0, x1 in zip(xs, xs[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            corners = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]

            def tint(x, z):
                d = (0.06 + 0.3 * WEAR) * max(0.0, stain(x / 1.7, z / 1.7) - 0.5) / 0.5
                d += 0.05 * math.exp(-min(x - X0, X1 - x, z - Z0, Z1 - z) / 0.4)          # dimmer into the corners
                s = 1.04 - d
                return (s, s * (1 - 0.2 * d), s * (1 - 0.6 * d))
            plaster.face([(x, Y1 - OFF, z) for x, z in corners], (0, -1, 0), [(x / 2.4, z / 2.4) for x, z in corners], [tint(x, z) for x, z in corners])
plaster_obj = plaster.done("Bedroom2Ceiling", PLASTER); paper_obj = paper.done("Bedroom2Walls", WALLPAPER)

# ---------------------------------------------------------------- the floor
floor = Part()
rng = np.random.default_rng(73)
dust = lattice(995, 32)
STRIP = 0.72                                   # four planks: each strip takes its own planks from the picture
zs = sorted({Z0, Z1, CZ} | {STRIP * k for k in range(0, 20) if Z0 < STRIP * k < Z1})
for za, zb in zip(zs, zs[1:]):
    k = int(math.floor((za + zb) / 2 / STRIP)); which, slide = int(rng.integers(0, 2)), rng.random()
    xa = CX if (za + zb) / 2 < CZ else X0
    xs = split([xa, X1], 0.9)
    for x0, x1 in zip(xs, xs[1:]):
        corners = [(x0, za), (x1, za), (x1, zb), (x0, zb)]

        def tint(x, z):
            edge = min(x - xa, X1 - x, z - (Z0 if x > CX else CZ), Z1 - z)
            s = 1 - 0.22 * math.exp(-max(edge, 0.0) / 0.35) - 0.10 * dust(x / 1.3, z / 1.3)        # darker along the walls
            return (s, s, s)
        floor.face([(x, Y0 + LIFT, z) for x, z in corners], (0, 1, 0),
                   [(x / 2.88 + slide, (z / STRIP - k + which) / 2.0) for x, z in corners], [tint(x, z) for x, z in corners])
floor_obj = floor.done("Bedroom2Floor", FLOOR)

# ---------------------------------------------------------------- painted wood
trim = Part()
white = lambda p: (1.0, 1.0, 1.0)


def board(run, at, facing, u0, u1, y0, y1, d0, d1):
    trim.box(point(run, at, u0, y0, d0, facing), point(run, at, u1, y1, d1, facing), white)


for run, at, a, b, facing, cuts in WALLS:
    doors = sorted(c for c in cuts if c[2] <= Y0 + 0.01)
    spans, start = [], a
    for c in doors:                                                         # skirting stops at a door's boards
        spans.append((start, c[0] - CASING)); start = c[1] + CASING
    spans.append((start, b))
    for u0, u1 in spans:
        if u1 - u0 > 0.02:
            board(run, at, facing, u0, u1, Y0, Y0 + 0.19, OFF, OFF + 0.02)
            board(run, at, facing, u0, u1, Y0 + 0.19, Y0 + 0.215, OFF, OFF + 0.012)
    board(run, at, facing, a, b, Y1 - 0.10, Y1, OFF, OFF + 0.03)                # the rail under the ceiling
    board(run, at, facing, a, b, Y1 - 0.125, Y1 - 0.10, OFF, OFF + 0.014)
    for u0, u1, y0, y1 in cuts:
        board(run, at, facing, u0 - CASING, u0, y0, y1 + CASING, OFF, OFF + 0.024)
        board(run, at, facing, u1, u1 + CASING, y0, y1 + CASING, OFF, OFF + 0.024)
        board(run, at, facing, u0, u1, y1, y1 + CASING, OFF, OFF + 0.024)
        board(run, at, facing, u0 - CASING - 0.02, u1 + CASING + 0.02, y1 + CASING, y1 + CASING + 0.03, OFF, OFF + 0.04)      # a cap over the head
        if y0 > Y0 + 0.01:                                                  # a window: sill, apron, and the wall's depth lined
            board(run, at, facing, u0 - CASING - 0.03, u1 + CASING + 0.03, y0 - 0.035, y0, -HALF + 0.01, OFF + 0.07)
            board(run, at, facing, u0 - CASING, u1 + CASING, y0 - 0.035 - 0.10, y0 - 0.035, OFF, OFF + 0.02)
        deep = -HALF + (0.01 if y0 > Y0 + 0.01 else 0.03)                       # the lining goes as far as the glass or the shut door
        E = 0.004                                                           # and stands this far into the opening, off the gray-box wall
        board(run, at, facing, u0 - 0.012, u0 + E, y0, y1, deep, OFF)
        board(run, at, facing, u1 - E, u1 + 0.012, y0, y1, deep, OFF)
        board(run, at, facing, u0 - 0.012, u1 + 0.012, y1 - E, y1 + 0.012, deep, OFF)
trim_obj = trim.done("Bedroom2Trim", TRIM)

save_and_export("bedroom2", "bedroom2", [paper_obj, plaster_obj, floor_obj, trim_obj], [WALLPAPER, PLASTER, FLOOR, TRIM])
