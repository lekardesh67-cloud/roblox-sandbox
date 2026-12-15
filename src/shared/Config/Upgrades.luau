--!strict
-- Améliorations permanentes vendues au Comptoir de Récup (crédits gagnés en jeu, pas de Robux).
-- Ajouter un niveau = ajouter une ligne dans levels. effect = valeur ajoutée par niveau.

export type UpgradeDef = {
	id: string,
	name: string,
	description: string,
	unit: string,
	effect: number,
	costs: { number }, -- coût du niveau 1, 2, 3...
	comingSoon: boolean?,
}

local Upgrades = {}

Upgrades.List = {
	{
		id = "bag",
		name = "Sac renforcé",
		description = "Une place de plus dans le sac.",
		unit = "place",
		effect = 1,
		costs = { 120, 300, 650 },
	},
	{
		id = "oxygen",
		name = "Bouteille d'air",
		description = "Plus de temps sous l'eau avant de suffoquer.",
		unit = "s d'air",
		effect = 4,
		costs = { 100, 250, 550 },
	},
	{
		id = "fins",
		name = "Palmes de récup",
		description = "Avance plus vite dans l'eau.",
		unit = "vitesse dans l'eau",
		effect = 2,
		costs = { 150, 400 },
	},
	{
		id = "sprint",
		name = "Baskets de sprint",
		description = "Sprinte plus longtemps avant d'être essoufflé.",
		unit = "s de sprint",
		effect = 1.5,
		costs = { 200, 450, 900 },
	},
	{
		id = "lure",
		name = "Canard leurre",
		description = "Pars en expédition avec un canard leurre de plus.",
		unit = "canard au départ",
		effect = 1,
		costs = { 150, 400 },
	},
} :: { UpgradeDef }

function Upgrades.get(id: string): UpgradeDef?
	for _, def in Upgrades.List do
		if def.id == id then
			return def
		end
	end
	return nil
end

return Upgrades
