-- WaveSpawner.luau — Shadow Blade wave spawner, waves 1-9 ONLY.
-- Boss at wave 10 is v0.3 — DO NOT build it here. After wave 9 the
-- waves loop back to 1 with a cycle counter and scaled HP.
-- Server-side ModuleScript (lives in ServerScriptService/ShadowBlade).
--
-- Tuning (the opening wall was the #1 complaint about the web demo,
-- so early waves must be clearable with the Rusted Blade alone):
--   * Wave 1: 4 Goblins at 20 HP. A level-1 Rusted Blade does 5/hit,
--     ~30 damage per 5-hit combo, so wave 1 falls in ~20 seconds.
--   * Each wave adds 1 enemy and +9 HP per enemy. Wave 9: 12 Orcs
--     at 117 HP; by then the player is ~level 4-5 (~24 damage/hit),
--     so wave 9 clears in ~60 seconds.
--   * Target wave length 60-90 seconds (DESIGN.md). No fail state
--     in v0.2: a wave ends when every spawned enemy is dead.
--
-- Pure scaling functions at the top load cleanly under Lune for
-- testing; every Roblox service access happens lazily inside
-- functions, never at require time.

local WaveSpawner = {}

WaveSpawner.MAX_WAVE = 9
WaveSpawner.WAVE_TIME_TARGET_MIN = 60
WaveSpawner.WAVE_TIME_TARGET_MAX = 90
WaveSpawner.SPAWN_INTERVAL = 1.5 -- seconds between trickle spawns
WaveSpawner.INTERMISSION_SECONDS = 5
WaveSpawner.ATTACK_RANGE = 5 -- studs: enemy hits the player
WaveSpawner.ATTACK_COOLDOWN = 1.2 -- seconds between enemy attacks

WaveSpawner.ENEMY_TYPES = {
	Goblin = {
		BaseHealth = 20,
		Speed = 6,
		Damage = 5,
		Size = 3.5,
		Color = { 90, 140, 70 },
		CoreColor = { 160, 255, 120 },
	},
	Skeleton = {
		BaseHealth = 30,
		Speed = 7,
		Damage = 8,
		Size = 4,
		Color = { 220, 220, 205 },
		CoreColor = { 120, 200, 255 },
	},
	Orc = {
		BaseHealth = 45,
		Speed = 8,
		Damage = 12,
		Size = 5,
		Color = { 60, 90, 60 },
		CoreColor = { 255, 120, 60 },
	},
}

-- Wave 1-3 Goblin, 4-6 Skeleton, 7-9 Orc.
function WaveSpawner.enemyTypeForWave(wave: number): string
	if wave <= 3 then
		return "Goblin"
	elseif wave <= 6 then
		return "Skeleton"
	else
		return "Orc"
	end
end

function WaveSpawner.enemyCountForWave(wave: number, cycle: number): number
	return 3 + wave + 2 * ((cycle or 1) - 1)
end

-- HP grows +9 per wave inside a cycle, +50% per extra cycle.
function WaveSpawner.enemyHealthForWave(wave: number, cycle: number): number
	local kind = WaveSpawner.enemyTypeForWave(wave)
	local base = WaveSpawner.ENEMY_TYPES[kind].BaseHealth
	local hp = base + (wave - 1) * 9
	hp = hp * (1 + 0.5 * ((cycle or 1) - 1))
	return math.floor(hp + 0.5)
end

function WaveSpawner.xpForKill(wave: number): number
	return 8 + wave * 2
end

function WaveSpawner.waveCoinReward(wave: number): number
	return 40 + wave * 20
end

-- ---------- cheat hooks (hidden testing menu) ----------

-- Declared here, BEFORE skipToWave/getPendingSkip: those functions
-- must capture this same local that runWave/waveLoop/getState read.
-- (It used to be declared below them, so they wrote a global and the
-- live loop never saw the skip — the menu said "Skipping…" and
-- nothing happened.)
local pendingSkipWave = nil -- set by skipToWave(); honored by the loop

-- Jump straight to a wave. If a wave is active, the runWave loop
-- breaks early after destroying the remaining live enemies; the
-- waveLoop then starts the target wave with the cycle unchanged.
-- Returns (ok, notice) — no crash on a bad wave number.
function WaveSpawner.skipToWave(wave: number)
	if type(wave) ~= "number" or wave ~= math.floor(wave) or wave < 1 or wave > WaveSpawner.MAX_WAVE then
		return false, "Wave must be a whole number from 1 to " .. tostring(WaveSpawner.MAX_WAVE)
	end
	pendingSkipWave = wave
	return true, "Skipping to wave " .. tostring(wave) .. "…"
end

-- Boss rush: no boss exists until v0.3, so this never spawns
-- anything — it just says so clearly instead of crashing.
function WaveSpawner.requestBossRush()
	return false, "wave-10 boss lands in v0.3"
end

function WaveSpawner.getPendingSkip()
	return pendingSkipWave
