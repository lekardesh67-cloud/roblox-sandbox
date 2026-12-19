--!strict
-- Machine à états d'une expédition (une à la fois par serveur, 1 à 4 joueurs).
--   Lieu « partie » : Waiting (le groupe arrive) -> Prep (eau immobile) -> Rising (eau qui monte)
--                     -> Ending (bilan) -> Leaving (retour au port)
--   Place de test « dev » : Lobby (hôtel libre) -> Prep -> Rising -> Ending -> Lobby, la partie
--                     étant lancée par une navette du port sur le même serveur.
-- Toute la logique qui touche aux crédits et au sac est exécutée ici, côté serveur.
--
-- État répliqué :
--   ReplicatedStorage attributs : Phase, PhaseEndsAt, WaterY, RoofState, RoofEndsAt, FloorCount
--   Player attributs : Credits, BestFloor, Status, Floor, Oxygen, OxygenMax,
--                      BagCapacity, BagValue, BagJson

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Floors = require(Config:WaitForChild("Floors"))
local Progression = require(Config:WaitForChild("Progression"))
local Tuning = require(Config:WaitForChild("Tuning"))
local B = require(Config:WaitForChild("Building"))
local Net = require(Shared:WaitForChild("Net"))

local Difficulty = require(script.Parent:WaitForChild("Difficulty"))
local Doors = require(script.Parent:WaitForChild("Doors"))
local Shortcuts = require(script.Parent:WaitForChild("Shortcuts"))
local HotelBuilder = require(script.Parent:WaitForChild("HotelBuilder"))
local Loot = require(script.Parent:WaitForChild("Loot"))
local LivingLoot = require(script.Parent:WaitForChild("LivingLoot"))
local Rescue = require(script.Parent:WaitForChild("Rescue"))
local Monster = require(script.Parent:WaitForChild("Monster"))
local GroomDirector = require(script.Parent:WaitForChild("GroomDirector"))
local GroomStats = require(script.Parent:WaitForChild("GroomStats"))
local Pings = require(script.Parent:WaitForChild("Pings"))
local Noise = require(script.Parent:WaitForChild("Noise"))
local Objectives = require(script.Parent:WaitForChild("Objectives"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Survival = require(script.Parent:WaitForChild("Survival"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))
local Collection = require(script.Parent:WaitForChild("Collection"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Places = require(Config:WaitForChild("Places"))
local Boats = require(script.Parent:WaitForChild("Boats"))
local Travel = require(script.Parent:WaitForChild("Travel"))
local World = require(script.Parent:WaitForChild("World"))
local Vaults = require(script.Parent:WaitForChild("Vaults"))
local ToolsServer = require(script.Parent:WaitForChild("Tools"))
local ToolsConfig = require(Config:WaitForChild("Tools"))

type Status = "lobby" | "active" | "extracted" | "dead" | "drowned" | "late" | "left" | "caught"
type PState = {
	status: Status,
	bag: { Loot.LootItem },
	capacity: number,
	oxygen: number,
	oxygenMax: number,
	maxFloor: number,
	waterSpeed: number,
	seenLoot: { [number]: boolean },
	startedAt: number, -- entrée dans l'hôtel (XP : temps survécu)
	endedAt: number?,
	heldUntil: number, -- tenu par le Groom (secoué) jusqu'à cet instant
	secondChance: boolean?, -- seconde chance solo déjà utilisée dans cette partie
	xpDone: boolean, -- XP de la partie déjà comptée
}

local Expedition = {}

local layout = HotelBuilder.getLayout()
local notify = Net.get(Net.Names.Notify)
local summaryRemote = Net.get(Net.Names.Summary)
local chooseReplace = Net.get(Net.Names.ChooseReplace)
local replaceChoice = Net.get(Net.Names.ReplaceChoice)
local role = Places.role()
local phase = if role == "dev" then "Lobby" else "Waiting"
local states: { [Player]: PState } = {}
local runSize = 0 -- joueurs au départ de la partie en cours
local pendingReplace: { [Player]: BasePart } = {}
local waterLevel = 0 -- hauteur de l'eau (monte au rythme de l'étage qu'elle traverse)
local monsterWakeAt = math.huge -- réveil du Groom (chasse) : après ce délai et quand un joueur atteint l'étage 2
local runStart = 0
local roofState = "Idle" -- Idle | Calling | Open | Closed
local roofTimer = 0
local water: Part
local runId = 0
local starting = false -- la reconstruction de l'hôtel cède la main : pas de double départ
local hotelRuns = 0 -- l'hôtel construit au lancement sert à la première partie
local waterFloor = 1 -- dernier étage atteint par l'eau (pour les grondements)
local expectedSize: number? = nil -- taille du groupe annoncée par le port
local returnHandler: ((Player) -> ())? = nil -- place « dev » : retour au port sur le même serveur
local rescueBoat: Model? = nil
local rescueBaseCF = CFrame.new()
local arrival: { start: Vector3, look: Vector3, side: Vector3 }? = nil
local connected: { [Player]: boolean } = {}
local systemsReady = false -- hôtel construit et systèmes prêts

local WATER_BASE = layout.floorY(1) + Tuning.Water.StartOffset

---------------------------------------------------------------------------
-- Utilitaires
---------------------------------------------------------------------------

local function setPhase(name: string, duration: number?)
	phase = name
	ReplicatedStorage:SetAttribute("Phase", name)
	ReplicatedStorage:SetAttribute("PhaseEndsAt", if duration then workspace:GetServerTimeNow() + duration else 0)
end

local function setRoof(state: string, duration: number?)
	roofState = state
	ReplicatedStorage:SetAttribute("RoofState", state)
	ReplicatedStorage:SetAttribute("RoofEndsAt", if duration then workspace:GetServerTimeNow() + duration else 0)
	local pad = CollectionService:GetTagged("Helipad")[1] :: BasePart?
	if pad then
		local open = state == "Open"
		pad.Material = if open then Enum.Material.Neon else Enum.Material.SmoothPlastic
		pad.Color = if open then Color3.fromRGB(255, 230, 120) else Color3.fromRGB(70, 70, 80)
		local light = pad:FindFirstChildOfClass("SpotLight")
		if light then
			light.Brightness = if open then 8 else 0
		end
	end
end

local function bagValue(s: PState): number
	local total = 0
	for _, it in s.bag do
		total += it.value
	end
	return total
end

local function syncPlayer(player: Player)
	local s = states[player]
	if not s then
		return
	end
	player:SetAttribute("Status", s.status)
	player:SetAttribute("BagCapacity", s.capacity)
	player:SetAttribute("BagValue", bagValue(s))
	player:SetAttribute("BagJson", HttpService:JSONEncode(s.bag))
	player:SetAttribute("Oxygen", s.oxygen)
	player:SetAttribute("OxygenMax", s.oxygenMax)
end

local function say(player: Player?, text: string, kind: string?)
	if player then
		notify:FireClient(player, { text = text, kind = kind or "info" })
	else
		notify:FireAllClients({ text = text, kind = kind or "info" })
	end
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function humanoidOf(player: Player): Humanoid?
	local char = player.Character
	return if char then char:FindFirstChildOfClass("Humanoid") else nil
end

local function teleport(player: Player, position: Vector3, look: Vector3?)
	local char = player.Character
	if char then
		local at = position + Vector3.new(0, 3, 0)
		char:PivotTo(if look and look.Magnitude > 0 then CFrame.lookAt(at, at + look) else CFrame.new(at))
	end
end

-- Hors de l'hôtel, les joueurs du groupe attendent sur le pont du bateau de Récup.
local function boatPosition(): Vector3
	local deck = rescueBoat and rescueBoat:FindFirstChild("Deck") :: BasePart?
	return if deck then deck.Position + Vector3.new(0, deck.Size.Y / 2, 0) else layout.center + Vector3.new(0, 4, -40)
end

-- Le bateau suit le niveau de l'eau pour que l'équipe regarde l'hôtel couler.
local function placeRescueBoat(wy: number)
	if rescueBoat then
		rescueBoat:PivotTo(rescueBaseCF + Vector3.new(0, wy, 0))
	end
end

local function activeCount(): number
	local n = 0
	for _, s in states do
		if s.status == "active" then
			n += 1
		end
	end
	return n
end

local function setWalkSpeed(player: Player, speed: number)
	-- Point unique de réglage de la vitesse : à migrer vers le Character Controller
	-- Library quand le sprint et l'accroupissement arrivent (lot 2).
	local h = humanoidOf(player)
	if h and h.WalkSpeed ~= speed then
		h.WalkSpeed = speed
	end
end

---------------------------------------------------------------------------
-- Fin de parcours d'un joueur
---------------------------------------------------------------------------

-- XP de récupérateur : gagnée à chaque partie, même en mourant (on perd le sac, jamais
-- la progression). Renvoie le détail pour le bilan.
local function grantXp(player: Player, extracted: boolean, roof: boolean?): { [string]: any }?
	local s = states[player]
	if not s or s.xpDone then
		return nil
	end
	s.xpDone = true
	local run = Progression.runXp({
		maxFloor = s.maxFloor,
		touched = (player:GetAttribute("RunTouched") :: number?) or 0,
		seconds = os.clock() - s.startedAt,
		extracted = extracted,
		roof = roof,
	})
	local before, after = Profile.addRun(player, run.total, not extracted)
	Collection.setLastXp(player, run.total)
	task.spawn(Profile.save, player)
	local level, into, need = Progression.level((player:GetAttribute("Xp") :: number?) or 0)
	return { total = run.total, lines = run.lines, levelBefore = before, level = level, into = into, need = need, levelUp = after > before }
end

local function sendSummary(player: Player, result: string, gained: number, lost: number, where: string?, items: number?)
	local s = states[player]
	local runIndex = ((player:GetAttribute("Runs") :: number?) or 0) + 1
	local xp = grantXp(player, result == "extracted", result == "extracted" and where == "toit")
	if xp then -- une seule fois par partie
		Telemetry.runEnded(player, runIndex, result, gained, if s then s.maxFloor else 1, gained + lost, where)
		GroomStats.finish(player, result)
	end
	summaryRemote:FireClient(player, {
		result = result,
		where = where,
		gained = gained,
		lost = lost,
		credits = player:GetAttribute("Credits") or 0,
		bestFloor = player:GetAttribute("BestFloor") or 1,
		maxFloor = if s then s.maxFloor else 1,
		xp = xp,
		items = items,
	})
end

function Expedition.extract(player: Player, where: string)
	local s = states[player]
	if not s or s.status ~= "active" then
		return
	end
	local value = bagValue(s)
	local haul = s.bag
	s.status = "extracted"
	s.bag = {}
	pendingReplace[player] = nil
	Survival.finish(player)
	-- Le sac part au port, couvert de vase : nettoyage, puis vendre ou garder (Collection).
	-- Variantes tirées et profil sauvegardé tout de suite.
	LivingLoot.onExtract(player, haul) -- part des aidants de la cuvette en or
	Rescue.onExtract(player) -- badges de coéquipiers tombés rapportés au port
	Collection.addMuddy(player, haul)
	if #haul > 0 then
		Telemetry.milestone(player, "extract")
	end
	setWalkSpeed(player, Tuning.Water.NormalWalkSpeed)
	syncPlayer(player)
	teleport(player, boatPosition())
	sendSummary(player, "extracted", value, 0, where, #haul)
	say(player, "Le bateau de Récup t'attend : tes trouvailles seront nettoyées au port.", "info")
	say(nil, `{player.DisplayName} s'est extrait ({where}) avec {#haul} trouvaille(s)`, "good")
end

local function fail(player: Player, reason: Status)
	local s = states[player]
	if not s or s.status ~= "active" then
		return
	end
	local lost = bagValue(s)
	local items = s.bag
	local root = rootOf(player)
	s.status = reason
	s.bag = {}
	pendingReplace[player] = nil
	Survival.finish(player)
	syncPlayer(player)
	-- Badge laissé sur place pour un coéquipier encore en jeu (sauf déconnexion)
	Rescue.onFall(player, if reason == "left" then {} else items, if root then root.Position else nil)
	sendSummary(player, reason, 0, lost)
	if player.Parent then
		local text = if reason == "drowned"
			then `{player.DisplayName} s'est noyé`
			elseif reason == "late" then `{player.DisplayName} a raté l'hélicoptère`
			elseif reason == "caught" then `{player.DisplayName} s'est fait attraper par le Groom`
			else `{player.DisplayName} n'a pas survécu`
		say(nil, text, "bad")
	end
end

---------------------------------------------------------------------------
-- Sorties
---------------------------------------------------------------------------

function Expedition.tryMidExit(player: Player)
	local s = states[player]
	if not s or s.status ~= "active" then
		return
	end
	local commitFloor = Tuning.Extraction.CommitAfterFloor
	if commitFloor and s.maxFloor >= commitFloor then
		say(player, "Tu es engagé : la prochaine sortie est sur le toit.", "bad")
		return
	end
	local root = rootOf(player)
	local floor = if root then layout.floorAt(root.Position.Y + 0.5) else s.maxFloor
	Expedition.extract(player, `étage {floor}`)
end

function Expedition.callRadio(player: Player)
	local s = states[player]
	if not s or s.status ~= "active" or roofState ~= "Idle" then
		return
	end
	if not Objectives.hasBattery() then
		say(player, "La radio est morte : trouve sa batterie (cachée au 4e ou au 5e).", "bad")
		return
	end
	setRoof("Calling", Tuning.Extraction.RoofWaitTime)
	local radio = CollectionService:GetTagged("Radio")[1] :: BasePart?
	if radio then
		Sfx.at("RadioStatic", radio.Position)
	end
	roofTimer = Tuning.Extraction.RoofWaitTime
	say(nil, `{player.DisplayName} a appelé les secours ! Hélicoptère dans {Tuning.Extraction.RoofWaitTime} s`, "warn")
end

local function onHelipad(player: Player): boolean
	local root = rootOf(player)
	local pad = CollectionService:GetTagged("Helipad")[1] :: BasePart?
	if not root or not pad then
		return false
	end
	local flat = Vector3.new(root.Position.X - pad.Position.X, 0, root.Position.Z - pad.Position.Z)
	return flat.Magnitude <= Tuning.Extraction.HelipadRadius and root.Position.Y >= layout.roofY - 1
end

---------------------------------------------------------------------------
-- Seconde chance (solo, une fois par partie) : la noyade ou la prise mortelle du Groom
-- devient un moment de frayeur. Noyade : poche d'air, l'hôtel garde l'objet le plus
-- précieux. Prise : le Groom secoue et relâche comme une prise ordinaire (objet gardé).
---------------------------------------------------------------------------

local function secondChance(player: Player, why: string): boolean
	local s = states[player]
	if not s or s.status ~= "active" or not Tuning.Coop.SoloSecondChance or runSize ~= 1 or s.secondChance then
		return false
	end
	s.secondChance = true
	local taken: Loot.LootItem? = nil
	if why == "drowned" and Tuning.Coop.SecondChanceTakesBest then
		local best = 0
		for i, it in s.bag do
			if not taken or it.value > taken.value then
				taken, best = it, i
			end
		end
		if taken then
			table.remove(s.bag, best)
		end
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Health = math.max(hum.Health, Tuning.Coop.SecondChanceHealth)
	end
	syncPlayer(player)
	local text = if why == "drowned"
		then "💫 SECONDE CHANCE : une poche d'air ! Remonte vite, la prochaine fois sera la bonne."
		else "💫 SECONDE CHANCE : tu t'arraches aux griffes du Groom ! La prochaine prise sera fatale."
	say(player, if taken then text .. `\nL'hôtel garde : {taken.name}.` else text, "warn")
	Sfx.event(player, { type = "secondChance", why = why, taken = if taken then taken.name else nil })
	Telemetry.event(player, "Seconde_Chance", (player:GetAttribute("Floor") :: number?) or 1, why)
	return true
end

---------------------------------------------------------------------------
-- Sac
---------------------------------------------------------------------------

local function countPickup(player: Player, seen: { [number]: boolean }, item: Loot.LootItem)
	local id = item.pickupId
	if not id or seen[id] then return end
	seen[id] = true
	player:SetAttribute("RunTouched", ((player:GetAttribute("RunTouched") :: number?) or 0) + 1)
end

local function onPickup(player: Player, part: BasePart)
	local s = states[player]
	if phase ~= "Prep" and phase ~= "Rising" then
		return
	end
	if not s or s.status ~= "active" then
		return
	end
	local item = Loot.readItem(part)
	if #s.bag < s.capacity then
		part:Destroy()
		table.insert(s.bag, item)
		countPickup(player, s.seenLoot, item)
		Telemetry.milestone(player, "treasure", os.clock() - s.startedAt)
		syncPlayer(player)
		Noise.emit(part.Position, Tuning.Noise.Pickup, player, "pickup")
		Sfx.event(player, { type = "pickup", id = item.id, name = item.name, value = item.value, rarity = item.rarity })
	else
		pendingReplace[player] = part
		chooseReplace:FireClient(player, { bag = s.bag, item = item })
	end
end

local function onReplaceChoice(player: Player, index: any)
	local part = pendingReplace[player]
	pendingReplace[player] = nil
	local s = states[player]
	if not part or not part.Parent or not s or s.status ~= "active" then
		return
	end
	if typeof(index) ~= "number" or index ~= index // 1 or index < 1 or index > #s.bag then
		return -- annulation ou valeur invalide
	end
	local root = rootOf(player)
	if not root or (root.Position - part.Position).Magnitude > 14 then
		say(player, "Trop loin de l'objet.", "bad")
		return
	end
	local newItem = Loot.readItem(part)
	local dropped = table.remove(s.bag, index) :: Loot.LootItem
	part:Destroy()
	table.insert(s.bag, newItem)
	countPickup(player, s.seenLoot, newItem)
	Loot.spawnAt(dropped, root.Position - Vector3.new(0, 2, 0))
	syncPlayer(player)
	say(player, `{dropped.name} déposé, {newItem.name} ramassé`, "info")
end

---------------------------------------------------------------------------
-- Cycle de vie
---------------------------------------------------------------------------

local function resetWorld()
	Loot.clear()
	LivingLoot.clear()
	Rescue.clear()
	Survival.clear()
	Monster.reset()
	Doors.clear()
	Objectives.clear()
	Vaults.clear()
	ToolsServer.clear()
	setRoof("Idle")
	water.Position = Vector3.new(water.Position.X, WATER_BASE - water.Size.Y / 2, water.Position.Z)
	ReplicatedStorage:SetAttribute("WaterY", WATER_BASE)
	waterLevel = WATER_BASE
	monsterWakeAt = math.huge
	GroomDirector.stop()
	placeRescueBoat(WATER_BASE)
end

-- Fait entrer un joueur dans l'hôtel (départ, ou retardataire du groupe pendant la préparation).
local function activate(player: Player, slot: number)
	local s = states[player]
	if not s or not arrival then
		return
	end
	s.status = "active"
	s.bag = {}
	s.capacity = Tuning.Bag.BaseCapacity + Profile.level(player, "bag") * (Upgrades.get("bag") :: any).effect + Collection.bagBonus(player)
	s.oxygenMax = Tuning.Oxygen.Base + Profile.level(player, "oxygen") * (Upgrades.get("oxygen") :: any).effect
	s.waterSpeed = Tuning.Water.SlowWalkSpeed + Profile.level(player, "fins") * (Upgrades.get("fins") :: any).effect
	s.oxygen = s.oxygenMax
	s.maxFloor = 1
	table.clear(s.seenLoot)
	player:SetAttribute("RoofOnly", false)
	player:SetAttribute("RunTouched", 0)
	s.startedAt = os.clock()
	s.endedAt = nil
	s.heldUntil = 0
	s.secondChance = false
	s.xpDone = false
	player:SetAttribute("Floor", 1)
	player:SetAttribute("Party", true)
	Survival.begin(player)
	syncPlayer(player)
	teleport(player, arrival.start + arrival.side * ((slot - 2.5) * 3), arrival.look)
end

function Expedition.start(participants: { Player }): boolean
	if starting or (phase ~= "Lobby" and phase ~= "Waiting") then
		return false
	end
	local list = {}
	for _, player in participants do
		if #list >= Tuning.MaxPlayers then
			break
		end
		if states[player] and player.Parent and player.Character then
			table.insert(list, player)
		end
	end
	if #list == 0 then
		return false
	end

	runId += 1
	resetWorld()
	-- Nouveau plan d'étages à chaque partie (graine aléatoire) ; le premier hôtel est
	-- celui construit au lancement du serveur.
	hotelRuns += 1
	if hotelRuns > 1 then
		starting = true
		local ok, err = pcall(HotelBuilder.build)
		starting = false
		if not ok then
			warn("Reconstruction de l'hôtel impossible : " .. tostring(err))
		end
	end
	-- Difficulté selon la taille du groupe : vitesse et ouïe du Groom, vitesse de l'eau
	Difficulty.set(#list, list)
	runSize = #list -- seconde chance réservée au solo
	Objectives.setup() -- avant le butin : les objets d'objectif réservent leurs emplacements
	-- Pièces scellées et coffres (pied-de-biche) : après les objectifs, avant le butin
	local sealed = Vaults.setup()
	Loot.populate(#list, sealed, ToolsConfig.Sealed.ItemsInside, ToolsConfig.Sealed.Rolls, ToolsConfig.Sealed.RankBonus, ToolsConfig.Sealed.MaxRank)
	LivingLoot.populate() -- butin vivant : coffres engloutis, vitrines du prototype
	Survival.populate(layout.floorCount)
	Doors.shuffle(function(player)
		say(nil, `{player.DisplayName} a forcé une porte condamnée`, "info")
	end)

	local start = CollectionService:GetTagged("HotelStart")[1] :: BasePart
	-- Regard d'arrivée : vers l'intérieur de l'hôtel (pas vers la porte de sortie)
	local lookX, lookZ = start:GetAttribute("LookX") :: number?, start:GetAttribute("LookZ") :: number?
	local look = Vector3.new(0, 0, -1)
	if lookX and lookZ then
		look = Vector3.new(lookX, 0, lookZ)
	else
		-- Hôtel généré avant l'ajout de l'attribut : on vise le centre du bâtiment
		local hotel = workspace:FindFirstChild("Hotel")
		if hotel and hotel:IsA("Model") then
			local toCenter = hotel:GetBoundingBox().Position - start.Position
			toCenter = Vector3.new(toCenter.X, 0, toCenter.Z)
			if toCenter.Magnitude > 1 then
				look = toCenter.Unit
			end
		end
	end
	arrival = { start = start.Position, look = look, side = Vector3.new(-look.Z, 0, look.X) }
	for i, player in list do
		activate(player, i)
	end

	setPhase("Prep", Tuning.Water.PrepTime)
	waterFloor = 1
	Sfx.event(nil, { type = "intro", prep = Tuning.Water.PrepTime, players = #list, look = arrival.look })
	local myRun = runId
	task.delay(Tuning.Water.PrepTime, function()
		if runId == myRun and phase == "Prep" then
			setPhase("Rising")
			Sfx.all("StructureCrack", 0.8)
			Sfx.event(nil, { type = "rising" })
			-- Le Groom se montre à l'étage 1 (première apparition, GroomDirector), mais ne chasse
			-- qu'à partir de l'étage 2 : réveil quand le délai est passé ET qu'un joueur y est.
			GroomDirector.begin()
			GroomStats.begin()
			monsterWakeAt = os.clock() + Tuning.Monster.WakeDelay
		end
	end)
	return true
end

-- Lieu « partie » : on attend que tout le groupe annoncé par le port soit arrivé (ou le
-- délai maximal), puis on part. Sans données de groupe (test Studio de cette place seule),
-- on part avec les joueurs présents après un court délai.
local function awaitGroup()
	setPhase("Waiting", Tuning.Lobby.GroupWait)
	local myRun = runId
	local deadline = os.clock() + Tuning.Lobby.GroupWait
	local firstReady: number? = nil
	while runId == myRun and phase == "Waiting" do
		task.wait(0.5)
		local ready = {}
		for player in states do
			if player.Parent and rootOf(player) then
				table.insert(ready, player)
			end
		end
		ReplicatedStorage:SetAttribute("GroupHere", #ready)
		ReplicatedStorage:SetAttribute("GroupSize", expectedSize or #ready)
		if #ready == 0 then
			continue
		end
		firstReady = firstReady or os.clock()
		local complete = if expectedSize then #ready >= expectedSize else os.clock() - (firstReady :: number) >= Tuning.Lobby.SoloTestDelay
		if complete or os.clock() >= deadline then
			if Expedition.start(ready) then
				return
			end
		end
	end
end

-- Fin de partie : tout le monde rentre au port, butin déjà crédité et sauvegardé.
local function finishRun()
	runId += 1
	local present = {}
	for player, s in states do
		if player.Parent and s.status ~= "left" then
			table.insert(present, player)
		end
	end
	if role == "dev" then
		-- Même serveur : retour direct sur le quai, l'hôtel redevient libre
		resetWorld()
		for _, player in present do
			player:SetAttribute("Party", nil)
			player:SetAttribute("Status", "lobby")
			player:SetAttribute("Floor", nil)
			setWalkSpeed(player, Tuning.Water.NormalWalkSpeed)
			if returnHandler then
				returnHandler(player)
			end
		end
		table.clear(states)
		setPhase("Lobby")
	elseif Places.canTeleport() then
		setPhase("Leaving")
		local ok, err = Travel.toLobby(present)
		if not ok then
			warn("[Expedition] Retour au port impossible :", err)
			say(nil, "Retour au port impossible pour l'instant : nouvel essai dans 10 s.", "bad")
			task.delay(10, function()
				if phase == "Leaving" then
					Travel.toLobby(present)
				end
			end)
		end
	else
		-- Test Studio de la place « partie » seule : pas de téléportation, on rejoue sur place
		say(nil, "Studio : retour au port simulé. Nouvelle partie dans quelques secondes.", "info")
		resetWorld()
		for player, s in states do
			if s.status == "left" or not player.Parent then
				states[player] = nil
				continue
			end
			s.status = "lobby"
			s.bag = {}
			s.oxygen = s.oxygenMax
			syncPlayer(player)
			setWalkSpeed(player, Tuning.Water.NormalWalkSpeed)
			teleport(player, boatPosition())
		end
		expectedSize = nil
		task.spawn(awaitGroup)
	end
end

local function endRun()
	if phase == "Ending" then
		return
	end
	setPhase("Ending", Tuning.Lobby.EndScreenDelay)
	local myRun = runId
	task.delay(Tuning.Lobby.EndScreenDelay, function()
		if runId == myRun and phase == "Ending" then
			finishRun()
		end
	end)
end

---------------------------------------------------------------------------
-- Boucle de simulation
---------------------------------------------------------------------------

local function waterY(): number
	return if phase == "Rising" then waterLevel else WATER_BASE
end

-- Montée de l'eau : lente aux premiers étages, plus rapide en haut (Tuning.Water.FloorPace).
local function advanceWater(dt: number)
	local pace = Tuning.Water.FloorPace
	local f = math.clamp(layout.floorAt(waterLevel), 1, #pace)
	waterLevel += dt * B.FloorHeight / (Difficulty.secondsPerFloor() * pace[f])
end

local function step(dt: number)
	if phase ~= "Prep" and phase ~= "Rising" then
		return
	end

	if phase == "Rising" then
		advanceWater(dt)
	end
	local wy = waterY()
	water.Position = Vector3.new(water.Position.X, wy - water.Size.Y / 2, water.Position.Z)
	ReplicatedStorage:SetAttribute("WaterY", wy)
	placeRescueBoat(wy)
	local wf = layout.floorAt(wy)
	if wf > waterFloor then
		waterFloor = wf
		Sfx.all("MetalGroan")
		Sfx.event(nil, { type = "water", floor = wf })
	end

	for player, s in states do
		if s.status ~= "active" then
			continue
		end
		local char = player.Character
		local root = rootOf(player)
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local hum = humanoidOf(player)
		if not root or not head or not hum or hum.Health <= 0 then
			continue
		end

		-- Étage courant et record (mis à jour dès l'entrée sur le palier).
		-- Hors de l'emprise de l'hôtel (balcon exclu), on ignore : juste après la téléportation,
		-- le client peut encore renvoyer sa position du lobby pendant quelques images.
		local p = root.Position
		local inHotel = p.X > layout.minX - 12 and p.X < layout.maxX + 12 and p.Z > layout.minZ - 12 and p.Z < layout.maxZ + 12
		if not inHotel then
			continue
		end
		local floor = layout.floorAt(p.Y + 0.5)
		if player:GetAttribute("Floor") ~= floor then
			player:SetAttribute("Floor", floor)
		end
		if floor > s.maxFloor then
			s.maxFloor = floor
			local commit = Tuning.Extraction.CommitAfterFloor
			if commit and floor >= commit then
				player:SetAttribute("RoofOnly", true)
			end
			if floor > (player:GetAttribute("BestFloor") or 1) then
				player:SetAttribute("BestFloor", floor)
				Profile.markDirty(player)
			end
			local def = Floors[floor]
			Sfx.event(player, { type = "floor", floor = floor, name = def.name, objective = ReplicatedStorage:GetAttribute(`Objective_{floor}`) })
		end

		-- Eau : ralentissement, sprint et oxygène.
		local inWater = root.Position.Y < wy
		local base = if inWater then s.waterSpeed else Tuning.Water.NormalWalkSpeed
		local speed = Survival.tick(player, dt, root, hum, inWater, base) * LivingLoot.speedMult(player) -- objet lourd
		setWalkSpeed(player, if os.clock() < s.heldUntil then 0 else speed) -- secoué par le Groom
		local headUnder = head.Position.Y + head.Size.Y / 2 < wy
		if headUnder then
			s.oxygen = math.max(0, s.oxygen - dt)
		else
			s.oxygen = math.min(s.oxygenMax, s.oxygen + Tuning.Oxygen.RefillPerSecond * dt)
		end
		local rounded = math.floor(s.oxygen * 10 + 0.5) / 10
		if player:GetAttribute("Oxygen") ~= rounded then
			player:SetAttribute("Oxygen", rounded)
		end
		if s.oxygen <= 0 and floor <= Tuning.Oxygen.SafeUpToFloor then
			-- Étages 1 et 2 : pas de noyade. L'alerte reste, l'eau ralentit et inquiète.
			s.oxygen = 0
		elseif s.oxygen <= 0 and Survival.tryAutoAir(player) then
			s.oxygen = s.oxygenMax
		elseif s.oxygen <= 0 and secondChance(player, "drowned") then
			s.oxygen = s.oxygenMax
		elseif s.oxygen <= 0 then
			fail(player, "drowned")
			hum.Health = 0
		end
	end

	-- Groom : mises en scène (GroomDirector), puis réveil (chasse) dès qu'un joueur est à
	-- l'étage 2 ou plus, une fois le délai passé.
	local now = os.clock()
	GroomDirector.step(dt)
	if now >= monsterWakeAt then
		local higher = waterFloor >= Tuning.Monster.ChaseFromFloor
		for player, s in states do
			if s.status == "active" and ((player:GetAttribute("Floor") :: number?) or 1) >= Tuning.Monster.ChaseFromFloor then
				higher = true
			end
		end
		if higher then
			monsterWakeAt = math.huge
			Monster.wake(waterFloor)
		end
	end

	Monster.step(dt, waterFloor)

	-- Toit : appel radio -> attente -> embarquement -> départ.
	if roofState == "Calling" or roofState == "Open" then
		roofTimer -= dt
		if roofState == "Calling" and roofTimer <= 0 then
			setRoof("Open", Tuning.Extraction.RoofOpenTime)
			roofTimer = Tuning.Extraction.RoofOpenTime
			local pad = CollectionService:GetTagged("Helipad")[1] :: BasePart?
			if pad then
				Sfx.at("Helicopter", pad.Position + Vector3.new(0, 20, 0))
			end
			say(nil, "L'hélicoptère est là ! Monte dans la zone éclairée !", "warn")
		elseif roofState == "Open" then
			for player, s in states do
				if s.status == "active" and onHelipad(player) then
					Expedition.extract(player, "toit")
				end
			end
			if roofTimer <= 0 then
				setRoof("Closed")
				for player, s in states do
					if s.status == "active" then
						fail(player, "late")
						teleport(player, boatPosition())
					end
				end
			end
		end
	end

	if activeCount() == 0 then
		endRun()
	end
end

---------------------------------------------------------------------------
-- Joueurs
---------------------------------------------------------------------------

local function onCharacter(player: Player, char: Model)
	-- Place « dev » : seuls les joueurs du groupe en cours dépendent de l'expédition
	if not states[player] then
		return
	end
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum.Died:Connect(function()
		local s = states[player]
		if s and s.status == "active" then
			fail(player, if s.oxygen <= 0 then "drowned" else "dead")
		end
	end)
	local s = states[player]
	if not s or s.status ~= "active" then
		task.defer(function()
			-- Revérifié au moment d'agir : entre-temps, le départ a pu faire entrer le joueur
			local now = states[player]
			if char.Parent and now and now.status ~= "active" then
				char:PivotTo(CFrame.new(boatPosition() + Vector3.new(0, 3, 0)))
			end
		end)
	end
end

-- Inscrit un joueur dans le groupe de ce serveur (profil chargé par Profile.start).
local function addPlayer(player: Player)
	if states[player] then
		return
	end
	states[player] = {
		status = "lobby",
		bag = {},
		capacity = Tuning.Bag.BaseCapacity,
		oxygen = Tuning.Oxygen.Base,
		oxygenMax = Tuning.Oxygen.Base,
		maxFloor = 1,
		waterSpeed = Tuning.Water.SlowWalkSpeed,
		seenLoot = {},
		startedAt = 0,
		heldUntil = 0,
		xpDone = true,
	}
	syncPlayer(player)
	if not connected[player] then
		connected[player] = true
		player.CharacterAdded:Connect(function(char)
			onCharacter(player, char)
		end)
	end
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

local function onPlayerAdded(player: Player)
	-- Taille du groupe annoncée par la navette (le premier arrivé suffit)
	local data = Travel.groupData(player)
	if data and not expectedSize then
		expectedSize = data.size
	end
	addPlayer(player)
	-- Retardataire du groupe : il entre encore pendant la préparation
	if phase == "Prep" then
		task.spawn(function()
			local deadline = os.clock() + 10
			while not rootOf(player) and os.clock() < deadline do
				task.wait(0.2)
			end
			local s = states[player]
			if phase == "Prep" and s and s.status == "lobby" and rootOf(player) then
				activate(player, activeCount() + 1)
				say(player, "Ton équipe est déjà à l'intérieur : rattrape-la !", "info")
			end
		end)
	end
end

local function onPlayerRemoving(player: Player)
	connected[player] = nil
	local s = states[player]
	if s and s.status == "active" then
		local runIndex = ((player:GetAttribute("Runs") :: number?) or 0) + 1
		Telemetry.runEnded(player, runIndex, "left", 0, s.maxFloor, bagValue(s))
		grantXp(player, false) -- la progression n'est jamais perdue, même en quittant
		-- Déconnexion : son sac reste au sol pour les coéquipiers encore en jeu
		local root = rootOf(player)
		local others = false
		for p, st in states do
			if p ~= player and st.status == "active" then
				others = true
			end
		end
		if root and others and #s.bag > 0 then
			for i, it in s.bag do
				Loot.spawnAt(it, root.Position + Vector3.new((i - 1) * 1.3 - 2, -2, 0))
			end
			say(nil, `{player.DisplayName} est parti : son sac est resté dans l'hôtel, récupérez-le !`, "warn")
		end
		s.bag = {}
		s.status = "left" -- butin non sécurisé perdu pour lui, sans effet sur les autres
	elseif s then
		states[player] = nil
		return
	end
	pendingReplace[player] = nil
end

---------------------------------------------------------------------------
-- Initialisation
---------------------------------------------------------------------------

-- Le Groom attrape un joueur : première fois, blessure, et l'objet le plus précieux tombe au
-- sol là où il l'a attrapé (récupérable : le Groom le garde quelques secondes, puis s'en va ;
-- revenir pendant la garde, c'est se faire repérer). Blessé et rattrapé à partir de l'étage
-- Tuning.Monster.KillFromFloor, il est emporté et perd tout son butin.
local function onGrab(player: Player)
	local s = states[player]
	if not s or s.status ~= "active" then
		return
	end
	-- Le danger doit paraître grand et rester faible : la capture ne tue qu'un joueur déjà
	-- blessé, repris, et à partir de l'étage Tuning.Monster.KillFromFloor.
	local hum = humanoidOf(player)
	local floor = (player:GetAttribute("Floor") :: number?) or 1
	local wounded = ((player:GetAttribute("Wounds") :: number?) or 0) >= Tuning.Survival.WoundsToDie - 1
	if wounded and floor >= Tuning.Monster.KillFromFloor and not secondChance(player, "caught") then
		Survival.wound(player, 0)
		fail(player, "caught")
		if hum then
			hum.Health = 0
		end
		return
	end
	-- Il secoue le joueur, garde l'objet le plus précieux du sac, puis le relâche
	-- (adrenaline : temps de fuite). Aux étages bas, la blessure ne s'aggrave pas.
	local hold = Tuning.Monster.GrabHold
	local wounds = Survival.wound(player, hold, Tuning.Survival.WoundsToDie - 1)
	s.heldUntil = os.clock() + hold
	local taken: Loot.LootItem? = nil
	local bestIndex = 0
	for i, it in s.bag do
		if not taken or it.value > taken.value then
			taken = it
			bestIndex = i
		end
	end
	if taken then
		table.remove(s.bag, bestIndex)
		syncPlayer(player)
		local root = rootOf(player)
		if root then
			-- L'objet tombe aux pieds du joueur, côté Groom : il le garde (Monster.guardItem)
			local at = root.Position - Vector3.new(0, 2, 0)
			local m = Monster.feetPosition()
			if m then
				local toward = Vector3.new(m.X - at.X, 0, m.Z - at.Z)
				if toward.Magnitude > 0.5 then
					at += toward.Unit * math.min(1.5, toward.Magnitude / 2)
				end
			end
			Loot.spawnAt(taken, at)
			Monster.guardItem(at - Vector3.new(0, 1, 0))
		end
	end
	if hum then
		hum.Health = math.max(25, hum.Health - 30)
	end
	Sfx.event(player, {
		type = "grabbed",
		wounds = wounds,
		taken = if taken then taken.name else nil,
		lethalNext = floor >= Tuning.Monster.KillFromFloor - 1,
		hold = hold,
	})
	say(nil, `{player.DisplayName} s'est fait attraper par le Groom !`, "bad")
end

local function bindPrompt(tag: string, props: { [string]: any }, handler: (Player) -> ())
	local function attach(part: Instance)
		if not part:IsA("BasePart") or part:FindFirstChild("GamePrompt") then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GamePrompt"
		prompt.RequiresLineOfSight = false
		for k, v in props do
			(prompt :: any)[k] = v
		end
		prompt.Triggered:Connect(handler)
		prompt.Parent = part
	end
	for _, part in CollectionService:GetTagged(tag) do
		attach(part)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(attach)
end

-- Profils, lampes, ambiance et remotes sont lancés par le point d'entrée (communs aux lieux).
function Expedition.init()
	HotelBuilder.build()
	water = World.buildWater(WATER_BASE)
	-- Bateau de Récup : arrivée du groupe et attente des joueurs sortis de l'hôtel
	local bp = B.Origin + B.RescueBoat
	rescueBaseCF = CFrame.new(bp.X, 0, bp.Z) * CFrame.Angles(0, math.rad(90), 0)
	rescueBoat = Boats.build(workspace, "RescueBoat", rescueBaseCF + Vector3.new(0, WATER_BASE, 0), {
		hull = Color3.fromRGB(200, 90, 40),
		label = "RÉCUP & FILS",
	})
	placeRescueBoat(WATER_BASE)

	ReplicatedStorage:SetAttribute("FloorCount", layout.floorCount)
	ReplicatedStorage:SetAttribute("FloorHeight", B.FloorHeight)
	ReplicatedStorage:SetAttribute("FloorBaseY", layout.floorY(1))

	Loot.setup(onPickup)
	LivingLoot.init({
		bagOf = function(p: Player)
			local s = states[p]
			return if s and s.status == "active" then s.bag else nil
		end,
		rootOf = rootOf,
		drop = function(p: Player, index: number): boolean
			local s = states[p]
			local root = rootOf(p)
			if not s or s.status ~= "active" or not root or not s.bag[index] then
				return false
			end
			local item = table.remove(s.bag, index) :: Loot.LootItem
			Loot.spawnAt(item, root.Position + root.CFrame.LookVector * 2.5 - Vector3.new(0, 2, 0))
			syncPlayer(p)
			say(p, `{item.name} lâché : il t'attend ici.`, "info")
			return true
		end,
		say = say,
	})
	Rescue.init({
		active = function(p: Player): boolean
			local s = states[p]
			return s ~= nil and s.status == "active"
		end,
		say = say,
		deliver = function(p: Player, items)
			Collection.addMuddy(p, items) -- au port, comme une sortie : à nettoyer
		end,
	})
	Survival.init()
	Monster.init(layout :: any, onGrab)
	GroomDirector.init()
	GroomStats.init(GroomDirector.listen)
	-- Première apparition ratée (le joueur ne l'a pas remarqué) : le client rappelle la cloche
	-- par la radio (sprint 05) ; le metteur en scène, lui, réessaie comme avant.
	GroomDirector.listen(function(signal, player, value)
		if signal == "introMissed" and player.Parent then
			Sfx.event(player, { type = "groomMissed", tries = value })
		end
	end)
	Objectives.init(say)
	Shortcuts.init(say)
	Pings.init()
	replaceChoice.OnServerEvent:Connect(onReplaceChoice)

	bindPrompt("MidExit", {
		ActionText = "S'extraire",
		ObjectText = "Sortie de secours",
		HoldDuration = Tuning.Extraction.MidHoldTime,
		MaxActivationDistance = 6,
	}, Expedition.tryMidExit)
	bindPrompt("Radio", { ActionText = "Appeler les secours", ObjectText = "Radio", HoldDuration = 1, MaxActivationDistance = 8 }, Expedition.callRadio)

	if role ~= "dev" then
		-- Lieu « partie » : tous les joueurs du serveur forment le groupe
		Players.PlayerAdded:Connect(onPlayerAdded)
		for _, player in Players:GetPlayers() do
			onPlayerAdded(player)
		end
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	runId += 1
	resetWorld()
	if role == "dev" then
		setPhase("Lobby")
	else
		task.spawn(awaitGroup)
	end
	systemsReady = true
	RunService.Heartbeat:Connect(step)
end

-- Place « dev » : une navette du port lance la partie sur ce même serveur.
function Expedition.isBusy(): boolean
	return phase ~= "Lobby" or not systemsReady
end

function Expedition.launch(players: { Player }): (boolean, string?)
	if role ~= "dev" then
		return false, "lancement local réservé à la place de test"
	end
	if not systemsReady then
		return false, "L'hôtel est encore en construction, réessaie dans un instant."
	end
	if phase ~= "Lobby" then
		return false, "L'hôtel est occupé : une partie est déjà en cours."
	end
	for _, player in players do
		addPlayer(player)
	end
	if Expedition.start(players) then
		return true, nil
	end
	table.clear(states)
	return false, "Personne n'est prêt à partir."
end

function Expedition.setReturnHandler(handler: (Player) -> ())
	returnHandler = handler
end

-- Accès réservé aux tests automatisés dans Studio.
function Expedition.debugStart()
	if role == "dev" then
		Expedition.launch(Players:GetPlayers())
	else
		local list = {}
		for player in states do
			table.insert(list, player)
		end
		Expedition.start(list)
	end
end

function Expedition.debugState()
	local out = { phase = phase, roof = roofState, waterY = waterY(), players = {}, objectives = Objectives.debugState(), monster = Monster.debugState() }
	for player, s in states do
		out.players[player.Name] = { status = s.status, bag = #s.bag, value = bagValue(s), oxygen = s.oxygen, maxFloor = s.maxFloor }
	end
	return out
end

function Expedition.debugSolveAll()
	Objectives.debugSolveAll()
end

function Expedition.debugCameo(player: Player)
	return GroomDirector.debugIntro(player)
end

function Expedition.debugSight(player: Player)
	return GroomDirector.debugSight(player)
end

function Expedition.debugSound(player: Player)
	return GroomDirector.debugSound(player)
end

function Expedition.debugOverdue(player: Player)
	return GroomDirector.debugOverdue(player)
end

function Expedition.debugDirector(on: boolean)
	GroomDirector.setEnabled(on)
end

-- Débogage : ramasse l'objet de butin le plus proche (tests de capture)
function Expedition.debugPickNearest(player: Player)
	local root = rootOf(player)
	if not root then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, part in CollectionService:GetTagged("Loot") do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) and part:GetAttribute("Value") ~= nil then
			local d = (part.Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = part, d
			end
		end
	end
	if best then
		root.CFrame = CFrame.new(best.Position + Vector3.new(0, 3, 0))
		task.wait(0.2)
		onPickup(player, best)
		return best.Name
	end
	return nil
end

function Expedition.debugGroom(): { [string]: any }
	return { director = GroomDirector.debugState(), monster = Monster.debugState(), stats = GroomStats.debugAll() }
end

function Expedition.debugWakeMonster()
	Monster.wake(waterFloor)
end

function Expedition.debugMonsterTo(pos: Vector3)
	Monster.debugTeleport(pos)
end

function Expedition.debugSkipWater(seconds: number)
	for _ = 1, math.floor(seconds * 10) do
		advanceWater(0.1)
	end
end

return Expedition
