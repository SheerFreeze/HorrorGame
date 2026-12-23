"""Builds the skin of the roof and of the porch roof: shingles, ridge caps, the boards along the eaves and gable ends, gutters and the fieldstone chimney.
    blender --background --factory-startup --python build_house_roof.py
Writes house_roof.blend next to this file and ../../house/house_roof.glb. It goes in the game at 0,0,0.
Looks only: it lies just over the gray-box roof (scenes/levels/house/roof.tscn), which stays for collision, the attic
and the shadow. The measures below are that file's: if the roof's shape changes there, change them here and build again."""
import bpy, os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
OVER = 0.75                                   # the roof reaches this far past the walls
EAVE_Y, RIDGE_Y, RIDGE_Z = 8.4843, 15.2873, 16.0934
X0, X1, Z0, Z1 = -OVER, LX + OVER, -OVER, LZ + OVER
S = (RIDGE_Y - EAVE_Y) / (RIDGE_Z - Z0)       # the main roof's slope
GX, G_RIDGE, G_EAVE, G_HALF = 30.7238, 13.8722, 8.371, 9.5282      # the gable over the front door: ridge X and Y, eave Y, half width
GS = (G_RIDGE - G_EAVE) / G_HALF
THICK = 0.25                                  # the gray-box roof's thickness, straight up
LIFT = 0.03                                   # the shingles lie this far over it
CHIMNEY = (11.44, 30.9, 1.8, 1.3, 16.95)      # middle X and Z, size X and Z, top
rng = np.random.default_rng(57)


def main_y(z):
    return RIDGE_Y - abs(z - RIDGE_Z) * S


def gable_y(x):
    return G_RIDGE - abs(x - GX) * GS


# where the front gable's roof meets the main roof (the two valleys), seen from above
APEX_Z = RIDGE_Z + (RIDGE_Y - G_RIDGE) / S
FOOT_DX = (G_RIDGE - EAVE_Y) / GS             # how far from the gable's ridge a valley reaches the eave


def shingle_textures():
    """Three-tab shingles, 4 m square: 28 rows, tabs 30 cm wide, each a little its own grey."""
    r = np.random.default_rng(31); s = 1024; rows = 28; tabs = 13
    yy, xx = np.mgrid[0:s, 0:s] / s
    row = np.floor(yy * rows); in_row = yy * rows - row                       # 0 at a row's bottom edge, 1 at its top
    shift = np.where(row % 2 == 0, 0.0, 0.5) + r.random(rows)[row.astype(int)] * 0.0
    tx = xx * tabs + shift; tab = np.floor(tx); in_tab = tx - tab
    tone = r.random((rows, tabs + 1))[row.astype(int), tab.astype(int) % (tabs + 1)]
    slot = (1 - step(np.minimum(in_tab, 1 - in_tab), 0.0, 0.035)) * step(in_row, 0.0, 0.1)        # the cut between tabs
    lip = 1 - step(in_row, 0.0, 0.10)                                         # the shadow under the row above... at the bottom edge
    grit = fbm(s, 200, 2, r); cloud = fbm(s, 4, 4, r)
    worn = step(fbm(s, 30, 3, r), 0.62 - 0.25 * WEAR, 0.75 - 0.25 * WEAR)     # patches that lost their grit
    v = 0.21 * (0.55 + 0.75 * tone + 0.3 * grit + 0.25 * cloud) * (1 - 0.75 * slot) * (1 - 0.45 * lip)
    colour = v[..., None] * np.array([0.90, 0.97, 1.08])[None, None, :] + worn[..., None] * np.array([0.05, 0.045, 0.04])       # slate grey, a little blue
    height = in_row * -1.0 + 1.0 - 1.5 * slot + 0.12 * grit
    return (make_image("roof_shingle_color", np.clip(colour, 0, 1)), make_image("roof_shingle_orm", orm_from(0.88 - 0.25 * worn + 0.06 * grit), "Non-Color"),
            make_image("roof_shingle_normal", normal_from(height, 2.2), "Non-Color"))