end

-- ---------- Roblox-only below (never runs under Lune) ----------

local ctx = nil -- set by init(): { remotes, profiles, template, saveProfile, cheatStates }
local enemies = {} -- live enemy records
local currentWave = 0
local currentCycle = 1
local waveActive = false
local waveStartTime = 0
local spawnedCount = 0
local waveKills = 0

local function findNearestPlayerRoot(fromPos)
	local players = game:GetService("Players")
	local best = nil
	local bestDist = math.huge
	for _, player in ipairs(players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local d = (root.Position - fromPos).Magnitude
			if d < bestDist then
				bestDist = d
				best = { Player = player, Root = root, Humanoid = humanoid, Distance = d }
			end
		end
	end
	return best
end

local function updateHealthBar(enemy)
	local bar = enemy.Model:FindFirstChild("Body")
	if bar then
		local gui = bar:FindFirstChild("HealthBar")
		local fill = gui and gui:FindFirstChild("HealthFill")
		if fill then
			fill.Size = UDim2.new(math.max(0, enemy.HP / enemy.MaxHP), 0, 1, 0)
		end
	end
end

local function spawnEnemy(wave, cycle)
	local kind = WaveSpawner.enemyTypeForWave(wave)
	local def = WaveSpawner.ENEMY_TYPES[kind]
	local template = ctx.template
	if not template then
		warn("[ShadowBlade WaveSpawner] no enemy template in ServerStorage")
		return nil
	end
	local model = template:Clone()
	model.Name = "Enemy_" .. kind .. "_" .. tostring(spawnedCount + 1)
	local body = model:FindFirstChild("Body")
	if not body then
		model:Destroy()
		return nil
	end
	body.Size = Vector3.new(def.Size, def.Size, def.Size)
	body.Color = Color3.fromRGB(def.Color[1], def.Color[2], def.Color[3])
	local light = body:FindFirstChildOfClass("PointLight")
	if light then
		light.Color = Color3.fromRGB(def.CoreColor[1], def.CoreColor[2], def.CoreColor[3])
	end
	-- Enemy pads: north end of the arena, x -45/-15/15/45, z -70.
	local pads = { -45, -15, 15, 45 }
	local padX = pads[(spawnedCount % 4) + 1]
	body.CFrame = CFrame.new(padX, 1 + def.Size / 2, -70)
	model.Parent = workspace:FindFirstChild("ShadowBladeArena") or workspace
	local hp = WaveSpawner.enemyHealthForWave(wave, cycle)
	local enemy = {
		Model = model,
		Body = body,
		Kind = kind,
		HP = hp,
		MaxHP = hp,
		Speed = def.Speed,
		Damage = def.Damage,
		LastAttackAt = 0,
		Phase = math.random() * math.pi * 2,
	}
	table.insert(enemies, enemy)
	spawnedCount += 1
	return enemy
end

-- Called by the server bootstrap when a player's attack lands.
-- Returns the enemy record hit, or nil when nothing is in range.
function WaveSpawner.applyDamage(player, damage: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local best = nil
	local bestDist = math.huge
	for _, enemy in ipairs(enemies) do
		if enemy.HP > 0 then
			local d = (enemy.Body.Position - root.Position).Magnitude
			if d < bestDist then
				bestDist = d
				best = enemy
			end
		end
	end
	if not best or bestDist > 9 then
		return nil -- swing hit air
	end
	best.HP -= damage
	updateHealthBar(best)
	if best.HP <= 0 then
		WaveSpawner.killEnemy(best, player)
	end
	return best
end

function WaveSpawner.killEnemy(enemy, killer)
	enemy.HP = 0
	waveKills += 1
	if killer then
		local profile = ctx.profiles[killer.UserId]
		if profile then
			profile.TotalKills += 1
			ctx.addXP(profile, WaveSpawner.xpForKill(currentWave))
		end
	end
	local pos = enemy.Body.Position
	enemy.Model:Destroy()
	for i, e in ipairs(enemies) do
		if e == enemy then
			table.remove(enemies, i)
			break
		end
	end
	-- Let the client pop a damage number at the kill spot.
	ctx.remotes.DamageNumber:FireAllClients(pos + Vector3.new(0, 3, 0), "DEAD", false, 0, "")
end

local function moveEnemies(dt)
	for _, enemy in ipairs(enemies) do
		if enemy.HP > 0 then
			local target = findNearestPlayerRoot(enemy.Body.Position)
			if target then
				local dir = target.Root.Position - enemy.Body.Position
				dir = Vector3.new(dir.X, 0, dir.Z)
				local dist = dir.Magnitude
				if dist > 0.01 then
					dir = dir / dist
					local step = math.min(dist, enemy.Speed * dt)
					local bob = math.sin(os.clock() * 3 + enemy.Phase) * 0.25
					local newPos = enemy.Body.Position + dir * step
					enemy.Body.CFrame = CFrame.new(newPos.X, 1 + enemy.Body.Size.Y / 2 + bob, newPos.Z)
				end
				if target.Distance <= WaveSpawner.ATTACK_RANGE and (os.clock() - enemy.LastAttackAt) >= WaveSpawner.ATTACK_COOLDOWN then
					enemy.LastAttackAt = os.clock()
					-- God mode (hidden testing menu): the cheat state
					-- table is shared live with CheatHandler, so this
					-- read always sees the current flag.
					local cheatStates = ctx and ctx.cheatStates
					local cheatState = cheatStates and cheatStates[target.Player.UserId]
					if not (cheatState and cheatState.godMode) then
						target.Humanoid:TakeDamage(enemy.Damage)
					end
				end
			end
		end
	end
end

local function runWave(wave, cycle)
	currentWave = wave
	currentCycle = cycle
	waveActive = true
	waveStartTime = os.clock()
	spawnedCount = 0
	waveKills = 0
	enemies = {}
	local total = WaveSpawner.enemyCountForWave(wave, cycle)
	ctx.remotes.WaveStarted:FireAllClients(wave, total, WaveSpawner.enemyTypeForWave(wave))
	-- Trickle-spawn, then wait for the arena to empty.
	local spawnTimer = 0
	local lastTick = os.clock()
	while true do
		local now = os.clock()
		local dt = now - lastTick
		lastTick = now
		if spawnedCount < total then
			spawnTimer += dt
			if spawnTimer >= WaveSpawner.SPAWN_INTERVAL then
				spawnTimer = 0
				spawnEnemy(wave, cycle)
			end
		end
		moveEnemies(dt)
		-- Cheat skip: break the wave early after destroying the
		-- remaining live enemies; the waveLoop picks up the target.
		if pendingSkipWave then
			for _, enemy in ipairs(enemies) do
				enemy.Model:Destroy()
			end
			enemies = {}
			break
		end
		if spawnedCount >= total and #enemies == 0 then
			break
		end
		if now - waveStartTime > WaveSpawner.WAVE_TIME_TARGET_MAX * 3 then
			warn("[ShadowBlade WaveSpawner] wave " .. wave .. " exceeded 3x max target; forcing clear")
			-- Destroy the stragglers first: the next runWave reassigns
			-- `enemies = {}`, which would orphan live models in the arena.
			for _, enemy in ipairs(enemies) do
				enemy.Model:Destroy()
			end
			enemies = {}
			break
		end
		task.wait(0.05)
	end
	waveActive = false
	local seconds = math.floor(os.clock() - waveStartTime + 0.5)
	local coins = WaveSpawner.waveCoinReward(wave)
	local players = game:GetService("Players"):GetPlayers()
	-- Rewards + auto-save (wave clear ONLY).
	for _, player in ipairs(players) do
		local profile = ctx.profiles[player.UserId]
		if profile then
			ctx.addCoins(profile, coins)
			if wave > profile.WaveReached then
				profile.WaveReached = wave
			end
			ctx.saveProfile(player, profile)
		end
	end
	ctx.remotes.WaveCleared:FireAllClients({
		Wave = wave,
		Cycle = cycle,
		Coins = coins,
		Kills = waveKills,
		Seconds = seconds,
		NextWave = wave < WaveSpawner.MAX_WAVE and (wave + 1) or 1,
	})
end

local function waveLoop()
	-- Wait for the first player before wave 1 starts.
	local players = game:GetService("Players")
	while #players:GetPlayers() == 0 do
		task.wait(1)
	end
	task.wait(2)
	local wave = 1
	local cycle = 1
	while true do
		runWave(wave, cycle)
		task.wait(WaveSpawner.INTERMISSION_SECONDS)
		if pendingSkipWave then
			-- Cheat skip target wins; the cycle is unchanged.
			wave = pendingSkipWave
			pendingSkipWave = nil
		elseif wave >= WaveSpawner.MAX_WAVE then
			wave = 1
			cycle += 1
			for _, player in ipairs(players:GetPlayers()) do
				local profile = ctx.profiles[player.UserId]
				if profile then
					profile.CyclesCompleted = cycle - 1
				end
			end
		else
			wave += 1
		end
	end
end

-- ctx = {
--   remotes = { WaveStarted, WaveCleared, DamageNumber },
--   profiles = { [userId] = profile },
--   template = EnemyTemplate model,
--   addXP = fn(profile, amount), addCoins = fn(profile, amount),
--   saveProfile = fn(player, profile),
--   cheatStates = CheatHandler's live per-player cheat table (god mode),
-- }
function WaveSpawner.init(context)
	ctx = context
	task.spawn(waveLoop)
end

function WaveSpawner.getState()
	return {
		Wave = currentWave,
		Cycle = currentCycle,
		Active = waveActive,
		EnemiesAlive = #enemies,
		Spawned = spawnedCount,
		Kills = waveKills,
		PendingSkip = pendingSkipWave,
	}
end

return WaveSpawner
