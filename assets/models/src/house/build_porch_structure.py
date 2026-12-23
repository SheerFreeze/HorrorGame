"""Builds the rest of the porch around the pillars: the floor boards, the beam on top of the pillars with the board
along the edge of the roof, and the ceiling. Run build_porch.py first (it makes the white paint's pictures), then:
    blender --background --factory-startup --python build_porch_structure.py
Writes porch_structure.blend next to this file and ../../house/porch_structure.glb.

Unlike the pillar and the railing this is one piece made for this house: it is built at the house's own measures,
taken from the gray-box (scenes/levels/house/porch.tscn and the porch slabs in ground_floor.tscn), so it goes in
at 0,0,0. If the gray-box porch changes size, change the numbers under "the house's measures" and build again.
All points below are written as in Godot (X, Y up, Z); P() turns them into Blender's."""
import bpy, bmesh, os, math, sys
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "house"))
TEX = os.path.join(HERE, "textures")
# How far gone it is: 0 fresh, 1 rotten. The game's piece is nearly fresh; -- --rotten shows the far end and writes
# nothing for the game.
ROTTEN = "--rotten" in sys.argv
WEAR = 1.0 if ROTTEN else 0.15
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection

# ---------------------------------------------------------------- the house's measures
XL, XR = -7.3152, 64.3738          # outer edges of the porch floor, left and right
ZB, ZF = 7.3152, 39.5021           # its back ends and its front edge
HX0, HX1, HZ = 0.0, 57.0586, 32.1869   # the house's side walls and front wall
POST_L, POST_R, POST_F = -7.0152, 64.0738, 39.2021     # the lines the pillars stand on
BEAM_B = 7.5152                    # where the side beams end at the back
EAVE_L, EAVE_R, EAVE_F, EAVE_B = -7.7152, 64.7738, 39.9021, 6.9152     # the edge of the porch roof
SLOPE = (4.81 - 3.5633) / 8.0152   # the roof's underside: 4.81 at the wall, falling this much per metre outward
TOP, BOT = 0.015, -0.002           # the boards lie on the gray-box slab, whose top is 0


def P(x, y, z):
    return (x, -z, y)


# ---------------------------------------------------------------- pictures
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


def unit(a):
    return (a - a.min()) / (a.max() - a.min())


