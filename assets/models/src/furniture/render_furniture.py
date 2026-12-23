"""Draws one piece of furniture on a plank-coloured floor: three views in a lit room and one by flashlight.
Run: blender --background <piece>.blend --python render_furniture.py -- <folder> <piece> [height of the piece]"""
import bpy, sys, math, bmesh
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out, name = args[0], args[1]; tall = float(args[2]) if len(args) > 2 else 1.3
sc = bpy.context.scene; col = sc.collection


def P(x, y, z):
    return (x, -z, y)


def flat(label, colour, rough):
    m = bpy.data.materials.new(label); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*colour, 1); b.inputs["Roughness"].default_value = rough
    return m


for label, pts, colour in (("floor", [(-6, 0, -6), (6, 0, -6), (6, 0, 6), (-6, 0, 6)], (0.16, 0.10, 0.06)), ("wall", [(-6, 0, -1.2), (6, 0, -1.2), (6, 4, -1.2), (-6, 4, -1.2)], (0.50, 0.47, 0.37))):
    bm = bmesh.new(); bm.faces.new([bm.verts.new(P(*p)) for p in pts])
    me = bpy.data.meshes.new(label); bm.to_mesh(me); o = bpy.data.objects.new(label, me); col.objects.link(o); me.materials.append(flat(label, colour, 0.6))
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
lamp = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "AREA")); col.objects.link(lamp)
lamp.data.energy = 300; lamp.data.size = 1.5; lamp.data.color = (1, 0.90, 0.75); lamp.location = P(1.2, 2.8, 2.0)
lamp.rotation_euler = (Vector(P(0, tall / 2, 0)) - Vector(lamp.location)).to_track_quat("-Z", "Y").to_euler()
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); col.objects.link(torch)
torch.data.energy = 300; torch.data.spot_size = math.radians(42); torch.data.spot_blend = 0.45; torch.data.color = (1, 0.93, 0.8); torch.data.shadow_soft_size = 0.02
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam; cam.data.clip_start = 0.02


def shot(label, pos, look, lens, dark=False):
    pos, look = Vector(P(*pos)), Vector(P(*look))
    cam.location = pos; cam.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
    back.inputs[0].default_value = (0.25, 0.25, 0.28, 1); back.inputs[1].default_value = 0.02 if dark else 0.5
    lamp.hide_render = dark; torch.hide_render = not dark
    torch.location = pos + Vector((0, 0, -0.14)); torch.rotation_euler = cam.rotation_euler
    sc.render.resolution_x, sc.render.resolution_y = 825, 660
    sc.render.filepath = "%s/%s_%s.png" % (out, name, label); bpy.ops.render.render(write_still=True)


d = max(1.6, tall * 1.5)
shot("1_front", (d * 0.75, tall * 0.9, d), (0, tall * 0.48, 0), 35)
shot("2_back", (-d * 0.8, tall * 0.8, -d * 0.55 + 0.0), (0, tall * 0.48, 0), 35) if False else shot("2_side", (-d * 1.05, tall * 0.7, d * 0.35), (0, tall * 0.48, 0), 35)
shot("3_close", (d * 0.32, tall * 0.95, d * 0.42), (0, tall * 0.5, 0), 35)
shot("4_flashlight", (d * 0.5, 1.6, d * 1.25), (0, tall * 0.45, 0), 30, dark=True)
print("DONE")
