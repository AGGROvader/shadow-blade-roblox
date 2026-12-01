"""
build_swing_hit1.py — Shadow Blade combo hit 1 (horizontal slash), Blender path.

Builds a Roblox R15 rig (exact bone names/hierarchy), blocky R15 body meshes,
a Rusted Blade sword in the RIGHT hand, keys the shared 0.4s / 12-frame swing
spec, bakes with Visual Keying, exports a Roblox-ready FBX, and saves the .blend.

Shared swing spec (must match the Moon Animator control build):
  frame  0 (0.00s): idle stance, sword at right side, blade angled down-forward
  frame  3 (0.10s): windup — torso twists right, sword back to right shoulder,
                     slight crouch. Ease-out into this pose.
  frame  6 (0.20s): strike midpoint — torso twisting left, sword sweeping across
                     at chest height, arm extended. Fast/linear through this.
  frame  9 (0.30s): follow-through — sword at left side, torso fully rotated
                     left, arm extended. Ease-out.
  frame 12 (0.40s): recover to idle stance. Ease-in-out.

Scale: 1 Blender unit = 1 stud. Scene unit scale 0.28 so the FBX (cm-based)
comes into Studio at true R15 scale (1 stud = 28 cm). Character faces +Y in
Blender, which exports as -Z forward — Roblox's front.

Run: ~/workspace/tools/blenderw --background --python build_swing_hit1.py
Outputs: swing-hit1.blend, swing-hit1.fbx (in this folder)
"""

import os
from math import radians

import bpy
from mathutils import Matrix, Vector

REPO = "/home/hatch/workspace/roblox-pilot/experiences/shadow-blade-roblox"
OUT = os.path.join(REPO, "animations/blender")
BLEND_PATH = os.path.join(OUT, "swing-hit1.blend")
FBX_PATH = os.path.join(OUT, "swing-hit1.fbx")

# ---------------------------------------------------------------- scene setup
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 0.28  # 1 Blender unit = 1 stud = 28 cm
scene.render.fps = 30
scene.frame_start = 0
scene.frame_end = 12

# ---------------------------------------------------------------- materials
def make_mat(name, rgb, rough=0.8):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Base Color'].default_value = (*rgb, 1.0)
    bsdf.inputs['Roughness'].default_value = rough
    mat.diffuse_color = (*rgb, 1.0)
    return mat

MAT_YELLOW = make_mat("NoobYellow", (0.96, 0.80, 0.19))
MAT_BLUE = make_mat("TorsoBlue", (0.05, 0.27, 0.85))
MAT_GREEN = make_mat("LegsGreen", (0.05, 0.55, 0.15))
MAT_BLACK = make_mat("EyesBlack", (0.05, 0.05, 0.05))
# Rusted Blade (Blades.luau RUSTED_BLADE Color {130,120,105})
MAT_RUST = make_mat("RustedSteel", (130 / 255, 120 / 255, 105 / 255), rough=0.95)
MAT_HANDLE = make_mat("HandleWrap", (0.25, 0.15, 0.08), rough=1.0)
MAT_GROUND = make_mat("Ground", (0.12, 0.12, 0.14), rough=1.0)

