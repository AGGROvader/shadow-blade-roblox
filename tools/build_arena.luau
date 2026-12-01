-- build_arena.luau — Shadow Blade v0.3 arena + game systems build.
-- Local build only — NOT published, nothing flipped public.
-- Loads the dungeon donor place read-only, strips every container,
-- and rebuilds it as the Shadow Blade arena with all v0.3 systems
-- embedded. Every part is placed via CFrame ONLY (Lune 0.11.1
-- silently drops BasePart.Position on serialize).
--
-- Arena layout (centre 0,0; portrait-tall fight space):
--   * Floor: one stone plate, x -60..60, z -80..80, top at y = 1.
--     Centre medallion + cobble path from the spawn to the centre.
--   * Walls: 4 stone walls, 12 high, enclosing the bounds.
--   * Corner pillars, 8 torches (post + neon flame + PointLight),
--     4 wall banners, "SHADOW BLADE" sign on the south wall.
--   * Spawn: one Neutral SpawnLocation at (0, 1.5, 65), facing
--     north into the arena. Enemy pads at the north end (z -70).
--   * Lighting: dusk dungeon — ClockTime 17, warm torch ambient,
--     Atmosphere haze. Medieval stage-1 look (DESIGN.md).
--
-- Embedded systems (sources read from src/, single source of truth):
--   ReplicatedStorage/ShadowBlade: Blades, Combat, SystemWindow,
--     CheatMenu (ModuleScripts) + Remotes (AttackPressed,
--     DamageNumber, WaveStarted, WaveCleared, CheatAction,
--     CheatState).
--   ServerScriptService/ShadowBlade: DataStore, WaveSpawner,
--     CheatHandler (ModuleScripts) + ShadowBladeServer (Script,
--     bootstrap).
--   StarterPlayerScripts: PlayerController (LocalScript).
--   ServerStorage: EnemyTemplate (shadow-blob enemy model).

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local Color3 = roblox.Color3
local UDim2 = roblox.UDim2
local UDim = roblox.UDim
local CFrame = roblox.CFrame
local Enum = roblox.Enum
local Font = roblox.Font

local ROOT = "workspace/roblox-pilot/experiences/shadow-blade-roblox"
local INPUT_PATH = "workspace/user/files/dungeon_dispo.rbxl"
local OUTPUT_PATH = ROOT .. "/build/shadow_blade_v0.3.rbxl"

local function fail(msg)
	error("BUILD FAILED: " .. msg, 2)
end

local function checkSyntax(src, label)
	local ok, err = pcall(function()
		luau.load(src)
	end)
	if not ok then
		fail("syntax check failed for " .. label .. ": " .. tostring(err))
	end
	print("syntax ok:", label)
end

local function readSrc(name)
	return fs.readFile(ROOT .. "/src/" .. name)
end

-- ---------- syntax-check + read every embedded source ----------

local bladesSrc = readSrc("Blades.luau")
local combatSrc = readSrc("Combat.luau")
local systemWindowSrc = readSrc("SystemWindow.luau")
local cheatMenuSrc = readSrc("CheatMenu.luau")
local playerControllerSrc = readSrc("PlayerController.luau")
local serverBootstrapSrc = readSrc("ServerBootstrap.luau")
local dataStoreSrc = readSrc("DataStore.luau")
local waveSpawnerSrc = readSrc("WaveSpawner.luau")
local cheatHandlerSrc = readSrc("CheatHandler.luau")
checkSyntax(bladesSrc, "Blades")
checkSyntax(combatSrc, "Combat")
checkSyntax(systemWindowSrc, "SystemWindow")
checkSyntax(cheatMenuSrc, "CheatMenu")
checkSyntax(playerControllerSrc, "PlayerController")
checkSyntax(serverBootstrapSrc, "ServerBootstrap")
checkSyntax(dataStoreSrc, "DataStore")
checkSyntax(waveSpawnerSrc, "WaveSpawner")
checkSyntax(cheatHandlerSrc, "CheatHandler")

