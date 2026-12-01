-- verify_arena.luau — Shadow Blade v0.3 arena verifier.
-- Reads build/shadow_blade_v0.3.rbxl back through CFrame and checks:
-- zero non-Terrain parts at origin, all parts inside the arena
-- bounds, spawn point present, no gaps in the floor, walls enclosing
-- the bounds, torches/banners/pads present, lighting set, and all
-- v0.2 systems embedded (modules, remotes, server, controller,
-- enemy template). Fails loudly on any check.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local ROOT = "workspace/roblox-pilot/experiences/shadow-blade-roblox"
local BUILD_PATH = ROOT .. "/build/shadow_blade_v0.3.rbxl"
local DUMP_PATH = ROOT .. "/build/verify_arena_dump.txt"

local checks = 0
local failures = 0
local dump = {}

local function check(desc, ok)
	checks += 1
	if ok then
		print("ok   -", desc)
	else
		failures += 1
		print("FAIL -", desc)
	end
end

local function note(line)
	table.insert(dump, line)
end

local function approx(a, b, eps)
	return math.abs(a - b) <= (eps or 0.001)
end

local game = roblox.deserializePlace(fs.readFile(BUILD_PATH))
local workspace = game:GetService("Workspace")
local rs = game:GetService("ReplicatedStorage")
local sss = game:GetService("ServerScriptService")
local serverStorage = game:GetService("ServerStorage")
local starterPlayer = game:GetService("StarterPlayer")
local lighting = game:GetService("Lighting")

-- ---------- locate the arena ----------

local arena = workspace:FindFirstChild("ShadowBladeArena")
check("ShadowBladeArena model present in Workspace", arena ~= nil)
if not arena then
	error("VERIFY FAILED: no ShadowBladeArena model", 2)
end

local parts = {}
for _, inst in ipairs(arena:GetDescendants()) do
	if inst:IsA("BasePart") then
		table.insert(parts, inst)
	end