# ---------------------------------------------------------------- R15 armature
# Bone layout (studs, Blender Z-up, character faces +Y):
#   ground 0, ankle 0.5, knee 1.5, hip 2.5, waist 3.5, shoulders 4.25,
#   head top 5.7. RootPart pivot at hip (2.5).
BONES = [
    # name,            head,               tail,              parent,          connect
    ("RootPart",       (0, 0, 2.5),        (0, 0, 3.0),       None,            False),
    ("LowerTorso",     (0, 0, 3.0),        (0, 0, 3.5),       "RootPart",      True),
    ("UpperTorso",     (0, 0, 3.5),        (0, 0, 4.5),       "LowerTorso",    True),
    ("Head",           (0, 0, 4.5),        (0, 0, 5.7),       "UpperTorso",    True),
    ("LeftUpperArm",   (-1.5, 0, 4.25),    (-1.5, 0, 3.25),   "UpperTorso",    False),
    ("LeftLowerArm",   (-1.5, 0, 3.25),    (-1.5, 0, 2.25),   "LeftUpperArm",  True),
    ("LeftHand",       (-1.5, 0, 2.25),    (-1.5, 0, 1.25),   "LeftLowerArm",  True),
    ("RightUpperArm",  (1.5, 0, 4.25),     (1.5, 0, 3.25),    "UpperTorso",    False),
    ("RightLowerArm",  (1.5, 0, 3.25),     (1.5, 0, 2.25),    "RightUpperArm", True),
    ("RightHand",      (1.5, 0, 2.25),     (1.5, 0, 1.25),    "RightLowerArm", True),
    ("LeftUpperLeg",   (-0.5, 0, 2.5),     (-0.5, 0, 1.5),    "LowerTorso",    False),
    ("LeftLowerLeg",   (-0.5, 0, 1.5),     (-0.5, 0, 0.5),    "LeftUpperLeg",  True),
    ("LeftFoot",       (-0.5, 0, 0.5),     (-0.5, 0.9, 0.25), "LeftLowerLeg",  True),
    ("RightUpperLeg",  (0.5, 0, 2.5),      (0.5, 0, 1.5),     "LowerTorso",    False),
    ("RightLowerLeg",  (0.5, 0, 1.5),      (0.5, 0, 0.5),     "RightUpperLeg", True),
    ("RightFoot",      (0.5, 0, 0.5),      (0.5, 0.9, 0.25),  "RightLowerLeg", True),
]
TOPO = [b[0] for b in BONES]  # already parent-first order

arm_data = bpy.data.armatures.new("R15")
arm = bpy.data.objects.new("R15", arm_data)
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
arm.show_in_front = True
bpy.ops.object.mode_set(mode='EDIT')
for name, head, tail, parent, connect in BONES:
    eb = arm_data.edit_bones.new(name)
    eb.head = head
    eb.tail = tail
    if parent:
        eb.parent = arm_data.edit_bones[parent]
        eb.use_connect = connect
bpy.ops.object.mode_set(mode='OBJECT')

# ---------------------------------------------------------------- body meshes
def add_box(name, loc, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    return obj

TO_PARENT = []  # (object, bone name) — parented later via the parent_set operator

def parent_to_bone(obj, bone_name):
    TO_PARENT.append((obj, bone_name))

# (mesh name, center, size, material, bone)
PARTS = [
    ("Head",       (0, 0, 5.1),     (1.2, 1.2, 1.2), MAT_YELLOW, "Head"),
    ("UpperTorso", (0, 0, 4.0),     (2.0, 1.0, 1.0), MAT_BLUE,   "UpperTorso"),
    ("LowerTorso", (0, 0, 3.0),     (2.0, 1.0, 1.0), MAT_BLUE,   "LowerTorso"),
    ("LeftUpperArm",  (-1.5, 0, 3.75), (1, 1, 1), MAT_YELLOW, "LeftUpperArm"),
    ("LeftLowerArm",  (-1.5, 0, 2.75), (1, 1, 1), MAT_YELLOW, "LeftLowerArm"),
    ("LeftHand",      (-1.5, 0, 1.75), (1, 1, 1), MAT_YELLOW, "LeftHand"),
    ("RightUpperArm", (1.5, 0, 3.75),  (1, 1, 1), MAT_YELLOW, "RightUpperArm"),
    ("RightLowerArm", (1.5, 0, 2.75),  (1, 1, 1), MAT_YELLOW, "RightLowerArm"),
    ("RightHand",     (1.5, 0, 1.75),  (1, 1, 1), MAT_YELLOW, "RightHand"),
    ("LeftUpperLeg",  (-0.5, 0, 2.0),  (1, 1, 1), MAT_GREEN,  "LeftUpperLeg"),
    ("LeftLowerLeg",  (-0.5, 0, 1.0),  (1, 1, 1), MAT_GREEN,  "LeftLowerLeg"),
    ("LeftFoot",      (-0.5, 0.5, 0.25), (1, 2, 0.5), MAT_GREEN, "LeftFoot"),
    ("RightUpperLeg", (0.5, 0, 2.0),   (1, 1, 1), MAT_GREEN,  "RightUpperLeg"),
    ("RightLowerLeg", (0.5, 0, 1.0),   (1, 1, 1), MAT_GREEN,  "RightLowerLeg"),
    ("RightFoot",     (0.5, 0.5, 0.25), (1, 2, 0.5), MAT_GREEN, "RightFoot"),
    ("EyeL", (-0.25, 0.6, 5.25), (0.15, 0.06, 0.2), MAT_BLACK, "Head"),
    ("EyeR", (0.25, 0.6, 5.25),  (0.15, 0.06, 0.2), MAT_BLACK, "Head"),
]
bpy.context.view_layer.update()
for name, loc, size, mat, bone in PARTS:
    obj = add_box(name, loc, size, mat)
    bpy.context.view_layer.update()
    parent_to_bone(obj, bone)

# ---------------------------------------------------------------- Rusted Blade
# Built in local space: blade along +Y, origin at the grip center.
# Total length ~2.3 studs (starter blade, short enough to clear the floor).
def sword_part(name, loc, size, mat):
    return add_box(name, loc, size, mat)

sword_parts = [
    sword_part("BladeHandle", (0, -0.05, 0), (0.14, 0.5, 0.14), MAT_HANDLE),
    sword_part("BladePommel", (0, -0.32, 0), (0.18, 0.10, 0.18), MAT_RUST),
    sword_part("BladeGuard",  (0, 0.22, 0),  (0.55, 0.10, 0.20), MAT_RUST),
    sword_part("BladeSteel",  (0, 0.97, 0),  (0.20, 1.45, 0.06), MAT_RUST),
]
bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.14, radius2=0.0, depth=0.3,
                                location=(0, 1.82, 0),
                                rotation=(radians(90), 0, radians(45)))
