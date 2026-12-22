"""Measures a Meshy glb and draws it from a few sides.
Run: blender --background --factory-startup --python inspect_player.py -- <glb> <folder> <name> [hand]"""
import bpy, sys, math
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
path, out, name = args[0], args[1], args[2]
hand = len(args) > 3
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=path)
sc = bpy.context.scene
meshes = [o for o in sc.objects if o.type == "MESH"]
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
for o in meshes:
    me = o.data; me.calc_loop_triangles()
    print("MESH", o.name, "verts", len(me.vertices), "tris", len(me.loop_triangles), "mats", [m.name for m in me.materials])
    for v in me.vertices:
        p = o.matrix_world @ v.co
        for i in range(3):
            lo[i] = min(lo[i], p[i]); hi[i] = max(hi[i], p[i])
print("BOUNDS", [round(x, 3) for x in lo], [round(x, 3) for x in hi], "size", [round(x, 3) for x in hi - lo])
for im in bpy.data.images: print("IMG", im.name, im.size[:])
print("ARMATURES", [o.name for o in sc.objects if o.type == "ARMATURE"])
mid = (lo + hi) / 2; size = max(hi - lo)
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.eevee.use_gtao = True
sc.render.resolution_x, sc.render.resolution_y = (1100, 1100)
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.5, 1)
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.5; sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 60; cam.data.clip_start = 0.01
def shot(tag, direction, look=None, dist=2.4, up="Y"):
    look = look or mid
    d = Vector(direction).normalized()
    cam.location = look + d * size * dist
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", up).to_euler()
    sun.rotation_euler = cam.rotation_euler
    sc.render.filepath = "%s/%s_%s.png" % (out, name, tag); bpy.ops.render.render(write_still=True)
if hand:
    for tag, d in (("y_plus", (0, 1, 0)), ("y_minus", (0, -1, 0))):
        shot(tag, d)
else:
    shot("front", (0, -1, 0.1)); shot("back", (0, 1, 0.1)); shot("side", (1, 0, 0.1))
    for sx, tag in ((1, "hand_left"), (-1, "hand_right")):
        hand_at = Vector((lo.x if sx < 0 else hi.x, mid.y, 0)); 
        zs = [ (o.matrix_world @ v.co) for o in meshes for v in o.data.vertices if abs((o.matrix_world @ v.co).x - hand_at.x) < size * 0.04]
        c = sum(zs, Vector()) / len(zs)
        for t2, d in (("top", (sx * 0.3, -0.2, 1)), ("under", (sx * 0.3, -0.2, -1)), ("front", (0, -1, 0.2)), ("back", (0, 1, 0.2))):
            shot(tag + "_" + t2, d, look=c - Vector((sx * size * 0.03, 0, 0)), dist=0.28)
print("DONE")
