"""Puts the fleshy maw (a Meshy piece: a bowl of rings and teeth, open toward the front) inside the Crawler's head,
where it shows once the face has opened. Run after build_crawler.py; needs meshy/maw/maw.glb.

Run: blender --background crawler.blend --python add_maw.py"""
import bpy, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 0.085                               # the piece is 1.66 wide as it comes
MIDDLE = Vector((0.0, 0.039, 1.740))       # its rim ends up just behind the hinges of the face
rig = bpy.data.objects["CrawlerRig"]
old = bpy.data.objects.get("CrawlerMaw")
if old:
    bpy.data.objects.remove(old)
have = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "meshy", "maw", "maw.glb"))
new = [o for o in bpy.data.objects if o not in have]
maw = next(o for o in new if o.type == "MESH")
world = maw.matrix_world.copy()
maw.parent = None
# narrower than it is tall, so its rim stays inside the cheeks while the face is shut
maw.data.transform(Matrix.Translation(MIDDLE) @ Matrix.Diagonal((SIZE * 0.74, SIZE, SIZE * 0.9, 1.0)) @ world)
maw.matrix_world = Matrix()
for o in new:
    if o is not maw:
        bpy.data.objects.remove(o)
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
print("MAW", len(maw.data.polygons), "tris, from", [round(v, 3) for v in lo], "to", [round(v, 3) for v in hi])
bpy.ops.wm.save_mainfile()
print("SAVED")
