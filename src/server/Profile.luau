--!strict
-- Profil persistant d'un joueur : crédits, record d'étage, niveaux d'amélioration,
-- expérience de récupérateur, compteurs de parties (difficulté douce cachée), options,
-- et collection (catalogue, réserve, stand, objets à nettoyer, caisse du stand).
-- Sauvegardé dans un DataStore (clé = UserId). Si les DataStores ne sont pas accessibles
-- (Studio sans « Enable Studio Access to API Services »), le jeu continue en mémoire.
-- Les valeurs simples sont exposées en attributs joueur : Credits, BestFloor, Upg_<id>, Xp,
-- AccountLevel, Runs, DeathStreak, OptBrightness. La collection vit dans Profile.coll(player),
-- gérée par le module Collection.
-- Verrou de session : un seul serveur écrit le profil d'un joueur à la fois (port ou partie).
-- Un serveur qui a perdu le verrou n'écrit plus : une sauvegarde récente n'est jamais écrasée
-- par un serveur en retard (déconnexion pendant une partie, puis retour rapide au port).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Progression = require(Config:WaitForChild("Progression"))
local Items = require(Config:WaitForChild("Items"))
local Collection = require(Config:WaitForChild("Collection"))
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
	property: number, -- niveau de propriété (1 à 5, sprint 03A.1)
}

-- Objet de la collection : id, variante (normal, gold, rainbow), valeur de base,
-- s = emplacement du stand, u = identifiant d'un objet à nettoyer, c = déjà nettoyé.
-- l = cadenas : protégé de la vente (manuelle ou automatique des doublons).
export type Entry = { id: string, v: string, b: number, s: number?, u: string?, c: boolean?, l: boolean? }
export type Coll = {
	catalog: { [string]: string }, -- id -> variantes trouvées, en lettres (n, g, r)
	reserve: { Entry },
	stand: { Entry },
	pending: { Entry },
	till: number, -- crédits accumulés dans la caisse du stand
	lastSeen: number, -- os.time() de la dernière sauvegarde (revenu hors connexion)
	lastXp: number, -- XP de la dernière partie, rappelée à la fin du nettoyage
	likes: number, -- 👍 reçus par le stand, toutes sessions confondues (prestige du stand)
}

local STORE_NAME = "EWTL_Profiles_v1"
local LOCK_STALE = 75 -- secondes : un verrou non rafraîchi depuis plus longtemps est libre
local LOCK_WAIT = 20 -- secondes d'attente au plus pour un verrou tenu par un autre serveur

local store: DataStore? = nil
local available = true
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local lostLock: { [Player]: boolean } = {}
local colls: { [Player]: Coll } = {}
local offlineGap: { [Player]: number } = {}
-- Étapes déjà franchies par le joueur (télémétrie « première fois », aides vues) :
-- sauvegardées pour ne jamais compter deux fois la même étape.
local firsts: { [Player]: { [string]: boolean } } = {}
-- Profils de test (outils Studio, DevTools.luau) : plus aucune écriture des données, seul le
-- verrou de session est entretenu. La vraie sauvegarde reste telle quelle.
local sandbox: { [Player]: boolean } = {}
local loadedCallbacks: { (Player, number) -> () } = {}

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

local function jobId(): string
	return if game.JobId ~= "" then game.JobId else "studio"
end

local function emptyColl(): Coll
	return { catalog = {}, reserve = {}, stand = {}, pending = {}, till = 0, lastSeen = os.time(), lastXp = 0, likes = 0 }
end

-- Relecture prudente d'un objet sauvegardé : tout champ douteux est corrigé ou rejeté.
local function readEntry(raw: any): Entry?
	if type(raw) ~= "table" or type(raw.id) ~= "string" or not Items.get(raw.id) then
		return nil
	end
	local v = if raw.v == "gold" or raw.v == "rainbow" then raw.v else "normal"
	local e: Entry = { id = raw.id, v = v, b = math.max(0, math.floor(tonumber(raw.b) or 0)) }
	if tonumber(raw.s) then
		e.s = math.floor(tonumber(raw.s) :: number)
	end
	if type(raw.u) == "string" then
		e.u = raw.u
	end
	if raw.c == true then
		e.c = true
	end
	if raw.l == true then
		e.l = true
	end
	return e
end

local function readList(raw: any, limit: number): { Entry }
	local out = {}
	if type(raw) == "table" then
		for _, r in raw do
			local e = readEntry(r)
			if e and #out < limit then
				table.insert(out, e)
			end
		end
	end
	return out
end

-- Séries complètes d'un catalogue (ids) et leur nombre
local function seriesDone(catalog: { [string]: string }): ({ [string]: boolean }, number)
	local done, count = {}, 0
	for _, s in Items.Series do
		local all = true
		for _, def in Items.inSeries(s.id) do
			local found = catalog[def.id]
			if not found or found == "" then
				all = false
				break
			end
		end
		if all then
			done[s.id] = true
			count += 1
		end
	end
	return done, count
