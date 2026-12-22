"""Adds the Crawler's animations to crawler.blend (run after build_crawler.py).

Run: blender --background crawler.blend --python animate_crawler.py

Two loops on the spot: "scuttle" for the chase (fast, low, long strides) and "crawl", a twitchy loop on the spot: limbs snap forward and wait, the body goes in lurches, and
head, shoulders and fingers jerk at set moments (the lists SNAPS and TREMOR below). Hands and feet are held on the floor by helpers while the loop is made,
then every bone's turn is written out as plain keys and the helpers are removed, so the game needs none of it.
"""
import bpy, math
from mathutils import Vector, Quaternion, Matrix

rig = bpy.data.objects["CrawlerRig"]
scene = bpy.context.scene
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

FPS = 24
STEP_FRAMES = 20           # one crawl cycle; about 0.5 m/s over the floor
CRAWL_FRAMES = 40          # the loop holds two cycles, so the jerks differ from one cycle to the next
STANCE = 0.80              # share of the cycle a hand or foot stays on the floor: the rest is a snap forward
LURCHES, LURCH = 4, 0.80   # the body goes forward in this many pushes a cycle; 0 is smooth, 1 stops dead between them
TREMOR = 1.6               # degrees of shake on head and fingers, every frame
# Jerks: (frame it starts, bone, axis, degrees, frames held). Each snaps on in one frame and lets go over three.
SNAPS = [(4, "head", "Y", 20, 2), (5, "neck", "Z", -9, 2), (11, "chest", "Y", -7, 1), (13, "shoulder.R", "X", -16, 2),
         (17, "head", "Z", 17, 1), (22, "head", "X", 13, 1), (23, "spine", "Z", 8, 2), (27, "shoulder.L", "X", -18, 2),
         (29, "head", "Y", -24, 3), (30, "neck", "Y", -10, 3), (34, "chest", "X", -6, 1), (36, "head", "Z", -12, 1)]
HIP_HEIGHT = 0.47
HAND = {"x": 0.38, "front": -0.68, "back": -0.33, "floor": 0.075, "lift": 0.13}
FOOT = {"x": 0.34, "front": 0.10, "back": 0.45, "floor": 0.095, "lift": 0.10}
# When in the cycle each limb leaves the floor: diagonal pairs, the feet a little after the hands.
PHASE = {"hand.L": 0.0, "foot.R": 0.08, "hand.R": 0.5, "foot.L": 0.58}

scene.render.fps = FPS


def smooth(t):
    return t * t * (3 - 2 * t)


def lurch(t):
    """Time that goes in pushes instead of evenly."""
    return t + LURCH * math.sin(math.tau * LURCHES * t) / (math.tau * LURCHES)


def snap(frame, bone, axis):
    """How far a bone is jerked on this frame, in degrees."""
    total = 0.0
    for start, name, ax, deg, hold in SNAPS:
        if name == bone and ax == axis:
            d = frame - start
            if 0 <= d <= hold:
                total += deg
            elif hold < d < hold + 3:
                total += deg * (1 - (d - hold) / 3)
    return total


def shake(frame, key):
    """A small shake that differs every frame and is the same again when the loop restarts."""
    f = (frame - 1) % CRAWL_FRAMES
    return TREMOR * math.sin(f * 12.9898 + hash_of(key) * 78.233) * math.cos(f * 4.1414 + hash_of(key))


def hash_of(key):
    return sum(ord(c) * (i + 1) for i, c in enumerate(key)) % 97


def limb_spot(kind, side, t):
    """Where a wrist or ankle is at time t (0 to 1) of the cycle."""
    spec = HAND if kind == "hand" else FOOT
    sx = 1 if side == "L" else -1
    u = (t - PHASE["%s.%s" % (kind, side)]) % 1.0
    swing = 1.0 - STANCE
    if u < swing:                                   # in the air, going forward
        k = 1 - (1 - u / swing) ** 3               # shoots forward and stops dead
        y = spec["back"] + (spec["front"] - spec["back"]) * k
        z = spec["floor"] + spec["lift"] * math.sin(math.pi * u / swing) ** 0.8
    else:                                           # on the floor, sliding back under the body
        k = (lurch(t) - (t - u) - swing) / STANCE
        k = min(1.0, max(0.0, k))
        y = spec["front"] + (spec["back"] - spec["front"]) * k
        z = spec["floor"]
    return Vector((sx * spec["x"], y, z)), (u < swing)


def turn(name, *steps):
    pb = rig.pose.bones[name]; pb.rotation_mode = "QUATERNION"
    q = Quaternion()
    for axis, deg in steps:
        q = Quaternion(axis, math.radians(deg)) @ q
    r3 = pb.bone.matrix_local.to_3x3().to_quaternion()
    pb.rotation_quaternion = r3.inverted() @ q @ r3
    return pb


