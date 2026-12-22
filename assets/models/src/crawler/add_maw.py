"""Puts the fleshy maw (a Meshy piece: a bowl of rings and teeth, open toward the front) inside the Crawler's head,
where it shows once the face has opened. It is shaped to the opening the four flaps leave: its rim follows the edge
of the face all the way round, so the whole opening is maw. Run after build_crawler.py; needs meshy/maw/maw.glb.
It can be run again on a finished crawler.blend (the actions stay as they are); export_crawler.py comes after.

Run: blender --background crawler.blend --python add_maw.py"""
import bpy, bmesh, os, math
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
DEPTH = 0.07           # how far the bowl goes back into the head
INSIDE = 0.96          # the rim stays this much inside the opening's edge, so it never shows through the skin of a shut face
TAPER = 0.22           # the bowl narrows this much just behind its rim: the skull does too, at the jaw and the crown
BINS = 72
rig = bpy.data.objects["CrawlerRig"]; body = bpy.data.objects["CrawlerBody"]
old = bpy.data.objects.get("CrawlerMaw")
if old:
    bpy.data.objects.remove(old)

# build_crawler.py leaves a dark hollow behind the face. It lay in front of the maw and hid all but a ring of it, so it goes:
# the maw is what is behind the face now.
# (It is the flesh that hangs on the head bone alone; the insides of the flaps also hang on a flap bone.)
me = body.data
head_group = body.vertex_groups["head"].index
flesh = [i for i, m in enumerate(me.materials) if m.name == "crawler_flesh"][0]
bm = bmesh.new(); bm.from_mesh(me); dl = bm.verts.layers.deform.verify()
hollow = [f for f in bm.faces if f.material_index == flesh and all(list(v[dl].keys()) == [head_group] for v in f.verts)]
if hollow:
    bmesh.ops.delete(bm, geom=hollow, context="FACES")
    normals = None
    bm.to_mesh(me)
print("HOLLOW", len(hollow), "faces taken out")
bm.free()

# The opening: the points of the face that lie on the edge of the flaps (a flap bone holds them, with no weight yet).
flaps = {g.index for g in body.vertex_groups if g.name.startswith("flap_")}
edge = [v.co.copy() for v in me.vertices if any(g.group in flaps for g in v.groups) and sum(g.weight for g in v.groups if g.group in flaps) < 1e-4]
middle_z = rig.data.bones["tongue_01"].head_local.z          # the tongue comes out through the maw's middle
middle_y = max(p.y for p in edge)


def by_angle(points, value):
    """One number per direction round the middle: value() picks among the points that lie that way; gaps are filled in."""
    bins = [None] * BINS
    for x, z, val in points:
        i = int((math.atan2(z, x) % math.tau) / math.tau * BINS) % BINS
        bins[i] = val if bins[i] is None else value(bins[i], val)
    for i in range(BINS):
        if bins[i] is None:
            a = next(bins[(i - k) % BINS] for k in range(1, BINS) if bins[(i - k) % BINS] is not None)
            b = next(bins[(i + k) % BINS] for k in range(1, BINS) if bins[(i + k) % BINS] is not None)
            bins[i] = (a + b) / 2
    return [(bins[i - 1] + 2 * bins[i] + bins[(i + 1) % BINS]) / 4 for i in range(BINS)]


def at(bins, x, z):
    t = (math.atan2(z, x) % math.tau) / math.tau * BINS - 0.5
    i = int(math.floor(t)); f = t - i
    return bins[i % BINS] * (1 - f) + bins[(i + 1) % BINS] * f


open_r = by_angle([(p.x, p.z - middle_z, math.hypot(p.x, p.z - middle_z)) for p in edge], min)
open_y = by_angle([(p.x, p.z - middle_z, p.y) for p in edge], min)

have = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "meshy", "maw", "maw.glb"))
new = [o for o in bpy.data.objects if o not in have]
maw = next(o for o in new if o.type == "MESH")
maw.data.transform(maw.matrix_world.copy())
maw.parent = None; maw.matrix_world = Matrix()
for o in new:
    if o is not maw:
        bpy.data.objects.remove(o)
co = [v.co.copy() for v in maw.data.vertices]
cx = (min(c.x for c in co) + max(c.x for c in co)) / 2; cz = (min(c.z for c in co) + max(c.z for c in co)) / 2
front = min(c.y for c in co); deep = max(c.y for c in co) - front
maw_r = by_angle([(c.x - cx, c.z - cz, math.hypot(c.x - cx, c.z - cz)) for c in co if c.y - front < 0.12 * deep], max)
for v, c in zip(maw.data.vertices, co):
    x, z = c.x - cx, c.z - cz
    r = math.hypot(x, z)
    out = r / at(maw_r, x, z)                              # 0 in the middle, 1 on the rim
    back = (c.y - front) / deep                            # 0 at the rim, 1 at the bowl's deepest
    reach = out * at(open_r, x, z) * INSIDE * (1.0 - TAPER * min(1.0, back * 3.0))
    k = reach / r if r > 1e-9 else 0.0
    rim_y = at(open_y, x, z) + 0.004                       # just behind the skin's edge, which is further forward at the chin
    y = middle_y + (rim_y - middle_y) * min(1.0, out) ** 2 + (c.y - front) / deep * DEPTH
    v.co = Vector((x * k, y, middle_z + z * k))
# Whatever still reaches the skin from inside (the skull is narrow at the jaw) is drawn back under it.
from mathutils.bvhtree import BVHTree
skin = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
pulled = 0
for v in maw.data.vertices:
    start = Vector((0.0, v.co.y, middle_z)); way = v.co - start; far = way.length
    if far < 1e-6:
        continue
    hit = skin.ray_cast(start, way / far, far + 0.004)
    if hit[0] is not None:
        v.co = start + way / far * max(0.0, hit[3] - 0.004); pulled += 1
print("PULLED IN", pulled, "points")
maw.name = "CrawlerMaw"; maw.data.name = "CrawlerMaw"
for m in maw.data.materials:
    m.name = "crawler_maw"
    for node in m.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image and max(node.image.size) > 1024:
            node.image.scale(1024, 1024)
for p in maw.data.polygons:
    p.use_smooth = True
maw.vertex_groups.new(name="head").add(range(len(maw.data.vertices)), 1.0, "REPLACE")
maw.parent = rig
maw.modifiers.new("Armature", "ARMATURE").object = rig
lo = [min(v.co[i] for v in maw.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in maw.data.vertices) for i in range(3)]
print("OPENING", len(edge), "edge points, widest", round(max(open_r), 3), "narrowest", round(min(open_r), 3))
print("MAW", len(maw.data.polygons), "tris, from", [round(v, 3) for v in lo], "to", [round(v, 3) for v in hi])
bpy.ops.wm.save_mainfile()
print("SAVED")