def stone_textures():
    """Fieldstone, 1.5 m square: rounded stones of many sizes, each its own grey or tan, in sunk mortar."""
    r = np.random.default_rng(88); s = 1024; count = 46
    pts = r.random((count, 2)); tones = r.random(count); kinds = r.random(count)
    yy, xx = np.mgrid[0:s, 0:s] / s
    near = np.full((s, s), 9.0); second = np.full((s, s), 9.0); who = np.zeros((s, s), dtype=int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px); dx = np.minimum(dx, 1 - dx); dy = np.abs(yy - py); dy = np.minimum(dy, 1 - dy)      # wraps, so it tiles
        d = np.sqrt(dx * dx + (dy * 1.25) ** 2)                               # stones lie a little wider than tall
        closer = d < near
        second = np.where(closer, near, np.minimum(second, d)); who = np.where(closer, i, who); near = np.where(closer, d, near)
    edge = second - near                                                      # 0 on the line between two stones
    joint = 1 - step(edge, 0.012, 0.034)
    dome = step(edge, 0.0, 0.11)                                              # each stone is rounded toward its edge
    grit = fbm(s, 170, 2, r); cloud = fbm(s, 6, 4, r); speck = step(fbm(s, 90, 2, r), 0.62, 0.7)
    grey = np.array([0.40, 0.40, 0.39]); tan = np.array([0.47, 0.40, 0.31]); dark = np.array([0.24, 0.25, 0.27])
    k = kinds[who][..., None]
    base = np.where(k < 0.45, grey, np.where(k < 0.8, tan, dark))
    stone = base * (0.62 + 0.55 * tones[who] + 0.22 * grit + 0.2 * cloud - 0.18 * speck)[..., None] * (0.8 + 0.2 * dome)[..., None]
    mortar = np.array([0.33, 0.31, 0.28])[None, None, :] * (0.7 + 0.4 * grit)[..., None]
    colour = stone * (1 - joint[..., None]) + mortar * joint[..., None]
    height = (1 - joint) * (0.5 + 0.6 * dome + 0.12 * grit)
    return (make_image("roof_stone_color", np.clip(colour, 0, 1)), make_image("roof_stone_orm", orm_from(0.86 + 0.1 * grit), "Non-Color"),
            make_image("roof_stone_normal", normal_from(height, 4.0), "Non-Color"))


SHINGLE = material("roof_shingle_vcol", *shingle_textures())
BRICK = material("roof_stone_vcol", *stone_textures())
TRIM = material("house_trim_vcol", *load_images("porch_paint"))
blotch = fbm(512, 7, 4, rng); streak = fbm(512, 90, 2, rng); moss_at = fbm(512, 14, 3, rng)


def sample(field, a, b):
    return float(field[int(b * 6) % 512, int(a * 6) % 512])


def roof_colour(x, z, from_eave, to_valley, back, sooty=True):
    """The dirt painted into the shingles: blotches, runs down the slope, moss along the eaves and in the valleys
    (more on the back, which the sun never dries), soot under the chimney."""
    shade = 0.80 + 0.30 * sample(blotch, x, z)
    shade *= 1 - 0.22 * DIRT * sample(streak, x * (1 if abs(z - RIDGE_Z) > 0 else 1), 0.0)                 # runs: the same all the way down
    damp = math.exp(-from_eave / (2.2 if back else 1.3)) + math.exp(-to_valley / 0.7)
    moss = min(1.0, damp * (1.6 if back else 1.0)) * (0.35 + 0.65 * (sample(moss_at, x, z) > 0.5)) * (0.5 + DIRT)
    moss = min(0.8, moss)
    cx, cz = CHIMNEY[0], CHIMNEY[1]
    soot = 0.0 if not sooty else 0.55 * math.exp(-((x - cx) / 1.4) ** 2) * (1.0 if z > cz else 0.0) * math.exp(-max(0.0, z - cz) / 2.5)
    shade *= 0.82
    base = (shade * (1 - soot), shade * (1 - soot), shade * (1 - soot))
    green = (0.62, 0.86, 0.36)                                               # over the grey shingle this reads as dull moss
    return tuple(base[i] * (1 - moss) + green[i] * moss for i in range(3))


