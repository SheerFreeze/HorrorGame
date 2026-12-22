"""Bends the rigged player to see how the skin follows. Nothing is saved.
Run: blender --background player.blend --python pose_test_player.py -- <folder>"""
import bpy, sys, math
from mathutils import Vector, Quaternion
out = sys.argv[sys.argv.index("--") + 1]
rig = bpy.data.objects["PlayerRig"]
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def turn(name, *steps):
    """Turns a bone around the body's own axes (X to his left, Y behind him, Z up)."""
    pb = rig.pose.bones[name]; pb.rotation_mode = "QUATERNION"
    q = Quaternion()
    for axis, deg in steps:
        q = Quaternion(axis, math.radians(deg)) @ q
    r3 = pb.bone.matrix_local.to_3x3().to_quaternion()
    pb.rotation_quaternion = r3.inverted() @ q @ r3


def curl(side, degrees, thumb=None):
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for n in (1, 2, 3):
            pb = rig.pose.bones["%s_%d.%s" % (f, n, side)]; pb.rotation_mode = "QUATERNION"
            d = (thumb if thumb is not None else degrees * 0.5) if f == "thumb" else degrees
            pb.rotation_quaternion = Quaternion(X, math.radians(d * (0.6 if n == 1 and f == "thumb" else 1.0)))


sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.eevee.use_gtao = True
sc.render.resolution_x, sc.render.resolution_y = 900, 900
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.45, 0.45, 1)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.5; sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50; cam.data.clip_start = 0.01


def shot(name, look, d, dist):
    look = Vector(look)
    cam.location = look + Vector(d).normalized() * dist
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
    sun.rotation_euler = cam.rotation_euler
    sc.render.filepath = "%s/pose_%s.png" % (out, name); bpy.ops.render.render(write_still=True)


def hand_at(side):
    bpy.context.view_layer.update()
    return rig.matrix_world @ rig.pose.bones["middle_1." + side].head


# 1: both arms out forward, elbows a little bent, fingers half curled
for side, sx in (("L", 1), ("R", -1)):
    turn("upper_arm." + side, (X, -75), (Z, -sx * 12))
    turn("forearm." + side, (X, -25))
    curl(side, 35)
shot("1_arms_forward_front", (0, -0.3, 1.3), (0.5, -1, 0.3), 3.2)
shot("2_arms_forward_side", (0, -0.3, 1.3), (1, -0.1, 0.1), 3.2)
shot("3_left_hand_half_curl", hand_at("L"), (0.6, -0.5, 0.7), 0.5)
# 2: fists
for side in ("L", "R"):
    curl(side, 80, 35)
shot("4_left_fist", hand_at("L"), (0.6, -0.5, 0.7), 0.5)
shot("5_right_fist_under", hand_at("R"), (-0.5, -0.4, -0.8), 0.5)
# 3: wrists bent, hands open
for side, sx in (("L", 1), ("R", -1)):
    curl(side, 10)
    rig.pose.bones["hand." + side].rotation_mode = "QUATERNION"
    rig.pose.bones["hand." + side].rotation_quaternion = Quaternion(X, math.radians(40))
def wrist_at(side):
    bpy.context.view_layer.update()
    return rig.matrix_world @ rig.pose.bones["hand." + side].head
shot("7_left_wrist_bent", wrist_at("L"), (0.7, -0.3, 0.6), 0.42)
shot("8_right_wrist_bent", wrist_at("R"), (-0.7, -0.3, 0.6), 0.42)
for side in ("L", "R"):
    rig.pose.bones["hand." + side].rotation_quaternion = Quaternion()
# 4: arms out to the sides, a knee up, head turned
for side, sx in (("L", 1), ("R", -1)):
    turn("upper_arm." + side, (Y, sx * 80)); turn("forearm." + side); curl(side, 0)
turn("thigh.L", (X, -70)); turn("shin.L", (X, 80)); turn("head", (Z, 40))
shot("6_arms_out_knee_up", (0, 0, 1.0), (0.8, -1, 0.15), 4.2)
shot("9_knee_side", (0.1, -0.2, 0.6), (1, -0.2, 0.1), 2.2)
# 5: both arms straight up, a deep squat
for side, sx in (("L", 1), ("R", -1)):
    turn("upper_arm." + side, (Y, sx * 165))
    turn("thigh." + side, (X, -95)); turn("shin." + side, (X, 110))
turn("head")
shot("10_arms_up_squat", (0, -0.2, 1.0), (0.6, -1, 0.2), 4.4)
shot("11_shoulder_up", (0.2, 0, 1.5), (0.5, -1, 0.3), 1.1)
print("DREW")
