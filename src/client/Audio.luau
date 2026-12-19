--!strict
-- Moteur audio du client (API audio moderne : AudioPlayer, AudioEmitter, AudioListener, Wire).
-- Tous les sons passent par un bus maître : Fader -> Filtre (étouffé sous l'eau) -> sortie.
-- Les sons d'événements serveur arrivent par le remote Sfx (clé de Config.Sounds + position).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sounds = require(Shared:WaitForChild("Config"):WaitForChild("Sounds"))
local Net = require(Shared:WaitForChild("Net"))

local Audio = {}

local camera = workspace.CurrentCamera
local rng = Random.new()

local bus: AudioFader
local muffle: AudioFilter
local holder: Folder

local function wire(source: Instance, target: Instance, parent: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = parent
end

local function makePlayer(key: string, parent: Instance): (AudioPlayer?, Sounds.SoundDef?)
	local def = Sounds[key]
	if not def then
		warn(`[Audio] son inconnu : {key}`)
		return nil, nil
	end
	local p = Instance.new("AudioPlayer")
	p.Name = key
	p.Asset = def.id
	local start = def.start
	if def.variants and #def.variants > 0 then
		local v = def.variants[rng:NextInteger(1, #def.variants)]
		p.Asset = v.id
		start = v.start or start
	end
	p.Volume = def.volume
	p.Looping = def.loop == true
	if def.pitch then
		p.PlaybackSpeed = rng:NextNumber(def.pitch[1], def.pitch[2])
	end
	if def.length then
		local s = start or 0
		p.PlaybackRegion = NumberRange.new(s, s + def.length)
	end
	p.Parent = parent
	return p, def
end

-- Joue dès que le fichier est chargé (un AudioPlayer pas encore prêt ignore Play).
local function start(p: AudioPlayer)
	if p.IsReady then
		p:Play()
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while not p.IsReady and p.Parent and os.clock() - t0 < 10 do
			task.wait(0.05)
		end
		if p.Parent and p.IsReady then
			p:Play()
		end
	end)
end

local function cleanupAfter(p: AudioPlayer, root: Instance, def: Sounds.SoundDef)
	local done = false
	local function finish()
		if not done then
			done = true
			root:Destroy()
		end
	end
	p.Ended:Connect(finish)
	task.delay((def.length or 30) / math.max(0.1, p.PlaybackSpeed) + 2, finish)
end

-- Son 2D ponctuel (interface, frayeurs).
function Audio.play(key: string, volumeScale: number?, pitch: number?)
	local root = Instance.new("Folder")
	root.Name = `2D_{key}`
	root.Parent = holder
	local p, def = makePlayer(key, root)
	if not p or not def then
		root:Destroy()
		return
	end
	if volumeScale then
		p.Volume *= volumeScale
	end
	if pitch then
		p.PlaybackSpeed = pitch
	end
	wire(p, bus, root)
	start(p)
	cleanupAfter(p, root, def)
end

local function emitterAt(parent: Instance, range: number): AudioEmitter
	local e = Instance.new("AudioEmitter")
	local curve = {}
	curve[range * 0.15] = 1
	curve[range * 0.5] = 0.35
	curve[range] = 0
	e:SetDistanceAttenuation(curve)
	e.Parent = parent
	return e
end

-- Étouffement d'une source : derrière un mur, le son perd ses aigus et un peu de volume ;
-- à un autre étage, beaucoup plus. Renvoie (fréquence de coupure, gain).
local occParams = RaycastParams.new()
occParams.FilterType = Enum.RaycastFilterType.Include
occParams.IgnoreWater = true
local occRefresh = 0
local function refreshOcclusion()
	if os.clock() < occRefresh then
		return
	end
	occRefresh = os.clock() + 2
	local list: { Instance } = {}
	local hotel = workspace:FindFirstChild("Hotel")
	if hotel then
		table.insert(list, hotel)
	end
	occParams.FilterDescendantsInstances = list
end

function Audio.occlusion(position: Vector3): (number, number)
	refreshOcclusion()
	local ear = camera.CFrame.Position
	local floorGap = math.floor(math.abs(position.Y - ear.Y) / 12 + 0.25)
	if floorGap >= 1 then
		return 420, math.max(0.15, 0.55 - 0.2 * (floorGap - 1))
	end
	local delta = position - ear
	local hit = workspace:Raycast(ear, delta, occParams)
	if hit and hit.Distance < delta.Magnitude - 1.5 then
		-- une deuxième paroi étouffe encore plus
		local again = workspace:Raycast(hit.Position + delta.Unit * 1.2, position - (hit.Position + delta.Unit * 1.2), occParams)
		if again and (again.Position - position).Magnitude > 1.5 then
			return 650, 0.5
		end
		return 1300, 0.72
	end
	return 22000, 1
end

-- Son 3D ponctuel à une position du monde. occlude : étouffé par les murs et les étages.
-- Renvoie le lecteur (ou nil) pour qui veut le suivre.
function Audio.playAt(key: string, position: Vector3, volumeScale: number?, occlude: boolean?): AudioPlayer?
	local def = Sounds[key]
	if not def then
		return nil
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = `Sfx_{key}`
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain
	local p = makePlayer(key, anchor)
	if not p then
		anchor:Destroy()
		return nil
	end
	if volumeScale then
		p.Volume *= volumeScale
	end
	local e = emitterAt(anchor, def.range or 60)
	if occlude then
		local freq, gain = Audio.occlusion(position)
		p.Volume *= gain
		if freq < 20000 then
			local f = Instance.new("AudioFilter")
			f.FilterType = Enum.AudioFilterType.Lowpass12dB
			f.Frequency = freq
			f.Parent = anchor
			wire(p, f, anchor)
			wire(f, e, anchor)
		else
			wire(p, e, anchor)
		end
	else
		wire(p, e, anchor)
	end
	start(p)
	cleanupAfter(p, anchor, def)
	return p
end

export type Loop = { player: AudioPlayer, setVolume: (number) -> (), stop: () -> (), filter: AudioFilter? }

-- Son 2D continu. setVolume(x) règle le niveau relatif (0 à 1+) avec un léger lissage.
function Audio.loop(key: string): Loop?
	local root = Instance.new("Folder")
	root.Name = `Loop_{key}`
	root.Parent = holder
	local p, def = makePlayer(key, root)
	if not p or not def then
		root:Destroy()
		return nil
	end
	p.Looping = true
	local base = def.volume
	p.Volume = 0
	wire(p, bus, root)
	start(p)
	return {
		player = p,
		setVolume = function(v: number)
			p.Volume = base * v
		end,
		stop = function()
			root:Destroy()
		end,
	}
end

-- Son 3D continu attaché à une pièce (feu de camp, gouttes…).
function Audio.loopOn(key: string, part: BasePart): Loop?
	local def = Sounds[key]
	if not def then
		return nil
	end
	local p = makePlayer(key, part)
	if not p then
		return nil
	end
	p.Looping = true
	local e = emitterAt(part, def.range or 40)
	-- Filtre réglable (étouffement derrière les murs, voir Audio.occlusion)
	local f = Instance.new("AudioFilter")
	f.FilterType = Enum.AudioFilterType.Lowpass12dB
	f.Frequency = 22000
	f.Parent = part
	wire(p, f, part)
	wire(f, e, part)
	start(p)
	return {
		player = p,
		filter = f,
		setVolume = function(v: number)
			p.Volume = def.volume * v
		end,
		stop = function()
			p:Destroy()
			f:Destroy()
			e:Destroy()
		end,
	}
end

-- Sous l'eau : tout devient sourd. Dans l'hôtel : léger étouffement.
local muffleTarget = 22000
function Audio.setMuffle(level: "none" | "inside" | "underwater")
	muffleTarget = if level == "underwater" then 550 elseif level == "inside" then 9000 else 22000
end

function Audio.setMasterVolume(v: number)
	bus.Volume = v
end

function Audio.start()
	-- SoundService.DefaultListenerLocation ne se règle que dans Studio (Propriétés) ;
	-- on crée notre propre micro sur la caméra ci-dessous.
	holder = Instance.new("Folder")
	holder.Name = "GameAudio"
	holder.Parent = SoundService

	bus = Instance.new("AudioFader")
	bus.Name = "Master"
	bus.Volume = 1
	bus.Parent = holder
	muffle = Instance.new("AudioFilter")
	muffle.Name = "Muffle"
	muffle.FilterType = Enum.AudioFilterType.Lowpass12dB
	muffle.Frequency = 22000
	muffle.Q = 0.707
	muffle.Parent = holder
	local out = Instance.new("AudioDeviceOutput")
	out.Name = "Speakers"
	out.Parent = holder
	wire(bus, muffle, holder)
	wire(muffle, out, holder)

	-- Micro virtuel sur la caméra (suit les changements de caméra).
	local function attachListener()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		camera = cam
		local listener = cam:FindFirstChild("GameListener") :: AudioListener?
		if not listener then
			local l = Instance.new("AudioListener")
			l.Name = "GameListener"
			l.Parent = cam
			wire(l, bus, l)
		end
	end
	attachListener()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(attachListener)

	-- Lissage du filtre
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		local f = muffle.Frequency
		local k = math.min(1, dt * 6)
		muffle.Frequency = math.exp(math.log(f) + (math.log(muffleTarget) - math.log(f)) * k)
	end)

	-- Sons d'événements serveur
	Net.get(Net.Names.Sfx).OnClientEvent:Connect(function(key: string, position: Vector3?, volume: number?)
		if typeof(key) ~= "string" then
			return
		end
		if typeof(position) == "Vector3" then
			Audio.playAt(key, position, volume)
		else
			Audio.play(key, volume)
		end
	end)
end

return Audio
