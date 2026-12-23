"""Builds the front porch's pieces: the pillar and the length of railing between two pillars.
Run:  blender --background --factory-startup --python build_porch.py
Writes porch.blend next to this file, and ../../house/porch_post.glb and porch_rail.glb.

Both keep the gray-box pieces' measures, so they drop into the same places: the pillar stands on its origin and is
3.45 m tall; the railing is 3.4 m long along X, 1 m high, with its origin on the floor under its middle.
Old white paint over wood, peeling. Dirt low down is painted into the model (vertex colours), not into the picture."""
import bpy, bmesh, os, math
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "house"))
TEX = os.path.join(HERE, "textures")
# How far gone the paint is: 0 fresh, 1 rotten. The rental starts clean and staged, so the game's pieces are nearly fresh;
# run with -- --rotten to see the far end (it writes nothing for the game).
import sys
ROTTEN = "--rotten" in sys.argv
WEAR = 1.0 if ROTTEN else 0.15
CREAM = (0.70, 0.67, 0.59)      # the trim's paint, on the porch and round the windows
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection


# ---------------------------------------------------------------- the paint
def value_noise(size, cells, rng):
    g = rng.random((cells, cells))
    t = np.arange(size) * cells / size
    i0 = np.floor(t).astype(int) % cells; i1 = (i0 + 1) % cells
    f = t - np.floor(t); f = f * f * (3 - 2 * f)
    a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
    b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def fbm(size, cells, octaves, rng):
    out = np.zeros((size, size)); amp, total = 1.0, 0.0
    for _ in range(octaves):
        out += value_noise(size, cells, rng) * amp; total += amp; amp *= 0.5; cells *= 2
    return out / total


def step(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def make_image(name, rgb, colorspace="sRGB"):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), dtype=np.float32); px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    os.makedirs(TEX, exist_ok=True)
    img.filepath_raw = os.path.join(TEX, name + ".png"); img.file_format = "PNG"; img.save()
    img.colorspace_settings.name = colorspace
    return img


def paint_textures():
    """One metre of painted board, the grain running up the picture; it repeats on all sides."""
    rng = np.random.default_rng(11); s = 1024
    fine = fbm(s, 128, 2, rng)
    streak = sum(np.roll(fine, k, 0) for k in range(0, 200, 8)) / 25            # long fibres up the board
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    cloud = fbm(s, 4, 5, rng)
    tall = fbm(s, 8, 4, rng); tall = sum(np.roll(tall, k, 0) for k in range(0, 240, 24)) / 10
    tall = (tall - tall.min()) / (tall.max() - tall.min())
    peel = step(0.55 * fbm(s, 7, 5, rng) + 0.45 * tall, 0.90 - 0.31 * WEAR, 0.93 - 0.31 * WEAR)           # where the paint has come off
    lines = fbm(s, 14, 4, rng) * 0.6 + streak * 0.4
    crack = (1 - step(np.abs(lines - 0.5), 0.0, 0.012)) * (1 - peel) * step(cloud, 0.35, 0.6)   # hairline cracks in the paint
    drip = step(sum(np.roll(fbm(s, 24, 2, rng), k, 0) for k in range(0, 400, 20)) / 20, 0.56, 0.68)
    paint = np.array(CREAM)[None, None, :] * (0.97 + 0.03 * cloud + 0.05 * (streak - 0.5))[..., None]      # even: one metre repeats along every rail, so any mark in it would too
    paint = paint * (1 - (0.16 * WEAR ** 2) * drip[..., None] * np.array([0.6, 0.8, 1.0]))    # yellow-brown runs
    wood = np.array([0.24, 0.21, 0.18])[None, None, :] * (0.55 + 0.9 * streak[..., None])
    colour = paint * (1 - peel[..., None]) + wood * peel[..., None]
    colour = colour * (1 - (0.55 * WEAR ** 2) * crack[..., None])
    edge = step(peel, 0.05, 0.5) * (1 - step(peel, 0.5, 0.95))                  # the lifted lip of the paint
    colour = np.clip(colour * (1 + 0.10 * edge[..., None]), 0, 1)
    height = (1 - peel) * 1.0 + peel * (0.25 * streak) - 0.5 * WEAR * crack + 0.06 * streak + 0.25 * edge
    dx = np.roll(height, -1, 1) - np.roll(height, 1, 1); dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    nrm = np.stack([-dx * 3.0, -dy * 3.0, np.ones_like(dx)], axis=-1); nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    rough = np.clip(0.50 + 0.10 * cloud + 0.36 * peel + 0.2 * crack, 0, 1)
    orm = np.stack([np.ones((s, s)), rough, np.zeros((s, s))], axis=-1)
    return (make_image("porch_paint_color", colour), make_image("porch_paint_orm", orm, "Non-Color"),
            make_image("porch_paint_normal", nrm * 0.5 + 0.5, "Non-Color"))


