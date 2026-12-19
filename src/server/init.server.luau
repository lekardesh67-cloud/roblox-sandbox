-- Point d'entrée serveur géré par Rojo (ServerScriptService.Server).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Expedition = require(script:WaitForChild("Expedition"))
local Gear = require(script:WaitForChild("Gear"))
local Noise = require(script:WaitForChild("Noise"))
local Profile = require(script:WaitForChild("Profile"))
local Travel = require(script:WaitForChild("Travel"))
local World = require(script:WaitForChild("World"))
local Places = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Places"))

-- Tous les remotes existent avant le long démarrage (préchargement des modèles 3D) :
-- les clients ne restent pas bloqués à les attendre.
local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"))
for _, name in Net.Names do
	Net.get(name)
end

-- Lieu « partie » (game.project.json) ou place de test Studio (default.project.json, rôle « dev »)
-- qui réunit le port et l'hôtel. Le port seul a son propre point d'entrée (src/lobby).
local role = Places.role()
Profile.start()
require(script:WaitForChild("Telemetry")).init(role)
-- Collection : revenu du stand partout ; nettoyage, vente et stand seulement au port
require(script:WaitForChild("Collection")).init({ actions = role ~= "game" })
Gear.init()
require(script:WaitForChild("Tools")).init()
World.setup()
Travel.init(function(player, reason)
	warn("[Travel] Téléportation échouée pour", player.Name, reason)
end)
if role == "dev" then
	-- Le port d'abord : les joueurs y apparaissent pendant que l'hôtel se construit
	local Lobby = require(script:WaitForChild("Lobby"))
	Lobby.init({
		launch = Expedition.launch,
		busy = Expedition.isBusy,
	})
	Expedition.setReturnHandler(function(player)
		Lobby.welcomeBack(player, "return") -- au pied du bac de nettoyage
	end)
end
Expedition.init()

-- Crochet de test, uniquement dans Studio : permet de piloter une partie depuis
-- la barre de commande ou le MCP sans passer par les ProximityPrompts.
if RunService:IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "DebugHook"
	hook.OnInvoke = function(command: string, ...)
		local Players = game:GetService("Players")
		local args = { ... }
		-- Accepte un nom ou directement le joueur
		local player = if typeof(args[1]) == "Instance" and args[1]:IsA("Player") then args[1]
			elseif type(args[1]) == "string" then Players:FindFirstChild(args[1]) :: Player?
			else nil
		player = player or Players:GetPlayers()[1]
		if command == "state" then
			return Expedition.debugState()
		elseif command == "start" then
			Expedition.debugStart()
		elseif command == "midExit" then
			Expedition.tryMidExit(player)
		elseif command == "radio" then
			Expedition.callRadio(player)
		elseif command == "solveAll" then
			Expedition.debugSolveAll()
		elseif command == "skipWater" then
			Expedition.debugSkipWater(args[2] or 10)
		elseif command == "cameo" or command == "intro" then
			return Expedition.debugCameo(player)
		elseif command == "sight" then
			return Expedition.debugSight(player)
		elseif command == "groom" then
			return Expedition.debugGroom()
		elseif command == "sound" then
			return Expedition.debugSound(player)
		elseif command == "overdue" then
			return Expedition.debugOverdue(player)
		elseif command == "director" then
			Expedition.debugDirector(args[2] ~= false)
		elseif command == "pick" then
			return Expedition.debugPickNearest(player)
		elseif command == "wakeMonster" then
			Expedition.debugWakeMonster()
		elseif command == "monsterTo" then
			Expedition.debugMonsterTo(args[2])
		elseif command == "coll" then
			require(script:WaitForChild("Collection")).debugAdd(player, args[2] or {}, args[3], args[4], args[5])
		elseif command == "living" then
			require(script:WaitForChild("LivingLoot")).debugSpawn(player, args[2] or "fish")
		elseif command == "showcase" then
			-- Propriétés libres habillées : palier, nombre d'objets, index (sinon toutes)
			require(script:WaitForChild("Displays")).debugShowcase(args[2] or 5, args[3] or 20, args[4])
		elseif command == "noise" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				Noise.emit(root.Position - Vector3.new(0, 3, 0), args[2] or 20, player, "debug")
			end
		end
		return Expedition.debugState()
	end
	hook.Parent = ServerStorage
end
