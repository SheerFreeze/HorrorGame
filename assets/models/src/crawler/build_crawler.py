# Builds the Crawler from the Meshy body: skeleton, the face cut into four flaps along its scars,
# flesh inside, teeth and a tongue. Writes crawler.blend next to this file (kept out of git).
# Run: blender --background --factory-startup --python build_crawler.py
#
# Blender coordinates: the creature faces -Y, Z is up, feet on Z 0. Its left side is +X (.L bones).
import bpy, bmesh, os, math
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "meshy", "crawler_body.glb")
OFF = 0.952                      # lifts the Meshy model so its feet stand on Z 0

# The face, measured on the Meshy model (already lifted by OFF).
Y_CUT = 0.020                    # the flaps are the head in front of this (the ears are behind it)
Z_BOT = 0.706 + OFF              # under the chin
Z_H = 0.793 + OFF                # the scar from cheek to cheek
FACE_Y = -0.080                  # the front of the face
CENTRE = Vector((0.0, FACE_Y, Z_H))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=SRC)
body = [o for o in scene.objects if o.type == "MESH"][0]
body.name = "CrawlerBody"; body.data.name = "CrawlerBody"
body.data.transform(body.matrix_world)
body.matrix_world = Matrix.Identity(4)
body.data.transform(Matrix.Translation((0, 0, OFF)))
body.data.materials[0].name = "crawler_skin"

# Meshy splits the mesh along every texture seam: weld it, so skin weights and cuts behave.
bm = bmesh.new(); bm.from_mesh(body.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.to_mesh(body.data); bm.free()


# ---------------------------------------------------------------- skeleton
arm_data = bpy.data.armatures.new("CrawlerRig")
rig = bpy.data.objects.new("CrawlerRig", arm_data)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, head, tail, parent=None, connect=False, deform=True):
    b = arm_data.edit_bones.new(name)
    b.head = Vector(head) + Vector((0, 0, OFF)); b.tail = Vector(tail) + Vector((0, 0, OFF))
    if parent:
        b.parent = arm_data.edit_bones[parent]; b.use_connect = connect
    b.use_deform = deform
    return b


# Fingers of the left hand as measured on the mesh (wrist end, tip); the right hand mirrors them.
# Every joint is then moved to the middle of the finger it lies in, so small differences between the hands do not matter.
FINGERS = {"index": ((0.531, -0.080, -0.067), (0.499, -0.076, -0.217)),
           "middle": ((0.578, -0.050, -0.077), (0.581, -0.056, -0.210)),
           "ring": ((0.572, -0.020, -0.077), (0.553, -0.024, -0.215)),
           "pinky": ((0.557, 0.008, -0.067), (0.519, 0.003, -0.224))}
THUMB = ((0.490, -0.058, -0.017), (0.455, -0.068, -0.062), (0.452, -0.066, -0.110), (0.455, -0.062, -0.152))
HAND_VERTS = [v.co.copy() for v in body.data.vertices if abs(v.co.x) > 0.40 and v.co.z < 1.02]


def in_finger(p):
    """The middle of the finger this point lies in (raw height, like the bone numbers)."""
    q = Vector(p) + Vector((0, 0, OFF))
    for _ in range(3):
        near = [c for c in HAND_VERTS if (c - q).length < 0.014]
        if len(near) < 4:
            break
        q = sum(near, Vector()) / len(near)
    return q - Vector((0, 0, OFF))


