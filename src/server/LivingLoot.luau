--!strict
-- Butin vivant (prototypes du sprint 02), réglages dans Config/LivingLoot.luau.
-- Module autonome : Expedition lui donne l'accès au sac (callbacks) et l'appelle à
-- quatre endroits (début de partie, vitesse, sortie, remise à zéro). Chaque comportement
-- se coupe dans la config (Enabled), sans effet sur le reste.
--   Poisson chantant : chante dans le sac (bruit pour le Groom), prévient avant,
--     « Chut ! » limité, on peut le lâcher.
--   Cuvette en or : lourde ; un coéquipier proche aide à la porter et touche une part.
--   Coffre englouti : ne s'ouvre que recouvert d'eau.
-- Attributs joueur pour l'interface : LivingFish (prochain chant, os.time serveur arrondi),
--   FishShush (Chut restants), FishCalm (calmé jusqu'à), ToiletHelped (aidé maintenant).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local Cfg = require(Config:WaitForChild("LivingLoot"))
local Net = require(Shared:WaitForChild("Net"))
local Loot = require(script.Parent:WaitForChild("Loot"))
local Noise = require(script.Parent:WaitForChild("Noise"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

local LivingLoot = {}

export type Hooks = {
	bagOf: (Player) -> { Loot.LootItem }?, -- sac d'un joueur actif, sinon nil
	rootOf: (Player) -> BasePart?,
	drop: (Player, number) -> boolean, -- lâcher l'objet n° index du sac à ses pieds
	say: (Player?, string, string?) -> (),
}

local hooks: Hooks? = nil
local rng = Random.new()
local notifyEvent = Net.get(Net.Names.Event)
local sfxRemote = Net.get(Net.Names.Sfx)

type FishState = { nextSing: number, warned: boolean, calmUntil: number, shush: number }
local fish: { [Player]: FishState } = {}
local helpTime: { [Player]: { [Player]: number } } = {} -- porteur -> aidant -> secondes
local chests: { Model } = {}

local function enabled(key: string): boolean
	return (Cfg.Enabled :: any)[key] == true
end

local function bagHas(bag: { Loot.LootItem }, id: string): number?
	for i, it in bag do
		if it.id == id then
			return i
		end
	end
	return nil
end

local function itemOf(id: string): Loot.LootItem?
	local def = Items.get(id)
	if not def then
		return nil
	end
	return { id = def.id, name = def.name, rarity = def.rarity, value = rng:NextInteger(def.minValue, def.maxValue) }
end

local function event(player: Player, data: { [string]: any })
	notifyEvent:FireClient(player, data)
end

-- Point de butin libre d'un étage (pas réservé, aucun objet posé à côté)
local function freeSpot(floor: number): BasePart?
	local list = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		if spot:IsA("BasePart") and spot:GetAttribute("Floor") == floor and not spot:GetAttribute("Reserved") then
			table.insert(list, spot)
		end
	end
	for _ = 1, 30 do
		if #list == 0 then
			return nil
		end
		local i = rng:NextInteger(1, #list)
		local spot = list[i]
		local busy = false
		for _, p in Workspace:GetPartBoundsInRadius(spot.Position, 3) do
			if p:HasTag("Loot") or p:GetAttribute("SunkenChest") then
				busy = true
				break
			end
		end
		if not busy then
			return spot
		end
		table.remove(list, i)
	end
	return nil
end

---------------------------------------------------------------------------
-- Poisson chantant
---------------------------------------------------------------------------

local function fishSing(player: Player, st: FishState)
	local h = hooks :: Hooks
	local root = h.rootOf(player)
	if not root then
		return
	end
	Noise.emit(root.Position, Cfg.Fish.Range, player, "fish")
	for k = 0, 3 do
		task.delay(k * 0.22, function()
			sfxRemote:FireAllClients("DuckSqueak", root.Position, 1) -- son seul : le bruit pour le Groom est Fish.Range
		end)
	end
	event(player, { type = "living", kind = "fishSang" })
	h.say(player, "🐠 Le poisson chante à tue-tête… le Groom l'a entendu !", "bad")
	Telemetry.event(player, "Butin_Vivant", 1, "fish_sing")
end

local function fishStep(player: Player, bag: { Loot.LootItem }, now: number)
	local st = fish[player]
	if not bagHas(bag, Cfg.Fish.Id) then
		if st then
			fish[player] = nil
			player:SetAttribute("LivingFish", nil)
		end
		return
	end
	if not st then
		local d = Cfg.Fish.FirstDelay
		st = { nextSing = now + rng:NextNumber(d[1], d[2]), warned = false, calmUntil = 0, shush = (player:GetAttribute("FishShush") :: number?) or Cfg.Fish.ShushUses }
		fish[player] = st
		player:SetAttribute("FishShush", st.shush)
		event(player, { type = "living", kind = "fishPicked", shush = st.shush })
	end
	player:SetAttribute("LivingFish", math.floor(st.nextSing))
	if not st.warned and now >= st.nextSing - Cfg.Fish.Warn then
		st.warned = true
		if now < st.calmUntil then
			return
		end
		event(player, { type = "living", kind = "fishWarn", seconds = Cfg.Fish.Warn, shush = st.shush })
	end
	if now >= st.nextSing then
		if now >= st.calmUntil then
			fishSing(player, st)
		end
		local e = Cfg.Fish.Every
		st.nextSing = now + rng:NextNumber(e[1], e[2])
		st.warned = false
	end
end

local function shush(player: Player)
	local st = fish[player]
	local h = hooks
	if not st or not h then
		return
	end
	if st.shush <= 0 then
		h.say(player, "Plus de « Chut ! » : lâche-le ou cours !", "bad")
		return
	end
	local now = os.clock()
	st.shush -= 1
	st.calmUntil = now + Cfg.Fish.ShushSeconds
	-- Le chant prévu pendant le calme saute : le prochain vient après le calme
	if st.nextSing < st.calmUntil then
		st.nextSing = st.calmUntil + rng:NextNumber(3, 8)
		st.warned = false
	end
	player:SetAttribute("FishShush", st.shush)
	player:SetAttribute("FishCalm", Workspace:GetServerTimeNow() + Cfg.Fish.ShushSeconds)
	event(player, { type = "living", kind = "fishShush", shush = st.shush, seconds = Cfg.Fish.ShushSeconds })
	Telemetry.event(player, "Butin_Vivant", st.shush, "fish_shush")
end

---------------------------------------------------------------------------
-- Cuvette en or
---------------------------------------------------------------------------

local function helpersOf(player: Player): { Player }
	local h = hooks :: Hooks
	local root = h.rootOf(player)
	local out = {}
	if not root then
		return out
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and h.bagOf(other) then
			local r = h.rootOf(other)
			if r and (r.Position - root.Position).Magnitude <= Cfg.Toilet.HelpRadius then
				table.insert(out, other)
			end
		end
	end
	return out
end

-- Multiplicateur de vitesse du joueur (1 sans objet lourd), appelé à chaque pas d'Expedition
function LivingLoot.speedMult(player: Player): number
	local h = hooks
	if not h or not enabled("golden_toilet") then
		return 1
	end
	local bag = h.bagOf(player)
	if not bag or not bagHas(bag, Cfg.Toilet.Id) then
		if player:GetAttribute("ToiletHelped") ~= nil then
			player:SetAttribute("ToiletHelped", nil)
		end
		return 1
	end
	local helped = #helpersOf(player) > 0
	if player:GetAttribute("ToiletHelped") ~= helped then
		player:SetAttribute("ToiletHelped", helped)
	end
	return if helped then Cfg.Toilet.HelpedSpeed else Cfg.Toilet.SoloSpeed
end

local function toiletStep(player: Player, bag: { Loot.LootItem }, dt: number)
	if not bagHas(bag, Cfg.Toilet.Id) then
		return
	end
	for _, helper in helpersOf(player) do
		local t = helpTime[player] or {}
		helpTime[player] = t
		local before = t[helper] or 0
		t[helper] = before + dt
		if before < Cfg.Toilet.HelperMinSeconds and t[helper] >= Cfg.Toilet.HelperMinSeconds then
			(hooks :: Hooks).say(helper, `🚽 Tu aides {player.DisplayName} à porter la cuvette : ta part est assurée s'il sort !`, "good")
		end
	end
end

-- Sortie d'un joueur avec son sac : part des aidants de la cuvette
function LivingLoot.onExtract(player: Player, haul: { Loot.LootItem })
	local h = hooks
	local helpers = helpTime[player]
	helpTime[player] = nil
	fish[player] = nil
	if not h or not enabled("golden_toilet") or not helpers then
		return
	end
	local idx = bagHas(haul, Cfg.Toilet.Id)
	if not idx then
		return
	end
	local share = math.floor(haul[idx].value * Cfg.Toilet.HelperShare + 0.5)
	for helper, seconds in helpers do
		if seconds >= Cfg.Toilet.HelperMinSeconds and helper.Parent then
			helper:SetAttribute("Credits", ((helper:GetAttribute("Credits") :: number?) or 0) + share)
			h.say(helper, `🚽 +{share} cr : ta part de la cuvette en or sortie par {player.DisplayName} !`, "good")
			Sfx.to(helper, "Coins")
			Telemetry.event(helper, "Butin_Vivant", share, "toilet_share")
		end
	end
end

---------------------------------------------------------------------------
-- Coffre englouti
---------------------------------------------------------------------------

local function buildChest(spot: BasePart): Model
	local m = Instance.new("Model")
	m.Name = "SunkenChest"
	local base = CFrame.new(spot.Position + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local function part(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = name == "Body"
		p.Size = size
		p.CFrame = base * offset
		p.Color = color
		p.Material = material
		p:SetAttribute("SunkenChest", true)
		p.Parent = m
		return p
	end
	local body = part("Body", Vector3.new(2.4, 1.2, 1.5), CFrame.new(), Color3.fromRGB(78, 70, 52), Enum.Material.WoodPlanks)
	part("Lid", Vector3.new(2.5, 0.45, 1.6), CFrame.new(0, 0.82, 0), Color3.fromRGB(64, 58, 44), Enum.Material.WoodPlanks)
	for _, x in { -0.9, 0.9 } do
		part("Band", Vector3.new(0.16, 1.7, 1.66), CFrame.new(x, 0.2, 0), Color3.fromRGB(120, 76, 40), Enum.Material.CorrodedMetal)
	end
	part("Lock", Vector3.new(0.4, 0.45, 0.12), CFrame.new(0, 0.5, -0.82), Color3.fromRGB(150, 96, 44), Enum.Material.CorrodedMetal)
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		local b = part("Barnacle", Vector3.new(0.22, 0.22, 0.22), CFrame.new(math.cos(a) * 1.1, 0.95, math.sin(a) * 0.6), Color3.fromRGB(190, 186, 160), Enum.Material.Slate)
		b.Shape = Enum.PartType.Ball
		b.CanCollide = false
	end
	m.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenSunken"
	prompt.ActionText = "Décoller le coffre"
	prompt.ObjectText = "Coffre englouti"
	prompt.HoldDuration = Cfg.SunkenChest.OpenHold
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	-- Bulles quand il est sous l'eau (signal visuel pour les plongeurs)
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Rate = 0
	bubbles.Lifetime = NumberRange.new(1.5, 2.5)
	bubbles.Speed = NumberRange.new(2, 3)
	bubbles.Acceleration = Vector3.new(0, 2, 0)
	bubbles.Size = NumberSequence.new(0.18, 0.05)
	bubbles.Transparency = NumberSequence.new(0.2, 0.8)
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Parent = body
	local floor = spot:GetAttribute("Floor") :: number
	m:SetAttribute("Floor", floor)
	prompt.Triggered:Connect(function(player)
		local h = hooks
		if not h or not h.bagOf(player) or m:GetAttribute("Opened") then
			return
		end
		local wy = (ReplicatedStorage:GetAttribute("WaterY") :: number?) or -math.huge
		local top = body.Position.Y + body.Size.Y / 2 + 0.45
		if wy < top + Cfg.SunkenChest.Depth then
			h.say(player, "🔒 Rouillé et collé au sol : l'eau qui monte le décollera. Reviens plonger !", "info")
			return
		end
		m:SetAttribute("Opened", true)
		prompt.Enabled = false
		bubbles.Rate = 0
		Sfx.at("ChestOpen", body.Position, 1, player)
		local lid = m:FindFirstChild("Lid") :: BasePart?
		if lid then
			lid.CFrame = lid.CFrame * CFrame.new(0, 0.3, 0.7) * CFrame.Angles(math.rad(-70), 0, 0)
		end
		local c = Cfg.SunkenChest
		for k = 1, c.Items do
			local item = Loot.rollBest(floor, c.Rolls, c.RankBonus, c.MaxRank)
			Loot.spawnAt(item, body.Position + Vector3.new((k - 1) * 1.2, 1.6, 0))
		end
		h.say(player, "💎 Le coffre englouti s'ouvre ! Attrape le trésor et remonte respirer.", "good")
		Telemetry.event(player, "Butin_Vivant", floor, "chest_open")
	end)
	m.Parent = Workspace
	return m
end

---------------------------------------------------------------------------
-- Cycle de vie
---------------------------------------------------------------------------

-- Début de partie (après Loot.populate) : coffres engloutis et vitrines du prototype
function LivingLoot.populate()
	LivingLoot.clear()
	if enabled("sunken_chest") then
		for _ = 1, Cfg.SunkenChest.PerRun do
			local floors = Cfg.SunkenChest.Floors
			local spot = freeSpot(floors[rng:NextInteger(1, #floors)])
			if spot then
				table.insert(chests, buildChest(spot))
			end
		end
	end
	for _, entry in { { key = "singing_fish", c = Cfg.Fish }, { key = "golden_toilet", c = Cfg.Toilet } } do
		local c = entry.c :: any
		if enabled(entry.key) and rng:NextNumber() < c.ShowcaseChance then
			local spot = freeSpot(c.ShowcaseFloor)
			local item = itemOf(c.Id)
			if spot and item then
				Loot.spawnAt(item, spot.Position)
			end
		end
	end
end

function LivingLoot.clear()
	for _, m in chests do
		m:Destroy()
	end
	table.clear(chests)
	table.clear(fish)
	table.clear(helpTime)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("LivingFish", nil)
		p:SetAttribute("FishShush", nil)
		p:SetAttribute("FishCalm", nil)
		p:SetAttribute("ToiletHelped", nil)
	end
end

-- Vitrine de test (DebugHook) : place l'objet vivant devant le joueur
function LivingLoot.debugSpawn(player: Player, what: string)
	local h = hooks
	local root = h and h.rootOf(player)
	if not root then
		return
	end
	if what == "chest" then
		local fake = Instance.new("Part")
		fake.Anchored = true
		fake.Transparency = 1
		fake.CanCollide = false
		fake.Position = root.Position + root.CFrame.LookVector * 5 - Vector3.new(0, 2.6, 0)
		fake:SetAttribute("Floor", 1)
		fake.Parent = Workspace
		table.insert(chests, buildChest(fake))
		fake:Destroy()
		return
	end
	local item = itemOf(if what == "fish" then Cfg.Fish.Id else Cfg.Toilet.Id)
	if item then
		Loot.spawnAt(item, root.Position + root.CFrame.LookVector * 4)
	end
end

function LivingLoot.init(h: Hooks)
	hooks = h
	Net.get(Net.Names.LivingAct).OnServerEvent:Connect(function(player: Player, data: any)
		if typeof(data) ~= "table" then
			return
		end
		local bag = h.bagOf(player)
		if not bag then
			return
		end
		if data.op == "shush" and enabled("singing_fish") then
			shush(player)
		elseif data.op == "drop" and typeof(data.id) == "string" then
			local idx = bagHas(bag, data.id)
			if idx and (data.id == Cfg.Fish.Id or data.id == Cfg.Toilet.Id) and h.drop(player, idx) then
				Telemetry.event(player, "Butin_Vivant", 0, "drop", data.id)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		fish[player] = nil
		helpTime[player] = nil
		for _, t in helpTime do
			t[player] = nil
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local bag = h.bagOf(player)
			if bag then
				if enabled("singing_fish") then
					fishStep(player, bag, now)
				end
				if enabled("golden_toilet") then
					toiletStep(player, bag, step)
				end
			elseif fish[player] then
				fish[player] = nil
				player:SetAttribute("LivingFish", nil)
			end
		end
		-- Bulles des coffres engloutis recouverts
		local wy = (ReplicatedStorage:GetAttribute("WaterY") :: number?) or -math.huge
		for _, m in chests do
			local body = m.PrimaryPart
			local bubbles = body and body:FindFirstChild("Bubbles") :: ParticleEmitter?
			if body and bubbles and not m:GetAttribute("Opened") then
				bubbles.Rate = if wy > body.Position.Y + body.Size.Y / 2 + 0.45 + Cfg.SunkenChest.Depth then 4 else 0
			end
		end
	end)
end

return LivingLoot
