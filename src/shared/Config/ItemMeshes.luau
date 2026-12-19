--!strict
-- Modèles 3D texturés du butin, générés pour ce jeu sur le compte principal du créateur
-- (ceux de l'ancien compte, devenus inaccessibles, ont été régénérés en décembre 2026).
-- size : plus grande dimension visée, en studs. Un objet absent d'ici garde son modèle
-- construit en pièces (ItemModels). Remplacer un modèle = changer ses deux ids.

export type MeshDef = { mesh: number, texture: number, size: number }

local ItemMeshes: { [string]: MeshDef } = {
	phone = { mesh = 89518100455670, texture = 122536847411922, size = 1.5 },
	duck = { mesh = 92708813737969, texture = 132719089777204, size = 1.6 },
	selfie_stick = { mesh = 107280377219025, texture = 122386639061327, size = 2 },
	whoopee = { mesh = 129783877929463, texture = 131702513855678, size = 1.7 },
	watch = { mesh = 72389954613891, texture = 125785048618472, size = 1.3 },
	rgb_headset = { mesh = 109764796238005, texture = 132376396021490, size = 1.8 },
	viral_plush = { mesh = 86967897618507, texture = 126897137816800, size = 1.8 },
	jewel = { mesh = 113609470974654, texture = 129832026644508, size = 1.5 },
	golden_toilet = { mesh = 137967471221023, texture = 104763630180085, size = 2.4 },
	diamond_shades = { mesh = 139555363790942, texture = 129281171721981, size = 1.4 },
	relic = { mesh = 91949870158416, texture = 126211895573953, size = 2 },
	energy_can = { mesh = 120360245275297, texture = 107421125477752, size = 1.6 },
	singing_fish = { mesh = 134850461371730, texture = 129686773536158, size = 1.9 },
	fuse = { mesh = 130533954990541, texture = 129978179716551, size = 1.3 },
	key = { mesh = 110197110774114, texture = 113790400912594, size = 1.5 },
	battery = { mesh = 125073728863489, texture = 131575353988424, size = 1.5 },
}

return ItemMeshes
