"""Puts the rigged player's hands on the pistol and draws it through his eyes. Saves player_grip.blend.
Run: blender --background player.blend --python grip_player.py -- <folder for pictures>

Each finger closes joint by joint until it touches the gun (or the other hand), so nothing is posed by eye.
The gun sits where the game holds it: 0.14 m right, 0.15 m down and 0.38 m ahead of the eyes."""
import bpy, sys, math, os
from mathutils import Vector, Quaternion, Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
out = sys.argv[sys.argv.index("--") + 1]
rig = bpy.data.objects["PlayerRig"]; body = bpy.data.objects["PlayerBody"]
P, B = rig.pose.bones, rig.data.bones
X = Vector((1, 0, 0))
sc = bpy.context.scene

GUN_FROM_EYES = Vector((-0.14, -0.38, -0.15))     # his right is -X, ahead is -Y
# Where each hand's middle knuckle goes, in gun measures: (to his right, toward the muzzle, up), then how the hand lies.
HANDS = {
    "R": dict(knuckle=(0.031, 0.002, -0.037), yaw=16, pitch=0, lean=0.21, elbow=(-0.5, 0.35, -1.0)),
    "L": dict(knuckle=(-0.047, 0.016, -0.060), yaw=-24, pitch=0, lean=0.45, elbow=(0.7, 0.25, -1.0)),
}
RADIUS = {"index": 0.0082, "middle": 0.0085, "ring": 0.0080, "pinky": 0.0072, "thumb": 0.0100}
MOST = {1: 88, 2: 105, 3: 70}
# Set by hand where touch alone gives the wrong answer: the thumb (across, toward the fingers, then its three joints)
# and the trigger finger.
THUMB = {"R": ((-0.30, 1.0, 0.10), 6, 16, 22), "L": ((0.30, 1.0, 0.25), 5, 12, 15)}     # the way it points on the gun, then its joints
SET = {("index", "R"): (14, 42, 22)}
CHEST_TURN = -14        # degrees: his left shoulder comes forward so that hand can reach across
TOGETHER = 0.9          # how far the spread fingers are brought side by side


def upd():
    bpy.context.view_layer.update()


# ---------------------------------------------------------------- the gun
with bpy.data.libraries.load(os.path.join(HERE, "..", "pistol", "pistol.blend")) as (src, dst):
    dst.objects = list(src.objects)
for o in dst.objects:
    sc.collection.objects.link(o)
gun = bpy.data.objects["PistolModel"]
# The game's camera stands on the middle line of the body, not at the front of the face.
EYES = Vector((0.0, B["head"].head_local.y, 1.685))
gun.matrix_world = Matrix.Translation(EYES + GUN_FROM_EYES) @ Matrix.Rotation(math.pi, 4, "Z")
upd()


def at(r, l, h):
    return gun.matrix_world.translation + Vector((-r, -l, h))


def way(r, l, h):
    return Vector((-r, -l, h)).normalized()


verts, polys = [], []
for o in gun.children:
    base = len(verts)
    verts += [o.matrix_world @ v.co for v in o.data.vertices]
    polys += [[base + i for i in p.vertices] for p in o.data.polygons]
gun_skin = BVHTree.FromPolygons(verts, polys)
in_the_way = []          # (middle, radius) balls: the fingers of a hand already in place


def room(point, radius):
    """How much room is left between a finger ball here and anything solid."""
    best = gun_skin.find_nearest(point)[3] - radius
    for c, r in in_the_way:
        best = min(best, (point - c).length - r - radius)
    return best


# ---------------------------------------------------------------- arms and hands
def aim(name, direction):
    pb = P[name]; pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = Quaternion(); upd()
    m = pb.matrix.copy()
    q = m.col[1].xyz.normalized().rotation_difference(direction.normalized())
    pb.matrix = Matrix.Translation(m.translation) @ (q.to_matrix() @ m.to_3x3()).to_4x4(); upd()


def hand_axes(side):
    """The resting hand: wrist, toward the knuckles, across them (little finger to first), out of the palm."""
    w = B["hand." + side].head_local
    d = (B["middle_1." + side].head_local - w).normalized()
    a = B["index_1." + side].head_local - B["pinky_1." + side].head_local
    a = (a - d * a.dot(d)).normalized()
    return w, d, a, d.cross(a) * (1 if side == "L" else -1)


