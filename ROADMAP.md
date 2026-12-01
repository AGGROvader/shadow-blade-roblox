# Shadow Blade — Roadmap

Profit path: Roblox game passes and developer products (cosmetics, 2x coins,
exclusive blades). No pay-to-win, no trading, no wagers.

## THE $1 RULE

Every money mechanic risks at most $1-scale stakes, so losing the whole
pot is acceptable by design. Every mechanic must be able to pay out more
than its buy-in. No mechanic may require risking more than $1 to play.

## v0.1 — Scaffold (this commit)

- Public repo, charter, full design spec.
- `src/Blades.luau`: all 12 elemental blades as data.
- `src/Combat.luau`: 5-hit combo state machine, damage scaling, crits.
- Both modules load cleanly under Lune.

## v0.2 — Arena + combat playable in Studio (DONE 2026-11-30)

- Arena world (Lune-built, CFrame only, 47-check verifier, 0 failures):
  stone plate x -60..60, z -80..80, 4 walls, 8 torches, spawn at
  (0, 1.5, 65). Place file: `build/shadow_blade_v0.2.rbxl`
  (gitignored; rebuild with `tools/build_arena.luau`).
- Player controller (`src/PlayerController.luau`): joystick +
  ATTACK + DODGE on mobile, WASD/Space/Shift on desktop; 5-hit
  combo wired to Combat.luau; floating damage numbers (gold + big
  on crits, screen shake on your own crits); dodge 1.5s cooldown.
- Wave spawner (`src/WaveSpawner.luau`): waves 1–9 only (boss at
  wave 10 is v0.3), Goblin → Skeleton → Orc, gentle scaling tuned
  so wave 1 falls to the Rusted Blade alone in ~20s; system-window
  card after each clear (`src/SystemWindow.luau`); wave counter.
- Auto-save after every wave (`src/DataStore.luau`): pcall-wrapped
  GetAsync/SetAsync with retries, session-lock claim (JobId +
  30-min stale lock), kick on failed load. Save fires on wave
  clear ONLY.
- Not done in v0.2 (known): no Studio playtest yet; no keyframed
  sword animations (hop on hits 4–5 only); no fail state; no
  save on leave.

## v0.3 — Blades + drops + bosses + hidden testing menu

- Blade drop system (rarity rolls, first-kill guaranteed Rare+ drop).
- Inventory bottom sheet: BLADES / GEAR tabs, Equip Visual toggle.
- Spin wheel (earned coins only).
- Boss every 10 waves with named visible gear drops.
- System-window cards after each wave.
- Hidden testing menu (DONE 2026-12-01, tap version label 10x):
  unlock all blades at Legendary, coins +10,000 / +1,000,000 /
  infinite, damage multiplier slider x1–x100, god mode, one-hit
  kills, wave skip 1–9, max level 99, reset cheats. BOSS RUSH is
  wired but returns "wave-10 boss lands in v0.3" until the boss
  itself exists. Place file: `build/shadow_blade_v0.3.rbxl`.

## v0.4 — Passes + publish

- Game passes: cosmetics, 2x coins, exclusive blades.
- Style shift: medieval → dark anime hunter glow as waves climb.
- Publish (owner's word only) and playtest.
