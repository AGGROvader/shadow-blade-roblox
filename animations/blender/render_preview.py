"""render_preview.py — render swing-hit1 preview frames (Workbench).

Opens swing-hit1.blend and renders frames 0..12 as PNGs into preview/.
Run: ~/workspace/tools/blenderw --background --python render_preview.py
"""
import os

import bpy

REPO = "/home/hatch/workspace/roblox-pilot/experiences/shadow-blade-roblox"
OUT = os.path.join(REPO, "animations/blender")
BLEND_PATH = os.path.join(OUT, "swing-hit1.blend")
PREVIEW = os.path.join(OUT, "preview")

bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
scene = bpy.context.scene
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.light = 'STUDIO'
scene.display.shading.color_type = 'MATERIAL'
scene.display.shading.background_type = 'WORLD'
scene.render.resolution_x = 720
scene.render.resolution_y = 720
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'

for f in range(0, 13):
    scene.frame_set(f)
    scene.render.filepath = os.path.join(PREVIEW, "frame_%02d.png" % f)
    bpy.ops.render.render(write_still=True)
    print("RENDERED frame %d" % f)
print("DONE")
