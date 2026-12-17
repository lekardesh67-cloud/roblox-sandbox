--!strict
-- Ambiance locale (ce client uniquement) : pluie, éclairs et tonnerre, nappes sonores,
-- lumières qui grésillent ou éclatent, frayeurs, étalonnage par étage, vignette,
-- vue sous l'eau, caméra rapprochée dans l'hôtel, butin mis en valeur.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))
local Items = require(Config:WaitForChild("Items"))
local Mood = require(Config:WaitForChild("PortMood"))
local Net = require(Shared:WaitForChild("Net"))

local Audio = require(script.Parent:WaitForChild("Audio"))
local Flashlight = require(script.Parent:WaitForChild("Flashlight"))

local Ambience = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local rng = Random.new()

local ROOF_Y = B.Origin.Y + (#Floors - 1) * B.FloorHeight
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function insideHotel(p: Vector3): boolean
	local o = B.Origin
	return p.X > o.X - 1 and p.X < o.X + B.Size.X + 1 and p.Z > o.Z - 1 and p.Z < o.Z + B.Size.Z + 1 and p.Y < ROOF_Y - 0.5 and p.Y > o.Y - 2
end

local function inRun(): boolean
	return player:GetAttribute("Status") == "active"
end

local function currentFloor(): number
	return (player:GetAttribute("Floor") :: number?) or 1
end

---------------------------------------------------------------------------
-- Secousses de caméra
---------------------------------------------------------------------------

local shakeUntil, shakeStart, shakeMag = 0, 0, 0

function Ambience.shake(magnitude: number, duration: number)
	local now = os.clock()
	if now < shakeUntil and magnitude < shakeMag then
		return
	end
	shakeStart, shakeUntil, shakeMag = now, now + duration, magnitude
end

local function startShake()
	RunService:BindToRenderStep("AmbienceShake", Enum.RenderPriority.Camera.Value + 1, function()
		local now = os.clock()
		if now >= shakeUntil then
			return
		end
		local k = 1 - (now - shakeStart) / (shakeUntil - shakeStart)
		local m = shakeMag * k * k
		local t = now * 28
		camera.CFrame *= CFrame.Angles(math.noise(t, 1.3) * m * 0.05, math.noise(t, 7.1) * m * 0.05, math.noise(t, 4.7) * m * 0.03)
	end)
end

---------------------------------------------------------------------------
-- Pluie
---------------------------------------------------------------------------

local function makeRain(): (Part, { ParticleEmitter })
	local holder = Instance.new("Part")
	holder.Name = "RainEmitter"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(90, 1, 90)
	local emitters = {}
	for k, spec in { { rate = 900, size = 0.09, alpha = 0.35 }, { rate = 250, size = 0.16, alpha = 0.55 } } do
		local e = Instance.new("ParticleEmitter")
		e.Name = `Rain{k}`
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Rate = spec.rate
		e.Lifetime = NumberRange.new(0.8, 1.1)
		e.Speed = NumberRange.new(85, 110)
		e.Size = NumberSequence.new(spec.size)
		e.Squash = NumberSequence.new(3)
		e.Transparency = NumberSequence.new(spec.alpha)
		e.Color = ColorSequence.new(Color3.fromRGB(200, 215, 235))
		e.LightEmission = 0.2
		e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		e.Acceleration = Vector3.new(4, 0, 2)
		e.Parent = holder
		table.insert(emitters, e)
	end
	holder.Parent = camera
	return holder, emitters
end

---------------------------------------------------------------------------
-- Frayeurs
---------------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function refreshRayFilter()
	local list: { Instance } = { camera }
	if player.Character then
		table.insert(list, player.Character)
	end
	local loot = workspace:FindFirstChild("RunLoot")
	if loot then
		table.insert(list, loot)
	end
	rayParams.FilterDescendantsInstances = list
end

local lastFigure = -math.huge

-- Silhouette entrevue au bout du couloir pendant un éclair. Locale, sans effet de jeu :
-- elle annonce ce qui rôde dans l'hôtel.
local function shadowFigure(duration: number): boolean
	if os.clock() - lastFigure < 75 or not inRun() or not insideHotel(camera.CFrame.Position) then
		return false
	end
	refreshRayFilter()
	local camCF = camera.CFrame
	local flatLook = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
	if flatLook.Magnitude < 0.2 then
		return false
	end
	for _ = 1, 6 do
		local yaw = math.rad(rng:NextNumber(-22, 22))
		local dir = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(flatLook.Unit)
		local origin = camCF.Position
		local hit = workspace:Raycast(origin, dir * 70, rayParams)
		local dist = if hit then hit.Distance else 70
		if dist < 24 then
			continue
		end
		local spot = origin + dir * (dist - 3)
		local ground = workspace:Raycast(spot + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), rayParams)
		if not ground then
			continue
		end
		local feet = ground.Position
		local face = CFrame.lookAt(feet, Vector3.new(origin.X, feet.Y, origin.Z))
		local figure = Instance.new("Model")
		figure.Name = "Silhouette"
		local function limb(size: Vector3, offset: CFrame, shape: Enum.PartType?)
			local p = Instance.new("Part")
			p.Size = size
			p.Shape = shape or Enum.PartType.Block
			p.CFrame = face * offset
			p.Color = Color3.fromRGB(4, 4, 5)
			p.Material = Enum.Material.SmoothPlastic
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Parent = figure
		end
		-- Trop grand, trop maigre, bras trop longs : juste assez pour se demander « c'était quoi ? »
		limb(Vector3.new(1.5, 3.2, 0.7), CFrame.new(0, 5.4, 0) * CFrame.Angles(0.08, 0, 0))
		limb(Vector3.new(1.15, 1.35, 1.1), CFrame.new(0.15, 7.6, -0.15) * CFrame.Angles(0, 0, 0.25), Enum.PartType.Ball)
		limb(Vector3.new(0.45, 4.4, 0.45), CFrame.new(-1.05, 4.6, 0) * CFrame.Angles(0, 0, 0.08))
		limb(Vector3.new(0.45, 4.4, 0.45), CFrame.new(1.05, 4.6, 0) * CFrame.Angles(0, 0, -0.06))
		limb(Vector3.new(0.55, 3.8, 0.55), CFrame.new(-0.45, 1.9, 0))
		limb(Vector3.new(0.55, 3.8, 0.55), CFrame.new(0.45, 1.9, 0))
		figure.Parent = workspace
		lastFigure = os.clock()
		task.delay(duration, function()
			figure:Destroy()
		end)
		if rng:NextNumber() < 0.6 then
			task.delay(duration * 0.5, function()
				Audio.play("Stinger", 0.7)
			end)
		end
		Flashlight.glitch(1.2)
		return true
	end
	return false
