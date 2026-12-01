-- build_anim_test.luau — Shadow Blade animation-test place (Moon Animator path).
-- Local build only — NOT published, nothing flipped public.
-- Builds a standalone place from a FRESH DataModel (no donor needed):
--   * Baseplate (top y = 0) + SpawnLocation + bright daylight lighting.
--   * Workspace/AnimRig: a complete R15 dummy rig (15 body parts +
--     HumanoidRootPart, Humanoid RigType R15 + Animator, 15 Motor6Ds
--     with canonical R15 C0/C1), all parts anchored so it never
--     topples while posing. Faces +Z (toward the default camera).
--   * The Rusted Blade in the RIGHT hand: Handle + Guard + Blade +
--     Pommel, welded to the Handle, attached to RightHand by a
--     Motor6D named "RightGrip" so it follows the hand in Moon
--     Animator (and appears as an animatable joint there).
--
-- Every part is placed via CFrame ONLY (Lune 0.11.1 silently drops
-- BasePart.Position on serialize). Part CFrames are computed from
-- the rig root CFrame so the whole rig rotates as one unit; joint
-- C0/C1 are the canonical R15 values and are verified numerically
-- by tools in this folder (verify_anim_test.luau).
--
-- Proportions (rig-local, relative to the root/LowerTorso centre):
--   root centre y = 3.5, HipHeight = 2.5, feet (1 tall) rest on y = 0.
--   Head centre +3.1, UpperTorso +1.5, hands -0.5, feet -3.0.
--   (Deliberately self-consistent: C0/C1 and part CFrames satisfy
--   Part1 = Part0 * C0 * C1^-1 for every joint. These are NOT
--   claimed to be Roblox's exact default avatar numbers — the
--   Blender control rig uses the same spec, and Studio's Rig
--   Builder remains the reference if a mismatch ever shows.)
--
-- Usage (from ~): lune run workspace/roblox-pilot/experiences/
--   shadow-blade-roblox/animations/moon-animator/build_anim_test.luau
-- Output: animations/moon-animator/shadow_blade_anim_test.rbxl

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local Color3 = roblox.Color3
local CFrame = roblox.CFrame
local Enum = roblox.Enum

local ROOT = "workspace/roblox-pilot/experiences/shadow-blade-roblox"
local OUT = ROOT .. "/animations/moon-animator/shadow_blade_anim_test.rbxl"

local function fail(msg)
	error("BUILD FAILED: " .. msg, 2)
end

-- ---------- fresh place ----------

local game = Instance.new("DataModel")
local workspace = game:GetService("Workspace")
local lighting = game:GetService("Lighting")
local playersService = game:GetService("Players")
pcall(function()
	playersService.MaxPlayers = 4
end)
pcall(function()
	playersService.RespawnTime = 3
end)

-- ---------- scene: baseplate, facing marker, spawn, lighting ----------

local sceneCount = 0
local function addScenePart(name, size, cf, color, material, shape)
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
	p.Parent = workspace
	sceneCount += 1
	return p
end

-- Baseplate: 60 x 60, top at y = 0.
addScenePart(
	"AnimBaseplate",
	Vector3.new(60, 1, 60),
	CFrame.new(0, -0.5, 0),
	Color3.fromRGB(110, 110, 108),
	Enum.Material.Slate
)
-- Facing marker: thin gold strip on the floor in front of the rig
-- (the rig faces +Z; stand on the +Z side to see its face).
addScenePart(
	"FacingMarker",
	Vector3.new(1, 0.1, 3),
	CFrame.new(0, 0.05, 3.5),
	Color3.fromRGB(200, 160, 60),
	Enum.Material.Neon
)

local spawn = Instance.new("SpawnLocation")
spawn.Name = "AnimTestSpawn"
spawn.Size = Vector3.new(6, 1, 6)
spawn.CFrame = CFrame.new(12, 0.5, 12)
spawn.Color = Color3.fromRGB(64, 64, 76)
spawn.Material = Enum.Material.SmoothPlastic
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.TopSurface = Enum.SurfaceType.Smooth
spawn.BottomSurface = Enum.SurfaceType.Smooth
spawn.Parent = workspace
sceneCount += 1

-- Bright neutral daylight: animation work wants to SEE the rig.
lighting.ClockTime = 14
lighting.Brightness = 3
lighting.Ambient = Color3.fromRGB(150, 150, 150)
lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 150)
lighting.GlobalShadows = true