def clip(poly, n, c):
    """Keeps the part of a flat shape (points X, Z) where n . p <= c."""
    out = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        da, db = n[0] * a[0] + n[1] * a[1] - c, n[0] * b[0] + n[1] * b[1] - c
        if da <= 0:
            out.append(a)
        if (da < 0) != (db < 0) and abs(da - db) > 1e-12:
            t = da / (da - db); out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def valley(sign):
    """One valley as n, c with n . p <= c on the main roof's side of it; sign -1 the left valley, 1 the right."""
    a = (GX, APEX_Z); b = (GX + sign * FOOT_DX, Z1)
    n = (-(b[1] - a[1]) * sign, abs(b[0] - a[0]))
    return n, n[0] * a[0] + n[1] * a[1]


def to_valley(x, z):
    n, c = valley(-1 if x < GX else 1)
    return abs(n[0] * x + n[1] * z - c) / math.hypot(*n) if z > RIDGE_Z else 99.0


shingles = Part()
MAIN_LEN, GABLE_LEN = math.sqrt(1 + S * S), math.sqrt(1 + GS * GS)


def cells(x_from, x_to, z_from, z_to, size=1.5):
    nx, nz = max(1, round((x_to - x_from) / size)), max(1, round((z_to - z_from) / size))
    for i in range(nx):
        for j in range(nz):
            xa, xb = x_from + (x_to - x_from) * i / nx, x_from + (x_to - x_from) * (i + 1) / nx
            za, zb = z_from + (z_to - z_from) * j / nz, z_from + (z_to - z_from) * (j + 1) / nz
            yield [(xa, za), (xb, za), (xb, zb), (xa, zb)]


def lay_main(poly, back):
    if len(poly) < 3:
        return
    eave = Z0 if back else Z1
    shingles.face([(x, main_y(z) + LIFT, z) for x, z in poly], (0, 1, 0.3 * (-1 if back else 1)),
                  [((x if back else -x) / 4.0, abs(z - eave) * MAIN_LEN / 4.0) for x, z in poly],
                  [roof_colour(x, z, abs(z - eave) * MAIN_LEN, to_valley(x, z), back) for x, z in poly])


def lay_gable(poly, sign):
    if len(poly) < 3:
        return
    shingles.face([(x, gable_y(x) + LIFT, z) for x, z in poly], (0.3 * sign, 1, 0),
                  [(sign * z / 4.0 + 0.37, (G_HALF - abs(x - GX)) * GABLE_LEN / 4.0) for x, z in poly],
                  [roof_colour(x, z, 99.0, to_valley(x, z), False) for x, z in poly])


for poly in cells(X0, X1, Z0, RIDGE_Z):                    # the back slope
    lay_main(poly, True)
for sign, (xa, xb) in ((-1, (X0, GX)), (1, (GX, X1))):     # the front slope, up to the valleys
    n, c = valley(sign)
    for poly in cells(xa, xb, RIDGE_Z, Z1):
        lay_main(clip(poly, n, c), False)
    for poly in cells(min(GX, GX + sign * G_HALF), max(GX, GX + sign * G_HALF), RIDGE_Z + 3.0, Z1):       # the gable's own slope
        lay_gable(clip(poly, (-n[0], -n[1]), -c), sign)

# ridge caps: a row of shingles bent over each ridge, and a dark strip of metal down each valley
CAP = (0.62, 0.62, 0.62)
for x in np.arange(X0, X1 - 0.01, 0.3):
    xb = min(X1, x + 0.3); t = 0.75 + 0.3 * rng.random()
    for sign in (-1, 1):
        shingles.face([(x, RIDGE_Y + LIFT + 0.025, RIDGE_Z), (xb, RIDGE_Y + LIFT + 0.02, RIDGE_Z), (xb, main_y(RIDGE_Z + 0.16) + LIFT + 0.012, RIDGE_Z + sign * 0.16),
                       (x, main_y(RIDGE_Z + 0.16) + LIFT + 0.02, RIDGE_Z + sign * 0.16)], (0, 1, 0.3 * sign),
                      [(0.02, x / 4), (0.02, xb / 4), (0.02 + 0.04, xb / 4), (0.02 + 0.04, x / 4)], tuple(c * t for c in CAP))