bone("hips", (0, 0.064, 0.12), (0, 0.040, 0.30))
bone("spine", (0, 0.040, 0.30), (0, 0.044, 0.48), "hips", True)
bone("chest", (0, 0.044, 0.48), (0, 0.060, 0.64), "spine", True)
bone("neck", (0, 0.060, 0.64), (0, 0.050, 0.72), "chest", True)
bone("head", (0, 0.050, 0.72), (0, 0.050, 0.95), "neck", True)
for s, sx in ((".L", 1), (".R", -1)):
    bone("shoulder" + s, (sx * 0.03, 0.06, 0.60), (sx * 0.18, 0.074, 0.58), "chest")
    bone("upper_arm" + s, (sx * 0.18, 0.074, 0.58), (sx * 0.34, 0.072, 0.31), "shoulder" + s, True)
    bone("forearm" + s, (sx * 0.34, 0.072, 0.31), (sx * 0.50, -0.011, 0.08), "upper_arm" + s, True)
    bone("hand" + s, (sx * 0.50, -0.011, 0.08), (sx * 0.548, -0.037, -0.055), "forearm" + s, True)
    for finger, (a, b) in FINGERS.items():
        a, b = Vector((sx * a[0], a[1], a[2])), Vector((sx * b[0], b[1], b[2]))
        joints = [a] + [in_finger(a.lerp(b, f)) for f in (0.40, 0.72)] + [b]
        for j in range(3):
            bone("%s_%d%s" % (finger, j + 1, s), joints[j], joints[j + 1], "hand" + s if j == 0 else "%s_%d%s" % (finger, j, s), j > 0)
    joints = [Vector((sx * q[0], q[1], q[2])) for q in THUMB]
    joints = [joints[0]] + [in_finger(q) for q in joints[1:3]] + [joints[3]]
    for j in range(3):
        bone("thumb_%d%s" % (j + 1, s), joints[j], joints[j + 1], "hand" + s if j == 0 else "thumb_%d%s" % (j, s), j > 0)
    bone("thigh" + s, (sx * 0.07, 0.067, 0.11), (sx * 0.21, 0.046, -0.32), "hips")
    bone("shin" + s, (sx * 0.21, 0.046, -0.32), (sx * 0.29, 0.075, -0.85), "thigh" + s, True)
    bone("foot" + s, (sx * 0.29, 0.075, -0.85), (sx * 0.30, -0.08, -0.94), "shin" + s, True)

# Face flaps: each bone starts at its hinge at the edge of the face and points to the middle of the cross.
PETALS = {"flap_up.L": (0.060, 0.012, 0.875), "flap_up.R": (-0.060, 0.012, 0.875),
          "flap_low.L": (0.045, 0.012, 0.735), "flap_low.R": (-0.045, 0.012, 0.735)}
for name, hinge in PETALS.items():
    bone(name, hinge, (0, FACE_Y, Z_H - OFF), "head", deform=False)

# Tongue: a chain from the throat straight out through the face. At rest it is fully out;
# the closed pose shrinks it into the head (scale on tongue_01).
TONGUE_N, TONGUE_ROOT, TONGUE_LEN = 14, Vector((0, 0.045, 0.762)), 0.62
for i in range(TONGUE_N):
    a = TONGUE_ROOT + Vector((0, -TONGUE_LEN * i / TONGUE_N, 0))
    b = TONGUE_ROOT + Vector((0, -TONGUE_LEN * (i + 1) / TONGUE_N, 0))
    bone("tongue_%02d" % (i + 1), a, b, "head" if i == 0 else "tongue_%02d" % i, i > 0, deform=False)
# Short soft tendrils round the end of the tongue, three bones each, each a slightly different length.
TENDRILS, TENDRIL_TILT, TENDRIL_BONES = 7, math.radians(20), 3


def tendril_len(k):
    return 0.058 + 0.016 * math.sin(k * 2.4 + 0.7)
TONGUE_TIP = TONGUE_ROOT + Vector((0, -TONGUE_LEN, 0))


def tendril_line(k):
    a = k / TENDRILS * math.tau
    out = Vector((math.cos(a), 0, math.sin(a)))
    return TONGUE_TIP + out * 0.0065, (Vector((0, -1, 0)) * math.cos(TENDRIL_TILT) + out * math.sin(TENDRIL_TILT)).normalized()


for k in range(TENDRILS):
    base, along = tendril_line(k)
    for j in range(TENDRIL_BONES):
        bone("tendril_%d_%d" % (k + 1, j + 1), base + along * tendril_len(k) * j / TENDRIL_BONES,
             base + along * tendril_len(k) * (j + 1) / TENDRIL_BONES,
             "tongue_%02d" % TONGUE_N if j == 0 else "tendril_%d_%d" % (k + 1, j), j > 0, deform=False)
bpy.ops.object.mode_set(mode="OBJECT")

# Skin the body to the body bones (the flap and tongue bones are switched off for this step).
for o in scene.objects:
    o.select_set(False)
body.select_set(True); rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
for b in arm_data.bones:
    if b.name.startswith(("flap_", "tongue_", "tendril_")):
        b.use_deform = True
