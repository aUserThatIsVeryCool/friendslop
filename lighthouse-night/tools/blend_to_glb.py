# Converts the crab .blend from OpenGameArt to assets/models/crab/crab.glb (keeps the mesh, rig and animations).
# usage: python3 blend_to_glb.py -- <crab.blend> <crab.glb>   (needs the "bpy" Blender Python module)
import bpy, sys
args = sys.argv[sys.argv.index("--")+1:]
src, dst = args[0], args[1]
bpy.ops.wm.open_mainfile(filepath=src)
for a in list(bpy.data.actions):
    if a.name in ("idle pose", "t pose"):
        bpy.data.actions.remove(a)
for o in list(bpy.data.objects):
    if o.name not in ('crab', 'rig crab'):
        bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_animations=True,
    export_animation_mode='ACTIONS', export_apply=False, export_yup=True)
print("EXPORTED", dst)