end

-- Lumières qui grésillent (tag Flicker) et ampoules qui éclatent.
local burst: { [BasePart]: boolean } = {}

local function startFlicker()
	local state: { [Instance]: { light: Light?, base: number, material: Enum.Material, next: number, far: boolean } } = {}
	local function add(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		local light = inst:FindFirstChildWhichIsA("Light")
		state[inst] = { light = light, base = if light then light.Brightness else 0, material = inst.Material, next = 0, far = inst:GetAttribute("FarFlicker") == true }
	end
	for _, inst in CollectionService:GetTagged("Flicker") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("Flicker"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Flicker"):Connect(function(inst)
		state[inst] = nil
	end)
	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		local camPos = camera.CFrame.Position
		for inst, s in state do
			if t < s.next then
				continue
			end
			local part = inst :: BasePart
			if burst[part] then
				state[inst] = nil
				continue
			end
			if not s.far and (part.Position - camPos).Magnitude > 160 then
				s.next = t + 1
				continue
			end
			local off = rng:NextNumber() < 0.35
			if s.light then
				s.light.Brightness = if off then s.base * rng:NextNumber(0, 0.25) else s.base
			end
			part.Material = if off then Enum.Material.SmoothPlastic else s.material
			s.next = t + (if off then rng:NextNumber(0.04, 0.15) else rng:NextNumber(0.1, 2.5))
		end
	end)