for z in np.arange(APEX_Z, Z1 - 0.01, 0.3):
    zb = min(Z1, z + 0.3); t = 0.75 + 0.3 * rng.random()
    for sign in (-1, 1):
        shingles.face([(GX, G_RIDGE + LIFT + 0.025, z), (GX, G_RIDGE + LIFT + 0.02, zb), (GX + sign * 0.16, gable_y(GX + 0.16) + LIFT + 0.012, zb),
                       (GX + sign * 0.16, gable_y(GX + 0.16) + LIFT + 0.02, z)], (0.3 * sign, 1, 0),
                      [(0.02, z / 4), (0.02, zb / 4), (0.06, zb / 4), (0.06, z / 4)], tuple(c * t for c in CAP))
for sign in (-1, 1):
    a = (GX, APEX_Z); b = (GX + sign * FOOT_DX, Z1); steps = 14
    for k in range(steps):
        p = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in (k / steps, (k + 1) / steps)]
        quad = [(p[0][0] - 0.13, p[0][1]), (p[0][0] + 0.13, p[0][1]), (p[1][0] + 0.13, p[1][1]), (p[1][0] - 0.13, p[1][1])]
        shingles.face([(x, max(main_y(z), gable_y(x)) + LIFT + 0.012, z) for x, z in quad], (0, 1, 0),
                      [(0.003, 0.003)] * 4, (0.30, 0.33, 0.30))

# ---------------------------------------------------------------- boards, gutters
trim = Part()
WHITE, UNDER = (0.93, 0.93, 0.90), (0.80, 0.81, 0.79)


def white(point):
    return tuple(c * (0.9 + 0.1 * sample(blotch, point[0] + point[1], point[2])) for c in WHITE)


def quad(points, want, colour, along=0):
    """A flat board face; the paint's grain runs along the axis given (0 X, 1 Y, 2 Z)."""
    across = [i for i in range(3) if i != along]
    trim.face(points, want, [(p[across[0]] + p[across[1]] + 0.3, p[along]) for p in points], colour)


FASCIA = 0.30                                 # height of the board at the eave's edge
top_e = EAVE_Y + LIFT + 0.012
# eave boards and gutters, back and front (the front is broken by the gable)
for z_edge, out, spans in ((Z0, -1, [(X0, X1)]), (Z1, 1, [(X0, GX - G_HALF), (GX + G_HALF, X1)])):
    for xa, xb in spans:
        trim.box((xa, top_e - FASCIA, z_edge), (xb, top_e, z_edge + out * 0.025), white, skip=("z-" if out > 0 else "z+",))
        ga, gb = xa + 0.05, xb - 0.05                                        # the gutter: a white box hung on the board
        trim.box((ga, top_e - 0.17, z_edge + out * 0.025), (gb, top_e - 0.04, z_edge + out * 0.15), white)
        quad([(ga + 0.012, top_e - 0.038, z_edge + out * 0.035), (gb - 0.012, top_e - 0.038, z_edge + out * 0.035), (gb - 0.012, top_e - 0.038, z_edge + out * 0.14),
              (ga + 0.012, top_e - 0.038, z_edge + out * 0.14)], (0, 1, 0), (0.10, 0.10, 0.09))      # dark inside it
    # the underside of the overhang
    wall = (0.0 if out < 0 else LZ) + out * SKIN
    for xa, xb in ([(X0, X1)] if out < 0 else [(X0, GX - G_HALF + 0.75), (GX + G_HALF - 0.75, X1)]):
        quad([(xa, main_y(z_edge) - THICK + 0.24, z_edge), (xb, main_y(z_edge) - THICK + 0.24, z_edge), (xb, main_y(wall) - THICK, wall), (xa, main_y(wall) - THICK, wall)],
             (0, -1, 0), UNDER)
