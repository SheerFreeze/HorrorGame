"""Draws a row of pieces standing side by side in a .blend (the pantry shelves).
Run: blender --background <piece>.blend --python render_row.py -- <picture.png> <x of the middle> <z of the row> <width seen>"""
import bpy, sys, math, bmesh
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out, x, z, wide = args[0], float(args[1]), float(args[2]), float(args[3])
sc = bpy.context.scene; P = lambda a, b, d: (a, -d, b)
for label, pts, colour in (("floor", [(-9, 0, -6), (9, 0, -6), (9, 0, 12), (-9, 0, 12)], (0.16, 0.10, 0.06)), ("wall", [(-9, 0, -0.22), (9, 0, -0.22), (9, 5, -0.22), (-9, 5, -0.22)], (0.45, 0.42, 0.35))):
    bm = bmesh.new(); bm.faces.new([bm.verts.new(P(a + x, b, d + z)) for a, b, d in pts])
    me = bpy.data.meshes.new(label); bm.to_mesh(me); o = bpy.data.objects.new(label, me); sc.collection.objects.link(o)
    m = bpy.data.materials.new(label); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colour, 1); me.materials.append(m)
sc.render.engine = "CYCLES"; sc.cycles.samples = 32; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.25, 0.28, 1); sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
lamp = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "AREA")); sc.collection.objects.link(lamp)
lamp.data.energy = 130 * wide; lamp.data.size = wide * 0.7; lamp.data.color = (1, 0.92, 0.8); lamp.location = P(x, 2.6, z + 4.0)
lamp.rotation_euler = (Vector(P(x, 1.0, z)) - Vector(lamp.location)).to_track_quat("-Z", "Y").to_euler()
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50; pos = Vector(P(x, 1.45, z + wide * 50 / 36)); cam.location = pos; cam.rotation_euler = (Vector(P(x, 1.1, z)) - pos).to_track_quat("-Z", "Y").to_euler()
sc.render.resolution_x = 1800; sc.render.resolution_y = int(1800 * 2.5 / wide); sc.render.filepath = out; bpy.ops.render.render(write_still=True)
