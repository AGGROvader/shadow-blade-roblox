-- PlayerController.luau — Shadow Blade player controller.
-- Client-side LocalScript (lives in StarterPlayerScripts).
-- Portrait, one-handed: virtual joystick under the left thumb,
-- one big ATTACK button under the right thumb, DODGE beside it.
-- No control sits in the top third of the screen.
--
-- ATTACK advances the 5-hit combo in Combat.luau (hits 1-3 slashes,
-- hit 4 launcher, hit 5 slam + the equipped blade's special). The
-- client runs the combo locally for immediate feedback; the server
-- runs its own copy and is authoritative for damage. Floating
-- damage numbers arrive from the server (DamageNumber remote) so
-- every client sees the same hit: white for normal hits, gold and
-- bigger for crits, with a screen shake on your own crits.
-- DODGE: 1.5s cooldown, brief speed burst.
-- Desktop: WASD move, Space/E attack, Shift dodge.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local shadowBlade = ReplicatedStorage:WaitForChild("ShadowBlade")
local Combat = require(shadowBlade:WaitForChild("Combat"))
local Blades = require(shadowBlade:WaitForChild("Blades"))
local SystemWindow = require(shadowBlade:WaitForChild("SystemWindow"))
local CheatMenu = require(shadowBlade:WaitForChild("CheatMenu"))
local remotes = shadowBlade:WaitForChild("Remotes")
local attackRemote = remotes:WaitForChild("AttackPressed")
local damageRemote = remotes:WaitForChild("DamageNumber")
local waveStartedRemote = remotes:WaitForChild("WaveStarted")
local waveClearedRemote = remotes:WaitForChild("WaveCleared")

local PlayerController = {}

PlayerController.DODGE_COOLDOWN = 1.5
PlayerController.DODGE_SPEED = 32
PlayerController.DODGE_TIME = 0.35
PlayerController.NORMAL_SPEED = 16

local comboState = Combat.newState()
local lastAttackAt = 0
local lastDodgeAt = -10
local dodgeUntil = 0
local moveKeys = { W = false, A = false, S = false, D = false }
local stickVector = Vector2.new(0, 0) -- x right, y down (up = negative)
local stickActive = false

local humanoid = nil
local character = nil
local hud = nil
local waveLabel = nil
local coinsLabel = nil
local comboLabel = nil
local hpBarFill = nil
local attackButton = nil
local dodgeButton = nil
local dodgeCooldownLabel = nil

-- ---------- helpers ----------

local function equippedBlade()
	local bladeId = player:GetAttribute("EquippedBladeId") or "rusted_blade"
	return Blades.getById(bladeId) or Blades.RUSTED_BLADE
end

local function playerLevel()
	return player:GetAttribute("Level") or 1
end

local function baseDamage()
	local blade = equippedBlade()
	local rarity = player:GetAttribute("EquippedRarity") or "Common"
	return Blades.damageAtLevel(blade, playerLevel(), rarity)
end

-- ---------- floating damage numbers ----------

local function spawnDamageNumber(position, text, isCrit, dealerUserId)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DamageNumber"
	billboard.Size = UDim2.new(0, 120, 0, 60)
	billboard.StudsOffset = Vector3.new(0, 1, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Adornee = nil
	-- Anchor the billboard to a throwaway part at the hit position.
	local anchor = Instance.new("Part")
	anchor.Name = "DamageAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = Workspace
	billboard.Adornee = anchor
	billboard.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	if isCrit then
		label.TextSize = 48
		label.TextColor3 = Color3.fromRGB(255, 214, 64) -- gold
	else
		label.TextSize = 30
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
	label.TextStrokeTransparency = 0.1
	label.Parent = billboard

	-- Rise and fade over 0.8s, then clean up.
	local rise = TweenService:Create(anchor, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(position + Vector3.new(0, 3, 0)),
	})
	local fade = TweenService:Create(label, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 })
	rise:Play()
	fade:Play()
	task.delay(0.85, function()
		anchor:Destroy()
	end)

	-- Screen shake on YOUR crits only.
	if isCrit and dealerUserId == player.UserId then
		local camera = Workspace.CurrentCamera
		if camera then
			local base = camera.CFrame
			task.spawn(function()
				for _ = 1, 5 do
					camera.CFrame = base * CFrame.new(math.random(-0.4, 0.4), math.random(-0.3, 0.3), 0)
					task.wait(0.03)
				end
				camera.CFrame = base
			end)
		end
	end