# downpipes: at the back to the ground, at the front onto the porch roof
PIPE = 0.045
for x in (0.35, LX - 0.35):
    for z_edge, out, low in ((Z0, -1, 0.12), (Z1, 1, 5.0)):
        wall = (0.0 if out < 0 else LZ) + out * (PROUD + PIPE + 0.01)
        trim.box((x - PIPE, top_e - 0.30, min(z_edge + out * 0.09, wall) - PIPE), (x + PIPE, top_e - 0.21, max(z_edge + out * 0.09, wall) + PIPE), white)   # the run back to the wall
        trim.box((x - PIPE, top_e - 0.21, z_edge + out * 0.09 - PIPE), (x + PIPE, top_e - 0.17, z_edge + out * 0.09 + PIPE), white)
        trim.box((x - PIPE, low, wall - PIPE), (x + PIPE, top_e - 0.30, wall + PIPE), white)
        for y in np.arange(low + 0.6, top_e - 0.6, 1.9):                     # straps
            trim.box((x - PIPE - 0.012, y, wall - PIPE - 0.012), (x + PIPE + 0.012, y + 0.035, wall + PIPE + 0.012), white)


def rake(points_xz_y, face_axis, at, out, under_to):
    """The board along a sloping gable edge, and the underside of the overhang behind it.
    points: (run, y) pairs along the edge; face_axis 0: the edge is at X = at; 2: at Z = at; under_to: the wall."""
    def pt(run, y, d):
        return (at + out * d, y, run) if face_axis == 0 else (run, y, at + out * d)
    want = (out, 0, 0) if face_axis == 0 else (0, 0, out)
    for (ra, ya), (rb, yb) in zip(points_xz_y, points_xz_y[1:]):
        t = LIFT + 0.03
        quad([pt(ra, ya + t, 0.025), pt(rb, yb + t, 0.025), pt(rb, yb + t - FASCIA, 0.025), pt(ra, ya + t - FASCIA, 0.025)], want, WHITE, 2 if face_axis == 0 else 0)
        quad([pt(ra, ya + t, 0.025), pt(rb, yb + t, 0.025), pt(rb, yb + t, -0.03), pt(ra, ya + t, -0.03)], (0, 1, 0), WHITE, 2 if face_axis == 0 else 0)
        quad([pt(ra, ya + t - FASCIA, 0.025), pt(rb, yb + t - FASCIA, 0.025), pt(rb, yb - THICK, 0.0), pt(ra, ya - THICK, 0.0)], (0, -1, 0), UNDER, 2 if face_axis == 0 else 0)
        w = (under_to - at) * out                                            # negative: toward the wall
        quad([pt(ra, ya - THICK, 0.0), pt(rb, yb - THICK, 0.0), pt(rb, yb - THICK, w), pt(ra, ya - THICK, w)], (0, -1, 0), UNDER, 2 if face_axis == 0 else 0)


main_edge = [(Z0, EAVE_Y), (RIDGE_Z, RIDGE_Y), (Z1, EAVE_Y)]
rake(main_edge, 0, X0, -1, -SKIN)
rake(main_edge, 0, X1, 1, LX + SKIN)
rake([(GX - G_HALF, G_EAVE), (GX, G_RIDGE), (GX + G_HALF, G_EAVE)], 2, Z1, 1, LZ + SKIN)

# ---------------------------------------------------------------- the chimney
bricks = Part()
cx, cz, sx, sz, c_top = CHIMNEY
x_lo, x_hi, z_lo, z_hi = cx - sx / 2 - 0.02, cx + sx / 2 + 0.02, cz - sz / 2 - 0.02, cz + sz / 2 + 0.02
c_low = main_y(z_hi) - 0.3                    # it starts just under the shingles


def brick_colour(y):
    soot = step(np.array(y), c_top - 3.0, c_top) * 0.6                       # black toward the top
    damp = math.exp(-(y - c_low) / 0.9)                                       # green where the roof splashes it
    v = 1 - float(soot)
    return (v * (1 - 0.25 * damp), v * (1 - 0.1 * damp), v * (1 - 0.35 * damp))


