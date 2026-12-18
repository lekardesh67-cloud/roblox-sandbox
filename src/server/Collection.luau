--!strict
-- Collection d'un joueur, commune au port et à la partie (données dans Profile.coll) :
--   objets à nettoyer (variante tirée à la sortie de l'hôtel, révélée au nettoyage),
--   catalogue (chaque objet et variante trouvés, pour toujours), réserve, stand qui
--   rapporte (caisse calculée côté serveur à partir de l'heure), bonus de série.
-- Attributs joueur publiés pour l'interface :
--   CollJson (catalogue, réserve, stand, objets à nettoyer sans leur variante cachée),
--   StandSlots, StandRate (cr/min), Till (caisse), SeriesDone (ids séparés par des virgules),
--   SpecialTitle, PendingCount, StandScore, StandTier, StandNext (prestige du stand).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local Collection = require(Config:WaitForChild("Collection"))
local Net = require(Shared:WaitForChild("Net"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

type Entry = Profile.Entry

local Coll = {}

local rng = Random.new()
local changedCallbacks: { (Player) -> () } = {}
local event = Net.get(Net.Names.CollEvent)
local notify = Net.get(Net.Names.Notify)

local LETTER = { normal = "n", gold = "g", rainbow = "r" }

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

---------------------------------------------------------------------------
-- Calculs
---------------------------------------------------------------------------

function Coll.value(e: Entry): number
	return math.floor(e.b * Collection.variant(e.v).value + 0.5)
end

function Coll.seriesDone(player: Player): { [string]: boolean }
	local c = Profile.coll(player)
	local done = {}
	if not c then
		return done
	end
	for _, s in Items.Series do
		local all = true
		for _, def in Items.inSeries(s.id) do
			if not c.catalog[def.id] or c.catalog[def.id] == "" then
				all = false
				break
			end
		end
		done[s.id] = all
	end
	return done
end

local function bonusSum(player: Player, field: string): number
	local total = 0
	for id, ok in Coll.seriesDone(player) do
		local b = (Collection.SeriesBonus :: any)[id]
		if ok and b and b[field] then
			total += b[field]
		end
	end
	return total
end

function Coll.bagBonus(player: Player): number
	return bonusSum(player, "bagSlots")
end

-- Capacité du stand : celle du niveau de propriété acheté (sprint 03A.1)
function Coll.level(player: Player): number
	return math.clamp(math.floor((player:GetAttribute("PropertyLevel") :: number?) or 1), 1, #Collection.Property)
end

function Coll.slots(player: Player): number
	return math.min(Collection.property(Coll.level(player)).slots, Collection.StandMax)
end

function Coll.itemRate(e: Entry): number
	local def = Items.get(e.id)
	if not def then
		return 0
	end
	return ((Collection.Income :: any)[def.rarity] or 0) * Collection.variant(e.v).income * Collection.IncomeScale
end

function Coll.rate(player: Player): number
	local c = Profile.coll(player)
	if not c then
		return 0
	end
	local slots = Coll.slots(player)
	local total = 0
	for _, e in c.stand do
		if (e.s or 0) >= 1 and (e.s or 0) <= slots then
			total += Coll.itemRate(e)
		end
	end
	local mult = 1
	for id, ok in Coll.seriesDone(player) do
		local b = (Collection.SeriesBonus :: any)[id]
		if ok and b and b.incomeMult then
			mult *= b.incomeMult
		end
	end
	return total * mult
end

-- Prestige du collectionneur (+ bonus des outils de test Studio, jamais sauvegardé)
function Coll.prestige(player: Player): number
	local c = Profile.coll(player)
	if not c then
		return 0
	end
	local count = 0
	for _, ok in Coll.seriesDone(player) do
		if ok then
			count += 1
		end
	end
	return Collection.prestige(c.catalog, count, c.likes or 0) + ((c :: any).devPrestige or 0)
end

-- Durée de revenu hors connexion (bonus de la série « suite »)
local function offlineHours(player: Player): number
	local hours = Collection.OfflineCapHours
	for id, ok in Coll.seriesDone(player) do
		local b = (Collection.SeriesBonus :: any)[id]
		if ok and b and b.offlineHours then
			hours = math.max(hours, b.offlineHours)
		end
	end
	return hours
end

function Coll.specialTitle(player: Player): string?
	for id, ok in Coll.seriesDone(player) do
		local b = (Collection.SeriesBonus :: any)[id]
		if ok and b and b.title then
			return b.title
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Publication vers l'interface et les autres modules
---------------------------------------------------------------------------

local function publish(player: Player)
	local c = Profile.coll(player)
	if not c or not player.Parent then
		return
	end
	local pending = {}
	for _, e in c.pending do
		table.insert(pending, { u = e.u, id = e.id, b = e.b, c = e.c, v = if e.c then e.v else nil })
	end
	player:SetAttribute("CollJson", HttpService:JSONEncode({ catalog = c.catalog, reserve = c.reserve, stand = c.stand, pending = pending }))
	player:SetAttribute("PendingCount", #c.pending)
	player:SetAttribute("StandSlots", Coll.slots(player))
	player:SetAttribute("StandRate", Coll.rate(player))
	player:SetAttribute("Till", math.floor(c.till))
	local done = {}
	for id, ok in Coll.seriesDone(player) do
		if ok then
			table.insert(done, id)
		end
	end
	table.sort(done)
	player:SetAttribute("SeriesDone", table.concat(done, ","))
	player:SetAttribute("SpecialTitle", Coll.specialTitle(player))
	-- Prestige et niveau de propriété (sprint 03A.1). Le décor suit le niveau ACHETÉ : le
	-- prestige ne fait que débloquer le niveau suivant, que le joueur construit lui-même.
	local score = Coll.prestige(player)
	local level = Coll.level(player)
	local nextDef = Collection.Property[level + 1]
	local beforeScore = player:GetAttribute("StandScore") :: number?
	player:SetAttribute("StandScore", score)
	player:SetAttribute("StandNext", if nextDef then nextDef.prestige else nil)
	player:SetAttribute("StandTier", level)
	if nextDef and beforeScore and beforeScore < nextDef.prestige and score >= nextDef.prestige then
		say(player, `🔓 Prestige {score} : « {nextDef.name} » est débloqué. Construis-le au panneau devant ta propriété !`, "good")
		Telemetry.event(player, "Propriete_Debloquee", level + 1, nextDef.name)
	end
	player:SetAttribute("LastRunXp", c.lastXp)
	for _, cb in changedCallbacks do
		task.spawn(cb, player)
	end
end

local function changed(player: Player, saveNow: boolean?)
	Profile.markDirty(player)
	publish(player)
	if saveNow then
		task.spawn(Profile.save, player)
	end
end

-- 👍 reçu par le stand d'un joueur : compte pour le prestige, gardé entre les sessions
function Coll.addLike(owner: Player)
	local c = Profile.coll(owner)
	if c then
		c.likes = (c.likes or 0) + 1
		changed(owner, false)
	end
end

function Coll.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

-- Amélioration de la propriété, déclenchée par le joueur au panneau devant sa propriété.
-- target = niveau demandé : il doit être exactement le suivant, ce qui rend un double envoi
-- (double clic, réseau) inoffensif. Toutes les conditions sont vérifiées ici.
-- Renvoie (succès, message, nouveau niveau).
function Coll.upgradeProperty(player: Player, target: any): (boolean, string, number?)
	if not Profile.isLoaded(player) then
		return false, "Ton profil se charge encore, réessaie dans un instant."
	end
	if player:GetAttribute("Status") == "active" then
		return false, "Les travaux se font au port."
	end
	local level = Coll.level(player)
	local nextDef = Collection.Property[level + 1]
	if not nextDef then
		return false, "Ta propriété est déjà au niveau maximum."
	end
	-- Niveau visé explicite : un double clic ou une fenêtre restée ouverte ne paie jamais deux fois
	if typeof(target) ~= "number" or target <= level then
		return false, "Cette amélioration est déjà faite."
	elseif target ~= level + 1 then
		return false, `Construis d'abord « {nextDef.name} ».`
	end
	local score = Coll.prestige(player)
	if score < nextDef.prestige then
		return false, `Il te manque {nextDef.prestige - score} de prestige (découvre et complète des séries).`
	end
	local credits = (player:GetAttribute("Credits") :: number?) or 0
	if credits < nextDef.cost then
		return false, `Il te manque {nextDef.cost - credits} crédits.`
	end
	player:SetAttribute("Credits", credits - nextDef.cost)
	player:SetAttribute("PropertyLevel", level + 1)
	Telemetry.event(player, "Propriete_Amelioree", level + 1, nextDef.name)
	changed(player, true)
	return true, `🏗️ {nextDef.name} construit ! {nextDef.slots} emplacements.`, level + 1
end

---------------------------------------------------------------------------
-- Sortie de l'hôtel : le sac part au port, couvert de vase
---------------------------------------------------------------------------

local function rollVariant(): string
	local r = rng:NextNumber()
	local acc = 0
	for i = #Collection.Variants, 2, -1 do
		local v = Collection.Variants[i]
		acc += v.chance
		if r < acc then
			return v.id
		end
	end
	return "normal"
end

-- items : { { id, value } } (valeur de base). La variante est tirée ici, côté serveur, et
-- sauvegardée aussitôt : rien ne se perd si le joueur se déconnecte avant le nettoyage.
function Coll.addMuddy(player: Player, items: { any }, xpGained: number?)
	local c = Profile.coll(player)
	if not c then
		return
	end
	for _, it in items do
		if Items.get(it.id) then
			table.insert(c.pending, { id = it.id, b = math.floor(it.value), v = rollVariant(), u = HttpService:GenerateGUID(false), c = false })
		end
	end
	if xpGained then
		c.lastXp = math.floor(xpGained)
	end
	changed(player, true)
end

-- Test Studio : objets à nettoyer de variante choisie, catalogue rempli
function Coll.debugAdd(player: Player, list: { any }, catalog: { [string]: string }?, till: number?, owned: any?)
	local c = Profile.coll(player)
	if not c then
		return
	end
	-- owned = { reserve = {...}, stand = {...} } : remplace la réserve et le stand (test)
	if type(owned) == "table" then
		c.reserve = owned.reserve or c.reserve
		c.stand = owned.stand or c.stand
	end
	for _, it in list do
		local def = Items.get(it.id)
		if def then
			table.insert(c.pending, { id = it.id, b = it.b or def.minValue, v = it.v or "normal", u = HttpService:GenerateGUID(false), c = false })
		end
	end
	for id, found in catalog or {} do
		c.catalog[id] = found
	end
	if till then
		c.till = till
	end
	changed(player, false)
end

-- Outils de test Studio (DevTools.luau, profil de test seulement) ----------------------
function Coll.debugPrestige(player: Player, delta: number)
	local c = Profile.coll(player) :: any
	if c then
		c.devPrestige = math.max(0, (c.devPrestige or 0) + delta)
		changed(player, false)
	end
end

function Coll.debugSetLevel(player: Player, level: number)
	player:SetAttribute("PropertyLevel", math.clamp(math.floor(level), 1, #Collection.Property))
	changed(player, false)
end

-- Remplit chaque emplacement libre du stand avec un objet nettoyé (raretés et variantes variées)
function Coll.debugFill(player: Player): number
	local c = Profile.coll(player)
	if not c then
		return 0
	end
	local used = {}
	for _, e in c.stand do
		used[e.s or 0] = true
	end
	local pool = Items.List
	local n = 0
	for slot = 1, Coll.slots(player) do
		if not used[slot] then
			local def = pool[rng:NextInteger(1, #pool)]
			local r = rng:NextNumber()
			local v = if r < 0.08 then "rainbow" elseif r < 0.25 then "gold" else "normal"
			table.insert(c.stand, { id = def.id, v = v, b = def.minValue, s = slot })
			n += 1
		end
	end
	changed(player, false)
	return n
end

function Coll.debugRefresh(player: Player)
	publish(player)
end

function Coll.setLastXp(player: Player, xp: number)
	local c = Profile.coll(player)
	if c then
		c.lastXp = math.floor(xp)
		Profile.markDirty(player)
		player:SetAttribute("LastRunXp", c.lastXp)
	end
end

---------------------------------------------------------------------------
-- Actions du joueur (port uniquement)
---------------------------------------------------------------------------

local function findPending(c: Profile.Coll, u: any): (Entry?, number)
	for i, e in c.pending do
		if e.u == u then
			return e, i
		end
	end
	return nil, 0
end

-- Objet possédé de même id et même variante ; locked = l'un d'eux porte un cadenas
local function owns(c: Profile.Coll, id: string, v: string): (boolean, boolean)
	local found, locked = false, false
	for _, list in { c.stand, c.reserve } do
		for _, e in list do
			if e.id == id and e.v == v then
				found = true
				locked = locked or e.l == true
			end
		end
	end
	return found, locked
end

local function freeSlot(player: Player, c: Profile.Coll): number?
	local used = {}
	for _, e in c.stand do
		used[e.s or 0] = true
	end
	for s = 1, Coll.slots(player) do
		if not used[s] then
			return s
		end
	end
	return nil
end

local function credit(player: Player, amount: number)
	player:SetAttribute("Credits", ((player:GetAttribute("Credits") :: number?) or 0) + amount)
end

local function plain(e: Entry): Entry
	return { id = e.id, v = e.v, b = e.b, l = e.l }
end

-- Nettoyage d'un objet : révèle la variante, l'inscrit au catalogue, vend les doublons.
local function clean(player: Player, c: Profile.Coll, u: any)
	local e = findPending(c, u)
	if not e or e.c then
		return
	end
	local before = Coll.seriesDone(player) -- avant d'ajouter la trouvaille au catalogue
	e.c = true
	local found = c.catalog[e.id] or ""
	local letter = LETTER[e.v] or "n"
	local firstEver = found == ""
	local newVariant = not firstEver and not string.find(found, letter, 1, true)
	if not string.find(found, letter, 1, true) then
		c.catalog[e.id] = found .. letter
	end
	local result = { type = "cleaned", u = e.u, id = e.id, v = e.v, value = Coll.value(e), isNew = firstEver, newVariant = newVariant, duplicate = false }
	local dup, dupLocked = owns(c, e.id, e.v)
	if dup and not dupLocked then
		-- Doublon de la même variante : vendu automatiquement (sauf si l'objet gardé porte
		-- un cadenas : le joueur choisit alors lui-même)
		local _, i = findPending(c, u)
		table.remove(c.pending, i)
		credit(player, result.value)
		result.duplicate = true
	elseif dup then
		result.protectedDup = true
	end
	changed(player, true)
	Telemetry.milestone(player, "clean")
	if result.duplicate then
		Telemetry.event(player, "Vente_Auto_Doublon", result.value, e.id)
	end
	local after = Coll.seriesDone(player)
	for _, s in Items.Series do
		if after[s.id] and not before[s.id] then
			result.seriesDone = s.id
		end
	end
	event:FireClient(player, result)
end

local function decide(player: Player, c: Profile.Coll, u: any, choice: any)
	local e, i = findPending(c, u)
	if not e or not e.c then
		return
	end
	if choice == "sell" then
		table.remove(c.pending, i)
		credit(player, Coll.value(e))
	elseif choice == "stand" then
		local slot = freeSlot(player, c)
		if not slot then
			say(player, "Ton stand est plein : agrandis ta propriété au panneau devant elle, ou garde l'objet en réserve.", "bad")
			return
		end
		table.remove(c.pending, i)
		local s = plain(e)
		s.s = slot
		table.insert(c.stand, s)
	elseif choice == "reserve" then
		if #c.reserve >= Collection.ReserveSize then
			say(player, `Réserve pleine ({Collection.ReserveSize} places) : vends ou expose un objet.`, "bad")
			return
		end
		table.remove(c.pending, i)
		table.insert(c.reserve, plain(e))
	else
		return
	end
	changed(player, true)
	if choice == "sell" or choice == "stand" then
		Telemetry.milestone(player, "decide")
	end
	Telemetry.event(player, "Decision_Nettoyage", Coll.value(e), choice, e.v, e.id)
	event:FireClient(player, { type = "decided", u = u, choice = choice })
end

-- Gestion du stand et de la réserve : exposer, ranger, vendre, cadenas
local function manage(player: Player, c: Profile.Coll, op: string, where: any, index: any)
	if typeof(index) ~= "number" or index ~= index // 1 then
		return
	end
	local list, k = nil, nil
	if where == "reserve" then
		list, k = c.reserve, if c.reserve[index] then index else nil
	elseif where == "stand" then
		list = c.stand
		for j, e in c.stand do
			if e.s == index then
				k = j
			end
		end
	end
	if not list or not k then
		return
	end
	local e = list[k]
	if op == "lock" then
		e.l = if e.l then nil else true
	elseif op == "sell" then
		if e.l then
			say(player, "Objet protégé par un cadenas : retire le cadenas pour le vendre.", "bad")
			return
		end
		table.remove(list, k)
		credit(player, Coll.value(e))
		say(player, `Vendu : +{Coll.value(e)} cr`, "good")
		Telemetry.milestone(player, "decide")
		Telemetry.event(player, "Vente_Stand_Reserve", Coll.value(e), where, e.v, e.id)
	elseif op == "stand" and where == "reserve" then
		local slot = freeSlot(player, c)
		if not slot then
			say(player, "Ton stand est plein.", "bad")
			return
		end
		table.remove(list, k)
		local s = plain(e)
		s.s = slot
		table.insert(c.stand, s)
	elseif op == "reserve" and where == "stand" then
		if #c.reserve >= Collection.ReserveSize then
			say(player, "Réserve pleine.", "bad")
			return
		end
		table.remove(list, k)
		table.insert(c.reserve, plain(e))
	else
		return
	end
	changed(player, true)
end

-- « Exposer le meilleur » : les objets qui rapportent le plus vont au stand, les autres
-- en réserve. Rien n'est vendu.
local function exposeBest(player: Player, c: Profile.Coll)
	local all: { Entry } = {}
	for _, e in c.stand do
		table.insert(all, plain(e))
	end
	for _, e in c.reserve do
		table.insert(all, plain(e))
	end
	table.sort(all, function(a, b)
		local ra, rb = Coll.itemRate(a), Coll.itemRate(b)
		if ra ~= rb then
			return ra > rb
		end
		return Coll.value(a) > Coll.value(b)
	end)
	local slots = Coll.slots(player)
	local before = 0
	for _, e in c.stand do
		if (e.s or 0) >= 1 and (e.s or 0) <= slots then
			before += Coll.itemRate(e)
		end
	end
	local stand, reserve = {}, {}
	for i, e in all do
		if i <= slots then
			e.s = i
			table.insert(stand, e)
		else
			table.insert(reserve, e)
		end
	end
	c.stand, c.reserve = stand, reserve
	changed(player, true)
	local gain = math.floor((Coll.rate(player) - before) * 10 + 0.5) / 10
	if gain > 0 then
		say(player, `Stand optimisé : +{gain} cr/min`, "good")
	else
		say(player, "Ton stand expose déjà tes meilleurs objets.", nil)
	end
end

-- La caisse du stand : on la vide en la touchant
function Coll.collect(player: Player): number
	local c = Profile.coll(player)
	if not c then
		return 0
	end
	local amount = math.floor(c.till)
	if amount <= 0 then
		say(player, "La caisse est vide pour l'instant : expose des objets sur ton stand.", "info")
		return 0
	end
	c.till -= amount
	credit(player, amount)
	changed(player, true)
	return amount
end

---------------------------------------------------------------------------
-- Cosmétique exclusif (série « Les Tendances ») : casquette à hélice
---------------------------------------------------------------------------

local function propellerCap(char: Model)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head or char:FindFirstChild("PropellerCap") then
		return
	end
	local cap = Instance.new("Model")
	cap.Name = "PropellerCap"
	local function part(name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		if shape then
			p.Shape = shape
		end
		p.CFrame = head.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = p
		weld.Parent = p
		p.Parent = cap
		return p
	end
	local top = head.Size.Y / 2
	part("Dome", Vector3.new(1.25, 0.5, 1.25), CFrame.new(0, top + 0.12, 0), Color3.fromRGB(230, 60, 60), Enum.PartType.Ball)
	part("Visor", Vector3.new(0.9, 0.08, 0.5), CFrame.new(0, top - 0.02, -0.68), Color3.fromRGB(40, 120, 220))
	part("Stem", Vector3.new(0.08, 0.4, 0.08), CFrame.new(0, top + 0.55, 0), Color3.fromRGB(240, 200, 60))
	for k = 0, 2 do
		local a = math.rad(k * 120)
		part("Blade", Vector3.new(0.9, 0.04, 0.22), CFrame.new(0, top + 0.76, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0.42, 0, 0), ({ Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 200, 120), Color3.fromRGB(60, 150, 255) })[k + 1])
	end
	cap.Parent = char
end

local function dressUp(player: Player)
	local char = player.Character
	if char and Coll.seriesDone(player).trends then
		propellerCap(char)
	end
end

---------------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------------

function Coll.init(opts: { actions: boolean }?)
	-- Casquette à hélice dès que la série « Les Tendances » est complétée
	Coll.onChanged(dressUp)
	-- Revenu hors connexion, à l'arrivée
	Profile.onLoaded(function(player, gap)
		local c = Profile.coll(player)
		if not c then
			return
		end
		local minutes = math.min(gap, offlineHours(player) * 3600) / 60
		local earned = Coll.rate(player) * Collection.OfflineShare * minutes
		if earned >= 1 then
			c.till += earned
			Profile.markDirty(player)
			task.delay(6, function()
				if player.Parent then
					say(player, `Ton stand a rapporté {math.floor(earned)} cr pendant ton absence : passe à la caisse !`, "good")
				end
			end)
		end
		publish(player)
		dressUp(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			dressUp(player)
		end)
	end)

	-- Revenu en connexion, au port comme en partie
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(2)
			local now = os.clock()
			local dt = now - last
			last = now
			for _, player in Players:GetPlayers() do
				local c = Profile.coll(player)
				if c then
					local r = Coll.rate(player)
					if r > 0 then
						c.till += r * dt / 60
						player:SetAttribute("Till", math.floor(c.till))
						Profile.markDirty(player)
					end
				end
			end
		end
	end)

	-- Le niveau de propriété change la capacité du stand et le décor
	Players.PlayerAdded:Connect(function(player)
		player:GetAttributeChangedSignal("PropertyLevel"):Connect(function()
			publish(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player:GetAttributeChangedSignal("PropertyLevel"):Connect(function()
			publish(player)
		end)
	end

	if opts and opts.actions then
		Net.get(Net.Names.CollAction).OnServerEvent:Connect(function(player, data)
			if typeof(data) ~= "table" then
				return
			end
			local c = Profile.coll(player)
			if not c or player:GetAttribute("Status") == "active" then
				return
			end
			if data.op == "clean" then
				clean(player, c, data.u)
			elseif data.op == "decide" then
				decide(player, c, data.u, data.choice)
			elseif data.op == "sell" or data.op == "stand" or data.op == "reserve" or data.op == "lock" then
				manage(player, c, data.op, data.where, data.index)
			elseif data.op == "best" then
				exposeBest(player, c)
			elseif data.op == "upgrade" then
				local ok, message, level = Coll.upgradeProperty(player, data.level)
				say(player, message, if ok then "good" else "bad")
				event:FireClient(player, { type = "upgraded", ok = ok, level = level, message = message })
			end
		end)
	end
end

return Coll
