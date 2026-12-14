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

export type LootItem = { id: string, name: string, rarity: string, value: number }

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

local function pickRarity(weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = rng:NextNumber() * total
	for _, name in { "Common", "Uncommon", "Rare", "Legendary" } do
		local w = weights[name] or 0
		if roll < w then
			return name
		end
		roll -= w
	end
	return "Common"
end

local function makeItem(rarity: string, floor: number): LootItem
	local candidates = itemsFor(rarity, floor)
	if #candidates == 0 then
		candidates = itemsFor("Common", floor)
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
function Loot.spawnAt(item: LootItem, position: Vector3): BasePart
	assert(folder, "Loot.setup doit être appelé avant spawnAt")
	local style = Items.Rarities[item.rarity] or Items.Rarities.Common
	local part = Instance.new("Part")
	part.Name = item.name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * style.size
	part.Color = style.color
	part.Material = if item.rarity == "Common" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.Position = position
	part:SetAttribute("ItemId", item.id)
	part:SetAttribute("ItemName", item.name)
	part:SetAttribute("Rarity", item.rarity)
	part:SetAttribute("Value", item.value)
	part:AddTag("Loot")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ramasser"
	prompt.ObjectText = `{item.name} · {item.value} cr ({style.label})`
	prompt.HoldDuration = Tuning.Loot.PickupHoldTime
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		if onPickup and part.Parent then
			onPickup(player, part)
		end
	end)

	part.Parent = folder
	return part
end

function Loot.readItem(part: BasePart): LootItem
	return {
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
end

function Loot.clear()
	if folder then
		folder:ClearAllChildren()
	end
end

-- Remplit l'hôtel pour une expédition de `playerCount` joueurs.
function Loot.populate(playerCount: number)
	Loot.clear()

	-- Points libres regroupés par étage puis par chambre.
	local spotsByFloor: { [number]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		local f = spot:GetAttribute("Floor") :: number
		spotsByFloor[f] = spotsByFloor[f] or {}
		table.insert(spotsByFloor[f], spot :: BasePart)
	end
	for _, list in spotsByFloor do
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
	end
	local usedRooms: { [string]: boolean } = {}
	local usedSpots: { [BasePart]: boolean } = {}

	local function takeSpot(floor: number, freshRoom: boolean): BasePart?
		for _, spot in spotsByFloor[floor] or {} do
			local room = spot:GetAttribute("Room") :: string
			if not usedSpots[spot] and (not freshRoom or not usedRooms[room]) then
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
				Loot.spawnAt(it, spot.Position)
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
			Loot.spawnAt(makeItem(pickRarity(def.rarityWeights), floor), spot.Position)
		end
	end
end

return Loot
