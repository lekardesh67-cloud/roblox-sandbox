--!strict
-- Ambiance du port, sur ce client seulement : coucher de soleil, musique, mouettes et vagues,
-- phare qui tourne, ampoules de la boutique qui clignotent, fenêtres de l'hôtel qui grésillent
-- au loin. En expédition, la nuit d'orage revient (valeurs relevées au démarrage).
-- Ambient, exposition et brouillard sont gérés par Ambience, qui lit aussi Config.PortMood.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Mood = require(Config:WaitForChild("PortMood"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local Audio = require(script.Parent:WaitForChild("Audio"))

local PortMood = {}

local player = Players.LocalPlayer

-- Propriétés que l'on fait glisser ; ClockTime et latitude changent d'un coup (sinon le soleil
-- traverserait tout le ciel pendant la transition)
local LIGHT_TWEEN = { "Brightness", "OutdoorAmbient", "ColorShift_Top", "EnvironmentDiffuseScale" }
local LIGHT_SNAP = { "ClockTime", "GeographicLatitude" }

function PortMood.atPort(): boolean
	return player:GetAttribute("Status") ~= "active"
end

local function snapshot(inst: Instance, keys: { string }): { [string]: any }
	local t = {}
	for _, k in keys do
		t[k] = (inst :: any)[k]
	end
	return t
end

local function keysOf(t: { [string]: any }): { string }
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	return out
end

---------------------------------------------------------------------------
-- Petits moments : éclaboussure du plongeoir, photo souvenir avec l'hôtel en fond
---------------------------------------------------------------------------
local function splash(at: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(4, 0.2, 4)
	p.Position = at
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(14, 26)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Rate = 0
	e.Parent = p
	e:Emit(70)
	task.delay(3, function()
		p:Destroy()
	end)
end

local photoBusy = false
local function photo(from: Vector3?)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if photoBusy or not head or not from then
		return
	end
	photoBusy = true
	local camera = workspace.CurrentCamera
	local before = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(from, head.Position + Vector3.new(0, 1.5, 0))
	-- Photo propre : l'interface s'efface le temps de la pose
	local hidden: { ScreenGui } = {}
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhotoFlash"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.Parent = gui
	local caption = Instance.new("TextLabel")
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 1, -70)
	caption.Size = UDim2.fromOffset(560, 44)
	caption.BackgroundTransparency = 1
	caption.Text = "Souris ! 📸"
	caption.TextSize = 34
	caption.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	caption.TextColor3 = Color3.fromRGB(255, 226, 120)
	caption.TextStrokeTransparency = 0.1
	caption.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	task.wait(1.4)
	Audio.play("CameraShutter")
	flash.BackgroundTransparency = 0
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	caption.Text = "Souvenir du Grand Hôtel Marée !"
	task.wait(2.6)
	gui:Destroy()
	for _, g in hidden do
		g.Enabled = true
	end
	camera.CameraType = before
	photoBusy = false
end

local function listenMoments()
	Net.get(Net.Names.PortEvent).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		if data.type == "splash" and typeof(data.position) == "Vector3" then
			splash(data.position)
		elseif data.type == "photo" then
			task.spawn(photo, data.from)
		end
	end)
end

function PortMood.start()
	listenMoments()
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	local grade = Lighting:FindFirstChild("Grade") :: ColorCorrectionEffect?
	-- Ciel local : sans lune ni étoiles au port ; retiré dans l'hôtel
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local ownSky: Sky? = nil

	-- Nuit d'orage telle que posée par le serveur (World.setupLighting)
	local night = {
		lighting = snapshot(Lighting, { "ClockTime", "GeographicLatitude", "Brightness", "OutdoorAmbient", "ColorShift_Top", "EnvironmentDiffuseScale" }),
		atmo = if atmo then snapshot(atmo, { "Offset", "Color", "Decay", "Glare", "Haze" }) else nil,
		clouds = if clouds then snapshot(clouds, keysOf(Mood.Clouds)) else nil,
		grade = if grade then snapshot(grade, keysOf(Mood.Grade)) else nil,
		effects = {} :: { [string]: { [string]: any } },
		water = nil :: { [string]: any }?,
	}

	local info = TweenInfo.new(Mood.Fade, Enum.EasingStyle.Sine)
	local current: boolean? = nil
	local function showPortOnly(inst: Instance, port: boolean)
		if inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if port then 0 else 1
		end
		for _, d in inst:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("Light") then
				d.Enabled = port
			end
		end
	end
	CollectionService:GetInstanceAddedSignal("PortOnly"):Connect(function(inst)
		showPortOnly(inst, PortMood.atPort())
	end)
	-- Masquage local d'un grand modèle (hôtel) : pièces, décalques, textes et particules.
	-- Les états d'origine des textes et particules sont gardés pour être rendus tels quels.
	local farState: { [Instance]: boolean } = {}
	local function hideOne(d: Instance, hide: boolean)
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = if hide then 1 else 0
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Light") then
			if hide then
				if farState[d] == nil then
					farState[d] = (d :: any).Enabled
				end
				(d :: any).Enabled = false
			elseif farState[d] ~= nil then
				(d :: any).Enabled = farState[d]
				farState[d] = nil
			end
		end
	end
	local watched: { [Instance]: boolean } = {}
	local function hideFar(m: Instance, hide: boolean)
		for _, d in m:GetDescendants() do
			hideOne(d, hide)
		end
		if not watched[m] then
			watched[m] = true
			-- Pièces ajoutées plus tard (reconstruction, streaming) : même visibilité
			m.DescendantAdded:Connect(function(d)
				hideOne(d, PortMood.atPort())
			end)
		end
	end
	-- Modèles arrivés après le premier passage (l'hôtel se construit après le port)
	workspace.ChildAdded:Connect(function(child)
		if table.find(Mood.HideAtPort, child.Name) then
			task.defer(hideFar, child, PortMood.atPort())
		end
	end)

	local function apply()
		local port = PortMood.atPort()
		if port == current then
			return
		end
		current = port
		local L = Mood.Lighting
		for _, k in LIGHT_SNAP do
			(Lighting :: any)[k] = if port then (L :: any)[k] else night.lighting[k]
		end
		local goal = {}
		for _, k in LIGHT_TWEEN do
			goal[k] = if port then (L :: any)[k] else night.lighting[k]
		end
		TweenService:Create(Lighting, info, goal):Play()
		if atmo then
			local a = {}
			for _, k in { "Offset", "Color", "Decay", "Glare", "Haze" } do
				a[k] = if port then (Mood.Atmosphere :: any)[k] else (night.atmo :: any)[k]
			end
			TweenService:Create(atmo, info, a):Play()
		end
		if clouds then
			TweenService:Create(clouds, info, if port then Mood.Clouds else night.clouds :: any):Play()
		end
		if grade then
			TweenService:Create(grade, info, if port then Mood.Grade else night.grade :: any):Play()
		end
		-- Ville engloutie : décor de l'expédition, masquée au port (île tropicale, palace seul au large)
		local city = workspace:FindFirstChild("SunkenCity")
		if city then
			local hide = if port and Mood.HideCity then 1 else 0
			for _, d in city:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = hide
				end
			end
		end
		-- Décor réservé au port (palace lointain, brume, orage, fond marin Nord) : masqué ailleurs
		for _, inst in CollectionService:GetTagged("PortOnly") do
			showPortOnly(inst, port)
		end
		-- Hôtel jouable (place de test) et façade du lieu du port : masqués au port, où le palace
		-- lointain les remplace (sprint 03A.1). Ils ne bougent pas : l'expédition les retrouve.
		for _, name in Mood.HideAtPort do
			local m = workspace:FindFirstChild(name)
			if m then
				hideFar(m, port)
			end
		end
		-- Mer : turquoise au port, eau sombre de l'hôtel en expédition
		local water = workspace:FindFirstChild("FloodWater")
		if water and water:IsA("BasePart") and Mood.Water then
			night.water = night.water or snapshot(water, keysOf(Mood.Water))
			TweenService:Create(water, info, if port then Mood.Water else night.water :: any):Play()
		end
		for name, goal in Mood.Effects do
			local e = Lighting:FindFirstChild(name)
			if e then
				night.effects[name] = night.effects[name] or snapshot(e, keysOf(goal))
				TweenService:Create(e, info, if port then goal else night.effects[name] :: any):Play()
			end
		end
		if port then
			if not sky and not ownSky then
				local s = Instance.new("Sky")
				s.Name = "PortSky"
				for k, v in Mood.Sky do
					(s :: any)[k] = v
				end
				s.Parent = Lighting
				ownSky = s
			end
		elseif ownSky then
			ownSky:Destroy()
			ownSky = nil
		end
	end
	player:GetAttributeChangedSignal("Status"):Connect(apply)
	apply()
	-- La mer peut arriver après le premier passage : on réapplique dès qu'elle est là
	task.spawn(function()
		local city = workspace:WaitForChild("SunkenCity", 10)
		if city then
			-- Pièces arrivées plus tard (streaming) : même visibilité que le reste
			city.DescendantAdded:Connect(function(d)
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = if PortMood.atPort() and Mood.HideCity then 1 else 0
				end
			end)
		end
		if workspace:WaitForChild("FloodWater", 30) then
			current = nil
			apply()
		end
	end)

	-- Sons du port : en boucle, mixés selon qu'on y est ou non
	local loops = {}
	for key, level in Mood.Loops do
		local loop = Audio.loop(key)
		if loop then
			table.insert(loops, { loop = loop, level = 0, target = level })
		end
	end
	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby", 30)
		local boat = lobby and lobby:FindFirstChild("RecupBoat", true)
		local deck = boat and boat:FindFirstChild("Deck")
		if deck and deck:IsA("BasePart") then
			Audio.loopOn("RopeCreak", deck)
		end
	end)

	-- Fenêtres de l'hôtel (place de test : le vrai hôtel) qui grésillent, vues du quai.
	-- Dans le lieu du port, la façade (HotelFacade) a déjà les siennes.
	local windows: { BasePart } = {}
	task.spawn(function()
		-- Sprint 03A.1 : le vrai hôtel est masqué au port (palace lointain), plus de lueurs ici
		if table.find(Mood.HideAtPort, "Hotel") then
			return
		end
		local hotel = workspace:WaitForChild("Hotel", 20)
		if not hotel then
			return
		end
		-- Avec le streaming, les fenêtres arrivent au fil de l'eau : chacune est tirée au sort
		-- d'après sa position (même choix pour tous les joueurs, quel que soit l'ordre d'arrivée)
		local function consider(d: Instance)
			if not d:IsA("BasePart") or d.Name ~= "Window" or d.Position.Z > 1 or d.Position.Z < -2 then
				return
			end
			local w = d :: BasePart
			local rng = Random.new(math.floor(w.Position.X) * 977 + math.floor(w.Position.Y) * 131)
			if rng:NextNumber() > Mood.HotelWindowShare then
				return
			end
			local glow = Instance.new("Part")
			glow.Name = "PortWindowGlow"
			glow.Anchored = true
			glow.CanCollide = false
			glow.CanQuery = false
			glow.CanTouch = false
			glow.CastShadow = false
			glow.Size = Vector3.new(w.Size.X * 0.8, w.Size.Y * 0.8, 0.05)
			glow.CFrame = w.CFrame * CFrame.new(0, 0, -0.2)
			glow.Material = Enum.Material.Neon
			glow.Color = Mood.WindowColor:Lerp(Color3.fromRGB(255, 90, 70), rng:NextNumber(0, 0.4))
			glow:SetAttribute("FarFlicker", true)
			glow.Parent = workspace
			glow:AddTag("Flicker")
			table.insert(windows, glow)
		end
		for _, d in hotel:GetDescendants() do
			consider(d)
		end
		hotel.DescendantAdded:Connect(consider)
	end)

	-- Orage sur le palace lointain (sprint 03A.1) : de temps en temps, le nuage s'illumine,
	-- un éclair sur deux descend vers la flèche, puis le tonnerre roule, retardé par la distance
	task.spawn(function()
		local lrng = Random.new()
		local every = Mood.Lightning.Every
		while true do
			task.wait(lrng:NextNumber(every[1], every[2]))
			if not PortMood.atPort() then
				continue
			end
			local flashes = {}
			for _, p in CollectionService:GetTagged("StormFlash") do
				local l = p:FindFirstChild("Flash")
				if l and l:IsA("PointLight") and p:IsDescendantOf(workspace) then
					table.insert(flashes, { part = p :: BasePart, light = l })
				end
			end
			if #flashes == 0 then
				continue
			end
			local bolts = {}
			if lrng:NextNumber() < 0.5 then
				for _, b in CollectionService:GetTagged("LightningBolt") do
					if b:IsA("BasePart") and b:IsDescendantOf(workspace) then
						table.insert(bolts, b)
					end
				end
			end
			for k = 1, lrng:NextInteger(1, 3) do
				for _, f in flashes do
					f.light.Brightness = if k == 1 then 7 else 4
				end
				for _, b in bolts do
					b.Transparency = 0
				end
				task.wait(lrng:NextNumber(0.05, 0.09))
				for _, f in flashes do
					f.light.Brightness = 0
				end
				for _, b in bolts do
					b.Transparency = 1
				end
				task.wait(lrng:NextNumber(0.06, 0.16))
			end
			local camera = workspace.CurrentCamera
			local distance = (flashes[1].part.Position - camera.CFrame.Position).Magnitude
			task.delay(math.clamp(distance / 340, 0.5, 2.5), function()
				if PortMood.atPort() then
					Audio.play("Thunder", Mood.Lightning.Volume)
				end
			end)
		end
	end)

	-- Phare et ampoules
	local beacons: { [BasePart]: CFrame } = {}
	local function addBeacon(inst: Instance)
		if inst:IsA("BasePart") then
			beacons[inst] = inst.CFrame
		end
	end
	for _, b in CollectionService:GetTagged("Beacon") do
		addBeacon(b)
	end
	CollectionService:GetInstanceAddedSignal("Beacon"):Connect(addBeacon)

	-- Bouées qui dansent et palmiers qui ondulent (village v6), côté client seulement
	local movers: { [Model]: { base: CFrame, phase: number, kind: string } } = {}
	local function addMover(kind: string)
		return function(inst: Instance)
			if inst:IsA("Model") then
				movers[inst] = { base = inst:GetPivot(), phase = math.random() * math.pi * 2, kind = kind }
			end
		end
	end
	for _, kind in { "Bob", "Sway" } do
		for _, m in CollectionService:GetTagged(kind) do
			addMover(kind)(m)
		end
		CollectionService:GetInstanceAddedSignal(kind):Connect(addMover(kind))
	end
	local MOVE_RANGE = 220

	local blinkAcc, phase = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		local port = PortMood.atPort()
		local k = math.min(1, dt * 1.2)
		for _, l in loops do
			local want = if port then l.target else 0
			l.level += (want - l.level) * k
			l.loop.setVolume(l.level)
		end
		for _, w in windows do
			w.Transparency = if port then 0 else 1
		end
		if not port then
			return
		end
		local t = os.clock()
		local camPos = workspace.CurrentCamera.CFrame.Position
		for m, mv in movers do
			if not m.Parent then
				movers[m] = nil
			elseif (mv.base.Position - camPos).Magnitude < MOVE_RANGE then
				local s = t * (if mv.kind == "Bob" then 1.4 else 0.7) + mv.phase
				if mv.kind == "Bob" then
					m:PivotTo(mv.base * CFrame.new(0, math.sin(s) * 0.25, 0) * CFrame.Angles(math.sin(s * 0.8) * 0.06, 0, math.cos(s) * 0.06))
				else
					m:PivotTo(mv.base * CFrame.Angles(math.sin(s) * 0.018, 0, math.cos(s * 0.9) * 0.014))
				end
			end
		end
		for part, base in beacons do
			if part.Parent then
				part.CFrame = base * CFrame.Angles(0, t * Mood.BeaconTurnSpeed, 0)
			else
				beacons[part] = nil
			end
		end
		blinkAcc += dt
		if blinkAcc >= Mood.MarqueeBlink then
			blinkAcc = 0
			phase = 1 - phase
			for _, b in CollectionService:GetTagged("Marquee") do
				if b:IsA("BasePart") then
					b.Transparency = if b:GetAttribute("Phase") == phase then 0 else 0.55
				end
			end
		end
	end)
end

return PortMood
