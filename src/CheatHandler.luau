-- CheatHandler.luau — Shadow Blade hidden testing menu, server side.
-- Server-side ModuleScript (lives in ServerScriptService/ShadowBlade).
-- Owns the per-player cheat state (session-only, NEVER saved) and
-- handles the CheatAction remote with strict validation: the client
-- never decides damage, coins, or levels — it only asks, and the
-- server applies the change to the profile and fires CheatState back
-- with the updated state + a notice line for the menu.
--
-- Cheat state: { damageMult, oneHitKills, godMode, infiniteCoins,
--   snapshot }. The snapshot is a deep copy of the player's profile
-- taken at first cheat use; ResetCheats restores it, clears every
-- flag, saves, and refreshes attributes — that is what "back to
-- normal progression" means.
--
-- Pure functions at the top load cleanly under Lune for testing;
-- every Roblox service access happens lazily inside init(), never
-- at require time.

local CheatHandler = {}

CheatHandler.MAX_LEVEL = 99
CheatHandler.INFINITE_COINS = 999999999
CheatHandler.MULTIPLIER_STEPS = { 1, 2, 5, 10, 25, 50, 100 }
CheatHandler.COIN_AMOUNTS = { 10000, 1000000 }

CheatHandler.ACTIONS = {
	"UnlockAllBlades",
	"AddCoins",
	"SetDamageMult",
	"SetGodMode",
	"SetOneHitKills",
	"SkipWave",
	"BossRush",
	"MaxLevel",
	"ResetCheats",
}

-- ---------- pure state + validation (Lune-testable) ----------

function CheatHandler.newState()
	return {
		damageMult = 1,
		oneHitKills = false,
		godMode = false,
		infiniteCoins = false,
		snapshot = nil,
	}
end

function CheatHandler.deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = CheatHandler.deepCopy(v)
	end
	return copy
end

-- Snapshot the profile at first cheat use (deep copy, so later
-- profile edits never bleed into the restore point).
function CheatHandler.ensureSnapshot(state, profile)
	if state.snapshot == nil then
		state.snapshot = CheatHandler.deepCopy(profile)
	end
	return state.snapshot
end

-- Restore a profile in place from a snapshot (keeps the caller's
-- table reference valid — the bootstrap's profiles table still
-- points at the same table).
function CheatHandler.restoreProfile(profile, snapshot)
	for k in pairs(profile) do
		profile[k] = nil
	end
	for k, v in pairs(snapshot) do
		profile[k] = CheatHandler.deepCopy(v)
	end
	return profile
end

local function isMultiplier(value)
	if type(value) ~= "number" then
		return false
	end
	for _, step in ipairs(CheatHandler.MULTIPLIER_STEPS) do
		if value == step then
			return true
		end
	end
	return false
end

local function isCoinAmount(value)
	if value == "infinite" then
		return true
	end
	if type(value) ~= "number" then
		return false
	end
	for _, amount in ipairs(CheatHandler.COIN_AMOUNTS) do
		if value == amount then
			return true
		end
	end
	return false
end

-- Strict validation for one CheatAction. Returns (ok, err): ok is
-- false with a human-readable reason for anything outside the
-- allowlist — bad action, bad wave number, bad multiplier, bad coin
-- amount, wrong payload type.
function CheatHandler.validateAction(action, payload)
	if type(action) ~= "string" then
		return false, "unknown cheat action"
	end
	local known = false
	for _, name in ipairs(CheatHandler.ACTIONS) do
		if action == name then
			known = true
			break
		end
	end
	if not known then
		return false, "unknown cheat action: " .. action
	end
	if action == "AddCoins" then
		if not isCoinAmount(payload) then
			return false, "coins must be +10,000, +1,000,000, or infinite"
		end
	elseif action == "SetDamageMult" then
		if not isMultiplier(payload) then
			return false, "damage multiplier must be 1, 2, 5, 10, 25, 50, or 100"
		end
	elseif action == "SetGodMode" or action == "SetOneHitKills" then
		if type(payload) ~= "boolean" then
			return false, "toggle must be true or false"
		end
	elseif action == "SkipWave" then
		if type(payload) ~= "number" or payload ~= math.floor(payload) or payload < 1 or payload > 9 then
			return false, "wave must be a whole number from 1 to 9"
		end
	end
	return true, nil
end

-- The state the client may see (snapshot never leaves the server).
function CheatHandler.publicState(state, notice)
	return {
		damageMult = state.damageMult,
		oneHitKills = state.oneHitKills,
		godMode = state.godMode,
		infiniteCoins = state.infiniteCoins,
		notice = notice or "",
	}
end

