"""The walnut cabinets and the tall shelves, each fitted to its placeholder scene in scenes/props/furniture/:
dresser, console table and sideboard with their drawers and doors as pieces of their own (the game moves those),
the bookshelf, and the iron shelf for the cellar and work rooms.
Run: blender --background --factory-startup --python build_cabinets.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
made = {}


def out(c, name):
    made[name] = finish(c, name, MAT, keep_blend=False)


# the dresser: 1.95 wide, 1.35 tall, six drawers in two rows of three
c = Cabinet(301)
t = c.case(0.975, 0.12, 1.35, -0.375, 0.351)
c.slab((-0.014, 0.15, -0.35), (0.014, 1.316, 0.345), WOOD, shade(t, 0.8), grain=1, skip=("y-", "y+", "z-"))
for y in (0.54, 0.93):
    c.slab((-0.93, y - 0.006, 0.31), (0.93, y + 0.006, 0.347), WOOD, shade(t, 0.8), grain=0, skip=("x-", "x+"))
out(c, "dresser")
c = Cabinet(302); c.drawer(0.918, 0.378, 0.62); out(c, "dresser_drawer")

# the console table: 1.6 wide, 0.945 tall, two shallow drawers under the top, tapered legs
c = Cabinet(303); t = c.tone()
c.slab((-0.80, 0.921, -0.23), (0.80, 0.945, 0.23), WOOD, shade(t, 1.12), grain=0)
c.slab((-0.785, 0.905, -0.215), (0.785, 0.921, 0.215), WOOD, shade(t, 0.7), grain=0)
for sx in (-1, 1):
    for z in (-0.17, 0.17):
        c.bar((sx * 0.735, 0.0, z), (sx * 0.735, 0.70, z), (0.032, 0.032), (0.056, 0.056), WOOD, t, cap=False, feet=0.4)
        c.bar((sx * 0.735, 0.70, z), (sx * 0.735, 0.906, z), (0.056, 0.056), (0.056, 0.056), WOOD, t, cap=False)
    c.slab((sx * 0.755, 0.748, -0.145), (sx * 0.715, 0.906, 0.145), WOOD, t, grain=2, skip=("y+", "z-", "z+"))
c.slab((-0.71, 0.748, -0.198), (0.71, 0.906, -0.178), WOOD, t, grain=0, skip=("x-", "x+", "y+"))
c.slab((-0.715, 0.748, -0.18), (0.715, 0.768, 0.172), WOOD, shade(t, 0.55), grain=0, skip=("x-", "x+"))
c.slab((-0.006, 0.768, -0.18), (0.006, 0.906, 0.176), WOOD, shade(t, 0.7), grain=2, skip=("y-", "y+", "z-"))
out(c, "console_table")
c = Cabinet(304); c.drawer(0.698, 0.108, 0.298, knobs=2); out(c, "console_table_drawer")

# the sideboard: 2.16 wide, 1.08 tall, three drawers over two cupboards with two doors each
c = Cabinet(305)
t = c.case(1.08, 0.12, 1.08, -0.30, 0.276)
c.slab((-1.036, 0.815, -0.28), (1.036, 0.845, 0.272), WOOD, shade(t, 0.8), grain=0, skip=("x-", "x+", "z-"))
c.slab((-0.015, 0.15, -0.28), (0.015, 0.815, 0.272), WOOD, shade(t, 0.8), grain=1, skip=("y-", "y+", "z-"))
for sx in (-1, 1):
    c.slab((sx * 0.015, 0.48, -0.28), (sx * 1.036, 0.50, 0.153), WOOD, shade(t, 0.6), grain=0, skip=("x-", "x+", "z-"))
    c.slab((sx * 0.344, 0.845, 0.20), (sx * 0.356, 1.046, 0.272), WOOD, shade(t, 0.8), grain=1, skip=("y-", "y+", "z-"))
out(c, "sideboard")
c = Cabinet(306); c.drawer(0.688, 0.208, 0.498); out(c, "sideboard_drawer")
c = Cabinet(307); c.door(0.519, 0.668); out(c, "sideboard_door_left")
c = Cabinet(308); c.door(0.519, 0.668, hinge_right=True); out(c, "sideboard_door_right")

# the bookshelf: 1.2 wide, 2.52 tall, six boards at the placeholder's heights, planks behind
c = Cabinet(309); t = c.tone(); F, B = 0.204, -0.204
for sx in (-1, 1):
    c.slab((sx * 0.556, 0.0, B), (sx * 0.596, 2.47, F - 0.008), WOOD, t, grain=1, skip=("y-", "y+"))
    for x in (0.548, 0.584):                                   # a double bead down each front edge
        c.slab((sx * x, 0.06, F - 0.008), (sx * (x + 0.014), 2.47, F), WOOD, shade(t, 1.15), grain=1, skip=("y-", "y+", "z-"))
for k, y in enumerate((0.084, 0.5664, 1.0488, 1.5312, 2.0136, 2.496)):
    v = c.tone()
    if k < 5:
        c.slab((-0.556, y - 0.016, B + 0.02), (0.556, y + 0.024, F - 0.014), WOOD, v, grain=0, skip=("x-", "x+", "z-"))
        c.slab((-0.556, y - 0.024, F - 0.014), (0.556, y + 0.024, F - 0.004), WOOD, shade(v, 1.12), grain=0, skip=("x-", "x+"))
c.slab((-0.585, 0.0, F - 0.03), (0.585, 0.062, F - 0.003), WOOD, shade(t, 0.75), grain=0, skip=("y-",))
for k in range(6):
    x = -0.556 + k * 1.112 / 6
    c.slab((x, 0.05, B), (x + 1.112 / 6, 2.47, B + 0.018 + 0.004 * (k % 2)), WOOD, shade(c.tone(k=0.16), 0.62), grain=1, skip=("y-", "y+"))
for y0, y1, d in ((2.440, 2.470, 0.0), (2.470, 2.495, 0.004), (2.495, 2.52, 0.008)):   # a stepped cornice
    c.slab((-0.592 - d, y0, B), (0.592 + d, y1, F - 0.008 + d), WOOD, shade(t, 0.9 + d * 25), grain=0)
out(c, "bookshelf")

# the iron shelf: four angle posts with holes left out, trays with a turned-down lip, braces behind and at the sides
c = Cabinet(310); STEEL = (0.30, 0.34, 0.32)
for sx in (-1, 1):
    for sz in (-1, 1):
        k = c.tone(STEEL)
        c.slab((sx * 0.720, 0.0, sz * 0.270), (sx * 0.716, 2.40, sz * 0.225), TIN, k, grain=1, skip=("y-",))
        c.slab((sx * 0.716, 0.0, sz * 0.270), (sx * 0.675, 2.40, sz * 0.266), TIN, shade(k, 0.9), grain=1, skip=("y-",))
    c.bar((sx * 0.713, 0.12, -0.262), (sx * 0.713, 1.21, 0.262), (0.004, 0.022), (0.004, 0.022), TIN, shade(STEEL, 0.8), cap=False)
    c.bar((sx * 0.713, 2.34, -0.262), (sx * 0.713, 1.25, 0.262), (0.004, 0.022), (0.004, 0.022), TIN, shade(STEEL, 0.8), cap=False)
for x0, x1 in ((-0.70, 0.70), (0.70, -0.70)):
    c.bar((x0, 0.70, -0.262), (x1, 1.78, -0.262), (0.022, 0.022), (0.022, 0.022), TIN, shade(STEEL, 0.7), cap=False)
for y in (0.084, 0.657, 1.23, 1.803, 2.376):
    k = c.tone(STEEL, 0.12)
    c.slab((-0.712, y + 0.018, -0.262), (0.712, y + 0.024, 0.262), TIN, shade(k, 1.1), grain=0)
    for sz in (-1, 1):
        c.slab((-0.712, y - 0.024, sz * 0.262), (0.712, y + 0.018, sz * 0.258), TIN, k, grain=0, skip=("y+",))
    for sx in (-1, 1):
        c.slab((sx * 0.712, y - 0.024, -0.258), (sx * 0.708, y + 0.018, 0.258), TIN, k, grain=2, skip=("y+",))
out(c, "metal_shelf")

# set out for the pictures, with one drawer and one door a little open
def copy(name, at, turn=0.0):
    o = made[name].copy(); bpy.context.scene.collection.objects.link(o); o.location = P(*at); o.rotation_euler = (0, 0, math.radians(turn)); return o
rows = {"dresser": -2.4, "console_table": 0.0, "sideboard": 2.4, "bookshelf": 5.0, "metal_shelf": 6.8}
for n in list(made):
    if n in rows:
        made[n].location = P(rows[n], 0, 0)
    else:
        made[n].location = P(0, 0, -60)
for k, y in enumerate((1.125, 0.735, 0.345)):
    for sx in (-1, 1):
        copy("dresser_drawer", (rows["dresser"] + sx * 0.48, y, 0.375 + (0.3 if (k, sx) == (1, 1) else 0)))
for sx in (-1, 1):
    copy("console_table_drawer", (rows["console_table"] + sx * 0.355, 0.835, 0.2))
for k in range(3):
    copy("sideboard_drawer", (rows["sideboard"] + (k - 1) * 0.7, 0.94, 0.3))
for x, n, turn in ((-1.05, "left", 0), (-0.003, "right", 0), (0.003, "left", -70), (1.05, "right", 0)):
    copy("sideboard_door_" + n, (rows["sideboard"] + x, 0.49, 0.3), turn)
save_blend("cabinets")
