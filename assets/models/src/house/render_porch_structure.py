"""Draws the whole porch: the floor, beam and ceiling from porch_structure.blend with the pillars and railing from
porch.blend stood where the game has them (read from scenes/levels/house/porch.tscn), against a plain house.
Run: blender --background porch_structure.blend --python render_porch_structure.py -- <folder> [name-prefix]
Points are written as in Godot (X, Y up, Z)."""
import bpy, sys, math, bmesh, os, re
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; prefix = args[1] if len(args) > 1 else "porchall"
HERE = os.path.dirname(os.path.abspath(__file__))
sc = bpy.context.scene; col = sc.collection


def P(x, y, z):
    return (x, -z, y)


pieces = os.path.join(HERE, "porch.blend")
with bpy.data.libraries.load(pieces) as (src, dst):
    dst.objects = [n for n in src.objects if n in ("PorchPost", "PorchRail")]
post = bpy.data.objects["PorchPost"]; rail = bpy.data.objects["PorchRail"]
text = open(os.path.join(HERE, "..", "..", "..", "..", "scenes", "levels", "house", "porch.tscn"), encoding="utf-8").read()
count = 0
for name, numbers in re.findall(r'\[node name="((?:Post|Rail)_\w+)"[^\]]*\]\s*transform = Transform3D\(([^)]*)\)', text):
    n = [float(v) for v in numbers.split(",")]
    o = (post if name.startswith("Post") else rail).copy(); col.objects.link(o)
    o.location = P(n[9], n[10], n[11])
    if abs(n[0]) < 0.5:
        o.rotation_euler.z = math.radians(90)
    count += 1
print("PLACED", count)


def plain(name, lo, hi, colour, rough=0.8):
    lo, hi = Vector(P(*lo)), Vector(P(*hi))
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector(((lo.x + hi.x) / 2 + v.co.x * (hi.x - lo.x), (lo.y + hi.y) / 2 + v.co.y * (hi.y - lo.y), (lo.z + hi.z) / 2 + v.co.z * (hi.z - lo.z)))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); o = bpy.data.objects.new(name, me); col.objects.link(o)
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colour, 1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = rough
    me.materials.append(m); return o


plain("house", (0, 0, 2), (57.0586, 9, 32.1869), (0.60, 0.60, 0.56))
plain("slab_front", (-7.3152, -0.3, 32.1869), (64.3738, 0, 39.5021), (0.10, 0.10, 0.10))
plain("slab_left", (-7.3152, -0.3, 7.3152), (0, 0, 32.1869), (0.10, 0.10, 0.10))
plain("slab_right", (57.0586, -0.3, 7.3152), (64.3738, 0, 32.1869), (0.10, 0.10, 0.10))
plain("ground", (-80, -0.5, -40), (140, -0.02, 120), (0.05, 0.06, 0.04))
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 40; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); col.objects.link(sun); sun.data.energy = 3.0; sun.data.angle = math.radians(3)
sun.rotation_euler = (math.radians(62), 0, math.radians(-40))
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); col.objects.link(torch)
torch.data.energy = 1400; torch.data.spot_size = math.radians(42); torch.data.spot_blend = 0.45; torch.data.color = (1, 0.93, 0.8); torch.data.shadow_soft_size = 0.02
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam; cam.data.clip_start = 0.02; cam.data.clip_end = 400


def shot(name, pos, look, lens, dark=False, w=1100, h=700):
    pos, look = Vector(P(*pos)), Vector(P(*look))
    cam.location = pos; cam.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
    back.inputs[0].default_value = (0.002, 0.002, 0.004, 1) if dark else (0.55, 0.62, 0.72, 1); back.inputs[1].default_value = 1.0 if dark else 0.7
    sun.hide_render = dark; torch.hide_render = not dark
    torch.location = pos + cam.matrix_world.to_quaternion() @ Vector((0.16, -0.14, 0)) if False else pos + Vector((0, 0, -0.14))
    torch.rotation_euler = cam.rotation_euler
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = "%s/%s_%s.png" % (out, prefix, name); bpy.ops.render.render(write_still=True)
    print("DREW", name)


shot("1_yard", (-17, 2.3, 51), (4, 2.2, 36), 24)
shot("2_along", (-3.2, 1.65, 35.6), (30, 1.9, 36.6), 20)
shot("3_floor", (-4.6, 1.15, 36.9), (-6.7, 0.0, 39.0), 28)
shot("4_ceiling", (-2.2, 1.5, 34.6), (-6.9, 3.75, 39.1), 22)
shot("5_flashlight_along", (-3.2, 1.65, 35.6), (30, 1.9, 36.6), 20, dark=True)
shot("6_flashlight_corner", (-2.6, 1.65, 34.8), (-6.8, 1.9, 39.0), 20, dark=True)
print("DONE")
