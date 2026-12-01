# Shadow Blade — Roblox

An isekai sword-fighting game for Roblox.

You wake up reborn in a dungeon world as a nameless swordsman with a rusted
blade. Every monster you kill drops a better one. By the end you are fighting
like a shadow monarch.

## The game

- **Portrait-friendly mobile play** — one-handed controls: left-thumb
  joystick, big ATTACK button, DODGE beside it.
- **Wave combat** — 5-hit sword combo: three slashes, 4th hit launches
  enemies into the air, 5th hit slams them down. Big floating damage
  numbers, starting at 5 and scaling into the thousands, then millions.
- **12 elemental blades to collect** — Lightning katana, Fire greatsword,
  Shadow daggers, Soul scythe, Wind spear, Earth axe, Holy longsword,
  Ice rapier, Thunder hammer, Storm twin blades, Void chain blade,
  Poison halberd. Each with its own look, feel, and special move.
  Rarities: Common → Rare → Epic → Legendary → Mythic.
- **Boss every 10 waves** — drops named, visible gear with flat buffs.
- **Spin wheel** — pull for blades with coins earned from fighting.
  Never real money.
- **Waves last 60–90 seconds**, auto-save after every wave and drop.

Full spec: [docs/DESIGN.md](docs/DESIGN.md). Roadmap: [ROADMAP.md](ROADMAP.md).

## How this project earns

Through **code**: Roblox game passes and developer products.

- Cosmetics (blade skins, trails, auras)
- 2x coins
- Exclusive blades

Everything is earnable by playing. **No pay-to-win, no paywall, no energy
timer.** The shop sells cosmetics only.

## THE $1 RULE

- Every money mechanic in this project risks at most $1-scale stakes.
  Losing the whole pot is acceptable by design — it only costs $1.
- Every mechanic must be able to pay out more than its buy-in ($1 in
  must be able to return more than $1).
- No mechanic may require risking more than $1 to play.

## Rules (hard)

- **No live trading, no wagers, no real-money trading — ever.**
- **No premium-currency purchases by the builders.**
- No fishing or farming side modes. The whole game is the sword.
- Nothing publishes to Roblox without the owner's word.

## Layout

- `src/Blades.luau` — all 12 blades as data (no Studio dependency).
- `src/Combat.luau` — 5-hit combo state machine, damage scaling, crits.
- `src/PlayerController.luau` — mobile joystick + ATTACK + DODGE, floating damage numbers (LocalScript).
- `src/WaveSpawner.luau` — waves 1–9, enemy scaling, wave loop (server module).
- `src/DataStore.luau` — profiles, session locks, wave-clear auto-save (server module).
- `src/SystemWindow.luau` — wave-clear cards + wave banners (client module).
- `src/ServerBootstrap.luau` — server wiring: profiles, attacks, remotes (Script).
- `tools/build_arena.luau` — Lune build script for the arena + embedded systems.
- `tools/verify_arena.luau` — 47-check arena verifier (0 failures).
- `build/shadow_blade_v0.2.rbxl` — built place file (gitignored; rebuild with the script).
- `build/BUILD-NOTES.md` — v0.2 build notes, tuning, known limitations.
- `docs/DESIGN.md` — the full game spec.
- `ROADMAP.md` — version plan.
