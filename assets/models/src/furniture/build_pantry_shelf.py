"""The pantry shelves: dark walnut boards with a plank back, stocked with a farmhouse's stores. Thirteen of them, one per
shelf in the house, so no two hold the same things: 1 to 6 for the pantry, 7 to 13 for the root cellar (see SHELF). Fits the placeholder
(scenes/props/furniture/kitchen/pantry_shelf.tscn): 1.85 wide, 2.2 tall, 0.42 deep, shelves at the same heights.
Run: blender --background --factory-startup --python build_pantry_shelf.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_lib import *
import stores
from stores import *

bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = furniture_material()
SHELVES = (0.15, 0.68, 1.18, 1.66, 2.12)
F, B = 0.21, -0.21

def case():
    # the case: side boards standing on two feet, shelves with a lip in front, planks behind
    for sx in (-1, 1):
        x0, x1 = sx * 0.875, sx * 0.925; t = tone()
        c.slab((x0, 0.11, B), (x1, 2.2, F), WOOD, t, grain=1)
        for z0, z1 in ((B, B + 0.10), (F - 0.10, F)):
            c.slab((x0, 0.0, z0), (x1, 0.11, z1), WOOD, shade(t, 0.75), grain=1, skip=("y+",))
    for y in SHELVES:
        t = tone()
        c.slab((-0.875, y - 0.02, B + 0.014), (0.875, y + 0.02, F - 0.012), WOOD, t, grain=0, skip=("x-", "x+", "z-"))
        c.slab((-0.875, y - 0.028, F - 0.012), (0.875, y + 0.022, F), WOOD, shade(t, 1.12), grain=0, skip=("x-", "x+"))
    c.slab((-0.875, 0.04, F - 0.05), (0.875, 0.122, F - 0.03), WOOD, shade(tone(), 0.8), grain=0, skip=("x-", "x+", "y+"))
    n = 9; w = 1.75 / n
    for i in range(n):
        x = -0.875 + i * w; dark = shade(tone(k=0.16), 0.62)
        c.slab((x, 0.13, B), (x + w, 2.14, B + 0.010 + 0.005 * (i % 2)), WOOD, dark, grain=1, skip=("y-", "y+"))


# The stores, shelf by shelf from the bottom up, left to right.
SHELF = [
    # the pantry
    lambda: ([sack(), gap(0.25), pot()], [jars(BEET, HONEY, BEET, BEANS, cloth=RED), gap(0.04), jars(HONEY, BEANS), basket()], [canisters(4), bags(KRAFT, shade(CREAM, 0.72)), bowls()], [gap(0.05), crock(), gap(0.2), crate(POTATO)]),
    lambda: ([milk_can(), sack(0.85), crate(APPLE, 0.60)], [tins(4, stacked=3), gap(0.1), bags(KRAFT, KRAFT), jars(PEACH, PEACH)], [plates(8), bowls(3, BLUE), gap(0.12), crock(0.9, GREEN)], [basket(cloth=RED), gap(0.1), linens(CREAM, LINEN, BLUE, CREAM), bottles(GREEN, BEANS)]),
    lambda: ([crate(ONION, 0.62), gap(0.1), crock(1.35), crock(1.05, BLUE)], [canisters(3, GREEN), gap(0.06), jars(CORN, CORN, BEANS), bowls(1, ENAMEL)], [linens(RED, CREAM, CREAM, LINEN, BLUE), gap(0.1), tins(3), gap(0.1), jug()], [bags(shade(CREAM, 0.72), KRAFT, KRAFT), gap(0.2), pot()]),
    lambda: ([pot(), gap(0.1), sack(), sack(0.8, KRAFT)], [bottles(GREEN, BROWN, GREEN, GREEN), gap(0.15), plates(5, BLUE), bowls(2)], [jars(PLUM, PLUM, PEACH, HONEY, PLUM, cloth=BLUE), gap(0.12), canisters(3)], [crate(None, 0.55), basket(APPLE)]),
    lambda: ([basket(POTATO), gap(0.1), milk_can(), gap(0.05), crock(1.2, GREEN)], [bags(KRAFT, shade(CREAM, 0.72), KRAFT), gap(0.1), canisters(4, BLUE)], [jug(BROWN), jug(), gap(0.15), basket(cloth=BLUE), tins(2, stacked=1)], [bowls(2, BLUE), gap(0.1), jars(BEANS, CORN, BEET, HONEY, cloth=LINEN)]),
    lambda: ([sack(0.9), crate(None, 0.45, bottled=GREEN), pot()], [linens(CREAM, CREAM, LINEN), gap(0.1), jars(BEET, BEET, PEACH, cloth=RED), gap(0.06), crock(0.9)], [tins(5, stacked=4), gap(0.15), bags(shade(CREAM, 0.72), shade(CREAM, 0.72))], [plates(6), gap(0.2), canisters(2), basket()]),
    # the root cellar: roots, preserves and jugs, with gaps where things have been used up
    lambda: ([crate(POTATO), crate(CARROT)], [jars(BEET, BEET, BEET, BEET, PLUM, PLUM), gap(0.3), jars(BEET)], [jug(), jug(), gap(0.4), crock(1.1)], [crate(None, 0.55), gap(0.5)]),
    lambda: ([sack(1.0, KRAFT), sack(0.9, KRAFT), gap(0.3)], [loose(TURNIP, 8), gap(0.2), crock(1.1, GREEN, lid=False)], [jars(PEACH, PEACH, PEACH), gap(0.25), jars(CORN, CORN, BEANS, BEANS)], [gap(0.2), basket(ONION), gap(0.35), jug(BROWN)]),
    lambda: ([crock(1.45), crock(1.45), gap(0.1), crock(1.2, GREEN)], [crate(APPLE, 0.7), gap(0.3), bottles(GREEN, GREEN, BROWN)], [gap(0.3), jars(BEANS, BEANS, BEANS, BEANS), gap(0.3), pot()], [jug(), gap(0.5), basket(None, 0.9, KRAFT)]),
    lambda: ([crate(None, 0.60, bottled=BROWN), gap(0.2), milk_can(), milk_can()], [jars(HONEY, HONEY, HONEY, PEACH, PEACH), gap(0.4), jug()], [loose(ONION, 7), gap(0.2), loose(POTATO, 7)], [crock(), gap(0.3), crate(None, 0.5), gap(0.1)]),
    lambda: ([crate(TURNIP), gap(0.1), sack(0.95)], [gap(0.4), jug(BROWN), jug(BROWN), jug()], [jars(PLUM, BEET), gap(0.4), jars(PLUM, PLUM, BEET, BEET)], [basket(CARROT), gap(0.2), crate(None, 0.5, bottled=GREEN)]),
    lambda: ([sack(1.0), gap(0.3), basket(TURNIP, 1.05)], [crock(1.1, BLUE), gap(0.15), jars(CORN, CORN, CORN, CORN, cloth=LINEN), gap(0.2)], [bottles(BROWN, BROWN, GREEN, BROWN, GREEN, GREEN), gap(0.5), crock(0.9, lid=False)], [gap(0.6), crate(APPLE, 0.6)]),
    lambda: ([crate(CARROT, 0.6), gap(0.2), pot(), jug()], [basket(ONION, 0.95), gap(0.15), basket(POTATO, 0.95), gap(0.1)], [crock(1.0, GREEN), crock(1.0), gap(0.2), jars(BEANS, PEACH, BEET)], [jars(HONEY), gap(0.7), linens(KRAFT, LINEN, KRAFT)]),
]


parts = []
for k, shelves in enumerate(SHELF):
    c = stores.c = Piece(202 + k)
    case(); stock(shelves(), [y + 0.02 for y in SHELVES])
    o = finish(c, "pantry_shelf" if k == 0 else "pantry_shelf_%02d" % (k + 1), MAT, keep_blend=False)
    parts.append(o)
for k, o in enumerate(parts):                              # side by side for the pictures, pantry in front, cellar behind
    o.location = P((k % 7 if k < 6 else k - 6) * 1.95, 0, 0 if k < 6 else -30)
save_blend("pantry_shelf")
