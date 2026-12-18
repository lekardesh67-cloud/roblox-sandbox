--!strict
-- Le port Récup & Fils : lieu partagé d'environ 20 joueurs.
-- Construit le port, attribue les présentoirs, gère la boutique et les navettes.
--   Lieu « lobby » (lobby.project.json) : Lobby.init({ standalone = true }) monte aussi le
--   décor (ciel, eau, ville, façade de l'hôtel), les profils et les lampes.
--   Place de test « dev » : l'hôtel jouable est déjà là ; les navettes lancent la partie
--   sur place via hooks.launch, et Lobby.welcomeBack ramène les joueurs sur le quai.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Net = require(Shared:WaitForChild("Net"))

local Displays = require(script.Parent:WaitForChild("Displays"))
local Port = require(script.Parent:WaitForChild("Port"))
local PortLife = require(script.Parent:WaitForChild("PortLife"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Shuttles = require(script.Parent:WaitForChild("Shuttles"))

export type Options = {
	standalone: boolean?,
	launch: (({ Player }) -> (boolean, string?))?,
	busy: (() -> boolean)?,
}

local Lobby = {}

local notify = Net.get(Net.Names.Notify)

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

local function spawnCFrame(): CFrame
	-- Sur la terrasse d'arrivée, le regard vers la place, les navettes et le palace
	local p = Port.spawnPosition() + Vector3.new(math.random(-30, 30) / 10, 3, math.random(-20, 20) / 10)
	return CFrame.lookAt(p, p + Port.spawnFacing())
end

-- Retour d'expédition : au pied du bac de nettoyage, tourné vers lui
local function returnCFrame(): CFrame
	local cf = Port.returnCFrame()
	return cf + cf.RightVector * (math.random(-20, 20) / 10)
end

-- Joueurs arrivés au port en revenant d'une partie (lieu lobby), pas encore replacés
local returning: { [Player]: boolean } = {}

-- Retour au port. where = "return" après une expédition (près du nettoyage) ;
-- sinon la terrasse d'arrivée (première venue, chute à l'eau).
function Lobby.welcomeBack(player: Player, where: string?)
	player:SetAttribute("Status", "lobby")
	local char = player.Character
	if char then
		char:PivotTo(if where == "return" then returnCFrame() else spawnCFrame())
	end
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

function Lobby.init(opts: Options)
	local waterY = B.Origin.Y + Tuning.Water.StartOffset
	if opts.standalone then
		local World = require(script.Parent:WaitForChild("World"))
		local Gear = require(script.Parent:WaitForChild("Gear"))
		local Travel = require(script.Parent:WaitForChild("Travel"))
		World.setup()
		World.buildWater(waterY)
		require(script.Parent:WaitForChild("HotelFacade")).build()
		Profile.start()
		require(script.Parent:WaitForChild("Telemetry")).init("lobby")
		require(script.Parent:WaitForChild("Collection")).init({ actions = true })
		Gear.init()
		Travel.init(function(player, reason)
			warn("[Lobby] Téléportation échouée pour", player.Name, reason)
			Shuttles.release(player)
			say(player, "Le départ vers l'hôtel a échoué. Remonte dans une navette pour réessayer.", "bad")
		end)
	end

	local port = Port.build()
	Displays.init(port)
	Shuttles.init(port, { launch = opts.launch, busy = opts.busy })
	PortLife.init(port)
	-- Outils de test de Cyrille (zone et menu F6) : Studio uniquement, rien hors Studio
	local devTools = script.Parent:FindFirstChild("DevTools")
	if devTools and game:GetService("RunService"):IsStudio() then
		(require(devTools) :: any).init()
	end

	-- Boutique : achats validés côté serveur, jamais pendant une partie
	local openShop = Net.get(Net.Names.OpenShop)
	Net.get(Net.Names.BuyUpgrade).OnServerEvent:Connect(function(player, id)
		if player:GetAttribute("Status") == "active" then
			say(player, "La boutique est au port : reviens entier d'abord !", "bad")
			return
		end
		local ok, message = Profile.buy(player, id)
		say(player, message, if ok then "good" else "bad")
		if ok then
			local Telemetry = require(script.Parent:WaitForChild("Telemetry")) :: any
			Telemetry.milestone(player, "purchase")
			Telemetry.event(player, "Achat", Profile.level(player, id), id)
		end
	end)
	bindPrompt("ShopCounter", { ActionText = "Ouvrir la boutique", ObjectText = "Comptoir de Récup", HoldDuration = 0, MaxActivationDistance = 10 }, function(player)
		openShop:FireClient(player)
	end)

	-- Bac de nettoyage : rouvre l'écran de nettoyage des trouvailles
	local collEvent = Net.get(Net.Names.CollEvent)
	bindPrompt("CleaningStation", { ActionText = "Nettoyer mes trouvailles", ObjectText = "Bac de nettoyage", HoldDuration = 0, MaxActivationDistance = 10 }, function(player)
		if ((player:GetAttribute("PendingCount") :: number?) or 0) > 0 then
			collEvent:FireClient(player, { type = "open", screen = "clean" })
		else
			say(player, "Rien à nettoyer : rapporte des trouvailles de l'hôtel !", "info")
		end
	end)
	-- Modèles des objets pour l'interface (nettoyage, catalogue), en arrière-plan
	task.spawn(require(script.Parent:WaitForChild("ItemModels")).publishTemplates)

	-- Toujours au port hors partie : le personnage peut apparaître avant que le quai
	-- existe (point par défaut, au-dessus de l'hôtel) ; on le ramène sur la place.
	local function atPort(player: Player)
		if player:GetAttribute("Party") or player:GetAttribute("Status") == "active" then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and returning[player] then
			-- Retour de l'hôtel (lieu lobby) : directement au bac de nettoyage
			returning[player] = nil
			Lobby.welcomeBack(player, "return")
		elseif root and not Port.contains(root.Position) then
			Lobby.welcomeBack(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		returning[player] = nil
	end)
	local function onPlayer(player: Player)
		if opts.standalone then
			local Travel = require(script.Parent:WaitForChild("Travel")) :: any
			returning[player] = Travel.fromGame(player) or nil
		end
		if player:GetAttribute("Status") == nil then
			player:SetAttribute("Status", "lobby")
		end
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 5)
			task.defer(atPort, player)
		end)
		atPort(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	-- Filet de sécurité : qui tombe à l'eau (ou sous le quai) est repêché sur la place
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("Party") or player:GetAttribute("Status") == "active" then
				continue
			end
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			-- Sous la surface de la mer (on ne nage pas au port) : repêché. Le seuil couvre aussi
			-- la plaque de base de la place de test, juste sous l'eau.
			if root and root.Position.Y < waterY + 0.5 then
				if PortLife.onFellInWater(player, root) then
					continue -- plongeon depuis le plongeoir : éclaboussure et retour sur le ponton
				end
				Lobby.welcomeBack(player, "return") -- repêché sur le quai, près du ponton
				say(player, "Repêché par Récup & Fils ! Les navettes, c'est par la passerelle.", "info")
			end
		end
	end)
end

return Lobby
