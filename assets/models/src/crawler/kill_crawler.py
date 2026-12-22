"""Adds the Crawler's kill to crawler.blend (run after animate_crawler.py).

Run: blender --background crawler.blend --python kill_crawler.py

One action, "kill", 8 seconds at 24 a second, seen through the victim's eyes. The victim stands 1.2 m in front
of the crawler's own origin, facing it, eyes 1.65 m up, mouth 1.54 m up. What happens, by frame:
    1 -   8  it coils back, low on the floor
    9 -  18  it comes up off the floor in one go, feet scrabbling under it, hands slamming onto the victim's shoulders
   19 -  36  face to face and almost still: the head snaps to one side, then far to the other, and holds
   37 -  48  the face parts a finger's width at its middle and the tongue slides out, into the victim's mouth
   49 - 110  it holds the victim and feeds the tongue down, pumping (the victim gurgles and spits blood: frames 60 to 110)
  111 - 150  the face opens, slowly, all the way
  151 - 192  it pushes its open face over the victim's head and the flaps close around it
Hands and feet are held in place by helpers while it is made; then every bone gets plain keys and the helpers go."""
import bpy, math
from mathutils import Vector, Quaternion, Matrix

rig = bpy.data.objects["CrawlerRig"]
scene = bpy.context.scene
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
END = 192
MOUTH = Vector((0, -1.17, 1.54))
VICTIM = Vector((0, -1.2, 0))

HIP_Y = [(1, 0.02), (8, 0.12), (18, -0.40), (110, -0.44), (150, -0.47), (188, -0.80), (192, -0.80)]
HIP_Z = [(1, 0.47), (8, 0.40), (18, 0.95), (192, 0.95)]
PITCH = [(1, 80), (8, 86), (18, 22), (110, 21), (150, 23), (192, 29)]
LOOK = [(1, 0), (18, -10), (192, -10)]                      # the head tips back to keep the face on the victim's
OPEN = [(1, 0), (36, 0), (40, 11), (110, 13), (150, 118), (165, 112), (192, 58)]
TONGUE = [(1, 0.02), (38, 0.02), (48, 0.95), (52, 0.90), (60, 1.05), (192, 1.08)]
SHAKE = [(1, 0.4), (18, 0.6), (22, 0.15), (36, 0.15), (48, 0.8), (60, 1.4), (110, 1.2), (150, 0.7), (192, 1.6)]
# Jerks: (frame it starts, bone, axis, degrees, frames held). Each snaps on in one frame and lets go over three.
SNAPS = [(23, "head", "Y", 22, 3), (26, "neck", "Z", -10, 2), (29, "head", "Y", -32, 5), (30, "neck", "Y", -9, 4),
         (120, "head", "Y", 8, 2), (137, "head", "Z", -7, 1)]
STEP = {"L": (9, 14, Vector((0.34, 0.25, 0.095)), Vector((0.27, -0.28, 0.095))),
        "R": (13, 18, Vector((-0.34, 0.42, 0.095)), Vector((-0.27, -0.10, 0.095)))}
REACH = {"L": (9, 17), "R": (10, 18)}


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def track(keys, frame):
    if frame <= keys[0][0]:
        return keys[0][1]
    for (f0, v0), (f1, v1) in zip(keys, keys[1:]):
        if frame <= f1:
            return v0 + (v1 - v0) * ease((frame - f0) / (f1 - f0))
    return keys[-1][1]


def noise(frame, key):
    h = math.sin(frame * 12.9898 + sum(ord(c) * (i + 1) for i, c in enumerate(key)) * 78.233) * 43758.5453
    return (h - math.floor(h)) * 2 - 1


def snap(frame, bone, axis):
    total = 0.0
    for start, b, a, deg, hold in SNAPS:
        if b == bone and a == axis:
            if start <= frame < start + hold:
                total += deg
            elif start + hold <= frame < start + hold + 3:
                total += deg * (1 - (frame - start - hold + 1) / 4)
    return total


def turn(name, *steps):
    pb = rig.pose.bones[name]
    q = Quaternion()
    for axis, deg in steps:
        q = Quaternion(axis, math.radians(deg)) @ q
    r3 = pb.bone.matrix_local.to_3x3().to_quaternion()
    pb.rotation_quaternion = r3.inverted() @ q @ r3
    return pb


def turn_about(pb, q):
    """Turns a pose bone by a turn given in the rig's own space."""
    r3 = pb.bone.matrix_local.to_3x3().to_quaternion()
    pb.rotation_quaternion = r3.inverted() @ q @ r3
    return pb


