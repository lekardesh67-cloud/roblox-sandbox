--!strict
-- Butin vivant (sprint 02, prototypes) : des trouvailles qui changent la façon de jouer.
-- Chaque comportement se coupe seul (Enabled) sans toucher au reste du jeu : le serveur
-- (server/LivingLoot.luau) ne fait rien pour un comportement désactivé.
-- Proposition de game design à valider en test, pas une décision (docs/DECISIONS.md).

local LivingLoot = {}

LivingLoot.Enabled = {
	singing_fish = true,
	golden_toilet = true,
	sunken_chest = true,
}

-- Poisson chantant : chante de temps en temps dans le sac, et le Groom l'entend.
-- Prévient avant de chanter ; « Chut ! » le calme un moment (nombre limité) ; on peut le lâcher.
LivingLoot.Fish = {
	Id = "singing_fish",
	FirstDelay = { 14, 20 }, -- secondes avant le premier chant après le ramassage
	Every = { 30, 45 }, -- puis entre deux chants
	Warn = 4, -- avertissement avant de chanter (secondes)
	Range = 75, -- portée du bruit pour le Groom (studs)
	ShushSeconds = 25, -- calme après un « Chut ! »
	ShushUses = 3, -- « Chut ! » par partie
	-- Vitrine du prototype : chance par partie de placer un poisson au 3e (sinon minFloor 4)
	ShowcaseChance = 0.35,
	ShowcaseFloor = 3,
}

-- Cuvette en or : lourde. Seul, on la porte lentement ; un coéquipier à côté aide à la
-- porter (on avance presque normalement) et touche une part à la sortie.
LivingLoot.Toilet = {
	Id = "golden_toilet",
	SoloSpeed = 0.62, -- multiplicateur de vitesse en la portant seul
	HelpedSpeed = 0.92, -- avec un coéquipier actif à moins de HelpRadius
	HelpRadius = 12,
	HelperShare = 0.15, -- part de sa valeur versée en crédits à chaque porteur qui a aidé
	HelperMinSeconds = 12, -- temps d'aide minimal pour toucher sa part
	ShowcaseChance = 0.25,
	ShowcaseFloor = 4,
}

-- Coffre englouti : rouillé et coincé tant qu'il est au sec, il se décolle sous l'eau.
-- L'eau qui monte devient une occasion : revenir plonger aux étages déjà inondés.
LivingLoot.SunkenChest = {
	PerRun = 1,
	Floors = { 1, 2 }, -- étages protégés de la noyade
	Depth = 1.5, -- l'eau doit recouvrir le coffre d'au moins autant (studs)
	OpenHold = 2.5,
	Items = 1,
	Rolls = 3,
	RankBonus = 1,
	MaxRank = 5, -- jusqu'à Légendaire
}

return LivingLoot
