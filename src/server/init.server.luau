-- Point d'entrée serveur géré par Rojo (ServerScriptService.Server).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Expedition = require(script:WaitForChild("Expedition"))
local Noise = require(script:WaitForChild("Noise"))

-- Tous les remotes existent avant le long démarrage (préchargement des modèles 3D) :
-- les clients ne restent pas bloqués à les attendre.
local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"))
for _, name in Net.Names do
	Net.get(name)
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
		local player = args[1] and Players:FindFirstChild(args[1]) or Players:GetPlayers()[1]
		if command == "state" then
			return Expedition.debugState()
		elseif command == "start" then
			Expedition.start()
		elseif command == "midExit" then
			Expedition.tryMidExit(player)
		elseif command == "radio" then
			Expedition.callRadio(player)
		elseif command == "solveAll" then
			Expedition.debugSolveAll()
		elseif command == "skipWater" then
			Expedition.debugSkipWater(args[2] or 10)
		elseif command == "wakeMonster" then
			Expedition.debugWakeMonster()
		elseif command == "monsterTo" then
			Expedition.debugMonsterTo(args[2])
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
