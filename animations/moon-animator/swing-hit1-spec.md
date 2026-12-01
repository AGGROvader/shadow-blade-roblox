# Shadow Blade — Combo Hit 1 (horizontal slash) — Moon Animator spec

**What this is:** the build sheet for combo hit 1 of 5 in Moon Animator 2,
for the R15 rig in `shadow_blade_anim_test.rbxl` (same folder). A second
build of the SAME swing is being made in Blender as a troubleshooting
control — the shared spec below is the contract both builds must match.

**Files in this folder**

| File | What it is |
|---|---|
| `shadow_blade_anim_test.rbxl` | Test place (built, gitignored — rebuild, don't commit) |
| `build_anim_test.luau` | Lune build script for the test place |
| `verify_anim_test.luau` | Verifier — 78 checks, all passing |
| `verify_anim_test_dump.txt` | Verifier output |
| `swing-hit1-spec.md` | This file |

Rebuild the place any time with (from `~`):

```
./workspace/tools/lune/lune run workspace/roblox-pilot/experiences/shadow-blade-roblox/animations/moon-animator/build_anim_test.luau
./workspace/tools/lune/lune run workspace/roblox-pilot/experiences/shadow-blade-roblox/animations/moon-animator/verify_anim_test.luau
```

## The test place (verified by reading it back, not from the plan)

- **Workspace/AnimRig** — a complete R15 dummy rig: 16 body parts
  (HumanoidRootPart + 15), Humanoid (RigType R15, HipHeight 2.5) with an
  Animator, BodyColors, a face decal. All parts anchored so it never
  topples while posing. It faces +Z (toward the default camera); a gold
  strip on the floor in front of it marks the facing side.
- **15 body Motor6Ds** (Root, Waist, Neck, Left/Right Shoulder, Elbow,
  Wrist, Hip, Knee, Ankle) with canonical R15 C0/C1 — the verifier checks
  every joint satisfies `Part1 = Part0 * C0 * C1^-1`, and both feet rest
  exactly on y = 0. Zero parts at origin.
- **RustedBlade** (Handle + Guard + Blade + Pommel, blade colour
  130,120,105 from `src/Blades.luau`) in the RIGHT hand, welded to the
  Handle and attached to RightHand by a Motor6D named **RightGrip** — so
  the sword follows the hand in Moon Animator and shows up there as an
  animatable joint. Idle grip already holds the blade angled ~15°
  down-forward, tip 0.07 studs above the floor.
- Baseplate (top y = 0), a Neutral SpawnLocation, bright daylight
  (ClockTime 14, Brightness 3) so the rig is easy to see.
- **Proportions note:** the rig is self-consistent (joints and part
  positions agree exactly), but the numbers are NOT claimed to be
  Roblox's exact default avatar numbers — HipHeight is 2.5 here so the
  feet touch the floor. If the swing ever looks off against a live
  player character, Studio's Avatar-tab Rig Builder is the reference.
  The Blender control build uses this same spec.

## Shared swing spec (the contract)

- **Duration 0.4 seconds, keyed at 30 fps = 12 frames.**
- Frame 0 (0.00s): idle stance, sword at right side, blade down-forward.
- Frame 3 (0.10s): windup — torso twists right, sword pulled back to
  right shoulder, slight crouch. Ease-out into this pose.
- Frame 6 (0.20s): strike midpoint — torso twisting left, sword sweeping
  across at chest height, arm extended. Fast / linear through this.
- Frame 9 (0.30s): follow-through — sword at left side, torso fully
  rotated left, arm extended. Ease-out.
- Frame 12 (0.40s): recover to idle stance. Ease-in-out.
- Character: R15 rig, sword in the RIGHT hand.

## How to read the poses below

- Joint names are the Motor6D names Moon Animator lists (Root, Waist,
  Neck, Right Shoulder, …). Select the joint, press **R** to rotate,
  **G** to move.
- Directions are **character-relative**: "yaw right" = twist toward the
  character's own right; "pitch forward" = swing toward the direction
  the character faces. Degrees are targets to eyeball — the pose
  description is the authority, not the number. Check the pose from the
  front and the side before moving on.
- **Easing is set on the keyframe you are arriving at:** select that
  frame's keyframes, press **7**, pick the style. That easing shapes the
  segment leading INTO the keyframe.
- The sword needs no keyframes of its own — it follows the hand through
  RightGrip. Only touch RightGrip if the blade angle looks wrong
  mid-swing.
- Timeline: set it to **30 fps** in the timeline settings so frame 12 =
  0.40s. (If it is sitting at 60 fps, the same beats land on frames
  0 / 6 / 12 / 18 / 24 — but the published animation is time-based, so
  it still plays as 0.4s either way.)

## Frame 0 — Idle (0.00s)

Baseline. Every joint at its default (zero rotation), root at idle
height. This is exactly how the rig ships in the test place — so the
first step is just to keyframe the default pose at frame 0: select all
joints, make sure nothing is rotated, set the keyframe. No easing
(the start frame has nothing leading into it).

- Root (HumanoidRootPart): no rotation, no offset.
- Waist, Neck, shoulders, elbows, wrists, hips, knees, ankles: zero.
- Sword: hangs at the right side, blade angled down-forward — already
  the case from the grip as built. Don't move it.

## Frame 3 — Windup (0.10s) — ease-OUT into this pose

The coil. The body twists right and crouches; the sword hand comes up
and back to the right shoulder.

- **Root:** yaw 10° toward the character's right; move DOWN 0.2 studs
  (press G on the root part and pull it down — this is the crouch, the
  whole rig follows).
- **Waist (UpperTorso):** yaw 30° right; pitch back 5° (slight lean back).
- **Neck (Head):** yaw 15° right (eyes track the sword hand).
- **Right Shoulder:** pitch BACK 35° (arm swings behind the torso
  plane) and roll OUT 20° (arm away from the body), so the hand rises
  toward the right shoulder.
- **Right Elbow:** bend 70° (forearm up — sword cocked back over the
  shoulder).
- **Right Wrist:** bend 10° (keeps the blade from pointing at the head).
- **Left Shoulder:** pitch back 15°, roll out 15° (counter-swing).
- **Left Elbow:** bend 20°.
- **Hips:** pitch 10° (crouch); **Knees:** bend 15° each.
- Easing: select frame 3's keyframes, press 7, **Quad Out** (or Sine
  Out) — the coil decelerates into the pose.

