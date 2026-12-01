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

## v0.2 — Arena + combat playable in Studio

- Arena world (Lune-built, CFrame only, verifier like the other builds).
- Player controller: joystick + ATTACK + DODGE on mobile, keyboard on desktop.
- 5-hit combo wired to animations; floating damage numbers; crit flash.
- Wave spawner (waves 1–9) with HP scaling; wave timer 60–90s.
- Auto-save after every wave (DataStore).

## v0.3 — Blades + drops + bosses

- Blade drop system (rarity rolls, first-kill guaranteed Rare+ drop).
- Inventory bottom sheet: BLADES / GEAR tabs, Equip Visual toggle.
- Spin wheel (earned coins only).
- Boss every 10 waves with named visible gear drops.
- System-window cards after each wave.

## v0.4 — Passes + publish

- Game passes: cosmetics, 2x coins, exclusive blades.
- Hidden testing menu (tap version 5x).
- Style shift: medieval → dark anime hunter glow as waves climb.
- Publish (owner's word only) and playtest.