def pole_angle(base, ik, pole):
    """The pole angle that makes Blender bend the limb toward the pole point."""
    normal = (ik.tail_local - base.head_local).cross(pole - base.head_local)
    axis = normal.cross(base.tail_local - base.head_local)
    along = (base.tail_local - base.head_local).normalized()
    x = base.x_axis
    angle = x.angle(axis)
    return -angle if x.cross(axis).dot(along) < 0 else angle


def empty(name):
    o = bpy.data.objects.new(name, None); scene.collection.objects.link(o)
    return o


# ---------------------------------------------------------------- helpers that hold hands and feet on the floor
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"

def make(name, settings):
    """Makes one looping action from a set of the numbers above."""
    globals().update(settings)
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
    helpers = []
    limbs = []
    for side, sx in (("L", 1), ("R", -1)):
        for kind, upper, lower, end, pole_at in (("hand", "upper_arm", "forearm", "hand", Vector((sx * 0.9, -0.45, 2.4))),
                                                 ("foot", "thigh", "shin", "foot", Vector((sx * 1.3, -0.35, 1.4)))):
            s = "." + side
            target, pole, aim = empty("ik_%s%s" % (kind, s)), empty("pole_%s%s" % (kind, s)), empty("aim_%s%s" % (kind, s))
            helpers += [target, pole, aim]
            pole.location = pole_at
            ik = rig.pose.bones[lower + s].constraints.new("IK")
            ik.target, ik.pole_target, ik.chain_count = target, pole, 2
            # Blender wants the pole angle measured on the standing figure, for a pole at the same side of the limb.
            rest_pole = rig.data.bones[upper + s].head_local + Vector((sx * 0.6, 0.3 if kind == "hand" else -0.6, 0))
            ik.pole_angle = pole_angle(rig.data.bones[upper + s], rig.data.bones[lower + s], rest_pole)
            track = rig.pose.bones[end + s].constraints.new("DAMPED_TRACK")
            track.target, track.track_axis = aim, "TRACK_Y"
            limbs.append((kind, side, target, aim))


    action = bpy.data.actions.new(name)
    rig.animation_data_create(); rig.animation_data.action = action

    for frame in range(1, CRAWL_FRAMES + 2):
        t = ((frame - 1) / STEP_FRAMES) % 1.0 if frame <= CRAWL_FRAMES else 0.0
        f = frame if frame <= CRAWL_FRAMES else 1          # the last frame repeats the first
        a = lurch(t) * math.tau
        scene.frame_set(frame)
        # The body: low, level, swaying toward the hand that carries it, bobbing twice a cycle.
        sway, bob = 0.030 * math.sin(a + 0.6), BOB * math.cos(2 * a + 0.4) + 0.003 * shake(f, "bob")
        yaw, roll = YAW * math.sin(a), 5 * math.sin(a + 0.6)
        turn_m = (Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(roll), 4, "Y")
                  @ Matrix.Rotation(math.radians(HIP_PITCH), 4, "X"))
        hips.matrix = Matrix.Translation(Vector((sway, 0.02, HIP_HEIGHT + bob))) @ turn_m @ Matrix.Translation(-rest_head) @ rest
        hips.keyframe_insert("location", frame=frame); hips.keyframe_insert("rotation_quaternion", frame=frame)
        for pb in (turn("spine", (X, 7), (Z, -5 * math.sin(a) + snap(f, "spine", "Z"))),
                   turn("chest", (X, 6 + snap(f, "chest", "X")), (Z, -7 * math.sin(a)), (Y, snap(f, "chest", "Y"))),
                   turn("shoulder.L", (X, snap(f, "shoulder.L", "X"))), turn("shoulder.R", (X, snap(f, "shoulder.R", "X"))),
                   turn("neck", (X, -38), (Z, 4 * math.sin(a) + snap(f, "neck", "Z")), (Y, -3 * math.sin(a + 0.6) + snap(f, "neck", "Y"))),
                   turn("head", (X, -42 + snap(f, "head", "X") + shake(f, "hx")), (Z, 5 * math.sin(a) + snap(f, "head", "Z") + shake(f, "hz")),
                        (Y, -3 * math.sin(a + 0.6) + snap(f, "head", "Y") + shake(f, "hy")))):
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        for kind, side, target, aim in limbs:
            spot, in_air = limb_spot(kind, side, t)
            sx = 1 if side == "L" else -1
            target.location = spot
            if kind == "hand":        # fingers forward and down onto the floor; they hang limp while the hand is in the air
                aim.location = spot + Vector((sx * 0.03, -0.20, -0.10 if in_air else -0.055))
            else:                     # on the toes, heel up; toes drag a little when lifted
                aim.location = spot + Vector((sx * 0.05, -0.13, -0.13 if in_air else -0.085))
            target.keyframe_insert("location", frame=frame); aim.keyframe_insert("location", frame=frame)
        # Fingers: spread and pressed down on the floor, loosely curled in the air.
        for side in ("L", "R"):
            in_air = limb_spot("hand", side, t)[1]
            u = (t - PHASE["hand." + side]) % 1.0
            curl = math.sin(math.pi * u / (1 - STANCE)) if in_air else 0.0
            for fin, k in (("index", 1.0), ("middle", 1.1), ("ring", 1.0), ("pinky", 0.9), ("thumb", 0.5)):
                for j, (flat, curled) in enumerate(((-22, 14), (26, 34), (20, 30)), start=1):
                    pb = turn("%s_%d.%s" % (fin, j, side), (X, -(flat + (curled - flat) * curl) * k + 2.5 * shake(f, fin + side + str(j))))
                    pb.keyframe_insert("rotation_quaternion", frame=frame)

    # ---------------------------------------------------------------- write plain keys for every bone, drop the helpers
    for pb in rig.pose.bones:
        pb.bone.select = True
    bpy.ops.nla.bake(frame_start=1, frame_end=CRAWL_FRAMES + 1, only_selected=False, visual_keying=True,
                     clear_constraints=True, use_current_action=True, bake_types={"POSE"})
    for o in helpers:
        bpy.data.objects.remove(o)
    # The tongue stays hidden in the head while crawling.
    tongue = rig.pose.bones["tongue_01"]
    for fc in list(action.fcurves):
        if 'pose.bones["tongue_01"].scale' in fc.data_path:
            action.fcurves.remove(fc)
    tongue.scale = (0.02, 0.02, 0.02)
    for frame in (1, CRAWL_FRAMES + 1):
        tongue.keyframe_insert("scale", frame=frame)
    action.use_fake_user = True
    print(name.upper(), len(action.fcurves), "curves, frames 1 to", CRAWL_FRAMES + 1, "covers %.2f m/s" % (
        (HAND["back"] - HAND["front"]) / (STANCE * STEP_FRAMES / FPS)))
    return action