## Frame 6 — Strike midpoint (0.20s) — LINEAR / fast

The fast part: 0.10s to swing the torso ~55° (from 30° right to 25°
left) and whip the arm across the chest at chest height.

- **Root:** yaw 5° LEFT; move back UP to idle height (undo the 0.2 dip).
- **Waist:** yaw 25° LEFT; pitch forward 10° (lean into the swing).
- **Neck:** yaw 20° left (head follows the blade).
- **Right Shoulder:** pitch FORWARD 85° (arm up to horizontal) and yaw
  ACROSS the body 40° to the left — the arm crosses in front of the
  chest, sword horizontal at chest height, blade pointing left.
- **Right Elbow:** bend 10° (nearly straight — the arm is extended).
- **Right Wrist:** 0° (flat, blade level).
- **Left Shoulder:** roll out 30° to the left, pitch back 10°
  (counterbalance arm flung out).
- **Left Elbow:** bend 15°.
- **Hips:** pitch 5° each; **Knees:** 5° each (legs nearly straight,
  weight shifting forward).
- Easing: select frame 6's keyframes, press 7, **Linear** — no
  slow-down, this is the whip.

## Frame 9 — Follow-through (0.30s) — ease-OUT

The swing finishes on the left side. Torso fully rotated left, arm
fully extended, sword at the left side.