end

local function readColl(raw: any): Coll
	local c = emptyColl()
	if type(raw) ~= "table" then
		return c
	end
	if type(raw.catalog) == "table" then
		for id, found in raw.catalog do
			if type(id) == "string" and Items.get(id) and type(found) == "string" then
				c.catalog[id] = string.gsub(found, "[^ngr]", "")
			end
		end
	end
	c.reserve = readList(raw.reserve, Collection.ReserveSize)
	c.stand = readList(raw.stand, 64)
	c.pending = readList(raw.pending, 64)
	c.till = math.max(0, tonumber(raw.till) or 0)
	c.lastSeen = tonumber(raw.lastSeen) or os.time()
	c.lastXp = math.max(0, math.floor(tonumber(raw.lastXp) or 0))
	c.likes = math.max(0, math.floor(tonumber(raw.likes) or 0))
	return c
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
	player:SetAttribute("PropertyLevel", data.property)
end

local function snapshot(player: Player): { [string]: any }
	local ups = {}
	for _, def in Upgrades.List do
		ups[def.id] = player:GetAttribute(`Upg_{def.id}`) or 0
	end
	local c = colls[player] or emptyColl()
	return {
		credits = player:GetAttribute("Credits") or 0,
		bestFloor = player:GetAttribute("BestFloor") or 1,
		upgrades = ups,
		xp = player:GetAttribute("Xp") or 0,
		runs = player:GetAttribute("Runs") or 0,
		deathStreak = player:GetAttribute("DeathStreak") or 0,
		brightness = player:GetAttribute("OptBrightness") or 0,
		property = player:GetAttribute("PropertyLevel") or 1,
		firsts = firsts[player] or {},
		coll = {
			catalog = c.catalog,
			reserve = c.reserve,
			stand = c.stand,
			pending = c.pending,
			till = c.till,
			lastSeen = os.time(),
			lastXp = c.lastXp,
			likes = c.likes,
		},
	}
end

-- Lecture avec prise du verrou. Renvoie (données ou nil, réussite de la lecture).
local function readLocked(ds: DataStore, player: Player): (any, boolean, any)
	local deadline = os.clock() + LOCK_WAIT
	while true do
		local busy = false
		local result: any = nil
		local ok, err = pcall(function()
			ds:UpdateAsync(keyOf(player), function(old: any)
				local data = if type(old) == "table" then old else {}
				local lock = data.lock
				local force = os.clock() > deadline
				if type(lock) == "table" and lock.job ~= jobId() and os.time() - (tonumber(lock.t) or 0) < LOCK_STALE and not force then
					busy = true
					return nil -- n'écrit rien : on réessaie plus tard
				end
				data.lock = { job = jobId(), t = os.time() }
				result = data
				return data
			end)
		end)
		if not ok then
			return nil, false, err
		end
		if not busy then
			return result, true, nil
		end
		task.wait(2)
		if not player.Parent then
			return nil, false, "joueur parti"
		end
	end
end

