-- test_modules.luau — Shadow Blade module test suite (v0.2 fix round).
-- Runs under Lune: `lune run tools/test_modules.luau` from the repo root.
-- Covers: Blades damage, Combat 5-hit combo, WaveSpawner scaling,
-- XP progression waves 1-8, DataStore reconcile + session-lock
-- lifecycle (claim -> release -> re-claim by a different JobId).
-- No Roblox services: DataStore runs against a fake in-memory store
-- that mirrors real DataStore semantics — crucially, an UpdateAsync
-- transform returning nil CANCELS the write (the v0.2 releaseLock bug).
-- Exits non-zero on any failure.

local Blades = require("../src/Blades")
local Combat = require("../src/Combat")
local WaveSpawner = require("../src/WaveSpawner")

local checks = 0
local failures = 0

local function check(desc, ok)
	checks += 1
	if ok then
		print("ok   -", desc)
	else
		failures += 1
		print("FAIL -", desc)
	end
end

-- ---------- Blades ----------

check("Rusted Blade deals exactly 5 at L1 Common",
	Blades.damageAtLevel(Blades.RUSTED_BLADE, 1, "Common") == 5)
check("getById finds the Rusted Blade",
	Blades.getById("rusted_blade") == Blades.RUSTED_BLADE)
check("getById returns nil for an unknown blade",
	Blades.getById("no_such_blade") == nil)
check("Rusted Blade deals 13 at L5 Common (level scaling)",
	Blades.damageAtLevel(Blades.RUSTED_BLADE, 5, "Common") == 13)

-- ---------- Combat: 5-hit combo ----------

local state = Combat.newState()
local expectedKinds = { "slash", "slash", "slash", "launcher", "slam" }
local t = 0
for i = 1, 5 do
	t += 0.2 -- inside the 0.9s combo window
	local result = Combat.attack(state, t, 5, 1, 1, false)
	check("combo hit " .. i .. " is " .. expectedKinds[i] .. " (#" .. i .. ")",
		result.hitNumber == i and result.kind == expectedKinds[i])
	check("combo hit " .. i .. " special is " .. tostring(i == 5),
		result.special == (i == 5))
end
-- Window expired: next attack restarts at hit 1.
local resetResult = Combat.attack(state, t + 2.0, 5, 1, 1, false)
check("combo resets to hit 1 after the window expires",
	resetResult.hitNumber == 1 and resetResult.comboReset == true)

-- rollHit at L1 / base 5 is 5, or 10 on a crit — never anything else.
local rollOk = true
for _ = 1, 20 do
	local dmg, _ = Combat.rollHit(5, 1, 1)
	if dmg ~= 5 and dmg ~= 10 then
		rollOk = false
	end
end
check("rollHit L1 base 5 returns 5 (or 10 on crit)", rollOk)

check("formatDamage 999 -> '999'", Combat.formatDamage(999) == "999")
check("formatDamage 12500 -> '12.5K'", Combat.formatDamage(12500) == "12.5K")
check("formatDamage 3400000 -> '3.4M'", Combat.formatDamage(3400000) == "3.4M")
check("formatDamage 2100000000 -> '2.1B'", Combat.formatDamage(2100000000) == "2.1B")

-- ---------- WaveSpawner scaling ----------

check("wave 1 is Goblin", WaveSpawner.enemyTypeForWave(1) == "Goblin")
check("wave 1 spawns 4 enemies", WaveSpawner.enemyCountForWave(1, 1) == 4)
check("wave 1 Goblin has 20 HP", WaveSpawner.enemyHealthForWave(1, 1) == 20)
check("wave 9 is Orc", WaveSpawner.enemyTypeForWave(9) == "Orc")
check("wave 9 spawns 12 enemies", WaveSpawner.enemyCountForWave(9, 1) == 12)
check("wave 9 Orc has 117 HP", WaveSpawner.enemyHealthForWave(9, 1) == 117)
check("xpForKill wave 1 is 10", WaveSpawner.xpForKill(1) == 10)
check("xpForKill wave 9 is 26", WaveSpawner.xpForKill(9) == 26)

-- ---------- XP progression: waves 1-8 ----------

-- This import needs the fake `game` global first (see below), so the
-- XP block runs after the fake store is installed.
local DataStore = nil -- assigned below, before the XP checks run

-- ---------- Fake Roblox DataStore (mirrors real semantics) ----------

local fakeStoreData = {}
local fakeStore = {}
function fakeStore:GetAsync(key)
	return fakeStoreData[key]
end
function fakeStore:SetAsync(key, value)
	fakeStoreData[key] = value
	return true
