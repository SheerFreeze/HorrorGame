"""Builds the player's body from two Meshy models: the man, and one detailed hand that replaces both of his.

Run: blender --background --factory-startup --python build_player.py
Writes player.blend next to this file. Needs meshy/man/man_body.glb and meshy/hand/hand.glb.

The man's own hands are fused lumps, so each arm is cut at the wrist and the detailed hand (a left hand; mirrored
for the right) is fitted onto the cut. The hand's skin colour is matched to his forearm, and the fingernails Meshy
painted on the palm side are painted out. In Blender he faces -Y, stands on Z 0 and is 1.80 m tall.
"""
import bpy, bmesh, os, math, heapq, json
import numpy as np
from collections import deque
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
MAN = os.path.join(HERE, "meshy", "man", "man_body.glb")
HAND = os.path.join(HERE, "meshy", "hand", "hand.glb")
HEIGHT = 1.80
HAND_TRIS = 18000          # each hand, down from 886,000
# The man, as Meshy made him (1.90 m, middle of the body at Z 0).
ARM_TOP = 0.20             # below this the forearm is its own piece of mesh, not joined to the hip
WRIST_CUT = 0.06           # height where each arm is cut
# The hand, as Meshy made it: fingers toward -X, back of the hand +Y, thumb -Z.
HAND_CUT = 0.30            # its forearm is cut here; the wrist is at about 0.19
HAND_WRIST = Vector((0.19, 0.04, 0.02))
HAND_SCALE = 0.165
NAIL = 0.130               # how far from each fingertip the palm side is repainted
SEAM_BLEND = 0.045         # metres of the hand that bend to meet the arm's cut

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def load(path, name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    obj = [o for o in new if o.type == "MESH"][0]
    world = obj.matrix_world.copy()
    obj.parent = None; obj.matrix_world = Matrix.Identity(4)
    obj.data.transform(world)
    for o in new:
        if o is not obj:
            bpy.data.objects.remove(o)
    obj.name = name; obj.data.name = name
    bm = bmesh.new(); bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(obj.data); bm.free()
    return obj


def images_of(material):
    """The pictures a material uses: colour, normal."""
    found = {}
    bsdf = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    def trace(socket):
        node = socket.links[0].from_node if socket.links else None
        while node is not None and node.type != "TEX_IMAGE":
            ins = [i for i in node.inputs if i.links]
            node = ins[0].links[0].from_node if ins else None
        return node.image if node else None
    found["color"] = trace(bsdf.inputs["Base Color"])
    found["normal"] = trace(bsdf.inputs["Normal"])
    return found


def pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32); img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def put(img, a):
    img.pixels.foreach_set(a.ravel()); img.update(); img.pack()


def texels(uvs, w, h):
    """Every texel inside a triangle given in UV: rows, columns and the three weights of the corners."""
    p = uvs * np.array([w, h]) - 0.5
    lo = np.floor(p.min(0)).astype(int) - 1; hi = np.ceil(p.max(0)).astype(int) + 1
    xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
    d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
    if abs(d) < 1e-12:
        return None
    a = ((p[1, 1] - p[2, 1]) * (xs - p[2, 0]) + (p[2, 0] - p[1, 0]) * (ys - p[2, 1])) / d
    b = ((p[2, 1] - p[0, 1]) * (xs - p[2, 0]) + (p[0, 0] - p[2, 0]) * (ys - p[2, 1])) / d
    c = 1 - a - b
    pad = 1.0 / max(1.0, math.sqrt(abs(d)))            # about one texel over the edge, so no seams are left
    inside = (a > -pad) & (b > -pad) & (c > -pad)
    return ys[inside] % h, xs[inside] % w, np.clip(np.stack([a[inside], b[inside], c[inside]], 1), 0, 1)


# ================================================================ the hand
hand = load(HAND, "PlayerHandL")
tris = sum(len(p.vertices) - 2 for p in hand.data.polygons)
bpy.context.view_layer.objects.active = hand
mod = hand.modifiers.new("less", "DECIMATE"); mod.ratio = HAND_TRIS / tris
bpy.ops.object.modifier_apply(modifier=mod.name)
hand_mat = hand.data.materials[0]; hand_mat.name = "player_hand"
hand_imgs = images_of(hand_mat)
for img in hand_imgs.values():
    if img is not None and img.size[0] > 2048:
        img.scale(2048, 2048)

bm = bmesh.new(); bm.from_mesh(hand.data)
bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
uv = bm.loops.layers.uv.active

