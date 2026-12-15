--!strict
-- Lot 2 « Survie » : sprint et endurance, bruit des pas, blessures, objets de survie
-- (canard leurre, fusée rouge, bandage, mini bouteille d'air).
--
-- Attributs joueur répliqués : Stamina (0-1), Sprinting, Wounds, Noise (0-1),
--                              Item_<id> (nombre porté de chaque objet de survie)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Consumables = require(Config:WaitForChild("Consumables"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Net = require(Shared:WaitForChild("Net"))

local Geo = require(script.Parent:WaitForChild("Geo"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))
local Noise = require(script.Parent:WaitForChild("Noise"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

type PState = {
	stamina: number, -- 0 à 1
	duration: number, -- secondes de sprint à pleine jauge
	wantSprint: boolean,
	sprinting: boolean,
	exhausted: boolean,
	lastSprint: number,
	stepTimer: number,
	wounds: number,
	adrenalineUntil: number,
	items: { [string]: number },
	lastUse: number,
}

local Survival = {}

local states: { [Player]: PState } = {}
local rng = Random.new()
local folder: Folder

local function isActive(player: Player): boolean
	return player:GetAttribute("Status") == "active"
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function syncItems(player: Player, s: PState)
	for _, def in Consumables.List do
		player:SetAttribute(`Item_{def.id}`, s.items[def.id] or 0)
	end
end

local function newState(): PState
	return {
		stamina = 1,
		duration = Tuning.Sprint.Duration,
		wantSprint = false,
		sprinting = false,
		exhausted = false,
		lastSprint = 0,
		stepTimer = 0,
		wounds = 0,
		adrenalineUntil = 0,
		items = {},
		lastUse = 0,
	}
end

---------------------------------------------------------------------------
-- Modèles des objets de survie (pivot au sol, origine)
---------------------------------------------------------------------------

local function consumableModel(id: string): Model
	if id == "lure_duck" then
		local m = ItemModels.build("duck", Color3.fromRGB(255, 214, 60))
		m.Name = "Visual"
		return m
	end
	local m = Instance.new("Model")
	m.Name = "Visual"
	local props = { CanCollide = false, CanQuery = false, CanTouch = false }
	local function p(name: string, size: Vector3, cf: CFrame, extra: { [string]: any }): BasePart
		local merged = table.clone(props)
		for k, v in extra do
			merged[k] = v
		end
		return Geo.part(m, name, size, cf, merged)
	end
	local upright = CFrame.Angles(0, 0, math.rad(90))
	if id == "flare" then
		p("Tube", Vector3.new(1.4, 0.36, 0.36), CFrame.new(0, 0.7, 0) * upright, { Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(210, 40, 35), Material = Enum.Material.SmoothPlastic })
		p("Cap", Vector3.new(0.25, 0.4, 0.4), CFrame.new(0, 1.5, 0) * upright, { Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(30, 30, 32) })
		p("Label", Vector3.new(0.5, 0.37, 0.37), CFrame.new(0, 0.55, 0) * upright, { Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(240, 210, 60) })
	elseif id == "bandage" then
		p("Box", Vector3.new(1.3, 0.55, 0.9), CFrame.new(0, 0.275, 0), { Color = Color3.fromRGB(235, 235, 228), Material = Enum.Material.SmoothPlastic })
		p("CrossA", Vector3.new(0.6, 0.04, 0.18), CFrame.new(0, 0.57, 0), { Color = Color3.fromRGB(220, 40, 40) })
		p("CrossB", Vector3.new(0.18, 0.04, 0.6), CFrame.new(0, 0.57, 0), { Color = Color3.fromRGB(220, 40, 40) })
	else -- air_can
		p("Bottle", Vector3.new(1.3, 0.55, 0.55), CFrame.new(0, 0.65, 0) * upright, { Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(60, 150, 215), Material = Enum.Material.Metal })
		p("Valve", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 1.45, 0) * upright, { Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(190, 190, 195), Material = Enum.Material.Metal })
		p("Band", Vector3.new(0.2, 0.57, 0.57), CFrame.new(0, 0.9, 0) * upright, { Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(240, 240, 240) })
	end
	m.WorldPivot = CFrame.new()
	return m
end

---------------------------------------------------------------------------
-- Objets posés dans l'hôtel
---------------------------------------------------------------------------

local function pickConsumable(): string
	local total = 0
	for _, def in Consumables.List do
		total += def.weight
	end
	local r = rng:NextNumber() * total
	for _, def in Consumables.List do
		r -= def.weight
		if r <= 0 then
			return def.id
		end
	end
	return Consumables.List[1].id
end

local function give(player: Player, id: string, amount: number): boolean
	local s = states[player]
	local def = Consumables.get(id)
	if not s or not def then
		return false
	end
	local have = s.items[id] or 0
	if have >= def.max then
		return false
	end
	s.items[id] = math.min(def.max, have + amount)
	syncItems(player, s)
	return true
end

local function spawnPickup(id: string, position: Vector3)
	local def = Consumables.get(id) :: Consumables.ConsumableDef
	local hit = Geo.part(folder, `Survival_{id}`, Vector3.new(2.2, 2.2, 2.2), CFrame.new(position + Vector3.new(0, 1.1, 0)), {
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
	})
	local visual = consumableModel(id)
	visual:PivotTo(CFrame.new(position) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
	visual.Parent = hit
	local light = Instance.new("PointLight")
	light.Color = def.color
	light.Range = 6
	light.Brightness = 0.6
	light.Parent = hit
	hit:SetAttribute("ConsumableId", id)
	hit:SetAttribute("BaseCFrame", hit.CFrame)
	hit:AddTag("Loot") -- reflet et surbrillance côté client, comme le butin
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Prendre"
	prompt.ObjectText = def.name
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 30)
	prompt.Parent = hit
	prompt.Triggered:Connect(function(player)
		if not hit.Parent or not isActive(player) then
			return
		end
		if give(player, id, 1) then
			hit:Destroy()
			Noise.emit(position, Tuning.Noise.Pickup, player, "pickup")
			Sfx.event(player, { type = "consumable", id = id, name = def.name, hint = def.hint })
		else
			Sfx.event(player, { type = "toast", text = `Tu portes déjà le maximum : {def.name}`, kind = "bad" })
		end
	end)
end

function Survival.clear()
	folder:ClearAllChildren()
end

function Survival.populate(floorCount: number)
	Survival.clear()
	local lootParts = workspace:FindFirstChild("RunLoot")
	local byFloor: { [number]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		local f = spot:GetAttribute("Floor") :: number?
		if f and f < floorCount and not spot:GetAttribute("Reserved") then
			byFloor[f] = byFloor[f] or {}
			table.insert(byFloor[f], spot :: BasePart)
		end
	end
	local function free(pos: Vector3): boolean
		if lootParts then
			for _, p in lootParts:GetChildren() do
				if p:IsA("BasePart") and (p.Position - pos).Magnitude < 4 then
					return false
				end
			end
		end
		return true
	end
	for f, list in byFloor do
		local placed = 0
		for _ = 1, #list do
			if placed >= Tuning.Survival.ConsumablesPerFloor then
				break
			end
			local spot = list[rng:NextInteger(1, #list)]
			local pos = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
			if free(pos) then
				spawnPickup(pickConsumable(), pos)
				placed += 1
			end
		end
	end
end

---------------------------------------------------------------------------
-- Objets lancés
---------------------------------------------------------------------------

local function throwObject(player: Player, id: string, direction: Vector3): BasePart?
	local root = rootOf(player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not root or not head then
		return nil
	end
	local dir = Vector3.new(direction.X, math.clamp(direction.Y, -0.4, 0.8), direction.Z)
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = dir.Unit
	local body = Instance.new("Part")
	body.Name = `Thrown_{id}`
	body.Size = Vector3.new(0.9, 0.9, 0.9)
	body.Shape = Enum.PartType.Ball
	body.Transparency = 1
	body.CanCollide = true
	body.CanQuery = false
	body.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.8, 0.15, 1, 1)
	body.CFrame = CFrame.new(head.Position + dir * 2)
	local visual = consumableModel(id)
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
		end
	end
	visual:PivotTo(body.CFrame * CFrame.new(0, -0.45, 0))
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = body
			weld.Part1 = d
			weld.Parent = d
		end
	end
	visual.Parent = body
	body.Parent = folder
	body:SetNetworkOwner(nil)
	body.AssemblyLinearVelocity = dir * 48 + Vector3.new(0, 14, 0) + root.AssemblyLinearVelocity * 0.5
	body.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
	return body
end

local function settle(body: BasePart, maxTime: number)
	local t = 0
	while body.Parent and t < maxTime do
		t += task.wait(0.1)
		if t > 0.5 and body.AssemblyLinearVelocity.Magnitude < 2 then
			break
		end
	end
end

local function useLure(player: Player, dir: Vector3)
	local body = throwObject(player, "lure_duck", dir)
	if not body then
		return
	end
	task.spawn(function()
		settle(body, 2)
		local endAt = os.clock() + 9
		while body.Parent and os.clock() < endAt do
			Sfx.at("DuckSqueak", body.Position) -- sans auteur : le monstre cherche le canard, pas le lanceur
			task.wait(1.1)
		end
		if body.Parent then
			body:Destroy()
		end
	end)
end

local function useFlare(player: Player, dir: Vector3)
	local body = throwObject(player, "flare", dir)
	if not body then
		return
	end
	task.spawn(function()
		task.wait(0.15)
		Sfx.at("FlareIgnite", body.Position)
		local burn = Tuning.Monster.FlareRadius
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 60, 45)
		light.Range = 26
		light.Brightness = 3.5
		light.Shadows = true
		light.Parent = body
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 120, 80), Color3.fromRGB(255, 40, 30))
		sparks.LightEmission = 1
		sparks.Rate = 40
		sparks.Lifetime = NumberRange.new(0.3, 0.8)
		sparks.Speed = NumberRange.new(3, 7)
		sparks.SpreadAngle = Vector2.new(35, 35)
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparks.Acceleration = Vector3.new(0, -12, 0)
		sparks.Parent = body
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(255, 120, 110))
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		smoke.Rate = 6
		smoke.Lifetime = NumberRange.new(2, 3)
		smoke.Speed = NumberRange.new(1, 2)
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) })
		smoke.Parent = body
		body:SetAttribute("Radius", burn)
		body:SetAttribute("BurnsUntil", workspace:GetServerTimeNow() + 15)
		body:AddTag("Flare")
		task.wait(15)
		if body.Parent then
			sparks.Enabled = false
			smoke.Enabled = false
			body:RemoveTag("Flare")
			for i = 1, 10 do
				light.Brightness = 3.5 * (1 - i / 10)
				task.wait(0.1)
			end
			body:Destroy()
		end
	end)