end

-- ---------- combat input ----------

local function doAttack()
	local now = os.clock()
	local blade = equippedBlade()
	local minInterval = (1 / blade.AttackSpeed) * 0.9
	if now - lastAttackAt < minInterval then
		return
	end
	lastAttackAt = now
	-- Local combo preview only: the server runs its own copy with
	-- the same cheat state and is authoritative for damage.
	local cheat = CheatMenu.getState()
	local result = Combat.attack(comboState, now, baseDamage(), playerLevel(), cheat.damageMult, cheat.oneHitKills)
	attackRemote:FireServer(result.hitNumber)
	if comboLabel then
		local names = { "SLASH", "SLASH", "SLASH", "LAUNCHER", "SLAM + " .. blade.Special }
		comboLabel.Text = "HIT " .. tostring(result.hitNumber) .. " — " .. names[result.hitNumber]
		comboLabel.TextTransparency = 0
		task.delay(0.9, function()
			comboLabel.TextTransparency = 1
		end)
	end
	-- Launcher / slam feel: a small forward hop on hits 4-5.
	if (result.hitNumber == 4 or result.hitNumber == 5) and humanoid and humanoid.Health > 0 then
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			root.AssemblyLinearVelocity = root.AssemblyLinearVelocity + root.CFrame.LookVector * 8 + Vector3.new(0, 6, 0)
		end
	end
end

local function doDodge()
	local now = os.clock()
	if now - lastDodgeAt < PlayerController.DODGE_COOLDOWN then
		return
	end
	lastDodgeAt = now
	dodgeUntil = now + PlayerController.DODGE_TIME
	if humanoid then
		humanoid.WalkSpeed = PlayerController.DODGE_SPEED
	end
	if dodgeButton then
		dodgeButton.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	end
end

-- ---------- HUD ----------

local function makeButton(parent, name, text, size, position, color, textSize)
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = color
	button.BackgroundTransparency = 0.15
	button.Font = Enum.Font.GothamBold
	button.TextSize = textSize
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Text = text
	button.AutoButtonColor = true
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.6
	stroke.Thickness = 2
	stroke.Parent = button
	return button
end