tip = bpy.context.active_object
tip.name = "BladeTip"
tip.data.materials.append(MAT_RUST)
sword_parts.append(tip)

bpy.ops.object.select_all(action='DESELECT')
for p in sword_parts:
    p.select_set(True)
bpy.context.view_layer.objects.active = sword_parts[0]
bpy.ops.object.join()
sword = bpy.context.active_object
sword.name = "RustedBlade"
# Grip in the right hand; blade angled 25 deg forward of vertical (down-forward).
sword.location = (1.5, 0, 1.9)
sword.rotation_euler = (radians(-65), 0, 0)
bpy.context.view_layer.update()
parent_to_bone(sword, "RightHand")

# ---------------------------------------------------------------- ground + camera
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
ground = bpy.context.active_object
ground.name = "Ground"
ground.data.materials.append(MAT_GROUND)

bpy.ops.object.camera_add(location=(3.8, 9.5, 4.0))
cam = bpy.context.active_object
cam.name = "PreviewCam"
direction = Vector((0, 0, 2.7)) - cam.location
cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
scene.camera = cam

world = bpy.data.worlds.new("World")
scene.world = world
world.color = (0.04, 0.05, 0.08)
scene.display.shading.light = 'STUDIO'
scene.display.shading.color_type = 'MATERIAL'
scene.display.shading.background_type = 'WORLD'
scene.render.engine = 'BLENDER_WORKBENCH'
scene.render.resolution_x = 720
scene.render.resolution_y = 720
scene.render.resolution_percentage = 100

# ---------------------------------------------------------------- bone parenting
# Use Blender's own parent_set operator (keep_transform) — hand-setting
# matrix_parent_inverse proved unreliable in this file (meshes displaced).
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='POSE')
for obj, bone_name in TO_PARENT:
    for o in list(bpy.context.selected_objects):
        o.select_set(False)
    bpy.ops.pose.select_all(action='DESELECT')
    obj.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    arm.data.bones.active = arm.data.bones[bone_name]
    bpy.ops.object.parent_set(type='BONE', keep_transform=True)
bpy.ops.object.mode_set(mode='OBJECT')
bpy.context.view_layer.update()

