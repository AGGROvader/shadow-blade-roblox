# Shadow Blade — Design Spec

Source: the approved game prompt (Nov 30, 2026). The web demo of this game
was built the same night and called one of the best demos played so far.
This document is the Roblox port of that proven design.

## Fantasy

You wake up reborn in a dungeon world as a nameless swordsman with a rusted
blade. Every monster you kill drops a better one. By the end you are fighting
like a Solo Leveling shadow monarch.

## Core loop

Fight → loot → equip → fight harder.

### 1. Fight

Waves of monsters spawn in a stone arena. One big ATTACK button runs a
5-hit sword combo:

1. Slash
2. Slash
3. Slash
4. **Launcher** — launches enemies into the air
5. **Slam** — slams them down, plus the equipped blade's named special move

A DODGE button with a short cooldown.

Every hit shows a big floating damage number. Damage starts at **5 per hit**
and scales into the thousands, then millions, as you upgrade — the numbers
going huge is the whole dopamine hit. Crits flash gold, shake the screen,
and buzz the phone (haptics on mobile).

### 2. Loot

Every monster has a chance to drop a weapon. There are **12 elemental
blades** to collect:

| # | Blade | Element |
|---|-------|---------|
| 1 | Stormfang Katana | Lightning |
| 2 | Embermaw Greatsword | Fire |
| 3 | Nightfang Daggers | Shadow |
| 4 | Soulreaper Scythe | Soul |
| 5 | Zephyr Spear | Wind |
| 6 | Terra Breaker Axe | Earth |
| 7 | Dawnbringer Longsword | Holy |
| 8 | Frostbite Rapier | Ice |
| 9 | Thunderfall Hammer | Thunder |
| 10 | Tempest Twin Blades | Storm |
| 11 | Voidrend Chain Blade | Void |
| 12 | Venomspike Halberd | Poison |

Each blade has its own look, its own 5-hit feel, and its own special move.
Rarity tiers: **Common, Rare, Epic, Legendary, Mythic** — higher tiers add
glow and bigger numbers.

Boss every 10 waves drops **named, visible gear** (a crown, a cape, a
glowing sword) with its own flat buff, e.g. +25 attack or +10% crit.

### 3. Equip

Tap a blade to equip it. You can see it in your character's hands and on
your back.

### 4. Gacha

A spin wheel lets you pull for blades using coins earned from fighting,
never real money. Every pull shows the blade silhouette before it reveals.

## Mobile design

- **Portrait only.** The arena is laid out tall so the whole fight fits a
  phone screen, camera pulled back enough to see the next wave coming.
- **One-handed controls:** virtual joystick under the left thumb to move,
  one big ATTACK button under the right thumb, DODGE beside it. No control
  should ever sit in the top third of the screen.
- **Short sessions:** each wave lasts 60 to 90 seconds. The game
  auto-saves after every wave and every drop, so you can close it mid-fight
  and pick up exactly where you left off.
- **Offline-friendly, small install, no forced internet.**
- Inventory opens as a bottom sheet with tabs for BLADES and GEAR, and an
  **Equip Visual toggle** so you can hide a weapon's look without losing
  its buff.
- The system window pops up as a card after each wave with your stats and
  the next goal, like a game inside the game.

## Progression and look

Start medieval — stone, torches, rusted steel. As you climb, the world
shifts into a dark anime hunter style: dark backgrounds, glowing blue
system windows, shadow effects, your blades leaving light trails.

## Economy

Completely free to play. Everything is earnable by playing. No paywall,
no energy timer, no pay-to-win shop. If there is a shop at all, it sells
cosmetics only.

Profit path (Roblox): game passes and developer products — cosmetics,
2x coins, exclusive blades. Earned through play, never pay-to-win.

## Hidden testing menu

For the player, not on the main screen.

- Open it by tapping the build version label in the top-left corner **10 times**.
  No visible button anywhere else.
- UNLOCK ALL BLADES: one tap unlocks all 12 elemental blades at Legendary tier.
- COINS: buttons for +10,000, +1,000,000, and infinite coins.
- DAMAGE MULTIPLIER: slider from x1 to x100, applies to all attacks instantly.
- GOD MODE: toggle — no damage taken, waves can't kill you.
- ONE-HIT KILLS: toggle — every hit kills.
- WAVE SKIP: jump straight to any wave number, and a BOSS RUSH button that
  spawns the next boss immediately.
- MAX LEVEL: one tap sets the player to max level with max stats.
- RESET CHEATS: one tap turns everything off and back to normal progression.
- The cheat menu never appears in normal play, never pops up on its own,
  and using it never locks you out of achievements or progression.

## Avoid

- No login wall, no forced tutorial longer than 30 seconds, no tiny damage
  numbers, no landscape mode.
- No fishing or farming side modes — the whole game is the sword.
- No live trading, no wagers, no real-money trading, no premium-currency
  purchases by the builders.
