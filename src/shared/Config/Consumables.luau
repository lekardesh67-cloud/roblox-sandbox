--!strict
-- Objets de survie (lot 2). Ils ne vont pas dans le sac : ils ont leur ceinture,
-- avec une touche chacun. auto = utilisé tout seul au bon moment.

export type ConsumableDef = {
	id: string,
	name: string,
	hint: string,
	color: Color3,
	max: number, -- nombre maximum porté
	weight: number, -- fréquence d'apparition dans l'hôtel
	action: string?, -- nom de l'InputAction (nil = automatique)
	icon: string, -- icône de la ceinture (emoji en couleur, net à toute taille)
}

local Consumables = {}

Consumables.List = {
	{
		id = "lure_duck",
		name = "Canard leurre",
		hint = "Lance-le : il couine et attire le monstre",
		color = Color3.fromRGB(255, 214, 60),
		max = 3,
		weight = 3,
		action = "Lure",
		icon = "🦆",
	},
	{
		id = "flare",
		name = "Fusée rouge",
		hint = "Lance-la : le monstre n'ose pas approcher",
		color = Color3.fromRGB(255, 70, 55),
		max = 2,
		weight = 2,
		action = "Flare",
		icon = "🧨",
	},
	{
		id = "bandage",
		name = "Bandage",
		hint = "Soigne une blessure",
		color = Color3.fromRGB(235, 235, 230),
		max = 2,
		weight = 2,
		action = "Bandage",
		icon = "🩹",
	},
	{
		id = "air_can",
		name = "Mini bouteille d'air",
		icon = "🤿",
		hint = "Se déclenche toute seule quand tu manques d'air",
		color = Color3.fromRGB(90, 200, 255),
		max = 2,
		weight = 2,
	},
} :: { ConsumableDef }

function Consumables.get(id: string): ConsumableDef?
	for _, def in Consumables.List do
		if def.id == id then
			return def
		end
	end
	return nil
end

return Consumables