-- CFrame-only rule: no 3D ".Position = Vector3..." assignments in
-- our own sources. (GuiObject .Position = UDim2 is fine — the Lune
-- drop rule only eats BasePart.Position.)
for label, src in pairs({
	Blades = bladesSrc,
	Combat = combatSrc,
	SystemWindow = systemWindowSrc,
	CheatMenu = cheatMenuSrc,
	PlayerController = playerControllerSrc,
	ServerBootstrap = serverBootstrapSrc,
	DataStore = dataStoreSrc,
	WaveSpawner = waveSpawnerSrc,
	CheatHandler = cheatHandlerSrc,
}) do
	if src:find("%.Position%s*=%s*Vector3") then
		fail("CFrame-only violation in " .. label .. ": found a .Position = Vector3 assignment")
	end
end
print("CFrame-only check ok: no .Position = Vector3 assignments in src/")

-- ---------- load the donor and strip it ----------

local game = roblox.deserializePlace(fs.readFile(INPUT_PATH))
local workspace = game:GetService("Workspace")
local lighting = game:GetService("Lighting")
local replicatedStorage = game:GetService("ReplicatedStorage")
local serverStorage = game:GetService("ServerStorage")
local serverScriptService = game:GetService("ServerScriptService")
local starterGui = game:GetService("StarterGui")
local starterPack = game:GetService("StarterPack")
local starterPlayer = game:GetService("StarterPlayer")
local playersService = game:GetService("Players")

local function clearChildren(inst)
	for _, child in ipairs(inst:GetChildren()) do
		child:Destroy()
	end
end

for _, child in ipairs(workspace:GetChildren()) do
	if child.ClassName ~= "Terrain" then
		child:Destroy()
	end
end
clearChildren(lighting)
clearChildren(replicatedStorage)
clearChildren(serverStorage)
clearChildren(serverScriptService)
clearChildren(starterGui)
clearChildren(starterPack)
local starterPlayerScripts = starterPlayer:FindFirstChild("StarterPlayerScripts")
local starterCharacterScripts = starterPlayer:FindFirstChild("StarterCharacterScripts")
if starterPlayerScripts then
	clearChildren(starterPlayerScripts)
end
if starterCharacterScripts then
	clearChildren(starterCharacterScripts)
end

pcall(function()
	playersService.MaxPlayers = 12
end)
pcall(function()
	playersService.RespawnTime = 3
end)

-- ---------- arena ----------

local model = Instance.new("Model")
model.Name = "ShadowBladeArena"
model.Parent = workspace

