--!strict
-- Sons d'événements déclenchés par le serveur, joués par chaque client (moteur Audio client).
-- Les clés sont celles de Config.Sounds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Tuning = require(Shared:WaitForChild("Config"):WaitForChild("Tuning"))
local Noise = require(script.Parent:WaitForChild("Noise"))

local Sfx = {}

local remote = Net.get(Net.Names.Sfx)
local events = Net.get(Net.Names.Event)

-- Son 3D entendu par tous les joueurs proches de la position.
function Sfx.at(key: string, position: Vector3, volume: number?, source: Player?)
	remote:FireAllClients(key, position, volume)
	local range = Tuning.Noise.Sfx[key]
	if range and range > 0 then
		Noise.emit(position, range, source, key)
	end
end

-- Son 2D pour tous.
function Sfx.all(key: string, volume: number?)
	remote:FireAllClients(key, nil, volume)
end

-- Son 2D pour un joueur.
function Sfx.to(player: Player, key: string, volume: number?)
	remote:FireClient(player, key, nil, volume)
end

-- Événement de jeu pour l'interface (ramassage, étage atteint, eau qui monte…).
function Sfx.event(player: Player?, data: { [string]: any })
	if player then
		events:FireClient(player, data)
	else
		events:FireAllClients(data)
	end
end

return Sfx