# Self-check: every mesh must still sit at its intended world position.
INTENDED = {name: Vector(loc) for name, loc, _s, _m, _b in PARTS}
INTENDED["RustedBlade"] = Vector((1.5, 0, 1.9))
bad = 0
for obj, _bone in TO_PARENT:
    want = INTENDED[obj.name]
    got = obj.matrix_world.translation
    if (got - want).length > 0.01:
        print("PARENT CHECK FAIL: %s want %s got %s" % (obj.name, tuple(want), tuple(got)))
        bad += 1
if bad:
    raise RuntimeError("bone parenting displaced %d meshes — aborting" % bad)
print("PARENT CHECK OK: %d meshes at intended positions" % len(TO_PARENT))

# ---------------------------------------------------------------- posing
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='POSE')
for pb in arm.pose.bones:
    pb.rotation_mode = 'QUATERNION'

def Rx(d):
    return Matrix.Rotation(radians(d), 4, 'X')

def Ry(d):
    return Matrix.Rotation(radians(d), 4, 'Y')

def Rz(d):
    return Matrix.Rotation(radians(d), 4, 'Z')

def P(rx=0, ry=0, rz=0):
    """World-space delta rotation: raise (X), then side (Y), then yaw (Z)."""
    return Rz(rz) @ Ry(ry) @ Rx(rx)

def reset_pose():
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()

def apply_pose(frame, pose):
    """pose: {bone: (R_delta_4x4 or None, loc Vector or None)}.
    R_delta is a WORLD-space rotation applied on top of the parent's pose."""
    reset_pose()
    for name in TOPO:
        if name not in pose:
            continue
        R, loc = pose[name]
        pb = arm.pose.bones[name]
        if R is not None:
            cur = pb.matrix.to_3x3()          # world orientation, delta = identity
            target = R.to_3x3() @ cur
            R_local = cur.inverted() @ target  # world delta -> bone-local delta
            pb.rotation_quaternion = R_local.to_quaternion()
            bpy.context.view_layer.update()
        if loc is not None:
            pb.location = loc
    bpy.context.view_layer.update()
    for name in TOPO:
        pb = arm.pose.bones[name]
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        if name == "RootPart":
            pb.keyframe_insert(data_path="location", frame=frame)

IDLE = {
    "RightUpperArm": (P(rx=6), None),
    "LeftUpperArm": (P(rx=4), None),
}
WINDUP = {
    "RootPart": (None, Vector((0, -0.05, -0.12))),
    "LowerTorso": (P(rz=-12), None),
    "UpperTorso": (P(rz=-25), None),
    "Head": (P(rx=4, rz=-8), None),
    "RightUpperArm": (P(rx=-35, ry=-20), None),
    "RightLowerArm": (P(rx=130, ry=-10), None),
    "RightHand": (P(rx=10), None),
    "LeftUpperArm": (P(rx=-15, ry=15), None),
    "LeftLowerArm": (P(rx=25), None),
    "LeftUpperLeg": (P(rx=12), None),
    "LeftLowerLeg": (P(rx=-18), None),
    "LeftFoot": (P(rx=6), None),
    "RightUpperLeg": (P(rx=6), None),
    "RightLowerLeg": (P(rx=-12), None),
    "RightFoot": (P(rx=6), None),
}
STRIKE = {
    "RootPart": (None, Vector((0, 0.12, -0.05))),
    "LowerTorso": (P(rz=10), None),
    "UpperTorso": (P(rz=15), None),
    "Head": (P(rz=10), None),
    "RightUpperArm": (P(rx=80, rz=15), None),
    "RightLowerArm": (P(rx=8), None),
    "RightHand": (P(rx=-5), None),
    "LeftUpperArm": (P(rx=-20, ry=30), None),
    "LeftLowerArm": (P(rx=20), None),
    "LeftUpperLeg": (P(rx=20), None),
    "LeftLowerLeg": (P(rx=-12), None),
    "LeftFoot": (P(rx=-8), None),
    "RightUpperLeg": (P(rx=-12), None),
    "RightLowerLeg": (P(rx=-8), None),
    "RightFoot": (P(rx=-20), None),
}
FOLLOW = {
    "RootPart": (None, Vector((0, 0.15, -0.03))),
    "LowerTorso": (P(rz=20), None),
    "UpperTorso": (P(rz=25), None),
    "Head": (P(rz=5), None),
    "RightUpperArm": (P(rx=65, rz=25), None),
    "RightLowerArm": (P(rx=5), None),
    "RightHand": (P(rx=-5), None),
    "LeftUpperArm": (P(rx=-25, ry=40), None),
    "LeftLowerArm": (P(rx=25), None),
    "LeftUpperLeg": (P(rx=25), None),
    "LeftLowerLeg": (P(rx=-15), None),
    "LeftFoot": (P(rx=-10), None),
    "RightUpperLeg": (P(rx=-15), None),
    "RightLowerLeg": (P(rx=-10), None),
    "RightFoot": (P(rx=-20), None),
}

