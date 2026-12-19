--!strict
-- Génération et rendu du butin d'une expédition.
-- Tirage par étage selon Config.Floors (poids de rareté) et Config.Items (catalogue),
-- plus une garantie par joueur : GuaranteedCount objets valant au moins
-- GuaranteedValuePerPlayer avant la première sortie, répartis dans des chambres différentes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Floors = require(Config:WaitForChild("Floors"))
local Items = require(Config:WaitForChild("Items"))
local Tuning = require(Config:WaitForChild("Tuning"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))
local ItemStyle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemStyle"))

export type LootItem = { id: string, name: string, rarity: string, value: number, pickupId: number? }

local Loot = {}

local rng = Random.new()
local folder: Folder? = nil
local onPickup: ((Player, BasePart) -> ())? = nil

local function itemsFor(rarity: string, floor: number)
	local list = {}
	for _, def in Items.List do
		if def.rarity == rarity and (def.minFloor or 1) <= floor then
			table.insert(list, def)
		end
	end
	return list
end

local function rank(rarity: string): number
	return Items.rank(rarity)
end

local function pickRarity(weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = rng:NextNumber() * total
	for _, name in Items.Order do
		local w = weights[name] or 0
		if roll < w then
			return name
		end
		roll -= w
	end
	return "Common"
end

local function makeItem(rarity: string, floor: number): LootItem
	-- Aucun objet de cette rareté à cet étage (minFloor) : on descend d'un cran à la fois
	local candidates = itemsFor(rarity, floor)
	local r = rank(rarity)
	while #candidates == 0 and r > 1 do
		r -= 1
		candidates = itemsFor(Items.Order[r], floor)
	end
	local def = candidates[rng:NextInteger(1, #candidates)]
	return { id = def.id, name = def.name, rarity = def.rarity, value = rng:NextInteger(def.minValue, def.maxValue) }
end

local function defOf(id: string)
	for _, def in Items.List do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Crée l'objet physique ramassable.
local nextPickupId = 0
function Loot.spawnAt(item: LootItem, position: Vector3): BasePart
	assert(folder, "Loot.setup doit être appelé avant spawnAt")
	local style = Items.Rarities[item.rarity] or Items.Rarities.Common
	-- Zone de saisie invisible (porte les attributs et le prompt) + modèle visible en enfant.
	local part = Instance.new("Part")
	part.Name = item.name
	part.Size = Vector3.new(2.4, 2.6, 2.4)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.Position = position + Vector3.new(0, 0.3, 0)

	local ground = position - Vector3.new(0, 0.8, 0)
	local base = CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local visual = ItemModels.build(item.id, style.color)
	local scale = style.size / 1.4
	if math.abs(scale - 1) > 0.01 then
		visual:ScaleTo(scale)
	end
	visual:PivotTo(base)
	-- Couvert de vase : on voit la couleur de rareté (anneau, lueur), pas la variante
	ItemStyle.mud(visual, rng:NextInteger(1, 1e6))
	visual.Parent = part
	part:SetAttribute("BaseCFrame", base)

	-- Halo de rareté : anneau lumineux au sol + lumière, étincelles pour Rare et plus
	local ring = Instance.new("Part")
	ring.Name = "RarityRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.06, 2.6, 2.6)
	ring.CFrame = CFrame.new(ground + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = style.color
	ring.Material = Enum.Material.Neon
	ring.Transparency = if item.rarity == "Common" then 0.6 else 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = part
	if item.rarity ~= "Common" then
		local light = Instance.new("PointLight")
		light.Color = style.color
		light.Range = if rank(item.rarity) >= 5 then 14 elseif rank(item.rarity) == 4 then 11 else 9
		light.Brightness = if rank(item.rarity) >= 5 then 2.5 elseif rank(item.rarity) == 4 then 1.9 else 1.4
		light.Parent = ring
	end
	if rank(item.rarity) >= 3 then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Rate = if rank(item.rarity) >= 5 then 14 elseif rank(item.rarity) == 4 then 10 else 6
		sparkle.Lifetime = NumberRange.new(0.8, 1.4)
		sparkle.Speed = NumberRange.new(1, 2.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Color = if (style :: any).rainbow
			then ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 60)), ColorSequenceKeypoint.new(0.66, Color3.fromRGB(70, 220, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)) })
			else ColorSequence.new(style.color)
		sparkle.LightEmission = 1
		sparkle.Parent = part
	end
	part:SetAttribute("ItemId", item.id)
	part:SetAttribute("ItemName", item.name)
	part:SetAttribute("Rarity", item.rarity)
	part:SetAttribute("Value", item.value)
	if not item.pickupId then
		nextPickupId += 1
		item.pickupId = nextPickupId
	end
	part:SetAttribute("PickupId", item.pickupId)
	part:AddTag("Loot")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ramasser"
	prompt.ObjectText = `{item.name} · {style.label} · couvert de vase`
	prompt.HoldDuration = Tuning.Loot.PickupHoldTime
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 30)
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		if onPickup and part.Parent then
			onPickup(player, part)
		end
	end)

	part.Parent = folder
	return part
end