-- ---------- R15 rig ----------

-- Root CFrame: centre y = 3.5, rotated 180 deg about Y so the rig
-- faces +Z (toward the default camera). All part CFrames are
-- rigCF * local offset, so the rig rotates as one unit.
local rigCF = CFrame.new(0, 3.5, 0) * CFrame.Angles(0, math.pi, 0)
local function rigPart(name, size, localOffset, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = rigCF * CFrame.new(localOffset.X, localOffset.Y, localOffset.Z)
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local skin = Color3.fromRGB(245, 205, 165)
local shirt = Color3.fromRGB(60, 60, 70)
local pants = Color3.fromRGB(40, 40, 50)

local rig = Instance.new("Model")
rig.Name = "AnimRig"
rig.Parent = workspace

local parts = {}
local function addRigPart(name, size, lx, ly, lz, color, material)
	local p = rigPart(name, size, Vector3.new(lx, ly, lz), color, material)
	p.Parent = rig
	parts[name] = p
	return p
end

-- 16 body parts. Local offsets are relative to the root centre.
addRigPart("HumanoidRootPart", Vector3.new(2, 2, 1), 0, 0, 0, shirt)
addRigPart("Head", Vector3.new(1.2, 1.2, 1.2), 0, 3.1, 0, skin)
addRigPart("UpperTorso", Vector3.new(2, 2, 1), 0, 1.5, 0, shirt)
addRigPart("LowerTorso", Vector3.new(2, 1, 1), 0, 0, 0, shirt)
addRigPart("LeftUpperArm", Vector3.new(1, 1, 1), -1, 1.5, 0, shirt)
addRigPart("RightUpperArm", Vector3.new(1, 1, 1), 1, 1.5, 0, shirt)
addRigPart("LeftLowerArm", Vector3.new(1, 1, 1), -1, 0.5, 0, skin)
addRigPart("RightLowerArm", Vector3.new(1, 1, 1), 1, 0.5, 0, skin)
addRigPart("LeftHand", Vector3.new(1, 1, 1), -1, -0.5, 0, skin)
addRigPart("RightHand", Vector3.new(1, 1, 1), 1, -0.5, 0, skin)
addRigPart("LeftUpperLeg", Vector3.new(1, 1, 1), -0.5, -1, 0, pants)
addRigPart("RightUpperLeg", Vector3.new(1, 1, 1), 0.5, -1, 0, pants)
addRigPart("LeftLowerLeg", Vector3.new(1, 1, 1), -0.5, -2, 0, pants)
addRigPart("RightLowerLeg", Vector3.new(1, 1, 1), 0.5, -2, 0, pants)
addRigPart("LeftFoot", Vector3.new(1, 1, 1), -0.5, -3, 0, pants)
addRigPart("RightFoot", Vector3.new(1, 1, 1), 0.5, -3, 0, pants)

rig.PrimaryPart = parts.HumanoidRootPart

local humanoid = Instance.new("Humanoid")
humanoid.Name = "Humanoid"
humanoid.RigType = Enum.HumanoidRigType.R15
humanoid.HipHeight = 2.5
humanoid.Health = 100
humanoid.MaxHealth = 100
humanoid.WalkSpeed = 0
humanoid.Parent = rig

local animator = Instance.new("Animator")
animator.Parent = humanoid

local bodyColors = Instance.new("BodyColors")
bodyColors.HeadColor3 = skin
bodyColors.TorsoColor3 = shirt
bodyColors.LeftArmColor3 = shirt
bodyColors.RightArmColor3 = shirt
bodyColors.LeftLegColor3 = pants
bodyColors.RightLegColor3 = pants
bodyColors.Parent = rig

-- Face on the front of the head (local -Z face; the rig rotation
-- puts it on the world +Z side, facing the camera).
local face = Instance.new("Decal")
face.Name = "Face"
face.Texture = "rbxasset://textures/face.png"
face.Face = Enum.NormalId.Front
face.Parent = parts.Head

-- ---------- Motor6Ds (canonical R15 C0/C1) ----------

local ID = CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
local ROOT_C = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local jointCount = 0
local function addJoint(name, part0Name, part1Name, c0, c1)
	local j = Instance.new("Motor6D")
	j.Name = name
	j.Part0 = parts[part0Name]
	j.Part1 = parts[part1Name]
	j.C0 = c0
	j.C1 = c1
	j.Parent = parts[part0Name]
	jointCount += 1
	return j
end

addJoint("Root", "HumanoidRootPart", "LowerTorso", ROOT_C, ROOT_C)
addJoint("Waist", "LowerTorso", "UpperTorso", CFrame.new(0, 0.5, 0), CFrame.new(0, -1, 0))
addJoint("Neck", "UpperTorso", "Head", CFrame.new(0, 1, 0), CFrame.new(0, -0.6, 0))
addJoint("LeftShoulder", "UpperTorso", "LeftUpperArm", CFrame.new(-1, 0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("RightShoulder", "UpperTorso", "RightUpperArm", CFrame.new(1, 0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("LeftElbow", "LeftUpperArm", "LeftLowerArm", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("RightElbow", "RightUpperArm", "RightLowerArm", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("LeftWrist", "LeftLowerArm", "LeftHand", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("RightWrist", "RightLowerArm", "RightHand", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("LeftHip", "LowerTorso", "LeftUpperLeg", CFrame.new(-0.5, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("RightHip", "LowerTorso", "RightUpperLeg", CFrame.new(0.5, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("LeftKnee", "LeftUpperLeg", "LeftLowerLeg", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("RightKnee", "RightUpperLeg", "RightLowerLeg", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("LeftAnkle", "LeftLowerLeg", "LeftFoot", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
addJoint("RightAnkle", "RightLowerLeg", "RightFoot", CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))

-- ---------- Rusted Blade (right hand) ----------
-- Colours from src/Blades.luau RUSTED_BLADE (130,120,105).
-- Local layout (rig-local frame, forward = -Z): grip in the fist,
-- blade angled 15 deg down-forward so the idle pose already reads
-- as "sword held at the right side, blade angled down-forward".

local sword = Instance.new("Model")
sword.Name = "RustedBlade"
sword.Parent = rig

local rustBlade = Color3.fromRGB(130, 120, 105)
local rustDark = Color3.fromRGB(100, 90, 70)
local gripWood = Color3.fromRGB(90, 60, 35)

local function swordPart(name, size, lx, ly, lz, color, material, tiltDeg, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	local cf = rigCF * CFrame.new(lx, ly, lz)
	if tiltDeg then
		cf = cf * CFrame.Angles(math.rad(tiltDeg), 0, 0)
	end
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = sword
	return p
end

local handle = swordPart("Handle", Vector3.new(0.35, 1.1, 0.35), 1, -0.6, 0, gripWood, Enum.Material.Wood)
local guard = swordPart("Guard", Vector3.new(1, 0.18, 0.5), 1, -1.2, -0.05, rustDark, Enum.Material.Metal)
local blade = swordPart("Blade", Vector3.new(0.5, 2.2, 0.14), 1, -2.363, -0.335, rustBlade, Enum.Material.Metal, 15)
local pommel = swordPart("Pommel", Vector3.new(0.4, 0.4, 0.4), 1, 0.05, 0, rustDark, Enum.Material.Metal, nil, Enum.PartType.Ball)

-- Weld the blade assembly to the Handle (C1 identity).
local function weldToHandle(name, part)
	local w = Instance.new("Weld")
	w.Name = name
	w.Part0 = handle
	w.Part1 = part
	w.C0 = handle.CFrame:Inverse() * part.CFrame
	w.C1 = ID
	w.Parent = handle
	return w
end
weldToHandle("GuardWeld", guard)
weldToHandle("BladeWeld", blade)
weldToHandle("PommelWeld", pommel)

-- RightGrip Motor6D: Handle follows RightHand in Moon Animator.
local grip = Instance.new("Motor6D")
grip.Name = "RightGrip"
grip.Part0 = parts.RightHand
grip.Part1 = handle
grip.C0 = parts.RightHand.CFrame:Inverse() * handle.CFrame
grip.C1 = ID
grip.Parent = parts.RightHand
jointCount += 1

-- ---------- serialize ----------

print("scene parts:", sceneCount)
print("rig parts: 16, joints:", jointCount, "(15 body + RightGrip)")
print("sword parts: 4 (Handle, Guard, Blade, Pommel)")
fs.writeFile(OUT, roblox.serializePlace(game))
print("wrote", OUT)
