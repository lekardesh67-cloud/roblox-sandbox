--!strict
-- Le port de Récup & Fils (lieu lobby) : le village tropical, refuge face au palace englouti.
-- Le décor est construit dans Studio (outils tools/hub) et exporté dans assets/server/Port.rbxm
-- (ServerStorage.StudioAssets.Port) ; ce module le pose dans le monde et donne ses repères.
--   Nord   : ponton central et ses 3 navettes (repères ShuttleBerth, attributs Index et Dock),
--            arche RÉCUP & FILS, bac de nettoyage (tag CleaningStation) à l'Ouest de l'arche,
--            Comptoir de Récup (tag ShopCounter) à l'Est, phare au bout du quai
--   Centre : place à la rose des vents, tableau des contrats (ContractsBoard) et classement
--            (Leaderboard) ; rues des Coquillages (Ouest) et des Perles (Est) bordées des 20
--            propriétés (tag Stand, attribut Index : 1 = le plus près de la place)
--   Sud    : terrasse d'arrivée (LobbySpawn) ; retour d'expédition au pied du nettoyage (ReturnSpawn)
-- Le modèle s'appelle « Lobby » dans le monde : le menu et l'ambiance s'y repèrent.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Tuning = require(Config:WaitForChild("Tuning"))

local Port = {}

-- Doit valoir l'attribut Version du modèle Studio : un ancien port sauvegardé dans la place est refait.
local PORT_VERSION = 7
local FALLBACK_SPAWN = Vector3.new(64, 9, -247)

local built: Model? = nil

function Port.bounds(): (number, number, number, number, number)
	local r = B.Port.rect
	return r[1], r[2], r[3], r[4], B.Port.deckY
end

local function marker(name: string): BasePart?
	local port = built or workspace:FindFirstChild("Lobby")
	local m = port and port:FindFirstChild(name, true)
	return if m and m:IsA("BasePart") then m else nil
end

-- Point d'arrivée : la terrasse au Sud, face au village, aux navettes et au palace
function Port.spawnPosition(): Vector3
	local m = marker("LobbySpawn")
	return if m then m.Position - Vector3.new(0, 3, 0) else FALLBACK_SPAWN
end

function Port.spawnFacing(): Vector3
	local m = marker("LobbySpawn")
	return if m then m.CFrame.LookVector else Vector3.new(0, 0, 1)
end

-- Retour d'expédition : au pied du bac de nettoyage (à défaut, la terrasse d'arrivée)
function Port.returnCFrame(): CFrame
	local m = marker("ReturnSpawn")
	if m then
		return m.CFrame
	end
	local p = Port.spawnPosition() + Vector3.new(0, 3, 0)
	return CFrame.lookAt(p, p + Port.spawnFacing())
end

-- Vrai si la position est sur le port (village, plages, ponton et navettes)
function Port.contains(p: Vector3): boolean
	local x0, z0, x1, z1, top = Port.bounds()
	return p.X > x0 - 40 and p.X < x1 + 40 and p.Z > z0 - 40 and p.Z < z1 + 50 and p.Y > top - 8
end

-- Abscisses des navettes (ancien port, sans repères ShuttleBerth)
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
		(existing :: Model).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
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
	-- Tout le port reste chargé chez chaque joueur : les propriétés, le phare et la boutique se
	-- voient d'un bout à l'autre du village (sinon le streaming les ferait apparaître en retard)
	port.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	port:SetAttribute("Kind", "Port")
	port:SetAttribute("Version", PORT_VERSION)
	port.Parent = workspace
	built = port
	return port
end

return Port
