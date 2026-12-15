--!strict
-- Verrous d'étage : monter n'est jamais gratuit. À chaque partie, chaque étage tire
-- un verrou parmi Floors[i].locks :
--   key    : les grilles d'escalier sont fermées ; la clé de l'étage est cachée dans une pièce.
--   fuse   : coupure de courant (lumières du couloir éteintes, grilles bloquées) ; il faut
--            trouver un fusible et le remettre dans le tableau électrique près de l'escalier.
--   rubble : un des escaliers est effondré ; il faut trouver l'autre (exige 2 escaliers).
-- Le toit : la radio n'a plus de batterie ; elle est cachée au 4e ou au 5e.
-- La progression est commune au groupe. L'objectif de chaque étage est publié dans
-- ReplicatedStorage (attribut Objective_<étage>) pour l'interface.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Floors = require(Config:WaitForChild("Floors"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))
local ItemMeshes = require(Config:WaitForChild("ItemMeshes"))

local Objectives = {}

type FloorState = { lock: string, solved: boolean, gates: { Model }, fuseBox: BasePart? }

local rng = Random.new()
local folder: Folder? = nil
local floors: { [number]: FloorState } = {}
local hasBattery = false
local batteryHint: { floor: number, text: string }? = nil
local say: (Player?, string, string?) -> () = function() end

local HAZARD = Color3.fromRGB(240, 190, 30)
local STEEL = Color3.fromRGB(95, 100, 108)

local TEXT = {
	key = "Escalier fermé : trouve la clé de l'étage",
	fuse = "Coupure de courant : trouve un fusible pour le tableau électrique",
	rubble = "Un escalier s'est effondré : trouve l'autre escalier",
	open = "Escalier ouvert : monte !",
	battery = "La radio n'a plus de batterie : elle est cachée au 4e ou au 5e",
	batteryOk = "Batterie installée : appelle les secours à la radio",
}

local function publish(floor: number, text: string)
	ReplicatedStorage:SetAttribute(`Objective_{floor}`, text)
end

local function setFloorPower(floor: number, on: boolean)
	for _, fixture in CollectionService:GetTagged("FloorLight") do
		if fixture:GetAttribute("Floor") == floor and fixture:IsA("BasePart") then
			local light = fixture:FindFirstChildWhichIsA("Light")
			if light then
				light.Enabled = on
			end
			if fixture:GetAttribute("BaseMaterial") == nil then
				fixture:SetAttribute("BaseMaterial", fixture.Material.Name)
			end
			fixture.Material = if on then (Enum.Material :: any)[fixture:GetAttribute("BaseMaterial")] else Enum.Material.SmoothPlastic
		end
	end
end

---------------------------------------------------------------------------
-- Grilles d'escalier
---------------------------------------------------------------------------

