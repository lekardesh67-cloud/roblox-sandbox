--!strict
-- Dimensions du bâtiment généré (en studs). Le plan est fixe : un couloir central,
-- des chambres de part et d'autre et une cage d'escalier à chaque extrémité.
-- Les escaliers alternent : niveau impair -> montée côté Est, niveau pair -> côté Ouest.

local Building = {
	Origin = Vector3.new(0, 0, 0), -- coin du niveau 1 (dessus du sol à Origin.Y)
	FloorHeight = 12,
	SlabThickness = 1,

	RoomBlockLength = 60, -- longueur (X) de la zone des chambres
	RoomsPerSide = 3,
	RoomDepth = 17, -- profondeur (Z) d'une chambre
	CorridorWidth = 10,
	DoorWidth = 5,

	StairwellLength = 14, -- longueur (X) d'une cage d'escalier
	RampWidth = 8,
	RampMargin = 2, -- espace entre la rampe et le mur extérieur

	RoofParapet = 10, -- hauteur des murs autour du toit
	RailHeight = 3,

	LobbyOffset = Vector3.new(-90, 0, 0), -- position du lobby par rapport à Origin
	LobbySize = Vector3.new(40, 1, 40),
}

return Building
