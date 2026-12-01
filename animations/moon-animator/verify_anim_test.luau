-- verify_anim_test.luau — read animations/moon-animator/
-- shadow_blade_anim_test.rbxl back and verify the rig numerically.
-- Checks: rig completeness, part sizes/CFrames, Humanoid R15 +
-- Animator, all 16 Motor6Ds (Part0/Part1, canonical C0/C1, and the
-- joint equation Part1 = Part0 * C0 * C1^-1), sword attachment via
-- RightGrip, feet on the floor, scene + lighting. Fails loudly.
--
-- Usage (from ~): lune run workspace/roblox-pilot/experiences/
--   shadow-blade-roblox/animations/moon-animator/verify_anim_test.luau
-- Dump: animations/moon-animator/verify_anim_test_dump.txt

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local ROOT = "workspace/roblox-pilot/experiences/shadow-blade-roblox"
local BUILD_PATH = ROOT .. "/animations/moon-animator/shadow_blade_anim_test.rbxl"
local DUMP_PATH = ROOT .. "/animations/moon-animator/verify_anim_test_dump.txt"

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

local function cfApprox(a, b, eps)
	local ax, ay, az, ar11, ar12, ar13, ar21, ar22, ar23, ar31, ar32, ar33 = a:GetComponents()
	local bx, by, bz, br11, br12, br13, br21, br22, br23, br31, br32, br33 = b:GetComponents()
	return approx(ax, bx, eps)
		and approx(ay, by, eps)
		and approx(az, bz, eps)
		and approx(ar11, br11, eps)
		and approx(ar12, br12, eps)
		and approx(ar13, br13, eps)
		and approx(ar21, br21, eps)
		and approx(ar22, br22, eps)
		and approx(ar23, br23, eps)
		and approx(ar31, br31, eps)
		and approx(ar32, br32, eps)
		and approx(ar33, br33, eps)
end

local game = roblox.deserializePlace(fs.readFile(BUILD_PATH))
local workspace = game:GetService("Workspace")
local lighting = game:GetService("Lighting")

-- ---------- rig present ----------
local rig = workspace:FindFirstChild("AnimRig")
check("AnimRig model present in Workspace", rig ~= nil)
if not rig then
	error("VERIFY FAILED: no AnimRig", 2)
end
check("AnimRig PrimaryPart is HumanoidRootPart", rig.PrimaryPart ~= nil and rig.PrimaryPart.Name == "HumanoidRootPart")

-- ---------- expected part CFrames (same math as the build) ----------
local rigCF = CFrame.new(0, 3.5, 0) * CFrame.Angles(0, math.pi, 0)
local function expectedCF(lx, ly, lz)
	return rigCF * CFrame.new(lx, ly, lz)
end

local expectedParts = {
	HumanoidRootPart = { size = Vector3.new(2, 2, 1), cf = expectedCF(0, 0, 0) },
	Head = { size = Vector3.new(1.2, 1.2, 1.2), cf = expectedCF(0, 3.1, 0) },
	UpperTorso = { size = Vector3.new(2, 2, 1), cf = expectedCF(0, 1.5, 0) },
	LowerTorso = { size = Vector3.new(2, 1, 1), cf = expectedCF(0, 0, 0) },
	LeftUpperArm = { size = Vector3.new(1, 1, 1), cf = expectedCF(-1, 1.5, 0) },
	RightUpperArm = { size = Vector3.new(1, 1, 1), cf = expectedCF(1, 1.5, 0) },
	LeftLowerArm = { size = Vector3.new(1, 1, 1), cf = expectedCF(-1, 0.5, 0) },
	RightLowerArm = { size = Vector3.new(1, 1, 1), cf = expectedCF(1, 0.5, 0) },
	LeftHand = { size = Vector3.new(1, 1, 1), cf = expectedCF(-1, -0.5, 0) },
	RightHand = { size = Vector3.new(1, 1, 1), cf = expectedCF(1, -0.5, 0) },
	LeftUpperLeg = { size = Vector3.new(1, 1, 1), cf = expectedCF(-0.5, -1, 0) },
	RightUpperLeg = { size = Vector3.new(1, 1, 1), cf = expectedCF(0.5, -1, 0) },
	LeftLowerLeg = { size = Vector3.new(1, 1, 1), cf = expectedCF(-0.5, -2, 0) },
	RightLowerLeg = { size = Vector3.new(1, 1, 1), cf = expectedCF(0.5, -2, 0) },
	LeftFoot = { size = Vector3.new(1, 1, 1), cf = expectedCF(-0.5, -3, 0) },
	RightFoot = { size = Vector3.new(1, 1, 1), cf = expectedCF(0.5, -3, 0) },
}

