"""Draws the kill as pictures: through the victim's eyes under a flashlight, and from the side in plain light.
Run: blender --background crawler.blend --python preview_kill.py -- <folder> [step]   (nothing is saved)"""
import bpy, sys, math, bmesh
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; step = int(args[1]) if len(args) > 1 else 1
sc = bpy.context.scene; rig = bpy.data.objects["CrawlerRig"]
act = bpy.data.actions["kill"]; rig.animation_data.action = act
sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 12; sc.eevee.use_soft_shadows = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
back = sc.world.node_tree.nodes["Background"]
me = bpy.data.meshes.new("floor"); bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=6); bm.to_mesh(me)
floor = bpy.data.objects.new("floor", me); sc.collection.objects.link(floor)
mat = bpy.data.materials.new("floor"); mat.diffuse_color = (0.22, 0.2, 0.18, 1); me.materials.append(mat)
EYES = Vector((0, -1.2, 1.65))


def cam(name, pos, look, lens):
    c = bpy.data.objects.new(name, bpy.data.cameras.new(name)); sc.collection.objects.link(c)
    c.data.lens = lens; c.data.clip_start = 0.02
    c.location = pos; c.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler(); return c


eyes = cam("eyes", EYES, (0, 0, 1.10), 18)          # looking a little down, as at something on the floor ahead
side = cam("side", (3.3, -0.6, 1.0), (0, -0.6, 0.9), 35)
torch = bpy.data.objects.new("torch", bpy.data.lights.new("torch", "SPOT")); sc.collection.objects.link(torch)
torch.data.energy = 220; torch.data.spot_size = math.radians(60); torch.data.spot_blend = 0.6; torch.data.color = (1, 0.93, 0.8)
torch.location = EYES + Vector((0.03, 0.02, -0.06))      # at the face, so the hands on the shoulders do not shade it; torch.rotation_euler = eyes.rotation_euler
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3; sc.collection.objects.link(sun); sun.rotation_euler = (0.9, 0, 1.2)
torch.data.energy = 45
# Stand-in for the victim's blood (in the game this is an effect, not part of the crawler): drops spat up from the mouth.
import random
random.seed(7)
MOUTH = Vector((0, -1.17, 1.54))
red = bpy.data.materials.new("blood"); red.use_nodes = True
red.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.25, 0.0, 0.0, 1)
red.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.15
drops = []
for n in range(46):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=random.uniform(0.002, 0.005))
    dm = bpy.data.meshes.new("drop"); bm.to_mesh(dm); dm.materials.append(red)
    d = bpy.data.objects.new("drop", dm); sc.collection.objects.link(d)
    burst = random.choice((60, 61, 62, 74, 75, 76, 77, 90, 91, 92, 101, 102, 103))
    drops.append((d, burst + random.randint(0, 2), Vector((random.uniform(-0.5, 0.5), random.uniform(0.5, 1.6), random.uniform(0.6, 1.8)))))
look = None
for frame in range(1, int(act.frame_range[1]) + 1):
    sc.frame_set(frame)
    # the victim keeps looking at its face, a little late
    face = rig.matrix_world @ rig.pose.bones["head"].head.lerp(rig.pose.bones["head"].tail, 0.4)
    look = face if look is None else look.lerp(face, 0.35)
    eyes.rotation_euler = (look - EYES).to_track_quat("-Z", "Y").to_euler(); torch.rotation_euler = eyes.rotation_euler
    for d, start, v in drops:
        t = (frame - start) / 24
        d.hide_render = not 0 <= t < 0.6
        d.location = MOUTH + Vector((0, 0.10, 0)) + v * t + Vector((0, 0, -4.9 * t * t))
    if (frame - 1) % step:
        continue
    sc.camera = eyes; sc.render.resolution_x, sc.render.resolution_y = 640, 360
    back.inputs[0].default_value = (0.002, 0.002, 0.003, 1); sun.hide_render = True; torch.hide_render = False
    sc.render.filepath = "%s/kill_eyes_%03d.png" % (out, frame); bpy.ops.render.render(write_still=True)
    sc.camera = side; sc.render.resolution_x, sc.render.resolution_y = 480, 360
    back.inputs[0].default_value = (0.35, 0.35, 0.35, 1); sun.hide_render = False; torch.hide_render = True
    sc.render.filepath = "%s/kill_side_%03d.png" % (out, frame); bpy.ops.render.render(write_still=True)
print("DREW")
