--!strict
-- Navettes-bateaux du port : chacune est une file d'attente vers l'hôtel.
--   Monter à bord (passerelle ou bouton « Embarquer ») réserve une place (4 au maximum).
--   Le premier passager lance un compte à rebours de 15 s, ramené à 3 s si le bateau est plein.
--   Des inconnus peuvent compléter le groupe tant que le bateau est à quai.
--   Au départ : téléportation du groupe vers un serveur réservé (Travel), ou, dans la place de
--   test Studio, lancement de la partie sur le même serveur (hooks.launch).
-- Attributs posés sur le joueur pour l'interface : Boat, BoatCount, BoatSeats, BoatDepartAt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Tuning = require(Config:WaitForChild("Tuning"))
local B = require(Config:WaitForChild("Building"))
local Places = require(Config:WaitForChild("Places"))
local Net = require(Shared:WaitForChild("Net"))
local Boats = require(script.Parent:WaitForChild("Boats"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Port = require(script.Parent:WaitForChild("Port"))
local Travel = require(script.Parent:WaitForChild("Travel"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

export type Hooks = {
	launch: (({ Player }) -> (boolean, string?))?,
	busy: (() -> boolean)?,
}

type Boat = {
	id: number,
	model: Model,
	board: BasePart,
	sign: TextLabel,
	prompt: ProximityPrompt?,
	quay: Vector3, -- point de retour sur le quai
	quayLook: Vector3, -- regard du joueur reposé sur le quai (dos au bateau)
	riders: { Player },
	departAt: number?,
	leaving: boolean,
}

local Shuttles = {}

local boats: { Boat } = {}
local hooks: Hooks = {}
local notify = Net.get(Net.Names.Notify)
local event = Net.get(Net.Names.Event)

local SEATS = Tuning.Port.Seats

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function inside(part: BasePart, pos: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

local function boatOf(player: Player): Boat?
	for _, boat in boats do
		if table.find(boat.riders, player) then
			return boat
		end
	end
	return nil
end

local function setRiderAttributes(boat: Boat)
	for _, player in boat.riders do
		player:SetAttribute("Boat", boat.id)
		player:SetAttribute("BoatCount", #boat.riders)
		player:SetAttribute("BoatSeats", SEATS)
		player:SetAttribute("BoatDepartAt", boat.departAt or 0)
	end
end

local function clearRider(player: Player)
	player:SetAttribute("Boat", nil)
	player:SetAttribute("BoatCount", nil)
	player:SetAttribute("BoatSeats", nil)
	player:SetAttribute("BoatDepartAt", nil)
end

local function freeze(player: Player, on: boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = if on then 0 else Tuning.Water.NormalWalkSpeed
		hum.JumpHeight = if on then 0 else 7.2
	end
end

local function updateSign(boat: Boat)
	if boat.prompt then
		boat.prompt.Enabled = not boat.leaving and #boat.riders < SEATS
	end
	local text: string
	if boat.leaving then
		text = `NAVETTE {boat.id}\nEN ROUTE`
	elseif #boat.riders == 0 then
		text = `NAVETTE {boat.id}\nEMBARQUEZ · 0/{SEATS}`
	else
		local left = math.max(0, math.ceil((boat.departAt or 0) - workspace:GetServerTimeNow()))
		text = `NAVETTE {boat.id} · {#boat.riders}/{SEATS}\nDÉPART DANS {left} S`
	end
	if boat.sign.Text ~= text then
		boat.sign.Text = text
	end
	boat.sign.TextColor3 = if #boat.riders >= SEATS or boat.leaving then Color3.fromRGB(255, 190, 90) else Color3.fromRGB(150, 255, 190)
end

local function removeRider(boat: Boat, player: Player)
	local i = table.find(boat.riders, player)
	if i then
		table.remove(boat.riders, i)
		clearRider(player)
		setRiderAttributes(boat)
	end
end

-- Repose un joueur sur le quai, face à son bateau
local function toQuay(boat: Boat, player: Player)
	local char = player.Character
	if char then
		char:PivotTo(CFrame.lookAt(boat.quay + Vector3.new(0, 3, 0), boat.quay + Vector3.new(0, 3, 0) + boat.quayLook))
	end
end

local function resetBoat(boat: Boat)
	for _, player in boat.riders do
		clearRider(player)
	end
	table.clear(boat.riders)
	boat.departAt = nil
	boat.leaving = false
	updateSign(boat)
end

local function depart(boat: Boat)
	boat.leaving = true
	local group = table.clone(boat.riders)
	for _, player in group do
		freeze(player, true)
		event:FireClient(player, { type = "boatDepart", boat = boat.id, size = #group })
	end
	updateSign(boat)

	local ok, err
	if Places.canTeleport() then
		ok, err = Travel.toGame(group, boat.id)
	elseif hooks.launch then
		task.wait(1.2) -- le temps du fondu au noir côté client
		ok, err = hooks.launch(group)
	else
		ok, err = false, "Studio : la téléportation ne marche pas ici. Ouvre la place de test (default.project.json) pour jouer."
	end

	if not ok then
		for _, player in group do
			freeze(player, false)
			event:FireClient(player, { type = "boatCancel" })
			say(player, `Départ annulé : {err or "erreur inconnue"}`, "bad")
		end
		resetBoat(boat)
		return
	end
	-- Téléportation en cours (ou partie lancée sur place) : le bateau se libère ensuite
	for _, player in group do
		Telemetry.departed(player)
		clearRider(player)
		if not Places.canTeleport() then
			freeze(player, false)
		end
	end
	task.delay(if Places.canTeleport() then 10 else 0.5, function()
		table.clear(boat.riders)
		resetBoat(boat)
	end)
end

local function step()
	local now = workspace:GetServerTimeNow()
	for _, boat in boats do
		if boat.leaving then
			continue
		end
		-- Départs : joueurs sortis de la zone, partis ou entrés dans l'hôtel
		for i = #boat.riders, 1, -1 do
			local player = boat.riders[i]
			local root = rootOf(player)
			if not player.Parent or not root or not inside(boat.board, root.Position) or player:GetAttribute("Status") == "active" then
				removeRider(boat, player)
				if player.Parent then
					say(player, `Tu as quitté la navette {boat.id}.`, "info")
				end
			end
		end
		-- Arrivées
		for _, player in Players:GetPlayers() do
			if table.find(boat.riders, player) or player:GetAttribute("Party") then
				continue
			end
			local root = rootOf(player)
			if not root or not inside(boat.board, root.Position) then
				continue
			end
			local other = boatOf(player)
			if other then
				removeRider(other, player)
			end
			if #boat.riders >= SEATS then
				toQuay(boat, player)
				say(player, `La navette {boat.id} est pleine : essaie la suivante.`, "bad")
				continue
			end
			table.insert(boat.riders, player)
			say(player, `À bord de la navette {boat.id} ! Départ dès que le compte à rebours est fini.`, "good")
			setRiderAttributes(boat)
		end
		-- Compte à rebours
		if #boat.riders == 0 then
			boat.departAt = nil
		else
			local before = boat.departAt
			if not boat.departAt then
				boat.departAt = now + Tuning.Port.Countdown
			end
			if #boat.riders >= SEATS then
				boat.departAt = math.min(boat.departAt :: number, now + Tuning.Port.FullCountdown)
			end
			if boat.departAt ~= before then
				setRiderAttributes(boat)
			end
			if now >= (boat.departAt :: number) then
				-- Place de test : une seule partie à la fois, on patiente à quai
				if hooks.busy and hooks.busy() and not Places.canTeleport() then
					boat.departAt = now + 5
					setRiderAttributes(boat)
					for _, player in boat.riders do
						say(player, "L'hôtel est occupé (test Studio) : départ dès la fin de la partie en cours.", "warn")
					end
				else
					task.spawn(depart, boat)
				end
			end
		end
		updateSign(boat)
	end
end

-- Embarquement direct depuis le quai (pratique sur mobile)
-- Téléportation refusée après plusieurs essais : le joueur retrouve ses jambes au port.
function Shuttles.release(player: Player)
	freeze(player, false)
	clearRider(player)
	event:FireClient(player, { type = "boatCancel" })
end

local function boardPrompt(boat: Boat, anchor: BasePart)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BoardPrompt"
	prompt.ActionText = "Embarquer"
	prompt.ObjectText = `Navette {boat.id} · vers l'hôtel`
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		if boat.leaving or #boat.riders >= SEATS or player:GetAttribute("Party") then
			say(player, `La navette {boat.id} ne prend plus personne.`, "bad")
			return
		end
		local char = player.Character
		if char then
			local spot = boat.board.CFrame * CFrame.new(math.random(-2, 2), -boat.board.Size.Y / 2 + 3, math.random(-1, 1))
			char:PivotTo(CFrame.lookAt(spot.Position, spot.Position + boat.board.CFrame.LookVector))
		end
	end)
	boat.prompt = prompt
	prompt.Parent = anchor
end

function Shuttles.init(port: Model, h: Hooks)
	hooks = h
	local _, _, _, z1, top = Port.bounds()
	local waterY = B.Origin.Y + Tuning.Water.StartOffset
	-- Navettes orange bouée (direction artistique du village), reconnaissables de loin
	local colors = { Color3.fromRGB(255, 133, 61) }
	local folder = Instance.new("Folder")
	folder.Name = "Shuttles"
	folder.Parent = port
	-- Postes d'amarrage : repères ShuttleBerth du modèle (village v6 : autour du ponton), sinon
	-- l'ancien alignement le long du bord Nord du quai
	type Berth = { cf: CFrame, dock: Vector3 }
	local berths: { Berth } = {}
	local markers = {}
	for _, m in CollectionService:GetTagged("ShuttleBerth") do
		if m:IsA("BasePart") and m:IsDescendantOf(port) then
			table.insert(markers, m)
		end
	end
	table.sort(markers, function(a, b)
		return ((a:GetAttribute("Index") :: number?) or 0) < ((b:GetAttribute("Index") :: number?) or 0)
	end)
	for _, m in markers do
		local p = m.Position
		local cf = CFrame.new(p.X, waterY, p.Z) * m.CFrame.Rotation
		table.insert(berths, { cf = cf, dock = (m:GetAttribute("Dock") :: Vector3?) or cf:PointToWorldSpace(Vector3.new(0, top - waterY, 11.5)) })
	end
	if #berths == 0 then
		for _, bx in Port.berths() do
			-- Proue vers l'hôtel (Nord), poupe contre le quai, 6 studs d'eau entre les deux
			table.insert(berths, { cf = CFrame.new(bx, waterY, z1 + 6 + 9) * CFrame.Angles(0, math.pi, 0), dock = Vector3.new(bx, top, z1 - 0.5) })
		end
	end
	for i, berth in berths do
		local cf = berth.cf
		local model = Boats.build(folder, `Shuttle{i}`, cf, { hull = colors[(i - 1) % #colors + 1], label = "NAVETTE", number = i, sign = true })
		-- Passerelle du quai (ou du ponton) au pont arrière
		local deckTop = waterY + 1.4
		local a = Vector3.new(berth.dock.X, top - 0.1, berth.dock.Z)
		local b = cf:PointToWorldSpace(Vector3.new(0, deckTop - 0.1 - waterY, 8.4))
		local inward = Vector3.new(a.X - b.X, 0, a.Z - b.Z).Unit -- du bateau vers le quai
		local ramp = Geo.part(folder, "Gangway", Vector3.new(3.4, 0.3, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), { Color = Color3.fromRGB(90, 95, 100), Material = Enum.Material.DiamondPlate })
		for _, s in { -1, 1 } do
			Geo.part(folder, "GangwayRail", Vector3.new(0.15, 1.1, (b - a).Magnitude), ramp.CFrame * CFrame.new(s * 1.65, 0.7, 0), { Color = Color3.fromRGB(230, 230, 225), Material = Enum.Material.Metal })
		end
		local sign = (model:FindFirstChild("StatusSign") :: BasePart):FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
		local boat: Boat = {
			id = i,
			model = model,
			board = model:FindFirstChild("Board") :: BasePart,
			sign = sign:FindFirstChildOfClass("TextLabel") :: TextLabel,
			quay = a + inward * 4.5 + Vector3.new(0, 0.1, 0),
			quayLook = inward,
			riders = {},
			departAt = nil,
			leaving = false,
		}
		-- Borne « Embarquer » à côté de la passerelle, sur le quai
		local side = Vector3.new(-inward.Z, 0, inward.X)
		local postAt = a + inward * 2.2 + side * 3 + Vector3.new(0, 1.9, 0)
		local post = Geo.part(folder, "BoardPost", Vector3.new(0.6, 3.6, 0.6), CFrame.new(postAt), { Color = Color3.fromRGB(150, 255, 190), Material = Enum.Material.Neon, CastShadow = false })
		boardPrompt(boat, post)
		updateSign(boat)
		table.insert(boats, boat)
	end
	Net.get(Net.Names.LeaveBoat).OnServerEvent:Connect(function(player)
		local boat = boatOf(player)
		if boat and not boat.leaving then
			removeRider(boat, player)
			toQuay(boat, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local boat = boatOf(player)
		if boat then
			removeRider(boat, player)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			step()
		end
	end)
end

return Shuttles