end

-- Fusées allumées (pour le monstre) : { position, radius }
function Survival.flares(): { { position: Vector3, radius: number } }
	local out = {}
	for _, f in CollectionService:GetTagged("Flare") do
		if f:IsA("BasePart") and f.Parent then
			table.insert(out, { position = f.Position, radius = (f:GetAttribute("Radius") :: number?) or Tuning.Monster.FlareRadius })
		end
	end
	return out
end

local function onUse(player: Player, id: any, direction: any)
	if typeof(id) ~= "string" or not isActive(player) then
		return
	end
	local s = states[player]
	local def = Consumables.get(id)
	if not s or not def or not def.action then
		return
	end
	local now = os.clock()
	if now - s.lastUse < 0.5 then
		return
	end
	if (s.items[id] or 0) <= 0 then
		Sfx.event(player, { type = "toast", text = `Plus de {def.name}`, kind = "bad" })
		return
	end
	local dir = if typeof(direction) == "Vector3" and direction.Magnitude == direction.Magnitude then direction else Vector3.zero
	if dir.Magnitude > 1.5 then
		dir = dir.Unit
	end
	if id == "bandage" then
		if s.wounds <= 0 then
			Sfx.event(player, { type = "toast", text = "Tu n'es pas blessé", kind = "info" })
			return
		end
		s.wounds -= 1
		player:SetAttribute("Wounds", s.wounds)
		Sfx.to(player, "Bandage")
		Sfx.event(player, { type = "healed", wounds = s.wounds })
	elseif id == "lure_duck" then
		useLure(player, dir)
	elseif id == "flare" then
		useFlare(player, dir)
	end
	s.lastUse = now
	s.items[id] -= 1
	syncItems(player, s)
