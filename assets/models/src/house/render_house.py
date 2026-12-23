"""Draws the outside of the house: the walls from house_walls.blend with the porch from porch_structure.blend and
porch.blend (pillars and railing stood where the game has them), under plain stand-ins for the roofs, the glass and the ground.
Run: blender --background house_walls.blend --python render_house.py -- <folder> [name-prefix]
Points are written as in Godot (X, Y up, Z)."""
import bpy, sys, math, bmesh, os, re
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; prefix = args[1] if len(args) > 1 else "house"
HERE = os.path.dirname(os.path.abspath(__file__))
sc = bpy.context.scene; col = sc.collection


def P(x, y, z):
    return (x, -z, y)


def bring(blend, names):
    with bpy.data.libraries.load(os.path.join(HERE, blend)) as (src, dst):
        dst.objects = [n for n in src.objects if n in names]
    return [bpy.data.objects[n] for n in names]


for o in bring("porch_structure.blend", ["PorchFloor", "PorchBeam", "PorchCeiling"]):
    col.objects.link(o)
if os.path.exists(os.path.join(HERE, "house_garden.blend")):
    for o in bring("house_garden.blend", ["GardenCurb", "GardenMulch", "GardenBushes"]):
        col.objects.link(o)
if os.path.exists(os.path.join(HERE, "house_walkways.blend")):
    col.objects.link(bring("house_walkways.blend", ["Walkways"])[0])
HAS_ROOF = os.path.exists(os.path.join(HERE, "house_roof.blend"))
if HAS_ROOF:
    for o in bring("house_roof.blend", ["RoofShingles", "RoofTrim", "RoofChimney"]):
        col.objects.link(o)
post, rail = bring("porch.blend", ["PorchPost", "PorchRail"])
text = open(os.path.join(HERE, "..", "..", "..", "..", "scenes", "levels", "house", "porch.tscn"), encoding="utf-8").read()
for name, numbers in re.findall(r'\[node name="((?:Post|Rail)_\w+)"[^\]]*\]\s*transform = Transform3D\(([^)]*)\)', text):
    n = [float(v) for v in numbers.split(",")]
    o = (post if name.startswith("Post") else rail).copy(); col.objects.link(o)
    o.location = P(n[9], n[10], n[11])
    if abs(n[0]) < 0.5:
        o.rotation_euler.z = math.radians(90)


def flat(name, colour, rough=0.8):
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colour, 1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = rough
    return m


def plain(name, lo, hi, colour, rough=0.8):
    lo, hi = Vector(P(*lo)), Vector(P(*hi))
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector(((lo.x + hi.x) / 2 + v.co.x * (hi.x - lo.x), (lo.y + hi.y) / 2 + v.co.y * (hi.y - lo.y), (lo.z + hi.z) / 2 + v.co.z * (hi.z - lo.z)))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); o = bpy.data.objects.new(name, me); col.objects.link(o)
    me.materials.append(flat(name, colour, rough)); return o


def shape(name, faces, colour, rough=0.8):
    bm = bmesh.new()
    for f in faces:
        bm.faces.new([bm.verts.new(P(*p)) for p in f])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); o = bpy.data.objects.new(name, me); col.objects.link(o)
    me.materials.append(flat(name, colour, rough)); return o


LX, LZ = 57.0586, 32.1869
plain("inside", (0.03, 0.0, 0.03), (LX - 0.03, 8.5, LZ - 0.03), (0.012, 0.014, 0.018), 0.12)       # dark rooms behind glass
plain("slab_front", (-7.3152, -0.3, LZ), (64.3738, 0, 39.5021), (0.10, 0.10, 0.10))
plain("slab_left", (-7.3152, -0.3, 7.3152), (0, 0, LZ), (0.10, 0.10, 0.10))
plain("slab_right", (LX, -0.3, 7.3152), (64.3738, 0, LZ), (0.10, 0.10, 0.10))
plain("ground", (-90, -0.5, -70), (150, -0.02, 130), (0.05, 0.06, 0.04))
dark = (0.06, 0.06, 0.07)
# the main roof and the gable over the front door, as the gray-box has them
shape("roof", [[(-0.75, 8.4843 - (0.02 if HAS_ROOF else 0), -0.75), (LX + 0.75, 8.4843, -0.75), (LX + 0.75, 15.2873, 16.0934), (-0.75, 15.2873, 16.0934)],
               [(-0.75, 8.4843, 32.9369), (LX + 0.75, 8.4843, 32.9369), (LX + 0.75, 15.2873, 16.0934), (-0.75, 15.2873, 16.0934)],
               [(21.1956, 8.371, 32.9369), (30.7238, 13.8722, 32.9369), (30.7238, 13.8722, 16.1), (21.1956, 8.371, 16.1)],
               [(40.2521, 8.371, 32.9369), (30.7238, 13.8722, 32.9369), (30.7238, 13.8722, 16.1), (40.2521, 8.371, 16.1)]], dark)
# the porch roof's top
K = 1.2 / 7.7152
shape("porch_roof", [[(0, 4.95, 6.9152), (0, 4.95, LZ), (-7.7152, 3.75, LZ + 7.7152), (-7.7152, 3.75, 6.9152)],
                     [(0, 4.95, LZ), (LX, 4.95, LZ), (LX + 7.7152, 3.75, LZ + 7.7152), (-7.7152, 3.75, LZ + 7.7152)],
                     [(LX, 4.95, LZ), (LX, 4.95, 6.9152), (LX + 7.7152, 3.75, 6.9152), (LX + 7.7152, 3.75, LZ + 7.7152)]], dark)
