--!strict
-- Catalogue du butin : 6 raretés, 20 objets en 5 séries de 4, plus 2 objets secrets.
-- Ajouter un objet = ajouter une ligne (et son modèle dans ItemModels, même id).
-- Noms volontairement parodiques : clins d'œil aux tendances sans marque ni personnage réels.
-- Valeurs de vente : valeur de base tirée entre minValue et maxValue, multipliée par la
-- variante découverte au nettoyage (Config.Collection).

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"

export type ItemDef = {
	id: string,
	name: string,
	rarity: Rarity,
	minValue: number,
	maxValue: number,
	series: string?, -- id de série (Items.Series) ; nil = objet secret
	icon: string, -- émoji des listes compactes (et repli si le modèle 3D manque)
	minFloor: number?, -- n'apparaît qu'à partir de cet étage
	tags: { string }?, -- ex. "noisy"
}

local Items = {}

-- Ordre croissant ; rank sert aux comparaisons (cul-de-sac, tri du catalogue).
Items.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } :: { Rarity }

Items.Rarities = {
	Common = { rank = 1, label = "Commun", color = Color3.fromRGB(190, 190, 196), size = 1.2 },
	Uncommon = { rank = 2, label = "Peu commun", color = Color3.fromRGB(90, 210, 110), size = 1.35 },
	Rare = { rank = 3, label = "Rare", color = Color3.fromRGB(80, 150, 255), size = 1.5 },
	Epic = { rank = 4, label = "Épique", color = Color3.fromRGB(176, 96, 255), size = 1.65 },
	Legendary = { rank = 5, label = "Légendaire", color = Color3.fromRGB(255, 190, 40), size = 1.85 },
	Mythic = { rank = 6, label = "Mythique", color = Color3.fromRGB(255, 60, 70), size = 2, rainbow = true },
}

-- Séries de la collection ; le bonus est décrit ici et appliqué par Config.Collection.
Items.Series = {
	{ id = "minibar", name = "Le Minibar", icon = "🍾" },
	{ id = "suite", name = "La Suite présidentielle", icon = "👑" },
	{ id = "lost", name = "Les Objets trouvés", icon = "🧳" },
	{ id = "trends", name = "Les Tendances", icon = "📈" },
	{ id = "treasures", name = "Les Trésors de l'hôtel", icon = "🏺" },
}

Items.List = {
	-- Le Minibar
	{ id = "energy_can", name = "Canette « Énergie Douteuse »", rarity = "Common", minValue = 10, maxValue = 28, series = "minibar", icon = "🥫" },
	{ id = "mini_bottle", name = "Mignonnette de l'hôtel", rarity = "Common", minValue = 14, maxValue = 30, series = "minibar", icon = "🍾" },
	{ id = "ice_bucket", name = "Seau à glace en argent", rarity = "Uncommon", minValue = 40, maxValue = 75, series = "minibar", icon = "🧊" },
	{ id = "caviar", name = "Caviar de la suite", rarity = "Rare", minValue = 120, maxValue = 190, series = "minibar", icon = "🐟", minFloor = 2 },

	-- La Suite présidentielle
	{ id = "watch", name = "Montre de luxe (presque)", rarity = "Uncommon", minValue = 45, maxValue = 80, series = "suite", icon = "⌚" },
	{ id = "diamond_shades", name = "Lunettes diamant", rarity = "Rare", minValue = 130, maxValue = 200, series = "suite", icon = "🕶️" },
	{ id = "jewel", name = "Bijou de la suite 404", rarity = "Epic", minValue = 300, maxValue = 480, series = "suite", icon = "💎", minFloor = 3 },
	{ id = "golden_toilet", name = "Cuvette en or", rarity = "Legendary", minValue = 800, maxValue = 1300, series = "suite", icon = "🚽", minFloor = 4 },

	-- Les Objets trouvés
	{ id = "phone", name = "Téléphone fêlé", rarity = "Common", minValue = 10, maxValue = 30, series = "lost", icon = "📱" },
	{ id = "snow_globe", name = "Boule à neige de l'hôtel", rarity = "Common", minValue = 10, maxValue = 25, series = "lost", icon = "🔮" },
	{ id = "selfie_stick", name = "Perche à selfie", rarity = "Uncommon", minValue = 40, maxValue = 70, series = "lost", icon = "🤳" },
	{ id = "dentures", name = "Dentier en or", rarity = "Rare", minValue = 120, maxValue = 180, series = "lost", icon = "🦷" },

	-- Les Tendances (parodies, sans marques)
	{ id = "whoopee", name = "Coussin péteur", rarity = "Common", minValue = 10, maxValue = 22, series = "trends", icon = "💨", tags = { "noisy" } },
	{ id = "viral_plush", name = "Peluche virale", rarity = "Uncommon", minValue = 40, maxValue = 70, series = "trends", icon = "🧸" },
	{ id = "rgb_headset", name = "Casque gamer RGB", rarity = "Rare", minValue = 120, maxValue = 180, series = "trends", icon = "🎧" },
	{ id = "views_plaque", name = "Plaque « Un million de vues »", rarity = "Epic", minValue = 320, maxValue = 500, series = "trends", icon = "🏆", minFloor = 3 },

	-- Les Trésors de l'hôtel
	{ id = "relic", name = "Relique de l'hôtel", rarity = "Epic", minValue = 300, maxValue = 460, series = "treasures", icon = "🏺", minFloor = 3 },
	{ id = "singing_fish", name = "Poisson chantant doré", rarity = "Legendary", minValue = 850, maxValue = 1400, series = "treasures", icon = "🐠", minFloor = 4, tags = { "noisy" } },
	{ id = "chandelier_tear", name = "Larme du grand lustre", rarity = "Legendary", minValue = 900, maxValue = 1500, series = "treasures", icon = "💧", minFloor = 4 },
	{ id = "trident", name = "Trident de Neptune", rarity = "Mythic", minValue = 3000, maxValue = 5000, series = "treasures", icon = "🔱", minFloor = 5 },

	-- Objets secrets : absents des séries, cachés au catalogue tant qu'ils ne sont pas trouvés
	{ id = "mermaid_egg", name = "Œuf de sirène", rarity = "Legendary", minValue = 1000, maxValue = 1500, icon = "🥚", minFloor = 4 },
	{ id = "groom_cap", name = "Casquette du Groom", rarity = "Mythic", minValue = 4000, maxValue = 6000, icon = "🎩", minFloor = 5 },
} :: { ItemDef }

local byId: { [string]: ItemDef } = {}
for _, def in Items.List do
	byId[def.id] = def
end

function Items.get(id: string): ItemDef?
	return byId[id]
end

function Items.rank(rarity: string): number
	local r = (Items.Rarities :: any)[rarity]
	return if r then r.rank else 0
end

-- Objets d'une série, dans l'ordre du catalogue
function Items.inSeries(seriesId: string): { ItemDef }
	local list = {}
	for _, def in Items.List do
		if def.series == seriesId then
			table.insert(list, def)
		end
	end
	return list
end

return Items
