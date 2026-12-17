--!strict
-- « Le Groom », côté client : corps construit et animé localement à partir de la pièce
-- invisible workspace.Monster (position, State, Speed) déplacée par le serveur.
-- Grand groom noyé, maigre, sans visage, bras interminables, une sonnette de réception à la main.
-- Gère aussi les effets de proximité : souffle, cœur (via l'attribut caméra MonsterNear),
-- secousses et lampe qui faiblit.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))
local Flashlight = require(script.Parent:WaitForChild("Flashlight"))

local Monster = {}

local player = Players.LocalPlayer

local SKIN = Color3.fromRGB(150, 158, 150)
local FACE = Color3.fromRGB(176, 178, 170)
local JACKET = Color3.fromRGB(110, 18, 22)
local TROUSERS = Color3.fromRGB(22, 20, 26)
local BRASS = Color3.fromRGB(190, 150, 70)

type Rig = {
	model: Model,
	parts: { [string]: BasePart },
	fingers: { BasePart },
	breath: any,
}

local function part(model: Model, name: string, size: Vector3, color: Color3, props: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = model
	return p
end

-- Ellipsoïde : la taille de la pièce donne les trois demi-axes (tête, orbites, bouche).
local function ellipsoid(p: BasePart): BasePart
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function build(): Rig
	local m = Instance.new("Model")
	m.Name = "GroomBody"
	local parts: { [string]: BasePart } = {}
	local skin = { Material = Enum.Material.SmoothPlastic, Reflectance = 0.06 }
	parts.LegL = part(m, "LegL", Vector3.new(0.5, 4.1, 0.5), TROUSERS)
	parts.LegR = part(m, "LegR", Vector3.new(0.5, 4.1, 0.5), TROUSERS)
	parts.FootL = part(m, "FootL", Vector3.new(0.55, 0.3, 1.1), Color3.fromRGB(12, 12, 14))
	parts.FootR = part(m, "FootR", Vector3.new(0.55, 0.3, 1.1), Color3.fromRGB(12, 12, 14))
	parts.Torso = part(m, "Torso", Vector3.new(1.9, 2.5, 0.95), JACKET, { Material = Enum.Material.Fabric })
	parts.Belt = part(m, "Belt", Vector3.new(1.95, 0.3, 1), Color3.fromRGB(20, 16, 14))
	parts.Collar = part(m, "Collar", Vector3.new(1.1, 0.35, 0.8), Color3.fromRGB(200, 196, 180))
	for i = 1, 3 do
		parts[`ButtonL{i}`] = part(m, `ButtonL{i}`, Vector3.new(0.16, 0.16, 0.1), BRASS, { Material = Enum.Material.Metal, Reflectance = 0.3 })
		parts[`ButtonR{i}`] = part(m, `ButtonR{i}`, Vector3.new(0.16, 0.16, 0.1), BRASS, { Material = Enum.Material.Metal, Reflectance = 0.3 })
	end
	parts.Neck = part(m, "Neck", Vector3.new(0.36, 1, 0.36), SKIN, skin)
	-- Tête : crâne ovale, peau grise et mouillée, orbites noires creusées avec des yeux
	-- laiteux d'aveugle, bouche béante qui s'étire pendant la poursuite.
	parts.Head = ellipsoid(part(m, "Head", Vector3.new(0.95, 1.5, 1.05), FACE, { Material = Enum.Material.SmoothPlastic, Reflectance = 0.12 }))
	parts.EyeL = ellipsoid(part(m, "EyeL", Vector3.new(0.3, 0.24, 0.14), Color3.new(0, 0, 0)))
	parts.EyeR = ellipsoid(part(m, "EyeR", Vector3.new(0.27, 0.22, 0.14), Color3.new(0, 0, 0)))
	parts.PupilL = ellipsoid(part(m, "PupilL", Vector3.new(0.08, 0.08, 0.05), Color3.fromRGB(210, 220, 205), { Material = Enum.Material.Neon, CastShadow = false }))
	parts.PupilR = ellipsoid(part(m, "PupilR", Vector3.new(0.07, 0.07, 0.05), Color3.fromRGB(210, 220, 205), { Material = Enum.Material.Neon, CastShadow = false }))
	parts.Mouth = ellipsoid(part(m, "Mouth", Vector3.new(0.34, 0.4, 0.14), Color3.fromRGB(6, 3, 3)))
	parts.Hat = part(m, "Hat", Vector3.new(0.45, 0.8, 0.8), JACKET, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Fabric })
	parts.HatBand = part(m, "HatBand", Vector3.new(0.12, 0.82, 0.82), BRASS, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	for _, side in { "L", "R" } do
		parts[`Upper{side}`] = part(m, `Upper{side}`, Vector3.new(0.42, 2.5, 0.42), JACKET, { Material = Enum.Material.Fabric })
		parts[`Cuff{side}`] = part(m, `Cuff{side}`, Vector3.new(0.46, 0.25, 0.46), Color3.fromRGB(200, 196, 180))
		parts[`Lower{side}`] = part(m, `Lower{side}`, Vector3.new(0.3, 2.7, 0.3), SKIN, skin)
		parts[`Hand{side}`] = part(m, `Hand{side}`, Vector3.new(0.4, 0.5, 0.2), SKIN, skin)
	end
	local fingers = {}
	for i = 1, 8 do
		table.insert(fingers, part(m, `Finger{i}`, Vector3.new(0.08, 1, 0.08), SKIN, skin))
	end
	-- La sonnette de réception, tenue dans la main gauche
	parts.BellBase = part(m, "BellBase", Vector3.new(0.12, 0.6, 0.6), Color3.fromRGB(30, 22, 18), { Shape = Enum.PartType.Cylinder })
	parts.Bell = part(m, "Bell", Vector3.new(0.5, 0.5, 0.5), BRASS, { Shape = Enum.PartType.Ball, Material = Enum.Material.Metal, Reflectance = 0.35 })

	-- Eau qui ruisselle et très faible lueur verdâtre, pour une silhouette à peine lisible
	local drip = Instance.new("ParticleEmitter")
	drip.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	drip.Color = ColorSequence.new(Color3.fromRGB(150, 190, 200))
	drip.Transparency = NumberSequence.new(0.4)
	drip.Size = NumberSequence.new(0.08)
	drip.Rate = 14
	drip.Lifetime = NumberRange.new(0.5, 0.9)
	drip.Speed = NumberRange.new(0, 0.5)
	drip.Acceleration = Vector3.new(0, -40, 0)
	drip.SpreadAngle = Vector2.new(20, 20)
	drip.Parent = parts.Torso
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(120, 170, 140)
	glow.Range = 7
	glow.Brightness = 0.18
	glow.Shadows = false
	glow.Parent = parts.Head

	m.Parent = workspace
	return { model = m, parts = parts, fingers = fingers, breath = Audio.loopOn("MonsterBreath", parts.Head) }
end

local function destroyRig(rig: Rig)
	if rig.breath then
		rig.breath.stop()
	end
	rig.model:Destroy()
end

function Monster.start()
	local rig: Rig? = nil
	local smoothed: CFrame? = nil
	local phase = 0
	local twitchAt = 0
	local twitch = Vector3.zero
	local glitchAt = 0
	local lastShake = 0

	RunService.RenderStepped:Connect(function(dt)
		local root = workspace:FindFirstChild("Monster") :: BasePart?
		if not root then
			if rig then
				destroyRig(rig)
				rig = nil
				smoothed = nil
			end
			workspace.CurrentCamera:SetAttribute("MonsterNear", 0)
			return
		end
		if not rig then
			rig = build()
		end
		local r = rig :: Rig
		local P = r.parts
		local state = (root:GetAttribute("State") :: string?) or "Wander"
		local speed = (root:GetAttribute("Speed") :: number?) or 0
		local now = os.clock()

		-- Position lissée (les mises à jour réseau arrivent par à-coups)
		local target = root.CFrame * CFrame.new(0, -4, 0)
		if not smoothed or (smoothed.Position - target.Position).Magnitude > 20 then
			smoothed = target
		else
			smoothed = (smoothed :: CFrame):Lerp(target, math.min(1, dt * 12))
		end
		local base = smoothed :: CFrame

		phase += dt * (1.2 + speed * 0.45)
		local stride = math.clamp(speed * 0.045, 0, 0.75)
		local swing = math.sin(phase) * stride
		local bob = math.abs(math.sin(phase)) * math.clamp(speed * 0.03, 0, 0.35)
		local chasing = state == "Chase" or state == "Grab"
		local lean = if chasing then -0.38 else -0.18 - math.clamp(speed * 0.01, 0, 0.1)

		-- Tics de la tête : de brusques à-coups, plus fréquents quand il cherche
		if now > twitchAt then
			local search = state == "Search" or state == "Investigate" or state == "Repelled" or state == "Sniff"
			twitchAt = now + (if search then 0.35 else 1.6) + math.random() * 1.2
			twitch = Vector3.new((math.random() - 0.5) * 0.5, (math.random() - 0.5) * (if search then 1.8 else 0.7), (math.random() - 0.5) * 0.6)
		end

		local hips = base * CFrame.new(0, 4.15 + bob, 0)
		P.LegL.CFrame = hips * CFrame.new(-0.45, 0, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -2.05, 0)
		P.LegR.CFrame = hips * CFrame.new(0.45, 0, 0) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -2.05, 0)
		P.FootL.CFrame = P.LegL.CFrame * CFrame.new(0, -2.05, -0.3)
		P.FootR.CFrame = P.LegR.CFrame * CFrame.new(0, -2.05, -0.3)
		local torso = hips * CFrame.Angles(lean, math.sin(phase) * stride * 0.25, 0) * CFrame.new(0, 1.25, 0)
		P.Torso.CFrame = torso
		P.Belt.CFrame = torso * CFrame.new(0, -1.1, 0)
		P.Collar.CFrame = torso * CFrame.new(0, 1.2, -0.02)
		for i = 1, 3 do
			P[`ButtonL{i}`].CFrame = torso * CFrame.new(-0.35, 0.75 - (i - 1) * 0.6, -0.5)
			P[`ButtonR{i}`].CFrame = torso * CFrame.new(0.35, 0.75 - (i - 1) * 0.6, -0.5)
		end
		local neck = torso * CFrame.new(0, 1.25, 0) * CFrame.Angles(-0.45, 0, 0) * CFrame.new(0, 0.45, 0)
		P.Neck.CFrame = neck
		local headPitch = if chasing then 0.35 else 0.2
		local head = neck * CFrame.new(0, 0.45, 0) * CFrame.Angles(headPitch + twitch.X, twitch.Y, twitch.Z) * CFrame.new(0, 0.7, 0)
		P.Head.CFrame = head
		P.EyeL.CFrame = head * CFrame.new(-0.21, 0.2, -0.42) * CFrame.Angles(0, 0, 0.12)
		P.EyeR.CFrame = head * CFrame.new(0.21, 0.17, -0.42) * CFrame.Angles(0, 0, -0.08)
		P.PupilL.CFrame = head * CFrame.new(-0.2, 0.19, -0.48)
		P.PupilR.CFrame = head * CFrame.new(0.22, 0.16, -0.48)
		local jaw = if chasing then 0.25 + math.abs(math.sin(now * 9)) * 0.15 else 0.1
		P.Mouth.CFrame = head * CFrame.new(0, -0.34 - jaw * 0.25, -0.43)
		P.Mouth.Size = Vector3.new(0.3 + jaw * 0.15, 0.36 + jaw * 1.1, 0.14)
		P.Hat.CFrame = head * CFrame.new(0.08, 0.78, 0.05) * CFrame.Angles(0, 0, math.rad(90) + 0.22)
		P.HatBand.CFrame = head * CFrame.new(0.08, 0.6, 0.05) * CFrame.Angles(0, 0, math.rad(90) + 0.22)

		-- Bras : ballants à l'errance, tendus vers l'avant pendant la poursuite
		for k, side in { "L", "R" } do
			local sx = if side == "L" then -1 else 1
			local shoulder = torso * CFrame.new(sx * 1.15, 1, 0)
			local pitch, roll, elbow
			if state == "Grab" then
				pitch, roll, elbow = 1.9, sx * 0.25, 0.3
			elseif chasing then
				pitch = 1.25 + math.sin(now * 11 + k) * 0.12
				roll = sx * 0.12
				elbow = 0.25
			elseif state == "Repelled" then
				pitch, roll, elbow = 1.6, -sx * 0.35, 1.2 -- se protège de la lumière
			else
				pitch = (if side == "L" then -swing else swing) * 0.6 + 0.05
				roll = sx * 0.08
				elbow = 0.15 + math.abs(swing) * 0.2
			end
			local upper = shoulder * CFrame.Angles(pitch, 0, roll) * CFrame.new(0, -1.25, 0)
			P[`Upper{side}`].CFrame = upper
			P[`Cuff{side}`].CFrame = upper * CFrame.new(0, -1.2, 0)
			local lower = upper * CFrame.new(0, -1.25, 0) * CFrame.Angles(elbow, 0, 0) * CFrame.new(0, -1.35, 0)
			P[`Lower{side}`].CFrame = lower
			local hand = lower * CFrame.new(0, -1.5, 0)
			P[`Hand{side}`].CFrame = hand
			local spread = if chasing then 0.35 else 0.12
			for f = 1, 4 do
				local finger = r.fingers[(k - 1) * 4 + f]
				local off = (f - 2.5) * 0.1
				finger.CFrame = hand * CFrame.new(off, -0.2, 0) * CFrame.Angles(if chasing then 0.5 else 0.15, 0, (f - 2.5) * spread) * CFrame.new(0, -0.5, 0)
			end
			if side == "L" then
				P.BellBase.CFrame = hand * CFrame.new(0, -0.35, -0.25) * CFrame.Angles(math.rad(90) + pitch * -1, 0, math.rad(90))
				P.Bell.CFrame = P.BellBase.CFrame * CFrame.new(0.25, 0, 0)
			end
		end

		-- Proximité : cœur, vignette, lampe, secousses
		local cam = workspace.CurrentCamera
		local dist = (cam.CFrame.Position - (base.Position + Vector3.new(0, 5, 0))).Magnitude
		local sameLevel = math.abs(cam.CFrame.Position.Y - base.Position.Y - 5) < 14
		local near = if sameLevel then math.clamp(1 - (dist - 6) / 34, 0, 1) else 0
		local targetedMe = root:GetAttribute("Target") == player.UserId
		if chasing and targetedMe then
			near = math.max(near, 0.75)
		end
		cam:SetAttribute("MonsterNear", math.floor(near * 20) / 20)
		if r.breath then
			r.breath.setVolume(if chasing or state == "Sniff" then 1.2 elseif state == "Search" then 0.9 else 0.65)
		end
		if near > 0.55 and now > glitchAt then
			glitchAt = now + 2 + math.random() * 3
			Flashlight.glitch(0.25 + near * 0.4)
		end
		if chasing and dist < 14 and now - lastShake > 0.5 then
			lastShake = now
			Ambience.shake(0.12 + (14 - dist) * 0.015, 0.4)
		end
	end)
end

return Monster