local rigParts = {}
for _, inst in ipairs(rig:GetDescendants()) do
	if inst:IsA("BasePart") and inst.Parent == rig then
		rigParts[inst.Name] = inst
	end
end
local rigPartCount = 0
for _ in pairs(rigParts) do
	rigPartCount += 1
end
note("rig body parts: " .. rigPartCount)
check("rig has exactly 16 body parts", rigPartCount == 16)

local allPartsOk = true
for name, exp in pairs(expectedParts) do
	local p = rigParts[name]
	if not p then
		allPartsOk = false
		check("part present: " .. name, false)
	else
		local sizeOk = approx(p.Size.X, exp.size.X, 0.002)
			and approx(p.Size.Y, exp.size.Y, 0.002)
			and approx(p.Size.Z, exp.size.Z, 0.002)
		local cfOk = cfApprox(p.CFrame, exp.cf, 0.002)
		if not (sizeOk and cfOk) then
			allPartsOk = false
		end
		check("part " .. name .. " size + CFrame", sizeOk and cfOk)
		check("part " .. name .. " anchored", p.Anchored == true)
	end
end
note("all rig part sizes/CFrames match build math: " .. tostring(allPartsOk))

-- ---------- Humanoid / Animator ----------
local humanoid = rig:FindFirstChild("Humanoid")
check("Humanoid present", humanoid ~= nil)
if humanoid then
	check("Humanoid RigType is R15", tostring((humanoid :: any).RigType) == "Enum.HumanoidRigType.R15")
	check("Humanoid HipHeight is 2.5", approx((humanoid :: any).HipHeight, 2.5))
	check("Animator present in Humanoid", humanoid:FindFirstChild("Animator") ~= nil)
end
check("BodyColors present", rig:FindFirstChild("BodyColors") ~= nil)
local head = rigParts.Head
check("Face decal on Head", head ~= nil and head:FindFirstChild("Face") ~= nil)

-- ---------- Motor6Ds ----------
local joints = {}
for _, inst in ipairs(rig:GetDescendants()) do
	if inst:IsA("Motor6D") then
		joints[inst.Name] = inst
	end
end
local jointCount = 0
for _ in pairs(joints) do
	jointCount += 1
end
note("Motor6Ds: " .. jointCount)
check("16 Motor6Ds (15 body + RightGrip)", jointCount == 16)

local expectedJoints = {
	Root = { "HumanoidRootPart", "LowerTorso" },
	Waist = { "LowerTorso", "UpperTorso" },
	Neck = { "UpperTorso", "Head" },
	LeftShoulder = { "UpperTorso", "LeftUpperArm" },
	RightShoulder = { "UpperTorso", "RightUpperArm" },
	LeftElbow = { "LeftUpperArm", "LeftLowerArm" },
	RightElbow = { "RightUpperArm", "RightLowerArm" },
	LeftWrist = { "LeftLowerArm", "LeftHand" },
	RightWrist = { "RightLowerArm", "RightHand" },
	LeftHip = { "LowerTorso", "LeftUpperLeg" },
	RightHip = { "LowerTorso", "RightUpperLeg" },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg" },
	RightKnee = { "RightUpperLeg", "RightLowerLeg" },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot" },
	RightAnkle = { "RightLowerLeg", "RightFoot" },
	RightGrip = { "RightHand", "Handle" },
}

local jointsOk = true
for name, ends in pairs(expectedJoints) do
	local j = joints[name]
	if not j then
		jointsOk = false
		check("joint present: " .. name, false)
	else
		local endsOk = j.Part0 ~= nil and j.Part1 ~= nil and j.Part0.Name == ends[1] and j.Part1.Name == ends[2]
		-- Joint equation: Part1.CFrame == Part0.CFrame * C0 * C1^-1
		local want = (j.Part0 :: any).CFrame * j.C0 * j.C1:Inverse()
		local eqOk = cfApprox((j.Part1 :: any).CFrame, want, 0.002)
		if not (endsOk and eqOk) then
			jointsOk = false
		end
		check("joint " .. name .. " links " .. ends[1] .. "->" .. ends[2] .. " and satisfies C0/C1 equation", endsOk and eqOk)
	end