local function buildHud()
	local playerGui = player:WaitForChild("PlayerGui")
	hud = Instance.new("ScreenGui")
	hud.Name = "ShadowBladeHud"
	hud.ResetOnSpawn = false
	hud.IgnoreGuiInset = true
	hud.Parent = playerGui

	-- Top-centre status: wave counter + coins (top third holds
	-- status only, never controls).
	local status = Instance.new("Frame")
	status.Name = "Status"
	status.AnchorPoint = Vector2.new(0.5, 0)
	status.Position = UDim2.new(0.5, 0, 0, 12)
	status.Size = UDim2.new(0, 300, 0, 64)
	status.BackgroundTransparency = 1
	status.Parent = hud

	waveLabel = Instance.new("TextLabel")
	waveLabel.Name = "WaveLabel"
	waveLabel.Size = UDim2.new(1, 0, 0, 30)
	waveLabel.BackgroundTransparency = 1
	waveLabel.Font = Enum.Font.GothamBold
	waveLabel.TextSize = 24
	waveLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	waveLabel.TextStrokeTransparency = 0.2
	waveLabel.Text = "WAVE 1"
	waveLabel.Parent = status

	coinsLabel = Instance.new("TextLabel")
	coinsLabel.Name = "CoinsLabel"
	coinsLabel.Position = UDim2.new(0, 0, 0, 30)
	coinsLabel.Size = UDim2.new(1, 0, 0, 22)
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.Font = Enum.Font.Gotham
	coinsLabel.TextSize = 18
	coinsLabel.TextColor3 = Color3.fromRGB(255, 214, 64)
	coinsLabel.TextStrokeTransparency = 0.2
	coinsLabel.Text = "0 coins"
	coinsLabel.Parent = status

	-- HP bar, top-left under the status block.
	local hpBack = Instance.new("Frame")
	hpBack.Name = "HpBack"
	hpBack.AnchorPoint = Vector2.new(0, 0)
	hpBack.Position = UDim2.new(0, 12, 0, 84)
	hpBack.Size = UDim2.new(0, 160, 0, 14)
	hpBack.BackgroundColor3 = Color3.fromRGB(40, 10, 10)
	hpBack.BorderSizePixel = 0
	hpBack.Parent = hud
	hpBarFill = Instance.new("Frame")
	hpBarFill.Name = "HpFill"
	hpBarFill.Size = UDim2.new(1, 0, 1, 0)
	hpBarFill.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
	hpBarFill.BorderSizePixel = 0
	hpBarFill.Parent = hpBack

	-- Combo label, centre-bottom above the buttons.
	comboLabel = Instance.new("TextLabel")
	comboLabel.Name = "ComboLabel"
	comboLabel.AnchorPoint = Vector2.new(0.5, 1)
	comboLabel.Position = UDim2.new(0.5, 0, 1, -230)
	comboLabel.Size = UDim2.new(0, 320, 0, 30)
	comboLabel.BackgroundTransparency = 1
	comboLabel.Font = Enum.Font.GothamBold
	comboLabel.TextSize = 22
	comboLabel.TextColor3 = Color3.fromRGB(120, 200, 255)
	comboLabel.TextStrokeTransparency = 0.2
	comboLabel.TextTransparency = 1
	comboLabel.Text = ""
	comboLabel.Parent = hud

	-- Joystick base, bottom-left (left thumb).
	local stickBase = Instance.new("Frame")
	stickBase.Name = "JoystickBase"
	stickBase.AnchorPoint = Vector2.new(0.5, 0.5)
	stickBase.Position = UDim2.new(0.18, 0, 0.86, 0)
	stickBase.Size = UDim2.new(0, 120, 0, 120)
	stickBase.BackgroundColor3 = Color3.fromRGB(30, 40, 60)
	stickBase.BackgroundTransparency = 0.4
	stickBase.BorderSizePixel = 0
	stickBase.Parent = hud
	local stickCorner = Instance.new("UICorner")
	stickCorner.CornerRadius = UDim.new(1, 0)
	stickCorner.Parent = stickBase

	local stickKnob = Instance.new("Frame")
	stickKnob.Name = "JoystickKnob"
	stickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	stickKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
	stickKnob.Size = UDim2.new(0, 56, 0, 56)
	stickKnob.BackgroundColor3 = Color3.fromRGB(120, 200, 255)
	stickKnob.BackgroundTransparency = 0.2
	stickKnob.BorderSizePixel = 0
	stickKnob.Parent = stickBase
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = stickKnob

	local function updateStick(inputPos)
		local centre = stickBase.AbsolutePosition + stickBase.AbsoluteSize / 2
		local delta = (inputPos - centre) / (stickBase.AbsoluteSize.X / 2)
		if delta.Magnitude > 1 then
			delta = delta.Unit
		end
		stickVector = delta
		stickKnob.Position = UDim2.new(0.5, delta.X * 32, 0.5, delta.Y * 32)
	end

	stickBase.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			stickActive = true
			updateStick(input.Position)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if stickActive and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			updateStick(input.Position)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if stickActive and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			stickActive = false
			stickVector = Vector2.new(0, 0)
			stickKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
		end
	end)

	-- ATTACK, big, bottom-right (right thumb).
	attackButton = makeButton(hud, "AttackButton", "ATTACK", UDim2.new(0, 110, 0, 110), UDim2.new(0.84, 0, 0.86, 0), Color3.fromRGB(180, 40, 40), 20)
	attackButton.Activated:Connect(doAttack)

	-- DODGE, beside ATTACK.
	dodgeButton = makeButton(hud, "DodgeButton", "DODGE", UDim2.new(0, 76, 0, 76), UDim2.new(0.66, 0, 0.88, 0), Color3.fromRGB(40, 110, 200), 15)
	dodgeButton.Activated:Connect(doDodge)
	dodgeCooldownLabel = Instance.new("TextLabel")
	dodgeCooldownLabel.Name = "DodgeCooldown"
	dodgeCooldownLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	dodgeCooldownLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
	dodgeCooldownLabel.Size = UDim2.new(1, 0, 1, 0)
	dodgeCooldownLabel.BackgroundTransparency = 1
	dodgeCooldownLabel.Font = Enum.Font.GothamBold
	dodgeCooldownLabel.TextSize = 22
	dodgeCooldownLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	dodgeCooldownLabel.Text = ""
	dodgeCooldownLabel.Parent = dodgeButton

	-- Hidden testing menu: version label top-left, 10 taps to open.
	CheatMenu.init(hud)
