--!strict
-- Outils d'expédition (partie 3) : débloqués par niveau de récupérateur, achetés une fois au
-- Comptoir (Config.Upgrades, niveau unique), donnés à chaque départ dans la barre d'objets
-- native (touches 1, 2, 3…). Modèles construits dans Studio : assets/replicated/Tools/*.rbxm
-- (ReplicatedStorage.StudioAssets.Tools), coffre et porte scellée dans assets/server.
-- Toutes les valeurs d'équilibrage sont ici : aucune n'est écrite dans le code.

local Tools = {}

-- Ordre dans la barre d'objets : id d'amélioration -> nom du modèle Tool
Tools.Order = {
	{ upgrade = "glowsticks", model = "GlowStick", name = "Bâtons lumineux" },
	{ upgrade = "detector", model = "Detector", name = "Détecteur" },
	{ upgrade = "crowbar", model = "Crowbar", name = "Pied-de-biche" },
	{ upgrade = "rope", model = "Rope", name = "Corde" },
}

Tools.GlowStick = {
	PerRun = 6, -- bâtons au départ de chaque expédition
	Cooldown = 0.6, -- secondes entre deux lancers
	ThrowSpeed = 46,
	ThrowLift = 12,
	Lifetime = 150, -- secondes d'éclairage d'un bâton posé
	FadeTime = 20, -- les dernières secondes, la lumière baisse
	LightRange = 18,
	LightBrightness = 1.7,
	Color = Color3.fromRGB(40, 255, 70), -- vert franc : l'étalonnage des étages désature beaucoup
	StickColor = Color3.fromRGB(15, 165, 45), -- couleur du néon : plus sombre que la lumière, sinon il brûle en blanc
	MaxPerPlayer = 10, -- au-delà, le plus ancien s'éteint (limite de lumières dynamiques)
}

Tools.Detector = {
	Range = 75, -- studs : au-delà, aucun signal
	MinRank = 3, -- rang de rareté minimal détecté (3 = Rare) ; les coffres fermés comptent aussi
	FarInterval = 1.3, -- secondes entre deux bips au bord de la portée
	NearInterval = 0.1, -- au contact
	IdleInterval = 2.6, -- petit « tic » de veille sans signal
	FarPitch = 0.9,
	NearPitch = 1.5,
}

Tools.Crowbar = {
	HoldTime = 2.6, -- maintien pour forcer une porte scellée ou un coffre
	PromptDistance = 7,
	-- Bruit entendu par le Groom : Tuning.Noise.Sfx.CrowbarPry (grincement au début du
	-- maintien) et Tuning.Noise.Sfx.LockBreak (fracas à l'ouverture).
}

-- Lampe améliorée (passive, touche F comme avant) : multiplie la portée, élargit le faisceau
Tools.Lamp = {
	RangeMul = 1.25, -- portée plafonnée à 60 par Roblox (base 48/50 -> 60)
	AngleAdd = 14,
	BrightnessMul = 1.3, -- plus fort = porte visiblement plus loin
}

Tools.Rope = {
	HoldTime = 0.8,
	DescendTime = 1.7, -- durée de la descente
	PromptDistance = 6,
}

-- Pièces scellées : culs-de-sac fermés par une porte en tôle soudée (pied-de-biche).
-- Jamais une pièce d'objectif, la chambre barricadée, une terrasse ni l'arrivée.
Tools.Sealed = {
	PerFloor = { 1, 1, 1, 1, 1 }, -- pièces scellées par étage (étage 1 = Réception)
	ItemsInside = 1, -- objets de butin posés dedans, en plus du coffre (2 avant l'audit éco du sprint 02)
	Rolls = 2, -- tirages de rareté par objet, on garde le meilleur (3 avant le sprint 02)
	RankBonus = 1, -- puis la rareté monte d'un cran : jamais de Commun derrière une porte scellée
	MaxRank = 5, -- rang maximal (5 = Legendary)
}

-- Coffres : un dans chaque pièce scellée, plus quelques-uns dans les culs-de-sac ouverts.
Tools.Chests = {
	ExtraPerFloor = { 0, 1, 1, 1, 1 }, -- coffres hors pièces scellées, par étage
	Items = 1, -- objets sortis d'un coffre (2 avant l'audit éco du sprint 02)
	Rolls = 2, -- tirages de rareté par objet, on garde le meilleur (3 avant le sprint 02)
	RankBonus = 1, -- puis la rareté monte d'un cran (sans dépasser Legendary...)
	MythicFromFloor = 5, -- ...sauf à partir de cet étage : Mythique possible dans les coffres
	MaxRankBelow = 5, -- rang maximal avant MythicFromFloor (5 = Legendary)
}

return Tools
