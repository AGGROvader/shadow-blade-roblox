-- CheatMenu.luau — Shadow Blade hidden testing menu.
-- Client-side ModuleScript (lives in ReplicatedStorage/ShadowBlade).
-- A small discreet version label sits in the top-left corner of the
-- HUD; tapping it 10 times (within a 3-second window) opens the menu.
-- The menu never appears in normal play and never pops up on its own.
-- Every button fires a CheatAction remote; the server decides what
-- happens (damage, coins, levels are all server-authoritative) and
-- answers on the CheatState remote, which updates the status line.
--
-- Pure functions at the top load cleanly under Lune for testing;
-- every Roblox service access happens lazily inside init(), never
-- at require time.

local CheatMenu = {}

CheatMenu.VERSION = "v0.3.0"
CheatMenu.TAPS_TO_OPEN = 10
CheatMenu.TAP_WINDOW_SECONDS = 3
CheatMenu.MULTIPLIER_STEPS = { 1, 2, 5, 10, 25, 50, 100 }

-- ---------- pure state (Lune-testable) ----------

function CheatMenu.newTapState()
	return {
		count = 0, -- taps inside the current window
		lastTapAt = 0, -- os.clock() of the last tap
	}
end

-- Record one tap on the version label at time `now` (os.clock()).
-- Taps more than TAP_WINDOW_SECONDS after the previous one restart
-- the count. Returns true when the tap opens the menu (10th tap);
-- the count resets so another 10 taps are needed to reopen it.
function CheatMenu.recordTap(state, now: number): boolean
	if now - state.lastTapAt > CheatMenu.TAP_WINDOW_SECONDS then
		state.count = 1
	else
		state.count += 1
	end
	state.lastTapAt = now
	if state.count >= CheatMenu.TAPS_TO_OPEN then
		state.count = 0
		return true
	end
	return false
end

-- Snap a raw slider value to the nearest multiplier step.
function CheatMenu.snapMultiplier(value): number
	if type(value) ~= "number" then
		return 1
	end
	local best = CheatMenu.MULTIPLIER_STEPS[1]
	local bestDist = math.huge
	for _, step in ipairs(CheatMenu.MULTIPLIER_STEPS) do
		local dist = math.abs(value - step)
		if dist < bestDist then
			bestDist = dist
			best = step
		end
	end
	return best
end

-- Client mirror of the server cheat state (server is authoritative;
-- this only drives the local combo preview and the toggle labels).
function CheatMenu.newState()
	return {
		damageMult = 1,
		oneHitKills = false,
		godMode = false,
		infiniteCoins = false,
	}
end

-- ---------- Roblox-only below (never runs under Lune) ----------

local clientState = CheatMenu.newState()
local tapState = CheatMenu.newTapState()
local menu = nil
local statusLabel = nil
local multValueLabel = nil
local sliderBar = nil
local sliderKnob = nil
local godButton = nil
local oneHitButton = nil
local cheatActionRemote = nil
local draggingSlider = false

-- The local combo preview uses this; the server stays authoritative.
function CheatMenu.getState()
	return clientState
end

local function sendAction(action, payload)
	if cheatActionRemote then
		cheatActionRemote:FireServer(action, payload)
	end
end

local function setStatus(text)
	if statusLabel then
		statusLabel.Text = text or ""
	end
end

local function refreshToggles()
	if godButton then
		godButton.Text = "GOD MODE: " .. (clientState.godMode and "ON" or "OFF")
		godButton.BackgroundColor3 = clientState.godMode and Color3.fromRGB(40, 140, 60) or Color3.fromRGB(60, 60, 70)
	end
	if oneHitButton then
		oneHitButton.Text = "ONE-HIT KILLS: " .. (clientState.oneHitKills and "ON" or "OFF")
		oneHitButton.BackgroundColor3 = clientState.oneHitKills and Color3.fromRGB(40, 140, 60) or Color3.fromRGB(60, 60, 70)
	end
end

