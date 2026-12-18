--!strict
-- Plan de l'hôtel « Grand Hôtel Marée » (level design en données).
-- Coordonnées en studs, relatives à Origin (coin Sud-Ouest du bâtiment, X vers l'Est, Z vers le Nord).
-- Rectangles : { x0, z0, x1, z1 }.
--
--   Z=96 ┌──────┬────┬──┬────┬──┬────┬──────┐
--        │  NW  │ N1 │N2│ cN │N3│ N4 │  NE  │   NW/NE/SW/SE : suites d'angle (2 entrées)
--   Z=72 ├──────┼────┴──┴────┴──┴────┼──────┤   cN/cS/cW/cE : cages d'escalier (ou locaux)
--        │  W2  │  couloir en anneau │  E2  │
--        ├──────┤   ┌────────────┐   ├──────┤
--        │  cW  │   │  ATRIUM    │   │  cE  │
--        ├──────┤   └────────────┘   ├──────┤
--        │  W1  │                    │  E1  │
--   Z=24 ├──────┼────┬──┬────┬──┬────┼──────┤
--        │  SW  │ S1 │S2│ cS │S3│ S4 │  SE  │
--   Z=0  └──────┴────┴──┴────┴──┴────┴──────┘
--       X=0    24   44 56   72 84   104    128

export type Rect = { number }
export type RoomDef = { id: string, rect: Rect, kind: "Standard" | "Small" | "Suite" | "Core", facing: "N" | "S" | "E" | "W" }
export type DoorDef = { x: number, z: number, axis: "X" | "Z", width: number?, main: boolean? }

local Building = {
	Origin = Vector3.new(0, 4, 0), -- posé sur un socle : la mer recouvre la ville en dessous
	Size = Vector3.new(128, 0, 96),
	FloorHeight = 14,
	SlabThickness = 1,
	WallThickness = 1,
	DoorWidth = 5,
	DoorHeight = 9,
	RailHeight = 3.2,
	RoofParapet = 4,

	Corridor = { 24, 24, 104, 72 }, -- rectangle extérieur de l'anneau
	Atrium = { 32, 32, 96, 64 }, -- vide central (dalles percées à partir du niveau 2)
	Bridge = { 60, 32, 68, 64 }, -- passerelle sur l'atrium (étages avec bridge = true)
	-- Aux étages fermés (center = spa, ruins, ballroom), la zone de l'atrium devient
	-- une grande pièce centrale ouverte sur le couloir par ces quatre portes.
	CenterDoors = {
		{ x = 64, z = 32, axis = "X", width = 7 },
		{ x = 64, z = 64, axis = "X", width = 7 },
		{ x = 32, z = 48, axis = "Z", width = 7 },
		{ x = 96, z = 48, axis = "Z", width = 7 },
	} :: { DoorDef },

	-- Escaliers en U
	FlightWidth = 7,
	LandingDepth = 6,
	StepsPerFlight = 7,

	-- Pièces. facing = côté de la porte principale (vers le couloir).
	Rooms = {
		{ id = "SW", rect = { 0, 0, 24, 24 }, kind = "Suite", facing = "E" },
		{ id = "S1", rect = { 24, 0, 44, 24 }, kind = "Standard", facing = "N" },
		{ id = "S2", rect = { 44, 0, 56, 24 }, kind = "Small", facing = "N" },
		{ id = "cS", rect = { 56, 0, 72, 24 }, kind = "Core", facing = "N" },
		{ id = "S3", rect = { 72, 0, 84, 24 }, kind = "Small", facing = "N" },
		{ id = "S4", rect = { 84, 0, 104, 24 }, kind = "Standard", facing = "N" },
		{ id = "SE", rect = { 104, 0, 128, 24 }, kind = "Suite", facing = "W" },

		{ id = "NW", rect = { 0, 72, 24, 96 }, kind = "Suite", facing = "E" },
		{ id = "N1", rect = { 24, 72, 44, 96 }, kind = "Standard", facing = "S" },
		{ id = "N2", rect = { 44, 72, 56, 96 }, kind = "Small", facing = "S" },
		{ id = "cN", rect = { 56, 72, 72, 96 }, kind = "Core", facing = "S" },
		{ id = "N3", rect = { 72, 72, 84, 96 }, kind = "Small", facing = "S" },
		{ id = "N4", rect = { 84, 72, 104, 96 }, kind = "Standard", facing = "S" },
		{ id = "NE", rect = { 104, 72, 128, 96 }, kind = "Suite", facing = "W" },

		{ id = "W1", rect = { 0, 24, 24, 40 }, kind = "Standard", facing = "E" },
		{ id = "cW", rect = { 0, 40, 24, 56 }, kind = "Core", facing = "E" },
		{ id = "W2", rect = { 0, 56, 24, 72 }, kind = "Standard", facing = "E" },

		{ id = "E1", rect = { 104, 24, 128, 40 }, kind = "Standard", facing = "W" },
		{ id = "cE", rect = { 104, 40, 128, 56 }, kind = "Core", facing = "W" },
		{ id = "E2", rect = { 104, 56, 128, 72 }, kind = "Standard", facing = "W" },
	} :: { RoomDef },

	-- Portes (centre sur une ligne de mur). axis = direction de la ligne de mur.
	-- main = porte côté couloir. Les autres relient deux pièces (boucles secondaires).
	Doors = {
		-- Couloir -> chambres
		{ x = 34, z = 24, axis = "X", main = true },
		{ x = 50, z = 24, axis = "X", main = true },
		{ x = 78, z = 24, axis = "X", main = true },
		{ x = 94, z = 24, axis = "X", main = true },
		{ x = 34, z = 72, axis = "X", main = true },
		{ x = 50, z = 72, axis = "X", main = true },
		{ x = 78, z = 72, axis = "X", main = true },
		{ x = 94, z = 72, axis = "X", main = true },
		{ x = 24, z = 32, axis = "Z", main = true },
		{ x = 24, z = 64, axis = "Z", main = true },
		{ x = 104, z = 32, axis = "Z", main = true },
		{ x = 104, z = 64, axis = "Z", main = true },
		-- Locaux techniques (quand la cage n'a pas d'escalier à cet étage)
		{ x = 64, z = 24, axis = "X", main = true },
		{ x = 64, z = 72, axis = "X", main = true },
		{ x = 24, z = 48, axis = "Z", main = true },
		{ x = 104, z = 48, axis = "Z", main = true },
		-- Suites d'angle : deux accès chacune
		{ x = 24, z = 12, axis = "Z" }, -- SW <-> S1
		{ x = 12, z = 24, axis = "X" }, -- SW <-> W1
		{ x = 104, z = 12, axis = "Z" }, -- SE <-> S4
		{ x = 116, z = 24, axis = "X" }, -- SE <-> E1
		{ x = 24, z = 84, axis = "Z" }, -- NW <-> N1
		{ x = 12, z = 72, axis = "X" }, -- NW <-> W2
		{ x = 104, z = 84, axis = "Z" }, -- NE <-> N4
		{ x = 116, z = 72, axis = "X" }, -- NE <-> E2
		-- Chambres communicantes
		{ x = 44, z = 14, axis = "Z" }, -- S1 <-> S2
		{ x = 84, z = 14, axis = "Z" }, -- S3 <-> S4
		{ x = 44, z = 82, axis = "Z" }, -- N1 <-> N2
		{ x = 84, z = 82, axis = "Z" }, -- N3 <-> N4
	} :: { DoorDef },

	-- Côté du couloir pour chaque cage (sens d'entrée dans l'escalier).
	CoreEntry = { cS = "N", cN = "S", cW = "E", cE = "W" },

	-- Balcon de la sortie intermédiaire (devant S4, façade Sud).
	Balcony = { room = "S4", rect = { 86, -10, 102, 0 } },
	EntranceCore = "cS", -- hall d'entrée au niveau 1

	-- Toit
	Helipad = { x = 30, z = 82, radius = 9 },
	Radio = { x = 112, z = 88 },

	-- Monde
	WaterSize = Vector3.new(1200, 0, 1200),
	LobbyOffset = Vector3.new(-150, 96, 48), -- camp de Récup & Fils, sur le toit d'une tour engloutie
	LobbySize = Vector3.new(70, 1, 56),
	-- Port Récup & Fils (lieu lobby), face à l'entrée Sud de l'hôtel, de l'autre côté de l'eau.
	-- Rectangle absolu { x0, z0, x1, z1 } et hauteur du quai. Le décor lui-même est construit
	-- dans Studio (assets/server/Port.rbxm) : ces valeurs doivent rester d'accord avec lui.
	-- Sprint 03A : village tropical de 224 × 130 studs (plages en plus), voir tools/hub/Layout.luau.
	Port = { rect = { -48, -256, 176, -126 }, deckY = 6.5 },
	-- Bateau de Récup (lieu partie) : attend les joueurs devant l'hôtel et suit le niveau de l'eau.
	RescueBoat = Vector3.new(30, 0, -24),

	HotelName = "GRAND HÔTEL MARÉE",
}

return Building
