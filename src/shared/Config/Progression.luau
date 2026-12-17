--!strict
-- Progression du compte : expérience de récupérateur gagnée à chaque partie, même en cas
-- d'échec (on perd le sac, jamais la progression). Le niveau débloque les améliorations
-- existantes du Comptoir (Upgrades.unlock).

local Progression = {}

-- XP d'une partie : étage atteint, objets touchés, temps survécu, bonus d'extraction.
Progression.Xp = {
	Base = 25, -- avoir tenté l'expédition
	PerFloor = 35, -- par étage gagné au-dessus du 1er
	PerItem = 8, -- par objet ramassé (butin, objets de survie, clé, fusible...)
	PerMinute = 12, -- temps survécu dans l'hôtel
	Extracted = 40, -- sorti vivant avec le sac
}

-- XP pour passer du niveau L au niveau L + 1
function Progression.need(level: number): number
	return 100 + 40 * (level - 1)
end

-- Niveau atteint avec xp au total, XP dans le niveau en cours, XP pour le suivant.
function Progression.level(xp: number): (number, number, number)
	local level = 1
	local rest = math.max(0, xp)
	while rest >= Progression.need(level) do
		rest -= Progression.need(level)
		level += 1
	end
	return level, rest, Progression.need(level)
end

export type RunStats = { maxFloor: number, touched: number, seconds: number, extracted: boolean }

-- Détail de l'XP d'une partie : { total, lines = { { label, xp } } }
function Progression.runXp(s: RunStats): { total: number, lines: { { any } } }
	local X = Progression.Xp
	local lines = {
		{ "Expédition", X.Base },
		{ `Étage {s.maxFloor} atteint`, X.PerFloor * math.max(0, s.maxFloor - 1) },
		{ `{s.touched} objet{if s.touched > 1 then "s" else ""} touché{if s.touched > 1 then "s" else ""}`, X.PerItem * s.touched },
		{ `{math.floor(s.seconds / 60)} min {math.floor(s.seconds % 60)} s survécu`, math.floor(X.PerMinute * s.seconds / 60) },
	}
	if s.extracted then
		table.insert(lines, { "Extraction réussie", X.Extracted })
	end
	local total = 0
	for _, l in lines do
		total += l[2]
	end
	return { total = total, lines = lines }
end

return Progression
