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
	Roof = 60, -- en plus : évasion par le toit (l'accomplissement prestigieux, sprint 02)
}

-- Courbe : les premiers niveaux tombent en 1 ou 2 parties (une partie rapporte environ
-- 80 XP en cas de mort rapide, 150 à 250 XP avec une sortie), puis ralentissent.
-- Besoin pour passer de L à L + 1 : First + Step·(L − 1) + Growth·(L − 1)², arrondi à 10,
-- plafonné à Cap. Niveaux 1 à 9 : 90, 150, 220, 310, 420, 540, 680, 830, 1000.
Progression.Curve = { First = 90, Step = 50, Growth = 8, Cap = 2500 }

-- Titres de récupérateur : le titre vaut à partir de son niveau.
Progression.Titles = {
	{ level = 1, name = "Terrien" },
	{ level = 2, name = "Mousse" },
	{ level = 6, name = "Matelot" },
	{ level = 10, name = "Quartier-maître" },
	{ level = 15, name = "Maître d'équipage" },
	{ level = 20, name = "Lieutenant" },
	{ level = 25, name = "Second" },
	{ level = 30, name = "Capitaine" },
}

function Progression.title(level: number): string
	local name = Progression.Titles[1].name
	for _, t in Progression.Titles do
		if level >= t.level then
			name = t.name
		end
	end
	return name
end

-- XP pour passer du niveau L au niveau L + 1
function Progression.need(level: number): number
	local c = Progression.Curve
	local k = level - 1
	local raw = c.First + c.Step * k + c.Growth * k * k
	return math.min(c.Cap, math.floor(raw / 10 + 0.5) * 10)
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

export type RunStats = { maxFloor: number, touched: number, seconds: number, extracted: boolean, roof: boolean? }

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
		if s.roof then
			table.insert(lines, { "Évasion par le toit", X.Roof })
		end
	end
	local total = 0
	for _, l in lines do
		total += l[2]
	end
	return { total = total, lines = lines }
end

return Progression
