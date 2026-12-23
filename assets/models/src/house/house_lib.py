"""Shared by the house's build scripts: pictures made from noise, the material they go on, and a way to build
meshes face by face from points written as in Godot (X, Y up, Z)."""
import bpy, bmesh, os, math, sys, re
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "house"))
TEX = os.path.join(HERE, "textures")
REPO = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
# How far gone everything is: 0 fresh, 1 rotten. The game's pieces are nearly fresh; -- --rotten shows the far end
# and writes nothing for the game.
ROTTEN = "--rotten" in sys.argv
WEAR = 1.0 if ROTTEN else 0.15


def P(x, y, z):
    """A Godot point as Blender has it."""
    return (x, -z, y)


# ---------------------------------------------------------------- the house's measures
LX, LZ = 57.0586, 32.1869          # the outside walls' middle lines run from 0 to these
HALF = 0.075                       # half a wall's thickness
BOTTOM, TOP = -0.02, 8.55          # the ground outside; where the roof starts
RIDGE = 15.05                      # top of the side gables, over the middle of the house
FRONT_GABLE = (21.9456, 39.5021, 13.6181)      # the gable over the front door: from X, to X, top
SKIN = HALF + 0.02                 # the siding stands this far out from a wall's middle line
PROUD = SKIN + 0.03                # and the trim this far
CASING = 0.11                      # width of the boards round a window or door
DIRT = 0.5                         # how dirty the siding is: 0 clean, 1 filthy (the rot is WEAR, in house_lib.py)

# ---------------------------------------------------------------- the four sides
# run: the axis a wall runs along; at: where its middle line is on the other axis; out: which way is outside
SIDES = {"front": ("x", LZ, 1, LX), "back": ("x", 0.0, -1, LX), "left": ("z", 0.0, -1, LZ), "right": ("z", LX, 1, LZ)}


def place(side, u, y, d):
    """A point on a side: u metres along the wall, y up, d metres outward from the wall's middle line."""
    run, at, out, _ = SIDES[side]
    return (u, y, at + out * d) if run == "x" else (at + out * d, y, u)


def outward(side):
    run, at, out, _ = SIDES[side]
    return (0, 0, out) if run == "x" else (out, 0, 0)


def openings():
    """Windows and outside doors from the gray-box: side -> list of (u from, u to, y from, y to, is a door)."""
    found = {s: [] for s in SIDES}
    for name in ("ground_floor", "upper_floor"):
        text = open(os.path.join(REPO, "scenes", "levels", "house", name + ".tscn"), encoding="utf-8").read()
        for block in re.split(r"\n(?=\[node )", text):
            m = re.match(r'\[node name="((?:WindowOpening|Opening)_[^"]*)" type="CSGBox3D" parent="Walls"', block)
            if not m:
                continue
            x, y, z = [float(v) for v in re.search(r"transform = Transform3D\(([^)]*)\)", block).group(1).split(",")][9:12]
            sx, sy, sz = [float(v) for v in re.search(r"size = Vector3\(([^)]*)\)", block).group(1).split(",")]
            door = m.group(1).startswith("Opening_")
            if abs(z - LZ) < 0.01:
                found["front"].append((x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2, door))
            elif abs(z) < 0.01:
                found["back"].append((x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2, door))
            elif abs(x) < 0.01:
                found["left"].append((z - sz / 2, z + sz / 2, y - sy / 2, y + sy / 2, door))
            elif abs(x - LX) < 0.01:
                found["right"].append((z - sz / 2, z + sz / 2, y - sy / 2, y + sy / 2, door))
    return found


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


def load_images(stem):
    """The three pictures another build script left in textures/: colour, roughness, bumps."""
    out = []
    for part, space in (("color", "sRGB"), ("orm", "Non-Color"), ("normal", "Non-Color")):
        img = bpy.data.images.load(os.path.join(TEX, "%s_%s.png" % (stem, part))); img.colorspace_settings.name = space
        out.append(img)
    return out


def normal_from(height, strength):
    dx = np.roll(height, -1, 1) - np.roll(height, 1, 1); dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(dx)], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def orm_from(rough):
    return np.stack([np.ones_like(rough), np.clip(rough, 0, 1), np.zeros_like(rough)], axis=-1)


def material(name, color_img, orm_img, normal_img):
    """A name ending in _vcol gets the mesh's painted-in colours multiplied in, here and in the game."""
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


class Part:
    """One mesh, built face by face."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.colour = self.bm.loops.layers.color.new("Col")

    def face(self, points, want, uvs, colours, smooth=False):
        """points: Godot points; want: which way it must face; uvs: one per point; colours: one, or one per point."""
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

    def box(self, lo, hi, colour_at, skip=()):
        """A board from corner to corner (Godot points). The picture's grain runs along its longest side.
        colour_at(point) gives the painted-in colour; skip names faces to leave out: "x-", "x+", "y-", "y+", "z-", "z+"."""
        lo, hi = [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)]
        size = [hi[i] - lo[i] for i in range(3)]
        longest = max(range(3), key=lambda i: size[i])
        shift = (lo[0] * 0.37 + lo[1] * 0.53 + lo[2] * 0.71) % 1.0      # so two boards never show the same patch
        for axis in range(3):
            for sign, name in ((-1, "xyz"[axis] + "-"), (1, "xyz"[axis] + "+")):
                if name in skip:
                    continue
                a, b = [i for i in range(3) if i != axis]
                fixed = hi[axis] if sign > 0 else lo[axis]
                pts = []
                for ca, cb in ((lo[a], lo[b]), (hi[a], lo[b]), (hi[a], hi[b]), (lo[a], hi[b])):
                    p = [0.0, 0.0, 0.0]; p[axis] = fixed; p[a] = ca; p[b] = cb; pts.append(tuple(p))
                if a == longest:
                    uvs = [(p[b] + shift, p[a]) for p in pts]
                elif b == longest:
                    uvs = [(p[a] + shift, p[b]) for p in pts]
                else:
                    uvs = [(p[a] + shift, p[b] + shift) for p in pts]
                want = [0, 0, 0]; want[axis] = sign
                self.face(pts, tuple(want), uvs, [colour_at(p) for p in pts])

    def done(self, name, mat, auto_smooth=None):
        me = bpy.data.meshes.new(name); self.bm.to_mesh(me); self.bm.free()
        me.color_attributes.active_color_index = me.color_attributes.render_color_index = 0     # or the export leaves the painted-in colours out
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat)
        if auto_smooth:
            me.use_auto_smooth = True; me.auto_smooth_angle = math.radians(auto_smooth)
        return o


def save_and_export(blend_name, glb_name, parts, materials):
    """Saves the Blender file with its pictures packed in, and (unless --rotten) writes the game's glb."""
    scene = bpy.context.scene
    for o in parts:
        print("PART", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris", len(o.data.vertices), "points")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    scene.render.filepath = "//"
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, blend_name + ("_rotten" if ROTTEN else "") + ".blend"), relative_remap=True)
    for img in bpy.data.images:
        if img.filepath:
            img.filepath = "//textures/" + os.path.basename(img.filepath)
    bpy.ops.wm.save_mainfile()
    if ROTTEN:
        return
    # For the export the colour goes straight from its picture: Godot multiplies the painted-in colours in by itself.
    for m in materials:
        nt = m.node_tree
        nt.links.new(nt.nodes["colour"].outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    os.makedirs(OUT, exist_ok=True)
    for x in bpy.data.objects:
        x.select_set(x in parts)
    bpy.context.view_layer.objects.active = parts[0]
    path = os.path.join(OUT, glb_name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED", glb_name, os.path.getsize(path) // 1024, "KB")
