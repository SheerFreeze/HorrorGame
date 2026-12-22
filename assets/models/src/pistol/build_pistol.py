# Builds the pistol: an old steel service pistol with wooden grips, no brand.
# Run:  blender --background --factory-startup --python build_pistol.py -- [--render]
# Writes pistol.blend next to this file and ../../weapons/pistol.glb.
#
# Gun coordinates used below: L = along the barrel (muzzle forward), H = up, X = to the side.
# In Blender that is (X, L, H); the glb exporter turns it into Godot's (X, H, -L),
# so the muzzle points to -Z in Godot and the origin matches the old box pistol.
import bpy, bmesh, sys, os, math
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_GLB = os.path.normpath(os.path.join(HERE, "..", "..", "weapons", "pistol.glb"))
TEX = os.path.join(HERE, "textures")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection


# ---------------------------------------------------------------- textures
def value_noise(size, cells, rng):
    g = rng.random((cells, cells))
    t = np.arange(size) * cells / size
    i0 = np.floor(t).astype(int) % cells
    i1 = (i0 + 1) % cells
    f = t - np.floor(t)
    f = f * f * (3 - 2 * f)
    a = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
    b = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def fbm(size, cells, octaves, rng):
    out = np.zeros((size, size))
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        out += value_noise(size, cells, rng) * amp
        total += amp
        amp *= 0.5
        cells *= 2
    return out / total


def make_image(name, rgb, colorspace="sRGB"):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), dtype=np.float32)
    px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    os.makedirs(TEX, exist_ok=True)
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()
    img.colorspace_settings.name = colorspace
    return img


def metal_textures():
    rng = np.random.default_rng(7)
    s = 512
    cloud = fbm(s, 4, 5, rng)
    fine = fbm(s, 48, 3, rng)
    wear = np.clip((fbm(s, 5, 5, rng) - 0.60) * 4.0, 0, 1)        # worn patches
    scratch = np.zeros((s, s))
    for _ in range(45):                                           # short scratches, mostly along the gun
        x, y = rng.integers(0, s, 2)
        ln = int(rng.integers(8, 70))
        slope = rng.normal(0, 0.12)
        for k in range(ln):
            scratch[int(y + k * slope) % s, (x + k) % s] = rng.uniform(0.15, 0.55)
    base = np.array([0.150, 0.158, 0.180])
    worn = np.array([0.55, 0.53, 0.50])
    col_ = base[None, None, :] * (0.75 + 0.5 * cloud[..., None])
    mix = np.clip(wear * 0.30 + scratch * 0.45, 0, 1)[..., None]
    col_ = col_ * (1 - mix) + worn[None, None, :] * mix
    rough = np.clip(0.36 + 0.18 * cloud + 0.10 * fine + 0.12 * wear + 0.2 * scratch, 0.05, 1)
    orm = np.stack([np.ones((s, s)), rough, np.full((s, s), 0.7)], axis=-1)
    return make_image("pistol_steel_color", col_), make_image("pistol_steel_orm", orm, "Non-Color")


