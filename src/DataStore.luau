-- DataStore.luau — Shadow Blade player data.
-- Server-side ModuleScript (lives in ServerScriptService/ShadowBlade).
-- Auto-save fires on wave clear ONLY (v0.2 rule).
--
-- Structure: pure profile/template/validation functions at the top
-- (these load cleanly under Lune for testing); every Roblox service
-- access happens lazily inside functions, never at require time.
-- Session lock follows the builder playbook: atomic UpdateAsync
-- claim with JobId + heartbeat, stale lock ~30 min.

local DataStore = {}

DataStore.STORE_NAME = "ShadowBladeSave_v1"
DataStore.LOCK_TTL_SECONDS = 1800 -- 30 min stale lock
DataStore.MAX_RETRIES = 3
DataStore.HEARTBEAT_SECONDS = 60

-- The fresh-player profile. Level 1, Rusted Blade, no coins.
DataStore.TEMPLATE = {
	Level = 1,
	XP = 0,
	Coins = 0,
	EquippedBladeId = "rusted_blade",
	OwnedBlades = {
		{ Id = "rusted_blade", Rarity = "Common" },
	},
	WaveReached = 0,
	TotalKills = 0,
	CyclesCompleted = 0,
}

-- Deep-copy the template so a new player never shares table refs.
function DataStore.newProfile()
	local copy = {
		Level = 1,
		XP = 0,
		Coins = 0,
		EquippedBladeId = "rusted_blade",
		OwnedBlades = {},
		WaveReached = 0,
		TotalKills = 0,
		CyclesCompleted = 0,
	}
	for _, blade in ipairs(DataStore.TEMPLATE.OwnedBlades) do
		table.insert(copy.OwnedBlades, { Id = blade.Id, Rarity = blade.Rarity })
	end
	return copy
end

-- Grow an old save to the current template. Never throws: bad fields
-- fall back to template values so one corrupt field cannot wipe a save.
function DataStore.reconcile(profile)
	if type(profile) ~= "table" then
		return DataStore.newProfile()
	end
	local out = DataStore.newProfile()
	local function num(key)
		if type(profile[key]) == "number" then
			out[key] = profile[key]
		end
	end
	num("Level")
	num("XP")
	num("Coins")
	num("WaveReached")
	num("TotalKills")
	num("CyclesCompleted")
	if type(profile.EquippedBladeId) == "string" and profile.EquippedBladeId ~= "" then
		out.EquippedBladeId = profile.EquippedBladeId
	end
	if type(profile.OwnedBlades) == "table" and #profile.OwnedBlades > 0 then
		out.OwnedBlades = {}
		for _, entry in ipairs(profile.OwnedBlades) do
			if type(entry) == "table" and type(entry.Id) == "string" then
				table.insert(out.OwnedBlades, {
					Id = entry.Id,
					Rarity = type(entry.Rarity) == "string" and entry.Rarity or "Common",
				})
			end
		end
	end
	if out.Level < 1 then
		out.Level = 1
	end
	if out.XP < 0 then
		out.XP = 0
	end
	if out.Coins < 0 then
		out.Coins = 0
	end
	return out
end

-- XP to go from `level` to `level + 1`.
function DataStore.xpNeededForLevel(level: number): number
	return 100 * level
end

-- Add XP to a profile table. Returns true when the player leveled up
-- (possibly more than once for a big award).
function DataStore.addXP(profile, amount: number): boolean
	profile.XP += amount
	local leveled = false
	while profile.XP >= DataStore.xpNeededForLevel(profile.Level) do
		profile.XP -= DataStore.xpNeededForLevel(profile.Level)
		profile.Level += 1
		leveled = true
	end
	return leveled
end

function DataStore.addCoins(profile, amount: number)
	profile.Coins += amount
end

function DataStore.ownsBlade(profile, bladeId: string): boolean
	for _, entry in ipairs(profile.OwnedBlades) do
		if entry.Id == bladeId then
			return true
		end
	end
	return false
end

-- Pure session-lock check: is this lock stale (older than the TTL)
-- or owned by another live session?
-- lock: { JobId, Timestamp } table from the lock key, or nil.
-- now: os.time(). jobId: this server's game.JobId.
function DataStore.lockIsStale(lock, now: number): boolean
	if lock == nil then
		return true
	end
	if type(lock) ~= "table" then
		return true
	end
	if type(lock.Timestamp) ~= "number" then
		return true
	end
	return (now - lock.Timestamp) > DataStore.LOCK_TTL_SECONDS
