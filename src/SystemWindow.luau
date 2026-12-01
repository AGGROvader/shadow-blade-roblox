-- SystemWindow.luau — Shadow Blade system-window cards.
-- Client-side ModuleScript (lives in ReplicatedStorage/ShadowBlade).
-- The glowing blue system window from the design: a card pops up
-- after each cleared wave with stats and the next goal, like a game
-- inside the game. Also shows the big "WAVE N" banner at wave start.
-- Bottom of the screen only for the dismiss button — the card itself
-- is centred, never in the top third.

local SystemWindow = {}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local gui = nil
local card = nil
local bannerLabel = nil

local function getGui()
	if gui then
		return gui
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "ShadowBladeSystemWindow"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui

	-- Wave banner (big centre text, hidden until a wave starts).
	bannerLabel = Instance.new("TextLabel")
	bannerLabel.Name = "WaveBanner"
	bannerLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	bannerLabel.Position = UDim2.new(0.5, 0, 0.42, 0)
	bannerLabel.Size = UDim2.new(0, 400, 0, 80)
	bannerLabel.BackgroundTransparency = 1
	bannerLabel.Font = Enum.Font.GothamBold
	bannerLabel.TextSize = 56
	bannerLabel.TextColor3 = Color3.fromRGB(120, 200, 255)
	bannerLabel.TextStrokeTransparency = 0.2
	bannerLabel.Text = ""
	bannerLabel.Visible = false
	bannerLabel.Parent = gui

	return gui
end

local function buildCard()
	getGui()
	if card then
		return card
	end
	card = Instance.new("Frame")
	card.Name = "WaveClearCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.new(0.5, 0, 0.5, 0)
	card.Size = UDim2.new(0, 320, 0, 300)
	card.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(80, 170, 255)
	stroke.Thickness = 2
	stroke.Transparency = 0.15
	stroke.Parent = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 16)
	title.Size = UDim2.new(1, -32, 0, 34)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 26
	title.TextColor3 = Color3.fromRGB(120, 200, 255)
	title.Text = "WAVE CLEARED"
	title.Parent = card

	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0)
	body.Position = UDim2.new(0.5, 0, 0, 58)
	body.Size = UDim2.new(1, -32, 0, 150)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.Gotham
	body.TextSize = 18
	body.TextColor3 = Color3.fromRGB(230, 240, 255)
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = ""
	body.Parent = card

	local goal = Instance.new("TextLabel")
	goal.Name = "Goal"
	goal.AnchorPoint = Vector2.new(0.5, 0)
	goal.Position = UDim2.new(0.5, 0, 0, 212)
	goal.Size = UDim2.new(1, -32, 0, 30)
	goal.BackgroundTransparency = 1
	goal.Font = Enum.Font.GothamBold
	goal.TextSize = 16
	goal.TextColor3 = Color3.fromRGB(255, 214, 64)
	goal.TextWrapped = true
	goal.Text = ""
	goal.Parent = card

	local dismiss = Instance.new("TextButton")
	dismiss.Name = "Dismiss"
	dismiss.AnchorPoint = Vector2.new(0.5, 0)
	dismiss.Position = UDim2.new(0.5, 0, 0, 248)
	dismiss.Size = UDim2.new(0, 160, 0, 36)
	dismiss.BackgroundColor3 = Color3.fromRGB(40, 110, 200)
	dismiss.Font = Enum.Font.GothamBold
	dismiss.TextSize = 18
	dismiss.TextColor3 = Color3.fromRGB(255, 255, 255)
	dismiss.Text = "CONTINUE"
	dismiss.Parent = card
	local dismissCorner = Instance.new("UICorner")
	dismissCorner.CornerRadius = UDim.new(0, 8)
	dismissCorner.Parent = dismiss
	dismiss.Activated:Connect(function()
		SystemWindow.hideCard()
	end)

	return card
end

function SystemWindow.hideCard()
	if card then
		card.Visible = false
	end
end

-- stats = { Wave, Cycle, Coins, Kills, Seconds, NextWave }
function SystemWindow.showWaveClear(stats)
	local c = buildCard()
	local title = c:FindFirstChild("Title")
	local body = c:FindFirstChild("Body")
	local goal = c:FindFirstChild("Goal")
	if title then
		if stats.Cycle and stats.Cycle > 1 then
			title.Text = "WAVE " .. tostring(stats.Wave) .. " CLEARED  •  CYCLE " .. tostring(stats.Cycle)
		else
			title.Text = "WAVE " .. tostring(stats.Wave) .. " CLEARED"
		end
	end
	if body then
		body.Text = "Coins earned: +" .. tostring(stats.Coins)
			.. "\nEnemies slain: " .. tostring(stats.Kills)
			.. "\nTime: " .. tostring(stats.Seconds) .. "s"
			.. "\nProgress auto-saved."
	end
	if goal then
		if stats.NextWave == 1 then
			goal.Text = "Next goal: the waves begin again, harder. The boss waits at wave 10."
		else
			goal.Text = "Next goal: survive wave " .. tostring(stats.NextWave) .. "."
		end
	end
	c.Visible = true
	-- Pop-in, then auto-dismiss after 8 seconds if untouched.
	c.Size = UDim2.new(0, 280, 0, 260)
	TweenService:Create(c, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 320, 0, 300),
	}):Play()
	task.delay(8, function()
		if c.Visible then
			SystemWindow.hideCard()
		end
	end)
end

-- Big centre banner at wave start, fades after 2 seconds.
function SystemWindow.showWaveBanner(wave, enemyType)
	getGui()
	if not bannerLabel then
		return
	end
	bannerLabel.Text = "WAVE " .. tostring(wave) .. "\n" .. string.upper(enemyType or "")
	bannerLabel.Visible = true
	bannerLabel.TextTransparency = 0
	task.delay(2, function()
		local tween = TweenService:Create(bannerLabel, TweenInfo.new(0.5), { TextTransparency = 1 })
		tween:Play()
		tween.Completed:Connect(function()
			bannerLabel.Visible = false
		end)
	end)
end

return SystemWindow
