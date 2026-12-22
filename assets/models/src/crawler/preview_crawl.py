"""Draws the crawl loop as pictures. Run: blender --background crawler.blend --python preview_crawl.py -- <folder> [step]"""
import bpy, sys
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1]; step = int(sys.argv[sys.argv.index("--") + 2]) if len(sys.argv) > sys.argv.index("--") + 2 else 1
sc = bpy.context.scene
if len(sys.argv) > sys.argv.index("--") + 3:
    act = bpy.data.actions[sys.argv[sys.argv.index("--") + 3]]; bpy.data.objects["CrawlerRig"].animation_data.action = act; sc.frame_end = int(act.frame_range[1]) - 1
name = bpy.data.objects["CrawlerRig"].animation_data.action.name
sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 16
sc.render.resolution_x, sc.render.resolution_y = 1280, 480
sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.35, 0.35, 1)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3; sc.collection.objects.link(sun); sun.rotation_euler = (0.7, 0, 0.6)
import bmesh
me = bpy.data.meshes.new("floor"); bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=6); bm.to_mesh(me)
floor = bpy.data.objects.new("floor", me); sc.collection.objects.link(floor)
mat = bpy.data.materials.new("floor"); mat.diffuse_color = (0.22, 0.2, 0.18, 1); me.materials.append(mat)
cams = []
for pos, look in (((2.6, -0.25, 0.55), (0, -0.25, 0.42)), ((1.5, -2.6, 0.9), (0, -0.2, 0.4))):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); cam.data.lens = 40
    cam.location = pos; cam.rotation_euler = (Vector(look) - cam.location).to_track_quat("-Z", "Y").to_euler(); cams.append(cam)
sc.render.resolution_x = 640
for frame in range(sc.frame_start, sc.frame_end + 1, step):
    sc.frame_set(frame)
    for i, cam in enumerate(cams):
        sc.camera = cam; sc.render.filepath = "%s/%s_%s_%02d.png" % (out, name, "ab"[i], frame); bpy.ops.render.render(write_still=True)
print("DREW", sc.frame_start, sc.frame_end)
