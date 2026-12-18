--!strict
-- Description des niveaux. Le dernier niveau est toujours le toit.
-- stairsUp : cages (cS, cN, cW, cE) contenant un escalier vers l'étage suivant.
--   Règle : un étage ne peut pas monter par une cage utilisée par l'étage du dessous
--   (cette cage est son palier d'arrivée).
-- lockedDoors : nombre de portes condamnées tirées au hasard à chaque partie.
-- Sprint 03B : les plans des étages sont écrits dans HotelLayout (stairsUp, bridge, debris et
-- roomMix ne servent plus qu'à l'ancien générateur FloorPlan). center nomme le grand espace
-- de l'étage ; locks vide = escalier toujours ouvert.

export type Theme = {
	wall: Color3,
	wainscot: Color3,
	floor: Color3,
	carpet: Color3,
	light: Color3,
	lightBrightness: number,
	lightsOn: number, -- part des plafonniers encore alimentés (0 à 1)
}

export type FloorDef = {
	name: string,
	rooms: boolean,
	stairsUp: { string },
	exit: ("mid" | "roof")?,
	commitWarning: boolean?,
	bridge: boolean?,
	debris: boolean?,
	center: ("hall" | "mezzanine" | "spa" | "ruins" | "ballroom" | "pool" | "restaurant")?, -- cœur d'étage (zone centrale)
	locks: { string }?, -- verrous possibles pour monter : "key", "fuse", "rubble" (tirés au hasard)
	grade: { tint: Color3, brightness: number, saturation: number, contrast: number?, fog: number?, ambient: Color3?, exposure: number? }?, -- étalonnage client sur cet étage (fog : brouillard intérieur ; ambient, exposure : clair de lune, nuit lisible)
	lockedDoors: number,
	roomMix: { { any } }?, -- pièces de l'étage : { libellé, poids, maximum par étage }
	theme: Theme?,
	lootCount: number,
	lootPerExtraPlayer: number,
	rarityWeights: { [string]: number },
}

local Floors: { FloorDef } = {
	{
		name = "Grand Hall",
		rooms = true,
		center = "hall",
		locks = { "key" }, -- toujours facile : le passe-partout est sur le comptoir de la réception (Objectives)
		grade = { tint = Color3.fromRGB(255, 228, 195), brightness = 0, saturation = -0.25, contrast = 0.12, fog = 0.4, ambient = Color3.fromRGB(100, 110, 142), exposure = 0.4 },
		stairsUp = { "cE", "cN" },
		lockedDoors = 0, -- premier étage : aucune porte barricadée
		-- Étage de service : cuisine, buanderie, réserves ; quelques chambres du personnel
		roomMix = { { "Cuisine", 3, 1 }, { "Buanderie", 3, 1 }, { "Bureau", 3, 2 }, { "Lingerie", 2, 2 }, { "Local technique", 2, 2 }, { "Réserve", 2, 3 }, { "Chambre", 1, 99 } },
		theme = {
			wall = Color3.fromRGB(214, 196, 160),
			wainscot = Color3.fromRGB(96, 62, 44),
			floor = Color3.fromRGB(150, 110, 80),
			carpet = Color3.fromRGB(130, 30, 40),
			light = Color3.fromRGB(255, 214, 160),
			lightBrightness = 1.1,
			lightsOn = 0.45,
		},
		lootCount = 5,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 75, Uncommon = 23, Rare = 2 },
	},
	{
		name = "Mezzanine",
		rooms = true,
		center = "mezzanine",
		locks = {}, -- les deux ailes mènent à l'escalier, aucun verrou obligatoire
		grade = { tint = Color3.fromRGB(205, 210, 232), brightness = -0.03, saturation = -0.35, contrast = 0.18, fog = 0.46, ambient = Color3.fromRGB(86, 95, 124), exposure = 0.32 },
		stairsUp = { "cW", "cS" },
		bridge = true,
		lockedDoors = 1,
		roomMix = { { "Chambre", 8, 99 }, { "Suite", 2, 2 }, { "Lingerie", 1, 1 } },
		theme = {
			wall = Color3.fromRGB(116, 124, 126), -- gris-bleu sale : l'ancien bleu pâle renvoyait trop de lumière
			wainscot = Color3.fromRGB(38, 48, 58),
			floor = Color3.fromRGB(120, 90, 70),
			carpet = Color3.fromRGB(40, 70, 110),
			light = Color3.fromRGB(255, 220, 180),
			lightBrightness = 0.8,
			lightsOn = 0.3,
		},
		lootCount = 6,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 60, Uncommon = 32, Rare = 8 },
	},
	{
		name = "Piscine",
		rooms = true,
		center = "pool",
		locks = { "fuse" }, -- le tableau du local technique rend le courant à l'accès VIP
		grade = { tint = Color3.fromRGB(214, 236, 236), brightness = -0.02, saturation = -0.2, contrast = 0.14, fog = 0.48, ambient = Color3.fromRGB(68, 76, 100), exposure = 0.22 },
		stairsUp = { "cE" },
		exit = "mid",
		commitWarning = true,
		lockedDoors = 1,
		-- Spa : chambres avec vue, réserve de serviettes, local de la piscine
		roomMix = { { "Chambre", 5, 99 }, { "Suite", 2, 2 }, { "Lingerie", 1, 1 }, { "Buanderie", 1, 1 }, { "Local technique", 1, 1 } },
		theme = {
			wall = Color3.fromRGB(196, 210, 170),
			wainscot = Color3.fromRGB(70, 90, 50),
			floor = Color3.fromRGB(130, 100, 70),
			carpet = Color3.fromRGB(48, 78, 62),
			light = Color3.fromRGB(255, 225, 170),
			lightBrightness = 0.8,
			lightsOn = 0.3,
		},
		lootCount = 6,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 45, Uncommon = 35, Rare = 15, Epic = 5 },
	},
	{
		name = "Restaurant",
		rooms = true,
		center = "restaurant",
		locks = {}, -- plusieurs chemins courts, aucun verrou
		grade = { tint = Color3.fromRGB(236, 218, 214), brightness = -0.05, saturation = -0.4, contrast = 0.25, fog = 0.55, ambient = Color3.fromRGB(54, 60, 80), exposure = 0.12 },
		stairsUp = { "cN", "cW" },
		debris = true,
		lockedDoors = 1,
		roomMix = { { "Chambre", 8, 99 }, { "Suite", 1, 1 }, { "Local technique", 1, 1 } },
		theme = {
			wall = Color3.fromRGB(170, 150, 128), -- boiseries chaudes, nappes et cuivres du restaurant
			wainscot = Color3.fromRGB(74, 48, 36),
			floor = Color3.fromRGB(110, 84, 64),
			carpet = Color3.fromRGB(96, 36, 34),
			light = Color3.fromRGB(255, 214, 170),
			lightBrightness = 0.7,
			lightsOn = 0.2,
		},
		lootCount = 7,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 30, Uncommon = 35, Rare = 22, Epic = 10, Legendary = 3 },
	},
	{
		name = "Suites présidentielles",
		rooms = true,
		center = "ballroom",
		locks = {}, -- objectif : la batterie de la radio, pas de nouvelle clé
		grade = { tint = Color3.fromRGB(248, 232, 210), brightness = -0.02, saturation = -0.12, contrast = 0.16, fog = 0.5, ambient = Color3.fromRGB(46, 51, 70), exposure = 0.06 },
		stairsUp = { "cE", "cS" },
		lockedDoors = 1,
		roomMix = { { "Suite", 6, 99 }, { "Chambre", 2, 99 }, { "Lingerie", 1, 1 } },
		theme = {
			wall = Color3.fromRGB(230, 205, 190),
			wainscot = Color3.fromRGB(110, 80, 40),
			floor = Color3.fromRGB(200, 190, 175),
			carpet = Color3.fromRGB(150, 110, 40),
			light = Color3.fromRGB(255, 230, 190),
			lightBrightness = 1,
			lightsOn = 0.35,
		},
		lootCount = 7,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 18, Uncommon = 32, Rare = 28, Epic = 14, Legendary = 6.5, Mythic = 1.5 },
	},
	{
		name = "Toit",
		rooms = false,
		stairsUp = {},
		exit = "roof",
		lockedDoors = 0,
		lootCount = 0,
		lootPerExtraPlayer = 0,
		rarityWeights = {},
	},
}

return Floors
