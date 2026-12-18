--!strict
-- Plan du village tropical de Récup & Fils (sprint 03A) : toutes les cotes en un seul endroit.
-- Repère absolu du jeu : X vers l'Est, Z vers le Nord (l'hôtel est au Nord, z 0..96, x 0..128).
-- Rectangles { x0, z0, x1, z1 }. Cotes PROPOSÉES (lot 1), à ajuster après les tests de circulation.
--
--   z -86   ................ navette 2 (proue au Nord, vers le palace)
--   z -98   ┌──┐ tête du ponton
--   z -112  N1 ═╡  ╞═ N3      navettes 1 et 3 de part et d'autre du ponton
--   z -126 ═════╧══╧══════  bord du quai (promenade en bois, 8 studs)
--   z -134  baignade │NETTOYAGE│ARCHE│COMPTOIR│ phare
--   z -160 ──────────┴─────────┼─────┼────────┴──────────
--   z -164  ▓▓ 5 propriétés ▓▓ │ PLACE 40×40 │ ▓▓ 5 propriétés ▓▓   (façades au Sud)
--   z -188  rue des Coquillages  (rose des    rue des Perles      (12 studs)
--   z -200  ▓▓ 5 propriétés ▓▓    vents)       ▓▓ 5 propriétés ▓▓   (façades au Nord)
--   z -224  ═══ allée Sud (12 studs) ═══════════════════════════
--   z -236            │ terrasse d'arrivée (surélevée) │
--   z -256  ~~~~~~~~~~~~~~ plage ~~~~~~~~~~~~~~~~~~~~~~~
--   allées extérieures en bois de 12 studs à l'Ouest (x -48..-36) et à l'Est (x 164..176)

local L = {}

L.Version = 8 -- attribut Version du modèle Port (doit valoir PORT_VERSION dans src/lobby/Port.luau)
L.Deck = 6.5 -- dessus du quai et des pavés
L.Water = 3 -- niveau de la mer au port (Building.Origin.Y + Tuning.Water.StartOffset)
L.CX = 64 -- axe du village, aligné sur le centre de l'hôtel

L.Land = { -48, -256, 176, -126 } -- terre ferme (quai compris), 224 × 130
L.Beach = { -84, -292, 212, -126 } -- plages tout autour (sauf au Nord)
L.Quay = { -48, -134, 176, -126 }
L.Pier = { 58, -126, 70, -98 }
L.Services = { -48, -160, 176, -134 }
L.Cleaning = { 20, -160, 50, -136 }
L.Shop = { 78, -160, 108, -136 }
L.Promenade = { 52, 76 } -- x0, x1 (24 studs), de la terrasse au ponton
L.Plaza = { 44, -214, 84, -174 }
L.WestAlley = { -36, -200, 44, -188 }
L.EastAlley = { 84, -200, 164, -188 }
L.SouthWalk = { -48, -236, 176, -224 }
L.WestWalk = { -48, -236, -36, -134 }
L.EastWalk = { 164, -236, 176, -134 }
L.Terrace = { 46, -256, 82, -236 }
L.TerraceRise = 2.5

-- Propriétés : 16 × 24, façade sur la rue. Rangée A : z -188..-164 (façade au Sud) ;
-- rangée B : z -224..-200 (façade au Nord).
L.PlotSize = Vector2.new(16, 24)
L.RowA = { zc = -176, front = -1 } -- front = direction Z de la façade
L.RowB = { zc = -212, front = 1 }
L.WestXs = { 36, 20, 4, -12, -28 } -- du plus proche de la place au plus éloigné
L.EastXs = { 92, 108, 124, 140, 156 }

-- Ordre d'attribution : 1 = le plus en vue depuis la place, puis on s'éloigne en alternant
-- Ouest / Est et rangée A / rangée B.
export type Plot = { index: number, cf: CFrame, quarter: string, street: string }
function L.plots(): { Plot }
	local out = {}
	for k = 1, 5 do
		for _, side in { "W", "E" } do
			for _, rowName in { "A", "B" } do
				local row = if rowName == "A" then L.RowA else L.RowB
				local x = if side == "W" then L.WestXs[k] else L.EastXs[k]
				local pos = Vector3.new(x, L.Deck, row.zc)
				-- LookVector = vers la rue (la façade)
				local cf = CFrame.lookAt(pos, pos + Vector3.new(0, 0, row.front))
				table.insert(out, {
					index = #out + 1,
					cf = cf,
					quarter = (if side == "W" then "Coquillages" else "Perles") .. (if rowName == "A" then " Nord" else " Sud"),
					street = if side == "W" then "Rue des Coquillages" else "Rue des Perles",
				})
			end
		end
	end
	return out
end

-- Navettes : poupe contre le ponton, proue vers le large. Le repère suit Boats (proue vers -Z
-- local, poupe à +9). BoardFrom = bord du ponton où arrive la passerelle.
export type Berth = { index: number, cf: CFrame, dock: Vector3 }
function L.berths(): { Berth }
	local function berth(i: number, stern: Vector3, bow: Vector3, dock: Vector3): Berth
		local center = stern + bow.Unit * 9
		return { index = i, cf = CFrame.lookAt(center, center + bow.Unit), dock = dock }
	end
	local w = L.Water
	return {
		berth(1, Vector3.new(55.5, w, -112), Vector3.new(-1, 0, 0), Vector3.new(58, L.Deck, -112)),
		berth(2, Vector3.new(64, w, -95.5), Vector3.new(0, 0, 1), Vector3.new(64, L.Deck, -98)),
		berth(3, Vector3.new(72.5, w, -112), Vector3.new(1, 0, 0), Vector3.new(70, L.Deck, -112)),
	}
end

L.Spawn = Vector3.new(64, 6.5 + 2.5, -247) -- sur la terrasse, regard vers le Nord
L.Return = Vector3.new(54, 6.5, -148) -- retour d'expédition : au pied du nettoyage
L.ReturnLook = Vector3.new(40, 6.5, -148)
L.MenuCamera = { from = Vector3.new(64, 34, -284), lookAt = Vector3.new(64, 30, 40) }

-- Couleurs de la direction artistique validée
L.C = {
	Lagoon = Color3.fromHex("32C9C4"),
	Ocean = Color3.fromHex("1689B8"),
	Sand = Color3.fromHex("F5DEB3"),
	Cream = Color3.fromHex("FFF4DC"),
	Buoy = Color3.fromHex("FF853D"),
	Coral = Color3.fromHex("F47768"),
	Green = Color3.fromHex("49A66B"),
	Wood = Color3.fromHex("A96C42"),
	Brass = Color3.fromHex("D9AA52"),
}

return L