def pole_angle(base, ik, pole):
    normal = (ik.tail_local - base.head_local).cross(pole - base.head_local)
    axis = normal.cross(base.tail_local - base.head_local)
    along = (base.tail_local - base.head_local).normalized()
    x = base.x_axis
    angle = x.angle(axis)
    return -angle if x.cross(axis).dot(along) < 0 else angle


def empty(name):
    o = bpy.data.objects.new(name, None); scene.collection.objects.link(o)
    return o


for old in [a for a in bpy.data.actions if a.name.split(".")[0] == "kill"]:
    bpy.data.actions.remove(old)
before = rig.animation_data.action if rig.animation_data else None
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"; pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
hips = rig.pose.bones["hips"]
rest = hips.bone.matrix_local.copy(); rest_head = hips.bone.head_local.copy()

helpers, limbs = [], []
for side, sx in (("L", 1), ("R", -1)):
    for kind, upper, lower, end in (("hand", "upper_arm", "forearm", "hand"), ("foot", "thigh", "shin", "foot")):
        s = "." + side
        target, pole, aim = empty("ik_%s%s" % (kind, s)), empty("pole_%s%s" % (kind, s)), empty("aim_%s%s" % (kind, s))
        helpers += [target, pole, aim]
        ik = rig.pose.bones[lower + s].constraints.new("IK")
        ik.target, ik.pole_target, ik.chain_count = target, pole, 2
        rest_pole = rig.data.bones[upper + s].head_local + Vector((sx * 0.6, 0.3 if kind == "hand" else -0.6, 0))
        ik.pole_angle = pole_angle(rig.data.bones[upper + s], rig.data.bones[lower + s], rest_pole)
        tr = rig.pose.bones[end + s].constraints.new("DAMPED_TRACK")
        tr.target, tr.track_axis = aim, "TRACK_Y"
        limbs.append((kind, side, sx, target, pole, aim))

MISS = {}
action = bpy.data.actions.new("kill")
rig.animation_data_create(); rig.animation_data.action = action