# ---- fingertips: the five points farthest from the wrist that are farther than everything around them
far = {v: (v.co - HAND_WRIST).length for v in bm.verts}
def is_peak(v):
    ring = {v}
    for _ in range(3):
        ring |= {e.other_vert(w) for w in list(ring) for e in w.link_edges}
    return all(far[v] >= far[w] for w in ring)
tips = []
tip_verts = []
for v in sorted((v for v in bm.verts if v.co.x < 0.0 and is_peak(v)), key=lambda v: -far[v]):
    if all((v.co - t).length > 0.15 for t in tips):
        tips.append(v.co.copy()); tip_verts.append(v)
    if len(tips) == 5:
        break
print("FINGERTIPS", [tuple(round(c, 3) for c in t) for t in tips])

# ---- each finger's middle line, for the bones: walk over the skin from the tip until the finger meets the palm
bm.verts.index_update()
def over_skin(start):
    dist = {start: 0.0}; heap = [(0.0, start.index)]
    while heap:
        d, i = heapq.heappop(heap); v = bm.verts[i]
        if d > dist[v]:
            continue
        for e in v.link_edges:
            w = e.other_vert(v); nd = d + e.calc_length()
            if nd < dist.get(w, 1e9):
                dist[w] = nd; heapq.heappush(heap, (nd, w.index))
    return dist
walks = [over_skin(v) for v in tip_verts]
owner = {v: min(range(5), key=lambda i: walks[i].get(v, 1e9)) for v in bm.verts}
order = sorted(range(5), key=lambda i: tips[i].z)
thumb = min(range(5), key=lambda i: far[tip_verts[i]])            # the tip nearest the wrist
names = {thumb: "thumb"}
for name, i in zip(("index", "middle", "ring", "pinky"), [i for i in order if i != thumb]):
    names[i] = name
finger_joints = {}
for i in range(5):
    rings = []
    for d in np.arange(0.03, 1.0, 0.03):
        pts = [v.co for v in bm.verts if owner[v] == i and d <= walks[i][v] < d + 0.03]
        if len(pts) < 4:
            break
        c = sum(pts, Vector()) / len(pts)
        rings.append((d + 0.015, c, 2 * max((q - c).length for q in pts)))
    width = float(np.median([r[2] for r in rings if 0.10 <= r[0] <= 0.25]))
    # The finger ends at the web: the first place where its skin touches a neighbouring finger's skin.
    web = min((walks[i][v] for v in bm.verts if owner[v] == i and walks[i][v] > 0.15
               and any(owner[e.other_vert(v)] != i for e in v.link_edges)), default=rings[-1][0])
    length = min(web + (0.0 if i == thumb else 0.07), rings[-1][0])       # the knuckle is a little past the web
    def middle(d):
        ds = [r[0] for r in rings]
        return Vector([float(np.interp(d, ds, [r[1][k] for r in rings])) for k in range(3)])
    if i == thumb:
        base = middle(length)
        root = base.lerp(HAND_WRIST + Vector((-0.05, -0.02, -0.10)), 0.8)
        finger_joints[names[i]] = [root, base, middle(length * 0.45), tips[i]]
    else:
        finger_joints[names[i]] = [middle(length), middle(length * 0.56), middle(length * 0.27), tips[i]]
    print("FINGER", names[i], "length %.3f width %.3f" % (length, width))