def wood_textures():
    rng = np.random.default_rng(3)
    s = 512
    v, u = np.mgrid[0:s, 0:s] / s
    warp = fbm(s, 3, 4, rng)
    streak = fbm(s, 96, 2, rng)[:, ::1]
    streak = (streak + np.roll(streak, 3, 0) + np.roll(streak, 7, 0) + np.roll(streak, 12, 0) + np.roll(streak, 18, 0)) / 5
    grain = 0.5 + 0.5 * np.sin((u * 13 + warp * 1.4 + v * 0.5) * math.tau)
    grain = 0.45 * grain + 0.55 * streak
    pores = fbm(s, 64, 2, rng)
    t = np.clip(0.65 * grain + 0.35 * pores, 0, 1)[..., None]
    dark = np.array([0.085, 0.042, 0.022])
    light = np.array([0.19, 0.098, 0.048])
    col_ = dark * (1 - t) + light * t
    # checkering: small pyramids inside a border, worn smoother in the middle of the palm
    n = 34
    a = ((u + v) * n) % 1.0
    b = ((u - v) * n) % 1.0
    height = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)) * 2
    border = np.clip((np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) - 0.10) * 30, 0, 1)
    palm = 1 - 0.55 * np.exp(-(((u - 0.45) / 0.25) ** 2 + ((v - 0.5) / 0.3) ** 2))
    height = height * border * palm
    col_ = col_ * (0.72 + 0.28 * (1 - border[..., None] * 0.6 * (1 - height[..., None])))
    dx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    nrm = np.stack([-dx * 2.2, -dy * 2.2, np.ones_like(dx)], axis=-1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    rough = np.clip(0.42 + 0.25 * pores + 0.15 * border * (1 - palm), 0, 1)
    orm = np.stack([np.ones((s, s)), rough, np.zeros((s, s))], axis=-1)
    return (make_image("pistol_grip_color", col_), make_image("pistol_grip_orm", orm, "Non-Color"),
            make_image("pistol_grip_normal", nrm * 0.5 + 0.5, "Non-Color"))


def material(name, color=None, metallic=0.0, roughness=0.5, color_img=None, orm_img=None, normal_img=None, edge_wear=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    if color:
        b.inputs["Base Color"].default_value = (*color, 1)
    if color_img:
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = color_img
        if edge_wear:
            vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
            mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
            mx.inputs["Factor"].default_value = 1.0
            nt.links.new(n.outputs["Color"], mx.inputs["A"]); nt.links.new(vc.outputs["Color"], mx.inputs["B"])
            nt.links.new(mx.outputs["Result"], b.inputs["Base Color"])
        else:
            nt.links.new(n.outputs["Color"], b.inputs["Base Color"])
    if orm_img:
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = orm_img
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(n.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], b.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], b.inputs["Metallic"])
    if normal_img:
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = normal_img
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.0
        nt.links.new(n.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


steel_c, steel_orm = metal_textures()
grip_c, grip_orm, grip_n = wood_textures()
MAT_BLUED = material("pistol_steel_blued_vcol", color_img=steel_c, orm_img=steel_orm, edge_wear=True)
MAT_BARE = material("pistol_steel_bare", color=(0.30, 0.29, 0.28), metallic=1.0, roughness=0.42)
MAT_WOOD = material("pistol_grip_wood", color_img=grip_c, orm_img=grip_orm, normal_img=grip_n)
MAT_BLACK = material("pistol_bore", color=(0.004, 0.004, 0.004), roughness=0.9)


# ---------------------------------------------------------------- geometry helpers
def fillet(points, radii, seg=4):
    """Round the corners of a closed outline. radii: one per point (0 = sharp)."""
    out = []
    n = len(points)
    for i, p in enumerate(points):
        r = radii[i] if i < len(radii) else 0
        p = Vector(p)
        if r <= 0:
            out.append(p); continue
        a = Vector(points[i - 1]); c = Vector(points[(i + 1) % n])
        da, dc = (a - p), (c - p)
        ang = da.angle(dc)
        d = min(r / math.tan(ang / 2), da.length * 0.45, dc.length * 0.45)
        s, e = p + da.normalized() * d, p + dc.normalized() * d
        for k in range(seg + 1):
            t = k / seg
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * p + t ** 2 * e)
    return out


def new_obj(name, bm, mat, bevel=0.0006, bevel_seg=2):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.append(mat)
    if bevel > 0:
        m = ob.modifiers.new("Bevel", "BEVEL")
        m.width = bevel; m.segments = bevel_seg; m.limit_method = "ANGLE"; m.angle_limit = math.radians(40)
        m.harden_normals = False
    return ob


def prism(name, outline, width, mat, x=0.0, **kw):
    """Side outline [(L, H)...] pushed out along X, centred on x."""
    bm = bmesh.new()
    vs = [bm.verts.new((x - width / 2, p[0], p[1])) for p in outline]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, verts=[v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)], vec=(width, 0, 0))
    return new_obj(name, bm, mat, **kw)


def bar(name, section, l0, l1, mat, **kw):
    """Cross-section [(X, H)...] pushed along the barrel from l0 to l1."""
    bm = bmesh.new()
    vs = [bm.verts.new((p[0], l0, p[1])) for p in section]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, verts=[v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)], vec=(0, l1 - l0, 0))
    return new_obj(name, bm, mat, **kw)


