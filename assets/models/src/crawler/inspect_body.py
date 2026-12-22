# Looks at the Meshy body: sizes, counts, and pictures from the front, the side and of the face.
# Run: blender --background --factory-startup --python inspect_body.py -- <glb> <out folder>
import bpy, sys, os, math
from mathutils import Vector
glb, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene
meshes = [o for o in sc.objects if o.type == "MESH"]
for o in sc.objects:
    print("OBJ", o.type, o.name, "parent", o.parent.name if o.parent else None, [round(v, 3) for v in o.scale])
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for o in meshes:
    me = o.data
    print("MESH", o.name, "verts", len(me.vertices), "tris", sum(len(p.vertices) - 2 for p in me.polygons), "mats", [m.name for m in me.materials], "uv", len(me.uv_layers))
    for v in me.vertices:
        w = o.matrix_world @ v.co
        for i in range(3):
            lo[i] = min(lo[i], w[i]); hi[i] = max(hi[i], w[i])
print("BOUNDS", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
for im in bpy.data.images:
    print("IMAGE", im.name, im.size[0], im.size[1])
print("ARMATURES", [o.name for o in sc.objects if o.type == "ARMATURE"])
# width profile by height, to find the head, shoulders and hands
import collections
o = meshes[0]; H = hi.z - lo.z
rows = collections.defaultdict(lambda: [1e9, -1e9, 1e9, -1e9])
for v in o.data.vertices:
    w = o.matrix_world @ v.co
    k = int((w.z - lo.z) / H * 20)
    r = rows[k]; r[0] = min(r[0], w.x); r[1] = max(r[1], w.x); r[2] = min(r[2], w.y); r[3] = max(r[3], w.y)
for k in sorted(rows):
    print("ROW z=%.2f x %.2f..%.2f y %.2f..%.2f" % (lo.z + (k + 0.5) / 20 * H, *rows[k]))

sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.resolution_x = 900; sc.render.resolution_y = 1100
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.5, 0.5, 1)
c = (lo + hi) / 2
def cam(loc, tgt, lens):
    d = bpy.data.cameras.new("C"); ob = bpy.data.objects.new("C", d); sc.collection.objects.link(ob)
    ob.location = loc; ob.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); d.lens = lens; sc.camera = ob
def lamp(loc, e):
    d = bpy.data.lights.new("L", "AREA"); d.energy = e; d.size = H
    ob = bpy.data.objects.new("L", d); sc.collection.objects.link(ob); ob.location = loc
    ob.rotation_euler = (c - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
D = H * 2.6
lamp((c.x + D * .5, c.y - D, c.z + H * .6), 600 * H * H); lamp((c.x - D * .6, c.y - D * .5, c.z), 200 * H * H)
head = Vector((c.x, c.y, lo.z + H * 0.93))
for name, loc, tgt, lens in (("front", (c.x, c.y - D, c.z), c, 50), ("side", (c.x + D, c.y, c.z), c, 50), ("back", (c.x, c.y + D, c.z), c, 50),
                             ("face", (c.x, c.y - H * 0.55, head.z), head, 60), ("face_side", (c.x + H * 0.4, c.y - H * 0.4, head.z), head, 60)):
    cam(loc, tgt, lens); sc.render.filepath = os.path.join(OUT, "crawler_raw_" + name + ".png"); bpy.ops.render.render(write_still=True)
