"""Draws the porch pieces set up as on the house: three pillars, railing between, a beam, a floor and a wall behind.
Run: blender --background porch.blend --python render_porch.py -- <folder>"""
import bpy, sys, math, bmesh
from mathutils import Vector
out = sys.argv[sys.argv.index("--") + 1]
sc = bpy.context.scene; col = sc.collection
post, rail = bpy.data.objects["PorchPost"], bpy.data.objects["PorchRail"]


def plain(name, lo, hi, colour, rough=0.8):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    lo, hi = Vector(lo), Vector(hi)
    for v in bm.verts:
        v.co = Vector(((lo.x + hi.x) / 2 + v.co.x * (hi.x - lo.x), (lo.y + hi.y) / 2 + v.co.y * (hi.y - lo.y), (lo.z + hi.z) / 2 + v.co.z * (hi.z - lo.z)))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); o = bpy.data.objects.new(name, me); col.objects.link(o)
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colour, 1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = rough
    me.materials.append(m); return o


for i, x in enumerate((-3.6, 3.6)):
    o = post.copy(); col.objects.link(o); o.location.x = x
for x in (-1.8, 1.8):
    o = rail.copy(); col.objects.link(o); o.location.x = x
col.objects.unlink(rail)
plain("floor", (-7, -0.6, -0.2), (7, 3.0, 0.0), (0.16, 0.13, 0.11))
plain("ground", (-30, -30, -0.6), (30, -0.6, -0.45), (0.05, 0.06, 0.04))
plain("beam", (-7, -0.1, 3.45), (7, 0.1, 3.71), (0.72, 0.70, 0.64))
plain("ceiling", (-7, -0.6, 3.71), (7, 3.0, 3.8), (0.6, 0.6, 0.56))
plain("wall", (-7, 2.9, 0.0), (7, 3.0, 3.71), (0.62, 0.62, 0.58))
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); col.objects.link(sun); sun.data.energy = 3.0; sun.data.angle = math.radians(3)
sun.rotation_euler = (math.radians(58), 0, math.radians(-35))
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); col.objects.link(torch)
torch.data.energy = 900; torch.data.spot_size = math.radians(38); torch.data.spot_blend = 0.45; torch.data.color = (1, 0.93, 0.8); torch.data.shadow_soft_size = 0.02
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam; cam.data.clip_start = 0.02


def shot(name, pos, look, lens, dark=False, w=1100, h=800):
    cam.location = pos; cam.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
    back.inputs[0].default_value = (0.002, 0.002, 0.004, 1) if dark else (0.55, 0.62, 0.72, 1); back.inputs[1].default_value = 1.0 if dark else 0.6
    sun.hide_render = dark; torch.hide_render = not dark
    torch.location = Vector(pos) + Vector((0.16, 0, -0.14)); torch.rotation_euler = cam.rotation_euler
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = "%s/porch_%s.png" % (out, name); bpy.ops.render.render(write_still=True)


shot("1_whole", (-3.2, -7.5, 1.8), (0.2, 0, 1.75), 28)
shot("2_pillar", (-1.6, -3.6, 1.6), (0, 0, 1.75), 35, w=700, h=1000)
shot("3_base", (-0.75, -1.1, 0.75), (0, 0, 0.32), 40)
shot("4_capital", (-0.9, -1.5, 2.6), (0, 0, 3.25), 45)
shot("5_rail", (0.6, -1.6, 1.45), (1.5, 0, 0.6), 35)
shot("6_flashlight", (-1.2, -3.4, 1.65), (0.3, 0, 1.3), 24, dark=True)
print("DREW")
