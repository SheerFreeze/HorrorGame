"""Shared by the furniture build scripts. Every piece of furniture is one mesh with one material, and all pieces use
the same material and the same three pictures, so the game has little to switch between when it draws a room.
The picture (2 m along, four bands up) holds: stained wood, painted wood, woven rush, dark iron. Each band repeats
along its length only; a part takes a slice of its band, and its colour is painted into the mesh.
Points are written as in Godot (X, Y up, Z); pieces stand on the floor at the origin, front toward +Z."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "house"))
from house_lib import *

FHERE = os.path.dirname(os.path.abspath(__file__))
FOUT = os.path.normpath(os.path.join(FHERE, "..", "..", "furniture"))
WOOD, PAINT, RUSH, IRON = 0, 1, 2, 3
ALONG = 2.0                 # metres of a band's length in the picture
ACROSS = 0.24               # metres of a band's height; a wider part stretches over the whole band
EDGE = 0.012                # kept clear at a band's edges, so one band never shows in its neighbour


def atlas():
    rng = np.random.default_rng(81); w, h = 2048, 256
    def noise(cells_x, octaves):
        big = fbm(2048, cells_x, octaves, rng)
        return big[:h * 2:2, :]
    bands = []; heights = []; roughs = []
    # stained wood: long grain, a few darker streaks, pores
    grain = smear(fbm(2048, 300, 2, rng), 1, 500, 40)[:h, :]; figure = smear(fbm(2048, 20, 4, rng), 1, 300, 20)[:h, :]
    wood = np.array([0.62, 0.50, 0.38])[None, None, :] * (0.52 + 0.62 * grain + 0.30 * figure)[..., None]
    bands.append(wood); heights.append(0.10 * grain); roughs.append(0.46 + 0.14 * grain)
    # painted wood: milk paint, brushed along, rubbed through to the wood in soft patches
    brush = smear(fbm(2048, 260, 2, rng), 1, 400, 30)[:h, :]
    rub = step(noise(14, 4), 0.70 - 0.3 * WEAR, 0.80 - 0.3 * WEAR)
    paint = np.array([0.80, 0.80, 0.78])[None, None, :] * (0.93 + 0.07 * brush)[..., None]
    paint = paint * (1 - rub[..., None]) + (wood * 0.8) * rub[..., None]
    bands.append(paint); heights.append(0.05 * brush - 0.12 * rub); roughs.append(0.50 + 0.25 * rub)
    # woven rush: twisted strands side by side, 16 up the band (a seat lays them in four triangles)
    y, x = np.mgrid[0:h, 0:w]; ry = y / h * 16; rx = x / w * 160
    strand = np.sin((ry % 1.0) * math.pi) ** 0.7                 # strands lie side by side along the band
    twist = 0.80 + 0.20 * np.sin(rx * 2.2 + np.floor(ry) * 1.7)
    rush = np.array([0.66, 0.56, 0.36])[None, None, :] * ((0.45 + 0.55 * strand) * twist * (0.9 + 0.2 * noise(40, 2)))[..., None]
    bands.append(rush); heights.append(0.9 * strand); roughs.append(0.75 + 0.0 * strand)
    # dark iron: forged, pitted, a little rust
    pit = noise(200, 3); rust = step(noise(18, 4), 0.62 - 0.3 * WEAR, 0.75 - 0.3 * WEAR)
    iron = np.array([0.10, 0.10, 0.11])[None, None, :] * (0.8 + 0.4 * pit)[..., None]
    iron = iron * (1 - 0.7 * rust[..., None]) + np.array([0.30, 0.15, 0.08])[None, None, :] * 0.7 * rust[..., None]
    bands.append(iron); heights.append(0.3 * pit); roughs.append(0.42 + 0.4 * rust)
    colour = np.concatenate([b for b in bands], axis=0)
    height = np.concatenate(heights, axis=0); rough = np.concatenate(roughs, axis=0)
    return (make_image("furniture_color", np.clip(colour, 0, 1)), make_image("furniture_orm", orm_from(rough), "Non-Color"),
            make_image("furniture_normal", normal_from(height, 1.5), "Non-Color"))


def furniture_material():
    return material("farm_furniture_vcol", *atlas())


class Piece(Part):
    """A piece of furniture, built part by part. Colours are tints painted into the mesh."""

    def __init__(self, seed):
        super().__init__(); self.rng = np.random.default_rng(seed)

    def place_uv(self, band, along, across, width, shift):
        """Where a point of a part lies in the picture: along its length, across its width (0 to width)."""
        span = 0.25 - 2 * EDGE
        take = min(1.0, width / ACROSS) * span
        return (along / ALONG + shift[0], band * 0.25 + EDGE + shift[1] * (span - take) + (across / max(width, 1e-6)) * take)

    def quad(self, pts, want, band, tint, length_axis, shift=None, smooth=False):
        """A four-sided face. length_axis: 0, 1 or 2, the Godot axis its grain runs along."""
        shift = shift if shift is not None else (self.rng.random(), self.rng.random())
        other = [i for i in range(3) if i != length_axis and abs(want[i]) < 0.5]
        cross = other[0] if other else [i for i in range(3) if i != length_axis][0]
        lo = min(p[cross] for p in pts); width = max(p[cross] for p in pts) - lo
        tints = tint if isinstance(tint, list) else [tint] * len(pts)
        return self.face(pts, want, [self.place_uv(band, p[length_axis], p[cross] - lo, width, shift) for p in pts], tints, smooth)

    def bar(self, a, b, wa, wb, band, tint, cap=True, feet=0.0):
        """A square bar from the middle of one end to the middle of the other, wa and wb wide (width, depth) at the ends.
        Its grain runs along it. feet: how much darker it gets toward end a (a leg's foot)."""
        a, b = Vector(a), Vector(b); axis = max(range(3), key=lambda i: abs(b[i] - a[i]))
        u, v = [i for i in range(3) if i != axis]
        shift = (self.rng.random(), self.rng.random())
        def ring(c, w):
            out = []
            for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = [c[0], c[1], c[2]]; p[u] += su * w[0] / 2; p[v] += sv * w[1] / 2; out.append(tuple(p))
            return out
        ra, rb = ring(a, wa), ring(b, wb)
        dark = tuple(c * (1 - feet) for c in tint)
        for i in range(4):
            j = (i + 1) % 4
            mid = [(ra[i][k] + ra[j][k]) / 2 - a[k] for k in range(3)]; mid[axis] = 0
            pts = [ra[i], ra[j], rb[j], rb[i]]
            other = u if abs(mid[u]) < abs(mid[v]) else v
            lo = min(p[other] for p in pts); width = max(max(p[other] for p in pts) - lo, 1e-6)
            self.face(pts, tuple(mid), [self.place_uv(band, p[axis], p[other] - lo, width, shift) for p in pts], [dark, dark, tint, tint])
        if cap:
            for r, c, other_end in ((rb, b, a), (ra, a, b)):
                want = tuple(c[k] - other_end[k] for k in range(3))
                self.face(r, want, [self.place_uv(band, p[u], p[v] - min(q[v] for q in r), max(wa[1], wb[1]), shift) for p in r], tint if r is rb else dark)

    def slab(self, lo, hi, band, tint, grain=None, skip=()):
        """A flat board or block from corner to corner; grain: the axis its grain runs along (its longest by default)."""
        lo, hi = [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)]
        size = [hi[i] - lo[i] for i in range(3)]
        grain = max(range(3), key=lambda i: size[i]) if grain is None else grain
        shift = (self.rng.random(), self.rng.random())
        for axis in range(3):
            for sign, name in ((-1, "xyz"[axis] + "-"), (1, "xyz"[axis] + "+")):
                if name in skip:
                    continue
                a, b = [i for i in range(3) if i != axis]
                fixed = hi[axis] if sign > 0 else lo[axis]; pts = []
                for ca, cb in ((lo[a], lo[b]), (hi[a], lo[b]), (hi[a], hi[b]), (lo[a], hi[b])):
                    p = [0.0, 0.0, 0.0]; p[axis] = fixed; p[a] = ca; p[b] = cb; pts.append(tuple(p))
                along = grain if grain != axis else a
                cross = b if along == a else a
                want = [0, 0, 0]; want[axis] = sign
                self.face(pts, tuple(want), [self.place_uv(band, p[along], p[cross] - lo[cross], size[cross], shift) for p in pts], tint)


def finish(piece, name, mat, review_only=False):
    """Names the mesh, saves <name>.blend here and writes assets/models/furniture/<name>.glb without its pictures:
    the game gives every piece the one shared material (see scripts/tools/model_post_import.gd)."""
    o = piece.done(name, mat, auto_smooth=40)
    print("PART", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris")
    bpy.ops.file.pack_all(); bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(FHERE, name + ".blend"))
    if ROTTEN or review_only:
        return o
    os.makedirs(FOUT, exist_ok=True)
    for x in bpy.data.objects:
        x.select_set(x is o)
    bpy.context.view_layer.objects.active = o
    path = os.path.join(FOUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_yup=True, export_image_format="NONE")
    print("EXPORTED", name, os.path.getsize(path) // 1024, "KB")
    return o