end

local function burstNearestBulb(): boolean
	local hotel = workspace:FindFirstChild("Hotel")
	if not hotel then
		return false
	end
	local camPos = camera.CFrame.Position
	local candidates = {}
	for _, d in hotel:GetDescendants() do
		if d:IsA("PointLight") and d.Enabled then
			local part = d.Parent
			if part and part:IsA("BasePart") and part.Name == "CeilingLight" and not burst[part] then
				local dist = (part.Position - camPos).Magnitude
				if dist > 8 and dist < 36 then
					table.insert(candidates, part)
				end
			end
		end
	end
	if #candidates == 0 then
		return false
	end
	local part = candidates[rng:NextInteger(1, #candidates)]
	burst[part] = true
	local light = part:FindFirstChildWhichIsA("PointLight")
	if light then
		light.Enabled = false
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = part.Color:Lerp(Color3.new(0, 0, 0), 0.7)
	Audio.playAt("BulbBurst", part.Position)
	local a = Instance.new("Attachment")
	a.Parent = part
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = SPARKLE
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 150))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.4, 0.9)
	sparks.Speed = NumberRange.new(6, 14)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.EmissionDirection = Enum.NormalId.Bottom
	sparks.Acceleration = Vector3.new(0, -40, 0)
	sparks.Rate = 0
	sparks.Parent = a
	sparks:Emit(28)
	task.delay(2, function()
		a:Destroy()
	end)
	return true
end

-- Un point à distance donnée autour du joueur, à peu près au même niveau.
local function pointAround(minDist: number, maxDist: number): Vector3
	local ang = rng:NextNumber(0, math.pi * 2)
	local d = rng:NextNumber(minDist, maxDist)
	return camera.CFrame.Position + Vector3.new(math.cos(ang) * d, rng:NextNumber(-2, 3), math.sin(ang) * d)
end

local function scareLoop()
	while true do
		task.wait(rng:NextNumber(18, 40))
		if not inRun() or not insideHotel(camera.CFrame.Position) then
			continue
		end
		local roll = rng:NextNumber()
		local deeper = currentFloor() >= 3
		if roll < 0.3 then
			Audio.playAt("DoorSlam", pointAround(25, 55))
		elseif roll < 0.55 then
			Audio.playAt(if rng:NextNumber() < 0.5 then "Creak" else "CreakShort", pointAround(8, 22))
		elseif roll < 0.75 then
			if not burstNearestBulb() then
				Audio.playAt("Creak", pointAround(10, 25))
			end
		elseif roll < 0.88 then
			-- La lampe faiblit quelques secondes, un grésillement passe.
			Flashlight.glitch(rng:NextNumber(1.2, 2.4))
			Audio.play("Spark", 0.5)
		else
			Audio.playAt("MetalGroan", pointAround(30, 60), if deeper then 1 else 0.7)
			Ambience.shake(0.35, 1.4)
		end
	end
end

---------------------------------------------------------------------------
-- Éclairs et tonnerre
---------------------------------------------------------------------------