end

---------------------------------------------------------------------------
-- API pour l'expédition
---------------------------------------------------------------------------

-- Début d'expédition : jauge pleine, blessures soignées, canards de départ.
function Survival.begin(player: Player)
	local s = newState()
	local sprintDef = Upgrades.get("sprint")
	local lureDef = Upgrades.get("lure")
	s.duration = Tuning.Sprint.Duration + Profile.level(player, "sprint") * (if sprintDef then sprintDef.effect else 0)
	s.items.lure_duck = 1 + Profile.level(player, "lure") * (if lureDef then lureDef.effect else 0)
	states[player] = s
	player:SetAttribute("Stamina", 1)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("Wounds", 0)
	player:SetAttribute("Noise", 0)
	player:SetAttribute("NoisePeak", 0)
	syncItems(player, s)
end

-- Fin de parcours : les objets de survie ne sont pas conservés.
function Survival.finish(player: Player)
	local s = states[player]
	if s then
		s.items = {}
		s.wounds = 0
		s.sprinting = false
		syncItems(player, s)
	end
	player:SetAttribute("Wounds", 0)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("Stamina", 1)
end

-- Appelé chaque image pour un joueur actif. Renvoie la vitesse de marche à appliquer.
function Survival.tick(player: Player, dt: number, root: BasePart, hum: Humanoid, inWater: boolean, baseSpeed: number): number
	local s = states[player]
	if not s then
		return baseSpeed
	end
	local flatVel = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
	local moving = hum.MoveDirection.Magnitude > 0.1 and flatVel > 1.5
	local now = os.clock()

	-- Endurance
	local canSprint = s.wantSprint and moving and s.stamina > 0 and not s.exhausted
	s.sprinting = canSprint
	if s.sprinting then
		s.stamina = math.max(0, s.stamina - dt / s.duration)
		s.lastSprint = now
		if s.stamina <= 0 then
			s.exhausted = true
			s.sprinting = false
			Sfx.to(player, "OutOfBreath")
		end
	elseif now - s.lastSprint > Tuning.Sprint.RegenDelay then
		s.stamina = math.min(1, s.stamina + dt / Tuning.Sprint.RegenTime)
	end
	if s.exhausted and s.stamina >= Tuning.Sprint.ExhaustedUntil then
		s.exhausted = false
	end
	local rounded = math.floor(s.stamina * 50 + 0.5) / 50
	if player:GetAttribute("Stamina") ~= rounded then
		player:SetAttribute("Stamina", rounded)
	end
	if player:GetAttribute("Sprinting") ~= s.sprinting then
		player:SetAttribute("Sprinting", s.sprinting)
	end

	-- Bruit des pas
	local level = 0
	if moving then
		local range = if s.sprinting
			then (if inWater then Tuning.Noise.SprintWater else Tuning.Noise.Sprint)
			else (if inWater then Tuning.Noise.WalkWater else Tuning.Noise.Walk)
		level = math.clamp(range / 50, 0, 1)
		s.stepTimer -= dt
		if s.stepTimer <= 0 then
			s.stepTimer = Tuning.Noise.StepInterval * (if s.sprinting then 0.75 else 1)
			Noise.emit(root.Position - Vector3.new(0, 3, 0), range, player, if s.sprinting then "sprint" else "step")
		end
	else
		s.stepTimer = math.min(s.stepTimer, 0.15)
	end
	local peak = math.max(0, ((player:GetAttribute("NoisePeak") :: number?) or 0) - dt * 0.8)
	player:SetAttribute("NoisePeak", peak)
	local shown = math.floor(math.max(level, peak) * 20 + 0.5) / 20
	if player:GetAttribute("Noise") ~= shown then
		player:SetAttribute("Noise", shown)
	end

	-- Vitesse
	local speed = baseSpeed
	if s.sprinting then
		speed = if inWater then baseSpeed * Tuning.Sprint.WaterBonus else Tuning.Sprint.Speed
	end
	if now < s.adrenalineUntil and not inWater then
		speed = math.max(speed, Tuning.Sprint.AdrenalineSpeed)
	end
	return speed
