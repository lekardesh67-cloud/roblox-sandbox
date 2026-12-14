--!strict
-- Dimensions du bâtiment généré (en studs). Plan fixe : un couloir central,
-- des chambres de part et d'autre et une cage d'escalier à chaque extrémité.
-- Les escaliers alternent : niveau impair -> montée côté Est, niveau pair -> côté Ouest.
-- Chaque escalier est en U : une volée part du couloir vers le fond de la cage,
-- un palier, puis une volée retour qui débouche face au couloir de l'étage suivant.

local Building = {
	Origin = Vector3.new(0, 0, 0), -- coin du niveau 1 (dessus du sol à Origin.Y)
	FloorHeight = 14,
	SlabThickness = 1,

	RoomBlockLength = 96, -- longueur (X) de la zone des chambres
	RoomsPerSide = 4,
	RoomDepth = 20, -- profondeur (Z) d'une chambre
	CorridorWidth = 12,
	DoorWidth = 6,
	DoorHeight = 9,

	StairwellLength = 20, -- longueur (X) d'une cage d'escalier
	FlightWidth = 7, -- largeur d'une volée de marches
	StairMargin = 2, -- espace entre l'escalier et les murs de la cage
	LandingDepth = 6, -- profondeur du palier intermédiaire
	StepsPerFlight = 7,

	RoofParapet = 10, -- hauteur des murs autour du toit
	RailHeight = 3,

	LobbyOffset = Vector3.new(-130, 0, 0), -- position du lobby par rapport à Origin
	LobbySize = Vector3.new(50, 1, 50),
}

return Building
