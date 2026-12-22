# Renders review pictures of pistol.blend into the folder given after "--".
# Run: blender --background pistol.blend --python render_pistol.py -- <out folder> [view names]
import bpy, sys, os, math
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; WANT = args[1:]
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 96
sc.cycles.use_denoising = True
sc.render.resolution_x = 1280; sc.render.resolution_y = 720
sc.view_settings.view_transform = "Filmic"
root = bpy.data.objects["PistolModel"]
world = bpy.data.worlds.new("W"); sc.world = world; world.use_nodes = True
bg = world.node_tree.nodes["Background"]

def mat(name, color, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough
    return m

def plane(size, loc, rot, m):
    bpy.ops.mesh.primitive_plane_add(size=size, location=loc, rotation=rot); o = bpy.context.object; o.data.materials.append(m); return o

def light(kind, loc, target, energy, **kw):
    d = bpy.data.lights.new(kind, kind); d.energy = energy
    for k, v in kw.items(): setattr(d, k, v)
    o = bpy.data.objects.new(kind, d); sc.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); return o

def camera(loc, target, lens=None, vfov=None):
    d = bpy.data.cameras.new("Cam"); o = bpy.data.objects.new("Cam", d); sc.collection.objects.link(o)
    o.location = loc; o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    d.clip_start = 0.01
    if lens: d.lens = lens
    if vfov: d.sensor_fit = "VERTICAL"; d.angle_y = math.radians(vfov)
    sc.camera = o; return o

def clear(extra):
    for o in extra: bpy.data.objects.remove(o)

def shot(name):
    if WANT and name not in WANT: return False
    sc.render.filepath = os.path.join(OUT, "pistol_" + name + ".png"); return True

def render(): bpy.ops.render.render(write_still=True); print("RENDERED", sc.render.filepath)

C = (0, 0.05, -0.022)
# --- lit, like a room with the lights on
for name, cam in (("lit_left", (-0.34, 0.30, 0.10)), ("lit_right_rear", (0.24, -0.34, 0.13)), ("lit_right", (0.50, 0.05, -0.02))):
    if not shot(name): continue
    bg.inputs["Color"].default_value = (0.22, 0.21, 0.2, 1); bg.inputs["Strength"].default_value = 0.6
    root.location = (0, 0, 0); root.rotation_euler = (0, 0, 0)
    side = 1 if cam[0] > 0 else -1
    ex = [plane(4, (0, 0, -0.125), (0, 0, 0), mat("floor", (0.35, 0.34, 0.33), 0.8)),
          light("AREA", (0.5 * side, 0.1, 0.6), C, 30, size=0.6, color=(1, 0.93, 0.84)),
          light("AREA", (-0.5 * side, -0.4, 0.3), C, 8, size=0.8),
          camera(cam, C, lens=50)]
    render(); clear(ex)

# --- dark, on a table, one flashlight
if shot("dark_table"):
    bg.inputs["Strength"].default_value = 0.0
    root.rotation_euler = (0, math.radians(-90), math.radians(25)); root.location = (0, 0, 0)
    wood = mat("table", (0.16, 0.09, 0.05), 0.55)
    ex = [plane(3, (0, 0, -0.0152), (0, 0, 0), wood),
          light("SPOT", (0.16, -0.42, 0.50), (0.03, 0.03, 0), 22, spot_size=math.radians(34), spot_blend=0.45, shadow_soft_size=0.012, color=(1, 0.92, 0.8)),
          camera((0.10, -0.33, 0.36), (0.02, 0.03, 0), lens=60)]
    render(); clear(ex)

# --- as the player holds it: camera at the eye, gun where pistol.tscn sits under the camera
for name, lit in (("in_hand_dark", False), ("in_hand_lit", True)):
    if not shot(name): continue
    bg.inputs["Color"].default_value = (0.22, 0.21, 0.2, 1); bg.inputs["Strength"].default_value = 0.5 if lit else 0.0
    root.rotation_euler = (0, 0, 0); root.location = (0.14, 0.38, -0.15)
    wall = mat("wall", (0.55, 0.52, 0.47), 0.9)
    ex = [plane(8, (0, 3.0, 0), (math.radians(90), 0, 0), wall), plane(8, (0, 0, -1.65), (0, 0, 0), mat("fl", (0.2, 0.13, 0.08), 0.6)),
          light("SPOT", (0.16, 0.0, -0.14), (0.16, 3.0, -0.14), 220, spot_size=math.radians(84), spot_blend=0.4, shadow_soft_size=0.01, color=(1, 0.92, 0.8)),
          light("POINT", (0.02, 0.33, 0.05), (0, 1, 0), 0.02, shadow_soft_size=0.05),
          camera((0, 0, 0), (0, 1, 0), vfov=70)]
    if lit: ex.append(light("AREA", (0, 1.0, 1.5), (0.14, 0.38, -0.15), 120, size=1.5, color=(1, 0.9, 0.78)))
    render(); clear(ex)
