"""Bends the Crawler onto all fours to test how the skin follows the bones. A test pose, not an animation.
Run: blender --background crawler.blend --python crawl_pose_test.py -- <output folder>"""
import bpy, sys, math
from mathutils import Vector, Quaternion

out = sys.argv[-1]
rig = bpy.data.objects["CrawlerRig"]
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def turn(name, *steps):
    """Turns a bone by (axis, degrees) steps; axes are those of the standing figure, carried along by the parent."""
    pb = rig.pose.bones[name]; pb.rotation_mode = "QUATERNION"
    q = Quaternion()
    for axis, deg in steps:
        q = Quaternion(axis, math.radians(deg)) @ q
    r3 = pb.bone.matrix_local.to_3x3().to_quaternion()
    pb.rotation_quaternion = r3.inverted() @ q @ r3


turn("hips", (X, 62))
turn("spine", (X, 10)); turn("chest", (X, 8), (Z, 6))
turn("neck", (X, -30)); turn("head", (X, -38), (Z, -8))
for s, sx, reach in ((".L", 1, 1.0), (".R", -1, 0.55)):          # the left arm reaches further forward than the right
    turn("upper_arm" + s, (X, -62 - 28 * reach), (Y, sx * -22))
    turn("forearm" + s, (X, -30 + 25 * reach))
    turn("hand" + s, (X, 55))
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for j, a in ((1, -30), (2, 34), (3, 26)):
            b = rig.data.bones["%s_%d%s" % (f, j, s)]
            turn(b.name, (X, -a if f != "thumb" else -a * 0.4))
for s, sx, step in ((".L", 1, 0.35), (".R", -1, 1.0)):            # the right leg is drawn up further
    turn("thigh" + s, (X, -70 - 45 * step), (Y, sx * 26))
    turn("shin" + s, (X, 80 + 40 * step))
    turn("foot" + s, (X, -35))
for pb in rig.pose.bones:                                         # face closed, tongue hidden
    if pb.name == "tongue_01":
        pb.scale = (0.02, 0.02, 0.02)

sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = 1200, 900
sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.5, 1)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3; sun.data.cycles.cast_shadow = False      # no limb shadows: they hide what the skin does
sc.collection.objects.link(sun); sun.rotation_euler = (0.9, 0, 0.6)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
only = [a for a in sys.argv[sys.argv.index("--") + 1:-1]]
VIEWS = {"side": ((2.9, -0.5, 0.9), (0, -0.45, 0.75), 50), "front": ((1.2, -3.0, 0.9), (0, -0.45, 0.75), 50),
         "above": ((0.9, -0.3, 3.4), (0, -0.45, 0.75), 50), "back": ((-1.6, 2.2, 1.3), (0, -0.3, 0.75), 50),
         "shoulder": ((0.9, -1.3, 1.2), (0.2, -0.75, 0.95), 85), "hip": ((1.0, 0.9, 1.0), (0.12, -0.05, 0.95), 85)}
for name, (pos, look, lens) in VIEWS.items():
    if only and name not in only:
        continue
    cam.location = pos; cam.data.lens = lens
    cam.rotation_euler = (Vector(look) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = "%s/crawl_%s.png" % (out, name); bpy.ops.render.render(write_still=True); print("RENDERED", name)
