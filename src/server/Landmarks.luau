--!strict
-- Repères d'étage construits sur leur forme réelle (rectangle ou L, contre la façade).
--   1) allées : de chaque porte vers un point central (« moyeu »), 8 studs de large,
--      jamais encombrées (le Groom et les joueurs traversent toujours) ;
--   2) mobilier posé dans l'espace libre : contre un mur (dos au mur) ou en îlot,
--      sans chevaucher une allée, un autre meuble ni un mur ;
--   3) contenu selon le thème : hall de réception, mezzanine (passerelle au-dessus du
--      hall), spa, ruines, salle de bal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Decor = require(script.Parent:WaitForChild("Decor"))
local CenterRooms = require(script.Parent:WaitForChild("CenterRooms"))

local Landmarks = {}

local O = B.Origin
local CELL = 16
local COLS, ROWS = 8, 6

local WHITE = Color3.fromRGB(236, 234, 228)
local GOLD = Color3.fromRGB(190, 150, 70)
local BRASS = Color3.fromRGB(160, 122, 58)
local WOOD_DARK = Color3.fromRGB(70, 45, 32)
local GLASS = Color3.fromRGB(130, 170, 190)

type Rect = { number } -- x0, z0, x1, z1 (monde)

export type Door = { p: Vector3, n: Vector3, width: number, entrance: boolean? }

export type Info = {
	set: { [number]: boolean },
	cells: { { number } },
	bbox: Rect,
	doors: { Door },
	hub: Vector3,
	lanes: { Rect },
}

local function key(x: number, z: number): number
	return x * 16 + z
end

local function cellKeyAt(x: number, z: number): number?
	local cx = math.floor((x - O.X) / CELL)
	local cz = math.floor((z - O.Z) / CELL)
	if cx < 0 or cx >= COLS or cz < 0 or cz >= ROWS then
		return nil
	end
	return key(cx, cz)
end

local function insidePoint(info: Info, x: number, z: number): boolean
	local k = cellKeyAt(x, z)
	return k ~= nil and info.set[k] == true
end

-- Le rectangle est-il entièrement dans le repère ? (pas de 4 studs < taille d'une cellule)
local function rectInside(info: Info, r: Rect): boolean
	local nx = math.max(1, math.ceil((r[3] - r[1]) / 4))
	local nz = math.max(1, math.ceil((r[4] - r[2]) / 4))
	for i = 0, nx do
		local x = r[1] + (r[3] - r[1]) * i / nx
		for j = 0, nz do
			local z = r[2] + (r[4] - r[2]) * j / nz
			-- points de bord : on rentre d'un epsilon pour ne pas tomber sur la cellule voisine
			if not insidePoint(info, math.clamp(x, r[1] + 0.01, r[3] - 0.01), math.clamp(z, r[2] + 0.01, r[4] - 0.01)) then
				return false
			end
		end
	end
	return true
end

local function overlaps(a: Rect, b: Rect, gap: number): boolean
	return a[1] < b[3] + gap and b[1] < a[3] + gap and a[2] < b[4] + gap and b[2] < a[4] + gap
end

---------------------------------------------------------------------------
-- Analyse : cellules, portes, moyeu, allées
---------------------------------------------------------------------------

local function segRect(a: Vector3, b: Vector3, half: number, extStart: number, extEnd: number): Rect
	local d = b - a
	local len = d.Magnitude
	local dir = if len > 0 then d / len else Vector3.xAxis
	local s = a - dir * extStart
	local e = b + dir * extEnd
	return {
		math.min(s.X, e.X) - (if math.abs(dir.X) > 0.5 then 0 else half),
		math.min(s.Z, e.Z) - (if math.abs(dir.Z) > 0.5 then 0 else half),
		math.max(s.X, e.X) + (if math.abs(dir.X) > 0.5 then 0 else half),
		math.max(s.Z, e.Z) + (if math.abs(dir.Z) > 0.5 then 0 else half),
	}
end

-- Allée d'une porte vers le moyeu : plusieurs tracés en équerre possibles
local function route(info: Info, door: Door, hub: Vector3): { Rect }?
	local half = door.width / 2 + 0.2
	local p0 = door.p + door.n * 0.6
	local alongX = math.abs(door.n.X) > 0.5
	local options: { { Vector3 } } = {}
	-- 1) tout droit jusqu'à l'alignement, puis en travers vers le moyeu
	local p1 = if alongX then Vector3.new(hub.X, 0, p0.Z) else Vector3.new(p0.X, 0, hub.Z)
	table.insert(options, { p0, p1, hub })
	-- 2) on entre de 8 studs, on longe, puis on rejoint le moyeu
	local q1 = p0 + door.n * 8
	local q2 = if alongX then Vector3.new(q1.X, 0, hub.Z) else Vector3.new(hub.X, 0, q1.Z)
	table.insert(options, { p0, q1, q2, hub })
	for _, pts in options do
		local rects = {}
		local ok = true
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			if (b - a).Magnitude > 0.05 then
				local r = segRect(a, b, half, if k == 1 then 0 else half, half)
				if not rectInside(info, r) then
					ok = false
					break
				end
				table.insert(rects, r)
			end
		end
		if ok then
			return rects
		end
	end
	return nil
end