local function refreshMultiplier()
	if multValueLabel then
		multValueLabel.Text = "DAMAGE x" .. tostring(clientState.damageMult)
	end
	if sliderBar and sliderKnob then
		-- Knob position along the bar, log-ish spread so the low
		-- steps (where playtesting lives) get room: place by step
		-- index, not by raw value.
		local index = 1
		for i, step in ipairs(CheatMenu.MULTIPLIER_STEPS) do
			if step == clientState.damageMult then
				index = i
				break
			end
		end
		local frac = (#CheatMenu.MULTIPLIER_STEPS > 1) and ((index - 1) / (#CheatMenu.MULTIPLIER_STEPS - 1)) or 0
		sliderKnob.Position = UDim2.new(frac, 0, 0.5, 0)
	end
end

local function sliderValueAt(x)
	if not sliderBar then
		return 1
	end
	local left = sliderBar.AbsolutePosition.X
	local width = sliderBar.AbsoluteSize.X
	if width <= 0 then
		return 1
	end
	local frac = math.clamp((x - left) / width, 0, 1)
	local raw = 1 + frac * 99
	return CheatMenu.snapMultiplier(raw)
end

local function makeButton(parent, name, text, size, position, color, textSize)
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = color
	button.BackgroundTransparency = 0.1
	button.Font = Enum.Font.GothamBold
	button.TextSize = textSize or 16
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Text = text
	button.TextWrapped = true
	button.AutoButtonColor = true
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	return button
end

local function buildMenu(hud)
	menu = Instance.new("Frame")
	menu.Name = "CheatMenu"
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.Position = UDim2.new(0.5, 0, 0.5, 0)
	menu.Size = UDim2.new(0, 340, 0, 600)
	menu.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
	menu.BackgroundTransparency = 0.05
	menu.BorderSizePixel = 0
	menu.Visible = false
	menu.Parent = hud

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 214, 64)
	stroke.Thickness = 2
	stroke.Transparency = 0.2
	stroke.Parent = menu

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = menu

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = menu

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = menu

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 22
	title.TextColor3 = Color3.fromRGB(255, 214, 64)
	title.Text = "TESTING MENU"
	title.LayoutOrder = 1
	title.Parent = menu

	local unlock = makeButton(menu, "UnlockAllBlades", "UNLOCK ALL BLADES", UDim2.new(1, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(120, 60, 180), 16)
	unlock.LayoutOrder = 2
	unlock.Activated:Connect(function()
		sendAction("UnlockAllBlades")
	end)

	-- Coins row: +10,000 / +1,000,000 / INFINITE.
	local coinsRow = Instance.new("Frame")
	coinsRow.Name = "CoinsRow"
	coinsRow.Size = UDim2.new(1, 0, 0, 36)
	coinsRow.BackgroundTransparency = 1
	coinsRow.LayoutOrder = 3
	coinsRow.Parent = menu
	local coinsLayout = Instance.new("UIListLayout")
	coinsLayout.FillDirection = Enum.FillDirection.Horizontal
	coinsLayout.Padding = UDim.new(0, 6)
	coinsLayout.Parent = coinsRow
	local coin10k = makeButton(coinsRow, "Coins10k", "COINS +10K", UDim2.new(0, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(180, 140, 20), 14)
	coin10k.Size = UDim2.new(1 / 3, -4, 0, 36)
	coin10k.Activated:Connect(function()
		sendAction("AddCoins", 10000)
	end)
	local coin1m = makeButton(coinsRow, "Coins1m", "COINS +1M", UDim2.new(0, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(180, 140, 20), 14)
	coin1m.Size = UDim2.new(1 / 3, -4, 0, 36)
	coin1m.Activated:Connect(function()
		sendAction("AddCoins", 1000000)
	end)
	local coinInf = makeButton(coinsRow, "CoinsInfinite", "INFINITE", UDim2.new(0, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(180, 140, 20), 14)
	coinInf.Size = UDim2.new(1 / 3, -4, 0, 36)
	coinInf.Activated:Connect(function()
		sendAction("AddCoins", "infinite")
	end)

	-- Damage multiplier slider (snaps to 1/2/5/10/25/50/100).
	local multFrame = Instance.new("Frame")
	multFrame.Name = "DamageFrame"
	multFrame.Size = UDim2.new(1, 0, 0, 64)
	multFrame.BackgroundTransparency = 1
	multFrame.LayoutOrder = 4
	multFrame.Parent = menu
	multValueLabel = Instance.new("TextLabel")
	multValueLabel.Name = "DamageValue"
	multValueLabel.Size = UDim2.new(1, 0, 0, 22)
	multValueLabel.BackgroundTransparency = 1
	multValueLabel.Font = Enum.Font.GothamBold
	multValueLabel.TextSize = 16
	multValueLabel.TextColor3 = Color3.fromRGB(120, 200, 255)
	multValueLabel.Text = "DAMAGE x1"
	multValueLabel.Parent = multFrame
	sliderBar = Instance.new("TextButton")
	sliderBar.Name = "DamageSlider"
	sliderBar.AnchorPoint = Vector2.new(0.5, 0)
	sliderBar.Position = UDim2.new(0.5, 0, 0, 30)
	sliderBar.Size = UDim2.new(1, -8, 0, 24)
	sliderBar.BackgroundColor3 = Color3.fromRGB(40, 50, 70)
	sliderBar.Text = ""
	sliderBar.AutoButtonColor = false
	sliderBar.Parent = multFrame
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = sliderBar
	sliderKnob = Instance.new("Frame")
	sliderKnob.Name = "SliderKnob"
	sliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	sliderKnob.Position = UDim2.new(0, 0, 0.5, 0)
	sliderKnob.Size = UDim2.new(0, 28, 0, 28)
	sliderKnob.BackgroundColor3 = Color3.fromRGB(120, 200, 255)
	sliderKnob.BorderSizePixel = 0
	sliderKnob.Parent = sliderBar
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = sliderKnob
	local function applySliderInput(inputPos)
		local value = sliderValueAt(inputPos.X)
		if value ~= clientState.damageMult then
			clientState.damageMult = value
			refreshMultiplier()
			sendAction("SetDamageMult", value)
		end
	end
	sliderBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSlider = true
			applySliderInput(input.Position)
		end
	end)
	sliderBar.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSlider = false
		end
	end)

	-- Toggles row: GOD MODE / ONE-HIT KILLS.
	local toggleRow = Instance.new("Frame")
	toggleRow.Name = "ToggleRow"
	toggleRow.Size = UDim2.new(1, 0, 0, 36)
	toggleRow.BackgroundTransparency = 1
	toggleRow.LayoutOrder = 5
	toggleRow.Parent = menu
	local toggleLayout = Instance.new("UIListLayout")
	toggleLayout.FillDirection = Enum.FillDirection.Horizontal
	toggleLayout.Padding = UDim.new(0, 6)
	toggleLayout.Parent = toggleRow
	godButton = makeButton(toggleRow, "GodMode", "GOD MODE: OFF", UDim2.new(1 / 2, -3, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(60, 60, 70), 14)
	godButton.Activated:Connect(function()
		sendAction("SetGodMode", not clientState.godMode)
	end)
	oneHitButton = makeButton(toggleRow, "OneHitKills", "ONE-HIT KILLS: OFF", UDim2.new(1 / 2, -3, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(60, 60, 70), 14)
	oneHitButton.Activated:Connect(function()
		sendAction("SetOneHitKills", not clientState.oneHitKills)
	end)

	-- Wave skip: label + 3x3 grid of waves 1-9.
	local waveLabel = Instance.new("TextLabel")
	waveLabel.Name = "WaveSkipLabel"
	waveLabel.Size = UDim2.new(1, 0, 0, 20)
	waveLabel.BackgroundTransparency = 1
	waveLabel.Font = Enum.Font.GothamBold
	waveLabel.TextSize = 16
	waveLabel.TextColor3 = Color3.fromRGB(230, 240, 255)
	waveLabel.Text = "WAVE SKIP"
	waveLabel.LayoutOrder = 6
	waveLabel.Parent = menu
	local waveGrid = Instance.new("Frame")
	waveGrid.Name = "WaveGrid"
	waveGrid.Size = UDim2.new(1, 0, 0, 108)
	waveGrid.BackgroundTransparency = 1
	waveGrid.LayoutOrder = 7
	waveGrid.Parent = menu
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(1 / 3, -4, 0, 32)
	gridLayout.CellPadding = UDim2.new(0, 6, 0, 6)
	gridLayout.Parent = waveGrid
	for wave = 1, 9 do
		local b = makeButton(waveGrid, "SkipWave" .. wave, "WAVE " .. wave, UDim2.new(1 / 3, -4, 0, 32), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(40, 110, 200), 14)
		b.Activated:Connect(function()
			sendAction("SkipWave", wave)
		end)
	end

	local bossRush = makeButton(menu, "BossRush", "BOSS RUSH", UDim2.new(1, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(180, 40, 40), 16)
	bossRush.LayoutOrder = 8
	bossRush.Activated:Connect(function()
		sendAction("BossRush")
	end)

	local maxLevel = makeButton(menu, "MaxLevel", "MAX LEVEL", UDim2.new(1, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(40, 110, 200), 16)
	maxLevel.LayoutOrder = 9
	maxLevel.Activated:Connect(function()
		sendAction("MaxLevel")
	end)

	local reset = makeButton(menu, "ResetCheats", "RESET CHEATS", UDim2.new(1, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(140, 40, 40), 16)
	reset.LayoutOrder = 10
	reset.Activated:Connect(function()
		sendAction("ResetCheats")
	end)

	statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.Size = UDim2.new(1, 0, 0, 40)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 14
	statusLabel.TextColor3 = Color3.fromRGB(255, 214, 64)
	statusLabel.TextWrapped = true
	statusLabel.Text = ""
	statusLabel.LayoutOrder = 11
	statusLabel.Parent = menu

	local close = makeButton(menu, "Close", "CLOSE", UDim2.new(1, 0, 0, 36), UDim2.new(0.5, 0, 0, 0), Color3.fromRGB(60, 60, 70), 16)
	close.LayoutOrder = 12
	close.Activated:Connect(function()
		menu.Visible = false
	end)

	refreshToggles()
	refreshMultiplier()
end

-- Build the version label + menu inside the HUD. Called once from
-- PlayerController.buildHud.
function CheatMenu.init(hud)
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local UserInputService = game:GetService("UserInputService")
	local shadowBlade = ReplicatedStorage:WaitForChild("ShadowBlade")
	local remotes = shadowBlade:WaitForChild("Remotes")
	cheatActionRemote = remotes:WaitForChild("CheatAction")
	local cheatStateRemote = remotes:WaitForChild("CheatState")

	-- Small discreet version label, top-left corner.
	local versionLabel = Instance.new("TextButton")
	versionLabel.Name = "VersionLabel"
	versionLabel.AnchorPoint = Vector2.new(0, 0)
	versionLabel.Position = UDim2.new(0, 12, 0, 8)
	versionLabel.Size = UDim2.new(0, 56, 0, 18)
	versionLabel.BackgroundTransparency = 1
	versionLabel.Font = Enum.Font.Gotham
	versionLabel.TextSize = 12
	versionLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
	versionLabel.TextTransparency = 0.4
	versionLabel.Text = CheatMenu.VERSION
	versionLabel.TextXAlignment = Enum.TextXAlignment.Left
	versionLabel.AutoButtonColor = false
	versionLabel.Parent = hud
	versionLabel.Activated:Connect(function()
		if CheatMenu.recordTap(tapState, os.clock()) then
			if menu then
				menu.Visible = true
			end
		end
	end)

	buildMenu(hud)

	-- Slider drag: follow the pointer while held down.
	UserInputService.InputChanged:Connect(function(input)
		if draggingSlider and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local value = sliderValueAt(input.Position.X)
			if value ~= clientState.damageMult then
				clientState.damageMult = value
				refreshMultiplier()
				sendAction("SetDamageMult", value)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSlider = false
		end
	end)

	-- Server feedback: updated cheat state + a notice line.
	cheatStateRemote.OnClientEvent:Connect(function(state)
		if type(state) ~= "table" then
			return
		end
		if type(state.damageMult) == "number" then
			clientState.damageMult = state.damageMult
		end
		if type(state.oneHitKills) == "boolean" then
			clientState.oneHitKills = state.oneHitKills
		end
		if type(state.godMode) == "boolean" then
			clientState.godMode = state.godMode
		end
		if type(state.infiniteCoins) == "boolean" then
			clientState.infiniteCoins = state.infiniteCoins
		end
		refreshToggles()
		refreshMultiplier()
		if type(state.notice) == "string" and state.notice ~= "" then
			setStatus(state.notice)
		end
	end)

	print("[ShadowBlade] cheat menu ready — tap " .. CheatMenu.VERSION .. " " .. CheatMenu.TAPS_TO_OPEN .. "x to open")
end

return CheatMenu
