"""Gives the player's body its bones (run after build_player.py).

Run: blender --background player.blend --python rig_player.py
Saves player.blend again. Bone names follow the Crawler's: hips, spine, chest, neck, head, shoulder.L, upper_arm.L,
forearm.L, hand.L, index_1.L to index_3.L (1 is nearest the palm), middle_, ring_, pinky_, thumb_, thigh.L, shin.L,
foot.L, toe.L, and the same with .R. Every finger bone bends around its own X axis: a turn that way curls it.
The finger joints come from build_player.py, which traced each finger; the body's joints are measured here.
"""
import bpy, bmesh, json, math
import numpy as np
from mathutils import Vector

body = bpy.data.objects["PlayerBody"]
old_rig = bpy.data.objects.get("PlayerRig")
if old_rig is not None:                      # from an earlier run
    bpy.data.objects.remove(old_rig)
body.parent = None
body.vertex_groups.clear()
for m in list(body.modifiers):
    body.modifiers.remove(m)
joints = {k: (Vector(v) if isinstance(v[0], float) else [Vector(q) for q in v]) for k, v in json.loads(body["joints"]).items()}
co = np.array([v.co[:] for v in body.data.vertices])


def middle_of(z, x_from, x_to, y_from=-1.0, y_to=1.0, band=0.015):
    """The middle of the part of the body in this slice."""
    part = co[(np.abs(co[:, 2] - z) < band) & (co[:, 0] > x_from) & (co[:, 0] < x_to) & (co[:, 1] > y_from) & (co[:, 1] < y_to)]
    return Vector(((part[:, 0].min() + part[:, 0].max()) / 2, (part[:, 1].min() + part[:, 1].max()) / 2, z))


# ---------------------------------------------------------------- where the joints are
spine_y = middle_of(1.10, -0.1, 0.1).y + 0.02
J = {"hips": Vector((0, spine_y, 0.95)), "spine": Vector((0, spine_y, 1.06)), "chest": Vector((0, spine_y, 1.22)),
     "neck": Vector((0, spine_y + 0.01, 1.47)), "head": Vector((0, spine_y, 1.56)), "head_top": Vector((0, spine_y, 1.79))}
for side, sx in (("L", 1), ("R", -1)):
    def side_slice(z, x_from, x_to, **kw):
        m = middle_of(z, min(sx * x_from, sx * x_to), max(sx * x_from, sx * x_to), **kw)
        return m
    upper = side_slice(1.30, 0.185, 0.40)
    elbow = side_slice(1.165, 0.19, 0.40)
    J["shoulder." + side] = Vector((sx * 0.035, spine_y, 1.445))
    J["upper_arm." + side] = Vector((sx * 0.178, upper.y, 1.445))
    J["elbow." + side] = elbow
    J["wrist." + side] = joints["wrist." + side]
    knee = side_slice(0.51, 0.01, 0.30)
    ankle = side_slice(0.10, 0.01, 0.30)
    J["thigh." + side] = Vector((knee.x * 0.95, spine_y, 0.92))
    J["knee." + side] = knee + Vector((0, -0.01, 0))
    J["ankle." + side] = Vector((ankle.x, spine_y + 0.02, 0.095))
    J["ball." + side] = Vector((ankle.x, spine_y - 0.14, 0.03))
    J["toe_end." + side] = Vector((ankle.x, spine_y - 0.23, 0.03))
print("JOINTS", {k: tuple(round(c, 3) for c in v) for k, v in J.items()})

# ---------------------------------------------------------------- the bones
arm_data = bpy.data.armatures.new("PlayerRig")
rig = bpy.data.objects.new("PlayerRig", arm_data)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, head, tail, parent=None, connect=False, up=None):
    b = arm_data.edit_bones.new(name)
    b.head, b.tail = head, tail
    if parent:
        b.parent = arm_data.edit_bones[parent]; b.use_connect = connect
    if up is not None:
        b.align_roll(up)
    return b


