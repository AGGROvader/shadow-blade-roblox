"""verify_fbx.py — re-import swing-hit1.fbx and check bones + keyframes.

Run: ~/workspace/tools/blenderw --background --python verify_fbx.py
"""
import bpy
from math import degrees

FBX = "/home/hatch/workspace/roblox-pilot/experiences/shadow-blade-roblox/animations/blender/swing-hit1.fbx"
EXPECTED = ["RootPart", "LowerTorso", "UpperTorso", "Head",
            "LeftUpperArm", "LeftLowerArm", "LeftHand",
            "RightUpperArm", "RightLowerArm", "RightHand",
            "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
            "RightUpperLeg", "RightLowerLeg", "RightFoot"]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX)

arm = None
for obj in bpy.context.scene.objects:
    if obj.type == 'ARMATURE':
        arm = obj
print("ARMATURE:", arm.name if arm else None)
bones = [b.name for b in arm.data.bones] if arm else []
print("BONE COUNT:", len(bones))
print("BONES:", bones)
print("NAMES EXACT MATCH:", sorted(bones) == sorted(EXPECTED))
print("MISSING:", [b for b in EXPECTED if b not in bones])
print("EXTRA:", [b for b in bones if b not in EXPECTED])

# hierarchy check (parent names)
for b in arm.data.bones:
    print("  parent %-14s -> %s" % (b.name, b.parent.name if b.parent else "(root)"))

# height of rig in Blender units after import
import mathutils
mins = [1e9, 1e9, 1e9]
maxs = [-1e9, -1e9, -1e9]
for b in arm.data.bones:
    for v in (b.head_local, b.tail_local):
        for i in range(3):
            mins[i] = min(mins[i], v[i])
            maxs[i] = max(maxs[i], v[i])
print("RIG BOUNDS Z: %.2f .. %.2f (height %.2f)" % (mins[2], maxs[2], maxs[2] - mins[2]))

# meshes
for obj in bpy.context.scene.objects:
    if obj.type == 'MESH':
        print("MESH: %-12s parent=%s bone=%s" % (
            obj.name, obj.parent.name if obj.parent else None,
            getattr(obj, 'parent_bone', '')))

# action / keyframes
action = arm.animation_data.action if arm.animation_data else None
print("ACTION:", action.name if action else None)
if action:
    print("FCURVES:", len(action.fcurves))
    rot_curves = [fc for fc in action.fcurves if 'rotation' in fc.data_path]
    print("ROTATION FCURVES:", len(rot_curves))
    frames = sorted({round(kp.co.x) for fc in action.fcurves for kp in fc.keyframe_points})
    print("KEYFRAME FRAMES:", frames)
    counts = {}
    for fc in action.fcurves:
        counts[len(fc.keyframe_points)] = counts.get(len(fc.keyframe_points), 0) + 1
    print("KEYS-PER-CURVE HISTOGRAM:", counts)

# pose sanity: torso yaw + right-arm direction at the 5 master frames.
# NOTE: the FBX round-trips 1-based (Blender frames 0..12 -> FBX frames 1..13),
# so master poses are at imported frames 1, 4, 7, 10, 13 = 0.00/0.10/0.20/0.30/0.40s.
scene = bpy.context.scene
for f in (1, 4, 7, 10, 13):
    scene.frame_set(f)
    bpy.context.view_layer.update()
    ut = arm.pose.bones['UpperTorso'].matrix.to_euler()
    rua = arm.pose.bones['RightUpperArm'].matrix.to_euler()
    rhand = arm.pose.bones['RightHand'].matrix.translation
    print("frame %2d: UpperTorso euler Z=%6.1f  RightUpperArm euler=(%6.1f,%6.1f,%6.1f)  RightHand=(%5.2f,%5.2f,%5.2f)" % (
        f, degrees(ut.z), degrees(rua.x), degrees(rua.y), degrees(rua.z),
        rhand.x, rhand.y, rhand.z))
print("DONE")
