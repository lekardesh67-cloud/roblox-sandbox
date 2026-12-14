--!strict
-- Description des niveaux. Le dernier niveau est toujours le toit.
-- stairsUp : cages (cS, cN, cW, cE) contenant un escalier vers l'étage suivant.
--   Règle : un étage ne peut pas monter par une cage utilisée par l'étage du dessous
--   (cette cage est son palier d'arrivée).
-- lockedDoors : nombre de portes condamnées tirées au hasard à chaque partie.

export type Theme = {
	wall: Color3,
	wainscot: Color3,
	floor: Color3,
	carpet: Color3,
	light: Color3,
	lightBrightness: number,
}

export type FloorDef = {
	name: string,
	rooms: boolean,
	stairsUp: { string },
	exit: ("mid" | "roof")?,
	commitWarning: boolean?,
	bridge: boolean?,
	debris: boolean?,
	center: ("hall" | "mezzanine" | "spa" | "ruins" | "ballroom")?, -- cœur d'étage (zone centrale)
	locks: { string }?, -- verrous possibles pour monter : "key", "fuse", "rubble" (tirés au hasard)
	grade: { tint: Color3, brightness: number, saturation: number }?, -- étalonnage client sur cet étage
	lockedDoors: number,
	theme: Theme?,
	lootCount: number,
	lootPerExtraPlayer: number,
	rarityWeights: { [string]: number },
}

local Floors: { FloorDef } = {
	{
		name = "Réception",
		rooms = true,
		center = "hall",
		locks = { "key", "fuse" },
		stairsUp = { "cE", "cN" },
		lockedDoors = 2,
		theme = {
			wall = Color3.fromRGB(214, 196, 160),
			wainscot = Color3.fromRGB(96, 62, 44),
			floor = Color3.fromRGB(150, 110, 80),
			carpet = Color3.fromRGB(130, 30, 40),
			light = Color3.fromRGB(255, 214, 160),
			lightBrightness = 1.4,
		},
		lootCount = 5,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 80, Uncommon = 20, Rare = 0, Legendary = 0 },
	},
	{
		name = "Chambres",
		rooms = true,
		center = "mezzanine",
		locks = { "key", "fuse", "rubble" },
		stairsUp = { "cW", "cS" },
		bridge = true,
		lockedDoors = 3,
		theme = {
			wall = Color3.fromRGB(170, 190, 200),
			wainscot = Color3.fromRGB(50, 70, 90),
			floor = Color3.fromRGB(120, 90, 70),
			carpet = Color3.fromRGB(40, 70, 110),
			light = Color3.fromRGB(255, 220, 180),
			lightBrightness = 1.2,
		},
		lootCount = 6,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 65, Uncommon = 30, Rare = 5, Legendary = 0 },
	},
	{
		name = "Terrasse",
		rooms = true,
		center = "spa",
		locks = { "key", "fuse" },
		grade = { tint = Color3.fromRGB(225, 245, 245), brightness = 0, saturation = 0 },
		stairsUp = { "cE" },
		exit = "mid",
		commitWarning = true,
		lockedDoors = 3,
		theme = {
			wall = Color3.fromRGB(196, 210, 170),
			wainscot = Color3.fromRGB(70, 90, 50),
			floor = Color3.fromRGB(130, 100, 70),
			carpet = Color3.fromRGB(48, 78, 62),
			light = Color3.fromRGB(255, 225, 170),
			lightBrightness = 1.1,
		},
		lootCount = 6,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 50, Uncommon = 38, Rare = 12, Legendary = 0 },
	},
	{
		name = "Chambres condamnées",
		rooms = true,
		center = "ruins",
		locks = { "fuse", "key", "rubble" },
		grade = { tint = Color3.fromRGB(255, 205, 200), brightness = -0.05, saturation = -0.25 },
		stairsUp = { "cN", "cW" },
		debris = true,
		lockedDoors = 4,
		theme = {
			wall = Color3.fromRGB(150, 140, 150),
			wainscot = Color3.fromRGB(60, 50, 60),
			floor = Color3.fromRGB(90, 75, 65),
			carpet = Color3.fromRGB(70, 40, 70),
			light = Color3.fromRGB(200, 220, 255),
			lightBrightness = 0.6,
		},
		lootCount = 7,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 35, Uncommon = 40, Rare = 22, Legendary = 3 },
	},
	{
		name = "Suites",
		rooms = true,
		center = "ballroom",
		locks = { "key", "rubble" },
		grade = { tint = Color3.fromRGB(255, 240, 215), brightness = 0, saturation = 0.08 },
		stairsUp = { "cE", "cS" },
		lockedDoors = 3,
		theme = {
			wall = Color3.fromRGB(230, 205, 190),
			wainscot = Color3.fromRGB(110, 80, 40),
			floor = Color3.fromRGB(200, 190, 175),
			carpet = Color3.fromRGB(150, 110, 40),
			light = Color3.fromRGB(255, 230, 190),
			lightBrightness = 1.3,
		},
		lootCount = 7,
		lootPerExtraPlayer = 2,
		rarityWeights = { Common = 20, Uncommon = 40, Rare = 32, Legendary = 8 },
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