- **Root:** yaw 10° left; move DOWN 0.1 studs (small settle).
- **Waist:** yaw 45° left; pitch forward 5°.
- **Neck:** yaw 30° left.
- **Right Shoulder:** pitch forward 70°, yaw across 55° left; arm fully
  extended out to the character's left side, sword pointing left and
  slightly down.
- **Right Elbow:** bend 5° (straight).
- **Left Shoulder:** pitch BACK 40° (arm swung behind for
  counterbalance), roll out 20°.
- **Left Elbow:** bend 10°.
- **Left Hip:** pitch 15° (front leg takes the weight); **Left Knee:**
  bend 15°. **Right Hip:** pitch 10°; **Right Knee:** bend 10°.
- Easing: select frame 9's keyframes, press 7, **Quad Out** (or Sine
  Out) — the swing decelerates into the finish.

## Frame 12 — Recover to idle (0.40s) — ease-IN-OUT

Identical to frame 0. Don't re-pose by hand: in Moon Animator, select
all of frame 0's keyframes, copy, and paste them at frame 12. Every
joint returns to zero, root back to idle height.

- Easing: select frame 12's keyframes, press 7, **Quad InOut** (or Sine
  InOut) — smooth settle back to idle.
- Play it back. The whole thing is 0.4s: coil (0.1s), whip (0.1s),
  finish (0.1s), recover (0.1s). If the whip reads too slow, the fix is
  timing, not more rotation — the frame 6 keyframe is the one to move,
  not the poses.

## Install Moon Animator 2 (James's hand, Studio on his laptop)

Moon Animator 2 is a **paid plugin — about $19.99** on the Roblox
Creator Store (it runs sales; check the listing for the current price).
That spend is yours to approve. Buy/install ONLY from the official
listing — free `.rbxm` copies floating around are unofficial and a
known way to get malicious scripts into Studio.

1. Open this page in a browser (official listing, publisher **@xsixx**,
   asset ID **4725618216**):
   `https://create.roblox.com/store/asset/4725618216/Moon-Animator-2`
2. Check the page shows creator **xsixx**, type **Plugin**, and the
   price you expect. Buy it / click Install.
3. Open Roblox Studio (restart it if the store page tells you to).
4. Open the test place: `animations/moon-animator/shadow_blade_anim_test.rbxl`.
5. Go to the **Plugins** tab at the top of Studio. Moon Animator 2
   should be there — click its icon. (If it isn't visible, right-click
   the toolbar → Add tools → search MOON — it should list as a plugin.)
6. A small Moon Animator window opens. Click **New Animation**, name it
   `ShadowBlade_Swing_Hit1`, and the timeline opens at the bottom.

## Build the swing in Moon Animator

1. Click the **+** button on the left of the Moon Animator window,
   then click the **AnimRig** model in the 3D view. A menu asks what to
   include — check **CFrame** and click OK. The timeline fills with the
   rig's joints (Root, Waist, Neck, shoulders, elbows, … and RightGrip).
2. Make sure the timeline is at **30 fps** (see the note above) and the
   playhead is at frame 0.
3. Work frame by frame from the poses above: move the playhead to the
   frame, select a joint, **R** to rotate / **G** to move, pose it. A
   diamond appears on the timeline — that's the keyframe. Pose every
   joint listed for that frame before moving on.
4. Set the easing per frame as listed (select the frame's keyframes,
   press **7**).
5. Frame 12 is a copy-paste of frame 0, not a fresh pose.
6. Scrub the timeline and press play in Moon Animator. Watch from the
   front AND the side: the sword should stay in the hand the whole way
   (it follows RightGrip), the feet should stay planted, and the blade
   should read as one horizontal sweep at chest height through frame 6.
   If the sword drifts from the hand, the RightGrip joint needs a
   keyframe, not the sword parts.

## Export the finished animation (KeyframeSequence → game)