end

-- ---------- character + input loops ----------

local function onCharacterAdded(newCharacter)
	character = newCharacter
	humanoid = newCharacter:WaitForChild("Humanoid")
	humanoid.WalkSpeed = PlayerController.NORMAL_SPEED
	humanoid.HealthChanged:Connect(function(health)
		if hpBarFill and humanoid then
			hpBarFill.Size = UDim2.new(math.max(0, health / humanoid.MaxHealth), 0, 1, 0)
		end
	end)
end

local function keyboardMoveVector()
	local x = 0
	local z = 0
	if moveKeys.W then
		z -= 1
	end
	if moveKeys.S then
		z += 1
	end
	if moveKeys.A then
		x -= 1
	end
	if moveKeys.D then
		x += 1
	end
	return Vector3.new(x, 0, z)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.W then
			moveKeys.W = true
		elseif input.KeyCode == Enum.KeyCode.A then
			moveKeys.A = true
		elseif input.KeyCode == Enum.KeyCode.S then
			moveKeys.S = true
		elseif input.KeyCode == Enum.KeyCode.D then
			moveKeys.D = true
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
			doAttack()
		elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			doDodge()
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.W then
			moveKeys.W = false
		elseif input.KeyCode == Enum.KeyCode.A then
			moveKeys.A = false
		elseif input.KeyCode == Enum.KeyCode.S then
			moveKeys.S = false
		elseif input.KeyCode == Enum.KeyCode.D then
			moveKeys.D = false
		end
	end
end)

RunService.RenderStepped:Connect(function()
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	-- Dodge speed window.
	if os.clock() > dodgeUntil and humanoid.WalkSpeed ~= PlayerController.NORMAL_SPEED then
		humanoid.WalkSpeed = PlayerController.NORMAL_SPEED
		if dodgeButton then
			dodgeButton.BackgroundColor3 = Color3.fromRGB(40, 110, 200)
		end
	end
	-- Dodge cooldown readout.
	if dodgeCooldownLabel then
		local remaining = PlayerController.DODGE_COOLDOWN - (os.clock() - lastDodgeAt)
		if remaining > 0 then
			dodgeCooldownLabel.Text = string.format("%.1f", remaining)
		else
			dodgeCooldownLabel.Text = ""
		end
	end
	-- Movement: joystick wins, keyboard fills in on desktop.
	local move = Vector3.new(stickVector.X, 0, stickVector.Y)
	if move.Magnitude < 0.05 then
		move = keyboardMoveVector()
	end
	if move.Magnitude > 1 then
		move = move.Unit
	end
	humanoid:Move(move, true) -- camera-relative
end)

-- ---------- server events ----------

damageRemote.OnClientEvent:Connect(function(position, text, isCrit, dealerUserId)
	spawnDamageNumber(position, text, isCrit, dealerUserId)
end)

waveStartedRemote.OnClientEvent:Connect(function(wave, total, enemyType)
	if waveLabel then
		waveLabel.Text = "WAVE " .. tostring(wave) .. " — " .. tostring(total) .. " " .. string.upper(enemyType) .. "S"
	end
	SystemWindow.showWaveBanner(wave, enemyType)
end)

waveClearedRemote.OnClientEvent:Connect(function(stats)
	if waveLabel then
		waveLabel.Text = "WAVE " .. tostring(stats.Wave) .. " CLEARED"
	end
	if coinsLabel then
		local coins = player:GetAttribute("Coins") or 0
		coinsLabel.Text = tostring(coins) .. " coins"
	end
	SystemWindow.showWaveClear(stats)
end)

player:GetAttributeChangedSignal("Coins"):Connect(function()
	if coinsLabel then
		coinsLabel.Text = tostring(player:GetAttribute("Coins") or 0) .. " coins"
	end
end)

-- ---------- start ----------

buildHud()
if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)

return PlayerController
