--!strict
-- Catalogue du butin revendable. Ajouter un objet = ajouter une ligne.
-- Noms volontairement parodiques : clins d'œil aux tendances sans marque ni personnage réels.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Legendary"

export type ItemDef = {
	id: string,
	name: string,
	rarity: Rarity,
	minValue: number,
	maxValue: number,
	minFloor: number?, -- n'apparaît qu'à partir de cet étage
	tags: { string }?, -- ex. "noisy" (utilisé à partir du lot 2)
}

local Items = {}

Items.Rarities = {
	Common = { label = "Commun", color = Color3.fromRGB(190, 190, 190), size = 1.2 },
	Uncommon = { label = "Peu commun", color = Color3.fromRGB(90, 210, 110), size = 1.4 },
	Rare = { label = "Rare", color = Color3.fromRGB(80, 150, 255), size = 1.6 },
	Legendary = { label = "Légendaire", color = Color3.fromRGB(255, 190, 40), size = 2 },
}

Items.List = {
	-- Communs (10 à 30)
	{ id = "phone", name = "Téléphone fêlé", rarity = "Common", minValue = 10, maxValue = 30 },
	-- (Le canard jaune n'est plus un butin : c'est le canard leurre de la ceinture.)
	{ id = "snow_globe", name = "Boule à neige de l'hôtel", rarity = "Common", minValue = 10, maxValue = 25 },
	{ id = "energy_can", name = "Canette « Énergie Douteuse »", rarity = "Common", minValue = 12, maxValue = 28 },
	{ id = "selfie_stick", name = "Perche à selfie", rarity = "Common", minValue = 15, maxValue = 30 },
	{ id = "whoopee", name = "Coussin péteur", rarity = "Common", minValue = 10, maxValue = 20, tags = { "noisy" } },

	-- Peu communs (40 à 70)
	{ id = "watch", name = "Montre de luxe (presque)", rarity = "Uncommon", minValue = 40, maxValue = 70 },
	{ id = "rgb_headset", name = "Casque gamer RGB", rarity = "Uncommon", minValue = 45, maxValue = 70 },
	{ id = "viral_plush", name = "Peluche virale", rarity = "Uncommon", minValue = 40, maxValue = 65 },

	-- Rares (100 à 180)
	{ id = "jewel", name = "Bijou de la suite 404", rarity = "Rare", minValue = 100, maxValue = 180 },
	{ id = "golden_toilet", name = "Cuvette en or", rarity = "Rare", minValue = 120, maxValue = 180, minFloor = 3 },
	{ id = "diamond_shades", name = "Lunettes diamant", rarity = "Rare", minValue = 100, maxValue = 160 },

	-- Légendaires (300 à 500)
	{ id = "relic", name = "Relique de l'hôtel", rarity = "Legendary", minValue = 300, maxValue = 500, minFloor = 4 },
	{
		id = "singing_fish",
		name = "Poisson chantant doré",
		rarity = "Legendary",
		minValue = 350,
		maxValue = 500,
		minFloor = 4,
		tags = { "noisy" },
	},
} :: { ItemDef }

return Items