# ---- paint out the palm-side nails: skin from the finger pad just below goes over them
color = pixels(hand_imgs["color"]); H, W = color.shape[:2]
normal = pixels(hand_imgs["normal"]) if hand_imgs["normal"] is not None else None
rng = np.random.default_rng(7)
painted = 0
for tip in tips:
    pad_cols = []
    todo = []
    for f in bm.faces:
        if len(f.verts) != 3 or f.normal.y > 0.10:        # everything but the back of the finger, where the real nail is
            continue
        d = (f.calc_center_median() - tip).length
        if d < NAIL * 1.15:
            todo.append(f)
        elif NAIL * 1.5 < d < NAIL * 2.4:
            t = texels(np.array([l[uv].uv[:] for l in f.loops]), W, H)
            if t is not None and len(t[0]):
                pad_cols.append(color[t[0], t[1], :3])
    pad = np.concatenate(pad_cols); pad_mean = pad.mean(0); pad_dev = pad.std(0)
    for f in todo:
        t = texels(np.array([l[uv].uv[:] for l in f.loops]), W, H)
        if t is None or not len(t[0]):
            continue
        rows, cols, wts = t
        dist = wts @ np.array([(l.vert.co - tip).length for l in f.loops])
        k = (1 - smooth(dist, NAIL * 0.8, NAIL * 1.1))[:, None]
        skin = pad_mean + pad_dev * 0.5 * rng.standard_normal((len(rows), 1))
        color[rows, cols, :3] = color[rows, cols, :3] * (1 - k) + skin * k
        if normal is not None:
            nh, nw = normal.shape[:2]
            r2, c2 = (rows * nh // H), (cols * nw // W)
            normal[r2, c2, :3] = normal[r2, c2, :3] * (1 - k) + np.array([0.5, 0.5, 1.0]) * k
        painted += 1
print("NAIL FACES REPAINTED", painted)

# ---- cut the forearm stub off and remember the skin colour at the wrist
wrist_cols = []
near_cut = []            # texels of the hand's wrist, with how far each is from the cut: the arm's skin is faded in there
for f in bm.faces:
    if len(f.verts) == 3 and -0.30 < f.calc_center_median().x < HAND_CUT + 0.03:      # wrist and the body of the hand
        t = texels(np.array([l[uv].uv[:] for l in f.loops]), W, H)
        if t is not None and len(t[0]):
            wrist_cols.append(color[t[0], t[1], :3])
            if f.calc_center_median().x > 0.05:
                near_cut.append((t[0], t[1], t[2] @ np.array([l.vert.co.x for l in f.loops])))
hand_skin = (np.concatenate(wrist_cols) ** 2.2).mean(0)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(HAND_CUT, 0, 0), plane_no=(1, 0, 0),
                       clear_outer=True)
cut_ring = [v for v in bm.verts if abs(v.co.x - HAND_CUT) < 1e-5]
hand_centre = sum((v.co for v in cut_ring), Vector()) / len(cut_ring)
bm.to_mesh(hand.data); bm.free()

# ================================================================ the man
man = load(MAN, "PlayerBody")
man_mat = man.data.materials[0]; man_mat.name = "player_body"
man_color = pixels(images_of(man_mat)["color"]); MH, MW = man_color.shape[:2]
bm = bmesh.new(); bm.from_mesh(man.data); bm.verts.ensure_lookup_table()
muv = bm.loops.layers.uv.active
cuts = {}
arm_cols = []
for side, sx in (("L", 1), ("R", -1)):
    band = [v for v in bm.verts if 0.05 < v.co.z < 0.15 and v.co.x * sx > 0.2]
    seed = max(band, key=lambda v: v.co.x * sx)
    arm = {seed}; queue = deque([seed])
    while queue:
        v = queue.popleft()
        for e in v.link_edges:
            w = e.other_vert(v)
            if w not in arm and w.co.z < ARM_TOP:
                arm.add(w); queue.append(w)
    def centre(z):
        ring = [v.co for v in arm if abs(v.co.z - z) < 0.012]
        return sum(ring, Vector()) / len(ring)
    axis = (centre(WRIST_CUT - 0.03) - centre(WRIST_CUT + 0.07)).normalized()      # down the forearm, toward the hand
    at = centre(WRIST_CUT)
    for f in {f for v in arm for f in v.link_faces}:
        c = f.calc_center_median()
        if len(f.verts) == 3 and 0.0 < (at - c).dot(axis) < 0.10:
            t = texels(np.array([l[muv].uv[:] for l in f.loops]), MW, MH)
            if t is not None and len(t[0]):
                arm_cols.append(man_color[t[0], t[1], :3])
    geom = list(arm) + list({e for v in arm for e in v.link_edges}) + list({f for v in arm for f in v.link_faces})
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=at, plane_no=axis, clear_outer=True)
    ring = [e for e in bm.edges if len(e.link_faces) == 1 and all(abs((v.co - at).dot(axis)) < 1e-4 and (v.co - at).length < 0.08 for v in e.verts)]
    cuts[side] = (at.copy(), axis.copy(), [(e.verts[0].co.copy(), e.verts[1].co.copy()) for e in ring])
    print("ARM", side, "cut at", tuple(round(c, 3) for c in at), "axis", tuple(round(c, 3) for c in axis), "ring edges", len(ring))
bm.to_mesh(man.data); bm.free()

