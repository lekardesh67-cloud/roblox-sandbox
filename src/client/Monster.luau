--!strict
-- « Le Groom », côté client : corps animé localement (GroomRig) à partir de la pièce invisible
-- workspace.Monster déplacée par le serveur (attributs State, Speed, Target, Watch, Ring).
-- Gère aussi les effets de proximité : souffle, cœur (attribut caméra MonsterNear), secousses
-- et lampe qui faiblit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))
local Flashlight = require(script.Parent:WaitForChild("Flashlight"))
local GroomRig = require(script.Parent:WaitForChild("GroomRig"))
local GroomAudio = require(script.Parent:WaitForChild("GroomAudio"))
local GroomSight = require(script.Parent:WaitForChild("GroomSight"))
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local Monster = {}

local player = Players.LocalPlayer

type Body = {
	rig: any,
	breath: Audio.Loop?,
	ring: number,
}

local function template(): Model?
	local assets = ReplicatedStorage:FindFirstChild("StudioAssets")
	local m = assets and assets:FindFirstChild("Groom")
	return if m and m:IsA("Model") then m else nil
end

local function build(): Body?
	local t = template()
	if not t then
		return nil
	end
	local rig = GroomRig.new(t, workspace)
	local root = workspace:FindFirstChild("Monster")
	local ring = if root then (root:GetAttribute("Ring") :: number?) or 0 else 0
	return { rig = rig, breath = Audio.loopOn("MonsterBreath", rig:headPart()), ring = ring }
end

local function destroyBody(b: Body)
	if b.breath then
		b.breath.stop()
	end
	b.rig:destroy()
	GroomAudio.reset()
end

local function headOf(userId: number?): Vector3?
	if not userId or userId == 0 then
		return nil
	end
	local p = Players:GetPlayerByUserId(userId)
	local head = p and p.Character and p.Character:FindFirstChild("Head") :: BasePart?
	return if head then head.Position else nil
end

-- Personnages à ignorer par le rayon « porte basse » du corps
local function characters(): { Instance }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- Coupure de courant (première apparition) : la lampe meurt, l'image s'assombrit une demi-
-- seconde. C'est pendant ce noir que le Groom apparaît au bout du couloir.
local function blackout(duration: number)
	Flashlight.glitch(duration + 0.4)
	local cc = Lighting:FindFirstChild("GroomBlackout") :: ColorCorrectionEffect?
	if not cc then
		local c = Instance.new("ColorCorrectionEffect")
		c.Name = "GroomBlackout"
		c.Parent = Lighting
		cc = c
	end
	local e = cc :: ColorCorrectionEffect
	e.Brightness = -0.55
	e.Contrast = 0.2
	task.delay(duration, function()
		TweenService:Create(e, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0, Contrast = 0 }):Play()
	end)
end

function Monster.start()
	task.spawn(function()
		Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
			if type(data) == "table" and data.type == "groomBlackout" then
				blackout(tonumber(data.duration) or 0.5)
			end
		end)
	end)
	local body: Body? = nil
	local glitchAt = 0
	local lastShake = 0
	local ignoreAt = 0
	local frame = 0

	RunService.RenderStepped:Connect(function(dt)
		local root = workspace:FindFirstChild("Monster") :: BasePart?
		local cam = workspace.CurrentCamera
		if not root then
			if body then
				destroyBody(body)
				body = nil
			end
			cam:SetAttribute("MonsterNear", 0)
			GroomSight.update(dt, nil, nil, nil)
			return
		end
		if not body then
			body = build()
			if not body then
				return
			end
			local rig = (body :: Body).rig
			rig.onStep = function(side: string, pos: Vector3, strength: number)
				local r = workspace:FindFirstChild("Monster")
				GroomAudio.step(side, pos, strength, if r then (r:GetAttribute("State") :: string?) or "Wander" else "Wander")
			end
		end
		local b = body :: Body
		local state = (root:GetAttribute("State") :: string?) or "Wander"
		local speed = (root:GetAttribute("Speed") :: number?) or 0
		local now = os.clock()
		local feet = root.CFrame * CFrame.new(0, -4, 0)
		local dist = (cam.CFrame.Position - (feet.Position + Vector3.new(0, 5, 0))).Magnitude

		-- Loin et hors de vue : mise à jour une image sur trois
		frame += 1
		if dist < 220 or frame % 3 == 0 then
			if now >= ignoreAt then
				ignoreAt = now + 1
				b.rig:setIgnore(characters())
			end
			local chasing = state == "Chase" or state == "Grab"
			local watch = (root:GetAttribute("Watch") :: number?) or 0
			local target = (root:GetAttribute("Target") :: number?) or 0
			local lookAt = headOf(if watch ~= 0 then watch elseif chasing then target else nil)
			local ringCount = (root:GetAttribute("Ring") :: number?) or 0
			local ring = ringCount ~= b.ring
			b.ring = ringCount
			if ring then
				GroomAudio.bell(b.rig:headPosition() - Vector3.new(0, 3, 0), root:GetAttribute("RingKind") == "double")
			end
			b.rig:update(if dist < 220 then dt else dt * 3, {
				cf = feet,
				state = state,
				speed = speed,
				now = now,
				lookAt = lookAt,
				ring = ring,
			})
		end

		-- Proximité : cœur, vignette, lampe, secousses
		local chasing = state == "Chase" or state == "Grab"
		local sameLevel = math.abs(cam.CFrame.Position.Y - feet.Position.Y - 5) < 14
		local near = if sameLevel then math.clamp(1 - (dist - 6) / 34, 0, 1) else 0
		local targetedMe = root:GetAttribute("Target") == player.UserId
		if chasing and targetedMe then
			near = math.max(near, 0.75)
		end
		cam:SetAttribute("MonsterNear", math.floor(near * 20) / 20)
		local headPos = b.rig:headPosition()
		GroomSight.update(dt, headPos, headPos - Vector3.new(0, 3.2, 0), b.rig.model)
		local targeted = root:GetAttribute("Target") == player.UserId
		GroomAudio.update(dt, { state = state, speed = speed, headPos = b.rig:headPosition(), breath = b.breath, targetedMe = targeted })
		if b.breath then
			local level = if chasing or state == "Sniff" then 1.2 elseif state == "Search" then 0.9 elseif state == "Stare" or state == "Listen" then 0.35 else 0.6
			b.breath.setVolume(level * GroomAudio.occlusionGain())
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
