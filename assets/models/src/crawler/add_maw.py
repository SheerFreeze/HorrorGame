"""Puts the fleshy maw (a Meshy piece: a bowl of rings and teeth, open toward the front) inside the Crawler's head,
where it shows once the face has opened. It is shaped to the opening the four flaps leave: its rim follows the edge
of the face all the way round, so the whole opening is maw. Run after build_crawler.py; needs meshy/maw/maw.glb.
It can be run again on a finished crawler.blend (the actions stay as they are); export_crawler.py comes after.

Run: blender --background crawler.blend --python add_maw.py"""
import bpy, bmesh, os, math, tempfile
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
DEPTH = 0.07           # how far the bowl goes back into the head
INSIDE = 0.96          # the rim stays this much inside the opening's edge, so it never shows through the skin of a shut face
TAPER = 0.22           # the bowl narrows this much just behind its rim: the skull does too, at the jaw and the crown
BINS = 72
rig = bpy.data.objects["CrawlerRig"]; body = bpy.data.objects["CrawlerBody"]
old = bpy.data.objects.get("CrawlerMaw")
if old:
    bpy.data.objects.remove(old)

# build_crawler.py leaves a dark hollow behind the face. It lay in front of the maw and hid all but a ring of it, so it goes:
# the maw is what is behind the face now.
# (It is the flesh that hangs on the head bone alone; the insides of the flaps also hang on a flap bone.)
me = body.data
head_group = body.vertex_groups["head"].index
flesh = [i for i, m in enumerate(me.materials) if m.name == "crawler_flesh"][0]
bm = bmesh.new(); bm.from_mesh(me); dl = bm.verts.layers.deform.verify()
hollow = [f for f in bm.faces if f.material_index == flesh and all(list(v[dl].keys()) == [head_group] for v in f.verts)]
if hollow:
    bmesh.ops.delete(bm, geom=hollow, context="FACES")
print("HOLLOW", len(hollow), "faces taken out")

# The insides of the flaps are the same flesh as the maw: its pinks, in ridges that run round the mouth like the maw's
# rings, so the open face reads as one mouth. (The tongue keeps the darker flesh.)
import numpy as np


def noise(size, cells, rng, octaves=3):
    out = np.zeros((size, size)); amp = 1.0; total = 0.0
    for _ in range(octaves):
        g = rng.random((cells, cells)); t = np.arange(size) * cells / size
        i0 = np.floor(t).astype(int) % cells; i1 = (i0 + 1) % cells; f = t - np.floor(t); f = f * f * (3 - 2 * f)
        a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]; b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
        out += (a * (1 - f)[:, None] + b * f[:, None]) * amp; total += amp; amp *= 0.5; cells *= 2
    return out / total


def picture(name, rgb, space):
    img = bpy.data.images.get(name)
    if img:
        bpy.data.images.remove(img)
    h, w = rgb.shape[:2]; img = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), dtype=np.float32); px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    # written out once and then packed into the Blender file: a picture that only exists in memory is saved as black
    img.filepath_raw = os.path.join(tempfile.gettempdir(), name + ".png"); img.file_format = "PNG"; img.save()
    img.colorspace_settings.name = space; img.pack()
    return img


rng = np.random.default_rng(12); N = 512; RIDGES = 6
yy, xx = np.mgrid[0:N, 0:N] / N
wave = noise(N, 3, rng, 2); fine = noise(N, 48, rng, 2); blotch = noise(N, 5, rng)
phase = (yy * RIDGES + 0.3 * (wave - 0.5) * 2) % 1.0                # ridges across the picture's height, a little wavy
ridge = 0.5 - 0.5 * np.cos(phase * math.tau)                          # 0 in a furrow, 1 on a crest
ridge = ridge ** 0.6 * (0.55 + 0.45 * noise(N, 10, rng, 2))      # soft, and broken up along their length
PINK, DEEP, PALE = np.array([0.46, 0.20, 0.22]), np.array([0.31, 0.11, 0.14]), np.array([0.60, 0.40, 0.38])     # the maw's own colours
colour = DEEP + (PINK - DEEP) * ridge[..., None]
colour = colour + (PALE - colour) * (np.clip(ridge - 0.8, 0, 1) * 3.0 * (0.4 + 0.6 * fine))[..., None]
colour *= (0.78 + 0.44 * blotch)[..., None]
height = ridge * 1.0 + 0.15 * fine
dx = np.roll(height, -1, 1) - np.roll(height, 1, 1); dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
nrm = np.stack([-dx * 3.0, -dy * 3.0, np.ones_like(dx)], axis=-1); nrm = nrm / np.linalg.norm(nrm, axis=-1, keepdims=True) * 0.5 + 0.5
old_mat = bpy.data.materials.get("crawler_flap")
flap_mat = old_mat or bpy.data.materials.new("crawler_flap")
flap_mat.use_nodes = True; nt = flap_mat.node_tree; nt.nodes.clear()
shader = nt.nodes.new("ShaderNodeBsdfPrincipled"); end = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(shader.outputs["BSDF"], end.inputs["Surface"])
shader.inputs["Roughness"].default_value = 0.28                       # wet
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = picture("crawler_flap_color", np.clip(colour, 0, 1), "sRGB"); nt.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = picture("crawler_flap_normal", nrm, "Non-Color")
bump = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tex.outputs["Color"], bump.inputs["Color"]); nt.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
if "crawler_flap" not in [m.name for m in me.materials]:
    me.materials.append(flap_mat)
