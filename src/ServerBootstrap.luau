-- ServerBootstrap.luau — Shadow Blade server bootstrap.
-- Server-side Script (lives in ServerScriptService/ShadowBladeServer).
-- One bootstrap Script; everything else is a ModuleScript.
-- Wires: DataStore profiles + session locks, WaveSpawner, the
-- Attack remote (server-authoritative combo + damage via Combat),
-- the DamageNumber broadcast, and the CheatHandler (hidden testing
-- menu — server-authoritative, session-only cheat state).
-- Auto-save fires on wave clear ONLY (WaveSpawner calls
-- DataStore.saveProfile then); cheat profile changes save at once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local shadowBlade = ReplicatedStorage:WaitForChild("ShadowBlade")
local Combat = require(shadowBlade:WaitForChild("Combat"))
local Blades = require(shadowBlade:WaitForChild("Blades"))
local DataStore = require(script.Parent:WaitForChild("DataStore"))
local WaveSpawner = require(script.Parent:WaitForChild("WaveSpawner"))
local CheatHandler = require(script.Parent:WaitForChild("CheatHandler"))

local remotes = shadowBlade:WaitForChild("Remotes")
local attackRemote = remotes:WaitForChild("AttackPressed")
local damageRemote = remotes:WaitForChild("DamageNumber")

local profiles = {} -- [userId] = profile table
local comboStates = {} -- [userId] = Combat state (server-side, authoritative)
local lastAttackAt = {} -- [userId] = os.clock() (rate limit)

local function setAttributes(player, profile)
	player:SetAttribute("Level", profile.Level)
	player:SetAttribute("Coins", profile.Coins)
	player:SetAttribute("EquippedBladeId", profile.EquippedBladeId)
	local rarity = "Common"
	for _, entry in ipairs(profile.OwnedBlades) do
		if entry.Id == profile.EquippedBladeId then
			rarity = entry.Rarity
			break
		end
	end
	player:SetAttribute("EquippedRarity", rarity)
	player:SetAttribute("WaveReached", profile.WaveReached)
end

local function addXP(profile, amount)
	local leveled = DataStore.addXP(profile, amount)
	return leveled
end

local function addCoins(profile, amount)
	DataStore.addCoins(profile, amount)
end

-- ---------- player lifecycle ----------

local function onPlayerAdded(player)
	-- Session lock first: another live session means kick, never
	-- play on a profile that could overwrite the real save.
	if not DataStore.claimLock(player.UserId) then
		player:Kick("Shadow Blade is already open in another session. Close the other session and rejoin.")
		return
	end
	local profile, ok = DataStore.loadProfile(player.UserId)
	if not ok then
		DataStore.releaseLock(player.UserId)
		player:Kick("Could not load your Shadow Blade save. Check your connection and rejoin.")
		return
	end
	-- Load race guard: claimLock/loadProfile can take seconds, and
	-- the player may have left while they were in flight. If
	-- PlayerRemoving already ran, assigning profiles[userId] here
	-- would leave the heartbeat loop refreshing a departed player's
	-- lock forever. Bail out and release the lock instead.
	if player.Parent == nil then
		DataStore.releaseLock(player.UserId)
		return
	end
	profiles[player.UserId] = profile
	comboStates[player.UserId] = Combat.newState()
	setAttributes(player, profile)
	-- Lock heartbeat so our claim never goes stale mid-session.
	task.spawn(function()
		while profiles[player.UserId] do
			task.wait(DataStore.HEARTBEAT_SECONDS)
			if profiles[player.UserId] then
				DataStore.heartbeatLock(player.UserId)
			end
		end
	end)
	print("[ShadowBlade] loaded " .. player.Name .. " level " .. profile.Level .. ", wave reached " .. profile.WaveReached)
end

local function onPlayerRemoving(player)
	-- No save here: v0.2 auto-save fires on wave clear only.
	profiles[player.UserId] = nil
	comboStates[player.UserId] = nil
	lastAttackAt[player.UserId] = nil
	DataStore.releaseLock(player.UserId)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Save + unlock on server shutdown (best effort).
game:BindToClose(function()
	for userId, profile in pairs(profiles) do
		DataStore.saveProfile(userId, profile)
		DataStore.releaseLock(userId)
	end
end)

-- ---------- attacks (server-authoritative) ----------

attackRemote.OnServerEvent:Connect(function(player, _clientHitNumber)
	local profile = profiles[player.UserId]
	local state = comboStates[player.UserId]
	if not profile or not state then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local blade = Blades.getById(profile.EquippedBladeId) or Blades.RUSTED_BLADE
	local rarity = player:GetAttribute("EquippedRarity") or "Common"
	local now = os.clock()
	-- Rate limit: no faster than the blade's attack speed allows.
	local minInterval = (1 / blade.AttackSpeed) * 0.7
	if lastAttackAt[player.UserId] and (now - lastAttackAt[player.UserId]) < minInterval then
		return
	end
	lastAttackAt[player.UserId] = now

	local baseDamage = Blades.damageAtLevel(blade, profile.Level, rarity)
	local cheat = CheatHandler.getStateFor(player.UserId)
	local result = Combat.attack(state, now, baseDamage, profile.Level, cheat.damageMult, cheat.oneHitKills)
	local enemy = WaveSpawner.applyDamage(player, result.damage)
	if not enemy then
		return -- swing hit air; no number, no damage
	end
	local pos = enemy.Body.Position + Vector3.new(0, enemy.Body.Size.Y / 2 + 1, 0)
	damageRemote:FireAllClients(pos, Combat.formatDamage(result.damage), result.isCrit, player.UserId, result.hitNumber, result.kind)
	-- Keep client attributes fresh for the HUD.
	player:SetAttribute("Coins", profile.Coins)
	player:SetAttribute("Level", profile.Level)
end)

-- ---------- start the waves + the cheat handler ----------

-- CheatHandler first: it owns the live cheat-states table that
-- WaveSpawner reads for god mode.
CheatHandler.init({
	profiles = profiles,
	setAttributes = setAttributes,
	saveProfile = function(player, profile)
		local ok = DataStore.saveProfile(player.UserId, profile)
		if ok then
			setAttributes(player, profile)
		end
		return ok
	end,
	waveSpawner = WaveSpawner,
	blades = Blades,
	dataStore = DataStore,
})

local template = ServerStorage:WaitForChild("EnemyTemplate")
WaveSpawner.init({
	remotes = {
		WaveStarted = remotes:WaitForChild("WaveStarted"),
		WaveCleared = remotes:WaitForChild("WaveCleared"),
		DamageNumber = damageRemote,
	},
	profiles = profiles,
	template = template,
	addXP = addXP,
	addCoins = addCoins,
	saveProfile = function(player, profile)
		local ok = DataStore.saveProfile(player.UserId, profile)
		if ok then
			setAttributes(player, profile)
		end
		return ok
	end,
	cheatStates = CheatHandler.getCheatStates(),
})

print("[ShadowBlade] server up — waves 1-9, auto-save on wave clear")
