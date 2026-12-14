--!strict
-- Réglages de gameplay. Toutes les valeurs du cahier des charges GD-001 marquées
-- « hypothèse de test » sont ici : on équilibre le jeu en ne modifiant que ce fichier.

local Tuning = {}

Tuning.MaxPlayers = 4

Tuning.Lobby = {
	StartCountdown = 5, -- secondes entre « Lancer » et le départ
	EndScreenDelay = 6, -- secondes d'affichage avant retour au lobby
}

Tuning.Water = {
	PrepTime = 20, -- secondes avant que l'eau commence à monter
	SecondsPerFloor = 110, -- vitesse de montée : 1 étage toutes les N secondes (fouille des verrous comprise)
	StartOffset = -1, -- hauteur de départ sous le sol du niveau 1
	SlowWalkSpeed = 10, -- vitesse quand on a de l'eau à la taille
	NormalWalkSpeed = 16,
}

Tuning.Oxygen = {
	Base = 10, -- secondes d'air (niveau 0 de l'amélioration)
	RefillPerSecond = 4,
	WarningAt = 4, -- alerte visuelle sous ce seuil
}

Tuning.Bag = {
	BaseCapacity = 4,
}

Tuning.Extraction = {
	MidHoldTime = 5, -- maintien dans la zone de secours du 3e
	RoofWaitTime = 25, -- délai entre l'appel radio et l'ouverture
	RoofOpenTime = 15, -- durée d'embarquement
	HelipadRadius = 9,
	-- Atteindre cet étage engage le joueur jusqu'au toit (la sortie intermédiaire le refuse).
	-- Mettre nil pour tester une sortie encore accessible au retour.
	CommitAfterFloor = 4 :: number?,
}

Tuning.Loot = {
	-- Valeur minimale garantie, par joueur, atteignable avant la première sortie,
	-- répartie sur GuaranteedCount objets dans des chambres différentes.
	GuaranteedValuePerPlayer = 150,
	GuaranteedCount = 4,
	GuaranteedFloors = { 1, 2, 3 },
	PickupHoldTime = 0.25,
}


Tuning.Objectives = {
	-- Les clés, fusibles et batteries apparaissent au moins à cette distance des escaliers.
	MinDistanceFromStairs = 28,
}

return Tuning
