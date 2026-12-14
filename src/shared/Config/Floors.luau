--!strict
-- Description des niveaux de l'hôtel. Ajouter un étage = ajouter une entrée
-- (le dernier niveau est toujours le toit). Le bâtiment est généré à partir de cette liste.

export type FloorDef = {
	name: string,
	rooms: boolean, -- false pour le toit
	exit: ("mid" | "roof")?, -- type de sortie présente sur ce niveau
	commitWarning: boolean?, -- afficher « Prochaine sortie : toit » avant de monter
	lootCount: number, -- objets aléatoires pour 1 joueur
	lootPerExtraPlayer: number, -- objets ajoutés par joueur supplémentaire
	rarityWeights: { [string]: number }, -- poids de tirage par rareté
}

local Floors: { FloorDef } = {
	{
		name = "Réception",
		rooms = true,
		lootCount = 4,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 80, Uncommon = 20, Rare = 0, Legendary = 0 },
	},
	{
		name = "Chambres",
		rooms = true,
		lootCount = 5,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 65, Uncommon = 30, Rare = 5, Legendary = 0 },
	},
	{
		name = "Terrasse",
		rooms = true,
		exit = "mid",
		commitWarning = true,
		lootCount = 5,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 50, Uncommon = 38, Rare = 12, Legendary = 0 },
	},
	{
		name = "Chambres condamnées",
		rooms = true,
		lootCount = 6,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 35, Uncommon = 40, Rare = 22, Legendary = 3 },
	},
	{
		name = "Suites",
		rooms = true,
		lootCount = 6,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 20, Uncommon = 40, Rare = 32, Legendary = 8 },
	},
	{
		name = "Toit",
		rooms = false,
		exit = "roof",
		lootCount = 0,
		lootPerExtraPlayer = 0,
		rarityWeights = {},
	},
}

return Floors