# the gray-box property's turnaround, service road and garage, roughly
bm = bmesh.new(); bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=13.4)
me = bpy.data.meshes.new("turnaround"); bm.to_mesh(me); o = bpy.data.objects.new("turnaround", me); col.objects.link(o)
o.location = P(28.5, 0.0, 60.0); me.materials.append(flat("road", (0.09, 0.085, 0.08)))
plain("service_road", (70.6, -0.1, -30), (75.9, 0.0, 50), (0.09, 0.085, 0.08))
plain("garage", (-42, 0, 45.5), (-26, 5, 58.5), (0.5, 0.5, 0.47))
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 40; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); col.objects.link(sun); sun.data.energy = 3.0; sun.data.angle = math.radians(3)
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); col.objects.link(torch)
torch.data.energy = 1400; torch.data.spot_size = math.radians(42); torch.data.spot_blend = 0.45; torch.data.color = (1, 0.93, 0.8); torch.data.shadow_soft_size = 0.02
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam; cam.data.clip_start = 0.02; cam.data.clip_end = 500


def shot(name, pos, look, lens, dark=False, sun_from=(-40, 62), w=1100, h=700):
    pos, look = Vector(P(*pos)), Vector(P(*look))
    cam.location = pos; cam.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
    back.inputs[0].default_value = (0.002, 0.002, 0.004, 1) if dark else (0.55, 0.62, 0.72, 1); back.inputs[1].default_value = 1.0 if dark else 0.7
    sun.hide_render = dark; torch.hide_render = not dark
    sun.rotation_euler = (math.radians(sun_from[1]), 0, math.radians(sun_from[0]))
    torch.location = pos + Vector((0, 0, -0.14)); torch.rotation_euler = cam.rotation_euler
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = "%s/%s_%s.png" % (out, prefix, name); bpy.ops.render.render(write_still=True)
    print("DREW", name)


if prefix == "porchroof":
    shot("1_front_corner", (-16, 1.65, 50), (0.0, 3.6, 36.0), 24)
    shot("2_above_corner", (-18, 14, 54), (2.0, 4.0, 32.0), 26)
    shot("3_eave_close", (-10.5, 1.65, 30.0), (-7.6, 3.7, 26.0), 28)
    shot("4_flashlight_eave", (-10.5, 1.65, 44.0), (-6.5, 3.9, 39.0), 24, dark=True)
elif prefix == "roof":
    shot("1_front", (-14, 1.65, 66), (27, 9.0, 30), 22)
    shot("2_above_front", (58, 24, 62), (26, 10.5, 22), 26)
    shot("3_back_corner", (-9, 1.65, -11), (3.0, 9.5, 2.0), 24, sun_from=(140, 62))
    shot("4_eave_close", (4.5, 1.65, -3.2), (0.4, 8.3, -0.6), 30, sun_from=(140, 62))
    shot("5_chimney", (4.0, 17.5, 39.5), (11.4, 14.6, 30.9), 30)
    shot("6_flashlight_eave", (3.5, 1.65, -4.0), (0.3, 8.2, -0.5), 28, dark=True)
elif prefix == "siding":
    shot("1_front", (-22, 3.0, 62), (24, 6.0, 30), 24)
    shot("2_left_gable", (-30, 1.65, 18), (0, 9.5, 16), 24)
    shot("3_back_eave", (15.5, 1.65, -9.5), (22.0, 7.0, 0), 24, sun_from=(140, 62))
    shot("4_back_corner", (-7.5, 1.65, -8.5), (2.0, 4.6, 0.5), 24, sun_from=(140, 62))
    shot("5_back_close", (15.5, 1.65, -5.5), (20.5, 2.3, 0), 24, sun_from=(140, 62))
    shot("6_flashlight_eave", (-4.0, 1.65, -6.0), (4.0, 7.6, 0), 22, dark=True)
elif prefix == "walks":
    shot("1_front_walk", (31.6, 1.65, 50.5), (30.6, 0.6, 41.5), 20)
    shot("2_garage_walk", (-23.0, 1.65, 52.0), (-6.0, 0.0, 45.0), 20)
    shot("3_mudroom_walk", (73.0, 1.65, 29.5), (65.0, 0.6, 27.4), 20)
    shot("4_back_landing", (24.5, 1.65, -8.5), (20.3, 0.5, -1.0), 20, sun_from=(140, 62))
    shot("5_flashlight_front", (30.9, 1.65, 46.4), (30.7, 0.3, 42.0), 20, dark=True)
    shot("6_flashlight_stones", (-3.0, 1.65, 44.2), (6.0, 0.0, 43.2), 20, dark=True)
else:
    shot("1_front", (-22, 3.0, 62), (24, 5.0, 30), 24)
    shot("2_back", (70, 2.2, -22), (36, 4.2, 0), 24, sun_from=(140, 62))
    shot("3_back_close", (15.5, 1.65, -5.5), (20.5, 2.3, 0), 24, sun_from=(140, 62))
    shot("4_back_corner", (-7.5, 1.65, -8.5), (2.0, 3.6, 0.5), 24, sun_from=(140, 62))
    shot("5_flashlight_corner", (-3.0, 1.65, -4.5), (1.6, 2.4, 0), 22, dark=True)
    shot("6_flashlight_back", (25.5, 1.65, -6.0), (21.5, 2.6, 0), 22, dark=True)
print("DONE")
