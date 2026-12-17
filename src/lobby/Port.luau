--!strict
-- Le port de Récup & Fils (lieu lobby) : le refuge, en face de l'hôtel, de l'autre côté de l'eau.
-- Le décor est construit dans Studio et exporté dans assets/server/Port.rbxm (ServerStorage.
-- StudioAssets.Port) ; ce module le pose dans le monde et donne ses repères aux autres modules.
--   Nord  : quai, navettes à l'ouest (Shuttles), ponton d'arrivée au centre (bateau de retour),
--           plongeoir, cloche et point photo à l'est
--   Centre: place dégagée entourée des 20 stands (tag Stand, attribut Index : 1 = le plus en vue
--           depuis l'arrivée), bac de nettoyage au pied du ponton (tag CleaningStation)
--   Sud   : Comptoir de Récup avec son phare (tag ShopCounter), tableau des contrats du jour
--           (tag ContractsBoard) et classement du port (tag Leaderboard)
-- Le modèle s'appelle « Lobby » dans le monde et porte LobbySpawn : le menu et l'ambiance s'y repèrent.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Tuning = require(Config:WaitForChild("Tuning"))

local Port = {}

-- Doit valoir l'attribut Version du modèle Studio : un ancien port sauvegardé dans la place est refait.
local PORT_VERSION = 5
local FALLBACK_SPAWN = Vector3.new(64, 6.5, -106)

local built: Model? = nil

function Port.bounds(): (number, number, number, number, number)
	local r = B.Port.rect
	return r[1], r[2], r[3], r[4], B.Port.deckY
end

-- Point d'arrivée : sur le ponton, là où accoste le bateau de retour
function Port.spawnPosition(): Vector3
	local port = built or workspace:FindFirstChild("Lobby")
	local marker = port and port:FindFirstChild("LobbySpawn", true)
	if marker and marker:IsA("BasePart") then
		return marker.Position - Vector3.new(0, 3, 0)
	end
	return FALLBACK_SPAWN
end

-- À l'arrivée, on regarde la place (vers le Sud), pas l'hôtel
function Port.spawnFacing(): Vector3
	return Vector3.new(0, 0, -1)
end

-- Vrai si la position est sur le port (quai, place ou pontons)
function Port.contains(p: Vector3): boolean
	local x0, z0, x1, z1, top = Port.bounds()
	return p.X > x0 - 2 and p.X < x1 + 2 and p.Z > z0 - 2 and p.Z < z1 + 26 and p.Y > top - 6
end

-- Abscisses des navettes le long du bord Nord
function Port.berths(): { number }
	local list = Tuning.Port.Berths
	if list then
		return table.clone(list)
	end
	local x0, _, x1 = Port.bounds()
	local out = {}
	local n = Tuning.Port.BoatCount
	for k = 1, n do
		table.insert(out, x0 + (x1 - x0) * k / (n + 1))
	end
	return out
end

function Port.build(): Model
	local existing = workspace:FindFirstChild("Lobby")
	if existing and existing:GetAttribute("Kind") == "Port" and existing:GetAttribute("Version") == PORT_VERSION then
		built = existing :: Model
		return existing :: Model
	end
	if existing then
		existing:Destroy() -- ancien port (ou ancien camp) sauvegardé dans la place de test
	end
	local assets = ServerStorage:WaitForChild("StudioAssets")
	local source = assets:WaitForChild("Port") :: Model
	local port = source:Clone()
	port.Name = "Lobby"
	-- Tout le port reste chargé chez chaque joueur : les stands, le phare et la boutique se
	-- voient d'un bout à l'autre de la place (sinon le streaming les ferait apparaître en retard)
	port.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	port:SetAttribute("Kind", "Port")
	port:SetAttribute("Version", PORT_VERSION)
	port.Parent = workspace
	built = port
	return port
end

return Port