def ring(name, outer, inner, width, mat, **kw):
    """A loop (the trigger guard): outer and inner outlines with the same number of points."""
    bm = bmesh.new()
    n = len(outer)
    lo = [bm.verts.new((-width / 2, p[0], p[1])) for p in outer]
    li = [bm.verts.new((-width / 2, p[0], p[1])) for p in inner]
    ro = [bm.verts.new((width / 2, p[0], p[1])) for p in outer]
    ri = [bm.verts.new((width / 2, p[0], p[1])) for p in inner]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], li[j], li[i]))
        bm.faces.new((ro[i], ri[i], ri[j], ro[j]))
        bm.faces.new((lo[i], ro[i], ro[j], lo[j]))
        bm.faces.new((li[i], li[j], ri[j], ri[i]))
    return new_obj(name, bm, mat, **kw)


def cyl(name, radius, p0, p1, mat, seg=16, **kw):
    """A cylinder from p0 to p1 (Blender coordinates)."""
    bm = bmesh.new()
    p0, p1 = Vector(p0), Vector(p1)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=radius, radius2=radius, depth=(p1 - p0).length)
    rot = Vector((0, 0, 1)).rotation_difference((p1 - p0).normalized()).to_matrix()
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(p0 + p1) / 2)
    kw.setdefault("bevel", 0.0003)
    return new_obj(name, bm, mat, **kw)


def box(name, lo, hi, mat, **kw):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    lo, hi = Vector(lo), Vector(hi)
    bmesh.ops.scale(bm, verts=bm.verts, vec=hi - lo)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(lo + hi) / 2)
    return new_obj(name, bm, mat, **kw)


def cut(target, cutter):
    m = target.modifiers.new("Cut", "BOOLEAN")
    m.object = cutter; m.operation = "DIFFERENCE"; m.solver = "EXACT"
    cutter.hide_render = True
    cutter["cutter"] = True