weighted = sum(1 for v in body.data.vertices if v.groups)
print("SKIN", weighted, "of", len(body.data.vertices), "vertices have weights; groups", len(body.vertex_groups))
for name in list(PETALS) + ["head"]:
    if name not in body.vertex_groups:
        body.vertex_groups.new(name=name)
GROUP = {g.name: g.index for g in body.vertex_groups}


# ---------------------------------------------------------------- flesh and tooth materials
def value_noise(size, cells, rng):
    g = rng.random((cells, cells)); t = np.arange(size) * cells / size
    i0 = np.floor(t).astype(int) % cells; i1 = (i0 + 1) % cells
    f = t - np.floor(t); f = f * f * (3 - 2 * f)
    a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
    b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def fbm(size, cells, octaves, rng):
    out = np.zeros((size, size)); amp = 1.0; total = 0.0
    for _ in range(octaves):
        out += value_noise(size, cells, rng) * amp; total += amp; amp *= 0.5; cells *= 2
    return out / total


def image(name, rgb, colorspace="sRGB"):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), dtype=np.float32); px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel()); img.pack()
    img.colorspace_settings.name = colorspace
    return img


rng = np.random.default_rng(11)
S = 512
n1 = fbm(S, 6, 5, rng); n2 = fbm(S, 24, 3, rng)
ridge = 1 - np.abs(np.sin((np.mgrid[0:S, 0:S][0] / S * 9 + n1 * 2.5) * math.pi))
t = np.clip(0.55 * n1 + 0.25 * n2 + 0.2 * ridge, 0, 1)[..., None]
flesh_col = np.array([0.075, 0.006, 0.012]) * (1 - t) + np.array([0.36, 0.045, 0.05]) * t
flesh_col *= (0.55 + 0.45 * fbm(S, 3, 3, rng))[..., None]
flesh_orm = np.stack([np.ones((S, S)), np.clip(0.26 + 0.30 * n2 + 0.15 * n1, 0, 1), np.zeros((S, S))], axis=-1)
hgt = 0.6 * ridge + 0.4 * n2
nrm = np.stack([-(np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 4, -(np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 4, np.ones((S, S))], axis=-1)
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)


def material(name, color=None, roughness=0.5, color_img=None, orm_img=None, normal_img=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = roughness
    if color:
        b.inputs["Base Color"].default_value = (*color, 1)
    if color_img:
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = color_img
        nt.links.new(n.outputs["Color"], b.inputs["Base Color"])
    if orm_img:
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = orm_img
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(n.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], b.inputs["Roughness"])
    if normal_img:
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = normal_img
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(n.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


MAT_FLESH = material("crawler_flesh", color_img=image("crawler_flesh_color", flesh_col),
                     orm_img=image("crawler_flesh_orm", flesh_orm, "Non-Color"),
                     normal_img=image("crawler_flesh_normal", nrm * 0.5 + 0.5, "Non-Color"))
MAT_TOOTH = material("crawler_tooth", color=(0.62, 0.55, 0.40), roughness=0.35)
body.data.materials.append(MAT_FLESH)     # slot 1
body.data.materials.append(MAT_TOOTH)     # slot 2


# ---------------------------------------------------------------- cut the face
def smooth(x, lo, hi):
    t = min(max((x - lo) / (hi - lo), 0.0), 1.0)
    return t * t * (3 - 2 * t)


Y_JAW, Z_JAW = -0.020, 0.727 + OFF      # below Z_JAW only the chin in front of Y_JAW is flap: the neck top is not


def in_region(p, slack=0.0):
    return p.y < Y_CUT and p.z > Z_BOT and not (p.z < Z_JAW and p.y > Y_JAW)


bm = bmesh.new(); bm.from_mesh(body.data)
dl = bm.verts.layers.deform.verify()
uvl = bm.loops.layers.uv.verify()


def geom_of(faces):
    vs = {v for f in faces for v in f.verts}; es = {e for f in faces for e in f.edges}
    return list(vs) + list(es) + list(faces)


def centre(f):
    return f.calc_center_median()


# 1. A clean edge all round the flap area: at Y_CUT across the head, and under the chin.
head_faces = [f for f in bm.faces if centre(f).z > Z_BOT - 0.03]
bmesh.ops.bisect_plane(bm, geom=geom_of(head_faces), dist=1e-6, plane_co=(0, Y_CUT, 0), plane_no=(0, 1, 0))
chin_faces = [f for f in bm.faces if abs(centre(f).z - Z_BOT) < 0.03 and centre(f).y < Y_CUT]
bmesh.ops.bisect_plane(bm, geom=geom_of(chin_faces), dist=1e-6, plane_co=(0, 0, Z_BOT), plane_no=(0, 0, 1))
# 2. The scars: down the middle, and from cheek to cheek.
region = [f for f in bm.faces if in_region(centre(f))]
bmesh.ops.bisect_plane(bm, geom=geom_of(region), dist=1e-6, plane_co=(0, 0, 0), plane_no=(1, 0, 0))
region = [f for f in bm.faces if in_region(centre(f))]
bmesh.ops.bisect_plane(bm, geom=geom_of(region), dist=1e-6, plane_co=(0, 0, Z_H), plane_no=(0, 0, 1))
region = [f for f in bm.faces if in_region(centre(f))]
region_edges = {e for f in region for e in f.edges}
EPS = 2e-5
cuts = [e for e in region_edges
        if all(abs(v.co.x) < EPS for v in e.verts) or all(abs(v.co.z - Z_H) < EPS for v in e.verts)]
cuts = [e for e in cuts if all(in_region(v.co, -0.0005) or True for v in e.verts)]
bmesh.ops.split_edges(bm, edges=cuts)
region = [f for f in bm.faces if in_region(centre(f))]
print("FACE", len(region), "faces in the flaps,", len(cuts), "edges cut")


def petal_of(p):
    return ("flap_up" if p.z > Z_H else "flap_low") + (".L" if p.x > 0 else ".R")


def bound_dist(p):
    return max(0.0, min(Y_CUT - p.y, p.z - Z_BOT, max(p.z - Z_JAW, Y_JAW - p.y)))


def edge_verts(faces):
    """The vertices on the open edge of a patch of faces."""
    inside = set(faces)
    return {v for f in faces for e in f.edges if sum(1 for g in e.link_faces if g in inside) == 1 for v in e.verts}


def cut_dist(p):
    return min(abs(p.x), abs(p.z - Z_H))


HEAD_MIDDLE = Vector((0.0, 0.040, 0.800 + OFF))


def inward(v):
    """The way into the head from a point on the face: against the skin's normal, but never outward."""
    to_middle = (HEAD_MIDDLE - v.co).normalized()
    n = -v.normal
    return to_middle if n.dot(to_middle) < 0.2 else (n + to_middle).normalized()


bm.normal_update()
# 3. Two copies of the flap skin: one becomes the flesh on the inside of the flaps, one the hollow behind them.
inner = [g for g in bmesh.ops.duplicate(bm, geom=region)["geom"] if isinstance(g, bmesh.types.BMFace)]
cavity = [g for g in bmesh.ops.duplicate(bm, geom=region)["geom"] if isinstance(g, bmesh.types.BMFace)]
region_petal = {f: petal_of(centre(f)) for f in region}
inner_petal = {f: petal_of(centre(f)) for f in inner}


def set_weights(v, petal):
    w = smooth(bound_dist(v.co), 0.004, 0.034)
    v[dl].clear()
    v[dl][GROUP[petal]] = w
    v[dl][GROUP["head"]] = 1.0 - w


done = set()
for faces, petals in ((region, region_petal), (inner, inner_petal)):
    for f in faces:
        for v in f.verts:
            if v not in done:
                set_weights(v, petals[f]); done.add(v)

# inside of the flaps: pushed in a little, to nothing at the cut edges and the hinge, so the flaps are wedges
inner_verts = {v for f in inner for v in f.verts}
tooth_spots = []
flat = set()
inner_edge = edge_verts(inner)
for v in inner_verts:
    p = v.co.copy()
    # at its edges a hair under the skin: exactly on it, the two flicker through each other
    thick = 0.0003 if v in inner_edge else 0.0014 + 0.0056 * smooth(cut_dist(p), 0.0, 0.012) * smooth(bound_dist(p), 0.0, 0.02)
    if 0.004 < cut_dist(p) < 0.017 and bound_dist(p) > 0.022:
        tooth_spots.append((v, -inward(v)))
    v.co = p + inward(v) * thick
    if thick == 0.0:
        flat.add(v)
# a copy whose corners all stayed on the skin would lie exactly on it and flicker through: remove those
dead = [f for f in inner if all(v in flat for v in f.verts)]
inner = [f for f in inner if f not in set(dead)]
bmesh.ops.delete(bm, geom=dead, context="FACES")
for f in inner:
    f.material_index = 1
bmesh.ops.reverse_faces(bm, faces=inner)

# the hollow: welded back into one skin, pushed deep into the head, smoothed, fixed to the head bone
cav_verts = list({v for f in cavity for v in f.verts})
bmesh.ops.remove_doubles(bm, verts=cav_verts, dist=1e-5)
cavity = [f for f in cavity if f.is_valid]
cav_verts = list({v for f in cavity for v in f.verts})
bm.normal_update()
rim = edge_verts(cavity)
for v in cav_verts:
    if v not in rim:                    # drawn in toward the middle of the head, so it can never come out through the skin
        v.co += inward(v) * 0.006
        v.co = v.co.lerp(HEAD_MIDDLE, 0.72 * smooth(bound_dist(v.co), 0.0, 0.05))
    else:
        v.co += inward(v) * 0.0003
    v[dl].clear(); v[dl][GROUP["head"]] = 1.0
for _ in range(70):
    bmesh.ops.smooth_vert(bm, verts=[v for v in cav_verts if v not in rim], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
dead = [f for f in cavity if all(v in rim for v in f.verts)]
cavity = [f for f in cavity if f not in set(dead)]
bmesh.ops.delete(bm, geom=dead, context="FACES")
for f in cavity:
    f.material_index = 1
bmesh.ops.reverse_faces(bm, faces=cavity)

# 4. Teeth: thin needles along the cut edges on the inside of the flaps.
rng2 = np.random.default_rng(5)
tooth_spots.sort(key=lambda s: (round(s[0].co.x, 3), round(s[0].co.z, 3)))
teeth = 0
last = []
for v, n in tooth_spots:
    if any((v.co - q).length < 0.0045 for q in last):
        continue
    last.append(v.co.copy())
    length = float(rng2.uniform(0.010, 0.021)); r = 0.0017
    axis = (-n + Vector((0, 0.25, 0))).normalized()                 # into the mouth, leaning back
    side = axis.orthogonal().normalized(); other = axis.cross(side)
    base = [bm.verts.new(v.co + (side * math.cos(a) + other * math.sin(a)) * r) for a in (0, 2.094, 4.189)]
    tip = bm.verts.new(v.co + axis * length)
    for nv in base + [tip]:
        for g, w in v[dl].items():
            nv[dl][g] = w
    for i in range(3):
        f = bm.faces.new((base[i], base[(i + 1) % 3], tip)); f.material_index = 2; f.smooth = True
    teeth += 1
bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f.material_index == 2])
print("TEETH", teeth)
bm.to_mesh(body.data); bm.free()
for p in body.data.polygons:
    p.use_smooth = True
me = body.data
skin_verts = {vi for p in me.polygons if p.material_index == 0 for vi in p.vertices}
sums = {}
for vi in skin_verts:
    v = me.vertices[vi]
    key = (round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))
    sums[key] = sums.get(key, Vector()) + v.normal