-- Analyse d'un repère du plan : doit donner le même résultat partout (aucun hasard).
function Landmarks.analyze(pf: any, floorIndex: number): Info?
	if not pf.landmark then
		return nil
	end
	local lm = pf.modules[pf.landmark]
	local set: { [number]: boolean } = {}
	local cells = lm.cells or {}
	local bx0, bz0, bx1, bz1 = math.huge, math.huge, -math.huge, -math.huge
	local sx, sz = 0, 0
	for _, c in cells do
		set[key(c[1], c[2])] = true
		bx0, bz0 = math.min(bx0, O.X + c[1] * CELL), math.min(bz0, O.Z + c[2] * CELL)
		bx1, bz1 = math.max(bx1, O.X + (c[1] + 1) * CELL), math.max(bz1, O.Z + (c[2] + 1) * CELL)
		sx += O.X + (c[1] + 0.5) * CELL
		sz += O.Z + (c[2] + 0.5) * CELL
	end
	local centroid = Vector3.new(sx / #cells, 0, sz / #cells)
	local doors: { Door } = {}
	for _, l in pf.links do
		if l.kind == "landmark" and l.door and l.ca and l.cb then
			local inC = if l.a == pf.landmark then l.ca else l.cb
			local outC = if l.a == pf.landmark then l.cb else l.ca
			local n = Vector3.new(inC[1] - outC[1], 0, inC[2] - outC[2])
			table.insert(doors, { p = Vector3.new(O.X + l.door.x, 0, O.Z + l.door.z), n = n, width = l.door.width })
		end
	end
	if floorIndex == 1 then
		-- Porte d'entrée de l'hôtel, façade Sud
		table.insert(doors, { p = Vector3.new(O.X + 64, 0, O.Z), n = Vector3.new(0, 0, 1), width = 10, entrance = true })
	end
	local info: Info = { set = set, cells = cells, bbox = { bx0, bz0, bx1, bz1 }, doors = doors, hub = centroid, lanes = {} }
	-- Moyeux possibles : centres de cellules et coins intérieurs, du plus central au moins central
	local hubs = {}
	for _, c in cells do
		table.insert(hubs, Vector3.new(O.X + (c[1] + 0.5) * CELL, 0, O.Z + (c[2] + 0.5) * CELL))
		local vx, vz = O.X + (c[1] + 1) * CELL, O.Z + (c[2] + 1) * CELL
		if set[key(c[1] + 1, c[2])] and set[key(c[1], c[2] + 1)] and set[key(c[1] + 1, c[2] + 1)] then
			table.insert(hubs, Vector3.new(vx, 0, vz))
		end
	end
	table.sort(hubs, function(p, q)
		return (p - centroid).Magnitude < (q - centroid).Magnitude
	end)
	for _, hub in hubs do
		local lanes = {}
		local ok = true
		for _, d in doors do
			local r = route(info, d, hub)
			if not r then
				ok = false
				break
			end
			for _, rr in r do
				table.insert(lanes, rr)
			end
		end
		if ok then
			info.hub = hub
			info.lanes = lanes
			return info
		end
	end
	-- Repli (ne devrait pas arriver) : moyeu au centre de la cellule la plus centrale
	info.hub = hubs[1]
	return info
end

---------------------------------------------------------------------------
-- Pose du mobilier
---------------------------------------------------------------------------

export type Placer = {
	info: Info,
	occupied: { Rect },
	nLanes: number,
	rng: Random,
	y: number,
}

local function newPlacer(info: Info, rng: Random, y: number): Placer
	local occ = {}
	for _, r in info.lanes do
		table.insert(occ, r)
	end
	return { info = info, occupied = occ, rng = rng, y = y, nLanes = #occ }
end

-- Cherche une place pour un objet w × d (w de gauche à droite, d d'avant en arrière).
-- wall = true : dos contre un mur plein (ni porte ni allée). Renvoie le CFrame au sol,
-- LookVector = face avant de l'objet.
local function place(pl: Placer, w: number, d: number, wall: boolean?, gap: number?): CFrame?
	local info, rng = pl.info, pl.rng
	local margin = 0.8 -- distance aux murs (doublage compris)
	local g = gap or 1.2
	local cands = {}
	local bb = info.bbox
	for x = bb[1] + 2, bb[3] - 2, 2 do
		for z = bb[2] + 2, bb[4] - 2, 2 do
			table.insert(cands, x)
			table.insert(cands, z)
		end
	end
	local n = #cands // 2
	local order = table.create(n * 4)
	for k = 1, n * 4 do
		order[k] = k
	end
	for k = #order, 2, -1 do
		local j = rng:NextInteger(1, k)
		order[k], order[j] = order[j], order[k]
	end
	local looks = { Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0) }
	for _, idx in order do
		local ci = (idx - 1) // 4 + 1
		local look = looks[(idx - 1) % 4 + 1]
		local px, pz = cands[ci * 2 - 1], cands[ci * 2]
		local sideways = math.abs(look.X) > 0.5
		local ex, ez = if sideways then d else w, if sideways then w else d
		local mm = margin
		if wall then
			-- on colle le dos de l'objet au mur le plus proche derrière lui
			local back = -look
			local reach = (if sideways then ex else ez) / 2
			-- distance du centre au mur : on cherche la première sortie du repère derrière l'objet
			if not insidePoint(info, px, pz) then
				continue
			end
			-- on avance par cellule (16) jusqu'à sortir du repère, puis on prend la ligne
			-- de grille exacte franchie : le mur
			local dist = nil
			for k = 1, 3 do
				local t = k * CELL
				local qx, qz = px + back.X * t, pz + back.Z * t
				if not insidePoint(info, qx, qz) then
					-- coordonnée de la ligne de grille entre la dernière cellule intérieure et celle-ci
					local axisX = math.abs(back.X) > 0.5
					local c = if axisX then px + back.X * (t - CELL) else pz + back.Z * (t - CELL)
					local o = if axisX then O.X else O.Z
					local sgn = if axisX then back.X else back.Z
					-- un pas d'exactement une cellule ne franchit qu'une ligne : le bord de la
					-- cellule de départ du pas, du côté où l'on avance
					local cellIdx = math.floor((c - o) / CELL)
					local line = if sgn > 0 then o + (cellIdx + 1) * CELL else o + cellIdx * CELL
					dist = math.abs(line - (if axisX then px else pz))
					break
				end
			end
			if not dist then
				continue
			end
			-- mur de façade : doublage plus épais
			if not cellKeyAt(px + back.X * (dist + 0.5), pz + back.Z * (dist + 0.5)) then
				mm = 1.45
			end
			-- recale le centre pour que le dos soit à `mm` du mur
			local shift = dist - reach - mm
			px += back.X * shift
			pz += back.Z * shift
		end
		local r = { px - ex / 2, pz - ez / 2, px + ex / 2, pz + ez / 2 }
		if not rectInside(info, { r[1] - margin + 0.05, r[2] - margin + 0.05, r[3] + margin - 0.05, r[4] + margin - 0.05 }) then
			continue
		end
		-- façade : on reste hors de son doublage
		if r[1] < O.X + 1.4 or r[2] < O.Z + 1.4 or r[3] > O.X + COLS * CELL - 1.4 or r[4] > O.Z + ROWS * CELL - 1.4 then
			continue
		end
		if wall then
			-- tout le dos doit toucher un mur plein (pas une ouverture vers un couloir)
			local back = -look
			local across = Vector3.new(back.Z, 0, -back.X)
			local half = (if sideways then ez else ex) / 2
			local depth = (if sideways then ex else ez) / 2
			local okWall = true
			for t = -half, half, math.max(1, half / 3) do
				local bx = px + back.X * (depth + mm + 0.6) + across.X * t
				local bz = pz + back.Z * (depth + mm + 0.6) + across.Z * t
				if insidePoint(info, bx, bz) then
					okWall = false
					break
				end
			end
			if not okWall then
				continue
			end
		end
		local clash = false
		for oi, o in pl.occupied do
			if overlaps(r, o, if oi <= pl.nLanes then 0.4 else g) then
				clash = true
				break
			end
		end
		if clash then
			continue
		end
		table.insert(pl.occupied, r)
		return CFrame.lookAt(Vector3.new(px, pl.y, pz), Vector3.new(px + look.X, pl.y, pz + look.Z))
	end
	return nil
end

-- Réserve une zone (objet posé à la main, au moyeu par exemple)
local function reserve(pl: Placer, r: Rect)
	table.insert(pl.occupied, r)
end

-- Points répartis : centres de cellules, du plus éloigné des déjà choisis au suivant
local function spread(info: Info, count: number, first: Vector3?): { Vector3 }
	local pts = {}
	for _, c in info.cells do
		table.insert(pts, Vector3.new(O.X + (c[1] + 0.5) * CELL, 0, O.Z + (c[2] + 0.5) * CELL))
	end
	local chosen: { Vector3 } = {}
	if first then
		table.insert(chosen, first)
	end
	while #chosen < count and #pts > 0 do
		local best, bestD, bestI = nil, -math.huge, 0
		for i, p in pts do
			local dmin = math.huge
			for _, c in chosen do
				dmin = math.min(dmin, (p - c).Magnitude)
			end
			if #chosen == 0 then
				dmin = -(p - info.hub).Magnitude
			end
			if dmin > bestD then
				best, bestD, bestI = p, dmin, i
			end
		end
		if bestI == 0 then
			break
		end
		table.insert(chosen, best :: Vector3)
		table.remove(pts, bestI)
	end
	return chosen
end

-- Sol du repère, en bandes par rangée de cellules
local function floorFinish(parent: Instance, info: Info, y: number, h: number, props: { [string]: any })
	local rows: { [number]: { number } } = {}
	for _, c in info.cells do
		rows[c[2]] = rows[c[2]] or {}
		table.insert(rows[c[2]], c[1])
	end
	for z, xs in rows do
		table.sort(xs)
		local s = xs[1]
		for k = 1, #xs do
			if k == #xs or xs[k + 1] ~= xs[k] + 1 then
				Geo.box(parent, "LandmarkFloor", Vector3.new(O.X + s * CELL, y, O.Z + z * CELL), Vector3.new(O.X + (xs[k] + 1) * CELL, y + h, O.Z + (z + 1) * CELL), props)
				if k < #xs then
					s = xs[k + 1]
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Doublage intérieur des murs (matière du thème), portes et fenêtres comprises
---------------------------------------------------------------------------

local SIDES = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }

local function lining(parent: Instance, info: Info, y: number, top: number, style: any, facadeOpenings: (string) -> { any })
	for _, c in info.cells do
		for side, d in SIDES do
			local nx, nz = c[1] + d[1], c[2] + d[2]
			if info.set[key(nx, nz)] then
				continue
			end
			local facade = nx < 0 or nx >= COLS or nz < 0 or nz >= ROWS
			local inset = (if facade then 1.0 else 0.5) + 0.1
			local axis = if d[1] == 0 then "X" else "Z"
			-- ligne du mur
			local fixed = if axis == "X" then O.Z + (c[2] + (if d[2] > 0 then 1 else 0)) * CELL - d[2] * inset else O.X + (c[1] + (if d[1] > 0 then 1 else 0)) * CELL - d[1] * inset
			local from = if axis == "X" then O.X + c[1] * CELL else O.Z + c[2] * CELL
			local to = from + CELL
			-- extrémités : coin rentrant (L) → on prolonge pour fermer l'angle
			local t = if axis == "X" then { 1, 0 } else { 0, 1 }
			for _, sgn in { -1, 1 } do
				local ax, az = c[1] + t[1] * sgn, c[2] + t[2] * sgn
				if info.set[key(ax, az)] and info.set[key(ax + d[1], az + d[2])] then
					if sgn < 0 then
						from -= inset + 0.1
					else
						to += inset + 0.1
					end
				end
			end
			local openings = {}
			for _, door in info.doors do
				local dFixed = if axis == "X" then door.p.Z else door.p.X
				local lineFixed = fixed + (if axis == "X" then d[2] else d[1]) * inset
				local along = if axis == "X" then door.p.X else door.p.Z
				if math.abs(dFixed - lineFixed) < 0.05 and along > from and along < to then
					table.insert(openings, { a = along - door.width / 2, b = along + door.width / 2, bottom = y, top = y + B.DoorHeight + (if door.entrance then 1 else 1) })
				end
			end
			if facade then
				for _, o in facadeOpenings(side) do
					table.insert(openings, o)
				end
			end
			Geo.wall(parent, axis, fixed, from, to, y, top, 0.2, openings, style.upper, style.lower, 3.2)
		end
	end
end

---------------------------------------------------------------------------
-- Objets
---------------------------------------------------------------------------

local function ceilingLight(parent: Instance, pos: Vector3, color: Color3, brightness: number, range: number, flicker: boolean?): BasePart
	-- couleur, intensité et portée : la règle du plafonnier (Config/Lights) l'emporte
	local p = Geo.cylinder(parent, "CenterLight", pos, 1.2, 0.3, { CanCollide = false })
	Geo.fixture(p, "plafonnier", nil, flicker == true)
	return p
end

local function worldRect(cf: CFrame, w: number, d: number): Rect
	local look = cf.LookVector
	local sideways = math.abs(look.X) > 0.5
	local ex, ez = if sideways then d else w, if sideways then w else d
	local p = cf.Position
	return { p.X - ex / 2, p.Z - ez / 2, p.X + ex / 2, p.Z + ez / 2 }
end

-- Spa --------------------------------------------------------------------

local function pool(parent: Instance, r: Rect, y: number): { Vector3 }
	local x0, z0, x1, z1 = r[1] + 0.8, r[2] + 0.8, r[3] - 0.8, r[4] - 0.8
	local rim = { Color = WHITE, Material = Enum.Material.Marble }
	local h = 1.1
	Geo.box(parent, "PoolBottom", Vector3.new(x0, y, z0), Vector3.new(x1, y + 0.1, z1), { Color = Color3.fromRGB(40, 150, 170), Material = Enum.Material.Marble })
	Geo.box(parent, "PoolRim", Vector3.new(x0 - 0.8, y, z0 - 0.8), Vector3.new(x1 + 0.8, y + h, z0), rim)
	Geo.box(parent, "PoolRim", Vector3.new(x0 - 0.8, y, z1), Vector3.new(x1 + 0.8, y + h, z1 + 0.8), rim)
	Geo.box(parent, "PoolRim", Vector3.new(x0 - 0.8, y, z0), Vector3.new(x0, y + h, z1), rim)
	Geo.box(parent, "PoolRim", Vector3.new(x1, y, z0), Vector3.new(x1 + 0.8, y + h, z1), rim)
	local water = Geo.box(parent, "PoolWater", Vector3.new(x0, y + 0.1, z0), Vector3.new(x1, y + 0.8, z1), {
		Color = Color3.fromRGB(60, 170, 190),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false,
	}) :: Part
	Geo.light(water, Color3.fromRGB(80, 220, 255), 1.2, 12)
	return { Vector3.new(x0 + 1.5, y + h + 0.8, z0 - 0.4) }
end

local function lounger(parent: Instance, cf: CFrame)
	Geo.part(parent, "LoungerFrame", Vector3.new(2.4, 0.3, 6), cf * CFrame.new(0, 0.9, 0), { Color = WHITE })
	Geo.part(parent, "LoungerBack", Vector3.new(2.4, 0.3, 2.6), cf * CFrame.new(0, 1.6, 2.6) * CFrame.Angles(math.rad(-40), 0, 0), { Color = WHITE })
	Geo.part(parent, "Towel", Vector3.new(2, 0.1, 4), cf * CFrame.new(0, 1.1, -0.5), { Color = Color3.fromRGB(60, 160, 170), Material = Enum.Material.Fabric })
	for _, dz in { -2.6, 2.4 } do
		Geo.part(parent, "LoungerLeg", Vector3.new(2.2, 0.8, 0.3), cf * CFrame.new(0, 0.4, dz), { Color = Color3.fromRGB(180, 180, 185), Material = Enum.Material.Metal })
	end
end

local function palm(parent: Instance, p: Vector3, toward: Vector3)
	Geo.cylinder(parent, "Pot", p + Vector3.new(0, 1, 0), 1.2, 2, { Color = WHITE, Material = Enum.Material.Marble })
	Geo.cylinder(parent, "Soil", p + Vector3.new(0, 1.98, 0), 1.05, 0.1, { Color = Color3.fromRGB(60, 42, 30), Material = Enum.Material.Ground })
	Geo.box(parent, "Trunk", p + Vector3.new(-0.3, 2, -0.3), p + Vector3.new(0.3, 7, 0.3), { Color = Color3.fromRGB(120, 90, 60), Material = Enum.Material.Wood })
	local top = p + Vector3.new(0, 7.1, 0)
	local dir0 = (toward - p) * Vector3.new(1, 0, 1)
	dir0 = if dir0.Magnitude > 0.1 then dir0.Unit else Vector3.zAxis
	for k = -2, 2 do
		local dir = CFrame.Angles(0, math.rad(k * 30), 0):VectorToWorldSpace(dir0)
		Geo.part(parent, "Frond", Vector3.new(0.7, 0.15, 3.6), CFrame.lookAt(top, top + dir) * CFrame.Angles(math.rad(if k == 0 then -12 else -24), 0, 0) * CFrame.new(0, 0, -1.7), {
			Color = Color3.fromRGB(50, 130, 65),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
	end
end

local function buildSpa(parent: Instance, info: Info, pl: Placer, y: number, height: number, rng: Random, spot: (Vector3) -> ())
	local fy = y + 0.08
	floorFinish(parent, info, y, 0.08, { Color = Color3.fromRGB(165, 178, 178), Material = Enum.Material.Marble })
	-- Grand bassin d'abord ; le second viendra s'il reste de la place après le reste
	for k, size in { { 16, 10 } } do
		local cf = place(pl, size[1], size[2], false, 2)
		if cf then
			for _, s in pool(parent, worldRect(cf, size[1], size[2]), fy) do
				spot(s)
			end
		elseif k == 1 then
			local cf2 = place(pl, 10, 8, false, 2)
			if cf2 then
				for _, s in pool(parent, worldRect(cf2, 10, 8), fy) do
					spot(s)
				end
			end
		end
	end
	-- Sauna contre un mur, porte face à la pièce
	local sauna = place(pl, 11, 9, true)
	if sauna then
		local wood = { Color = Color3.fromRGB(170, 120, 75), Material = Enum.Material.WoodPlanks }
		local function sp(name: string, size: Vector3, off: Vector3)
			Geo.part(parent, name, size, sauna * CFrame.new(off), wood)
		end
		sp("SaunaWall", Vector3.new(11, 8, 0.5), Vector3.new(0, fy - y + 4, 4.25)) -- fond
		sp("SaunaWall", Vector3.new(0.5, 8, 9), Vector3.new(-5.25, fy - y + 4, 0))
		sp("SaunaWall", Vector3.new(0.5, 8, 9), Vector3.new(5.25, fy - y + 4, 0))
		sp("SaunaWall", Vector3.new(6.5, 8, 0.5), Vector3.new(2.25, fy - y + 4, -4.25)) -- façade, porte à gauche
		sp("SaunaRoof", Vector3.new(11, 0.5, 9), Vector3.new(0, fy - y + 8.25, 0))
		sp("SaunaBench", Vector3.new(10, 1.6, 2.5), Vector3.new(0, fy - y + 0.8, 2.75))
		local stove = Geo.part(parent, "SaunaStove", Vector3.new(1.9, 1.6, 2), sauna * CFrame.new(3.8, fy - y + 0.8, -2.6), { Color = Color3.fromRGB(60, 60, 64), Material = Enum.Material.Slate })
		Geo.light(stove, Color3.fromRGB(255, 120, 60), 1.8, 10)
		Geo.plate(parent, "SaunaSign", (sauna * CFrame.new(2.2, fy - y + 6.5, -4.6)).Position, sauna.LookVector, Vector2.new(4, 1), "SAUNA 90°", Color3.fromRGB(255, 170, 90), Color3.fromRGB(110, 70, 40))
		spot((sauna * CFrame.new(-1, fy - y + 2.4, 2.6)).Position)
	end
	-- Bar à jus
	local bar = place(pl, 10, 3.4, true)
	if bar then
		Geo.part(parent, "JuiceBar", Vector3.new(10, 3.4, 2.5), bar * CFrame.new(0, fy - y + 1.7, 0.4), { Color = Color3.fromRGB(240, 240, 235), Material = Enum.Material.Marble })
		Geo.part(parent, "JuiceBarTop", Vector3.new(10.6, 0.3, 3.1), bar * CFrame.new(0, fy - y + 3.55, 0.4), { Color = Color3.fromRGB(60, 150, 150), Material = Enum.Material.Marble })
		for k = 0, 3 do
			local fruit = ({ Color3.fromRGB(255, 160, 40), Color3.fromRGB(120, 220, 60), Color3.fromRGB(240, 70, 90), Color3.fromRGB(255, 230, 60) })[k + 1]
			Geo.ball(parent, "Fruit", (bar * CFrame.new(-3 + k * 1.2, fy - y + 4.1, 0.6)).Position, 0.8, { Color = fruit })
		end
		spot((bar * CFrame.new(3, fy - y + 4.3, 0.4)).Position)
	end
	-- Transats
	for _ = 1, 5 do
		local cf = place(pl, 3, 6.6, rng:NextNumber() < 0.5)
		if cf then
			lounger(parent, cf * CFrame.new(0, fy - y, 0))
		end
	end
	-- Second bassin, plus petit, s'il reste de la place
	local pool2 = place(pl, 12, 8, false, 1.5)
	if pool2 then
		for _, s in pool(parent, worldRect(pool2, 12, 8), fy) do
			spot(s)
		end
	end
	-- Palmiers en pot
	for _ = 1, 3 do
		local cf = place(pl, 3, 3, true, 0.8)
		if cf then
			palm(parent, cf.Position + Vector3.new(0, fy - y, 0), info.hub)
		end
	end
	-- Plafonniers
	for k, p in spread(info, math.min(3, #info.cells), info.hub) do
		ceilingLight(parent, Vector3.new(p.X, y + height - 0.2, p.Z), Color3.fromRGB(150, 230, 255), 0.8, 20, k > 1 and rng:NextNumber() < 0.4)
	end
end

-- Ruines -----------------------------------------------------------------

local function rubble(parent: Instance, center: Vector3, radius: number, rng: Random)
	for _ = 1, math.floor(radius * 2.2) do
		local off = Vector3.new(rng:NextNumber(-radius, radius), 0, rng:NextNumber(-radius, radius))
		local s = rng:NextNumber(1.2, 3.2)
		local p = Geo.part(parent, "Rubble", Vector3.new(s, s * 0.7, s * 1.1), CFrame.new(center + off + Vector3.new(0, s * 0.25, 0)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)), {
			Color = Color3.fromRGB(130, 125, 120):Lerp(Color3.fromRGB(90, 85, 80), rng:NextNumber()),
			Material = Enum.Material.Slate,
		})
		if rng:NextNumber() < 0.5 then
			p.Shape = Enum.PartType.Ball
		end
	end
end

local function buildRuins(parent: Instance, info: Info, pl: Placer, y: number, height: number, rng: Random, spot: (Vector3) -> ())
	local fy = y + 0.08
	floorFinish(parent, info, y, 0.08, { Color = Color3.fromRGB(105, 98, 92), Material = Enum.Material.Concrete })
	-- Dalles de plafond tombées en biais
	for _ = 1, math.clamp(#info.cells // 2, 2, 4) do
		local cf = place(pl, 11, 7, false, 1.5)
		if cf then
			local tilt = math.rad(if rng:NextNumber() < 0.5 then 22 else -22)
			Geo.part(parent, "FallenSlab", Vector3.new(9, 1, 5.5), cf * CFrame.new(0, fy - y + 9 / 2 * math.sin(math.abs(tilt)) + 0.4, 0) * CFrame.Angles(0, 0, tilt), {
				Color = Color3.fromRGB(125, 120, 114),
				Material = Enum.Material.Concrete,
			})
			for _ = 1, 4 do
				Geo.part(parent, "Rebar", Vector3.new(0.15, rng:NextNumber(2, 4), 0.15), cf * CFrame.new(rng:NextNumber(-3.5, 3.5), fy - y + rng:NextNumber(2, 5), rng:NextNumber(-2, 2)) * CFrame.Angles(rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-0.8, 0.8)), {
					Color = Color3.fromRGB(110, 60, 40),
					Material = Enum.Material.CorrodedMetal,
					CanCollide = false,
				})
			end
			spot((cf * CFrame.new(-4.5, fy - y + 0.8, -2.6)).Position)
		end
	end
	-- Tas de gravats et meubles renversés
	for _ = 1, 4 do
		local cf = place(pl, 6, 6, rng:NextNumber() < 0.6, 1)
		if cf then
			rubble(parent, cf.Position + Vector3.new(0, fy - y, 0), 2.3, rng)
		end
	end
	for _ = 1, 3 do
		local cf = place(pl, 5, 3.4, false, 1)
		if cf then
			Geo.part(parent, "OverturnedTable", Vector3.new(5, 0.4, 3), cf * CFrame.new(0, fy - y + 1.4, 0) * CFrame.Angles(math.rad(70), 0, 0), {
				Color = Color3.fromRGB(90, 60, 45),
				Material = Enum.Material.Wood,
			})
			spot((cf * CFrame.new(1.2, fy - y + 0.8, 1.6)).Position)
		end
	end
	-- Plafond crevé au-dessus du moyeu : poutre pendante et câbles électriques
	local hub = info.hub
	Geo.part(parent, "HangingBeam", Vector3.new(1.2, 1.2, 14), CFrame.new(hub.X + 3, y + height - 4, hub.Z) * CFrame.Angles(math.rad(25), 0, 0), {
		Color = Color3.fromRGB(80, 70, 65),
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	for k = 0, 2 do
		local spark = Geo.part(parent, "LiveWire", Vector3.new(0.12, 4, 0.12), CFrame.new(hub.X - 4 + k * 4, y + height - 2.2, hub.Z + 3) * CFrame.Angles(0, 0, math.rad(15)), {
			Color = Color3.fromRGB(255, 200, 80),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local fx = Instance.new("Sparkles")
		fx.SparkleColor = Color3.fromRGB(255, 210, 120)
		fx.Parent = spark
		spark:AddTag("Flicker")
	end
	-- Poussière en suspension
	local bb = info.bbox
	local dust = Geo.part(parent, "DustEmitter", Vector3.new(bb[3] - bb[1], 1, bb[4] - bb[2]), CFrame.new((bb[1] + bb[3]) / 2, y + height - 1, (bb[2] + bb[4]) / 2), { Transparency = 1, CanCollide = false, CanQuery = false })
	local e = Instance.new("ParticleEmitter")
	e.Rate = 6 * #info.cells
	e.Lifetime = NumberRange.new(6, 9)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Size = NumberSequence.new(0.25)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(200, 190, 175))
	e.Parent = dust
	-- Blocs de secours sur batterie
	for _, p in spread(info, math.min(4, #info.cells)) do
		local lamp = Geo.box(parent, "EmergencyLight", Vector3.new(p.X - 0.6, y + height - 2.2, p.Z - 0.3), Vector3.new(p.X + 0.6, y + height - 1.6, p.Z + 0.3), {
			CanCollide = false,
		}) :: Part
		Geo.fixture(lamp, "secours", rng)
	end
end

-- Salle de bal --------------------------------------------------------------

local function roundTable(parent: Instance, pos: Vector3, rng: Random)
	Geo.cylinder(parent, "TableCloth", pos + Vector3.new(0, 1.5, 0), 2.6, 3, { Color = WHITE, Material = Enum.Material.Fabric })
	Geo.cylinder(parent, "TableTop", pos + Vector3.new(0, 3.05, 0), 2.7, 0.15, { Color = WHITE, Material = Enum.Material.Fabric })
	local candle = Geo.cylinder(parent, "Candle", pos + Vector3.new(0, 3.6, 0), 0.15, 0.9, { Color = Color3.fromRGB(255, 240, 210), Material = Enum.Material.Neon, CanCollide = false })
	if rng:NextNumber() < 0.5 then
		Geo.light(candle, Color3.fromRGB(255, 190, 120), 1.2, 9)
		if rng:NextNumber() < 0.4 then
			candle:AddTag("Flicker")
		end
	end
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local cp = pos + Vector3.new(math.cos(ang) * 3.8, 0, math.sin(ang) * 3.8)
		local cf = CFrame.lookAt(cp, pos) * CFrame.Angles(0, 0, if rng:NextNumber() < 0.15 then math.rad(80) else 0)
		Geo.part(parent, "ChairSeat", Vector3.new(1.6, 0.3, 1.6), cf * CFrame.new(0, 1.6, 0), { Color = GOLD, Material = Enum.Material.Metal })
		Geo.part(parent, "ChairBack", Vector3.new(1.6, 2.2, 0.25), cf * CFrame.new(0, 2.8, 0.7), { Color = Color3.fromRGB(120, 30, 50), Material = Enum.Material.Fabric })
	end
end

local function buildBallroom(parent: Instance, info: Info, pl: Placer, y: number, height: number, rng: Random, spot: (Vector3) -> ())
	local fy = y + 0.08
	floorFinish(parent, info, y, 0.08, { Color = Color3.fromRGB(150, 100, 60), Material = Enum.Material.WoodPlanks })
	-- Piste de danse en damier autour du moyeu (posée au sol : les allées la traversent)
	local hub = info.hub
	for i = -3, 2 do
		for j = -2, 1 do
			local x0, z0 = hub.X + i * 3, hub.Z + j * 3
			if rectInside(info, { x0 - 0.9, z0 - 0.9, x0 + 3.9, z0 + 3.9 }) then
				Geo.box(parent, "DanceTile", Vector3.new(x0, fy - 0.04, z0), Vector3.new(x0 + 3, fy + 0.1, z0 + 3), {
					Color = if (i + j) % 2 == 0 then Color3.fromRGB(30, 28, 35) else Color3.fromRGB(235, 225, 200),
					Material = Enum.Material.Marble,
				})
			end
		end
	end
	reserve(pl, { hub.X - 9, hub.Z - 6, hub.X + 9, hub.Z + 6 })
	-- Scène contre un mur : rideau au fond, piano à queue, micro
	local stage = place(pl, 14, 10, true)
	if stage then
		local wood = { Color = Color3.fromRGB(60, 35, 25), Material = Enum.Material.Wood }
		Geo.part(parent, "Stage", Vector3.new(14, 1.8, 9), stage * CFrame.new(0, fy - y + 0.9, 0.5), wood)
		Geo.part(parent, "StageStep", Vector3.new(5, 0.9, 1.4), stage * CFrame.new(-4, fy - y + 0.45, -4.7), wood)
		Geo.part(parent, "Curtain", Vector3.new(14, height - 2.6, 0.8), stage * CFrame.new(0, fy - y + 1.8 + (height - 2.6) / 2, 4.6), { Color = Color3.fromRGB(140, 20, 35), Material = Enum.Material.Fabric })
		-- piano de profil, clavier tourné vers le côté de la scène
		Decor.grandPiano(parent, stage * CFrame.new(-2.5, fy - y + 1.8, -0.5) * CFrame.Angles(0, math.rad(90), 0))
		Geo.part(parent, "Microphone", Vector3.new(0.2, 4.7, 0.2), stage * CFrame.new(4, fy - y + 1.8 + 2.35, -2.5), { Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal })
		local spotlight = Geo.part(parent, "StageLight", Vector3.new(1, 0.6, 1), stage * CFrame.new(1, height - 0.7, -1), { Color = Color3.fromRGB(255, 220, 170), Material = Enum.Material.Neon, CanCollide = false })
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Angle = 50
		sl.Range = 20
		sl.Brightness = 2
		sl.Color = Color3.fromRGB(255, 200, 150)
		sl.Parent = spotlight
		spot((stage * CFrame.new(-2.5, fy - y + 4.4, -2.9)).Position)
		spot((stage * CFrame.new(4.5, fy - y + 2.6, 2.5)).Position)
	end
	-- Bar à champagne
	local bar = place(pl, 12, 2.6, true)
	if bar then
		Geo.part(parent, "ChampagneBar", Vector3.new(12, 3.6, 2), bar * CFrame.new(0, fy - y + 1.8, 0.3), { Color = Color3.fromRGB(40, 25, 20), Material = Enum.Material.Wood })
		for k = 0, 4 do
			Geo.cylinder(parent, "Bottle", (bar * CFrame.new(-4 + k * 2, fy - y + 4.4, 0.3)).Position, 0.3, 1.6, { Color = Color3.fromRGB(30, 80, 40), Material = Enum.Material.Glass })
		end
		spot((bar * CFrame.new(5, fy - y + 4.5, 0.3)).Position)
	end
	-- Tables rondes
	local tables = 0
	for _ = 1, 6 do
		local cf = place(pl, 9.5, 9.5, false, 0.6)
		if cf then
			tables += 1
			roundTable(parent, cf.Position + Vector3.new(0, fy - y, 0), rng)
			if tables <= 3 then
				spot(cf.Position + Vector3.new(0.8, fy - y + 3.9, 0.6))
			end
		end
	end
	-- Lustre au-dessus de la piste, appliques dorées
	Decor.chandelier(parent, Vector3.new(hub.X, y + height - 6.5, hub.Z))
	for _, p in spread(info, math.min(3, #info.cells)) do
		ceilingLight(parent, Vector3.new(p.X, y + height - 0.2, p.Z), Color3.fromRGB(255, 205, 150), 0.6, 18, rng:NextNumber() < 0.3)
	end
end

-- Hall de réception -----------------------------------------------------------

local function buildHall(parent: Instance, info: Info, pl: Placer, y: number, rng: Random, spot: (Vector3, string?) -> ())
	local fy = y + 0.08
	floorFinish(parent, info, y, 0.08, { Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble })
	local hub = info.hub
	-- Entrée : tapis rouge de la porte au moyeu
	local entrance
	for _, d in info.doors do
		if d.entrance then
			entrance = d
		end
	end
	if entrance then
		local carpetEnd = math.max(hub.Z - 7.5, entrance.p.Z + 8)
		Geo.box(parent, "RedCarpet", Vector3.new(entrance.p.X - 3, fy - 0.04, entrance.p.Z + 1.2), Vector3.new(entrance.p.X + 3, fy + 0.1, carpetEnd), { Color = Color3.fromRGB(150, 20, 30), Material = Enum.Material.Fabric })
		Geo.marker(parent, "HotelStart", "HotelStart", Vector3.new(entrance.p.X, y + 3, entrance.p.Z + 9), { LookX = 0, LookZ = 1 })
		Geo.plate(parent, "Welcome", Vector3.new(entrance.p.X, y + 11.4, entrance.p.Z + 1.3), Vector3.new(0, 0, 1), Vector2.new(12, 1.6), "BIENVENUE", Color3.fromRGB(255, 215, 140))
	end
	-- Fontaine au moyeu si elle a la place d'être contournée, sinon dans un coin libre
	local fountainAt: Vector3? = nil
	if rectInside(info, { hub.X - 11, hub.Z - 11, hub.X + 11, hub.Z + 11 }) then
		fountainAt = hub
		reserve(pl, { hub.X - 7, hub.Z - 7, hub.X + 7, hub.Z + 7 })
	else
		local cf = place(pl, 13, 13, false, 1.5)
		fountainAt = cf and cf.Position
	end
	if fountainAt then
		local c = Vector3.new(fountainAt.X, fy, fountainAt.Z)
		Geo.cylinder(parent, "FountainBasin", c + Vector3.new(0, 0.8, 0), 6, 1.6, { Color = Color3.fromRGB(210, 205, 195), Material = Enum.Material.Marble })
		Geo.cylinder(parent, "FountainWater", c + Vector3.new(0, 1.4, 0), 5.4, 0.6, { Color = Color3.fromRGB(90, 160, 190), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
		Geo.cylinder(parent, "FountainColumn", c + Vector3.new(0, 3, 0), 0.8, 6, { Color = Color3.fromRGB(210, 205, 195), Material = Enum.Material.Marble })
		Geo.cylinder(parent, "FountainBowl", c + Vector3.new(0, 6, 0), 2.6, 0.6, { Color = BRASS, Material = Enum.Material.Metal })
	end
	-- Comptoir de réception contre un mur, enseigne au-dessus
	local desk, dw = nil, 0
	for _, wdt in { 20, 14, 10 } do
		desk = place(pl, wdt, 4.5, true)
		if desk then
			dw = wdt
			break
		end
	end
	if desk then
		local d = desk :: CFrame
		Geo.part(parent, "Desk", Vector3.new(dw, 3.6, 2.4), d * CFrame.new(0, fy - y + 1.8, -0.6), { Color = WOOD_DARK, Material = Enum.Material.Wood })
		Geo.part(parent, "DeskTop", Vector3.new(dw + 0.6, 0.3, 3), d * CFrame.new(0, fy - y + 3.75, -0.6), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Marble })
		Geo.part(parent, "Bell", Vector3.new(0.6, 0.4, 0.6), d * CFrame.new(0, fy - y + 4.1, -0.9), { Color = BRASS, Material = Enum.Material.Metal })
		-- casier à clés au mur derrière
		Geo.part(parent, "KeyRack", Vector3.new(math.min(dw - 4, 8), 4, 0.3), d * CFrame.new(0, fy - y + 6.5, 2.1), { Color = WOOD_DARK, Material = Enum.Material.Wood })
		Geo.plate(parent, "ReceptionSign", (d * CFrame.new(0, fy - y + 9.6, 2.0)).Position, d.LookVector, Vector2.new(10, 1.6), "RÉCEPTION", Color3.fromRGB(255, 215, 140))
		spot((d * CFrame.new(-dw / 4, fy - y + 4.5, -0.6)).Position, "First")
	else
		-- repli : le premier objet attend au bout du tapis rouge
		spot(Vector3.new(hub.X + 3, fy + 0.9, hub.Z - 3), "First")
	end
	-- Canapés, plantes, chariot à bagages
	for _ = 1, 2 do
		local cf = place(pl, 8, 3.2, rng:NextNumber() < 0.6)
		if cf then
			local sofa = { Color = Color3.fromRGB(40, 70, 60), Material = Enum.Material.Fabric }
			Geo.part(parent, "Sofa", Vector3.new(8, 1.8, 2.4), cf * CFrame.new(0, fy - y + 0.9, -0.3), sofa)
			Geo.part(parent, "SofaBack", Vector3.new(8, 3.6, 0.8), cf * CFrame.new(0, fy - y + 1.8, 1.2), sofa)
			spot((cf * CFrame.new(1.5, fy - y + 2.4, -0.3)).Position)
		end
	end
	for _ = 1, 3 do
		local cf = place(pl, 3, 3, true, 0.8)
		if cf then
			Decor.plant(parent, cf.Position + Vector3.new(0, fy - y, 0), 1.4)
		end
	end
	local cart = place(pl, 4.5, 3.5, false)
	if cart then
		Geo.part(parent, "LuggageCart", Vector3.new(4, 0.3, 3), cart * CFrame.new(0, fy - y + 0.65, 0), { Color = BRASS, Material = Enum.Material.Metal })
		Geo.part(parent, "Suitcase", Vector3.new(2, 2.7, 2), cart * CFrame.new(-0.7, fy - y + 2.15, 0), { Color = Color3.fromRGB(110, 50, 40), Material = Enum.Material.Leather })
		spot((cart * CFrame.new(1.2, fy - y + 1.4, 0)).Position)
	end
end

---------------------------------------------------------------------------
-- Mezzanine : passerelle (les allées) au-dessus du vide du hall
---------------------------------------------------------------------------

-- Découpe la forme du repère en sous-rectangles « passerelle » ou « vide »
type Sub = { r: Rect, bridge: boolean, inside: boolean, i: number, j: number }
local function subgrid(info: Info): ({ Sub }, { number }, { number })
	local xs, zs = {}, {}
	local function addX(x: number)
		for _, v in xs do
			if math.abs(v - x) < 0.01 then
				return
			end
		end
		table.insert(xs, x)
	end
	local function addZ(z: number)
		for _, v in zs do
			if math.abs(v - z) < 0.01 then
				return
			end
		end
		table.insert(zs, z)
	end
	local bb = info.bbox
	for x = bb[1], bb[3], CELL do
		addX(x)
	end
	for z = bb[2], bb[4], CELL do
		addZ(z)
	end
	for _, r in info.lanes do
		addX(math.clamp(r[1], bb[1], bb[3]))
		addX(math.clamp(r[3], bb[1], bb[3]))
		addZ(math.clamp(r[2], bb[2], bb[4]))
		addZ(math.clamp(r[4], bb[2], bb[4]))
	end
	table.sort(xs)
	table.sort(zs)
	local out = {}
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			local r = { xs[i], zs[j], xs[i + 1], zs[j + 1] }
			local cx, cz = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
			local isBridge = false
			for _, l in info.lanes do
				if cx > l[1] and cx < l[3] and cz > l[2] and cz < l[4] then
					isBridge = true
				end
			end
			table.insert(out, { r = r, bridge = isBridge, inside = insidePoint(info, cx, cz), i = i, j = j })
		end
	end
	return out, xs, zs
end

-- Trous de dalle de la mezzanine (coordonnées monde)
function Landmarks.mezzanineHoles(info: Info): { Rect }
	local holes = {}
	for _, s in subgrid(info) do
		if s.inside and not s.bridge then
			table.insert(holes, s.r)
		end
	end
	return holes
end

-- Points d'accroche du lustre : au-dessus du plus grand vide (pas au-dessus de la passerelle)
function Landmarks.voidCenter(info: Info): Vector3?
	local best, bestSize = nil, 0
	for _, s in subgrid(info) do
		if s.inside and not s.bridge then
			local size = math.min(s.r[3] - s.r[1], s.r[4] - s.r[2])
			if size > bestSize then
				best, bestSize = Vector3.new((s.r[1] + s.r[3]) / 2, 0, (s.r[2] + s.r[4]) / 2), size
			end
		end
	end
	if bestSize < 9 then
		return nil
	end
	return best
end

local function buildMezzanine(parent: Instance, info: Info, y: number, theme: any, spot: (Vector3) -> ())
	local cells, xs, zs = subgrid(info)
	local at: { [string]: any } = {}
	for _, s in cells do
		at[`{s.i},{s.j}`] = s
	end
	local function glassRail(a: Vector3, b: Vector3)
		Geo.box(parent, "RailGlass", a, b + Vector3.new(0, B.RailHeight - 0.3, 0), { Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.55 })
		Geo.box(parent, "RailTop", a + Vector3.new(0, B.RailHeight - 0.3, 0), b + Vector3.new(0, B.RailHeight, 0), { Color = BRASS, Material = Enum.Material.Metal })
	end
	local t = 0.4
	for _, s in cells do
		if s.inside and s.bridge then
			Geo.box(parent, "BridgeCarpet", Vector3.new(s.r[1], y, s.r[2]), Vector3.new(s.r[3], y + 0.08, s.r[4]), { Color = theme.carpet, Material = Enum.Material.Fabric })
			-- garde-corps sur chaque bord qui donne sur le vide
			local nb = {
				{ at[`{s.i - 1},{s.j}`], "W" },
				{ at[`{s.i + 1},{s.j}`], "E" },
				{ at[`{s.i},{s.j - 1}`], "S" },
				{ at[`{s.i},{s.j + 1}`], "N" },
			}
			for _, e in nb do
				local o = e[1]
				if o and o.inside and not o.bridge then
					local r = s.r
					if e[2] == "W" then
						glassRail(Vector3.new(r[1], y, r[2]), Vector3.new(r[1] + t, y, r[4]))
					elseif e[2] == "E" then
						glassRail(Vector3.new(r[3] - t, y, r[2]), Vector3.new(r[3], y, r[4]))
					elseif e[2] == "S" then
						glassRail(Vector3.new(r[1], y, r[2]), Vector3.new(r[3], y, r[2] + t))
					else
						glassRail(Vector3.new(r[1], y, r[4] - t), Vector3.new(r[3], y, r[4]))
					end
				end
			end
		end
	end
	local _ = xs
	local _ = zs
	spot(Vector3.new(info.hub.X + 2, y + 0.9, info.hub.Z + 2))
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

-- Construit l'intérieur du repère. Les murs de pourtour (et leurs portes) sont posés
-- par HotelBuilder ; ici : doublage, sol, mobilier, lumières, points de butin.
function Landmarks.build(level: Instance, pf: any, i: number, center: string, theme: any, rng: Random, y: number, height: number, facadeOpenings: (string) -> { any })
	local info = Landmarks.analyze(pf, i)
	if not info then
		return
	end
	local pl = newPlacer(info, rng, y)
	local k = 0
	local function spot(pos: Vector3, special: string?)
		k += 1
		if special == "First" then
			Geo.marker(level, "FirstItem", "FirstItem", pos, { Floor = 1, Room = "Hall", RoomKind = "Hall" })
			return
		end
		Geo.marker(level, `LootSpawn_Center_{k}`, "LootSpawn", pos, {
			Floor = i,
			Room = if center == "hall" then "Hall" else `F{i}Center{math.ceil(k / 3)}`,
			RoomKind = if center == "hall" then "Hall" else "Center",
			Depth = 0,
		})
	end
	if center == "hall" then
		buildHall(level, info, pl, y, rng, spot)
	elseif center == "mezzanine" then
		buildMezzanine(level, info, y, theme, spot)
	else
		local style = CenterRooms.style(center, theme)
		lining(level, info, y, y + height, style, facadeOpenings)
		if center == "spa" then
			buildSpa(level, info, pl, y, height, rng, spot)
		elseif center == "ruins" then
			buildRuins(level, info, pl, y, height, rng, spot)
		else
			buildBallroom(level, info, pl, y, height, rng, spot)
		end
	end
end

-- Outils de placement réutilisés par Interiors (pièces et espaces du sprint 03B)
Landmarks.kit = {
	route = route,
	lining = lining,
	buildSpa = buildSpa,
	buildBallroom = buildBallroom,
	newPlacer = newPlacer,
	place = place,
	reserve = reserve,
	spread = spread,
	floorFinish = floorFinish,
	rectInside = rectInside,
	insidePoint = insidePoint,
	worldRect = worldRect,
	overlaps = overlaps,
}

return Landmarks
