--!strict
-- Réglages de gameplay. Toutes les valeurs du cahier des charges GD-001 marquées
-- « hypothèse de test » sont ici : on équilibre le jeu en ne modifiant que ce fichier.

local Tuning = {}

Tuning.MaxPlayers = 4

Tuning.Lobby = {
	StartCountdown = 5, -- secondes entre « Lancer » et le départ
	EndScreenDelay = 6, -- secondes d'affichage du bilan avant le retour au port
	GroupWait = 25, -- secondes max d'attente du groupe à l'arrivée dans la partie
	SoloTestDelay = 3, -- Studio sans données de groupe : départ après ce délai
}

-- Port (lobby) : navettes-bateaux qui servent de file d'attente.
Tuning.Port = {
	BoatCount = 3,
	Berths = { 12, 30, 48 }, -- ancien port : abscisses des navettes. Le village (Port v6) les place par ses repères ShuttleBerth
	Seats = 4,
	Countdown = 15, -- départ après le premier passager
	FullCountdown = 3, -- raccourci quand le bateau est plein
	Displays = 20, -- un présentoir par joueur du port
}

-- Difficulté selon la taille du groupe (valeurs simples, à équilibrer en test).
--   MonsterSpeed : multiplie toutes les vitesses du Groom
--   Hearing : multiplie la portée à laquelle il entend les bruits
--   SecondsPerFloor : temps de montée de l'eau pour un étage (plus grand = plus lent)
Tuning.Party = {
	{ MonsterSpeed = 0.88, Hearing = 0.8, SecondsPerFloor = 130 }, -- seul
	{ MonsterSpeed = 0.94, Hearing = 0.9, SecondsPerFloor = 120 },
	{ MonsterSpeed = 1.0, Hearing = 1.0, SecondsPerFloor = 110 },
	{ MonsterSpeed = 1.06, Hearing = 1.1, SecondsPerFloor = 100 }, -- groupe complet
}

Tuning.Water = {
	PrepTime = 20, -- secondes avant que l'eau commence à monter
	SecondsPerFloor = 110, -- valeur par défaut ; la partie utilise Tuning.Party selon la taille du groupe
	StartOffset = -1, -- hauteur de départ sous le sol du niveau 1
	SlowWalkSpeed = 10, -- vitesse quand on a de l'eau à la taille
	NormalWalkSpeed = 16,
	-- Rythme selon l'étage où se trouve l'eau (multiplie le temps par étage) : lente aux
	-- premiers étages, plus rapide en haut.
	FloorPace = { 1.4, 1.2, 1.0, 0.88, 0.8 },
}

Tuning.Oxygen = {
	Base = 20, -- secondes d'air (niveau 0 de l'amélioration)
	SafeUpToFloor = 2, -- pas de noyade aux étages 1 et 2 : l'eau ralentit et inquiète
	RefillPerSecond = 4,
	WarningAt = 4, -- alerte visuelle sous ce seuil
}

