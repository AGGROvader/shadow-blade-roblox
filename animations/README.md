# Shadow Blade — Animations

Combo hit 1 (horizontal slash) built **two independent ways on purpose**.
The point is troubleshooting, not just options: the two builds are controls
for each other. If one plays in-game and the other doesn't, the fault is
isolated to the path that failed. If both fail the same way, the fault is in
the rig, the game wiring, or the shared spec — not in either export path.

## The shared spec (the contract both builds must match)

Combo hit 1 of 5 (see `docs/DESIGN.md`: Slash, Slash, Slash, Launcher,
Slam + special). Duration **0.4 s, keyed at 30 fps = 12 frames**.

| Frame | Time | Pose | Easing |
|---|---|---|---|
| 0 | 0.00 s | Idle stance, sword at right side, blade down-forward | — |
| 3 | 0.10 s | Windup — torso twists right, sword back to right shoulder, slight crouch | Ease-out |
| 6 | 0.20 s | Strike midpoint — torso twisting left, sword sweeping across at chest height, arm extended | Fast / linear |
| 9 | 0.30 s | Follow-through — sword at left side, torso fully rotated left, arm extended | Ease-out |
| 12 | 0.40 s | Recover to idle stance | Ease-in-out |

Character: Roblox R15 rig, sword in the RIGHT hand (the Rusted Blade
starter — blade colour 130,120,105 from `src/Blades.luau`).

## Path A — Blender (`animations/blender/`)

| File | What it is |
|---|---|
| `swing-hit1.blend` | R15 rig + baked action `SwingHit1` |
| `swing-hit1.fbx` | Roblox export (FBX Unit Scale, no leaf bones, no NLA strips, no all-actions, Simplify 0.0, armature + sword only) |
| `preview/swing-hit1-preview.mp4` | 1.73 s loop (4× the 0.4 s swing), viewable without Studio |
| `preview/frame_00.png` … `frame_12.png` | All 13 frames, Workbench |
| `build_swing_hit1.py`, `render_preview.py`, `verify_fbx.py` | Reproducible build / render / verify scripts |

**Verified by re-importing the FBX, not from the plan:** all 16 R15 bone
names exact, hierarchy correct; 169 F-curves, every one with exactly 13
keys; master poses survived round-trip exactly (idle yaw 0°, windup −37°,
strike +25°, follow-through +45°, recover = idle byte-identical); the 3→6
segment is numerically linear, other segments carry the specified easing
shapes baked into dense per-frame keys. Preview frames viewed: reads as a
horizontal slash.

**Caveats:** FBX frames are 1-based (1–13), not 0–12 — times are exact, so
Studio import timing is unaffected. Easing is baked as dense keys; Roblox
interpolates between them, so the curve shape survives, but per-keyframe
EasingStyle metadata is not part of the FBX. Scale assumption: scene unit
scale 0.28 (1 Blender unit = 1 stud = 28 cm). Sword is a plain rusty steel
blade, not a detailed replica.

**James's steps to see it play:** open `swing-hit1.fbx` in Studio's
Animation Editor (Import → From File, Rig Type R15), publish it, copy the
Asset ID. Or just watch `preview/swing-hit1-preview.mp4` — no Studio
needed.

## Path B — Moon Animator (`animations/moon-animator/`)

| File | What it is |
|---|---|
| `shadow_blade_anim_test.rbxl` | Test place (built, gitignored per repo rule — rebuild, don't commit) |
| `build_anim_test.luau` | Lune build script for the test place |
| `verify_anim_test.luau`, `verify_anim_test_dump.txt` | Verifier — 78 checks, 0 failures |
| `swing-hit1-spec.md` | Keyframe spec + plugin install steps + export + wiring |

**Verified by reading the place back:** `Workspace/AnimRig` is a complete
R15 dummy (16 body parts, Humanoid RigType R15 + Animator, BodyColors,
face decal, all parts anchored, faces +Z), 15 body Motor6Ds with canonical
R15 C0/C1 plus a 16th, **RightGrip**, attaching the Rusted Blade to the
right hand. Every joint satisfies `Part1 = Part0 * C0 * C1⁻¹`, both feet
exactly on y = 0, zero parts at origin, blade tip 0.07 studs above the
floor. Rebuild any time with Lune:
`lune run animations/moon-animator/build_anim_test.luau` (+ verify script).

**Caveats:** rig proportions are self-consistent but not claimed to be
Roblox's exact default avatar numbers (HipHeight 2.5 so feet touch the
floor; Studio's Rig Builder is the reference). The live game has no sword
visible in the player's hand yet (no equip visual in v0.2), so wiring this
animation plays the arm swing only — the blade visual in-game is separate
follow-up work.

**James's steps to see it play:** install Moon Animator 2 in Studio
(Creator Store asset **4725618216**, publisher @xsixx — **paid, ~$19.99,
a spend James must approve**), open `shadow_blade_anim_test.rbxl`, build
the swing per `swing-hit1-spec.md`, export File → Export →
KeyframeSequence, Save to Roblox, copy the Asset ID. Full steps are in the
spec.

## How to tell which path a failure belongs to

| Symptom | Diagnosis |
|---|---|
| Blender FBX plays, Moon Animator version doesn't | Fault is in the Moon Animator build (keyframes, easing, or export) — the spec, poses, and game wiring are proven good by the Blender control |
| Moon Animator version plays, Blender FBX doesn't | Fault is in the Blender export (bake, bone names, FBX settings, or scale) — the spec, poses, and game wiring are proven good by the Moon Animator control |
| Both play, but look different | Compare poses frame by frame against the shared spec table above; the difference is in one path's keyframe values, not in the game |
| Neither plays | Fault is outside both paths: the rig, the animation asset publishing (must be published from the account that owns the experience, @AGGROvader819), or the game wiring |
| Plays in Studio, silent in-game | Animation ownership — the asset must be published from @AGGROvader819, the account that owns the experience, or it silently won't play |

## Wiring into the game (not done yet)

No animation loading exists in the game yet. Named homes (from
`animations/moon-animator/swing-hit1-spec.md`): load in
`onCharacterAdded` in `src/PlayerController.luau` (it already grabs the
Humanoid per spawn), play in `doAttack` right after `Combat.attack()`
returns, next to the existing hits-4/5 hop — e.g.
`if result.hitNumber == 1 then slash1Track:Play(0.05) end`, priority
`Action`. The Asset ID is a paste-in after publishing.