local function lightning(flash: ColorCorrectionEffect)
	while true do
		task.wait(rng:NextNumber(8, 20))
		if not inRun() then
			continue -- pas d'orage au port : c'est le refuge
		end
		local inside = insideHotel(camera.CFrame.Position)
		local baseOutdoor = Lighting.OutdoorAmbient
		local strikes = rng:NextInteger(1, 3)
		local figureShown = false
		local near = rng:NextNumber() < 0.35
		for k = 1, strikes do
			flash.Brightness = if inside then rng:NextNumber(0.12, 0.25) else rng:NextNumber(0.35, 0.6)
			flash.TintColor = Color3.fromRGB(215, 225, 255)
			Lighting.OutdoorAmbient = Color3.fromRGB(170, 180, 215)
			if k == 1 and inside and not figureShown and rng:NextNumber() < 0.3 then
				figureShown = shadowFigure(0.5)
			end
			task.wait(rng:NextNumber(0.05, 0.11))
			flash.Brightness = 0
			flash.TintColor = Color3.new(1, 1, 1)
			Lighting.OutdoorAmbient = baseOutdoor
			task.wait(rng:NextNumber(0.06, 0.2))
		end
		task.delay(if near then rng:NextNumber(0.15, 0.5) else rng:NextNumber(1, 3), function()
			Audio.play("Thunder", if inside then 0.55 elseif near then 1 else 0.75)
			if near then
				Ambience.shake(if inside then 0.25 else 0.4, 1.1)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Vignette (bords sombres ; rouge quand l'oxygène manque)
---------------------------------------------------------------------------

local function makeVignette(): { Frame }
	local gui = Instance.new("ScreenGui")
	gui.Name = "Vignette"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -10
	local frames = {}
	local specs = {
		{ size = UDim2.new(0.3, 0, 1, 0), pos = UDim2.new(0, 0, 0, 0), rot = 0 },
		{ size = UDim2.new(0.3, 0, 1, 0), pos = UDim2.new(0.7, 0, 0, 0), rot = 180 },
		{ size = UDim2.new(1, 0, 0.32, 0), pos = UDim2.new(0, 0, 0, 0), rot = 90 },
		{ size = UDim2.new(1, 0, 0.32, 0), pos = UDim2.new(0, 0, 0.68, 0), rot = 270 },
	}
	for _, s in specs do
		local f = Instance.new("Frame")
		f.Size = s.size
		f.Position = s.pos
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		local g = Instance.new("UIGradient")
		g.Rotation = s.rot
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = gui
		table.insert(frames, f)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return frames
end

---------------------------------------------------------------------------
-- Butin : posé, immobile, avec un reflet discret et le plus proche surligné
---------------------------------------------------------------------------

local function startLoot()
	local items: { [BasePart]: boolean } = {}
	local function add(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		items[inst] = true
		if not inst:FindFirstChild("Glint") then
			local a = Instance.new("Attachment")
			a.Name = "Glint"
			a.Position = Vector3.new(0, 0.6, 0)
			local e = Instance.new("ParticleEmitter")
			e.Texture = SPARKLE
			-- petit reflet intermittent, visible même dans le noir complet (non éclairé)
			e.Rate = 0.7
			e.Lifetime = NumberRange.new(0.35, 0.5)
			e.Speed = NumberRange.new(0)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.95), NumberSequenceKeypoint.new(1, 0) })
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Brightness = 1.6
			e.Color = ColorSequence.new(Color3.fromRGB(255, 250, 230))
			e.Parent = a
			a.Parent = inst
		end
	end
	for _, inst in CollectionService:GetTagged("Loot") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("Loot"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Loot"):Connect(function(inst)
		items[inst :: BasePart] = nil
	end)

	local highlight = Instance.new("Highlight")
	highlight.Name = "LootFocus"
	highlight.FillTransparency = 0.82
	highlight.OutlineTransparency = 0.15
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = player:WaitForChild("PlayerGui")
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local best: BasePart? = nil
		local bestDist = 13
		if root and inRun() then
			for part in items do
				local d = (part.Position - root.Position).Magnitude
				if d < bestDist then
					best, bestDist = part, d
				end
			end
		end
		local visual = best and best:FindFirstChild("Visual")
		if best and visual then
			local style = Items.Rarities[best:GetAttribute("Rarity") :: string] or Items.Rarities.Common
			highlight.Adornee = visual
			highlight.OutlineColor = style.color
			highlight.FillColor = style.color
			highlight.Enabled = true
		else
			highlight.Adornee = nil
			highlight.Enabled = false
		end
	end)
end

---------------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------------

type Mix = { loop: Audio.Loop?, level: number }

