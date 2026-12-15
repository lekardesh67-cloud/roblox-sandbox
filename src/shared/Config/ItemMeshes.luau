--!strict
-- Modèles 3D texturés du butin (générés pour ce jeu et publiés sur le compte du créateur).
-- size : plus grande dimension visée, en studs. Un objet absent d'ici garde son modèle
-- construit en pièces (ItemModels). Remplacer un modèle = changer ses deux ids.

export type MeshDef = { mesh: number, texture: number, size: number }

local ItemMeshes: { [string]: MeshDef } = {
	phone = { mesh = 115884189842260, texture = 71990857594884, size = 1.5 },
	duck = { mesh = 117008630618670, texture = 94957634628596, size = 1.6 },
	selfie_stick = { mesh = 82595696909182, texture = 102294058368233, size = 2 },
	whoopee = { mesh = 133051776199227, texture = 106834025775723, size = 1.7 },
	watch = { mesh = 129732055712062, texture = 108871861988631, size = 1.3 },
	rgb_headset = { mesh = 74750586802787, texture = 80337503147981, size = 1.8 },
	viral_plush = { mesh = 93459280444101, texture = 135824211258850, size = 1.8 },
	jewel = { mesh = 136882389758345, texture = 114963143496853, size = 1.5 },
	golden_toilet = { mesh = 103905820095129, texture = 78185813707165, size = 2.4 },
	diamond_shades = { mesh = 133642621786314, texture = 93461888111292, size = 1.4 },
	relic = { mesh = 80530823337515, texture = 95591286339592, size = 2 },
	energy_can = { mesh = 107254297885479, texture = 133887158220693, size = 1.6 },
	singing_fish = { mesh = 96758032813021, texture = 94167928987947, size = 1.9 },
	fuse = { mesh = 106850651234518, texture = 120042682199568, size = 1.3 },
	key = { mesh = 102308886787719, texture = 84452117326419, size = 1.5 },
	battery = { mesh = 139627457377356, texture = 127652055192761, size = 1.5 },
}

return ItemMeshes