end

-- Attaque du monstre : renvoie le nombre de blessures après le coup.
function Survival.wound(player: Player): number
	local s = states[player]
	if not s then
		return Tuning.Survival.WoundsToDie
	end
	s.wounds += 1
	s.adrenalineUntil = os.clock() + Tuning.Sprint.AdrenalineTime
	s.stamina = 1
	s.exhausted = false
	player:SetAttribute("Wounds", s.wounds)
	return s.wounds
end

-- Plus d'air : une mini bouteille se déclenche toute seule si le joueur en a une.
function Survival.tryAutoAir(player: Player): boolean
	local s = states[player]
	if not s or (s.items.air_can or 0) <= 0 then
		return false
	end
	s.items.air_can -= 1
	syncItems(player, s)
	Sfx.to(player, "AirCan")
	Sfx.event(player, { type = "toast", text = "Mini bouteille d'air utilisée !", kind = "good" })
	return true
end

function Survival.init()
	folder = workspace:FindFirstChild("RunSurvival") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RunSurvival"
		folder.Parent = workspace
	end

	-- Modèles pour les cases de l'interface
	local templates = ReplicatedStorage:FindFirstChild("ItemTemplates")
	if not templates then
		templates = Instance.new("Folder")
		templates.Name = "ItemTemplates"
		templates.Parent = ReplicatedStorage
	end
	for _, def in Consumables.List do
		if not (templates :: Instance):FindFirstChild(def.id) then
			local m = consumableModel(def.id)
			m.Name = def.id
			m.Parent = templates
		end
	end

	Net.get(Net.Names.Sprint).OnServerEvent:Connect(function(player, want)
		local s = states[player]
		if s and typeof(want) == "boolean" then
			s.wantSprint = want
		end
	end)
	Net.get(Net.Names.UseItem).OnServerEvent:Connect(onUse)

	local function onPlayer(player: Player)
		states[player] = newState()
		player.DevEnableMouseLock = false -- Maj sert au sprint, pas au verrouillage de la souris
		player:SetAttribute("Stamina", 1)
		player:SetAttribute("Wounds", 0)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid") :: Humanoid
			hum.StateChanged:Connect(function(_, new)
				if new == Enum.HumanoidStateType.Landed and isActive(player) then
					local root = rootOf(player)
					if root then
						Noise.emit(root.Position, Tuning.Noise.Land, player, "land")
					end
				end
			end)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Survival