flap_index = [m.name for m in me.materials].index("crawler_flap")
uvl = bm.loops.layers.uv.verify()
mid_z = rig.data.bones["tongue_01"].head_local.z
inside = [f for f in bm.faces if f.material_index in (flesh, flap_index)]
for f in inside:
    f.material_index = flap_index
    c = f.calc_center_median(); a0 = math.atan2(c.z - mid_z, c.x)
    for lp in f.loops:
        p = lp.vert.co; a = math.atan2(p.z - mid_z, p.x)
        a += math.tau * round((a0 - a) / math.tau)                     # no jump where the angle wraps
        lp[uvl].uv = (a / math.tau * 2.0, math.hypot(p.x, p.z - mid_z) / 0.075)
print("FLAPS", len(inside), "faces given the maw's flesh")
bm.to_mesh(me)
bm.free()

# The opening: the points of the face that lie on the edge of the flaps (a flap bone holds them, with no weight yet).
flaps = {g.index for g in body.vertex_groups if g.name.startswith("flap_")}
edge = [v.co.copy() for v in me.vertices if any(g.group in flaps for g in v.groups) and sum(g.weight for g in v.groups if g.group in flaps) < 1e-4]
middle_z = rig.data.bones["tongue_01"].head_local.z          # the tongue comes out through the maw's middle
middle_y = max(p.y for p in edge)


def by_angle(points, value):
    """One number per direction round the middle: value() picks among the points that lie that way; gaps are filled in."""
    bins = [None] * BINS
    for x, z, val in points:
        i = int((math.atan2(z, x) % math.tau) / math.tau * BINS) % BINS
        bins[i] = val if bins[i] is None else value(bins[i], val)
    for i in range(BINS):
        if bins[i] is None:
            a = next(bins[(i - k) % BINS] for k in range(1, BINS) if bins[(i - k) % BINS] is not None)
            b = next(bins[(i + k) % BINS] for k in range(1, BINS) if bins[(i + k) % BINS] is not None)
            bins[i] = (a + b) / 2
    return [(bins[i - 1] + 2 * bins[i] + bins[(i + 1) % BINS]) / 4 for i in range(BINS)]


def at(bins, x, z):
    t = (math.atan2(z, x) % math.tau) / math.tau * BINS - 0.5
    i = int(math.floor(t)); f = t - i
    return bins[i % BINS] * (1 - f) + bins[(i + 1) % BINS] * f


open_r = by_angle([(p.x, p.z - middle_z, math.hypot(p.x, p.z - middle_z)) for p in edge], min)
open_y = by_angle([(p.x, p.z - middle_z, p.y) for p in edge], min)

have = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "meshy", "maw", "maw.glb"))
new = [o for o in bpy.data.objects if o not in have]
maw = next(o for o in new if o.type == "MESH")
maw.data.transform(maw.matrix_world.copy())
maw.parent = None; maw.matrix_world = Matrix()
for o in new:
    if o is not maw:
        bpy.data.objects.remove(o)
co = [v.co.copy() for v in maw.data.vertices]
cx = (min(c.x for c in co) + max(c.x for c in co)) / 2; cz = (min(c.z for c in co) + max(c.z for c in co)) / 2
front = min(c.y for c in co); deep = max(c.y for c in co) - front
maw_r = by_angle([(c.x - cx, c.z - cz, math.hypot(c.x - cx, c.z - cz)) for c in co if c.y - front < 0.12 * deep], max)
for v, c in zip(maw.data.vertices, co):
    x, z = c.x - cx, c.z - cz
    r = math.hypot(x, z)
    out = r / at(maw_r, x, z)                              # 0 in the middle, 1 on the rim
    back = (c.y - front) / deep                            # 0 at the rim, 1 at the bowl's deepest
    reach = out * at(open_r, x, z) * INSIDE * (1.0 - TAPER * min(1.0, back * 3.0))
    k = reach / r if r > 1e-9 else 0.0
    rim_y = at(open_y, x, z) + 0.004                       # just behind the skin's edge, which is further forward at the chin
    y = middle_y + (rim_y - middle_y) * min(1.0, out) ** 2 + (c.y - front) / deep * DEPTH
    v.co = Vector((x * k, y, middle_z + z * k))
# Whatever still reaches the skin from inside (the skull is narrow at the jaw) is drawn back under it.
from mathutils.bvhtree import BVHTree
skin = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
pulled = 0
for v in maw.data.vertices:
    start = Vector((0.0, v.co.y, middle_z)); way = v.co - start; far = way.length
    if far < 1e-6:
        continue
    hit = skin.ray_cast(start, way / far, far + 0.004)
    if hit[0] is not None:
        v.co = start + way / far * max(0.0, hit[3] - 0.004); pulled += 1
print("PULLED IN", pulled, "points")
maw.name = "CrawlerMaw"; maw.data.name = "CrawlerMaw"
for m in maw.data.materials:
    m.name = "crawler_maw"
    for node in m.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image and max(node.image.size) > 1024:
            node.image.scale(1024, 1024)
for p in maw.data.polygons:
    p.use_smooth = True
maw.vertex_groups.new(name="head").add(range(len(maw.data.vertices)), 1.0, "REPLACE")
maw.parent = rig
maw.modifiers.new("Armature", "ARMATURE").object = rig
lo = [min(v.co[i] for v in maw.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in maw.data.vertices) for i in range(3)]
print("OPENING", len(edge), "edge points, widest", round(max(open_r), 3), "narrowest", round(min(open_r), 3))
print("MAW", len(maw.data.polygons), "tris, from", [round(v, 3) for v in lo], "to", [round(v, 3) for v in hi])
bpy.ops.wm.save_mainfile()
print("SAVED")