back = Vector((0, 1, 0))
bone("hips", J["hips"], J["spine"], up=back)
bone("spine", J["spine"], J["chest"], "hips", True, back)
bone("chest", J["chest"], J["neck"], "spine", True, back)
bone("neck", J["neck"], J["head"], "chest", True, back)
bone("head", J["head"], J["head_top"], "neck", True, back)
for side, sx in (("L", 1), ("R", -1)):
    s = "." + side
    bone("shoulder" + s, J["shoulder" + s], J["upper_arm" + s], "chest", False, back)
    bone("upper_arm" + s, J["upper_arm" + s], J["elbow" + s], "shoulder" + s, True, back)
    bone("forearm" + s, J["elbow" + s], J["wrist" + s], "upper_arm" + s, True, back)
    fingers = {f: joints[f + s] for f in ("index", "middle", "ring", "pinky", "thumb")}
    knuckles = sum((fingers[f][0] for f in ("index", "middle", "ring", "pinky")), Vector()) / 4
    # The back of the hand: square to the fingers and to the row of knuckles, facing away from the body.
    out = (fingers["index"][0] - fingers["pinky"][0]).cross(fingers["middle"][3] - fingers["middle"][0]).normalized()
    if out.x * sx < 0:
        out = -out
    bone("hand" + s, J["wrist" + s], J["wrist" + s].lerp(knuckles, 0.75), "forearm" + s, True, out)
    for f, line in fingers.items():
        parent = "hand" + s
        for n in range(3):
            along = (line[n + 1] - line[n]).normalized()
            # A finger bends toward the palm, so its hinge lies across the hand; the thumb's hinge is the back of the hand.
            up = -out * sx if f != "thumb" else along.cross(out)      # a positive turn about X closes toward the palm (which faces the thigh)       # set so the same turn curls both hands
            bone("%s_%d%s" % (f, n + 1, s), line[n], line[n + 1], parent, n > 0, up)
            parent = "%s_%d%s" % (f, n + 1, s)
    bone("thigh" + s, J["thigh" + s], J["knee" + s], "hips", False, back)
    bone("shin" + s, J["knee" + s], J["ankle" + s], "thigh" + s, True, back)
    bone("foot" + s, J["ankle" + s], J["ball" + s], "shin" + s, True, Vector((0, 0, 1)))
    bone("toe" + s, J["ball" + s], J["toe_end" + s], "foot" + s, True, Vector((0, 0, 1)))
bpy.ops.object.mode_set(mode="OBJECT")

# ---------------------------------------------------------------- skin: each bone moves the skin near it
# Blender cannot work the weights out for the whole man at once, so body, hands and watch are done apart and joined again.
def only(*objs):
    for o in bpy.data.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = objs[-1]


only(body)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
parts = {}
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    parts[o.data.materials[o.data.polygons[0].material_index].name] = o
main = parts["player_body"]
for name in ("player_body", "player_hand"):
    part = parts[name]
    bm = bmesh.new(); bm.from_mesh(part.data)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    lone = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=lone, context="VERTS")
    bm.to_mesh(part.data); bm.free()
    # Meshy's meshes have holes and loose shells, which the weighting cannot solve. A sealed copy can be solved,
    # and its weights are then copied onto the real skin at the nearest spot.
    proxy = part.copy(); proxy.data = part.data.copy(); bpy.context.scene.collection.objects.link(proxy)
    proxy.data.remesh_voxel_size = 0.009 if name == "player_body" else 0.0022
    only(proxy); bpy.ops.object.voxel_remesh()
    only(proxy, rig); bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    print("PROXY", name, len(proxy.data.vertices), "verts,", sum(1 for v in proxy.data.vertices if v.groups), "weighted")
    for g in proxy.vertex_groups:
        part.vertex_groups.new(name=g.name)
    only(part)
    mod = part.modifiers.new("weights", "DATA_TRANSFER")
    mod.object = proxy; mod.use_vert_data = True; mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"; mod.layers_vgroup_select_src = "ALL"; mod.layers_vgroup_select_dst = "NAME"
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(proxy)
    part.modifiers.new("Armature", "ARMATURE").object = rig
    # Softer joints: each point's weights are evened out with its neighbours'.
    only(part)
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=3 if name == "player_hand" else 2)
    bpy.ops.object.mode_set(mode="OBJECT")
    got = sum(1 for v in part.data.vertices if any(g.weight > 0 for g in v.groups))
    print("SKIN", name, got, "of", len(part.data.vertices), "follow a bone")
