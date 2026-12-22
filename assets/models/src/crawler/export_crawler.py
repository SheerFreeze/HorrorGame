"""Writes the crawler with its bones and its actions to ../../creatures/crawler.glb for Godot.
Run after build_crawler.py, add_maw.py, animate_crawler.py and kill_crawler.py:
    blender --background crawler.blend --python export_crawler.py
In Godot it faces +Z (Blender's -Y) and stands on the floor at its origin."""
import bpy, os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "creatures", "crawler.glb"))
os.makedirs(os.path.dirname(OUT), exist_ok=True)

scene = bpy.context.scene
rig = bpy.data.objects["CrawlerRig"]
for o in bpy.data.objects:
    o.select_set(o.name in ("CrawlerRig", "CrawlerBody", "CrawlerTongue", "CrawlerMaw"))
bpy.context.view_layer.objects.active = rig
# The rest pose is the figure as it was modelled; the actions hold everything else.
rig.animation_data.action = None
for bone in rig.pose.bones:
    bone.location = (0, 0, 0); bone.rotation_quaternion = (1, 0, 0, 0); bone.scale = (1, 1, 1)
scene.frame_set(1)
bpy.ops.export_scene.gltf(
    filepath=OUT, use_selection=True, export_yup=True, export_apply=False,
    export_image_format="JPEG", export_jpeg_quality=88, export_tangents=False,
    export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
    export_frame_range=False, export_optimize_animation_size=True, export_skins=True,
    export_def_bones=False, export_morph=False)
print("EXPORTED", OUT, os.path.getsize(OUT) // 1024, "KB", [a.name for a in bpy.data.actions])
