--!strict
-- Textures du décor (générées par tools/textures, téléversées sur le compte du créateur).
-- Les murs couvrent une hauteur fixe : room_wallpaper de 3,45 à 12,55 studs au-dessus du
-- sol (tuile de 6,4 studs), corridor_wall de 0 à 13 studs (tuile de 8 studs). La ligne de
-- crue y est peinte à FLOOD = 4,7 studs. Les moquettes et le plafond se répètent dans les
-- deux sens (tuile de 8 studs).

local function rbx(n: number): string
	return `rbxassetid://{n}`
end

local Textures = {
	FLOOD = 4.7,
	roomWallpaper = rbx(75427226649045),
	corridorWall = {
		rbx(139906713369698),
		rbx(134774935159622),
		rbx(113493728658278),
		rbx(88833481445363),
		rbx(80786329664188),
	},
	carpet = {
		rbx(124173603044840),
		rbx(136588312751592),
		rbx(136923213066592),
		rbx(129335580946000),
		rbx(99216821966444),
	},
	ceiling = rbx(97039214283698),
	mould = rbx(127059436504096), -- transparent, dense contre le bord gauche
	stain = rbx(128992447045158), -- auréole d'eau transparente
	silt = rbx(126641804429722), -- voile de boue transparent, raccordable
}

return Textures