-- Apply one validated cheat action.
-- state: the player's cheat state (mutated). profile: the player's
--   in-memory profile (mutated by the profile-changing actions).
-- deps: { blades = Blades module, skipWave = fn(wave) -> (ok, msg),
--   bossRush = fn() -> (ok, msg) }.
-- Returns (ok, notice, profileChanged): ok false means the action
-- was rejected (validation or the wave/boss hook said no);
-- profileChanged true means the caller should refresh attributes
-- and save the profile.
function CheatHandler.applyAction(state, profile, action, payload, deps)
	local ok, err = CheatHandler.validateAction(action, payload)
	if not ok then
		return false, err, false
	end

	if action ~= "ResetCheats" then
		CheatHandler.ensureSnapshot(state, profile)
	end

	if action == "UnlockAllBlades" then
		local blades = deps and deps.blades
		if not blades or type(blades.ALL) ~= "table" then
			return false, "blade data unavailable", false
		end
		local unlocked = 0
		for _, blade in ipairs(blades.ALL) do
			local owned = false
			for _, entry in ipairs(profile.OwnedBlades) do
				if entry.Id == blade.Id then
					owned = true
					entry.Rarity = "Legendary"
					break
				end
			end
			if not owned then
				table.insert(profile.OwnedBlades, { Id = blade.Id, Rarity = "Legendary" })
				unlocked += 1
			end
		end
		return true, "All 12 blades unlocked at Legendary.", true
	elseif action == "AddCoins" then
		if payload == "infinite" then
			state.infiniteCoins = true
			profile.Coins = CheatHandler.INFINITE_COINS
			return true, "Infinite coins enabled.", true
		end
		profile.Coins += payload
		return true, "+" .. tostring(payload) .. " coins.", true
	elseif action == "SetDamageMult" then
		state.damageMult = payload
		return true, "Damage multiplier x" .. tostring(payload) .. ".", false
	elseif action == "SetGodMode" then
		state.godMode = payload
		return true, payload and "God mode ON — you can't take damage." or "God mode OFF.", false
	elseif action == "SetOneHitKills" then
		state.oneHitKills = payload
		return true, payload and "One-hit kills ON." or "One-hit kills OFF.", false
	elseif action == "SkipWave" then
		if not deps or type(deps.skipWave) ~= "function" then
			return false, "wave skip unavailable", false
		end
		local skipOk, msg = deps.skipWave(payload)
		return skipOk, msg or "", false
	elseif action == "BossRush" then
		if not deps or type(deps.bossRush) ~= "function" then
			return false, "boss rush unavailable", false
		end
		local rushOk, msg = deps.bossRush()
		return rushOk, msg or "", false
	elseif action == "MaxLevel" then
		profile.Level = CheatHandler.MAX_LEVEL
		profile.XP = 0
		return true, "Max level: Level 99.", true
	elseif action == "ResetCheats" then
		if state.snapshot ~= nil then
			CheatHandler.restoreProfile(profile, state.snapshot)
		end
		state.damageMult = 1
		state.oneHitKills = false
		state.godMode = false
		state.infiniteCoins = false
		state.snapshot = nil
		return true, "Cheats reset — back to normal progression.", true
	end
	return false, "unknown cheat action", false
end

-- ---------- Roblox-only below (never runs under Lune) ----------

local ctx = nil -- set by init()
local states = {} -- [userId] = cheat state; owned here, read live by WaveSpawner
local lastActionAt = {} -- [userId] = os.clock() (throttle)

-- The live states table: WaveSpawner.init receives this same table,
-- so its god-mode reads always see the current flags.
function CheatHandler.getCheatStates()
	return states
end

function CheatHandler.getStateFor(userId)
	local state = states[userId]
	if not state then
		state = CheatHandler.newState()
		states[userId] = state
	end
	return state
end

function CheatHandler.clearState(userId)
	states[userId] = nil
	lastActionAt[userId] = nil
end

-- ctx = {
--   profiles = { [userId] = profile },
--   setAttributes = fn(player, profile),
--   saveProfile = fn(player, profile) -> ok,
--   waveSpawner = WaveSpawner module,
--   blades = Blades module,
--   dataStore = DataStore module (unused here; kept for symmetry),
-- }
function CheatHandler.init(context)
	ctx = context
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local shadowBlade = ReplicatedStorage:WaitForChild("ShadowBlade")
	local remotes = shadowBlade:WaitForChild("Remotes")
	local cheatActionRemote = remotes:WaitForChild("CheatAction")
	local cheatStateRemote = remotes:WaitForChild("CheatState")

	Players.PlayerRemoving:Connect(function(player)
		CheatHandler.clearState(player.UserId)
	end)

	cheatActionRemote.OnServerEvent:Connect(function(player, action, payload)
		local profile = ctx.profiles[player.UserId]
		if not profile then
			cheatStateRemote:FireClient(player, { notice = "Profile not loaded yet." })
			return
		end
		-- Throttle: one cheat action per player per 0.5s (economy
		-- remote — the playbook requires a server-side rate limit).
		local now = os.clock()
		if lastActionAt[player.UserId] and (now - lastActionAt[player.UserId]) < 0.5 then
			cheatStateRemote:FireClient(player, CheatHandler.publicState(CheatHandler.getStateFor(player.UserId), "Slow down — one cheat at a time."))
			return
		end
		lastActionAt[player.UserId] = now

		local state = CheatHandler.getStateFor(player.UserId)
		local deps = {
			blades = ctx.blades,
			skipWave = function(wave)
				return ctx.waveSpawner.skipToWave(wave)
			end,
			bossRush = function()
				return ctx.waveSpawner.requestBossRush()
			end,
		}
		local ok, notice, profileChanged = CheatHandler.applyAction(state, profile, action, payload, deps)
		if profileChanged then
			ctx.setAttributes(player, profile)
			ctx.saveProfile(player, profile)
		end
		cheatStateRemote:FireClient(player, CheatHandler.publicState(state, notice))
		if not ok then
			warn("[ShadowBlade CheatHandler] rejected " .. tostring(action) .. " from " .. player.Name .. ": " .. tostring(notice))
		end
	end)

	print("[ShadowBlade] cheat handler ready")
end

return CheatHandler