def material(name, color_img, orm_img, normal_img):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = color_img; tex.name = "colour"
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
    mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mx.inputs["A"]); nt.links.new(vc.outputs["Color"], mx.inputs["B"])
    nt.links.new(mx.outputs["Result"], b.inputs["Base Color"])
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = orm_img
    sep = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(n.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], b.inputs["Roughness"])
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = normal_img
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(n.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


PAINT = material("porch_paint_vcol", *paint_textures())


# ---------------------------------------------------------------- shapes
def obj_from(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); col.objects.link(o); me.materials.append(PAINT)
    return o


def arc(ch, cz, r, a0, a1, n=5):
    return [(ch + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def square_sweep(name, profile):
    """A square post whose half-width changes with height: profile is (half-width, height) from the bottom up."""
    bm = bmesh.new(); rings = []
    for h, z in profile:
        rings.append([bm.verts.new((sx * h, sy * h, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for a, b in zip(rings, rings[1:]):
        for i in range(4):
            bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    return obj_from(bm, name)


def box(name, lo, hi):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    lo, hi = Vector(lo), Vector(hi)
    for v in bm.verts:
        v.co = Vector(((lo.x + hi.x) / 2 + v.co.x * (hi.x - lo.x), (lo.y + hi.y) / 2 + v.co.y * (hi.y - lo.y), (lo.z + hi.z) / 2 + v.co.z * (hi.z - lo.z)))
    return obj_from(bm, name)


def only(o):
    for x in bpy.data.objects:
        x.select_set(x is o)
    bpy.context.view_layer.objects.active = o


def cut(o, cutter):
    m = o.modifiers.new("cut", "BOOLEAN"); m.object = cutter; m.operation = "DIFFERENCE"; m.solver = "EXACT"
    only(o); bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)


def join(name, parts):
    for x in bpy.data.objects:
        x.select_set(x in parts)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join(); parts[0].name = name; parts[0].data.name = name
    return parts[0]


def finish(o, width=0.003, grain="Z", levels=()):
    """Rounds every sharp edge a little, adds points at the given heights (for the dirt), lays the picture on, paints the dirt."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    for z in levels:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1))
    bm.to_mesh(o.data); bm.free()
    bev = o.modifiers.new("bevel", "BEVEL"); bev.width = width; bev.segments = 2; bev.limit_method = "ANGLE"; bev.angle_limit = math.radians(40); bev.harden_normals = True
    only(o); o.data.use_auto_smooth = True; o.data.auto_smooth_angle = math.radians(40)
    bpy.ops.object.modifier_apply(modifier=bev.name)
    for p in o.data.polygons:
        p.use_smooth = True
    me = o.data
    me.uv_layers.new(name="UVMap"); me.vertex_colors.new(name="Col")
    uv, colour = me.uv_layers["UVMap"], me.vertex_colors["Col"]      # fetched after both exist: adding one moves the other
    for p in me.polygons:
        n = p.normal
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            if grain == "X":                      # a rail: the fibres run along it
                uv.data[li].uv = ((c.y + c.z) * 1.0 + 0.37, c.x)
            elif abs(n.z) > 0.7:
                uv.data[li].uv = (c.x + 0.21, c.y + 0.63)
            elif abs(n.x) > abs(n.y):
                uv.data[li].uv = (c.y + 0.5 * (n.x > 0), c.z)
            else:
                uv.data[li].uv = (c.x + 0.25 + 0.5 * (n.y > 0), c.z)
            low = math.exp(-max(c.z, 0) / 0.20)                 # rain splash and rot near the floor
            shade = 1 - (0.18 + 0.37 * WEAR) * low
            tint = Vector((1, 1, 1)).lerp(Vector((0.78, 0.80, 0.62)), min(1, low * (0.5 + 0.8 * WEAR)))     # a little green in it
            colour.data[li].color = (shade * tint.x, shade * tint.y, shade * tint.z, 1)
    return o


# ---------------------------------------------------------------- the pillar
def shaft_half(z):
    return 0.132 + (0.115 - 0.132) * (z - 0.26) / (3.17 - 0.26)


profile = ([(0.180, 0.0), (0.180, 0.160), (0.165, 0.168)] + arc(0.165, 0.190, 0.022, -90, 90) + [(0.158, 0.212), (0.158, 0.234)]
           + arc(0.158, 0.260, 0.026, -90, -180)[1:] + [(0.115, 3.17)] + arc(0.115, 3.185, 0.012, -90, 90, 4) + [(0.115, 3.26)]
           + arc(0.165, 3.26, 0.050, 180, 90)[1:] + [(0.172, 3.31), (0.172, 3.33)] + arc(0.172, 3.36, 0.030, -90, 0)[1:]
           + [(0.205, 3.36), (0.205, 3.45)])
post = square_sweep("PorchPost", profile)
# a sunk panel on each face, as on a boxed column
for turn in range(4):
    bm = bmesh.new(); lo, hi = 0.46, 2.92
    pts = []
    for z in (lo, hi):
        h = shaft_half(z); w = h - 0.042
        pts.append([(h - 0.011, -w, z), (0.3, -w, z), (0.3, w, z), (h - 0.011, w, z)])
    a = [bm.verts.new(p) for p in pts[0]]; b = [bm.verts.new(p) for p in pts[1]]
    for i in range(4):
        bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bm.faces.new(a[::-1]); bm.faces.new(b)
    cutter = obj_from(bm, "c_panel"); cutter.data.transform(Matrix.Rotation(math.radians(90 * turn), 4, "Z"))
    cut(post, cutter)
finish(post, 0.003, "Z", (0.05, 0.11, 0.30, 0.42, 0.60, 0.85, 1.2))

# ---------------------------------------------------------------- the railing
L = 3.4
top = box("c_top", (-L / 2, -0.06, 0.94), (L / 2, 0.06, 1.0))
grip = box("c_grip", (-L / 2, -0.035, 0.90), (L / 2, 0.035, 0.94))               # the narrower piece under the hand rail
low = box("c_low", (-L / 2, -0.04, 0.09), (L / 2, 0.04, 0.15))
rails = join("PorchRailBars", [top, grip, low])
finish(rails, 0.006, "X")
count = 27; gap = L / count
balusters = []
for i in range(count):
    x = -L / 2 + gap * (i + 0.5)
    b = square_sweep("c_bal", [(0.0225, 0.15), (0.0225, 0.30), (0.016, 0.33), (0.016, 0.72), (0.0225, 0.75), (0.0225, 0.90)])
    b.data.transform(Matrix.Translation((x, 0, 0)))
    balusters.append(b)
bal = join("PorchRailBalusters", balusters)
finish(bal, 0.002, "Z")
rail = join("PorchRail", [rails, bal])

# ---------------------------------------------------------------- what casts their shadows
# A shadow shows none of the fine shape, and each piece is drawn again for every shadow layer. So each piece comes with a
# plain version, a little inside the real one, that only casts the shadow (the import script sees the name ending in Shadow).
post_shadow = join("PorchPostShadow", [box("c_s", (-0.178, -0.178, 0.0), (0.178, 0.178, 0.16)), box("c_s", (-0.12, -0.12, 0.16), (0.12, 0.12, 3.36)),
                                       box("c_s", (-0.2, -0.2, 3.36), (0.2, 0.2, 3.45))])
rail_shadow = join("PorchRailShadow", [box("c_s", (-L / 2, -0.055, 0.905), (L / 2, 0.055, 0.995)), box("c_s", (-L / 2, -0.035, 0.095), (L / 2, 0.035, 0.145))]
                   + [box("c_s", (-L / 2 + gap * (i + 0.5) - 0.017, -0.017, 0.145), (-L / 2 + gap * (i + 0.5) + 0.017, 0.017, 0.905)) for i in range(count)])
for o in (post_shadow, rail_shadow):
    o.data.materials.clear()
    print("PART", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris")

for o in (post, rail):
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bb = [Vector(c) for c in o.bound_box]
    print("PART", o.name, tris, "tris", [round(min(v[i] for v in bb), 3) for i in range(3)], [round(max(v[i] for v in bb), 3) for i in range(3)])

bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
scene.render.filepath = "//"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "porch_rotten.blend" if ROTTEN else "porch.blend"), relative_remap=True)
for img in bpy.data.images:
    if img.filepath:
        img.filepath = "//textures/" + os.path.basename(img.filepath)
bpy.ops.wm.save_mainfile()
# For the export the colour goes straight from its picture: Godot multiplies the vertex colours in by itself.
nt = PAINT.node_tree
nt.links.new(nt.nodes["colour"].outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
os.makedirs(OUT, exist_ok=True)
for o, name in (() if ROTTEN else ((post, "porch_post"), (rail, "porch_rail"))):
    only(o); bpy.data.objects[o.name + "Shadow"].select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED", name, os.path.getsize(path) // 1024, "KB")