def smear(a, axis, reach, count):
    return unit(sum(np.roll(a, k, axis) for k in range(0, reach, max(1, reach // count))))


def make_image(name, rgb, colorspace="sRGB"):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    px = np.ones((h, w, 4), dtype=np.float32); px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    os.makedirs(TEX, exist_ok=True)
    img.filepath_raw = os.path.join(TEX, name + ".png"); img.file_format = "PNG"; img.save()
    img.colorspace_settings.name = colorspace
    return img


def normal_from(height, strength):
    dx = np.roll(height, -1, 1) - np.roll(height, 1, 1); dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(dx)], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def floor_textures():
    """Stained floor board: the picture is half a metre across and two metres along the board (up the picture)."""
    rng = np.random.default_rng(23); s = 1024
    streak = smear(fbm(s, 256, 2, rng), 0, 320, 40)                 # fibres
    warp = smear(fbm(s, 3, 3, rng), 0, 512, 16)
    across = (np.arange(s) / s)[None, :]
    rings = (0.5 + 0.5 * np.sin(2 * np.pi * (9 * across + 0.9 * warp))) ** 2      # the darker lines of the grain
    cloud = fbm(s, 4, 4, rng)
    colour = np.array([0.50, 0.33, 0.20])[None, None, :] * ((0.72 + 0.30 * streak) * (1 - 0.13 * rings) * (0.90 + 0.20 * cloud))[..., None]
    worn = step(fbm(s, 6, 4, rng) * 0.7 + 0.3 * streak, 0.60 - 0.28 * WEAR, 0.72 - 0.28 * WEAR)      # the stain walked and rained off
    grey = np.array([0.40, 0.38, 0.35])[None, None, :] * (0.65 + 0.55 * streak)[..., None]
    colour = colour * (1 - worn[..., None] * (0.05 + 0.9 * WEAR)) + grey * worn[..., None] * (0.05 + 0.9 * WEAR)
    height = 0.6 * streak - 0.4 * rings - 0.2 * worn
    rough = np.clip(0.46 + 0.10 * rings + 0.38 * worn + 0.3 * WEAR * cloud, 0, 1)
    orm = np.stack([np.ones((s, s)), rough, np.zeros((s, s))], axis=-1)
    return (make_image("porch_floor_color", np.clip(colour, 0, 1)), make_image("porch_floor_orm", orm, "Non-Color"),
            make_image("porch_floor_normal", normal_from(height, 2.0 + 2.0 * WEAR), "Non-Color"))


def ceiling_textures():
    """Painted bead board, one metre square, twelve boards to the metre, the boards running across the picture."""
    rng = np.random.default_rng(31); s = 1024
    within = ((np.arange(s) / s)[:, None] * 12) % 1.0 * np.ones((1, s))          # 0 to 1 across each board
    edge = np.minimum(within, 1 - within) / 12                                   # metres to the nearest joint
    groove = 1 - step(edge, 0.0008, 0.0040)
    bead = np.clip(1 - ((within / 12 - 0.011) / 0.0045) ** 2, 0, 1)             # the round bead beside the joint
    brush = smear(fbm(s, 256, 2, rng), 1, 300, 30)
    cloud = fbm(s, 4, 4, rng)
    paint = np.array([0.66, 0.77, 0.76])[None, None, :] * (0.93 + 0.07 * cloud)[..., None]
    peel = step(0.6 * fbm(s, 7, 5, rng) + 0.4 * smear(fbm(s, 8, 3, rng), 1, 200, 10), 1.03 - 0.43 * WEAR, 1.06 - 0.43 * WEAR)
    stain = step(fbm(s, 3, 4, rng), 0.62, 0.70) * WEAR
    wood = np.array([0.25, 0.21, 0.17])[None, None, :] * (0.6 + 0.8 * brush)[..., None]
    colour = paint * (1 - 0.40 * groove[..., None]) * (1 - 0.5 * stain[..., None] * np.array([0.5, 0.75, 1.0]))
    colour = colour * (1 - peel[..., None]) + wood * peel[..., None]
    height = -1.0 * groove + 0.6 * bead + 0.05 * brush - 0.3 * peel
    rough = np.clip(0.42 + 0.12 * cloud + 0.4 * peel + 0.2 * groove, 0, 1)
    orm = np.stack([np.ones((s, s)), rough, np.zeros((s, s))], axis=-1)
    return (make_image("porch_ceiling_color", np.clip(colour, 0, 1)), make_image("porch_ceiling_orm", orm, "Non-Color"),
            make_image("porch_ceiling_normal", normal_from(height, 2.5), "Non-Color"))


def paint_textures():
    """The pillars' white paint, as build_porch.py left it."""
    out = []
    for part, space in (("color", "sRGB"), ("orm", "Non-Color"), ("normal", "Non-Color")):
        img = bpy.data.images.load(os.path.join(TEX, "porch_paint_%s.png" % part)); img.colorspace_settings.name = space
        out.append(img)
    return out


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


FLOOR = material("porch_floor_vcol", *floor_textures())
CEILING = material("porch_ceiling_vcol", *ceiling_textures())
PAINT = material("porch_paint_vcol", *paint_textures())


# ---------------------------------------------------------------- building faces
class Part:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.colour = self.bm.loops.layers.color.new("Col")

    def face(self, points, want, uvs, colours, smooth=False):
        """points: Godot points or ready vertices; want: which way it must face; uvs and colours: one per point."""
        verts = [p if isinstance(p, bmesh.types.BMVert) else self.bm.verts.new(P(*p)) for p in points]
        try:
            f = self.bm.faces.new(verts)
        except ValueError:
            return None
        f.normal_update()
        if f.normal.length < 1e-9:
            self.bm.faces.remove(f); return None
        if f.normal.dot(Vector(P(*want))) < 0:
            f.normal_flip()
        index = {v: i for i, v in enumerate(verts)}
        for loop in f.loops:
            i = index[loop.vert]
            loop[self.uv].uv = uvs[i]
            c = colours[i] if isinstance(colours, list) else colours
            loop[self.colour] = (c[0], c[1], c[2], 1.0)
        f.smooth = smooth
        return f

    def done(self, name, mat, auto_smooth=None):
        me = bpy.data.meshes.new(name); self.bm.to_mesh(me); self.bm.free()
        me.color_attributes.active_color_index = me.color_attributes.render_color_index = 0     # or the export leaves the painted-in colours out
        o = bpy.data.objects.new(name, me); col.objects.link(o); me.materials.append(mat)
        if auto_smooth:
            me.use_auto_smooth = True; me.auto_smooth_angle = math.radians(auto_smooth)
        return o


def weathered(tint, metres_in):
    """Rain reaches the outer edge of the floor: darker and a little green there."""
    w = math.exp(-max(metres_in, 0.0) / 0.7)
    shade = 1 - (0.12 + 0.30 * WEAR) * w
    green = Vector((1, 1, 1)).lerp(Vector((0.80, 0.84, 0.70)), min(1.0, w * (0.3 + 0.7 * WEAR)))
    return (tint[0] * shade * green.x, tint[1] * shade * green.y, tint[2] * shade * green.z)


# ---------------------------------------------------------------- the floor
BOARD, GAP, EDGE = 0.145, 0.005, 0.14       # a board with its gap; the gap; the board that frames the outer edge
INSET = EDGE + GAP
rng = np.random.default_rng(5)
floor = Part()


def lay(t0, t1, s_start, s_end, at, tdir, sdir, outer_edge, outer_is_end):
    """A field of boards. t runs across the boards and s along them; at(s, t) gives X and Z.
    s_start(t) and s_end(t) say where a board begins and ends (slanted where two fields meet at a corner)."""
    count = round((t1 - t0) / BOARD); pitch = (t1 - t0) / count

    def pt(s, t, y):
        x, z = at(s, t); return (x, y, z)

    def inward(s):
        return (outer_edge - s) if outer_is_end else (s - outer_edge)

    for i in range(count):
        a = t0 + i * pitch + GAP / 2; b = t0 + (i + 1) * pitch - GAP / 2
        a0, b0, a1, b1 = s_start(a), s_start(b), s_end(a), s_end(b)
        a0, b0 = min(a0, a1), min(b0, b1)
        if (a1 - a0) + (b1 - b0) < 0.01:
            continue
        r = 0.82 + 0.18 * rng.random(); h = (rng.random() - 0.5) * 0.08
        tint = (r * (1 + h), r, r * (1 - h))
        u0 = rng.random(); u1 = u0 + (b - a) / 0.5
        lo, hi = max(a0, b0), min(a1, b1)
        pieces = [[(a0, b0), (a1, b1)]]
        if hi - lo > 2.6:                                   # one butt joint, on a joist line
            steps = int((hi - lo - 1.8) / 0.61)
            joint = lo + 0.9 + 0.61 * rng.integers(0, steps + 1)
            pieces = [[(a0, b0), (joint - 0.0015, joint - 0.0015)], [(joint + 0.0015, joint + 0.0015), (a1, b1)]]
        for start, end in pieces:
            v0 = rng.random()
            plo, phi = max(start), min(end)
            cuts = [start]
            for d in (0.5, 1.4):                            # more points near the outer edge, for the weathering
                c = (outer_edge - d) if outer_is_end else (outer_edge + d)
                if plo + 0.05 < c < phi - 0.05:
                    cuts.append((c, c))
            cuts.append(end); cuts.sort(key=lambda c: c[0] + c[1])
            for (sa0, sb0), (sa1, sb1) in zip(cuts, cuts[1:]):
                floor.face([pt(sa0, a, TOP), pt(sb0, b, TOP), pt(sb1, b, TOP), pt(sa1, a, TOP)], (0, 1, 0),
                           [(u0, v0 + sa0 / 2), (u1, v0 + sb0 / 2), (u1, v0 + sb1 / 2), (u0, v0 + sa1 / 2)],
                           [weathered(tint, inward(sa0)), weathered(tint, inward(sb0)), weathered(tint, inward(sb1)), weathered(tint, inward(sa1))])
            dark = (tint[0] * 0.5, tint[1] * 0.5, tint[2] * 0.5)
            for t, s0, s1, sign in ((a, start[0], end[0], -1), (b, start[1], end[1], 1)):          # the two long sides
                floor.face([pt(s0, t, TOP), pt(s1, t, TOP), pt(s1, t, BOT), pt(s0, t, BOT)], tuple(sign * c for c in tdir),
                           [(u0, v0 + s0 / 2), (u0, v0 + s1 / 2), (u0 + 0.02, v0 + s1 / 2), (u0 + 0.02, v0 + s0 / 2)], dark)
            for (sa, sb), sign in ((start, -1), (end, 1)):                                           # the two ends
                floor.face([pt(sa, a, TOP), pt(sb, b, TOP), pt(sb, b, BOT), pt(sa, a, BOT)], tuple(sign * c for c in sdir),
                           [(u0, v0), (u1, v0), (u1, v0 + 0.01), (u0, v0 + 0.01)], dark)


def frame(outer0, outer1, inner0, inner1, outward):
    """A board along an outer edge of the floor, its ends cut to meet the next one; it hangs over and covers the slab's side."""
    o0, o1 = Vector(outer0), Vector(outer1); i0, i1 = Vector(inner0), Vector(inner1)
    d = (o1 - o0).normalized(); length = (o1 - o0).length
    si0, si1 = (i0 - o0).dot(d), (i1 - o0).dot(d); ibase = i0 - d * si0
    cuts = [(0.0, si0)] + [(c, c) for c in np.arange(3.6, length, 3.6) if max(0, si0) + 0.4 < c < min(length, si1) - 0.4] + [(length, si1)]
    for (so0, sn0), (so1, sn1) in zip(cuts, cuts[1:]):
        r = 0.80 + 0.16 * rng.random(); tint = weathered((r, r, r * 0.97), 0.25)
        u0 = rng.random(); u1 = u0 + EDGE / 0.5; v0 = rng.random()
        pa, pb, pc, pd = o0 + d * so0, o0 + d * so1, ibase + d * sn1, ibase + d * sn0
        floor.face([(pa.x, TOP, pa.y), (pb.x, TOP, pb.y), (pc.x, TOP, pc.y), (pd.x, TOP, pd.y)], (0, 1, 0),
                   [(u0, v0 + so0 / 2), (u0, v0 + so1 / 2), (u1, v0 + sn1 / 2), (u1, v0 + sn0 / 2)], tint)
        low = (tint[0] * 0.7, tint[1] * 0.72, tint[2] * 0.62)
        floor.face([(pa.x, TOP, pa.y), (pb.x, TOP, pb.y), (pb.x, -0.03, pb.y), (pa.x, -0.03, pa.y)], (outward[0], 0, outward[1]),
                   [(u0, v0 + so0 / 2), (u0, v0 + so1 / 2), (u0 + 0.09, v0 + so1 / 2), (u0 + 0.09, v0 + so0 / 2)], [tint, tint, low, low])


M = 0.003       # half the gap where two fields meet on the slant at a front corner
# in front of the house: the boards run out from the wall (along Z)
lay(XL + INSET, XR - INSET,
    lambda x: HZ + (M - x if x < HX0 else (x - HX1 + M if x > HX1 else 0.0)), lambda x: ZF - INSET,
    lambda s, t: (t, s), (1, 0, 0), (0, 0, 1), ZF - INSET, True)
# the left side: the boards run out from the side wall (along X), the outer edge is where they begin
lay(ZB + INSET, ZF - INSET,
    lambda z: XL + INSET, lambda z: HX0 - (z - HZ + M if z > HZ else 0.0),
    lambda s, t: (s, t), (0, 0, 1), (1, 0, 0), XL + INSET, False)
# the right side
lay(ZB + INSET, ZF - INSET,
    lambda z: HX1 + (z - HZ + M if z > HZ else 0.0), lambda z: XR - INSET,
    lambda s, t: (s, t), (0, 0, 1), (1, 0, 0), XR - INSET, True)
O = 0.02        # how far the framing board hangs over the slab
frame((XL - O, ZF + O), (XR + O, ZF + O), (XL + EDGE, ZF - EDGE), (XR - EDGE, ZF - EDGE), (0, 1))
frame((XL - O, ZB - O), (XL - O, ZF + O), (XL + EDGE, ZB + EDGE), (XL + EDGE, ZF - EDGE), (-1, 0))
frame((XR + O, ZB - O), (XR + O, ZF + O), (XR - EDGE, ZB + EDGE), (XR - EDGE, ZF - EDGE), (1, 0))
frame((XL - O, ZB - O), (HX0, ZB - O), (XL + EDGE, ZB + EDGE), (HX0, ZB + EDGE), (0, -1))
frame((XR + O, ZB - O), (HX1, ZB - O), (XR - EDGE, ZB + EDGE), (HX1, ZB + EDGE), (0, -1))
floor_obj = floor.done("PorchFloor", FLOOR)


# ---------------------------------------------------------------- the beam on the pillars, and the roof's edge board
def arc(cd, cy, r, a0, a1, n=5):
    return [(cd + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


beam = Part()
WHITE = (0.96, 0.96, 0.96)


def sweep(profile, corners, axis_y, closed_ends):
    """Runs a profile (distance outward from the line, height) round the three sides. corners(d) gives the four
    plan points of the line moved outward by d: back left, front left, front right, back right."""
    along = [0.0]
    c0 = corners(0.0)
    for k in range(3):
        along.append(along[-1] + (Vector(c0[k + 1]) - Vector(c0[k])).length)
    across = [0.0]
    for (d0, y0), (d1, y1) in zip(profile, profile[1:]):
        across.append(across[-1] + math.hypot(d1 - d0, y1 - y0))
    rings = []
    for k in range(4):
        rings.append([beam.bm.verts.new(P(corners(d)[k][0], y, corners(d)[k][1])) for d, y in profile])
    for k in range(3):
        for i in range(len(profile) - 1):
            quad = [rings[k][i], rings[k][i + 1], rings[k + 1][i + 1], rings[k + 1][i]]
            mid = sum((Vector(v.co) for v in quad), Vector()) / 4
            gx, gy, gz = mid.x, mid.z, -mid.y
            core = (c0[k][0], axis_y, gz) if k != 1 else (gx, axis_y, c0[1][1])
            want = (gx - core[0], gy - core[1], gz - core[2])
            beam.face(quad, want, [(across[i], along[k]), (across[i + 1], along[k]), (across[i + 1], along[k + 1]), (across[i], along[k + 1])], WHITE, smooth=True)
    if closed_ends:
        for k, want in ((0, (0, 0, -1)), (3, (0, 0, -1))):
            pts = [(corners(d)[k][0], y, corners(d)[k][1]) for d, y in profile]
            beam.face(pts, want, [(d, y) for d, y in profile], WHITE)


# the beam: two flat bands, the upper one standing out, and a hollow moulding up to the roof; the same inside and out
half = [(0.13, 3.45), (0.13, 3.555), (0.15, 3.572), (0.15, 3.655)] + arc(0.20, 3.655, 0.05, 180, 90)[1:] + [(0.20, 3.76)]
profile = [(-d, y) for d, y in reversed(half)] + half
sweep(profile, lambda d: [(POST_L - d, BEAM_B), (POST_L - d, POST_F + d), (POST_R + d, POST_F + d), (POST_R + d, BEAM_B)], 3.6, True)
# the board along the roof's edge, over the gray-box roof's own edge
sweep([(-0.01, 3.585), (0.024, 3.585), (0.024, 3.775), (-0.01, 3.775)],
      lambda d: [(EAVE_L - d, EAVE_B), (EAVE_L - d, EAVE_F + d), (EAVE_R + d, EAVE_F + d), (EAVE_R + d, EAVE_B)], 3.68, False)
beam_obj = beam.done("PorchBeam", PAINT, auto_smooth=40)

# ---------------------------------------------------------------- the ceiling
ceiling = Part()
DROP = 0.012                                    # just under the gray-box roof, so the two never flicker
RUN = math.sqrt(1 + SLOPE * SLOPE)              # metres of ceiling per metre outward


def under(out):
    return 4.81 - SLOPE * out - DROP


def panel(points, along, out):
    """points: plan points; along(x, z) is the distance along the porch, out(x, z) the distance out from the wall."""
    pts = [(x, under(out(x, z)), z) for x, z in points]
    shade = [0.80 + 0.20 * min(1.0, out(x, z) / 7.7) for x, z in points]        # dimmer up by the wall
    ceiling.face(pts, (0, -1, 0), [(along(x, z), out(x, z) * RUN) for x, z in points], [(s, s, s) for s in shade])


def strips(points_at, along, out, count):
    for i in range(count):
        panel(points_at(i / count) + points_at((i + 1) / count)[::-1], along, out)


WIDE = EAVE_F - HZ
# cut into strips from the wall outward so the dimming has points to hang on
strips(lambda f: [(HX0 - WIDE * f, EAVE_B), (HX0 - WIDE * f, HZ + WIDE * f)], lambda x, z: z, lambda x, z: HX0 - x, 4)
strips(lambda f: [(HX0 - WIDE * f, HZ + WIDE * f), (HX1 + WIDE * f, HZ + WIDE * f)], lambda x, z: x, lambda x, z: z - HZ, 4)
strips(lambda f: [(HX1 + WIDE * f, HZ + WIDE * f), (HX1 + WIDE * f, EAVE_B)], lambda x, z: z, lambda x, z: x - HX1, 4)
ceiling_obj = ceiling.done("PorchCeiling", CEILING)

# ---------------------------------------------------------------- save and export
parts = [floor_obj, beam_obj, ceiling_obj]
for o in parts:
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("PART", o.name, tris, "tris", len(o.data.vertices), "points")
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
scene.render.filepath = "//"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "porch_structure_rotten.blend" if ROTTEN else "porch_structure.blend"), relative_remap=True)
for img in bpy.data.images:
    if img.filepath:
        img.filepath = "//textures/" + os.path.basename(img.filepath)
bpy.ops.wm.save_mainfile()
if not ROTTEN:
    # For the export the colour goes straight from its picture: Godot multiplies the vertex colours in by itself.
    for m in (FLOOR, CEILING, PAINT):
        nt = m.node_tree
        nt.links.new(nt.nodes["colour"].outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    os.makedirs(OUT, exist_ok=True)
    for x in bpy.data.objects:
        x.select_set(x in parts)
    bpy.context.view_layer.objects.active = parts[0]
    path = os.path.join(OUT, "porch_structure.glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED porch_structure", os.path.getsize(path) // 1024, "KB")