normals = []
for v in me.vertices:
    key = (round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))
    normals.append(tuple(sums[key].normalized()) if v.index in skin_verts and key in sums else tuple(v.normal))
me.use_auto_smooth = True
me.normals_split_custom_set_from_vertices(normals)


# ---------------------------------------------------------------- tongue
bm = bmesh.new()
dl = bm.verts.layers.deform.verify(); uvl = bm.loops.layers.uv.verify()
RINGS, AROUND = TONGUE_N * 3, 12
root = TONGUE_ROOT + Vector((0, 0, OFF))
rings = []
for i in range(RINGS + 1):
    t = i / RINGS
    r = 0.0150 - 0.0040 * t                      # a round cord, only a little thinner at the end
    if t > 0.975:
        r *= 0.80
    ring = []
    for k in range(AROUND):
        a = k / AROUND * math.tau
        v = bm.verts.new(root + Vector((math.cos(a) * r, -TONGUE_LEN * t, math.sin(a) * r)))
        ring.append(v)
    rings.append(ring)
tip = bm.verts.new(root + Vector((0, -TONGUE_LEN - 0.0015, 0)))
rings_flat = [(i / RINGS, v) for i, ring in enumerate(rings) for v in ring] + [(1.0, tip)]
tongue = bpy.data.objects.new("CrawlerTongue", bpy.data.meshes.new("CrawlerTongue"))
scene.collection.objects.link(tongue)
for i in range(TONGUE_N):
    tongue.vertex_groups.new(name="tongue_%02d" % (i + 1))