# The chase: low and stretched out, long quick strides, about 3.0 m/s (just under the player's sprint of 3.2).
SCUTTLE = dict(
    STEP_FRAMES=10, CRAWL_FRAMES=20, STANCE=0.50, LURCHES=2, LURCH=0.45, TREMOR=2.2,
    SNAPS=[(3, "head", "Y", 18, 1), (6, "shoulder.R", "X", -14, 1), (9, "head", "Z", 15, 1), (12, "neck", "Y", -9, 1),
           (14, "head", "Y", -22, 2), (16, "shoulder.L", "X", -16, 1), (18, "chest", "Y", 6, 1)],
    HIP_HEIGHT=0.40, HIP_PITCH=85, YAW=11, BOB=0.022,
    HAND={"x": 0.36, "front": -0.92, "back": -0.295, "floor": 0.075, "lift": 0.17},
    FOOT={"x": 0.36, "front": -0.03, "back": 0.595, "floor": 0.095, "lift": 0.13},
    PHASE={"hand.L": 0.0, "foot.R": 0.06, "hand.R": 0.5, "foot.L": 0.56})

hips = rig.pose.bones["hips"]
rest = hips.bone.matrix_local.copy()
rest_head = hips.bone.head_local.copy()
bpy.context.view_layer.objects.active = rig
for o in scene.objects:
    o.select_set(o is rig)
bpy.ops.object.mode_set(mode="POSE")
CRAWL = dict(STEP_FRAMES=STEP_FRAMES, CRAWL_FRAMES=CRAWL_FRAMES, STANCE=STANCE, LURCHES=LURCHES, LURCH=LURCH,
             TREMOR=TREMOR, SNAPS=SNAPS, HIP_HEIGHT=HIP_HEIGHT, HAND=HAND, FOOT=FOOT, PHASE=PHASE,
             HIP_PITCH=80, YAW=7, BOB=0.014)
for old in [a for a in bpy.data.actions if a.name.split(".")[0] in ("crawl", "scuttle")]:      # from an earlier run
    bpy.data.actions.remove(old)
make("scuttle", SCUTTLE)
crawl = make("crawl", CRAWL)
rig.animation_data.action = crawl
scene.frame_start, scene.frame_end = 1, CRAWL_FRAMES        # the frame after the last equals frame 1, for a clean loop
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_mainfile()
print("SAVED")