# ---- the hand's skin takes the colour of his forearm
arm_skin = (np.concatenate(arm_cols) ** 2.2).mean(0)
gain = arm_skin / hand_skin
print("SKIN GAIN", gain.round(3), "arm srgb mean", np.concatenate(arm_cols).mean(0).round(3), "median", np.median(np.concatenate(arm_cols), 0).round(3), "hand srgb mean", np.concatenate(wrist_cols).mean(0).round(3), "median", np.median(np.concatenate(wrist_cols), 0).round(3), "texels", len(np.concatenate(arm_cols)), len(np.concatenate(wrist_cols)))
color[:, :, :3] = np.clip((color[:, :, :3] ** 2.2) * gain, 0, 1) ** (1 / 2.2)
# Toward the cut the hand's smooth skin takes on the forearm's own speckled skin, so no line shows where they meet.
arm_texels = np.concatenate(arm_cols)
for rows, cols, x in near_cut:
    k = (0.85 * smooth(x, 0.10, HAND_CUT - 0.02))[:, None]
    picked = arm_texels[rng.integers(0, len(arm_texels), len(rows))]
    color[rows, cols, :3] = color[rows, cols, :3] * (1 - k) + picked * k
put(hand_imgs["color"], color)
if normal is not None:
    put(hand_imgs["normal"], normal)

# ================================================================ fit a hand onto each cut
def fit(obj, side):
    sx = 1 if side == "L" else -1
    at, axis, ring = cuts[side]
    # Fingers go down the arm's line, the back of the hand faces away from the body, the thumb forward.
    out = Vector((sx, 0, 0)); out = (out - axis * out.dot(axis)).normalized()
    fwd = axis.cross(out)                                        # forward, toward -Y
    if fwd.y > 0:
        fwd = -fwd
    # hand space: -X fingers, +Y back, -Z thumb. For the right hand the thumb axis is flipped, which mirrors it.
    turn = Matrix((-axis, out, -fwd * sx)).transposed()
    me = obj.data
    placed = Matrix.Translation(at) @ turn.to_4x4() @ Matrix.Scale(HAND_SCALE, 4) @ Matrix.Translation(-hand_centre)
    me.transform(placed)
    if side == "R":
        me.flip_normals()
    bm = bmesh.new(); bm.from_mesh(me)
    edge = [v for v in bm.verts if any(len(e.link_faces) == 1 for e in v.link_edges)]
    def nearest_on_ring(p):
        best, best_d = None, 1e9
        for a, b in ring:
            ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-12)))
            q = a + ab * t; d = (q - p).length
            if d < best_d:
                best, best_d = q, d
        return best
    moves = {v: nearest_on_ring(v.co) - v.co for v in edge}
    # each corner of the arm's cut gets a hand vertex exactly on it, so no gap can show
    corners = {tuple(round(c, 6) for c in p): p for seg in ring for p in seg}
    taken = set()
    for p in corners.values():
        v = min((v for v in edge if v not in taken), key=lambda v: (v.co + moves[v] - p).length)
        moves[v] = p - v.co; taken.add(v)
    edge_co = np.array([v.co[:] for v in edge]); edge_mv = np.array([moves[v][:] for v in edge])
    for v in bm.verts:
        depth = (v.co - at).dot(axis)
        if v in moves:
            v.co += moves[v]
        elif depth < SEAM_BLEND:
            i = int(np.argmin(((edge_co - np.array(v.co[:])) ** 2).sum(1)))
            v.co += Vector(edge_mv[i]) * (1 - max(0.0, depth) / SEAM_BLEND) ** 2
    bm.normal_update(); bm.to_mesh(me); bm.free()
    return placed


hand_r = hand.copy(); hand_r.data = hand.data.copy(); hand_r.name = "PlayerHandR"; scene.collection.objects.link(hand_r)
placed = {"L": fit(hand, "L"), "R": fit(hand_r, "R")}

