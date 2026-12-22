"""Draws the player's body for review. Run: blender --background player.blend --python render_player.py -- <folder> [views]"""
import bpy, sys
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; want = args[1:]
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48; sc.eevee.use_gtao = True
sc.render.resolution_x, sc.render.resolution_y = 1000, 1000
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.45, 0.45, 1)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.5; sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 70; cam.data.clip_start = 0.01
L, R = Vector((0.27, -0.02, 0.87)), Vector((-0.27, -0.02, 0.87))
VIEWS = {  # name: (look at, direction to the camera, distance)
    "1_front": (Vector((0, 0, 0.92)), (0, -1, 0.05), 4.6),
    "2_left_hand_back": (L, (1, -0.25, 0.1), 0.75),
    "3_left_hand_palm": (L, (-1, -0.6, 0.0), 0.75),
    "4_left_hand_front": (L, (0.15, -1, 0.1), 0.75),
    "5_right_hand_back": (R, (-1, -0.25, 0.1), 0.75),
    "6_right_hand_front": (R, (-0.15, -1, 0.1), 0.75),
    "7_left_wrist": (L + Vector((0, 0, 0.10)), (1, -0.8, 0.2), 0.38),
    "9_watch": (L + Vector((0.02, 0, 0.09)), (1, -0.5, 0.35), 0.30),
    "10_right_strap": (R + Vector((-0.02, 0, 0.09)), (-1, -0.5, 0.35), 0.30),
    "8_left_fingertips_palm": (Vector((0.30, -0.09, 0.80)), (-1, -0.45, 0.0), 0.36),
}
for name, (look, d, dist) in VIEWS.items():
    if want and name not in want:
        continue
    cam.data.clip_start = 0.24 if name.startswith("8") else 0.01
    cam.location = look + Vector(d).normalized() * dist
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
    sun.rotation_euler = cam.rotation_euler
    sc.render.filepath = "%s/player_%s.png" % (out, name); bpy.ops.render.render(write_still=True)
print("DREW")