function Ambience.start()
	local flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "LightningFlash"
	flash.Parent = Lighting
	local under = Instance.new("ColorCorrectionEffect")
	under.Name = "Underwater"
	under.Enabled = false
	under.TintColor = Color3.fromRGB(90, 150, 170)
	under.Saturation = -0.3
	under.Contrast = 0.15
	under.Brightness = -0.12
	under.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Name = "UnderwaterBlur"
	blur.Size = 12
	blur.Enabled = false
	blur.Parent = Lighting

	-- Étalonnage propre à l'étage, avec transition douce
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FloorGrade"
	grade.Parent = Lighting
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local baseDensity = if atmo then atmo.Density else 0.4
	local fogTarget = baseDensity
	-- Nuit lisible : un clair de lune bleuté très faible (Lighting.Ambient) laisse deviner
	-- murs, portes et couloirs ; plus généreux aux étages 1 et 2, il s'éteint en montant.
	-- Le réglage « Luminosité » des options (-2 à +2, 0 = notre ambiance) le module.
	local baseAmbient = Lighting.Ambient
	local baseExposure = Lighting.ExposureCompensation
	-- Zone sous les pieds : le clair de lune n'éclaire bien que le chemin principal ;
	-- les autres couloirs sont plus sombres, les pièces annexes presque noires (lampe).
	local ZONE_K = { M = 1, C = 0.62, R = 0.3 }
	local zoneK = 1
	local function zoneAt(): number
		if not inRun() then
			return 1
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hotel = workspace:FindFirstChild("Hotel")
		if not root or not hotel then
			return 1
		end
		local f = currentFloor()
		for _, lvl in hotel:GetChildren() do
			if lvl:GetAttribute("Floor") == f then
				local map = lvl:GetAttribute("ZoneMap") :: string?
				local o = lvl:GetAttribute("ZoneOrigin") :: Vector3?
				local cols = lvl:GetAttribute("ZoneCols") :: number?
				if not map or not o or not cols then
					return 1
				end
				local cx = math.floor((root.Position.X - o.X) / 16)
				local cz = math.floor((root.Position.Z - o.Z) / 16)
				if cx < 0 or cx >= cols or cz < 0 then
					return 1
				end
				local c = string.sub(map, cz * cols + cx + 1, cz * cols + cx + 1)
				return ZONE_K[c] or 1
			end
		end
		return 1
	end
	local function applyGrade()
		local def = if inRun() then Floors[currentFloor()] else nil
		local g = def and def.grade
		TweenService:Create(grade, TweenInfo.new(1.5), {
			TintColor = if g then g.tint else Color3.new(1, 1, 1),
			Brightness = if g then g.brightness else 0,
			Saturation = if g then g.saturation else 0,
			Contrast = if g then (g.contrast or 0) else 0,
		}):Play()
		local port = not inRun()
		fogTarget = if g and g.fog then g.fog elseif port then Mood.Atmosphere.Density else baseDensity
		local opt = math.clamp((player:GetAttribute("OptBrightness") :: number?) or 0, -2, 2)
		local amb = if g and g.ambient then g.ambient elseif port then Mood.Lighting.Ambient else baseAmbient
		local exposure = if g and g.exposure then g.exposure elseif port then Mood.Lighting.ExposureCompensation else baseExposure
		local lift = if player:GetAttribute("MenuLift") then (if port then Mood.MenuLift else 1.3) else 0
		local k = (1 + 0.4 * opt) * zoneK
		TweenService:Create(Lighting, TweenInfo.new(1.5), {
			Ambient = Color3.new(math.min(1, amb.R * k), math.min(1, amb.G * k), math.min(1, amb.B * k)),
			ExposureCompensation = exposure + 0.2 * opt + lift,
		}):Play()
	end
	player:GetAttributeChangedSignal("OptBrightness"):Connect(applyGrade)
	player:GetAttributeChangedSignal("MenuLift"):Connect(applyGrade)
	task.spawn(function()
		while true do
			task.wait(0.3)
			local z = zoneAt()
			if z ~= zoneK then
				zoneK = z
				applyGrade()
			end
		end
	end)
	local function applyCamera()
		-- Caméra rapprochée dans l'hôtel (on voit moins, on entend plus), libre au camp.
		if inRun() then
			player.CameraMinZoomDistance = 0.5
			player.CameraMaxZoomDistance = 9
		else
			-- Au port on circule et on clique : pas de première personne
			player.CameraMaxZoomDistance = 22
			player.CameraMinZoomDistance = 6
		end
	end
	player:GetAttributeChangedSignal("Floor"):Connect(applyGrade)
	player:GetAttributeChangedSignal("Status"):Connect(function()
		applyGrade()
		applyCamera()
	end)
	applyGrade()
	applyCamera()

	-- Nappes sonores, mixées en continu selon la situation
	local mix: { [string]: Mix } = {}
	for _, key in { "RainOutside", "RainInside", "HotelDrone", "DeepDrone", "Underwater", "Heartbeat" } do
		mix[key] = { loop = Audio.loop(key), level = 0 }
	end

	local vignette = makeVignette()

	-- Événements de jeu qui secouent le monde
	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		if data.type == "water" then
			Ambience.shake(0.45, 1.8)
			Flashlight.glitch(0.9)
		elseif data.type == "rising" then
			Ambience.shake(0.5, 2.5)
			Audio.play("WaterSurge", 0.8)
		end
	end)

	task.spawn(lightning, flash)
	task.spawn(scareLoop)
	startFlicker()
	startShake()
	startLoot()

	local rain, emitters = makeRain()
	local wasRaining = nil
	RunService.RenderStepped:Connect(function(dt)
		local camPos = camera.CFrame.Position
		rain.CFrame = CFrame.new(camPos + Vector3.new(0, 40, 0))
		local inside = insideHotel(camPos)
		local running = inRun()
		local raining = running and not inside -- au port, il ne pleut pas
		if raining ~= wasRaining then
			wasRaining = raining
			for _, e in emitters do
				e.Enabled = raining
			end
		end
		local waterY = ReplicatedStorage:GetAttribute("WaterY") :: number?
		local underwater = waterY ~= nil and camPos.Y < waterY
		under.Enabled = underwater
		blur.Enabled = underwater
		Audio.setMuffle(if underwater then "underwater" elseif inside then "inside" else "none")

		-- Brouillard : plus dense dans les étages
		if atmo then
			local want = if inside or not running then fogTarget else baseDensity
			atmo.Density += (want - atmo.Density) * math.min(1, dt * 1.5)
		end

		-- Oxygène et proximité de l'eau
		local oxy = (player:GetAttribute("Oxygen") :: number?) or 10
		local oxyMax = (player:GetAttribute("OxygenMax") :: number?) or 10
		local oxyRatio = math.clamp(oxy / math.max(1, oxyMax), 0, 1)
		local danger = if underwater then 1 - oxyRatio else 0
		local waterClose = if waterY and inRun() then math.clamp(1 - (camPos.Y - waterY) / 25, 0, 1) else 0
		local near = if inRun() then ((workspace.CurrentCamera:GetAttribute("MonsterNear") :: number?) or 0) else 0

		local targets: { [string]: number } = {
			RainOutside = if underwater or inside or not running then 0 else 1,
			RainInside = if inside and not underwater then 1 else 0,
			HotelDrone = if inside then 1 elseif running then 0.15 else 0,
			DeepDrone = if inside then math.max(waterClose, if currentFloor() >= 4 then 0.6 else 0.2) else 0,
			Underwater = if underwater then 1 else 0,
			Heartbeat = math.max(if danger > 0.35 then danger * 1.3 else 0, near * 1.2),
		}
		local k = math.min(1, dt * 2.5)
		for key, m in mix do
			m.level += (targets[key] - m.level) * k
			local loop = m.loop
			if loop then
				loop.setVolume(m.level)
			end
		end
		local hb = mix.Heartbeat.loop
		if hb then
			hb.player.PlaybackSpeed = 1 + math.max(danger * 0.6, near * 0.55)
		end

		-- Vignette : plus marquée dans l'hôtel, rouge quand on suffoque
		local strength = math.max(if inside then 0.55 else 0.25, danger, near * 0.85)
		local col = Color3.new(0, 0, 0):Lerp(Color3.fromRGB(90, 0, 0), danger)
		for _, f in vignette do
			f.BackgroundTransparency = 1 - strength
			f.BackgroundColor3 = col
		end
	end)
end

return Ambience
