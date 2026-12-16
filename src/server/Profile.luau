--!strict
-- Profil persistant d'un joueur : crédits, record d'étage, niveaux d'amélioration.
-- Sauvegardé dans un DataStore (clé = UserId). Si les DataStores ne sont pas accessibles
-- (Studio sans « Enable Studio Access to API Services »), le jeu continue en mémoire.
-- Les valeurs sont exposées en attributs joueur : Credits, BestFloor, Upg_<id>.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Upgrades = require(Config:WaitForChild("Upgrades"))

local Profile = {}

type Data = { credits: number, bestFloor: number, upgrades: { [string]: number } }

local STORE_NAME = "EWTL_Profiles_v1"
local store: DataStore? = nil
local available = true
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}

local function getStore(): DataStore?
	if not available then
		return nil
	end
	if not store then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
		if not ok then
			available = false
			warn("[Profile] DataStore indisponible, progression en mémoire uniquement :", result)
			return nil
		end
		store = result
	end
	return store
end

local function keyOf(player: Player): string
	return `p_{player.UserId}`
end

local function apply(player: Player, data: Data)
	player:SetAttribute("Credits", data.credits)
	player:SetAttribute("BestFloor", data.bestFloor)
	for _, def in Upgrades.List do
		player:SetAttribute(`Upg_{def.id}`, data.upgrades[def.id] or 0)
	end
end

local function snapshot(player: Player): Data
	local ups = {}
	for _, def in Upgrades.List do
		ups[def.id] = player:GetAttribute(`Upg_{def.id}`) or 0
	end
	return {
		credits = player:GetAttribute("Credits") or 0,
		bestFloor = player:GetAttribute("BestFloor") or 1,
		upgrades = ups,
	}
end

function Profile.load(player: Player)
	local data: Data = { credits = 0, bestFloor = 1, upgrades = {} }
	local ds = getStore()
	if ds then
		local ok, result = pcall(function()
			return ds:GetAsync(keyOf(player))
		end)
		if ok and type(result) == "table" then
			data.credits = tonumber(result.credits) or 0
			data.bestFloor = tonumber(result.bestFloor) or 1
			if type(result.upgrades) == "table" then
				for id, lvl in result.upgrades do
					data.upgrades[id] = tonumber(lvl) or 0
				end
			end
		elseif not ok then
			available = false
			warn("[Profile] Lecture impossible, progression en mémoire uniquement :", result)
		end
	end
	if player.Parent then
		apply(player, data)
		loaded[player] = true
	end
end

function Profile.markDirty(player: Player)
	dirty[player] = true
end

function Profile.save(player: Player)
	if not loaded[player] or not dirty[player] then
		return
	end
	local ds = getStore()
	if not ds then
		return
	end
	dirty[player] = nil
	local data = snapshot(player)
	local ok, err = pcall(function()
		ds:UpdateAsync(keyOf(player), function()
			return data
		end)
	end)
	if not ok then
		dirty[player] = true
		warn("[Profile] Sauvegarde échouée :", err)
	end
end

-- Sauvegarde immédiate et attendue, avant une téléportation : le lieu d'arrivée relit
-- le profil dans le même DataStore (même expérience) et doit trouver le butin crédité.
function Profile.flush(player: Player)
	if loaded[player] then
		dirty[player] = true
		Profile.save(player)
	end
end

function Profile.isLoaded(player: Player): boolean
	return loaded[player] == true
end

function Profile.level(player: Player, id: string): number
	return player:GetAttribute(`Upg_{id}`) or 0
end

-- Achat validé côté serveur. Renvoie (succès, message).
function Profile.buy(player: Player, id: any): (boolean, string)
	if typeof(id) ~= "string" then
		return false, "Demande invalide."
	end
	local def = Upgrades.get(id)
	if not def then
		return false, "Amélioration inconnue."
	end
	if def.comingSoon then
		return false, `{def.name} arrive bientôt.`
	end
	local lvl = Profile.level(player, id)
	local cost = def.costs[lvl + 1]
	if not cost then
		return false, `{def.name} est déjà au maximum.`
	end
	local credits = player:GetAttribute("Credits") or 0
	if credits < cost then
		return false, `Il te manque {cost - credits} cr.`
	end
	player:SetAttribute("Credits", credits - cost)
	player:SetAttribute(`Upg_{id}`, lvl + 1)
	Profile.markDirty(player)
	task.spawn(Profile.save, player)
	return true, `{def.name} niveau {lvl + 1} !`
end

function Profile.init()
	Players.PlayerRemoving:Connect(function(player)
		Profile.save(player)
		loaded[player] = nil
		dirty[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			Profile.save(player)
		end
	end)
	-- Sauvegarde périodique de sécurité
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				Profile.save(player)
			end
		end
	end)
end

-- Démarrage commun aux deux lieux : valeurs par défaut, chargement de chaque joueur, sauvegardes.
function Profile.start()
	Profile.init()
	local function onPlayer(player: Player)
		if player:GetAttribute("Credits") == nil then
			player:SetAttribute("Credits", 0)
		end
		if player:GetAttribute("BestFloor") == nil then
			player:SetAttribute("BestFloor", 1)
		end
		task.spawn(Profile.load, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Profile
