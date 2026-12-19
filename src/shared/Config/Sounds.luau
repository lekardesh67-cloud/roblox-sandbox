--!strict
-- Banque de sons. Uniquement des bibliothèques sous licence Roblox (ProSoundEffects, APM Music)
-- ou des sons publics vérifiés. Remplacer un son = changer son id ici.
--   volume : 0 à 1 (avant mixage) ; loop : son continu ; range : portée 3D (studs) ;
--   start/length : extrait à jouer dans un fichier plus long.

export type SoundDef = {
	id: string,
	volume: number,
	loop: boolean?,
	range: number?,
	start: number?,
	length: number?,
	pitch: { number }?, -- variation aléatoire de hauteur { min, max }
	-- Variantes tirées au hasard à chaque lecture (id, début de l'extrait) ; remplacent id et start.
	variants: { { id: string, start: number? } }?,
}

local function rbx(n: number): string
	return `rbxassetid://{n}`
end

local Sounds: { [string]: SoundDef } = {
	-- Ambiances continues
	RainOutside = { id = rbx(9112853422), volume = 0.55, loop = true },
	RainInside = { id = rbx(9112853287), volume = 0.25, loop = true },
	HotelDrone = { id = rbx(9043360237), volume = 0.35, loop = true },
	DeepDrone = { id = rbx(9043359885), volume = 0.3, loop = true },
	Underwater = { id = rbx(9113604121), volume = 0.6, loop = true },
	Heartbeat = { id = rbx(9043365842), volume = 0.7, loop = true },
	Campfire = { id = rbx(2787093357), volume = 0.5, loop = true, range = 40 },
	Drip = { id = rbx(9120526794), volume = 0.45, loop = true, range = 30 },

	-- Port (le refuge) : musique de la bibliothèque sous licence Roblox (DistroKid), mouettes, vagues
	PortMusic = { id = rbx(136012265808588), volume = 0.3, loop = true },
	PortGulls = { id = rbx(9112870701), volume = 0.3, loop = true },
	PortWaves = { id = rbx(78025480791776), volume = 0.35, loop = true },
	RopeCreak = { id = rbx(9120805879), volume = 0.45, loop = true, range = 30 },
	PortBell = { id = rbx(9114133612), volume = 1, range = 220, pitch = { 0.5, 0.56 }, length = 6 },
	Splash = { id = rbx(9120585252), volume = 0.9, range = 90 },
	CameraShutter = { id = rbx(9113678227), volume = 0.8 },

	-- Météo
	Thunder = { id = rbx(9126099928), volume = 0.9, pitch = { 0.8, 1.05 } },

	-- Bâtiment et frayeurs
	Creak = { id = rbx(9114493757), volume = 0.7, range = 70, pitch = { 0.8, 1.1 } },
	CreakShort = { id = rbx(9125563505), volume = 0.7, range = 50, pitch = { 0.85, 1.15 } },
	MetalGroan = { id = rbx(9126148927), volume = 0.8, range = 120, pitch = { 0.6, 0.85 } },
	StructureCrack = { id = rbx(9126239755), volume = 0.9, range = 140, pitch = { 0.7, 0.9 } },
	DoorSlam = { id = rbx(3908308607), volume = 0.8, range = 110, pitch = { 0.85, 1 } },
	BulbBurst = { id = rbx(9114592817), volume = 0.7, range = 60 },
	Spark = { id = rbx(9119583974), volume = 0.5, range = 35 },
	Stinger = { id = rbx(1845391028), volume = 0.55 },

	-- Interactions
	PlanksRip = { id = rbx(9120818605), volume = 0.9, range = 70, length = 2.5 },
	ShutterOpen = { id = rbx(9114168641), volume = 0.8, range = 80, length = 4 },
	FuseInsert = { id = rbx(9119583974), volume = 0.9, range = 40, length = 1.5 },
	Flashlight = { id = rbx(9114480271), volume = 0.5, length = 0.35 },
	RadioStatic = { id = rbx(9119583974), volume = 0.8, range = 50 },
	Helicopter = { id = rbx(9113416405), volume = 1, range = 400 },
	WaterSurge = { id = rbx(9120610116), volume = 0.6, range = 200, length = 6 },

	-- Monstre (« le Groom »)
	MonsterBreath = { id = rbx(9113126313), volume = 0.9, loop = true, range = 60 },
	MonsterGrowl = { id = rbx(9125842137), volume = 1, range = 90, pitch = { 0.8, 0.95 } },
	MonsterScreech = { id = rbx(9125474863), volume = 1, range = 120, pitch = { 0.85, 1 } },
	MonsterBell = { id = rbx(9114132512), volume = 0.9, range = 110, length = 2.2, pitch = { 0.7, 0.8 } },
	-- Identité sonore du Groom (sprint 04, lot C). Débuts des extraits mesurés avec un AudioAnalyzer.
	-- Sonnette de réception (Pro Sound Effects « Desk Bell Counter Service Single Ringing Dings »)
	GroomBell = {
		id = rbx(9125485591),
		volume = 0.85,
		range = 120,
		length = 2.2,
		pitch = { 0.84, 0.94 },
		variants = {
			{ id = rbx(9125485591), start = 0.15 },
			{ id = rbx(9125485659), start = 0.28 },
			{ id = rbx(9125485627), start = 0.37 },
			{ id = rbx(9125485916), start = 0.32 },
			{ id = rbx(9125485871), start = 0.24 },
		},
	},
	-- Pas mouillés (Pro Sound Effects « Puddle Impact Small Footsteps » et « Big Puddle Splash »)
	GroomStep = {
		id = rbx(9117942768),
		volume = 0.9,
		range = 55,
		length = 0.55,
		pitch = { 0.78, 0.92 },
		variants = { { id = rbx(9117942768), start = 0 }, { id = rbx(9117943981), start = 0 }, { id = rbx(9117943826), start = 0 } },
	},
	GroomStepHeavy = {
		id = rbx(9117940312),
		volume = 0.85,
		range = 80,
		length = 0.65,
		pitch = { 0.82, 0.95 },
		variants = { { id = rbx(9117940312), start = 0.12 }, { id = rbx(9117940443), start = 0.16 }, { id = rbx(9117940939), start = 0 } },
	},
	-- Inspiration noyée quand il renifle ou écoute (« Gasp Trouble Breathing 4 »)
	GroomInhale = { id = rbx(9114555843), volume = 0.8, range = 40, length = 0.85, pitch = { 0.72, 0.82 } },
	-- Tissu mouillé : il rajuste son uniforme (« Towel Movement 2 »)
	GroomCloth = { id = rbx(9120205039), volume = 0.7, range = 30, start = 0.3, length = 0.9, pitch = { 0.85, 0.95 } },
	-- Nappe de tension pendant une poursuite, pour le joueur poursuivi (APM « Tension Repeat Drones 29 »)
	GroomChase = { id = rbx(1843867314), volume = 0.55, loop = true },

	-- Survie
	DuckSqueak = { id = rbx(9125994570), volume = 1, range = 120, pitch = { 0.9, 1.15 } },
	FlareIgnite = { id = rbx(7278182233), volume = 0.9, range = 50 },
	FlareBurn = { id = rbx(2787093357), volume = 0.7, loop = true, range = 30 },
	OutOfBreath = { id = rbx(90644181134771), volume = 0.6 },
	Bandage = { id = rbx(9113259709), volume = 0.6, length = 0.9, pitch = { 1.2, 1.3 } },
	AirCan = { id = rbx(9120610116), volume = 0.5, length = 1.2, pitch = { 1.6, 1.8 } },

	-- Outils (partie 3)
	GlowSnap = { id = rbx(9119057452), volume = 0.7, range = 30, pitch = { 1.3, 1.5 } },
	DetectorBeep = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35 },
	CrowbarPry = { id = rbx(9120829478), volume = 0.9, range = 70, length = 2.6, pitch = { 0.7, 0.85 } },
	LockBreak = { id = rbx(9116673915), volume = 1, range = 110, length = 2.2 },
	ChestOpen = { id = rbx(9120829478), volume = 0.8, range = 40, length = 1.4, pitch = { 1.2, 1.35 } },
	RopeSlide = { id = rbx(9116801448), volume = 0.7, range = 40, length = 1.8 },

	-- Interface et butin
	Pickup = { id = rbx(9113259709), volume = 0.6, length = 0.9 },
	Coins = { id = rbx(5314631765), volume = 0.5 },
	UIClick = { id = rbx(9114480271), volume = 0.35, length = 0.2 },
}

return Sounds