# Arms hang against the body, so the weights leak across: below the elbow, a forearm follows only arm bones,
# and hips, legs and the belt pouch follow no arm bone at all.
bm = bmesh.new(); bm.from_mesh(main.data); bm.verts.ensure_lookup_table()
ELBOW_Z = 1.09
forearms = {}
for side, sx in (("L", 1), ("R", -1)):
    band = [v for v in bm.verts if 0.98 < v.co.z < 1.07 and v.co.x * sx > 0.19]
    seed = max(band, key=lambda v: v.co.x * sx)
    arm = {seed.index}; queue = [seed]
    while queue:
        v = queue.pop()
        for e in v.link_edges:
            w = e.other_vert(v)
            if w.index not in arm and w.co.z < ELBOW_Z:
                arm.add(w.index); queue.append(w)
    forearms[side] = arm
bm.free()
gnames = {g.index: g.name for g in main.vertex_groups}
ARM_BONES = ("shoulder", "upper_arm", "forearm", "hand", "index", "middle", "ring", "pinky", "thumb")
def is_arm(name, side=None):
    return name.split(".")[0].split("_")[0] in ("shoulder", "upper", "forearm", "hand", "index", "middle", "ring", "pinky", "thumb") \
        and (side is None or name.endswith("." + side))
def below_elbow(name):
    return name.split(".")[0].split("_")[0] in ("forearm", "hand", "index", "middle", "ring", "pinky", "thumb")
fixed = 0
for v in main.data.vertices:
    side = next((sd for sd in ("L", "R") if v.index in forearms[sd]), None)
    if v.co.z >= ELBOW_Z:
        # higher up, the chest and waistcoat (anything inside the arms) follow nothing below an elbow
        if abs(v.co.x) > 0.185:
            continue
        keep = [(g.group, g.weight) for g in v.groups if not below_elbow(gnames[g.group])]
    else:
        keep = [(g.group, g.weight) for g in v.groups if (is_arm(gnames[g.group], side) if side else not is_arm(gnames[g.group]))]
    if len(keep) == len(v.groups):
        continue
    fixed += 1
    total = sum(w for _, w in keep)
    for g in list(v.groups):
        main.vertex_groups[g.group].remove([v.index])
    if total < 1e-6:
        fallback = ("forearm." + side) if side else ("thigh." + ("L" if v.co.x > 0 else "R") if v.co.z < 0.9 else "hips")
        main.vertex_groups[fallback].add([v.index], 1.0, "REPLACE")
    else:
        for gi, w in keep:
            main.vertex_groups[gi].add([v.index], w / total, "REPLACE")
# A point that follows no bone would stay behind as a spike: it takes the weights of the nearest point that has some.
bm = bmesh.new(); bm.from_mesh(main.data); bm.verts.ensure_lookup_table()
lost = [v.index for v in main.data.vertices if sum(g.weight for g in v.groups) < 1e-4]
have = [v for v in main.data.vertices if sum(g.weight for g in v.groups) >= 1e-4]
have_co = np.array([v.co[:] for v in have])
for vi in lost:
    near = have[int(np.argmin(((have_co - np.array(main.data.vertices[vi].co[:])) ** 2).sum(1)))]
    for g in near.groups:
        main.vertex_groups[g.group].add([vi], g.weight, "REPLACE")