local function makeGate(slot: BasePart, kind: string): Model
	local axis = slot:GetAttribute("Axis") :: string
	local width = slot:GetAttribute("Width") :: number
	local height = slot:GetAttribute("Height") :: number
	local out = Vector3.new(slot:GetAttribute("OutX") :: number, 0, slot:GetAttribute("OutZ") :: number)
	local along = if axis == "X" then Vector3.xAxis else Vector3.zAxis
	local model = Instance.new("Model")
	model.Name = "StairGate"
	local center = slot.Position
	local frame = CFrame.lookAt(center, center + out)

	if kind == "rubble" then
		-- Éboulis infranchissable devant l'escalier
		for k = 1, 16 do
			local s = rng:NextNumber(2.5, 5)
			local p = Geo.part(model, "Rubble", Vector3.new(s, s * 0.8, s), frame * CFrame.new(rng:NextNumber(-width / 2, width / 2), -height / 2 + rng:NextNumber(0, 7), rng:NextNumber(-1, 2.5)) * CFrame.Angles(rng:NextNumber(0, 2), rng:NextNumber(0, 2), 0), {
				Color = Color3.fromRGB(140, 132, 125):Lerp(Color3.fromRGB(95, 90, 85), rng:NextNumber()),
				Material = Enum.Material.Slate,
			})
			if k % 3 == 0 then
				p.Shape = Enum.PartType.Ball
			end
		end
		Geo.part(model, "Blocker", Vector3.new(width, height, 1), frame, { Transparency = 1 })
		Geo.plate(model, "Sign", center + out * 1.2 + Vector3.new(0, 1.5, 0), out, Vector2.new(6, 1.2), "ESCALIER EFFONDRÉ", Color3.fromRGB(255, 80, 60), Color3.fromRGB(30, 25, 25))
		model.Parent = folder
		return model
	end

	-- Rideau métallique à lames + bandes de danger + voyant
	local shutter = Geo.part(model, "Shutter", Vector3.new(width, height, 0.4), frame, { Color = STEEL, Material = Enum.Material.DiamondPlate })
	for k = 1, math.floor(height / 1.2) do
		Geo.part(model, "Slat", Vector3.new(width, 0.12, 0.5), frame * CFrame.new(0, -height / 2 + k * 1.2, 0), { Color = STEEL:Lerp(Color3.new(0, 0, 0), 0.25), Material = Enum.Material.Metal, CanCollide = false })
	end
	Geo.part(model, "Hazard", Vector3.new(width, 0.8, 0.5), frame * CFrame.new(0, -height / 2 + 0.4, 0), { Color = HAZARD, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	local lamp = Geo.part(model, "StatusLamp", Vector3.new(0.6, 0.6, 0.3), frame * CFrame.new(width / 2 - 1, height / 2 - 1.5, -0.35), { Color = Color3.fromRGB(255, 50, 40), Material = Enum.Material.Neon, CanCollide = false })
	Geo.light(lamp, Color3.fromRGB(255, 50, 40), 1.5, 8)
	local text = if kind == "key" then "CLÉ DE L'ÉTAGE REQUISE" else "HORS TENSION"
	Geo.plate(model, "Sign", center + out * 0.35 + Vector3.new(0, 1.8, 0), out, Vector2.new(7, 1.2), text, Color3.fromRGB(255, 220, 80), Color3.fromRGB(30, 28, 25))
	if kind == "key" then
		Geo.part(model, "Padlock", Vector3.new(1, 1.2, 0.5), frame * CFrame.new(0, -height / 2 + 3, -0.4), { Color = Color3.fromRGB(200, 170, 60), Material = Enum.Material.Metal })
	end
	shutter:SetAttribute("Floor", slot:GetAttribute("Floor"))
	model.PrimaryPart = shutter
	model.Parent = folder
	Geo.cleanZFighting(model)
	return model
end

local function openGate(gate: Model)
	local shutter = gate.PrimaryPart
	if not shutter then
		gate:Destroy()
		return
	end
	Sfx.at("ShutterOpen", shutter.Position)
	local lamp = gate:FindFirstChild("StatusLamp") :: BasePart?
	if lamp then
		lamp.Color = Color3.fromRGB(80, 255, 120)
		local l = lamp:FindFirstChildWhichIsA("Light")
		if l then
			(l :: PointLight).Color = Color3.fromRGB(80, 255, 120)
		end
	end
	for _, d in gate:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			if d.Name ~= "StatusLamp" then
				TweenService:Create(d, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = d.CFrame + Vector3.new(0, 11, 0) }):Play()
			end
		end
	end
	task.delay(1.8, function()
		gate:Destroy()
	end)
end

local function solve(floor: number, player: Player?)
	local st = floors[floor]
	if not st or st.solved then
		return
	end
	st.solved = true
	for _, gate in st.gates do
		openGate(gate)
	end
	if st.lock == "fuse" then
		setFloorPower(floor, true)
	end
	local hint = batteryHint
	if hint and hint.floor == floor and not hasBattery then
		publish(floor, `{TEXT.open} · {hint.text}`)
	else
		publish(floor, TEXT.open)
	end
	local who = if player then player.DisplayName else "Quelqu'un"
	say(nil, `{who} a ouvert l'escalier de l'étage {floor} !`, "good")
end

---------------------------------------------------------------------------
-- Objets d'objectif (clé, fusible, batterie)
---------------------------------------------------------------------------

local function objectModel(kind: string, at: Vector3): BasePart
	local hit = Geo.part(folder, `Objective_{kind}`, Vector3.new(2.6, 2.6, 2.6), CFrame.new(at + Vector3.new(0, 0.3, 0)), {
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
	})
	local base = at - Vector3.new(0, 0.8, 0)
	local color, light
	local GLOW = { key = Color3.fromRGB(255, 210, 80), fuse = Color3.fromRGB(80, 200, 255), battery = Color3.fromRGB(120, 255, 90) }
	if ItemMeshes[kind] then
		-- Modèle 3D texturé (Config.ItemMeshes), posé au sol
		color = GLOW[kind] or Color3.new(1, 1, 1)
		light = color
		local m = ItemModels.build(kind, color)
		m:PivotTo(CFrame.new(base) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
		m.Parent = hit
	elseif kind == "key" then
		color = Color3.fromRGB(255, 210, 80)
		Geo.part(hit, "KeyRing", Vector3.new(0.2, 1.1, 1.1), CFrame.new(base + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, math.rad(90), 0), { Color = color, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false })
		Geo.part(hit, "KeyShaft", Vector3.new(0.25, 1.6, 0.25), CFrame.new(base + Vector3.new(0, 0.6, 0)), { Color = color, Material = Enum.Material.Metal, CanCollide = false })
		Geo.part(hit, "KeyTooth", Vector3.new(0.6, 0.25, 0.25), CFrame.new(base + Vector3.new(0.3, 0.1, 0)), { Color = color, Material = Enum.Material.Metal, CanCollide = false })
		Geo.part(hit, "Tag", Vector3.new(0.7, 0.9, 0.05), CFrame.new(base + Vector3.new(0.5, 1.8, 0)) * CFrame.Angles(0, 0, 0.3), { Color = Color3.fromRGB(200, 40, 40), CanCollide = false })
		light = color
	elseif kind == "fuse" then
		color = Color3.fromRGB(80, 200, 255)
		Geo.part(hit, "FuseBody", Vector3.new(1.8, 0.7, 0.7), CFrame.new(base + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(230, 230, 220), Material = Enum.Material.Glass, Transparency = 0.2, Shape = Enum.PartType.Cylinder, CanCollide = false })
		Geo.part(hit, "FuseCore", Vector3.new(1.2, 0.25, 0.25), CFrame.new(base + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), { Color = color, Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, CanCollide = false })
		for _, dy in { 0, 1.8 } do
			Geo.part(hit, "FuseCap", Vector3.new(0.3, 0.8, 0.8), CFrame.new(base + Vector3.new(0, dy, 0)) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(190, 160, 80), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
		light = color
	else
		color = Color3.fromRGB(120, 255, 90)
		Geo.part(hit, "BatteryBody", Vector3.new(1.8, 1.6, 1.2), CFrame.new(base + Vector3.new(0, 0.8, 0)), { Color = Color3.fromRGB(40, 40, 46), Material = Enum.Material.Metal, CanCollide = false })
		Geo.part(hit, "BatteryBand", Vector3.new(1.85, 0.4, 1.25), CFrame.new(base + Vector3.new(0, 1.1, 0)), { Color = color, Material = Enum.Material.Neon, CanCollide = false })
		Geo.part(hit, "BatteryHandle", Vector3.new(1.2, 0.2, 0.2), CFrame.new(base + Vector3.new(0, 1.9, 0)), { Color = Color3.fromRGB(30, 30, 34), CanCollide = false })
		light = color
	end
	-- Halo vertical repérable de loin : colonne douce, cœur fin, étincelles et lumière
	local beam = Geo.part(hit, "Beam", Vector3.new(0.35, 9, 0.35), CFrame.new(base + Vector3.new(0, 4.5, 0)), {
		Color = light,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		CastShadow = false,
	})
	Geo.part(hit, "Aura", Vector3.new(9, 1.6, 1.6), CFrame.new(base + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Color = light,
		Material = Enum.Material.Neon,
		Transparency = 0.86,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		CastShadow = false,
	})
	Geo.light(beam, light, 3, 16)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(light)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new(0.2)
	sparks.Rate = 12
	sparks.Lifetime = NumberRange.new(1.2, 2)
	sparks.Speed = NumberRange.new(1.5, 3)
	sparks.SpreadAngle = Vector2.new(25, 25)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = hit

	-- Repère au-dessus de l'objet : visible à travers les murs quand on est proche, puis
	-- de partout sur l'étage au bout d'un moment (géré par le client, Hud).
	local label = if kind == "key" then "CLÉ" elseif kind == "fuse" then "FUSIBLE" else "BATTERIE"
	local bb = Instance.new("BillboardGui")
	bb.Name = "Marker"
	bb.Size = UDim2.fromOffset(90, 44)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 45
	bb.Enabled = false
	bb.Parent = hit
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0)
	dot.Position = UDim2.fromScale(0.5, 0)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.Rotation = 45
	dot.BackgroundColor3 = light
	dot.BorderSizePixel = 0
	dot.Parent = bb
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.4
	stroke.Thickness = 2
	stroke.Parent = dot
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(0, 20)
	t.Size = UDim2.new(1, 0, 0, 20)
	t.Text = label
	t.TextColor3 = light
	t.TextStrokeTransparency = 0.3
	t.TextSize = 16
	t.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
	t.Parent = bb

	hit:AddTag("ObjectiveItem")
	return hit
end

-- Où chercher : libellé lisible de la pièce d'un point d'apparition
local ROOM_LABEL = {
	Suite = "dans une suite",
	Standard = "dans une chambre",
	Small = "dans une petite chambre",
	Core = "dans un local de service",
	Center = "dans la grande pièce centrale",
	Hall = "dans le hall",
}

local function spotsFor(floor: number, minDistFrom: { Vector3 }, roomKinds: { [string]: boolean }?): { BasePart }
	local list = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		if spot:GetAttribute("Floor") == floor and not spot:GetAttribute("Reserved") then
			local kind = spot:GetAttribute("RoomKind") :: string
			if roomKinds and not roomKinds[kind] then
				continue
			end
			local far = true
			for _, p in minDistFrom do
				if ((spot :: BasePart).Position - p).Magnitude < Tuning.Objectives.MinDistanceFromStairs then
					far = false
				end
			end
			if far then
				table.insert(list, spot :: BasePart)
			end
		end
	end
	return list
end

local function placeObject(floor: number, kind: string, avoid: { Vector3 }, roomKinds: { [string]: boolean }?, onTaken: (Player) -> ()): string?
	local candidates = spotsFor(floor, avoid, roomKinds)
	if #candidates == 0 then
		candidates = spotsFor(floor, {}, nil)
	end
	if #candidates == 0 then
		return nil
	end
	local spot = candidates[rng:NextInteger(1, #candidates)]
	spot:SetAttribute("Reserved", true)
	local obj = objectModel(kind, spot.Position)
	obj:SetAttribute("Floor", floor)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if kind == "key" then "Prendre la clé de l'étage" elseif kind == "fuse" then "Prendre le fusible" else "Prendre la batterie"
	prompt.ObjectText = "Objectif"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 30)
	prompt.Parent = obj
	prompt.Triggered:Connect(function(player)
		if not obj.Parent then
			return
		end
		Sfx.at("Pickup", obj.Position)
		obj:Destroy()
		onTaken(player)
	end)
	return ROOM_LABEL[(spot:GetAttribute("RoomKind") :: string?) or ""]
end

---------------------------------------------------------------------------
-- Cycle de partie
---------------------------------------------------------------------------

function Objectives.init(sayFn: (Player?, string, string?) -> ())
	say = sayFn
end

function Objectives.clear()
	if folder then
		folder:ClearAllChildren()
	end
	for floor in floors do
		setFloorPower(floor, true)
	end
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		spot:SetAttribute("Reserved", nil)
	end
	floors = {}
	hasBattery = false
	batteryHint = nil
	for i = 1, #Floors do
		ReplicatedStorage:SetAttribute(`Objective_{i}`, nil)
	end
end

function Objectives.hasBattery(): boolean
	return hasBattery
end

-- Tire et installe les verrous d'une nouvelle partie. À appeler avant Loot.populate
-- (les objets d'objectif réservent leurs emplacements).
function Objectives.setup()
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RunObjectives"
		f.Parent = workspace
		folder = f
	end
	Objectives.clear()

	local gatesByFloor: { [number]: { BasePart } } = {}
	for _, slot in CollectionService:GetTagged("StairGate") do
		local f = slot:GetAttribute("Floor") :: number
		gatesByFloor[f] = gatesByFloor[f] or {}
		table.insert(gatesByFloor[f], slot :: BasePart)
	end

	for floor, def in Floors do
		local slots = gatesByFloor[floor]
		if not slots or #slots == 0 or not def.locks or #def.locks == 0 then
			continue
		end
		local options = {}
		for _, l in def.locks do
			if l ~= "rubble" or #slots >= 2 then
				table.insert(options, l)
			end
		end
		local lock = options[rng:NextInteger(1, #options)]
		local st: FloorState = { lock = lock, solved = false, gates = {} }
		floors[floor] = st
		local stairPositions = {}
		for _, s in slots do
			table.insert(stairPositions, s.Position)
		end

		if lock == "rubble" then
			-- Un escalier bloqué pour la partie ; l'autre reste libre.
			local blocked = slots[rng:NextInteger(1, #slots)]
			makeGate(blocked, "rubble")
			st.solved = true
			publish(floor, TEXT.rubble)
		else
			for _, s in slots do
				table.insert(st.gates, makeGate(s, lock))
			end
			publish(floor, TEXT[lock])
			if lock == "key" then
				local where = placeObject(floor, "key", stairPositions, nil, function(player)
					say(nil, `{player.DisplayName} a trouvé la clé de l'étage {floor}`, "good")
					solve(floor, player)
				end)
				if where then
					publish(floor, `{TEXT.key} ({where})`)
				end
			else
				setFloorPower(floor, false)
				-- Tableau électrique à côté de la première grille
				local s = slots[1]
				local out = Vector3.new(s:GetAttribute("OutX") :: number, 0, s:GetAttribute("OutZ") :: number)
				local along = Vector3.new(-out.Z, 0, out.X)
				local w = s:GetAttribute("Width") :: number
				local h = s:GetAttribute("Height") :: number
				local boxPos = s.Position + along * (w / 2 + 1.8) + out * 0.9 - Vector3.new(0, h / 2 - 4.5, 0)
				local box = Geo.part(folder, "FuseBox", Vector3.new(2.4, 3.2, 0.8), CFrame.lookAt(boxPos, boxPos + out), { Color = Color3.fromRGB(130, 135, 120), Material = Enum.Material.Metal })
				local led = Geo.part(box, "Led", Vector3.new(0.4, 0.4, 0.1), CFrame.lookAt(boxPos + out * 0.45 + Vector3.new(0, 1.1, 0), boxPos + out * 2), { Color = Color3.fromRGB(255, 50, 40), Material = Enum.Material.Neon, CanCollide = false })
				Geo.light(led, Color3.fromRGB(255, 60, 40), 1, 6)
				led:AddTag("Flicker")
				Geo.plate(box, "Label", boxPos + out * 0.45 - Vector3.new(0, 0.4, 0), out, Vector2.new(2.2, 0.8), "⚡ TABLEAU", Color3.fromRGB(255, 220, 80), Color3.fromRGB(40, 40, 40))
				st.fuseBox = box
				local fuseFound = false -- commun au groupe : pas de blocage si celui qui le porte se noie
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = "Remettre le fusible"
				prompt.ObjectText = "Tableau électrique"
				prompt.HoldDuration = 1.5
				prompt.MaxActivationDistance = 8
				prompt.RequiresLineOfSight = false
				prompt.Parent = box
				prompt.Triggered:Connect(function(player)
					if st.solved then
						return
					end
					if fuseFound then
						fuseFound = false
						led.Color = Color3.fromRGB(80, 255, 120)
						led:RemoveTag("Flicker")
						Sfx.at("FuseInsert", box.Position)
						solve(floor, player)
					else
						say(player, "Il te faut un fusible : fouille les pièces de l'étage.", "bad")
					end
				end)
				local where = placeObject(floor, "fuse", stairPositions, nil, function(player)
					fuseFound = true
					publish(floor, "Fusible trouvé : remets-le dans le tableau électrique près de l'escalier")
					say(nil, `{player.DisplayName} a trouvé un fusible (étage {floor}) : direction le tableau électrique !`, "good")
				end)
				if where then
					publish(floor, `{TEXT.fuse} ({where})`)
				end
			end
		end
	end

	-- Toit : batterie de la radio, cachée dans une suite ou un cœur d'étage du 4e/5e.
	local roof = #Floors
	publish(roof, TEXT.battery)
	local batteryFloor = rng:NextInteger(math.max(1, roof - 2), roof - 1)
	local where = placeObject(batteryFloor, "battery", {}, { Suite = true, Center = true }, function(player)
		hasBattery = true
		publish(roof, TEXT.batteryOk)
		local bst = floors[batteryFloor]
		if not bst or bst.solved then
			publish(batteryFloor, "Batterie récupérée : monte jusqu'au toit !")
		end
		say(nil, `{player.DisplayName} a récupéré la batterie de la radio !`, "good")
	end)
	-- L'étage de la batterie le signale aussi (une fois l'escalier ouvert, sinon il garde son verrou)
	if where then
		batteryHint = { floor = batteryFloor, text = `La batterie de la radio est ici, {where}` }
		local st = floors[batteryFloor]
		if not st or st.solved then
			local current = (ReplicatedStorage:GetAttribute(`Objective_{batteryFloor}`) :: string?) or TEXT.open
			publish(batteryFloor, `{current} · La batterie de la radio est ici, {where}`)
		end
	end
end

-- Debug : ouvre tout (tests automatisés).
function Objectives.debugSolveAll()
	for floor in floors do
		solve(floor, nil)
	end
	hasBattery = true
	publish(#Floors, TEXT.batteryOk)
end

function Objectives.debugState()
	local out = {}
	for floor, st in floors do
		out[tostring(floor)] = { lock = st.lock, solved = st.solved }
	end
	return { floors = out, battery = hasBattery }
end

return Objectives