apply_pose(0, IDLE)
apply_pose(3, WINDUP)
apply_pose(6, STRIKE)
apply_pose(9, FOLLOW)
apply_pose(12, IDLE)

# ---------------------------------------------------------------- easing (per keyframe: governs segment AFTER it)
action = arm.animation_data.action
action.name = "SwingHit1"
for fc in action.fcurves:
    for kp in fc.keyframe_points:
        f = round(kp.co.x)
        if f == 0:
            kp.interpolation = 'QUAD'
            kp.easing = 'EASE_OUT'
        elif f == 3:
            kp.interpolation = 'LINEAR'
            kp.easing = 'AUTO'
        elif f == 6:
            kp.interpolation = 'QUAD'
            kp.easing = 'EASE_OUT'
        elif f == 9:
            kp.interpolation = 'SINE'
            kp.easing = 'EASE_IN_OUT'
        else:  # frame 12, end
            kp.interpolation = 'BEZIER'
            kp.easing = 'AUTO'

print("KEYED: action=%s fcurves=%d" % (action.name, len(action.fcurves)))
for fc in action.fcurves:
    print("  %s keys=%d" % (fc.data_path, len(fc.keyframe_points)))

# ---------------------------------------------------------------- bake (Visual Keying)
bpy.ops.pose.select_all(action='SELECT')
try:
    bpy.ops.nla.bake(frame_start=0, frame_end=12, step=1, only_selected=True,
                     visual_keying=True, clear_constraints=True,
                     use_current_action=True, bake_types={'POSE'})
    print("BAKE OK")
except Exception as e:
    print("BAKE FAILED (continuing, keys are already plain FK): %r" % e)

baked = arm.animation_data.action
if baked is not None:
    baked.name = "SwingHit1"
    print("BAKED ACTION: %s fcurves=%d" % (baked.name, len(baked.fcurves)))
    for fc in baked.fcurves:
        print("  %s keys=%d frames=%s" % (
            fc.data_path, len(fc.keyframe_points),
            sorted(round(kp.co.x) for kp in fc.keyframe_points)))
# drop the pre-bake action if baking made a new one
for act in list(bpy.data.actions):
    if act.name != "SwingHit1":
        bpy.data.actions.remove(act)

bpy.ops.object.mode_set(mode='OBJECT')

# ---------------------------------------------------------------- save .blend
bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
print("SAVED BLEND: %s" % BLEND_PATH)

# ---------------------------------------------------------------- export FBX (Roblox settings)
bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True)
sword.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.fbx(
    filepath=FBX_PATH,
    use_selection=True,
    object_types={'ARMATURE', 'MESH'},
    apply_scale_options='FBX_SCALE_UNITS',
    add_leaf_bones=False,
    bake_anim=True,
    bake_anim_use_all_actions=False,
    bake_anim_use_nla_strips=False,
    bake_anim_simplify_factor=0.0,
    bake_anim_step=1.0,
    axis_forward='-Z',
    axis_up='Y',
)
print("EXPORTED FBX: %s" % FBX_PATH)
print("DONE")
