# Shadow Blade v0.2 — Build Notes

Built 2026-11-30. **Local build only — NOT published, nothing flipped
public.** The in-Studio playtest waits for another lane.

## Files

- `build/shadow_blade_v0.2.rbxl` — built from
  `~/workspace/user/files/dungeon_dispo.rbxl` (donor, read-only) by
  `tools/build_arena.luau`. The .rbxl is gitignored per repo rule
  (never commit a built place file); rebuild with the script.
- `tools/build_arena.luau` — build script (syntax-checks all 7 src
  files with `luau.load`, enforces the CFrame-only rule, strips the
  donor, builds the arena + enemy template, embeds all systems).
- `tools/verify_arena.luau` — verifier, **47 checks, 0 failures**
  (dump: `build/verify_arena_dump.txt`).
- `src/` — single source of truth for every embedded script.

## What was built

Arena: `Workspace/ShadowBladeArena`, **41 parts**, all placed via
CFrame only, all anchored. Stone plate x -60..60, z -80..80, top
y = 1; 4 walls 12 high enclosing the bounds; 4 corner pillars;
8 torches (post + neon flame + PointLight Range 24); 4 wall
banners; "SHADOW BLADE" sign; centre medallion + spawn path;
one Neutral spawn at (0, 1.5, 65) facing north; 4 enemy pads at
z -70. Lighting: ClockTime 17, warm torch ambient, Atmosphere haze.

Systems embedded in the place file:
- `ReplicatedStorage/ShadowBlade`: Blades, Combat, SystemWindow
  (ModuleScripts) + Remotes (AttackPressed, DamageNumber,
  WaveStarted, WaveCleared).
- `ServerScriptService/ShadowBlade`: DataStore, WaveSpawner
  (ModuleScripts) + ShadowBladeServer (Script bootstrap).
- `StarterPlayerScripts`: PlayerController (LocalScript).
- `ServerStorage`: EnemyTemplate (anchored shadow-blob Ball with
  PointLight + health-bar BillboardGui).

## Tuning (opening wall was the #1 web-demo complaint)

- Wave 1: 4 Goblins at 20 HP (80 total). Level-1 Rusted Blade does
  5/hit, ~30 per 5-hit combo at 1 atk/s — wave 1 falls in ~20s.
- Waves add 1 enemy and +9 HP each. Wave 9: 12 Orcs at 117 HP
  (1,404 total); the player is ~level 4–5 by then (~24 dmg/hit),
  so wave 9 clears in ~60s. Target wave length 60–90s.
- After wave 9 the waves loop with a cycle counter (+50% HP per
  cycle). Boss at wave 10 is v0.3 — not built.
- Rewards: coins 40 + wave×20 per clear, XP 8 + wave×2 per kill.
  Auto-save fires on wave clear ONLY (no leave-save in v0.2).
- Enemies are table-driven anchored parts moved by the server
  loop (no Humanoid physics) — deterministic, no rig needed.

## Verification

- Verifier: **47 checks, 0 failures** — zero parts at origin, all
  parts inside bounds, 1,200 floor sample points with no gaps,
  walls span the bounds, spawn present/Neutral/at (0, 1.5, 65),
  torches/pillars/banners/pads/sign, lighting, all systems
  embedded, no `.Position = Vector3` in any embedded source.
- Lune module tests: **33 assertions, all pass** — damage starts
  at exactly 5 (L1 Rusted Blade), 5-hit combo kinds in order with
  special on hit 5, wave 1–9 scaling, XP curve (1,104 XP from
  waves 1–8 kills → level 5), DataStore reconcile + session-lock
  staleness.
- Grep: zero `.Position = Vector3` assignments in src/ or tools/
  (remaining `.Position =` lines are all GuiObject UDim2).

## Known limitations / follow-ups (not defects in this build)

- No Studio playtest yet. Verified by reading the file back, not
  by playing it. The Studio pass must confirm: blob-enemy
  locomotion reads correctly, the joystick/ATTACK/DODGE layout on
  a phone, and the wave pacing in real play.
- No keyframed sword animations yet — ATTACK plays a small forward
  hop on hits 4–5 for launcher/slam feel. Real swing animations
  are a v0.3-or-later pass.
- No fail state: a wave ends when every enemy is dead, however
  long that takes (a 3× max-target watchdog forces the clear).
- No save on leave: progress since the last wave clear is lost if
  a player leaves mid-wave (v0.2 rule as specified).
- Damage numbers are server-broadcast; the client does not
  predict its own hit numbers yet.