# ================================================================ a watch and a strap hide the joins
def plain(name, color, roughness, metallic=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = roughness
    b.inputs["Metallic"].default_value = metallic
    return m


MAT_STRAP = plain("player_strap", (0.045, 0.026, 0.016), 0.72)
MAT_STEEL = plain("player_watch_steel", (0.55, 0.55, 0.53), 0.32, 1.0)
MAT_DIAL = plain("player_watch_dial", (0.012, 0.013, 0.016), 0.25)
wrist_things = []


def around_wrist(side, width, lift, watch):
    """A band that follows the cut of this arm, a little off the skin; with a watch on the back of the wrist."""
    sx = 1 if side == "L" else -1
    at, axis, ring = cuts[side]
    u = Vector((sx, 0, 0)); u = (u - axis * u.dot(axis)).normalized()      # out, the back of the wrist
    v = axis.cross(u)
    pts = list({tuple(round(c, 6) for c in p): p for seg in ring for p in seg}.values())
    ang = np.array([math.atan2((p - at).dot(v), (p - at).dot(u)) for p in pts])
    rad = np.array([math.hypot((p - at).dot(v), (p - at).dot(u)) for p in pts])
    order = np.argsort(ang); ang, rad = ang[order], rad[order]
    n = 48
    theta = np.linspace(-math.pi, math.pi, n, endpoint=False)
    rho = np.interp(theta, ang, rad, period=math.tau)
    for _ in range(3):                                                     # round the corners of the cut off a little
        rho = (np.roll(rho, 1) + 2 * rho + np.roll(rho, -1)) / 4
    bm = bmesh.new()
    rows = []
    for along, extra in ((-width / 2, -0.003), (-width / 2, lift), (-width / 2 + 0.0015, lift + 0.0012),
                         (width / 2 - 0.0015, lift + 0.0012), (width / 2, lift), (width / 2, -0.003)):
        rows.append([bm.verts.new(at + axis * (along - 0.002) + (u * math.cos(t) + v * math.sin(t)) * (r + extra))
                     for t, r in zip(theta, rho)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    for f in bm.faces:
        f.material_index = 0; f.smooth = True
    if watch:
        top = at + u * (float(np.interp(0.0, theta, rho)) + lift + 0.0005)
        turn = Matrix((v, u.cross(v), u)).transposed().to_4x4()             # the case's own Z goes out of the wrist
        made = bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=0.0195, radius2=0.0185, depth=0.009,
                                     matrix=Matrix.Translation(top + u * 0.0045) @ turn)
        case = {f for vv in made["verts"] for f in vv.link_faces}
        for f in case:
            f.material_index = 1
        face = max(case, key=lambda f: (f.calc_center_median() - at).dot(u))
        inner = bmesh.ops.inset_region(bm, faces=[face], thickness=0.0028, depth=-0.0009)
        face.material_index = 2
        for length, wide, turned in ((0.012, 0.0011, 0.9), (0.008, 0.0016, -1.3)):     # the two hands, stopped
            hand_m = (Matrix.Translation(top + u * 0.0086) @ turn @ Matrix.Rotation(turned, 4, "Z")
                      @ Matrix.Translation((0, length / 2, 0)) @ Matrix.Diagonal((wide, length, 0.0005, 1)))
            for vv in bmesh.ops.create_cube(bm, size=1.0, matrix=hand_m)["verts"]:
                for f in vv.link_faces:
                    f.material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("wrist_" + side); bm.to_mesh(me); bm.free()
    me.uv_layers.new(name=man.data.uv_layers[0].name)
    for m in (MAT_STRAP, MAT_STEEL, MAT_DIAL):
        me.materials.append(m)
    obj = bpy.data.objects.new("wrist_" + side, me); scene.collection.objects.link(obj)
    wrist_things.append(obj)


around_wrist("L", 0.021, 0.0045, True)       # a watch on the left wrist
around_wrist("R", 0.016, 0.0045, False)      # a plain leather strap covers the join on the right (decided 2026-12-22)

for o in bpy.data.objects:
    o.select_set(o in (man, hand, hand_r) or o in wrist_things)
bpy.context.view_layer.objects.active = man
bpy.ops.object.join()
bm = bmesh.new(); bm.from_mesh(man.data)
seam = [v for v in bm.verts if any(len(e.link_faces) == 1 for e in v.link_edges) and all(f.material_index < 2 for f in v.link_faces)]
bmesh.ops.remove_doubles(bm, verts=seam, dist=2e-5)
# to the player's height, feet on the floor
low = min(v.co.z for v in bm.verts); high = max(v.co.z for v in bm.verts)
k = HEIGHT / (high - low)
bmesh.ops.transform(bm, verts=bm.verts, matrix=Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -low)))
open_edges = sum(1 for e in bm.edges if len(e.link_faces) == 1)
final = Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -low))
joints = {}
for side in ("L", "R"):
    to_body = final @ placed[side]
    for name, line in finger_joints.items():
        joints["%s.%s" % (name, side)] = [list(to_body @ q) for q in line]
    joints["wrist." + side] = list(to_body @ HAND_WRIST)
    joints["arm_cut." + side] = list(final @ cuts[side][0])
man["joints"] = json.dumps(joints)
bm.to_mesh(man.data); bm.free()
for p in man.data.polygons:
    p.use_smooth = True
print("PLAYER tris", sum(len(p.vertices) - 2 for p in man.data.polygons), "open edges left", open_edges, "materials", [m.name for m in man.data.materials])
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "player.blend"))
print("SAVED")