local partCount = 0
local function addPart(name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	partCount += 1
	return p
end

local stone = Color3.fromRGB(120, 116, 108)
local stoneDark = Color3.fromRGB(88, 84, 78)
local stoneLight = Color3.fromRGB(150, 146, 138)
local cobble = Color3.fromRGB(105, 100, 92)
local woodDark = Color3.fromRGB(90, 60, 35)
local crimson = Color3.fromRGB(150, 30, 35)
local gold = Color3.fromRGB(200, 160, 60)
local flameOrange = Color3.fromRGB(255, 170, 60)
local padRed = Color3.fromRGB(90, 30, 35)

-- Floor plate: x -60..60, z -80..80, top at y = 1.
addPart("ArenaFloor", Vector3.new(120, 1, 160), CFrame.new(0, 0.5, 0), stone, Enum.Material.Cobblestone)
-- Centre medallion (thin inlay, top y = 1.3).
addPart("ArenaMedallion", Vector3.new(16, 0.3, 16), CFrame.new(0, 1.15, 0), stoneDark, Enum.Material.Slate)
-- Cobble path from the spawn (z 65) to the centre.
addPart("ArenaSpawnPath", Vector3.new(10, 0.3, 65), CFrame.new(0, 1.15, 32.5), cobble, Enum.Material.Cobblestone)

-- Walls: 12 high (y 1..13), 2 thick, enclosing x -60..60, z -80..80.
addPart("ArenaWallNorth", Vector3.new(120, 12, 2), CFrame.new(0, 7, -80), stoneLight, Enum.Material.Slate)
addPart("ArenaWallSouth", Vector3.new(120, 12, 2), CFrame.new(0, 7, 80), stoneLight, Enum.Material.Slate)
addPart("ArenaWallEast", Vector3.new(2, 12, 160), CFrame.new(60, 7, 0), stoneLight, Enum.Material.Slate)
addPart("ArenaWallWest", Vector3.new(2, 12, 160), CFrame.new(-60, 7, 0), stoneLight, Enum.Material.Slate)

-- Corner pillars (4x16x4, y 1..17).
for _, corner in ipairs({ { 58, 78 }, { -58, 78 }, { 58, -78 }, { -58, -78 } }) do
	addPart(
		"ArenaPillar_" .. tostring(corner[1]) .. "_" .. tostring(corner[2]),
		Vector3.new(4, 16, 4),
		CFrame.new(corner[1], 9, corner[2]),
		stoneDark,
		Enum.Material.Slate
	)
end

-- Torches: post + neon flame + PointLight, inside the walls, clear
-- of the spawn path and the enemy pads.
local torchSpots = {
	{ 57, -40 }, { 57, 0 }, { 57, 40 },
	{ -57, -40 }, { -57, 0 }, { -57, 40 },
	{ -30, -77 }, { 30, -77 },
}
for i, spot in ipairs(torchSpots) do
	local tx, tz = spot[1], spot[2]
	addPart("ArenaTorchPost" .. i, Vector3.new(1, 6, 1), CFrame.new(tx, 4, tz), woodDark, Enum.Material.Wood)
	local flame = addPart(
		"ArenaTorchFlame" .. i,
		Vector3.new(1.5, 1.5, 1.5),
		CFrame.new(tx, 7.75, tz),
		flameOrange,
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Name = "TorchLight"
	light.Color = flameOrange
	light.Range = 24
	light.Brightness = 2
	light.Parent = flame
end

-- Banners on the north and south walls (cloth + gold bar each).
local bannerSpots = {
	{ -30, -78.8 }, { 30, -78.8 }, { -30, 78.8 }, { 30, 78.8 },
}
for i, spot in ipairs(bannerSpots) do
	local bx, bz = spot[1], spot[2]
	addPart("ArenaBannerCloth" .. i, Vector3.new(6, 10, 0.5), CFrame.new(bx, 6, bz), crimson, Enum.Material.Fabric)
	addPart("ArenaBannerBar" .. i, Vector3.new(6, 1, 1), CFrame.new(bx, 11.5, bz), gold, Enum.Material.Metal)
end

-- Enemy spawn pads, north end (z -70). Visual markers only — the
-- spawner places enemies by pad coordinates, not by these parts.
for i, px in ipairs({ -45, -15, 15, 45 }) do
	addPart("ArenaEnemyPad" .. i, Vector3.new(6, 0.5, 6), CFrame.new(px, 1.25, -70), padRed, Enum.Material.Slate)
end

-- Spawn point: south end, facing north into the arena.
local spawn = Instance.new("SpawnLocation")
spawn.Name = "ShadowBladeSpawn"
spawn.Size = Vector3.new(6, 1, 6)
spawn.CFrame = CFrame.new(0, 1.5, 65) * CFrame.Angles(0, math.pi, 0)
spawn.Color = Color3.fromRGB(64, 64, 76)
spawn.Material = Enum.Material.SmoothPlastic
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.TopSurface = Enum.SurfaceType.Smooth
spawn.BottomSurface = Enum.SurfaceType.Smooth
spawn.Parent = model
partCount += 1

-- "SHADOW BLADE" sign on the south wall, readable from the arena.
local sign = addPart("ArenaSign", Vector3.new(36, 6, 0.6), CFrame.new(0, 10, 78.8), stoneDark, Enum.Material.SmoothPlastic)
for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui" .. tostring(face)
	gui.Face = face
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Name = "SignText"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	label.TextSize = 40
	label.TextWrapped = true
	label.Text = "SHADOW BLADE"
	label.TextColor3 = Color3.fromRGB(245, 242, 235)
	label.Parent = gui
end

-- ---------- lighting (dusk dungeon, medieval stage 1) ----------

lighting.ClockTime = 17
lighting.Brightness = 2
lighting.Ambient = Color3.fromRGB(70, 60, 55)
lighting.OutdoorAmbient = Color3.fromRGB(90, 75, 65)
lighting.GlobalShadows = true
local atmosphere = Instance.new("Atmosphere")
atmosphere.Name = "DungeonAtmosphere"
atmosphere.Density = 0.25
atmosphere.Offset = 0
atmosphere.Color = Color3.fromRGB(200, 160, 110)
atmosphere.Decay = Color3.fromRGB(110, 80, 60)
atmosphere.Glare = 0.2
atmosphere.Haze = 0.5
atmosphere.Parent = lighting

-- ---------- enemy template (ServerStorage) ----------

local enemyTemplate = Instance.new("Model")
enemyTemplate.Name = "EnemyTemplate"
local body = Instance.new("Part")
body.Name = "Body"
body.Shape = Enum.PartType.Ball
body.Size = Vector3.new(4, 4, 4)
body.CFrame = CFrame.new(0, 3, -70)
body.Color = Color3.fromRGB(60, 60, 70)
body.Material = Enum.Material.SmoothPlastic
body.Anchored = true
body.CanCollide = false
body.CanTouch = false
body.CanQuery = false
body.TopSurface = Enum.SurfaceType.Smooth
body.BottomSurface = Enum.SurfaceType.Smooth
body.Parent = enemyTemplate
enemyTemplate.PrimaryPart = body
local glow = Instance.new("PointLight")
glow.Name = "EnemyGlow"
glow.Color = Color3.fromRGB(160, 255, 120)
glow.Range = 8
glow.Brightness = 1.5
glow.Parent = body
local healthBar = Instance.new("BillboardGui")
healthBar.Name = "HealthBar"
healthBar.Size = UDim2.new(0, 60, 0, 8)
healthBar.StudsOffset = Vector3.new(0, 2.5, 0)
healthBar.AlwaysOnTop = true
healthBar.Parent = body
local barBack = Instance.new("Frame")
barBack.Name = "HealthBack"
barBack.Size = UDim2.new(1, 0, 1, 0)
barBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
barBack.BorderSizePixel = 0
barBack.ZIndex = 1
barBack.Parent = healthBar
local barFill = Instance.new("Frame")
barFill.Name = "HealthFill"
barFill.Size = UDim2.new(1, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
barFill.BorderSizePixel = 0
barFill.ZIndex = 2
barFill.Parent = healthBar
enemyTemplate.Parent = serverStorage

-- ---------- embedded systems ----------

local shared = Instance.new("Folder")
shared.Name = "ShadowBlade"
shared.Parent = replicatedStorage

local function addModule(parent, name, src)
	local m = Instance.new("ModuleScript")
	m.Name = name
	m.Source = src
	m.Parent = parent
	return m
end

addModule(shared, "Blades", bladesSrc)
addModule(shared, "Combat", combatSrc)
addModule(shared, "SystemWindow", systemWindowSrc)
addModule(shared, "CheatMenu", cheatMenuSrc)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = shared
for _, remoteName in ipairs({ "AttackPressed", "DamageNumber", "WaveStarted", "WaveCleared", "CheatAction", "CheatState" }) do
	local r = Instance.new("RemoteEvent")
	r.Name = remoteName
	r.Parent = remotes
end

local serverFolder = Instance.new("Folder")
serverFolder.Name = "ShadowBlade"
serverFolder.Parent = serverScriptService
addModule(serverFolder, "DataStore", dataStoreSrc)
addModule(serverFolder, "WaveSpawner", waveSpawnerSrc)
addModule(serverFolder, "CheatHandler", cheatHandlerSrc)
local serverScript = Instance.new("Script")
serverScript.Name = "ShadowBladeServer"
serverScript.Source = serverBootstrapSrc
serverScript.Parent = serverFolder

local controller = Instance.new("LocalScript")
controller.Name = "PlayerController"
controller.Source = playerControllerSrc
controller.Parent = starterPlayerScripts

-- ---------- serialize ----------

print("arena parts:", partCount)
fs.writeFile(OUTPUT_PATH, roblox.serializePlace(game))
print("wrote", OUTPUT_PATH)
