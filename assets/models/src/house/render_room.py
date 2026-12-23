"""Draws a room built by one of the room scripts, from inside: under a ceiling lamp and by flashlight.
Run: blender --background bedroom2.blend --python render_room.py -- <folder> <name-prefix>
Points are written as in Godot (X, Y up, Z)."""
import bpy, sys, math
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out, prefix = args[0], args[1]
sc = bpy.context.scene; col = sc.collection


def P(x, y, z):
    return (x, -z, y)


sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
lamp = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "POINT")); col.objects.link(lamp)
lamp.data.energy = 260; lamp.data.color = (1, 0.86, 0.66); lamp.data.shadow_soft_size = 0.12
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); col.objects.link(torch)
torch.data.energy = 500; torch.data.spot_size = math.radians(42); torch.data.spot_blend = 0.45; torch.data.color = (1, 0.93, 0.8); torch.data.shadow_soft_size = 0.02
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam; cam.data.clip_start = 0.02; cam.data.clip_end = 100


def shot(name, pos, look, lens, dark=False, lamp_at=(13.0, 8.0, 5.5)):
    pos, look = Vector(P(*pos)), Vector(P(*look))
    cam.location = pos; cam.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
    back.inputs[0].default_value = (0.02, 0.03, 0.06, 1); back.inputs[1].default_value = 0.15 if dark else 0.6
    lamp.hide_render = dark; torch.hide_render = not dark; lamp.location = P(*lamp_at)
    torch.location = pos + Vector((0, 0, -0.14)); torch.rotation_euler = cam.rotation_euler
    sc.render.resolution_x, sc.render.resolution_y = 825, 525
    sc.render.filepath = "%s/%s_%s.png" % (out, prefix, name); bpy.ops.render.render(write_still=True)


if prefix == "bedroom2":
    shot("1_from_door", (16.9, 6.45, 8.4), (10.5, 6.0, 3.0), 16)
    shot("2_to_door", (9.0, 6.45, 5.0), (17.4, 6.2, 8.6), 18)
    shot("3_window", (14.6, 6.45, 4.2), (13.7, 6.6, 0.1), 20)
    shot("4_closet_door", (12.6, 6.45, 7.2), (8.8, 6.0, 3.7), 20)
    shot("5_flashlight_door", (11.0, 6.45, 6.0), (17.4, 6.0, 8.6), 18, dark=True)
    shot("6_flashlight_corner", (13.5, 6.45, 6.5), (8.0, 5.6, 9.9), 18, dark=True)
print("DONE")