end
note("arena parts: " .. #parts)
print("arena parts:", #parts)
check("arena part count in range 38..46", #parts >= 38 and #parts <= 46)

-- ---------- zero-at-origin check ----------

local atOrigin = 0
local atOriginNames = {}
for _, inst in ipairs(arena:GetDescendants()) do
	if inst:IsA("BasePart") and inst.ClassName ~= "Terrain" then
		local p = (inst :: any).CFrame.Position
		if math.abs(p.X) < 0.001 and math.abs(p.Y) < 0.001 and math.abs(p.Z) < 0.001 then
			atOrigin += 1
			if #atOriginNames < 10 then
				table.insert(atOriginNames, inst.Name)
			end
		end
	end
end
note("arena parts at origin: " .. atOrigin)
check("zero arena parts at origin", atOrigin == 0)
if atOrigin > 0 then
	note("at-origin names: " .. table.concat(atOriginNames, ", "))
end

-- ---------- helpers ----------

local function countPrefix(prefix)
	local n = 0
	for _, p in ipairs(parts) do
		if p.Name:sub(1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

local function findNamed(name)
	for _, p in ipairs(parts) do
		if p.Name == name then
			return p
		end
	end
	return nil
end

-- world AABB of a part, from its CFrame corners
local function partAABB(p)
	local cf = (p :: any).CFrame
	local sz = (p :: any).Size
	local hx, hy, hz = sz.X / 2, sz.Y / 2, sz.Z / 2
	local minX, maxX, minY, maxY, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, szn in ipairs({ -1, 1 }) do
				local c = cf * Vector3.new(sx * hx, sy * hy, szn * hz)
				minX = math.min(minX, c.X)
				maxX = math.max(maxX, c.X)
				minY = math.min(minY, c.Y)
				maxY = math.max(maxY, c.Y)
				minZ = math.min(minZ, c.Z)
				maxZ = math.max(maxZ, c.Z)
			end
		end
	end
	return minX, maxX, minY, maxY, minZ, maxZ
end

-- ---------- all parts inside the arena bounds ----------

-- Bounds: x -62..62, z -82..82, y 0..30 (2-stud margin on the
-- 120x160 floor + walls; pillars top out at y 17).
local outOfBounds = {}
for _, p in ipairs(parts) do
	local minX, maxX, minY, maxY, minZ, maxZ = partAABB(p)
	if minX < -62 or maxX > 62 or minZ < -82 or maxZ > 82 or minY < 0 or maxY > 30 then
		table.insert(outOfBounds, p.Name)
	end
end
note("parts outside bounds: " .. #outOfBounds)
check("all arena parts inside bounds (x -62..62, z -82..82, y 0..30)", #outOfBounds == 0)
if #outOfBounds > 0 then
	note("out-of-bounds: " .. table.concat(outOfBounds, ", "))
end

-- ---------- floor: present, top at y = 1, no gaps ----------

local floor = findNamed("ArenaFloor")
check("arena floor present", floor ~= nil)
local floorTopOk = false
if floor then
	local f = floor :: any
	floorTopOk = approx(f.CFrame.Position.Y + f.Size.Y / 2, 1, 0.01)
end
check("floor top at y = 1", floorTopOk)

-- Gap sampler: every 4-stud grid point across the arena must be
-- covered by a part whose top sits at walkable height (0.9..1.35).
local function floorCovers(x, z)
	for _, p in ipairs(parts) do
		local pp = p :: any
		local top = pp.CFrame.Position.Y + pp.Size.Y / 2
		if top >= 0.9 and top <= 1.35 then
			local minX, maxX, _, _, minZ, maxZ = partAABB(p)
			if x >= minX and x <= maxX and z >= minZ and z <= maxZ then
				return true
			end
		end
	end
	return false
end
local samples = 0
local gaps = {}
for x = -58, 58, 4 do
	for z = -78, 78, 4 do
		samples += 1
		if not floorCovers(x, z) then
			if #gaps < 10 then
				table.insert(gaps, "(" .. x .. "," .. z .. ")")
			end
		end
	end
end
note("floor samples: " .. samples .. ", gaps: " .. #gaps)
check("no gaps in the floor (" .. samples .. " sample points)", #gaps == 0)
if #gaps > 0 then
	note("gap points: " .. table.concat(gaps, " "))
end

-- ---------- walls enclose the bounds ----------

local wallsOk = true
for _, name in ipairs({ "ArenaWallNorth", "ArenaWallSouth", "ArenaWallEast", "ArenaWallWest" }) do
	local w = findNamed(name)
	if not w then
		wallsOk = false
	else
		local ww = w :: any
		if not approx(ww.Size.Y, 12, 0.01) then
			wallsOk = false
		end
	end
end
check("4 walls present, 12 high", wallsOk)

local function wallSpans(name, axis, lo, hi)
	local w = findNamed(name)
	if not w then
		return false
	end
	local minX, maxX, _, _, minZ, maxZ = partAABB(w)
	if axis == "x" then
		return minX <= lo + 0.01 and maxX >= hi - 0.01
	else
		return minZ <= lo + 0.01 and maxZ >= hi - 0.01
	end
end
check("north/south walls span x -60..60", wallSpans("ArenaWallNorth", "x", -60, 60) and wallSpans("ArenaWallSouth", "x", -60, 60))
check("east/west walls span z -80..80", wallSpans("ArenaWallEast", "z", -80, 80) and wallSpans("ArenaWallWest", "z", -80, 80))

-- ---------- spawn point ----------

local spawn = nil
for _, inst in ipairs(arena:GetDescendants()) do
	if inst:IsA("SpawnLocation") then
		spawn = inst
	end
end
check("spawn point present", spawn ~= nil)
local spawnOk = false
if spawn then
	local sp = spawn :: any
	local pos = sp.CFrame.Position
	spawnOk = sp.Name == "ShadowBladeSpawn"
		and sp.Neutral == true
		and approx(pos.X, 0, 0.01)
		and approx(pos.Y, 1.5, 0.01)
		and approx(pos.Z, 65, 0.01)
	note("spawn at: " .. tostring(pos) .. ", neutral: " .. tostring(sp.Neutral))
end
check("spawn is ShadowBladeSpawn, Neutral, at (0, 1.5, 65)", spawnOk)

-- ---------- torches / pillars / banners / pads / sign ----------

check("torch posts = 8", countPrefix("ArenaTorchPost") == 8)
check("torch flames = 8", countPrefix("ArenaTorchFlame") == 8)
local lights = 0
local lightsOk = true
for _, p in ipairs(parts) do
	if p.Name:sub(1, 15) == "ArenaTorchFlame" then
		local l = p:FindFirstChildOfClass("PointLight")
		if l then
			lights += 1
			if not approx((l :: any).Range, 24, 0.01) then
				lightsOk = false
			end
		end
	end
end
note("torch PointLights: " .. lights)
check("torch PointLights = 8", lights == 8)
check("all torch lights Range 24", lightsOk)
check("corner pillars = 4", countPrefix("ArenaPillar_") == 4)
check("banner cloths = 4", countPrefix("ArenaBannerCloth") == 4)
check("banner top bars = 4", countPrefix("ArenaBannerBar") == 4)
check("enemy pads = 4", countPrefix("ArenaEnemyPad") == 4)
local padsOk = true
for i = 1, 4 do
	local pad = findNamed("ArenaEnemyPad" .. i)
	if not pad then
		padsOk = false
	else
		local pp = pad :: any
		if not approx(pp.CFrame.Position.Z, -70, 0.01) or not approx(pp.CFrame.Position.Y + pp.Size.Y / 2, 1.5, 0.01) then
			padsOk = false
		end
	end
end
check("enemy pads at z -70, tops at y 1.5", padsOk)

local sign = findNamed("ArenaSign")
check("arena sign present", sign ~= nil)
local signTextOk = false
if sign then
	for _, gui in ipairs(sign:GetChildren()) do
		for _, label in ipairs(gui:GetChildren()) do
			if label:IsA("TextLabel") and (label :: any).Text == "SHADOW BLADE" then
				signTextOk = true
			end
		end
	end
end
check("arena sign reads SHADOW BLADE", signTextOk)

-- ---------- lighting ----------

check("lighting ClockTime 17", approx(lighting.ClockTime, 17, 0.01))
check("atmosphere present", lighting:FindFirstChildOfClass("Atmosphere") ~= nil)

-- ---------- embedded systems ----------

local shared = rs:FindFirstChild("ShadowBlade")
check("ReplicatedStorage/ShadowBlade folder present", shared ~= nil)
if shared then
	check("Blades module embedded", shared:FindFirstChild("Blades") ~= nil and (shared:FindFirstChild("Blades") :: any).ClassName == "ModuleScript")
	check("Combat module embedded", shared:FindFirstChild("Combat") ~= nil and (shared:FindFirstChild("Combat") :: any).ClassName == "ModuleScript")
	check("SystemWindow module embedded", shared:FindFirstChild("SystemWindow") ~= nil and (shared:FindFirstChild("SystemWindow") :: any).ClassName == "ModuleScript")
	check("CheatMenu module embedded", shared:FindFirstChild("CheatMenu") ~= nil and (shared:FindFirstChild("CheatMenu") :: any).ClassName == "ModuleScript")
	local remotes = shared:FindFirstChild("Remotes")
	check("Remotes folder present", remotes ~= nil)
	if remotes then
		for _, name in ipairs({ "AttackPressed", "DamageNumber", "WaveStarted", "WaveCleared", "CheatAction", "CheatState" }) do
			check("RemoteEvent " .. name, remotes:FindFirstChild(name) ~= nil)
		end
	end
end

local serverFolder = sss:FindFirstChild("ShadowBlade")
check("ServerScriptService/ShadowBlade folder present", serverFolder ~= nil)
if serverFolder then
	check("DataStore module embedded", serverFolder:FindFirstChild("DataStore") ~= nil)
	check("WaveSpawner module embedded", serverFolder:FindFirstChild("WaveSpawner") ~= nil)
	check("CheatHandler module embedded", serverFolder:FindFirstChild("CheatHandler") ~= nil and (serverFolder:FindFirstChild("CheatHandler") :: any).ClassName == "ModuleScript")
	local boot = serverFolder:FindFirstChild("ShadowBladeServer")
	check("ShadowBladeServer script embedded", boot ~= nil and (boot :: any).ClassName == "Script")
end

local starterScripts = starterPlayer:FindFirstChild("StarterPlayerScripts")
local controller = starterScripts and starterScripts:FindFirstChild("PlayerController")
check("PlayerController LocalScript in StarterPlayerScripts", controller ~= nil and (controller :: any).ClassName == "LocalScript")

-- CFrame-only rule inside the embedded sources: no 3D
-- ".Position = Vector3" assignments (GuiObject .Position = UDim2
-- is fine — the Lune drop rule only eats BasePart.Position).
local positionAssigns = {}
local function scanSource(inst, label)
	local src = (inst :: any).Source
	if type(src) == "string" and src:find("%.Position%s*=%s*Vector3") then
		table.insert(positionAssigns, label)
	end
end
if shared then
	for _, name in ipairs({ "Blades", "Combat", "SystemWindow", "CheatMenu" }) do
		local m = shared:FindFirstChild(name)
		if m then
			scanSource(m, name)
		end
	end
end
if serverFolder then
	for _, name in ipairs({ "DataStore", "WaveSpawner", "CheatHandler", "ShadowBladeServer" }) do
		local m = serverFolder:FindFirstChild(name)
		if m then
			scanSource(m, name)
		end
	end
end
if controller then
	scanSource(controller, "PlayerController")
end
check("no .Position assignments in embedded sources", #positionAssigns == 0)
if #positionAssigns > 0 then
	note("position assignments in: " .. table.concat(positionAssigns, ", "))
end

-- ---------- enemy template ----------

local template = serverStorage:FindFirstChild("EnemyTemplate")
check("EnemyTemplate in ServerStorage", template ~= nil)
if template then
	local bodyPart = template:FindFirstChild("Body")
	check("EnemyTemplate has Body part", bodyPart ~= nil)
	check("EnemyTemplate PrimaryPart is Body", template.PrimaryPart == bodyPart)
	if bodyPart then
		check("EnemyTemplate Body is anchored", (bodyPart :: any).Anchored == true)
		check("EnemyTemplate Body has PointLight", bodyPart:FindFirstChildOfClass("PointLight") ~= nil)
		local hb = bodyPart:FindFirstChild("HealthBar")
		check("EnemyTemplate Body has HealthBar BillboardGui", hb ~= nil)
		if hb then
			check("HealthBar has HealthFill", hb:FindFirstChild("HealthFill") ~= nil)
		end
	end
end

-- ---------- summary ----------

note(string.format("checks: %d, failures: %d", checks, failures))
print(string.format("checks: %d, failures: %d", checks, failures))
fs.writeFile(DUMP_PATH, table.concat(dump, "\n") .. "\n")
print("dump written:", DUMP_PATH)
if failures > 0 then
	error("VERIFY FAILED: " .. failures .. " check(s) failed", 2)
end
print("VERIFY PASSED")