def place(side):
    s = HANDS[side]; sx = 1 if side == "L" else -1
    w, d, a, n = hand_axes(side)
    a2 = way(0, s["lean"], 1.0)                                              # knuckles run up the grip
    yaw, pitch = math.radians(s["yaw"]), math.radians(s["pitch"])
    d2 = way(math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
    d2 = (d2 - a2 * d2.dot(a2)).normalized()
    n2 = d2.cross(a2) * sx
    turn = Matrix((d2, a2, n2)).transposed() @ Matrix((d, a, n))            # resting hand -> hand on the gun
    wrist = at(*s["knuckle"]) - turn @ (B["middle_1." + side].head_local - w)
    # the arm: shoulder, elbow and wrist make a triangle, with the elbow pushed down and out
    P["upper_arm." + side].rotation_quaternion = Quaternion(); upd()
    top = P["upper_arm." + side].head.copy()
    l1, l2 = B["upper_arm." + side].length, B["forearm." + side].length
    reach = wrist - top; far = min(reach.length, (l1 + l2) * 0.999)
    along = reach.normalized()
    k = (l1 * l1 - l2 * l2 + far * far) / (2 * far)
    side_way = Vector(s["elbow"]); side_way = (side_way - along * side_way.dot(along)).normalized()
    elbow = top + along * k + side_way * math.sqrt(max(l1 * l1 - k * k, 0.0))
    aim("upper_arm." + side, elbow - top)
    aim("forearm." + side, wrist - elbow)
    # the forearm turns part of the way with the hand, so the wrist is not wrung like a cloth
    fb = P["forearm." + side]; axis = (wrist - elbow).normalized()
    would = fb.matrix.to_3x3() @ B["forearm." + side].matrix_local.to_3x3().inverted() @ B["hand." + side].matrix_local.to_3x3()
    q = ((turn @ B["hand." + side].matrix_local.to_3x3()) @ would.inverted()).to_quaternion()
    along_axis = Vector((q.x, q.y, q.z)).dot(axis)
    twist = 2 * math.atan2(along_axis, q.w)
    twist = (twist + math.pi) % (2 * math.pi) - math.pi
    fb.matrix = Matrix.Translation(fb.matrix.translation) @ (Quaternion(axis, twist * 0.7).to_matrix() @ fb.matrix.to_3x3()).to_4x4(); upd()
    print("FOREARM", side, "turned %.0f of %.0f degrees" % (math.degrees(twist) * 0.7, math.degrees(twist)))
    hb = P["hand." + side]; hb.rotation_mode = "QUATERNION"
    hb.matrix = Matrix.Translation(P["forearm." + side].tail) @ (turn @ B["hand." + side].matrix_local.to_3x3()).to_4x4(); upd()
    print("HAND", side, "wrist off by %.1f mm" % ((hb.head - wrist).length * 1000))


def balls(name, start):
    pb = P[name]
    return [pb.head.lerp(pb.tail, start + (1 - start) * i / 5) for i in range(6)]


def close(side, finger):
    sx = 1 if side == "L" else -1
    w, d, a, n = hand_axes(side)
    names = ["%s_%d.%s" % (finger, j, side) for j in (1, 2, 3)]
    first = B[names[0]]; to_bone = first.matrix_local.to_3x3().inverted()
    if finger == "thumb":
        base = Quaternion()
    else:                # bring the finger beside the middle one
        def flat(b):
            v = b.tail_local - b.head_local
            return (v - n * v.dot(n)).normalized()
        f, m = flat(first), flat(B["middle_1." + side])
        base = Quaternion(to_bone @ n, math.atan2(n.dot(f.cross(m)), f.dot(m)) * TOGETHER)
    for nm in names:
        P[nm].rotation_mode = "QUATERNION"; P[nm].rotation_quaternion = Quaternion()
    P[names[0]].rotation_quaternion = base; upd()
    r = RADIUS[finger]; got = []

    def free(j):
        pts = []
        for k in range(j, 3):
            pts += balls(names[k], 0.45 if k == 0 else 0.15)
        return min(room(p, r) for p in pts)

    fixed = SET.get((finger, side))
    if finger == "thumb":           # the thumb swings across the palm and in toward the fingers
        aim(names[0], way(*THUMB[side][0]))
        base = P[names[0]].rotation_quaternion.copy()
        fixed = THUMB[side][1:]
    elif LAST.get(side) and room(P[names[0]].head.lerp(P[names[0]].tail, 0.6), r) < 0:
        fixed = LAST[side]          # already against something before it moves: it lies like the finger beside it
    if fixed:
        for j, nm in enumerate(names):
            P[nm].rotation_quaternion = (base if j == 0 else Quaternion()) @ Quaternion(X, math.radians(fixed[j]))
        upd(); got = list(fixed)
    for j, nm in enumerate([] if fixed else names):
        hit = 0
        for deg in range(0, MOST[j + 1] + 1, 2):
            P[nm].rotation_quaternion = (base if j == 0 else Quaternion()) @ Quaternion(X, math.radians(deg)); upd()
            if free(j) < 0:           # touching: it stays at the last angle that was clear
                P[nm].rotation_quaternion = (base if j == 0 else Quaternion()) @ Quaternion(X, math.radians(hit)); upd()
                break
            hit = deg
        got.append(hit)
    if finger != "thumb":
        LAST[side] = got
    if finger == "thumb":
        print("THUMB points", [round(x, 2) for x in (P[names[0]].tail - P[names[0]].head).normalized()], "wanted", [round(x, 2) for x in way(*THUMB[side][0])],
              "then", [round(x, 2) for x in (P[names[2]].tail - P[names[1]].head).normalized()])
    print("FINGER", finger, side, got)
    for nm in names:
        in_the_way.extend((p, r) for p in balls(nm, 0.0))


LAST = {}
for name, part in (("spine", 0.35), ("chest", 0.65)):
    pb = P[name]; pb.rotation_mode = "QUATERNION"
    r3 = pb.bone.matrix_local.to_3x3().to_quaternion()
    pb.rotation_quaternion = r3.inverted() @ Quaternion((0, 0, 1), math.radians(CHEST_TURN * part * ("--both" in sys.argv))) @ r3
upd()
assert (rig.matrix_world.translation.length < 1e-6)
BOTH = "--both" in sys.argv       # the left hand joins only when asked: the game holds the pistol in the right
for side in (("R", "L") if BOTH else ("R",)):
    place(side)
    for finger in ("middle", "ring", "pinky", "index", "thumb"):
        close(side, finger)

# ---------------------------------------------------------------- pictures
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.eevee.use_gtao = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2.5; sc.collection.objects.link(sun)
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); sc.collection.objects.link(torch)
torch.data.energy = 60; torch.data.spot_size = math.radians(55); torch.data.spot_blend = 0.5; torch.data.color = (1, 0.93, 0.8)
torch.location = EYES + Vector((0.16, -0.05, -0.14)); torch.rotation_euler = (math.radians(90), 0, math.pi)
eye = bpy.data.objects.new("Eyes", bpy.data.cameras.new("Eyes")); sc.collection.objects.link(eye)
eye.data.sensor_fit = "VERTICAL"; eye.data.angle_y = math.radians(70); eye.data.clip_start = 0.17      # the inside of his own head is not drawn
eye.location = EYES; eye.rotation_euler = (math.radians(90), 0, math.pi)
look = bpy.data.objects.new("Look", bpy.data.cameras.new("Look")); sc.collection.objects.link(look)
look.data.lens = 60; look.data.clip_start = 0.01
grip = at(0, -0.01, -0.04)