def finish(ob):
    """Apply the modifiers, shade smooth with sharp creases kept, add box-projected UVs."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    bpy.data.meshes.remove(old)
    for p in me.polygons:
        p.use_smooth = True
    me.use_auto_smooth = True
    me.auto_smooth_angle = math.radians(35)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    scale = 1 / 0.11
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        a, b = [i for i in range(3) if i != ax]
        for lp in f.loops:
            co = lp.vert.co
            lp[uv].uv = (co[a] * scale + 0.13 * ax, co[b] * scale + 0.29 * ax)
    # worn edges: outside corners get a bright vertex colour, flat faces a dark one (blued steel only)
    blued = me.materials and me.materials[0] == MAT_BLUED
    cl = bm.loops.layers.color.new("Col")
    for v in bm.verts:
        w = 0.0
        if blued:
            for e in v.link_edges:
                if len(e.link_faces) == 2:
                    w = max(w, e.calc_face_angle_signed())
            w = min(max(w / math.radians(40), 0.0), 1.0)
            w = w * (0.55 + 0.45 * ((math.sin(v.co.y * 900) * math.sin(v.co.z * 700 + v.co.x * 1300)) * 0.5 + 0.5))
        c = 0.40 + 0.60 * w if blued else 1.0
        for lp in v.link_loops:
            lp[cl] = (c, c, c, 1.0)
    bm.to_mesh(me); bm.free()
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = 0


def side_uv(ob, lo, hi):
    """UVs straight from the side, 0..1 over the given (L, H) box: for the grip panels."""
    me = ob.data
    for lp in me.loops:
        co = me.vertices[lp.vertex_index].co
        me.uv_layers[0].data[lp.index].uv = ((co.y - lo[0]) / (hi[0] - lo[0]), (co.z - lo[1]) / (hi[1] - lo[1]))


def join(name, parts):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = name
    parts[0].data.name = name
    return parts[0]


# ---------------------------------------------------------------- the gun
MUZZLE, REAR = 0.150, -0.036          # slide ends, along L
BORE_H = 0.0345                       # height of the barrel's middle
SW = 0.0125                           # half the slide's width

# Slide: the top half is narrower and rounded over, like old service pistols.
slide_sec = fillet([(-SW, 0.0165), (SW, 0.0165), (SW, 0.031), (0.0105, 0.033), (0.0105, 0.041),
                    (0.0065, 0.0465), (-0.0065, 0.0465), (-0.0105, 0.041), (-0.0105, 0.033), (-SW, 0.031)],
                   [0, 0, 0.0008, 0.0008, 0.004, 0.003, 0.003, 0.004, 0.0008, 0.0008], seg=3)
slide = bar("Slide", slide_sec, REAR, MUZZLE, MAT_BLUED)
# ejection port, on the right and over the top
cut(slide, box("c_port", (0.002, 0.012, 0.034), (0.02, 0.046, 0.06), MAT_BLUED, bevel=0))
# the lower front of the slide slopes up toward the muzzle
cut(slide, prism("c_nose", [(0.151, 0.010), (0.151, 0.0235), (0.139, 0.010)], 0.05, MAT_BLUED, bevel=0))
# grasping grooves at the back, both sides
for i in range(9):
    l = REAR + 0.006 + i * 0.0028
    for sx in (-1, 1):
        g = box("c_groove", (sx * 0.0117, l, 0.018), (sx * 0.02, l + 0.0013, 0.0318), MAT_BLUED, bevel=0)
        g.rotation_euler = (math.radians(-12), 0, 0)
        g.location = (0, 0.005, -0.0003)
        cut(slide, g)
# bore and recoil-spring holes in the front
cut(slide, cyl("c_bore", 0.0064, (0, 0.12, BORE_H), (0, 0.16, BORE_H), MAT_BLUED, bevel=0, seg=20))

barrel = cyl("Barrel", 0.0060, (0, 0.050, BORE_H), (0, MUZZLE + 0.0015, BORE_H), MAT_BARE, seg=20, bevel=0.0004)
cut(barrel, cyl("c_rifling", 0.0045, (0, 0.13, BORE_H), (0, 0.16, BORE_H), MAT_BLACK, bevel=0, seg=16))
bore_dark = cyl("BoreDark", 0.0046, (0, 0.132, BORE_H), (0, 0.1325, BORE_H), MAT_BLACK, bevel=0, seg=16)
chamber = box("Chamber", (-0.0085, 0.0125, 0.026), (0.0118, 0.0455, 0.0445), MAT_BARE, bevel=0.0012)
spring_plug = cyl("SpringPlug", 0.0038, (0, 0.14, 0.0225), (0, MUZZLE - 0.0052, 0.0225), MAT_BLUED, seg=14)

front_sight = prism("FrontSight", [(0.146, 0.046), (0.136, 0.046), (0.1385, 0.0515), (0.1445, 0.0515)], 0.0028, MAT_BLUED, bevel=0.0003)
rear_sight = prism("RearSight", [(REAR + 0.004, 0.046), (REAR + 0.016, 0.046), (REAR + 0.013, 0.0525), (REAR + 0.004, 0.0525)],
                   0.015, MAT_BLUED, bevel=0.0004)
cut(rear_sight, box("c_notch", (-0.0016, REAR, 0.0495), (0.0016, REAR + 0.03, 0.06), MAT_BLUED, bevel=0))
back_plate = box("BackPlate", (-0.0075, REAR - 0.0006, 0.021), (0.0075, REAR + 0.002, 0.042), MAT_BLUED, bevel=0.0005)
pin_hole = cyl("FiringPin", 0.0016, (0, REAR - 0.0009, BORE_H), (0, REAR + 0.002, BORE_H), MAT_BARE, seg=10)

extractor = box("Extractor", (0.0122, -0.012, 0.0335), (0.0131, 0.012, 0.0372), MAT_BARE, bevel=0.0003)

# Frame with the grip: one side outline.
frame_pts = [(0.104, 0.0165), (-0.037, 0.0165), (-0.047, 0.0155), (-0.0545, 0.0095), (-0.047, 0.004),
             (-0.0435, -0.012), (-0.047, -0.040), (-0.0585, -0.088), (-0.060, -0.099), (-0.0075, -0.099),
             (0.0105, -0.040), (0.0165, -0.016), (0.0235, -0.0045), (0.080, -0.0045), (0.086, 0.0035), (0.104, 0.0045)]
frame_r = [0.003, 0, 0.004, 0.0025, 0.006, 0.012, 0.03, 0.01, 0.003, 0.003, 0.03, 0.008, 0.006, 0.003, 0.004, 0.003]
frame = prism("Frame", fillet(frame_pts, frame_r, seg=4), 0.0225, MAT_BLUED, bevel=0.0009)

g_out = fillet([(0.014, -0.002), (0.014, -0.0390), (0.0850, -0.0390), (0.0850, -0.002)], [0, 0.009, 0.019, 0], seg=9)
g_in = fillet([(0.0195, -0.002), (0.0195, -0.0345), (0.0790, -0.0345), (0.0790, -0.002)], [0, 0.0085, 0.0155, 0], seg=9)
guard = ring("Guard", g_out, g_in, 0.0125, MAT_BLUED, bevel=0.0009)

trigger = prism("Trigger", fillet([(0.0405, -0.002), (0.0475, -0.002), (0.0455, -0.014), (0.0495, -0.0275),
                                   (0.0455, -0.0285), (0.0395, -0.015)], [0, 0, 0.01, 0.001, 0.001, 0.01], seg=3),
                0.0062, MAT_BLUED, bevel=0.0007)

# Hammer, down, with a spur for the thumb.
hammer = prism("Hammer", fillet([(REAR - 0.0005, 0.0165), (REAR - 0.0005, 0.036), (REAR - 0.004, 0.0405), (REAR - 0.0165, 0.0395),
                                 (REAR - 0.0165, 0.0355), (REAR - 0.008, 0.033), (REAR - 0.0075, 0.0165)],
                                [0, 0.002, 0.002, 0.0015, 0.0015, 0.004, 0], seg=3),
               0.0072, MAT_BLUED, bevel=0.0005)

for i in range(11):
    h = -0.045 - i * 0.0042
    l = 0.0105 + (h + 0.040) * (0.018 / 0.059)
    cut(frame, box("c_strap", (-0.02, l - 0.0012, h), (0.02, l + 0.0012, h + 0.0016), MAT_BLUED, bevel=0))

# Wooden grip panels with two screws each.
panel_pts = [(-0.0415, -0.004), (0.0135, -0.004), (0.0085, -0.034), (-0.0085, -0.094), (-0.0545, -0.094), (-0.052, -0.082), (-0.0425, -0.038)]
panel_r = [0.006, 0.006, 0.03, 0.004, 0.004, 0.01, 0.03]
P_LO, P_HI = (-0.060, -0.096), (0.0155, -0.002)
panels = []
for sx in (-1, 1):
    p = prism("GripPanel", fillet(panel_pts, panel_r, seg=4), 0.0046, MAT_WOOD, x=sx * 0.0128, bevel=0.0016, bevel_seg=3)
    panels.append(p)
    for (l, h) in ((-0.019, -0.020), (-0.036, -0.080)):
        s = cyl("GripScrew", 0.0026, (sx * 0.0148, l, h), (sx * 0.0156, l, h), MAT_BARE, seg=12, bevel=0.0002)
        slot = box("c_slot", (sx * 0.0153, l - 0.004, h - 0.00035), (sx * 0.017, l + 0.004, h + 0.00035), MAT_BARE, bevel=0)
        slot.rotation_euler = (0.6 * sx + l * 30, 0, 0)
        slot.location = Vector((0, l, h)) - slot.rotation_euler.to_matrix() @ Vector((0, l, h))
        cut(s, slot)
        panels.append(s)

# Magazine: the body goes up inside the grip, the floor plate shows under it.
mag_plate = prism("MagPlate", fillet([(-0.0615, -0.099), (-0.004, -0.099), (-0.003, -0.1035), (-0.0625, -0.1035)],
                                     [0.001, 0.001, 0.002, 0.002], seg=2), 0.0215, MAT_BLUED, bevel=0.0006)
mag_body = prism("MagBody", [(-0.052, -0.099), (-0.014, -0.099), (0.012, -0.004), (-0.026, -0.004)], 0.0165, MAT_BLUED, bevel=0.0005)

# Small controls on the left side (the side the right hand's thumb reaches).
LX = -0.01125
stop = prism("SlideStop", fillet([(0.012, 0.0085), (0.050, 0.0085), (0.050, 0.0125), (0.024, 0.0135), (0.012, 0.0155)],
                                 [0.001, 0.002, 0.002, 0, 0.001], seg=2), 0.0022, MAT_BLUED, x=LX - 0.0011, bevel=0.0004)
stop_pin_l = cyl("StopPin", 0.0028, (LX - 0.0026, 0.046, 0.0105), (LX, 0.046, 0.0105), MAT_BLUED, seg=12)
stop_pin_r = cyl("StopPinR", 0.0022, (-LX, 0.046, 0.0105), (-LX + 0.0006, 0.046, 0.0105), MAT_BARE, seg=12)
safety = prism("Safety", fillet([(-0.044, 0.008), (-0.026, 0.0075), (-0.0255, 0.0105), (-0.035, 0.0125), (-0.044, 0.0125)],
                                [0.001, 0.001, 0.001, 0, 0.001], seg=2), 0.0026, MAT_BLUED, x=LX - 0.0013, bevel=0.0004)
mag_button = cyl("MagButton", 0.0032, (LX - 0.0018, 0.0125, -0.0095), (LX, 0.0125, -0.0095), MAT_BLUED, seg=12)
pins = [cyl("Pin", 0.0015, (-0.0114, l, h), (0.0114, l, h), MAT_BARE, seg=10, bevel=0.0002)
        for (l, h) in ((0.0325, 0.0045), (-0.040, 0.0095), (-0.050, -0.090))]
lanyard = ring("LanyardLoop",
               fillet([(-0.058, -0.099), (-0.050, -0.099), (-0.050, -0.108), (-0.058, -0.108)], [0, 0, 0.003, 0.003], seg=3),
               fillet([(-0.0565, -0.099), (-0.0515, -0.099), (-0.0515, -0.1065), (-0.0565, -0.1065)], [0, 0, 0.002, 0.002], seg=3),
               0.0022, MAT_BARE, bevel=0.0003)

# ---------------------------------------------------------------- finish and group into moving parts
everything = [o for o in col.objects if "cutter" not in o]
for o in everything:
    finish(o)
for o in [o for o in col.objects if "cutter" in o]:
    bpy.data.objects.remove(o)
for p in panels:
    if p.name.startswith("GripPanel"):
        side_uv(p, P_LO, P_HI)

slide = join("Slide", [slide, front_sight, rear_sight, back_plate, pin_hole, spring_plug, extractor])
barrel = join("Barrel", [barrel, bore_dark, chamber])
frame = join("Frame", [frame, guard, stop, stop_pin_l, stop_pin_r, safety, mag_button, lanyard] + pins)
grips = join("Grips", panels)
magazine = join("Magazine", [mag_plate, mag_body])
PARTS = [slide, barrel, frame, grips, magazine, trigger, hammer]

root = bpy.data.objects.new("PistolModel", None)
col.objects.link(root)
for o in PARTS:
    o.parent = root

tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PARTS)
print("PISTOL_TRIS", tris)
for o in PARTS:
    bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
    print("PART", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons),
          [round(min(v[i] for v in bb), 4) for i in range(3)], [round(max(v[i] for v in bb), 4) for i in range(3)])

# Nothing in the saved file may name this computer's folders: pictures are packed and get relative
# paths, no backup copy (.blend1) is written, and the render output path is cleared.
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
scene.render.filepath = "//"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "pistol.blend"), relative_remap=True)
for img in bpy.data.images:
    if img.filepath:
        img.filepath = "//textures/" + os.path.basename(img.filepath)
bpy.ops.wm.save_mainfile()
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
for o in bpy.context.selected_objects:
    o.select_set(False)
root.select_set(True)
for o in PARTS:
    o.select_set(True)
# For the export the steel's colour goes straight from its picture: the exporter then writes the
# worn-edge vertex colours, and Godot multiplies them in by itself (as the Blender material does).
_nt = MAT_BLUED.node_tree
_tex = next(n for n in _nt.nodes if n.type == "TEX_IMAGE" and n.image == steel_c)
_nt.links.new(_tex.outputs["Color"], _nt.nodes["Principled BSDF"].inputs["Base Color"])
bpy.ops.export_scene.gltf(filepath=OUT_GLB, use_selection=True, export_apply=True, export_yup=True,
                          export_image_format="AUTO")
print("EXPORTED", OUT_GLB, os.path.getsize(OUT_GLB))