end
function fakeStore:UpdateAsync(key, transform)
	-- Real Roblox rule: a nil return CANCELS the write, the stored
	-- value is unchanged. This is what the old releaseLock got wrong.
	local result = transform(fakeStoreData[key])
	if result ~= nil then
		fakeStoreData[key] = result
	end
	return result
end
function fakeStore:RemoveAsync(key)
	fakeStoreData[key] = nil
	return true
end

local fakeService = {}
function fakeService:GetDataStore(_name)
	return fakeStore
end

-- Installed BEFORE requiring DataStore: the module only touches
-- `game` lazily inside functions, never at require time.
-- NOTE: bare assignment, not `_G.game = ...` — under Lune, writes
-- through `_G` do not show up as readable globals in other chunks.
game = {
	JobId = "server-A",
	GetService = function(_self, _name)
		return fakeService
	end,
}

DataStore = require("../src/DataStore")

-- XP waves 1-8: every kill in waves 1-8 awards xpForKill(wave).
local profile = DataStore.newProfile()
local totalXP = 0
for wave = 1, 8 do
	local waveXP = WaveSpawner.xpForKill(wave) * WaveSpawner.enemyCountForWave(wave, 1)
	totalXP += waveXP
	DataStore.addXP(profile, waveXP)
end
check("XP earned across waves 1-8 is 1,104", totalXP == 1104)
check("waves 1-8 XP leaves the player at level 5", profile.Level == 5)
check("waves 1-8 XP leaves 104 XP banked toward level 6", profile.XP == 104)

-- ---------- DataStore reconcile ----------

check("reconcile(nil) returns a fresh L1 profile",
	(function()
		local p = DataStore.reconcile(nil)
		return p.Level == 1 and p.XP == 0 and p.EquippedBladeId == "rusted_blade"
	end)())
check("reconcile clamps a bad Level to 1",
	DataStore.reconcile({ Level = "bad" }).Level == 1)
check("reconcile clamps negative XP to 0",
	DataStore.reconcile({ XP = -10 }).XP == 0)
check("reconcile falls back to Rusted Blade on an empty blade id",
	DataStore.reconcile({ EquippedBladeId = "" }).EquippedBladeId == "rusted_blade")
check("reconcile keeps a valid save intact",
	(function()
		local p = DataStore.reconcile({ Level = 3, XP = 50, EquippedBladeId = "stormfang_katana" })
		return p.Level == 3 and p.XP == 50 and p.EquippedBladeId == "stormfang_katana"
	end)())

-- ---------- Session lock: pure checks ----------

local now = os.time()
check("lockIsStale(nil) is true", DataStore.lockIsStale(nil, now) == true)
check("a fresh lock is not stale",
	DataStore.lockIsStale({ JobId = "server-A", Timestamp = now }, now) == false)
check("a lock older than the 30-min TTL is stale",
	DataStore.lockIsStale({ JobId = "server-A", Timestamp = now - 1801 }, now) == true)
check("lockOwnedByUs is true for our JobId",
	DataStore.lockOwnedByUs({ JobId = "server-A", Timestamp = now }, "server-A") == true)
check("lockOwnedByUs is false for another JobId",
	DataStore.lockOwnedByUs({ JobId = "server-A", Timestamp = now }, "server-B") == false)

-- ---------- Session lock: lifecycle against the fake store ----------

local USER = 12345
local function lockValue()
	return fakeStoreData["lock_" .. tostring(USER)]
end

-- JobIds are passed explicitly: under Lune a required module caches
-- the game.JobId import after its first read, so mutating the fake
-- game's JobId between calls is invisible to the module.
check("server A claims a free lock", DataStore.claimLock(USER, "server-A") == true)
check("server B cannot claim A's live lock", DataStore.claimLock(USER, "server-B") == false)

-- B tries to release a lock it does not own: must be a no-op.
DataStore.releaseLock(USER, "server-B")
check("release by a non-owner leaves A's lock in place",
	lockValue() ~= nil and lockValue().JobId == "server-A")
check("server C still cannot claim after the non-owner release",
	DataStore.claimLock(USER, "server-C") == false)

-- A releases its own lock: the key must be GONE, not left stale.
DataStore.releaseLock(USER, "server-A")
check("release by the owner removes the lock key", lockValue() == nil)

-- A different server can now claim immediately — no 30-min wait.
check("server B re-claims immediately after A's release",
	DataStore.claimLock(USER, "server-B") == true)

-- ---------- summary ----------

print(string.format("\n%d checks, %d failures", checks, failures))
if failures > 0 then
	error("test_modules.luau: " .. failures .. " failure(s)")
end
