--!strict
-- Profil persistant d'un joueur : crédits, record d'étage, niveaux d'amélioration,
-- expérience de récupérateur, compteurs de parties (difficulté douce cachée) et options.
-- Sauvegardé dans un DataStore (clé = UserId). Si les DataStores ne sont pas accessibles
-- (Studio sans « Enable Studio Access to API Services »), le jeu continue en mémoire.
-- Les valeurs sont exposées en attributs joueur : Credits, BestFloor, Upg_<id>, Xp,
-- AccountLevel, Runs, DeathStreak, OptBrightness.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Progression = require(Config:WaitForChild("Progression"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local Profile = {}

type Data = {
	credits: number,
	bestFloor: number,
	upgrades: { [string]: number },
	xp: number,
	runs: number,
	deathStreak: number,
	brightness: number,
}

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
	player:SetAttribute("Xp", data.xp)
	player:SetAttribute("AccountLevel", (Progression.level(data.xp)))
	player:SetAttribute("Runs", data.runs)
	player:SetAttribute("DeathStreak", data.deathStreak)
	player:SetAttribute("OptBrightness", data.brightness)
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
		xp = player:GetAttribute("Xp") or 0,
		runs = player:GetAttribute("Runs") or 0,
		deathStreak = player:GetAttribute("DeathStreak") or 0,
		brightness = player:GetAttribute("OptBrightness") or 0,
	}
end

function Profile.load(player: Player)
	local data: Data = { credits = 0, bestFloor = 1, upgrades = {}, xp = 0, runs = 0, deathStreak = 0, brightness = 0 }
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
			data.xp = tonumber(result.xp) or 0
			data.runs = tonumber(result.runs) or 0
			data.deathStreak = tonumber(result.deathStreak) or 0
			data.brightness = math.clamp(tonumber(result.brightness) or 0, -2, 2)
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
	local need = Upgrades.unlockLevel(def, lvl + 1)
	if ((player:GetAttribute("AccountLevel") :: number?) or 1) < need then
		return false, `Niveau de récupérateur {need} requis.`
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

-- Fin de partie d'un joueur : XP gagnée (même en cas d'échec), nombre de parties et
-- série de morts (difficulté douce cachée). Renvoie le niveau avant et après.
function Profile.addRun(player: Player, xpGained: number, died: boolean): (number, number)
	local xp = (player:GetAttribute("Xp") :: number?) or 0
	local before = Progression.level(xp)
	xp += math.max(0, math.floor(xpGained))
	local after = Progression.level(xp)
	player:SetAttribute("Xp", xp)
	player:SetAttribute("AccountLevel", after)
	player:SetAttribute("Runs", ((player:GetAttribute("Runs") :: number?) or 0) + 1)
	player:SetAttribute("DeathStreak", if died then ((player:GetAttribute("DeathStreak") :: number?) or 0) + 1 else 0)
	Profile.markDirty(player)
	return before, after
end

function Profile.init()
	-- Options du joueur (réglage de luminosité), gardées avec son profil
	Net.get(Net.Names.SetOption).OnServerEvent:Connect(function(player, name, value)
		if name == "brightness" and typeof(value) == "number" and value == value then
			player:SetAttribute("OptBrightness", math.clamp(math.floor(value + 0.5), -2, 2))
			Profile.markDirty(player)
		end
	end)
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
		if player:GetAttribute("AccountLevel") == nil then
			player:SetAttribute("Xp", 0)
			player:SetAttribute("AccountLevel", 1)
			player:SetAttribute("Runs", 0)
			player:SetAttribute("DeathStreak", 0)
		end
		task.spawn(Profile.load, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Profile