-- Meilleur de `rolls` tirages de rareté de l'étage, relevé de `bonus` crans (plafond maxRank).
function Loot.rollBest(floor: number, rolls: number, bonus: number?, maxRank: number?): LootItem
	local weights = (Floors[floor] or Floors[1]).rarityWeights
	local best = pickRarity(weights)
	for _ = 2, rolls do
		local other = pickRarity(weights)
		if rank(other) > rank(best) then
			best = other
		end
	end
	local r = math.min(rank(best) + (bonus or 0), maxRank or #Items.Order)
	return makeItem(Items.Order[math.max(r, rank(best))] or best, floor)
end

function Loot.readItem(part: BasePart): LootItem
	return {
		pickupId = part:GetAttribute("PickupId") :: number?,
		id = part:GetAttribute("ItemId") :: string,
		name = part:GetAttribute("ItemName") :: string,
		rarity = part:GetAttribute("Rarity") :: string,
		value = part:GetAttribute("Value") :: number,
	}
end

function Loot.setup(pickupHandler: (Player, BasePart) -> ())
	onPickup = pickupHandler
	local f = workspace:FindFirstChild("RunLoot")
	if not f then
		f = Instance.new("Folder")
		f.Name = "RunLoot"
		f.Parent = workspace
	end
	folder = f :: Folder
	-- Modèles de référence pour l'interface (cases du sac, nettoyage, catalogue)
	ItemModels.publishTemplates()
end

function Loot.clear()
	if folder then
		folder:ClearAllChildren()
	end
end

-- Remplit l'hôtel pour une expédition de `playerCount` joueurs. Les pièces scellées
-- (sealed : Room -> true, voir Vaults) sont exclues du tirage normal et reçoivent à la place
-- `sealedItems` objets au meilleur de `sealedRolls` tirages.
function Loot.populate(playerCount: number, sealed: { [string]: boolean }?, sealedItems: number?, sealedRolls: number?, sealedBonus: number?, sealedMaxRank: number?)
	local sealedRooms = sealed or {}
	Loot.clear()

	-- Points libres regroupés par étage puis par chambre.
	local spotsByFloor: { [number]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		local f = spot:GetAttribute("Floor") :: number
		spotsByFloor[f] = spotsByFloor[f] or {}
		table.insert(spotsByFloor[f], spot :: BasePart)
	end
	-- Tirage pondéré (Efraimidis-Spirakis) : plus un point est loin du chemin principal
	-- (attribut Depth du plan), plus il a de chances d'être servi en premier.
	for _, list in spotsByFloor do
		local keyOf: { [BasePart]: number } = {}
		for _, spot in list do
			local depth = (spot:GetAttribute("Depth") :: number?) or 0
			local weight = (1 + 0.6 * math.min(depth, 6)) * (if spot:GetAttribute("DeadEnd") then 2 else 1)
			keyOf[spot] = rng:NextNumber() ^ (1 / weight)
		end
		table.sort(list, function(a, b)
			return keyOf[a] > keyOf[b]
		end)
	end
	local usedRooms: { [string]: boolean } = {}
	local usedSpots: { [BasePart]: boolean } = {}

	local function takeSpot(floor: number, freshRoom: boolean): BasePart?
		for _, spot in spotsByFloor[floor] or {} do
			local room = spot:GetAttribute("Room") :: string
			if not usedSpots[spot] and not spot:GetAttribute("Reserved") and not sealedRooms[room] and (not freshRoom or not usedRooms[room]) then
				usedSpots[spot] = true
				usedRooms[room] = true
				return spot
			end
		end
		return nil
	end

	-- 1) Garantie par joueur.
	local guaranteedFloors = Tuning.Loot.GuaranteedFloors
	for p = 1, playerCount do
		local set: { LootItem } = {}
		local count = Tuning.Loot.GuaranteedCount
		for k = 1, count do
			local rarity = if k <= math.ceil(count / 2) then "Uncommon" else "Common"
			table.insert(set, makeItem(rarity, 1))
		end
		local sum = 0
		for _, it in set do
			sum += it.value
		end
		-- Complète l'écart en relevant les valeurs dans la limite de chaque objet.
		local deficit = Tuning.Loot.GuaranteedValuePerPlayer - sum
		for _, it in set do
			if deficit <= 0 then
				break
			end
			local def = defOf(it.id)
			local room = if def then def.maxValue - it.value else 0
			local add = math.min(room, deficit)
			it.value += add
			deficit -= add
		end

		for k, it in set do
			local spot: BasePart? = nil
			if p == 1 and k == 1 then
				local first = CollectionService:GetTagged("FirstItem")[1]
				if first then
					spot = first :: BasePart
				end
			end
			if not spot then
				local floor = guaranteedFloors[((k + p) % #guaranteedFloors) + 1]
				spot = takeSpot(floor, true) or takeSpot(floor, false)
			end
			if spot then
				local spawned = Loot.spawnAt(it, spot.Position)
				if p == 1 and k == 1 then spawned:AddTag("IntroTreasure") end
			end
		end
	end

	-- 2) Butin aléatoire par étage, croissant avec la taille du groupe.
	for floor, def in Floors do
		local n = def.lootCount + def.lootPerExtraPlayer * math.max(0, playerCount - 1)
		for _ = 1, n do
			local spot = takeSpot(floor, false)
			if not spot then
				break
			end
			local rarity = pickRarity(def.rarityWeights)
			if spot:GetAttribute("DeadEnd") then
				-- cul-de-sac : deux tirages, on garde le meilleur (le détour paie)
				local other = pickRarity(def.rarityWeights)
				if rank(other) > rank(rarity) then
					rarity = other
				end
			end
			Loot.spawnAt(makeItem(rarity, floor), spot.Position)
		end
	end

	-- 3) Pièces scellées : le détour au pied-de-biche paie
	for floor, list in spotsByFloor do
		local perRoom: { [string]: number } = {}
		for _, spot in list do
			local room = spot:GetAttribute("Room") :: string
			if sealedRooms[room] and not usedSpots[spot] and not spot:GetAttribute("Reserved") and (perRoom[room] or 0) < (sealedItems or 2) then
				usedSpots[spot] = true
				perRoom[room] = (perRoom[room] or 0) + 1
				Loot.spawnAt(Loot.rollBest(floor, sealedRolls or 3, sealedBonus, sealedMaxRank), spot.Position)
			end
		end
	end
end

return Loot