Tuning.Bag = {
	BaseCapacity = 4,
	ReplaceTimeout = 5, -- secondes : le bandeau « sac plein » disparaît sans rien changer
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


-- Lot 2 « Survie »
Tuning.Sprint = {
	Speed = 24, -- vitesse de sprint au sec
	WaterBonus = 1.35, -- multiplicateur de vitesse dans l'eau en sprintant
	Duration = 4.5, -- secondes de sprint avec la jauge pleine (niveau 0)
	RegenDelay = 1.2, -- pause avant la récupération
	RegenTime = 6, -- secondes pour remplir la jauge
	ExhaustedUntil = 0.35, -- après épuisement, sprint interdit tant que la jauge est sous ce ratio
	AdrenalineSpeed = 26, -- fuite après une attaque du monstre
	AdrenalineTime = 4, -- temps de fuite après une capture
}

-- Bruit : portée (studs) à laquelle le monstre entend chaque action.
Tuning.Noise = {
	Walk = 11,
	WalkWater = 20, -- on patauge
	Sprint = 42,
	SprintWater = 52,
	Land = 24, -- réception de saut
	StepInterval = 0.45,
	FloorPenalty = 16, -- portée perdue par plancher traversé
	Pickup = 18,
	Lure = 110,
	-- Sons d'événement qui font aussi du bruit (clé Config.Sounds -> portée)
	Sfx = { PlanksRip = 70, ShutterOpen = 60, FuseInsert = 30, RadioStatic = 90, Pickup = 0, DuckSqueak = 110, CrowbarPry = 55, LockBreak = 100 },
}

Tuning.Monster = {
	WakeDelay = 25, -- secondes après le début de la montée des eaux
	WanderSpeed = 9,
	InvestigateSpeed = 15,
	ChaseSpeed = 18.5, -- plus rapide qu'un joueur qui marche, plus lent qu'un sprint
	SenseStill = 4.5, -- perçoit un joueur immobile (vibrations) à cette distance
	SenseMoving = 9,
	SenseChase = 13, -- pendant une poursuite
	LoseAfter = 3.2, -- secondes sans signal avant d'abandonner la poursuite
	GrabRange = 4.2,
	GrabCooldown = 9,
	SearchTime = 5,
	FlareRadius = 18, -- ne s'approche pas d'une fusée allumée
	SafeSpawnDistance = 45,
	ChaseFromFloor = 2, -- étage 1 : il se montre (apparition mise en scène) mais ne chasse pas
	CameoDelay = 14, -- (ancienne apparition, remplacée par Tuning.Groom.IntroDelay)
	KillFromFloor = 3, -- capture mortelle seulement pour un blessé repris, à partir de cet étage
	GrabHold = 1.4, -- il secoue le joueur avant de le relâcher
	CalmAfterGrab = 7, -- il s'éloigne sans chasser
	SniffRadius = 16, -- quasi-capture : perd un joueur caché à cette distance -> il renifle
	SniffTime = 3.5,
}

-- Présence et mise en scène du Groom (sprint 04, lots D à F). Tout le rythme est réglé ici.
Tuning.Groom = {
	-- Première apparition (lot D) : au 1er étage, sans danger, rejouée si elle n'a pas été vue.
	IntroDelay = 9, -- secondes après le début de la montée des eaux
	IntroRetry = { 18, 30 }, -- délai avant une nouvelle tentative
	IntroTriesF1 = 2, -- tentatives au 1er étage, puis une version douce au 2e
	IntroDistance = { 16, 40 }, -- studs entre le joueur et le Groom
	IntroStare = 3.4, -- il reste immobile à le regarder une fois remarqué
	IntroNoticeWait = 8, -- au-delà, tentative ratée : il repart et on réessaiera
	-- « Remarqué » : visible (à l'écran et sans obstacle) au moins SeenTime secondes, et au moins
	-- une fois dans la zone centrale de l'écran (fraction de la demi-largeur).
	SeenTime = 0.45,
	SeenCenter = 0.6,
	SeenMaxDistance = 90,
	DistinctSighting = 12, -- secondes sans le voir avant de compter une nouvelle vue
	-- Metteur en scène (lot E)
	DirectorTick = 0.5,
	ActionGap = { 10, 18 }, -- secondes entre deux mises en scène (un seul Groom pour tous)
	RepositionMin = 26, -- jamais réapparu à moins de cette distance d'un joueur
	RepositionMax = 55,
	SoundHeard = 45, -- studs : pas audibles (même étage) = manifestation sonore
	BellHeard = 80,
	-- Par étage : silence maximal avant une manifestation (min, max), part des apparitions
	-- visuelles (le reste : présence sonore qui s'approche), multiplicateurs de vitesse et d'ouïe,
	-- poursuite autorisée. L'étage 6 (toit) reste sans Groom.
	Floors = {
		[1] = { quiet = { 80, 110 }, sight = 0, speed = 1, hearing = 1, chase = false },
		[2] = { quiet = { 30, 45 }, sight = 0.45, speed = 0.92, hearing = 0.85, chase = true, chaseTime = 0.8 },
		[3] = { quiet = { 26, 38 }, sight = 0.5, speed = 1, hearing = 1, chase = true, chaseTime = 1 },
		[4] = { quiet = { 22, 32 }, sight = 0.55, speed = 1.04, hearing = 1.08, chase = true, chaseTime = 1.1 },
		[5] = { quiet = { 18, 28 }, sight = 0.6, speed = 1.08, hearing = 1.15, chase = true, chaseTime = 1.2 },
		[6] = { quiet = { 1e9, 1e9 }, sight = 0, speed = 1, hearing = 0, chase = false }, -- toit : refuge, pas de Groom
	},
	-- Capture (lot F) : l'objet tombe, il le garde un moment, puis s'en va.
	GuardTime = { 6, 9 },
	GuardRadius = 11, -- revenir à cette distance de l'objet pendant la garde = il fonce
	VictimImmunity = 12, -- secondes : il ne s'en prend plus à la victime qui s'enfuit
	RegrabCooldown = 25, -- secondes avant de pouvoir reprendre le même joueur
	NearCapture = 7, -- studs : poursuite finie à cette distance sans capture = quasi-capture
}

Tuning.Survival = {
	WoundsToDie = 2, -- deuxième attaque sans soin = capturé (à partir de Monster.KillFromFloor)
	ConsumablesPerFloor = 3, -- objets de survie posés par étage
}

-- Guide discret (client Coach) : une aide courte à la fois, sans fenêtre bloquante.
Tuning.Coach = {
	NoviceRuns = 3, -- aides de découverte pendant les 3 premières parties
	HintSeconds = 5.5, -- durée d'une bulle
	ChoiceSeconds = 7, -- choix du 3e étage et point de non-retour
	NoReturnDistance = 18, -- studs de l'escalier du 3e : avertissement de non-retour
}

Tuning.Objectives = {
	-- Les clés, fusibles et batteries apparaissent au moins à cette distance des escaliers.
	MinDistanceFromStairs = 28,
}

-- Douceur cachée : les 3 premières parties d'un joueur sont plus faciles (Groom et eau plus
-- lents), et après 2 morts de suite la partie suivante s'adoucit un peu. Jamais affiché.
-- Pour un groupe, c'est le joueur le plus novice qui compte.
Tuning.Ease = {
	NoviceRuns = 3,
	NoviceMonster = 0.88, -- multiplie la vitesse du Groom
	NoviceWater = 1.18, -- multiplie le temps par étage de l'eau
	StreakDeaths = 2,
	StreakMonster = 0.94,
	StreakWater = 1.08,
}

-- Coopération (sprint 02) : sauvetage par badge et seconde chance en solo
Tuning.Coop = {
	BadgeHold = 1, -- secondes pour ramasser le badge d'un coéquipier tombé
	SoloSecondChance = true, -- une fois par partie en solo : noyade ou prise mortelle évitées
	SecondChanceHealth = 50, -- santé après la seconde chance
	SecondChanceTakesBest = true, -- l'hôtel garde l'objet le plus précieux du sac
}

return Tuning