end

function DataStore.lockOwnedByUs(lock, jobId: string): boolean
	return type(lock) == "table" and lock.JobId == jobId
end

-- ---------- Roblox-only below (never runs under Lune) ----------

local storeCache = nil
local function getStore()
	if storeCache then
		return storeCache
	end
	local service = game:GetService("DataStoreService")
	storeCache = service:GetDataStore(DataStore.STORE_NAME)
	return storeCache
end

local function retry<T>(label: string, fn: () -> T): (boolean, T?)
	local lastErr = nil
	for attempt = 1, DataStore.MAX_RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn("[ShadowBlade DataStore] " .. label .. " attempt " .. attempt .. " failed: " .. tostring(result))
		if attempt < DataStore.MAX_RETRIES then
			task.wait(1 + attempt) -- 2s, 3s backoff
		end
	end
	return false, lastErr
end

local function profileKey(userId: number): string
	return "player_" .. tostring(userId)
end

local function lockKey(userId: number): string
	return "lock_" .. tostring(userId)
end

-- Claim the session lock. Returns true when this server owns the
-- session. False means another live server holds it (or the store
-- is unreachable after retries) — the caller must kick the player,
-- never let them play on a profile that could overwrite a real save.
-- jobIdOverride is a test seam (defaults to game.JobId): under Lune
-- a required module caches the game.JobId import after its first
-- read, so tests pass the JobId explicitly instead of mutating it.
function DataStore.claimLock(userId: number, jobIdOverride: string?): boolean
	local jobId = jobIdOverride or game.JobId
	local ok = retry("claimLock", function()
		return getStore():UpdateAsync(lockKey(userId), function(old)
			if DataStore.lockIsStale(old, os.time()) or DataStore.lockOwnedByUs(old, jobId) then
				return { JobId = jobId, Timestamp = os.time() }
			end
			return nil -- leave the other session's lock in place
		end)
	end)
	if not ok then
		return false
	end
	-- Confirm the stored lock is ours (UpdateAsync returning nil
	-- means it kept the old value).
	local _, current = retry("readLock", function()
		return getStore():GetAsync(lockKey(userId))
	end)
	return DataStore.lockOwnedByUs(current, jobId)
end

-- Heartbeat: refresh our lock timestamp so it never goes stale
-- while this session is alive. Fire-and-forget from a loop.
function DataStore.heartbeatLock(userId: number)
	local jobId = game.JobId
	pcall(function()
		getStore():UpdateAsync(lockKey(userId), function(old)
			if DataStore.lockOwnedByUs(old, jobId) then
				return { JobId = jobId, Timestamp = os.time() }
			end
			return nil
		end)
	end)
end

-- Release the lock at session end (save + unlock atomically is
-- handled by the caller saving first, then calling this).
-- Uses RemoveAsync, NOT UpdateAsync returning nil: in Roblox a nil
-- return from an UpdateAsync transform CANCELS the write and leaves
-- the stored value unchanged, so the old UpdateAsync shape was a
-- no-op and the lock survived until its 30-minute TTL expired.
-- Guarded read-then-remove: only delete when the lock is ours, so
-- one server can never delete another server's live lock.
function DataStore.releaseLock(userId: number, jobIdOverride: string?)
	local jobId = jobIdOverride or game.JobId
	pcall(function()
		local readOk, current = pcall(function()
			return getStore():GetAsync(lockKey(userId))
		end)
		if readOk and DataStore.lockOwnedByUs(current, jobId) then
			getStore():RemoveAsync(lockKey(userId))
		end
	end)
end

-- Load a player's profile. Returns (profile, ok). When ok is false
-- the caller must kick the player — never play on a default profile
-- that would overwrite the real save.
function DataStore.loadProfile(userId: number)
	local ok, saved = retry("loadProfile", function()
		return getStore():GetAsync(profileKey(userId))
	end)
	if not ok then
		return nil, false
	end
	if saved == nil then
		return DataStore.newProfile(), true
	end
	return DataStore.reconcile(saved), true
end

-- Save a player's profile. pcall-wrapped with retries.
-- Called on wave clear ONLY (v0.2 auto-save rule).
function DataStore.saveProfile(userId: number, profile): boolean
	local ok = retry("saveProfile", function()
		getStore():SetAsync(profileKey(userId), profile)
		return true
	end)
	if not ok then
		warn("[ShadowBlade DataStore] SAVE FAILED for user " .. tostring(userId) .. " — progress since last save is at risk")
	end
	return ok
end

return DataStore