1. In Moon Animator, **File → Export** (or Item → Export All). This
   saves the animation as a **KeyframeSequence** — on current versions
   it lands under **ServerStorage → RBX_ANIMSAVES**; on older versions
   it lands in an **AnimSaves** folder inside the rig. Either way,
   find the KeyframeSequence named `ShadowBlade_Swing_Hit1`.
2. Right-click that KeyframeSequence → **Save to Roblox**. In the asset
   window give it a title (e.g. `Shadow Blade — Swing Hit 1`) and click
   Submit to publish it. Copy the **Asset ID** from the confirmation.
   (If you close the confirmation, the ID is in Creator Dashboard →
   Development Items → Animations → the animation → Copy Asset ID.)
   Backup route if Save to Roblox misbehaves: drag the KeyframeSequence
   into Studio's built-in Animation Editor (Avatar tab → Animation
   Editor), open it there, click the **⋯** menu → **Publish to Roblox**.
3. **Owner rule — this matters:** Roblox animations only play in a game
   if they were published by the same account (or group) that owns the
   experience. Shadow Blade is James's game, so publish the animation
   from the same account that owns the experience
   (@AGGROvader819) — an animation published from any other account
   will silently not play in-game.
4. Save the test place (File → Save) so the Moon Animator project and
   the exported KeyframeSequence are kept with it.

## Wiring it into the game (`src/PlayerController.luau`)

No animation loading exists in the game yet — `doAttack()` in
`src/PlayerController.luau` currently only fires the combo through
`Combat.attack()` and does a small forward hop on hits 4–5. The swing
plugs into that same function, next to the hop:

- **Load (new code, in `onCharacterAdded`)** — that function already
  grabs the Humanoid and sets WalkSpeed when the character spawns, so
  it is the home for loading the track. It must run per character
  (respawns reload it):

```lua
local slash1Track = nil

local function onCharacterAdded(newCharacter)
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid")
	-- ... existing WalkSpeed / HealthChanged setup ...
	local slash1Anim = Instance.new("Animation")
	slash1Anim.AnimationId = "rbxassetid://<PASTE THE PUBLISHED ASSET ID HERE>"
	slash1Track = humanoid:WaitForChild("Animator"):LoadAnimation(slash1Anim)
	slash1Track.Priority = Enum.AnimationPriority.Action
end
```

- **Play (in `doAttack`, right after `Combat.attack` returns `result`):**

```lua
if result.hitNumber == 1 and slash1Track then
	slash1Track:Play(0.05)
end
```

  Hits 2–5 get their own tracks the same way as those animations are
  built. `Enum.AnimationPriority.Action` makes the swing override the
  default idle/walk animation while it plays.
- The `AnimationId` is unknown until the publish step above — it gets
  pasted in then. Nothing in `src/Combat.luau` changes: Combat is pure
  combo/damage math and doesn't know about animations.
- **Separate follow-up, not part of this animation:** v0.2 has no sword
  visible in the player's hand in the live game (no equip visual yet),
  so wiring this in plays the arm swing; the blade showing in the
  player's hand in-game needs the equip-visual work. Don't expect to
  see the sword in the live game from this animation alone.

## What Lune could NOT do (blockers / limits)

- **None for the place-side setup.** Lune 0.11.1 built and round-tripped
  the full R15 rig (Humanoid, Animator, all 16 Motor6Ds, Welds, Decal,
  SpawnLocation) — verified 78/78. No Studio step was needed to make
  the rig.
- What Lune cannot do, and this spec does not try to: install the
  Moon Animator plugin (Studio plugin, James's laptop only), author
  the keyframes, or publish the animation asset (needs James's
  signed-in Studio session and his account).
- One Lune read-back quirk, for the record: `Decal.Texture` cannot be
  read back through Lune (it errors "missing default value"), so the
  verifier checks the decal exists and its Face, not its texture. The
  decal itself writes and serializes fine.