def brick_box(lo, hi, parts=None, top=True):
    ys = list(np.linspace(lo[1], hi[1], (parts or max(1, round((hi[1] - lo[1]) / 0.9))) + 1))
    for ya, yb in zip(ys, ys[1:]):
        for axis, fixed, a0, a1, want in ((2, lo[2], lo[0], hi[0], (0, 0, -1)), (2, hi[2], lo[0], hi[0], (0, 0, 1)), (0, lo[0], lo[2], hi[2], (-1, 0, 0)), (0, hi[0], lo[2], hi[2], (1, 0, 0))):
            pts = [((a, y, fixed) if axis == 2 else (fixed, y, a)) for a, y in ((a0, ya), (a1, ya), (a1, yb), (a0, yb))]
            bricks.face(pts, want, [(a / 1.5 + (0.31 if axis == 0 else 0), y / 1.5) for a, y in ((a0, ya), (a1, ya), (a1, yb), (a0, yb))],
                        [brick_colour(ya), brick_colour(ya), brick_colour(yb), brick_colour(yb)])
    for y, want, wanted in ((hi[1], (0, 1, 0), top), (lo[1], (0, -1, 0), True)):
        if wanted:
            pts = [(lo[0], y, lo[2]), (hi[0], y, lo[2]), (hi[0], y, hi[2]), (lo[0], y, hi[2])]
            bricks.face(pts, want, [(p[0] / 1.5, p[2] / 1.5) for p in pts], brick_colour(y))


brick_box((x_lo, c_low, z_lo), (x_hi, c_top - 0.45, z_hi), top=False)
for k, (grow, y0, y1) in enumerate(((0.035, c_top - 0.45, c_top - 0.375), (0.07, c_top - 0.375, c_top - 0.30), (0.035, c_top - 0.30, c_top - 0.225), (0.0, c_top - 0.225, c_top))):
    brick_box((x_lo - grow, y0, z_lo - grow), (x_hi + grow, y1, z_hi + grow), parts=1)        # courses stepped out near the top
STONE_GREY = (0.50, 0.50, 0.48)
trim.box((x_lo - 0.08, c_top, z_lo - 0.08), (x_hi + 0.08, c_top + 0.11, z_hi + 0.08), lambda p: STONE_GREY)               # the cap
quad([(cx - 0.55, c_top + 0.112, cz - 0.32), (cx + 0.55, c_top + 0.112, cz - 0.32), (cx + 0.55, c_top + 0.112, cz + 0.32), (cx - 0.55, c_top + 0.112, cz + 0.32)],
     (0, 1, 0), (0.02, 0.02, 0.02))                                                                                       # the flue
# the metal where it comes through the shingles
LEAD = (0.36, 0.38, 0.38)
for (xa, za), (xb, zb), want in (((x_lo, z_lo), (x_hi, z_lo), (0, 0, -1)), ((x_lo, z_hi), (x_hi, z_hi), (0, 0, 1)), ((x_lo, z_lo), (x_lo, z_hi), (-1, 0, 0)), ((x_hi, z_lo), (x_hi, z_hi), (1, 0, 0))):
    d = (want[0] * 0.012, want[2] * 0.012)
    quad([(xa + d[0], main_y(za) + LIFT, za + d[1]), (xb + d[0], main_y(zb) + LIFT, zb + d[1]), (xb + d[0], main_y(zb) + LIFT + 0.22, zb + d[1]), (xa + d[0], main_y(za) + LIFT + 0.22, za + d[1])],
         want, LEAD)

# ---------------------------------------------------------------- the porch roof
# The gray-box porch roof (scenes/levels/house/porch.tscn) leans on the left, front and right walls at Y 4.95 and falls
# 1.2 m over its 7.7152 m, with a hip at each front corner. It ends at the back at Z 6.9152.
P_TOP, P_OUT, P_BACK = 4.95, 7.7152, 6.9152
PK = 1.2 / P_OUT
P_LEN = math.sqrt(1 + PK * PK)
PORCH = {   # which way it falls, the box it covers, and the hips that end it (n . p <= c keeps this slope's side)
    "left": ((-1, 0), (-P_OUT, -SKIN, P_BACK, LZ + P_OUT), [((1, 1), LZ)]),
    "right": ((1, 0), (LX + SKIN, LX + P_OUT, P_BACK, LZ + P_OUT), [((-1, 1), LZ - LX)]),
    "front": ((0, 1), (-P_OUT, LX + P_OUT, LZ + SKIN, LZ + P_OUT), [((-1, -1), -LZ), ((1, -1), LX - LZ)])}