end
note("all joints link correctly and satisfy the joint equation: " .. tostring(jointsOk))

-- Canonical C0/C1 spot checks (the values Studio's R15 rig uses).
local function cfEq(a, b)
	return cfApprox(a, b, 0.001)
end
local rootJ = joints.Root
check(
	"Root C0/C1 are the R15 flip matrix",
	rootJ ~= nil
		and cfEq(rootJ.C0, CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))
		and cfEq(rootJ.C1, CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))
)
local waistJ = joints.Waist
check(
	"Waist C0/C1 canonical",
	waistJ ~= nil and cfEq(waistJ.C0, CFrame.new(0, 0.5, 0)) and cfEq(waistJ.C1, CFrame.new(0, -1, 0))
)
local neckJ = joints.Neck
check(
	"Neck C0/C1 canonical",
	neckJ ~= nil and cfEq(neckJ.C0, CFrame.new(0, 1, 0)) and cfEq(neckJ.C1, CFrame.new(0, -0.6, 0))
)

-- ---------- feet on the floor / nothing at origin ----------
local feetOk = true
for _, fname in ipairs({ "LeftFoot", "RightFoot" }) do
	local f = rigParts[fname]
	if not f then
		feetOk = false
	else
		local bottom = f.CFrame.Position.Y - f.Size.Y / 2
		if not approx(bottom, 0, 0.002) then
			feetOk = false
		end
		note(fname .. " bottom y = " .. tostring(bottom))
	end
end
check("both feet rest on y = 0", feetOk)

local atOrigin = 0
for _, inst in ipairs(workspace:GetDescendants()) do
	if inst:IsA("BasePart") then
		local p = inst.CFrame.Position
		if math.abs(p.X) < 0.001 and math.abs(p.Y) < 0.001 and math.abs(p.Z) < 0.001 then
			atOrigin += 1
		end
	end
end
check("zero parts at origin", atOrigin == 0)

-- ---------- sword ----------
local sword = rig:FindFirstChild("RustedBlade")
check("RustedBlade model present in rig", sword ~= nil)
if sword then
	for _, sname in ipairs({ "Handle", "Guard", "Blade", "Pommel" }) do
		check("sword part present: " .. sname, sword:FindFirstChild(sname) ~= nil)
	end
	local bladePart = sword:FindFirstChild("Blade")
	if bladePart then
		local c = (bladePart :: any).Color
		check(
			"blade colour matches Blades.luau Rusted Blade (130,120,105)",
			approx(c.R * 255, 130, 1) and approx(c.G * 255, 120, 1) and approx(c.B * 255, 105, 1)
		)
		-- Blade tip must stay above the floor: tip = centre - 1.1 * blade down axis.
		local down = bladePart.CFrame.UpVector * -1
		local tipY = bladePart.CFrame.Position.Y + down.Y * 1.1
		note("blade tip y = " .. tostring(tipY))
		check("blade tip above the floor", tipY > 0)
	end
	local handle = sword:FindFirstChild("Handle")
	if handle then
		for _, wname in ipairs({ "GuardWeld", "BladeWeld", "PommelWeld" }) do
			local w = handle:FindFirstChild(wname)
			check(
				"weld present on Handle: " .. wname,
				w ~= nil and (w :: any).Part0 ~= nil and (w :: any).Part0.Name == "Handle"
			)
		end
	end
	local grip = joints.RightGrip
	check("RightGrip Part1 is the Handle", grip ~= nil and grip.Part1 ~= nil and grip.Part1.Name == "Handle")
end

-- ---------- scene ----------
local base = workspace:FindFirstChild("AnimBaseplate")
check("baseplate present, top at y = 0", base ~= nil and approx(base.CFrame.Position.Y + base.Size.Y / 2, 0, 0.001))
local spawn = workspace:FindFirstChild("AnimTestSpawn")
check("spawn present and Neutral", spawn ~= nil and (spawn :: any).Neutral == true)
check("lighting ClockTime 14 (daylight)", approx(lighting.ClockTime, 14))
check("lighting Brightness 3", approx(lighting.Brightness, 3))

note("checks: " .. checks .. ", failures: " .. failures)
fs.writeFile(DUMP_PATH, table.concat(dump, "\n") .. "\n")
print("checks:", checks, "failures:", failures)
if failures > 0 then
	error("VERIFY FAILED: " .. failures .. " of " .. checks .. " checks failed", 2)
end
print("VERIFY PASSED")
