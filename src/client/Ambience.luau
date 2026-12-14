--!strict
-- Effets d'ambiance locaux : pluie autour de la caméra (coupée à l'intérieur de l'hôtel),
-- éclairs, lumières qui grésillent (tag Flicker), vue sous l'eau, butin qui tourne.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))

local Ambience = {}

local camera = workspace.CurrentCamera
local rng = Random.new()

local ROOF_Y = B.Origin.Y + (#Floors - 1) * B.FloorHeight

local function insideHotel(p: Vector3): boolean
	local o = B.Origin
	return p.X > o.X - 1 and p.X < o.X + B.Size.X + 1 and p.Z > o.Z - 1 and p.Z < o.Z + B.Size.Z + 1 and p.Y < ROOF_Y - 0.5 and p.Y > o.Y - 2
end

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

local function lightning(flash: ColorCorrectionEffect)
	while true do
		task.wait(rng:NextNumber(7, 18))
		local strikes = rng:NextInteger(1, 3)
		for _ = 1, strikes do
			flash.Brightness = rng:NextNumber(0.35, 0.6)
			flash.TintColor = Color3.fromRGB(215, 225, 255)
			task.wait(rng:NextNumber(0.04, 0.09))
			flash.Brightness = 0
			flash.TintColor = Color3.new(1, 1, 1)
			task.wait(rng:NextNumber(0.06, 0.18))
		end
	end
end

local function startFlicker()
	local state: { [Instance]: { light: Light?, base: number, material: Enum.Material, next: number } } = {}
	local function add(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		local light = inst:FindFirstChildWhichIsA("Light")
		state[inst] = { light = light, base = if light then light.Brightness else 0, material = inst.Material, next = 0 }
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
			if (part.Position - camPos).Magnitude > 160 then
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

local function startLootSpin()
	local items: { [BasePart]: number } = {}
	local function add(inst: Instance)
		if inst:IsA("BasePart") then
			items[inst] = rng:NextNumber(0, 6)
		end
	end
	for _, inst in CollectionService:GetTagged("Loot") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("Loot"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Loot"):Connect(function(inst)
		items[inst :: BasePart] = nil
	end)
	local t = 0
	RunService.RenderStepped:Connect(function(dt)
		t += dt
		for part, phase in items do
			local visual = part:FindFirstChild("Visual") :: Model?
			local base = part:GetAttribute("BaseCFrame") :: CFrame?
			if visual and base then
				local bob = math.sin(t * 2 + phase) * 0.15
				visual:PivotTo(base * CFrame.new(0, bob, 0) * CFrame.Angles(0, t * 1.2 + phase, 0))
			end
		end
	end)
end

function Ambience.start()
	-- Éclairs et vue sous l'eau : effets locaux ajoutés à Lighting par ce client uniquement.
	local flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "LightningFlash"
	flash.Parent = Lighting
	local under = Instance.new("ColorCorrectionEffect")
	under.Name = "Underwater"
	under.Enabled = false
	under.TintColor = Color3.fromRGB(110, 170, 190)
	under.Saturation = -0.2
	under.Contrast = 0.1
	under.Brightness = -0.08
	under.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Name = "UnderwaterBlur"
	blur.Size = 10
	blur.Enabled = false
	blur.Parent = Lighting

	-- Étalonnage propre à l'étage où se trouve le joueur (Floors[i].grade)
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FloorGrade"
	grade.Parent = Lighting
	local player = game:GetService("Players").LocalPlayer
	local function applyGrade()
		local floor = player:GetAttribute("Floor")
		local inRun = player:GetAttribute("Status") == "active"
		local def = if inRun and floor then Floors[floor] else nil
		local g = def and def.grade
		grade.TintColor = if g then g.tint else Color3.new(1, 1, 1)
		grade.Brightness = if g then g.brightness else 0
		grade.Saturation = if g then g.saturation else 0
	end
	player:GetAttributeChangedSignal("Floor"):Connect(applyGrade)
	player:GetAttributeChangedSignal("Status"):Connect(applyGrade)
	applyGrade()

	task.spawn(lightning, flash)
	startFlicker()
	startLootSpin()

	local rain, emitters = makeRain()
	local wasInside = nil
	RunService.RenderStepped:Connect(function()
		local camPos = camera.CFrame.Position
		rain.CFrame = CFrame.new(camPos + Vector3.new(0, 40, 0))
		local inside = insideHotel(camPos)
		if inside ~= wasInside then
			wasInside = inside
			for _, e in emitters do
				e.Enabled = not inside
			end
		end
		local waterY = ReplicatedStorage:GetAttribute("WaterY") :: number?
		local underwater = waterY ~= nil and camPos.Y < waterY
		under.Enabled = underwater
		blur.Enabled = underwater
	end)
end

return Ambience