def porch_out(side, x, z):
    """How far a point is from the wall the slope leans on."""
    return {"left": -x, "right": x - LX, "front": z - LZ}[side]


def porch_y(x, z):
    return P_TOP - PK * max(-x, x - LX, z - LZ, 0.0)


for side, (fall, (xa, xb, za, zb), hips) in PORCH.items():
    for poly in cells(xa, xb, za, zb, 1.3):
        for n, c in hips:
            poly = clip(poly, n, c)
        if len(poly) < 3:
            continue
        shingles.face([(x, porch_y(x, z) + LIFT, z) for x, z in poly], (0.2 * fall[0], 1, 0.2 * fall[1]),
                      [((z if fall[0] else x) * (fall[0] or -fall[1]) / 4.0 + 0.19, (P_OUT - porch_out(side, x, z)) * P_LEN / 4.0) for x, z in poly],
                      [roof_colour(x, z, (P_OUT - porch_out(side, x, z)) * P_LEN, 99.0, False, sooty=False) for x, z in poly])
# a row of shingles bent over each hip
for sign, corner in ((-1, 0.0), (1, LX)):
    steps = int(P_OUT * math.sqrt(2) / 0.3)
    for k in range(steps):
        t0, t1 = k / steps * P_OUT, (k + 1) / steps * P_OUT; tone = 0.75 + 0.3 * rng.random()
        for across in (-1, 1):                     # the two halves of the cap, one on each slope
            pts = []
            for t, w, up in ((t0, 0.0, 0.025), (t1, 0.0, 0.02), (t1, 0.16, 0.012), (t0, 0.16, 0.02)):
                x = corner + sign * t + across * w * 0.7071
                z = LZ + t - across * w * 0.7071 * sign
                pts.append((x, porch_y(x, z) + LIFT + up, z))
            shingles.face(pts, (0, 1, 0), [(0.02, t0 / 4), (0.02, t1 / 4), (0.06, t1 / 4), (0.06, t0 / 4)], tuple(c * tone for c in CAP))
# metal up the wall where the porch roof meets it, and a gutter along the three eaves
for (xa, za), (xb, zb), want in (((-SKIN - 0.012, P_BACK), (-SKIN - 0.012, LZ + SKIN + 0.012), (-1, 0, 0)), ((-SKIN - 0.012, LZ + SKIN + 0.012), (LX + SKIN + 0.012, LZ + SKIN + 0.012), (0, 0, 1)),
                                  ((LX + SKIN + 0.012, LZ + SKIN + 0.012), (LX + SKIN + 0.012, P_BACK), (1, 0, 0))):
    quad([(xa, P_TOP + LIFT - 0.02, za), (xb, P_TOP + LIFT - 0.02, zb), (xb, P_TOP + LIFT + 0.16, zb), (xa, P_TOP + LIFT + 0.16, za)], want, LEAD)
p_eave = P_TOP - 1.2 + LIFT + 0.012
for lo, hi in (((-P_OUT - 0.16, p_eave - 0.15, P_BACK), (-P_OUT - 0.04, p_eave - 0.02, LZ + P_OUT + 0.16)),
               ((-P_OUT - 0.16, p_eave - 0.15, LZ + P_OUT + 0.04), (LX + P_OUT + 0.16, p_eave - 0.02, LZ + P_OUT + 0.16)),
               ((LX + P_OUT + 0.04, p_eave - 0.15, P_BACK), (LX + P_OUT + 0.16, p_eave - 0.02, LZ + P_OUT + 0.16))):
    trim.box(lo, hi, white)
    quad([(lo[0] + 0.012, hi[1] + 0.002, lo[2] + 0.012), (hi[0] - 0.012, hi[1] + 0.002, lo[2] + 0.012), (hi[0] - 0.012, hi[1] + 0.002, hi[2] - 0.012), (lo[0] + 0.012, hi[1] + 0.002, hi[2] - 0.012)],
         (0, 1, 0), (0.10, 0.10, 0.09))

save_and_export("house_roof", "house_roof", [shingles.done("RoofShingles", SHINGLE), trim.done("RoofTrim", TRIM), bricks.done("RoofChimney", BRICK)], [SHINGLE, TRIM, BRICK])