bm.free()
print("POINTS WITHOUT A BONE, given their neighbour's:", len(lost))
print("ARM LEAKS FIXED on", fixed, "points; forearm points", {k: len(a) for k, a in forearms.items()})
for name in ("player_strap", "player_watch_steel", "player_watch_dial"):      # the watch is stiff, on the left forearm
    part = parts[name]
    for side in ("L", "R"):          # the watch on the left forearm, the strap on the right
        mine = [v.index for v in part.data.vertices if (v.co.x > 0) == (side == "L")]
        if mine:
            part.vertex_groups.new(name="forearm." + side).add(mine, 1.0, "REPLACE")
# A hand follows nothing above its own wrist.
hands = parts["player_hand"]
names = {g.index: g.name for g in hands.vertex_groups}
for v in hands.data.vertices:
    side = "L" if v.co.x > 0 else "R"
    keep = [(g.group, g.weight) for g in v.groups
            if names[g.group].endswith("." + side) and names[g.group].split(".")[0].split("_")[0] in ("hand", "forearm", "index", "middle", "ring", "pinky", "thumb")]
    total = sum(w for _, w in keep)
    for g in list(v.groups):
        hands.vertex_groups[g.group].remove([v.index])
    if total < 1e-6:
        hands.vertex_groups["hand." + side].add([v.index], 1.0, "REPLACE")
    else:
        for gi, w in keep:
            hands.vertex_groups[gi].add([v.index], w / total, "REPLACE")
# The wrist: skin above the joint follows the forearm, skin below it the hand, changing over a short stretch.
for side in ("L", "R"):
    fore = arm_data.bones["forearm." + side]
    along = (fore.tail_local - fore.head_local).normalized()
    g_fore, g_hand = hands.vertex_groups["forearm." + side], hands.vertex_groups["hand." + side]
    for v in hands.data.vertices:
        if (v.co.x > 0) != (side == "L"):
            continue
        w_f = next((e.weight for e in v.groups if e.group == g_fore.index), 0.0)
        w_h = next((e.weight for e in v.groups if e.group == g_hand.index), 0.0)
        if w_f + w_h < 1e-6:
            continue
        t = max(0.0, min(1.0, (v.co - fore.tail_local).dot(along) / 0.03 + 0.5)); t = t * t * (3 - 2 * t)
        g_fore.add([v.index], (w_f + w_h) * (1 - t), "REPLACE"); g_hand.add([v.index], (w_f + w_h) * t, "REPLACE")

# The palm belongs to the hand bone: a finger bone moves only the skin past its own knuckle.
moved = 0
for v in hands.data.vertices:
    side = "L" if v.co.x > 0 else "R"
    for f in ("index", "middle", "ring", "pinky"):
        first = arm_data.bones["%s_1.%s" % (f, side)]
        along = (first.tail_local - first.head_local).normalized()
        k = max(0.0, min(1.0, (v.co - first.head_local).dot(along) / 0.012 + 0.5))      # 0 behind the knuckle, 1 past it
        if k >= 1.0:
            continue
        for n in (1, 2, 3):
            g = hands.vertex_groups["%s_%d.%s" % (f, n, side)]
            w = next((e.weight for e in v.groups if e.group == g.index), 0.0)
            if w > 0:
                g.add([v.index], w * k, "REPLACE")
                hands.vertex_groups["hand." + side].add([v.index], w * (1 - k), "ADD"); moved += 1
print("PALM POINTS GIVEN BACK TO THE HAND", moved)
only(*[o for o in parts.values() if o is not main], main)
bpy.ops.object.join()
only(main)
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
body = main; body.name = "PlayerBody"
for m in [m for m in body.modifiers if m.type == "ARMATURE"][1:]:
    body.modifiers.remove(m)
if not any(m.type == "ARMATURE" for m in body.modifiers):
    body.modifiers.new("Armature", "ARMATURE").object = rig
body.parent = rig
print("BONES", len(arm_data.bones))
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_mainfile()
print("SAVED")
