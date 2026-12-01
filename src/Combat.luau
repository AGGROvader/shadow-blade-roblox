-- Combat.luau — Shadow Blade combat skeleton.
-- 5-hit combo state machine + damage scaling + crit rolls.
-- Dependency-light: pure Luau, no Roblox services, no Studio dependency.
-- Loads cleanly under Lune: `local Combat = require("./Combat")`.

local Combat = {}

-- Combo timing (seconds). If the next attack lands after the window,
-- the combo resets to hit 1.
Combat.COMBO_WINDOW = 0.9

-- Crit: 10% base chance, 2x damage. Flat and readable on purpose.
Combat.BASE_CRIT_CHANCE = 0.10
Combat.CRIT_MULTIPLIER = 2.0

-- Hit kinds in the 5-hit string.
-- 1-3: slashes. 4: launcher (enemy goes airborne). 5: slam + blade special.
Combat.HIT_KINDS = { "slash", "slash", "slash", "launcher", "slam" }

-- Hit multipliers inside one combo string: the finisher hits hardest.
Combat.HIT_MULTIPLIERS = { 1.0, 1.0, 1.1, 1.25, 1.6 }

-- Create a fresh combo state for one player.
function Combat.newState()
	return {
		hitIndex = 0, -- 0 = no combo running; 1-5 = next hit to throw
		lastHitAt = 0, -- os.clock() of the last attack
		comboCount = 0, -- total attacks thrown in this session
	}
end

-- Damage for one hit.
-- baseDamage: the equipped blade's damage at the player's level/rarity
--   (see Blades.damageAtLevel). Starts at 5 for a level-1 Rusted Blade.
-- level: player level. damageMult: testing-menu multiplier (1 normally,
--   up to 100 from the hidden menu).
-- Returns damage (integer) and whether it crit.
function Combat.rollHit(baseDamage: number, level: number, damageMult: number)
	local levelMult = 1 + (level - 1) * 0.15
	local damage = baseDamage * levelMult * (damageMult or 1)
	local isCrit = math.random() < Combat.BASE_CRIT_CHANCE
	if isCrit then
		damage *= Combat.CRIT_MULTIPLIER
	end
	return math.floor(damage + 0.5), isCrit
end

-- Advance the combo and resolve one attack.
-- state: from Combat.newState(). now: os.clock() (seconds).
-- baseDamage / level / damageMult: as in rollHit.
-- oneHitKills: testing-menu toggle; when true every hit kills.
-- Returns a result table:
--   { hitNumber, kind, damage, isCrit, special, comboReset }
-- `special` is true on hit 5 (the blade's special move fires with the slam).
-- `comboReset` is true when the window expired and the string restarted.
function Combat.attack(state, now: number, baseDamage: number, level: number, damageMult: number, oneHitKills: boolean?)
	local reset = false
	if state.hitIndex == 0 or (now - state.lastHitAt) > Combat.COMBO_WINDOW then
		state.hitIndex = 0
		reset = state.comboCount > 0
	end

	state.hitIndex += 1
	if state.hitIndex > 5 then
		state.hitIndex = 1
	end
	state.lastHitAt = now
	state.comboCount += 1

	local kind = Combat.HIT_KINDS[state.hitIndex]
	local hitMult = Combat.HIT_MULTIPLIERS[state.hitIndex]
	local damage, isCrit = Combat.rollHit(baseDamage * hitMult, level, damageMult)

	if oneHitKills then
		-- One-hit kills: damage is effectively infinite. Use a big
		-- sentinel so the floating number still reads as a huge hit.
		damage = 9_999_999
		isCrit = true
	end

	return {
		hitNumber = state.hitIndex,
		kind = kind,
		damage = damage,
		isCrit = isCrit,
		special = state.hitIndex == 5,
		comboReset = reset,
	}
end

-- Format a damage number for the floating text.
-- 999 -> "999", 12_500 -> "12.5K", 3_400_000 -> "3.4M", 2_100_000_000 -> "2.1B".
function Combat.formatDamage(damage: number): string
	if damage >= 1_000_000_000 then
		return string.format("%.1fB", damage / 1_000_000_000)
	elseif damage >= 1_000_000 then
		return string.format("%.1fM", damage / 1_000_000)
	elseif damage >= 1_000 then
		return string.format("%.1fK", damage / 1_000)
	else
		return tostring(damage)
	end
end

return Combat