for k in range(TENDRILS):
    for j in range(TENDRIL_BONES):
        tongue.vertex_groups.new(name="tendril_%d_%d" % (k + 1, j + 1))
for t, v in rings_flat:
    f = min(t * TONGUE_N, TONGUE_N - 1e-4) - 0.5        # weights centred on each bone, blended to its neighbours
    i0 = int(math.floor(f)); w1 = f - i0
    for idx, w in ((i0, 1 - w1), (i0 + 1, w1)):
        idx = min(max(idx, 0), TONGUE_N - 1)
        v[dl][idx] = v[dl].get(idx, 0.0) + w
for i in range(RINGS):
    for k in range(AROUND):
        f = bm.faces.new((rings[i][k], rings[i][(k + 1) % AROUND], rings[i + 1][(k + 1) % AROUND], rings[i + 1][k]))
        f.smooth = True
        for lp, (du, dv) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            lp[uvl].uv = ((k + du) / AROUND, (i + dv) / RINGS * 4)
for k in range(AROUND):
    bm.faces.new((rings[RINGS][k], rings[RINGS][(k + 1) % AROUND], tip)).smooth = True
# the tendrils: soft round worms, a little thinner toward a rounded tip
T_RINGS, T_AROUND = 12, 7
for k in range(TENDRILS):
    base, along = tendril_line(k)
    length = tendril_len(k) + 0.004
    base = base + Vector((0, 0, OFF)) - along * 0.004          # starts just inside the tongue's end
    side = along.orthogonal().normalized(); other = along.cross(side)
    groups = [tongue.vertex_groups["tendril_%d_%d" % (k + 1, j + 1)].index for j in range(TENDRIL_BONES)]
    trings = []
    for i in range(T_RINGS + 1):
        s = i / T_RINGS
        r = 0.0046 - 0.0016 * s
        r *= 1.0 + 0.10 * math.sin(s * 19 + k)                 # faint segments, like a worm
        if s > 0.86:
            r *= math.sqrt(max(0.30, 1 - ((s - 0.86) / 0.14) ** 2))
        ring = []
        for j in range(T_AROUND):
            a = j / T_AROUND * math.tau
            v = bm.verts.new(base + along * length * s + (side * math.cos(a) + other * math.sin(a)) * r)
            f = min(s * TENDRIL_BONES, TENDRIL_BONES - 1e-4) - 0.5
            i0 = int(math.floor(f)); w1 = f - i0
            for idx, w in ((i0, 1 - w1), (i0 + 1, w1)):
                g = groups[min(max(idx, 0), TENDRIL_BONES - 1)]
                v[dl][g] = v[dl].get(g, 0.0) + w
            ring.append(v)
        trings.append(ring)
    for i in range(T_RINGS):
        for j in range(T_AROUND):
            f = bm.faces.new((trings[i][j], trings[i][(j + 1) % T_AROUND], trings[i + 1][(j + 1) % T_AROUND], trings[i + 1][j]))
            f.smooth = True
            for lp, (du, dv) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                lp[uvl].uv = ((j + du) / T_AROUND * 0.3, (i + dv) / T_RINGS * 0.4)
    bm.faces.new(trings[T_RINGS]).smooth = True
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(tongue.data); bm.free()
tongue.data.materials.append(MAT_FLESH)
tongue.parent = rig
tongue.modifiers.new("Armature", "ARMATURE").object = rig

tris = sum(len(p.vertices) - 2 for o in (body, tongue) for p in o.data.polygons)
print("CRAWLER_TRIS", tris, "bones", len(arm_data.bones))
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "crawler.blend"))
print("SAVED")