function Profile.load(player: Player)
	local data: Data = { credits = 0, bestFloor = 1, upgrades = {}, xp = 0, runs = 0, deathStreak = 0, brightness = 0, property = 1 }
	local c = emptyColl()
	local gap = 0
	local loadedFirsts: { [string]: boolean } = {}
	local ds = getStore()
	if ds then
		local result, ok, err = readLocked(ds, player)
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
			if type(result.firsts) == "table" then
				for key, on in result.firsts do
					if type(key) == "string" and on == true and #key <= 40 then
						loadedFirsts[key] = true
					end
				end
			end
			if result.coll then
				c = readColl(result.coll)
				gap = math.max(0, os.time() - c.lastSeen)
			end
			-- Niveau de propriété (sprint 03A.1). Profil d'avant : converti une seule fois depuis
			-- l'ancien agrandissement « stand » et le décor gagné au prestige (rien ne se perd).
			local savedProperty = tonumber(result.property)
			if savedProperty then
				data.property = math.clamp(math.floor(savedProperty), 1, #Collection.Property)
			else
				local done, count = seriesDone(c.catalog)
				local legacy = tonumber(type(result.upgrades) == "table" and result.upgrades.stand) or 0
				data.property = Collection.migratedLevel(legacy, done.suite == true, Collection.prestige(c.catalog, count, c.likes))
				if legacy > 0 or data.property > 1 then
					print(`[Profile] {player.Name} : ancien stand (agrandissement {legacy}) → propriété niveau {data.property}`)
				end
			end
		elseif not ok then
			available = false
			warn("[Profile] Lecture impossible, progression en mémoire uniquement :", err)
		end
	end
	if player.Parent then
		colls[player] = c
		offlineGap[player] = gap
		-- Étapes franchies avant la fin du chargement (rare) : conservées
		for key in firsts[player] or {} do
			loadedFirsts[key] = true
		end
		firsts[player] = loadedFirsts
		apply(player, data)
		loaded[player] = true
		for _, cb in loadedCallbacks do
			task.spawn(cb, player, gap)
		end
	end
end

-- Appelé quand le profil d'un joueur est prêt (gap = secondes passées hors connexion).
function Profile.onLoaded(callback: (Player, number) -> ())
	table.insert(loadedCallbacks, callback)
	for player in loaded do
		task.spawn(callback, player, offlineGap[player] or 0)
	end
end

function Profile.coll(player: Player): Coll?
	return colls[player]
end

function Profile.markDirty(player: Player)
	dirty[player] = true
end

-- Écriture, seulement si ce serveur tient toujours le verrou. release = rend le verrou
-- (départ du joueur ou téléportation : le serveur d'arrivée le prend sans attendre).
local function write(player: Player, release: boolean)
	if not loaded[player] or lostLock[player] then
		return
	end
	if not dirty[player] and not release then
		return
	end
	local ds = getStore()
	if not ds then
		return
	end
	dirty[player] = nil
	if sandbox[player] then
		-- Profil de test : on n'entretient que le verrou, les données sauvegardées restent intactes
		pcall(function()
			ds:UpdateAsync(keyOf(player), function(old: any)
				if type(old) ~= "table" then
					return nil
				end
				local lock = old.lock
				if type(lock) == "table" and lock.job ~= jobId() and os.time() - (tonumber(lock.t) or 0) < LOCK_STALE then
					return nil
				end
				old.lock = if release then { job = jobId(), t = 0 } else { job = jobId(), t = os.time() }
				return old
			end)
		end)
		return
	end
	local data = snapshot(player)
	local stolen = false
	local ok, err = pcall(function()
		ds:UpdateAsync(keyOf(player), function(old: any)
			local lock = if type(old) == "table" then old.lock else nil
			if type(lock) == "table" and lock.job ~= jobId() and os.time() - (tonumber(lock.t) or 0) < LOCK_STALE then
				stolen = true
				return nil
			end
			data.lock = if release then { job = jobId(), t = 0 } else { job = jobId(), t = os.time() }
			return data
		end)
	end)
	if not ok then
		dirty[player] = true
		warn("[Profile] Sauvegarde échouée :", err)
	elseif stolen then
		lostLock[player] = true
		warn(`[Profile] {player.Name} : profil repris par un autre serveur, plus d'écriture ici.`)
	end
end

function Profile.save(player: Player)
	write(player, false)
end

-- Sauvegarde immédiate et attendue, avant une téléportation : le lieu d'arrivée relit
-- le profil dans le même DataStore (même expérience) et doit trouver tout à jour.
function Profile.flush(player: Player)
	if loaded[player] then
		dirty[player] = true
		write(player, true)
	end
end

-- Outils de test Studio : à partir de maintenant, ce profil n'écrit plus rien (dernière vraie
-- sauvegarde faite juste avant). Les tests modifient une copie en mémoire, jetée au départ.
function Profile.enterSandbox(player: Player)
	if sandbox[player] or not loaded[player] then
		return
	end
	dirty[player] = true
	write(player, false)
	sandbox[player] = true
	player:SetAttribute("TestProfile", true)
end

function Profile.isSandbox(player: Player): boolean
	return sandbox[player] == true
end

-- Profil de test remis à zéro (nouveau joueur), en mémoire seulement
function Profile.resetSandbox(player: Player)
	if not sandbox[player] then
		return
	end
	colls[player] = emptyColl()
	firsts[player] = {}
	apply(player, { credits = 0, bestFloor = 1, upgrades = {}, xp = 0, runs = 0, deathStreak = 0, brightness = (player:GetAttribute("OptBrightness") :: number?) or 0, property = 1 })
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

-- Première fois que le joueur franchit cette étape ? Marque l'étape et renvoie true une
-- seule fois dans toute la vie du profil.
function Profile.first(player: Player, key: string): boolean
	local set = firsts[player]
	if not set then
		set = {}
		firsts[player] = set
	end
	if set[key] then
		return false
	end
	set[key] = true
	Profile.markDirty(player)
	return true
end

-- L'étape a-t-elle déjà été franchie ? (sans la marquer)
function Profile.hasFirst(player: Player, key: string): boolean
	local set = firsts[player]
	return set ~= nil and set[key] == true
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
		-- Différé : les autres modules (fin de partie, XP) finissent leurs mises à jour d'abord
		task.defer(function()
			write(player, true)
			loaded[player] = nil
			dirty[player] = nil
			lostLock[player] = nil
			colls[player] = nil
			offlineGap[player] = nil
			firsts[player] = nil
			sandbox[player] = nil
		end)
	end)
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				write(player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
	-- Sauvegarde périodique de sécurité ; rafraîchit aussi le verrou de session
	task.spawn(function()
		while true do
			task.wait(45)
			for _, player in Players:GetPlayers() do
				dirty[player] = true
				task.spawn(Profile.save, player)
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
