# Poses crawler.blend (face closed, half open, open with the tongue out) and renders review pictures.
# Run: blender --background crawler.blend --python render_crawler.py -- <out folder> [view names]
import bpy, sys, os, math
from mathutils import Vector, Quaternion
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; WANT = args[1:]
sc = bpy.context.scene
rig = bpy.data.objects["CrawlerRig"]
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 64; sc.cycles.use_denoising = True
sc.render.resolution_x = 1000; sc.render.resolution_y = 1000
world = bpy.data.worlds.new("W"); sc.world = world; world.use_nodes = True
bg = world.node_tree.nodes["Background"]


def turn(pb, axis, angle):
    """Turns a pose bone by an angle around an axis given in the rig's own space."""
    r3 = pb.bone.matrix_local.to_3x3()
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = (r3.inverted() @ Quaternion(axis, angle).to_matrix() @ r3).to_quaternion()


def pose(open_deg, tongue, wave=1.0):
    for pb in rig.pose.bones:
        if pb.name.startswith("flap_"):
            d = (pb.bone.tail_local - pb.bone.head_local).normalized()
            turn(pb, d.cross(Vector((0, -1, 0))).normalized(), math.radians(open_deg))
        elif pb.name.startswith("tongue_"):
            i = int(pb.name[-2:])
            yaw = math.radians(16) * math.sin(i * 0.85 + 0.6) * wave * min(1.0, i / 3)
            pitch = math.radians(-7 if i < 6 else 9) * wave
            turn(pb, (Quaternion((1, 0, 0), pitch) @ Quaternion((0, 0, 1), yaw)).axis, (Quaternion((1, 0, 0), pitch) @ Quaternion((0, 0, 1), yaw)).angle)
            if i == 1:
                pb.scale = (max(tongue, 0.02),) * 3
        elif pb.name.startswith("tendril_"):
            k = int(pb.name.split("_")[1]); part = int(pb.name[-1])
            d = (pb.bone.tail_local - pb.bone.head_local).normalized()
            # each worm bends its own way: out at the root, then curling, with a sideways wriggle
            bend = (34, -6, -22)[part - 1] + 20 * math.sin(k * 2.3 + part * 1.3)
            wriggle = 34 * math.sin(k * 1.7 + part * 2.1)
            q = Quaternion(d.cross(Vector((0, -1, 0))).normalized(), -math.radians(bend) * wave) @ Quaternion(Vector((0, -1, 0)), math.radians(wriggle) * wave)
            turn(pb, q.axis, q.angle)
    bpy.context.view_layer.update()


def light(kind, loc, target, energy, **kw):
    d = bpy.data.lights.new(kind, kind); d.energy = energy
    for k, v in kw.items(): setattr(d, k, v)
    o = bpy.data.objects.new(kind, d); sc.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); return o


def camera(loc, target, lens):
    d = bpy.data.cameras.new("Cam"); o = bpy.data.objects.new("Cam", d); sc.collection.objects.link(o)
    o.location = loc; o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    d.lens = lens; d.clip_start = 0.01; sc.camera = o; return o


HEAD = Vector((0, -0.03, 1.755))
VIEWS = {  # name: (flap degrees, tongue 0..1, camera position, target, lens, dark)
    "1_closed_front": (0, 0, (0, -0.75, 1.76), HEAD, 70, False),
    "2_closed_side": (0, 0, (0.50, -0.55, 1.78), HEAD, 70, False),
    "3_half_open": (40, 0.35, (0.50, -0.62, 1.80), HEAD + Vector((0, -0.05, 0)), 60, False),
    "4_open_side": (105, 1.0, (0.75, -0.85, 1.85), HEAD + Vector((0, -0.25, -0.02)), 50, False),
    "5_open_front": (105, 1.0, (0.06, -1.25, 1.74), HEAD + Vector((0, -0.2, 0)), 60, False),
    "6_open_dark": (105, 1.0, (0.10, -1.30, 1.66), HEAD + Vector((0, -0.2, -0.05)), 45, True),
    "8_tongue_end": (105, 1.0, (0.22, -0.95, 1.84), Vector((-0.10, -0.66, 1.74)), 85, False),
    "z_centre": (0, 0, (0.02, -0.45, 1.75), Vector((0, -0.08, 1.745)), 400, False),
    "z_chin": (0, 0, (0.0, -0.45, 1.60), Vector((0, -0.03, 1.662)), 300, False),
    "z_ear": (0, 0, (0.40, -0.25, 1.76), Vector((0.06, 0.02, 1.745)), 300, False),
    "7_open_body": (105, 1.0, (1.4, -3.2, 1.2), Vector((0, 0, 1.0)), 50, False),
}
for name, (deg, tongue, cam, tgt, lens, dark) in VIEWS.items():
    if WANT and name not in WANT: continue
    pose(deg, tongue)
    if name == "8_tongue_end":          # follow the end of the tongue wherever the pose puts it
        tgt = rig.matrix_world @ rig.pose.bones["tongue_14"].tail
        cam = tgt + Vector((0.16, -0.20, 0.10)); lens = 60
    extra = [camera(cam, tgt, lens)]
    if dark:
        bg.inputs["Strength"].default_value = 0.0
        extra.append(light("SPOT", (0.22, -1.32, 1.52), tgt, 60, spot_size=math.radians(50), spot_blend=0.4, shadow_soft_size=0.01, color=(1, 0.92, 0.8)))
    else:
        bg.inputs["Color"].default_value = (0.42, 0.42, 0.42, 1); bg.inputs["Strength"].default_value = 1.0
        extra.append(light("AREA", (0.9, -1.6, 2.5), tgt, 220, size=1.2, color=(1, 0.95, 0.9)))
        extra.append(light("AREA", (-1.2, -0.8, 1.6), tgt, 60, size=1.5))
    sc.render.filepath = os.path.join(OUT, "crawler_" + name + ".png")
    bpy.ops.render.render(write_still=True); print("RENDERED", name)
    for o in extra: bpy.data.objects.remove(o)