def shot(name, camera, light, w=1280, h=720, d=None, dist=0.5):
    sc.camera = camera; sc.render.resolution_x, sc.render.resolution_y = w, h
    if d is not None:
        camera.location = grip + Vector(d).normalized() * dist
        camera.rotation_euler = (grip - camera.location).to_track_quat("-Z", "Y").to_euler()
    day = light == "day"
    back.inputs[0].default_value = (0.45, 0.45, 0.45, 1) if day else (0.004, 0.004, 0.006, 1)
    sun.hide_render = not day; torch.hide_render = day
    sun.rotation_euler = camera.rotation_euler
    sc.render.filepath = "%s/grip_%s.png" % (out, name); bpy.ops.render.render(write_still=True)


shot("1_eyes", eye, "day")
shot("2_eyes_flashlight", eye, "torch")
shot("3_right_side", look, "day", 800, 800, (-1, -0.25, 0.2))
shot("4_left_side", look, "day", 800, 800, (1, -0.25, 0.2))
shot("5_above", look, "day", 800, 800, (0.05, 0.3, 1))
shot("6_below_front", look, "day", 800, 800, (-0.2, -0.9, -0.6))
sc.camera = eye
sun.hide_render = False; torch.hide_render = True; back.inputs[0].default_value = (0.45, 0.45, 0.45, 1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "player_grip.blend"))
print("SAVED")
