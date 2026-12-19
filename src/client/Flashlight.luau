--!strict
-- Lampe torche du joueur. Faisceau local (fluide, suit la vue avec un léger retard et un
-- balancement de marche) ; le serveur en pose une copie sur la tête pour les autres joueurs.
-- S'allume d'elle-même en entrant dans l'hôtel, s'éteint au camp. Touche F / Y / bouton tactile.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Controls = require(script.Parent:WaitForChild("Controls"))

local Flashlight = {}

local player = Players.LocalPlayer
local remote = Net.get(Net.Names.Flashlight)

local rig: Part
local beam: SpotLight
local hotspot: SpotLight
local fill: PointLight
local on = false
local glitchUntil = 0
local current: CFrame? = nil
local walkPhase = 0
local rng = Random.new()

local ToolsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tools"))

local BASE_BEAM_BRIGHTNESS = 1.7
local BASE_HOT_BRIGHTNESS = 1.25
local BEAM_BRIGHTNESS = BASE_BEAM_BRIGHTNESS
local HOT_BRIGHTNESS = BASE_HOT_BRIGHTNESS
local BEAM = { angle = 66, range = 48 } -- nuit lisible : faisceau un peu plus large et plus long
local HOT = { angle = 22, range = 50 } -- sous le plafond Roblox (60) : la lampe améliorée a de la marge

-- Lampe améliorée (Comptoir, outil « lamp ») : plus longue, plus large, un peu plus vive
local function tune()
	local L = ToolsConfig.Lamp
	local up = ((player:GetAttribute("Upg_lamp") :: number?) or 0) > 0
	beam.Angle = BEAM.angle + (if up then L.AngleAdd else 0)
	beam.Range = math.min(60, BEAM.range * (if up then L.RangeMul else 1))
	hotspot.Angle = HOT.angle + (if up then L.AngleAdd * 0.5 else 0)
	hotspot.Range = math.min(60, HOT.range * (if up then L.RangeMul else 1))
	BEAM_BRIGHTNESS = BASE_BEAM_BRIGHTNESS * (if up then L.BrightnessMul else 1)
	HOT_BRIGHTNESS = BASE_HOT_BRIGHTNESS * (if up then L.BrightnessMul else 1)
	beam.Brightness = BEAM_BRIGHTNESS
	hotspot.Brightness = HOT_BRIGHTNESS
end

local changed = Instance.new("BindableEvent")
Flashlight.Changed = changed.Event

local function hideOwnServerBeam()
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local serverBeam = head and head:FindFirstChild("FlashlightBeam") :: SpotLight?
	if serverBeam and serverBeam.Enabled then
		serverBeam.Enabled = false -- changement local : seul ce client ne la voit pas
	end
end

function Flashlight.set(state: boolean, silent: boolean?)
	if state == on then
		return
	end
	on = state
	beam.Enabled = on
	hotspot.Enabled = on
	fill.Enabled = on
	remote:FireServer(on)
	if not silent then
		Audio.play("Flashlight")
	end
	changed:Fire(on)
end

function Flashlight.isOn(): boolean
	return on
end

-- Grésillement de la lampe (frayeurs, monstre plus tard).
function Flashlight.glitch(duration: number)
	glitchUntil = math.max(glitchUntil, os.clock() + duration)
end

function Flashlight.start()
	rig = Instance.new("Part")
	rig.Name = "FlashlightRig"
	rig.Size = Vector3.new(0.2, 0.2, 0.2)
	rig.Transparency = 1
	rig.Anchored = true
	rig.CanCollide = false
	rig.CanQuery = false
	rig.CanTouch = false
	rig.CastShadow = false
	rig.Parent = workspace.CurrentCamera

	beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 66 -- nuit lisible : faisceau un peu plus large et plus long
	beam.Range = 48
	beam.Brightness = BEAM_BRIGHTNESS
	beam.Color = Color3.fromRGB(255, 238, 210)
	beam.Shadows = true
	beam.Enabled = false
	beam.Parent = rig

	hotspot = Instance.new("SpotLight")
	hotspot.Face = Enum.NormalId.Front
	hotspot.Angle = 22
	hotspot.Range = 62
	hotspot.Brightness = HOT_BRIGHTNESS
	hotspot.Color = Color3.fromRGB(255, 245, 225)
	hotspot.Shadows = false
	hotspot.Enabled = false
	hotspot.Parent = rig

	fill = Instance.new("PointLight")
	fill.Range = 13 -- halo faible autour du joueur
	fill.Brightness = 0.32
	fill.Color = Color3.fromRGB(200, 210, 230)
	fill.Shadows = false
	fill.Enabled = false
	fill.Parent = rig
	tune()
	player:GetAttributeChangedSignal("Upg_lamp"):Connect(tune)

	Controls.action("Flashlight").Pressed:Connect(function()
		if player:GetAttribute("Status") == "active" then
			Flashlight.set(not on)
		end
	end)

	-- Allumage automatique à l'entrée dans l'hôtel, extinction au retour au camp.
	local function onStatus()
		Flashlight.set(player:GetAttribute("Status") == "active", true)
	end
	player:GetAttributeChangedSignal("Status"):Connect(onStatus)
	onStatus()

	RunService:BindToRenderStep("Flashlight", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if rig.Parent ~= cam then
			rig.Parent = cam
		end
		hideOwnServerBeam()
		local camCF = cam.CFrame
		local char = player.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local origin: Vector3
		if head and (camCF.Position - head.Position).Magnitude > 1.5 then
			-- Troisième personne : la lampe est tenue à hauteur d'épaule, devant le personnage.
			origin = head.Position + camCF.LookVector * 1.4 + camCF.RightVector * 0.7 - Vector3.new(0, 0.5, 0)
		else
			origin = camCF.Position + camCF.RightVector * 0.6 - camCF.UpVector * 0.45
		end
		-- Balancement de marche
		local speed = if hum then hum.MoveDirection.Magnitude * hum.WalkSpeed else 0
		walkPhase += dt * (if speed > 0.5 then 9 else 0)
		local bob = if speed > 0.5 then CFrame.Angles(math.sin(walkPhase * 2) * 0.012, math.sin(walkPhase) * 0.02, 0) else CFrame.identity
		local target = CFrame.lookAt(origin, origin + camCF.LookVector) * bob
		if current then
			-- Léger retard sur la rotation : le faisceau « traîne » derrière le regard.
			local alpha = 1 - math.exp(-dt * 16)
			current = CFrame.new(target.Position) * (current :: CFrame).Rotation:Lerp(target.Rotation, alpha)
		else
			current = target
		end
		rig.CFrame = current :: CFrame

		if on then
			local now = os.clock()
			if now < glitchUntil then
				local k = if rng:NextNumber() < 0.45 then rng:NextNumber(0, 0.15) else 1
				beam.Brightness = BEAM_BRIGHTNESS * k
				hotspot.Brightness = HOT_BRIGHTNESS * k
			else
				beam.Brightness = BEAM_BRIGHTNESS
				hotspot.Brightness = HOT_BRIGHTNESS
			end
		end
	end)
end

return Flashlight