for frame in range(1, END + 1):
    scene.frame_set(frame)
    sh = track(SHAKE, frame)
    pitch = track(PITCH, frame) + 1.2 * sh * noise(frame, "pitch")
    where = Vector((0.006 * sh * noise(frame, "sx"), track(HIP_Y, frame), track(HIP_Z, frame) + 0.005 * sh * noise(frame, "sz")))
    turn_m = Matrix.Rotation(math.radians(1.5 * sh * noise(frame, "yaw")), 4, "Z") @ Matrix.Rotation(math.radians(pitch), 4, "X")
    hips.matrix = Matrix.Translation(where) @ turn_m @ Matrix.Translation(-rest_head) @ rest
    hips.keyframe_insert("location", frame=frame); hips.keyframe_insert("rotation_quaternion", frame=frame)
    level = -pitch + track(LOOK, frame)         # what the neck and head must give back so the face stays on the victim
    for pb in (turn("spine", (X, 7), (Z, snap(frame, "spine", "Z"))),
               turn("chest", (X, 6), (Y, snap(frame, "chest", "Y"))),
               turn("neck", (X, level * 0.47), (Z, snap(frame, "neck", "Z")), (Y, snap(frame, "neck", "Y"))),
               turn("head", (X, level * 0.53 + snap(frame, "head", "X") + sh * noise(frame, "hx")),
                    (Z, snap(frame, "head", "Z") + sh * noise(frame, "hz")), (Y, snap(frame, "head", "Y") + sh * noise(frame, "hy")))):
        pb.keyframe_insert("rotation_quaternion", frame=frame)
    for kind, side, sx, target, pole, aim in limbs:
        if kind == "hand":
            a, b = REACH[side]; t = ease((frame - a) / (b - a))
            floor = Vector((sx * 0.38, -0.50, 0.075))
            grab = VICTIM + Vector((sx * 0.21, 0.07, 1.46)) + Vector((noise(frame, "g" + side), 0, noise(frame, "h" + side))) * 0.004 * sh
            target.location = floor.lerp(grab, t) + Z * 0.14 * math.sin(math.pi * t)
            aim.location = (floor + Vector((sx * 0.03, -0.20, -0.055))).lerp(grab + Vector((-sx * 0.03, -0.12, -0.10)), t)
            pole.location = Vector((sx * 0.9, -0.45, 2.4)).lerp(Vector((sx * 1.15, -0.55, 1.95)), t)
            for fin, k in (("index", 1.0), ("middle", 1.1), ("ring", 1.0), ("pinky", 0.9), ("thumb", 0.5)):
                for j, (flat, hooked) in enumerate(((-22, 34), (26, 52), (20, 42)), start=1):
                    pb = turn("%s_%d.%s" % (fin, j, side), (X, -(flat + (hooked - flat) * t) * k + 2.5 * sh * noise(frame, fin + side + str(j))))
                    pb.keyframe_insert("rotation_quaternion", frame=frame)
        else:
            a, b, start, stop = STEP[side]; t = ease((frame - a) / (b - a)); in_air = 0 < t < 1
            target.location = start.lerp(stop, t) + Z * 0.10 * math.sin(math.pi * t)
            aim.location = target.location + Vector((sx * 0.05, -0.13, -0.13 if in_air else -0.085))
            pole.location = Vector((sx * 1.3, -0.35, 1.4)).lerp(Vector((sx * 1.0, -1.3, 0.9)), ease((frame - 9) / 9))
        for o in (target, pole, aim):
            o.keyframe_insert("location", frame=frame)
    # the face: four flaps on their own seams, then the tongue and its worms
    opened = track(OPEN, frame); live = max(0.0, frame - 38)
    out = track(TONGUE, frame) + (0.035 * math.sin(live * 0.8) if 60 <= frame <= 150 else 0.0)      # it pumps
    bpy.context.view_layer.update()
    for pb in rig.pose.bones:
        if pb.name.startswith("flap_"):
            d = (pb.bone.tail_local - pb.bone.head_local).normalized()
            shiver = (5 if frame >= 110 else 2) * noise(frame, pb.name) if frame >= 37 else 0
            turn_about(pb, Quaternion(d.cross(-Y).normalized(), math.radians(max(opened + shiver, 0))))
        elif pb.name.startswith("tongue_"):
            i = int(pb.name[-2:])
            if i == 1:        # the whole tongue points from the throat at the victim's mouth
                m = pb.matrix.copy(); pb.rotation_quaternion = (1, 0, 0, 0)
                q = (pb.parent.matrix @ pb.parent.bone.matrix_local.inverted() @ pb.bone.matrix_local).to_3x3().col[1].normalized().rotation_difference((MOUTH - m.translation).normalized())
                r3 = pb.bone.matrix_local.to_3x3().to_quaternion(); par = (pb.parent.matrix @ pb.parent.bone.matrix_local.inverted()).to_quaternion()
                pb.rotation_quaternion = r3.inverted() @ par.inverted() @ q @ par @ r3
                pb.scale = (max(out, 0.02),) * 3; pb.keyframe_insert("scale", frame=frame)
            else:             # and slithers a little along its length
                yaw = math.radians(5) * math.sin(i * 0.85 + 0.6 - live * 0.55) * min(1.0, i / 3)
                turn_about(pb, Quaternion(X, math.radians(4 * math.sin(i * 0.6 - live * 0.4))) @ Quaternion(Z, yaw))
        elif pb.name.startswith("tendril_"):
            k = int(pb.name.split("_")[1]); part = int(pb.name[-1])
            d = (pb.bone.tail_local - pb.bone.head_local).normalized()
            bend = (34, -6, -22)[part - 1] + 20 * math.sin(k * 2.3 + part * 1.3 + live * 0.7)
            wriggle = 34 * math.sin(k * 1.7 + part * 2.1 - live * 0.9)
            turn_about(pb, Quaternion(d.cross(-Y).normalized(), -math.radians(bend)) @ Quaternion(-Y, math.radians(wriggle)))
        else:
            continue
        pb.keyframe_insert("rotation_quaternion", frame=frame)
    if frame in (48, 60, 110, 150):
        bpy.context.view_layer.update(); MISS[frame] = round((rig.pose.bones["tongue_14"].tail - MOUTH).length * 1000)

for o in bpy.data.objects:
    o.select_set(o is rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="POSE")
for pb in rig.pose.bones:
    pb.bone.select = True
bpy.ops.nla.bake(frame_start=1, frame_end=END, only_selected=False, visual_keying=True,
                 clear_constraints=True, use_current_action=True, bake_types={"POSE"})
bpy.ops.object.mode_set(mode="OBJECT")
for o in helpers:
    bpy.data.objects.remove(o)
action.use_fake_user = True
print("KILL", len(action.fcurves), "curves, frames 1 to", END, "=", END / 24, "seconds")
print("TONGUE TIP MISSES THE MOUTH BY (frame: mm)", MISS)
if before:
    rig.animation_data.action = before
bpy.ops.wm.save_mainfile()
print("SAVED")
