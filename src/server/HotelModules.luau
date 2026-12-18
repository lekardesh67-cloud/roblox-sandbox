--!strict
-- Intérieur des modules d'un étage généré (cellules de 16 studs).
-- Les murs entre cellules sont posés par HotelBuilder ; ici, on habille l'intérieur :
--   · couloirs en bande de 8 studs (cloisons autour des recoins inutilisés) ;
--   · cellules ouvertes (palier, foyer, hall d'entrée, trémie) ;
--   · pièces PROVISOIRES : volumes neutres, portes au bon endroit, points de butin.
-- Les modules définitifs (comme la chambre barricadée) ont leur propre fichier.

local Geo = require(script.Parent:WaitForChild("Geo"))

local Modules = {}

local CELL = 16
local NEUTRAL_FLOOR = Color3.fromRGB(150, 147, 142)
local NEUTRAL_BLOCK = Color3.fromRGB(176, 172, 166)
local NEUTRAL_DARK = Color3.fromRGB(120, 117, 112)
local WOOD_RAIL = Color3.fromRGB(70, 46, 32)
local BRASS = Color3.fromRGB(160, 122, 58)

local DIR: { [string]: Vector3 } = {
	N = Vector3.new(0, 0, 1),
	S = Vector3.new(0, 0, -1),
	E = Vector3.new(1, 0, 0),
	W = Vector3.new(-1, 0, 0),
}
Modules.DIR = DIR

export type Ctx = {
	level: Instance,
	floor: number,
	y: number,
	top: number,
	theme: any,
	rng: Random,
	x0: number, -- coin Sud-Ouest de la cellule (monde)
	z0: number,
	links: { [string]: string }, -- côté -> type de liaison (open, door, shortcut, wide)
	corners: { [string]: boolean }?, -- coins ouverts (carrefour d'un seul tenant) : SW, SE, NW, NE
	inner: { [string]: boolean }?, -- côtés intérieurs au module (cellule voisine du même module)
	near: { [string]: string }?, -- côté -> type du module voisin relié
	guide: { toward: string?, from: string? }?, -- chemin principal : côté vers l'escalier, côté d'où l'on vient
	openW: { [string]: number }?, -- côté -> largeur réelle d'un passage ouvert (bande du couloir voisin)
	facade: { [string]: boolean },
	module: any,
	spot: (pos: Vector3, roomKind: string?) -> (),
}

---------------------------------------------------------------------------
-- Repère local d'une pièce : origine au milieu du mur de la porte, au sol ;
-- s vers la droite (en entrant), v vers le fond, h vers le haut.
---------------------------------------------------------------------------

export type RoomFrame = {
	cf: CFrame,
	at: (s: number, h: number, v: number) -> CFrame,
	pos: (s: number, h: number, v: number) -> Vector3,
	sideOf: { [string]: string }, -- "left" | "right" | "back" | "door" -> côté monde
	inset: { [string]: number }, -- épaisseur de mur à retirer de chaque côté local
	sMin: number,
	sMax: number,
	vMin: number,
	vMax: number,
}

local OPP = { N = "S", S = "N", E = "W", W = "E" }

function Modules.roomFrame(ctx: Ctx, doorSide: string): RoomFrame
	local center = Vector3.new(ctx.x0 + CELL / 2, ctx.y, ctx.z0 + CELL / 2)
	local origin = center + DIR[doorSide] * (CELL / 2)
	local inward = -DIR[doorSide]
	local cf = CFrame.lookAt(origin, origin + inward)
	local right = cf.RightVector
	local sideOf: { [string]: string } = { door = doorSide, back = OPP[doorSide] }
	for s, d in DIR do
		if d:Dot(right) > 0.9 then
			sideOf.right = s
		elseif d:Dot(right) < -0.9 then
			sideOf.left = s
		end
	end
	local inset: { [string]: number } = {}
	for _, k in { "door", "back", "left", "right" } do
		inset[k] = if ctx.facade[sideOf[k]] then 1 else 0.5
	end
	local f: RoomFrame = {
		cf = cf,
		at = function(s, h, v)
			return cf * CFrame.new(s, h, -v)
		end,
		pos = function(s, h, v)
			return (cf * CFrame.new(s, h, -v)).Position
		end,
		sideOf = sideOf,
		inset = inset,
		sMin = -CELL / 2 + inset.left,
		sMax = CELL / 2 - inset.right,
		vMin = inset.door,
		vMax = CELL - inset.back,
	}
	return f
end

-- Pièce orientée dans le repère local (taille en s, h, v ; position du centre).
function Modules.piece(parent: Instance, f: RoomFrame, name: string, size: Vector3, s: number, h: number, v: number, props: { [string]: any }?, rot: CFrame?): Part
	local cf = f.at(s, h, v)
	if rot then
		cf *= rot
	end
	return Geo.part(parent, name, size, cf, props)
end

---------------------------------------------------------------------------
-- Éléments communs
---------------------------------------------------------------------------

local function ceilingLight(ctx: Ctx, pos: Vector3, name: string?)
	local fixture = Geo.cylinder(ctx.level, name or "CeilingLight", Vector3.new(pos.X, ctx.top - 0.15, pos.Z), 1, 0.3, {
		CanCollide = false,
	})
	fixture:AddTag("FloorLight")
	fixture:SetAttribute("Floor", ctx.floor)
	Geo.fixture(fixture, "plafonnier", ctx.rng)
	return fixture
end
Modules.ceilingLight = ceilingLight

local function carpet(ctx: Ctx, x0: number, z0: number, x1: number, z1: number, props: { [string]: any }?)
	Geo.box(ctx.level, "Carpet", Vector3.new(x0, ctx.y, z0), Vector3.new(x1, ctx.y + 0.08, z1), props or {
		Color = ctx.theme.carpet,
		Material = Enum.Material.Fabric,
	})
end

---------------------------------------------------------------------------
-- Couloir en bande (8 studs), forme selon les côtés reliés : droit, angle, T, carrefour
---------------------------------------------------------------------------

local B = { 0, 4, 12, 16 }
local PART_T = 0.6

function Modules.corridor(ctx: Ctx)
	local L = ctx.links
	local function walk(i: number, j: number): boolean
		if i == 1 and j == 1 then
			return true
		elseif i == 1 and j == 2 then
			return L.N ~= nil
		elseif i == 1 and j == 0 then
			return L.S ~= nil
		elseif i == 2 and j == 1 then
			return L.E ~= nil
		elseif i == 0 and j == 1 then
			return L.W ~= nil
		end
		return false
	end
	local x0, z0 = ctx.x0, ctx.z0
	-- Moquette : une bande Nord-Sud et une bande Est-Ouest
	local js, je = if L.S then 0 else 1, if L.N then 2 else 1
	carpet(ctx, x0 + B[2], z0 + B[js + 1], x0 + B[3], z0 + B[je + 2])
	local is, ie = if L.W then 0 else 1, if L.E then 2 else 1
	if is < 1 then
		carpet(ctx, x0 + B[is + 1], z0 + B[2], x0 + B[2], z0 + B[3])
	end
	if ie > 1 then
		carpet(ctx, x0 + B[3], z0 + B[2], x0 + B[ie + 2], z0 + B[3])
	end
	-- Cloisons : frontières entre sous-cases praticables et recoins
	local upper = { Color = ctx.theme.wall }
	local lower = { Color = ctx.theme.wainscot, Material = Enum.Material.Wood }
	local function emitLine(axis: string, fixed: number, segs: { { number } })
		table.sort(segs, function(p, q)
			return p[1] < q[1]
		end)
		local merged: { { number } } = {}
		for _, sgm in segs do
			local last = merged[#merged]
			if last and math.abs(last[2] - sgm[1]) < 0.01 then
				last[2] = sgm[2]
			else
				table.insert(merged, { sgm[1], sgm[2] })
			end
		end
		for _, m in merged do
			Geo.wall(ctx.level, axis, fixed, m[1] - PART_T / 2, m[2] + PART_T / 2, ctx.y, ctx.top, PART_T, {}, upper, lower, 3.2)
		end
	end
	for i = 0, 1 do
		local segs = {}
		for j = 0, 2 do
			if walk(i, j) ~= walk(i + 1, j) then
				table.insert(segs, { z0 + B[j + 1], z0 + B[j + 2] })
			end
		end
		emitLine("Z", x0 + B[i + 2], segs)
	end
	for j = 0, 1 do
		local segs = {}
		for i = 0, 2 do
			if walk(i, j) ~= walk(i, j + 1) then
				table.insert(segs, { x0 + B[i + 1], x0 + B[i + 2] })
			end
		end
		emitLine("X", z0 + B[j + 2], segs)
	end
	ceilingLight(ctx, Vector3.new(x0 + 8, 0, z0 + 8))
	ctx.spot(Vector3.new(x0 + 8 + ctx.rng:NextNumber(-1.5, 1.5), ctx.y + 0.9, z0 + 8 + ctx.rng:NextNumber(-1.5, 1.5)), "Corridor")
end

---------------------------------------------------------------------------
-- Cellules ouvertes : palier, foyer, hall d'entrée
---------------------------------------------------------------------------

function Modules.openCell(ctx: Ctx, props: { [string]: any }?, light: boolean?)
	carpet(ctx, ctx.x0, ctx.z0, ctx.x0 + CELL, ctx.z0 + CELL, props)
	if light ~= false then
		ceilingLight(ctx, Vector3.new(ctx.x0 + 8, 0, ctx.z0 + 8))
	end
end

---------------------------------------------------------------------------
-- Trémie : trou de 6 × 6 dans la dalle, garde-corps en bois, vue sur l'eau en dessous
---------------------------------------------------------------------------

-- Le trou est plaqué contre un mur sans ouverture : il reste ~10 studs de passage, assez
-- pour les joueurs et pour le Groom (rayon 2). Carrefour sans mur libre : petit trou en coin.
-- Renvoie le rectangle du trou en coordonnées monde {x0, z0, x1, z1}.
local SHAFT_LEN, SHAFT_DEPTH = 5, 4

function Modules.shaftRect(x0: number, z0: number, links: { [string]: string }, facade: { [string]: boolean }): { number }
	for _, side in { "W", "E", "S", "N" } do
		if not links[side] then
			local i = (if facade[side] then 1 else 0.5) + 0.25
			local a, b = 8 - SHAFT_LEN / 2, 8 + SHAFT_LEN / 2
			if side == "W" then
				return { x0 + i, z0 + a, x0 + i + SHAFT_DEPTH, z0 + b }
			elseif side == "E" then
				return { x0 + CELL - i - SHAFT_DEPTH, z0 + a, x0 + CELL - i, z0 + b }
			elseif side == "S" then
				return { x0 + a, z0 + i, x0 + b, z0 + i + SHAFT_DEPTH }
			else
				return { x0 + a, z0 + CELL - i - SHAFT_DEPTH, x0 + b, z0 + CELL - i }
			end
		end
	end
	return { x0 + 1.25, z0 + 1.25, x0 + 4.25, z0 + 4.25 }
end

function Modules.shaft(ctx: Ctx)
	local hole = Modules.shaftRect(ctx.x0, ctx.z0, ctx.links, ctx.facade)
	local hx0, hz0, hx1, hz1 = hole[1], hole[2], hole[3], hole[4]
	Geo.fillRect({ ctx.x0, ctx.z0, ctx.x0 + CELL, ctx.z0 + CELL }, { hole }, function(a, b, c, d)
		carpet(ctx, a, b, c, d)
	end)
	-- Garde-corps sur les côtés du trou qui ne touchent pas un mur
	local rail = { Color = WOOD_RAIL, Material = Enum.Material.Wood }
	local y = ctx.y
	local o = 0.35
	local rx0, rz0, rx1, rz1 = hx0 - o, hz0 - o, hx1 + o, hz1 + o
	local open = {
		W = hx0 - ctx.x0 > 1.6,
		E = ctx.x0 + CELL - hx1 > 1.6,
		S = hz0 - ctx.z0 > 1.6,
		N = ctx.z0 + CELL - hz1 > 1.6,
	}
	-- un côté collé au mur : le garde-corps voisin va jusqu'au mur
	if not open.W then
		rx0 = ctx.x0
	end
	if not open.E then
		rx1 = ctx.x0 + CELL
	end
	if not open.S then
		rz0 = ctx.z0
	end
	if not open.N then
		rz1 = ctx.z0 + CELL
	end
	local function railX(z: number)
		Geo.box(ctx.level, "ShaftRail", Vector3.new(rx0, y + 3.2, z - 0.15), Vector3.new(rx1, y + 3.5, z + 0.15), rail)
		Geo.box(ctx.level, "ShaftRailLow", Vector3.new(rx0, y + 1.5, z - 0.08), Vector3.new(rx1, y + 1.7, z + 0.08), rail)
	end
	local function railZ(x: number)
		Geo.box(ctx.level, "ShaftRail", Vector3.new(x - 0.15, y + 3.2, rz0), Vector3.new(x + 0.15, y + 3.5, rz1), rail)
		Geo.box(ctx.level, "ShaftRailLow", Vector3.new(x - 0.08, y + 1.5, rz0), Vector3.new(x + 0.08, y + 1.7, rz1), rail)
	end
	local function post(x: number, z: number)
		Geo.box(ctx.level, "ShaftPost", Vector3.new(x - 0.22, y, z - 0.22), Vector3.new(x + 0.22, y + 3.6, z + 0.22), rail)
	end
	if open.S then
		railX(hz0 - o)
	end
	if open.N then
		railX(hz1 + o)
	end
	if open.W then
		railZ(hx0 - o)
	end
	if open.E then
		railZ(hx1 + o)
	end
	for _, c in { { hx0 - o, hz0 - o, open.W or open.S }, { hx1 + o, hz0 - o, open.E or open.S }, { hx0 - o, hz1 + o, open.W or open.N }, { hx1 + o, hz1 + o, open.E or open.N } } do
		if c[3] then
			post(c[1] :: number, c[2] :: number)
		end
	end
	-- Volume invisible du trou : on ne saute plus dans la trémie, on y descend à la corde
	-- (outil de niveau 10, server/Tools). Le puits du rez-de-chaussée reste ouvert.
	if ctx.floor >= 2 then
		local hole = Geo.box(ctx.level, "ShaftHole", Vector3.new(hx0, y, hz0), Vector3.new(hx1, ctx.top, hz1), {
			Transparency = 1,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		if hole then
			hole:SetAttribute("Floor", ctx.floor)
			hole:AddTag("ShaftHole")
		end
	end
	-- Rebord de dalle (tranche de béton dans le trou) et panneau côté passage
	local edge = { Color = Color3.fromRGB(120, 116, 108), Material = Enum.Material.Concrete }
	Geo.box(ctx.level, "ShaftLip", Vector3.new(hx0, y - 1.05, hz0), Vector3.new(hx1, y - 0.95, hz0 + 0.2), edge)
	local hc = Vector3.new((hx0 + hx1) / 2, y, (hz0 + hz1) / 2)
	local cellC = Vector3.new(ctx.x0 + 8, y, ctx.z0 + 8)
	local toCell = cellC - hc
	local face = if math.abs(toCell.X) > math.abs(toCell.Z) then Vector3.new(math.sign(toCell.X), 0, 0) else Vector3.new(0, 0, math.sign(toCell.Z))
	if face.Magnitude < 0.5 then
		face = Vector3.new(1, 0, 0)
	end
	local half = if face.X ~= 0 then (hx1 - hx0) / 2 else (hz1 - hz0) / 2
	Geo.plate(ctx.level, "ShaftSign", hc + face * (half + o + 0.2) + Vector3.new(0, 2.6, 0), face, Vector2.new(2.6, 0.7), "DANGER · VIDE", Color3.fromRGB(255, 200, 60), Color3.fromRGB(30, 26, 20))
	ceilingLight(ctx, Vector3.new(cellC.X + face.X * 3, 0, cellC.Z + face.Z * 3))
end

---------------------------------------------------------------------------
-- Pièce provisoire : volumes neutres, portes au bon endroit, points de butin
---------------------------------------------------------------------------

local KIND_OF_LABEL = {
	Chambre = "Standard",
	Suite = "Suite",
	Lingerie = "Small",
	Cuisine = "Service",
	Buanderie = "Service",
	["Local technique"] = "Service",
	Bureau = "Service",
	["Réserve"] = "Service",
	Terrasse = "Standard",
}
Modules.KIND_OF_LABEL = KIND_OF_LABEL

-- Plaque au-dessus de la porte, côté couloir
function Modules.doorPlate(ctx: Ctx, f: RoomFrame, text: string, color: Color3?)
	local p = f.pos(0, 9.9, -0.75)
	Geo.plate(ctx.level, "RoomPlate", p, -f.cf.LookVector, Vector2.new(5, 0.9), text, color or Color3.fromRGB(235, 220, 190), Color3.fromRGB(32, 26, 22))
end

-- Zones à garder libres devant chaque porte (repère local s, v) : la porte d'entrée et,
-- pour une pièce traversante, sa seconde porte.
local function doorClearances(ctx: Ctx, f: RoomFrame): { { number } }
	local out = { { -3.6, f.vMin - 1, 3.6, f.vMin + 3.6 } }
	local mid = (f.vMin + f.vMax) / 2
	if ctx.links[f.sideOf.back] then
		table.insert(out, { -3.6, f.vMax - 3.6, 3.6, f.vMax + 1 })
	end
	if ctx.links[f.sideOf.left] then
		table.insert(out, { f.sMin - 1, mid - 3.6, f.sMin + 3.6, mid + 3.6 })
	end
	if ctx.links[f.sideOf.right] then
		table.insert(out, { f.sMax - 3.6, mid - 3.6, f.sMax + 1, mid + 3.6 })
	end
	return out
end

-- Pose le premier emplacement qui ne gêne aucune porte ; renvoie l'emplacement choisi
local function placeFirst(lv: Instance, f: RoomFrame, clear: { { number } }, name: string, h: number, options: { { number } }, props: { [string]: any }): { number }?
	for _, o in options do
		local s, v, sw, vd = o[1], o[2], o[3], o[4]
		local ok = true
		for _, c in clear do
			if s - sw / 2 < c[3] and s + sw / 2 > c[1] and v - vd / 2 < c[4] and v + vd / 2 > c[2] then
				ok = false
				break
			end
		end
		if ok then
			table.insert(clear, { s - sw / 2, v - vd / 2, s + sw / 2, v + vd / 2 })
			Modules.piece(lv, f, name, Vector3.new(sw, h, vd), s, h / 2, v, props)
			return o
		end
	end
	return nil
end

function Modules.placeholderRoom(ctx: Ctx)
	local m = ctx.module
	local f = Modules.roomFrame(ctx, m.facing or "N")
	local lv = ctx.level
	local w = f.sMax - f.sMin
	local d = f.vMax - f.vMin
	local mid = (f.vMin + f.vMax) / 2
	-- Sol neutre
	Modules.piece(lv, f, "PlaceholderFloor", Vector3.new(w, 0.1, d), (f.sMin + f.sMax) / 2, 0.05, (f.vMin + f.vMax) / 2, { Color = NEUTRAL_FLOOR })
	local block = { Color = NEUTRAL_BLOCK }
	local dark = { Color = NEUTRAL_DARK }
	local clear = doorClearances(ctx, f)
	local spots: { Vector3 } = {}
	local label = m.label or "Chambre"
	if label == "Chambre" or label == "Suite" or label == "Terrasse" then
		-- lit contre un mur plein, armoire sur un autre
		local bed = placeFirst(lv, f, clear, "PH_Bed", 2, {
			{ f.sMin + 3.6, f.vMax - 4.2, 6, 8 },
			{ f.sMax - 3.6, f.vMax - 4.2, 6, 8 },
			{ f.sMin + 4.2, f.vMax - 3.6, 8, 6 },
			{ f.sMax - 4.2, f.vMax - 3.6, 8, 6 },
			{ f.sMin + 3.6, f.vMin + 7.5, 6, 8 },
			{ f.sMax - 3.6, f.vMin + 7.5, 6, 8 },
		}, block)
		if bed then
			table.insert(spots, f.pos(bed[1], 2.9, bed[2]))
		end
		placeFirst(lv, f, clear, "PH_Wardrobe", 7, {
			{ f.sMax - 1.1, f.vMax - 5, 2, 4.5 },
			{ f.sMin + 1.1, f.vMax - 5, 2, 4.5 },
			{ f.sMax - 1.1, f.vMin + 5.5, 2, 4.5 },
			{ f.sMin + 1.1, f.vMin + 5.5, 2, 4.5 },
		}, dark)
		table.insert(spots, f.pos(f.sMax - 3, 0.9, f.vMax - 2))
		table.insert(spots, f.pos(f.sMin + 2, 0.9, f.vMin + 4))
	elseif label == "Lingerie" or label == "Buanderie" or label == "Réserve" then
		-- étagères sur deux murs pleins
		placeFirst(lv, f, clear, "PH_Shelf", 6, {
			{ (f.sMin + f.sMax) / 2, f.vMax - 1.1, w - 1, 2 },
			{ f.sMax - 1.1, mid + 1, 2, d - 5 },
			{ f.sMin + 1.1, mid + 1, 2, d - 5 },
		}, block)
		placeFirst(lv, f, clear, "PH_Shelf", 6, {
			{ f.sMin + 1.1, f.vMax - 6.5, 2, 7 },
			{ f.sMax - 1.1, f.vMax - 6.5, 2, 7 },
			{ f.sMin + 3.5, f.vMax - 1.1, 5, 2 },
		}, block)
		table.insert(spots, f.pos(2, 0.9, f.vMax - 3.5))
		table.insert(spots, f.pos(f.sMin + 3.5, 0.9, f.vMax - 8))
		table.insert(spots, f.pos(f.sMax - 2.5, 0.9, f.vMin + 4))
	else
		-- cuisine, bureau, local technique : plans de travail ou armoires
		local counter = placeFirst(lv, f, clear, "PH_Counter", 3.4, {
			{ f.sMax - 1.4, f.vMin + 2.5 + (d - 5) / 2, 2.6, d - 5 },
			{ f.sMin + 1.4, f.vMin + 2.5 + (d - 5) / 2, 2.6, d - 5 },
			{ f.sMax - 1.4, f.vMax - 4.5, 2.6, 7 },
			{ f.sMin + 1.4, f.vMax - 4.5, 2.6, 7 },
		}, block)
		placeFirst(lv, f, clear, "PH_Cabinet", 7, {
			{ f.sMin + 3, f.vMax - 1.3, 5, 2.4 },
			{ f.sMax - 3, f.vMax - 1.3, 5, 2.4 },
			{ f.sMin + 1.3, f.vMin + 5, 2.4, 5 },
		}, dark)
		if counter then
			table.insert(spots, f.pos(counter[1], 3.8, counter[2] + 1.5))
		end
		table.insert(spots, f.pos(f.sMin + 3, 0.9, f.vMax - 4))
		table.insert(spots, f.pos(f.sMin + 2, 0.9, f.vMin + 4))
	end
	-- Lampe de plafond (alimentée ou non selon la coupure de courant)
	local lamp = Modules.piece(lv, f, "LampShade", Vector3.new(1.6, 0.5, 1.6), 0, ctx.top - ctx.y - 0.25, 8, {
		CanCollide = false,
	})
	Geo.fixture(lamp, "plafonnier", ctx.rng)
	-- Culs-de-sac : un point de butin de plus (et un butin meilleur, voir Loot)
	local count = 2 + (if m.depth >= 2 then 1 else 0) + (if m.deadEnd then 1 else 0)
	for k = 1, math.min(count, #spots) do
		ctx.spot(spots[k], KIND_OF_LABEL[label] or "Standard")
	end
	Modules.doorPlate(ctx, f, `{m.number or ""} · {string.upper(label)}`)
	return f
end

-- Pièce du balcon de secours : le côté façade reste libre (porte vitrée vers le balcon)
function Modules.terraceRoom(ctx: Ctx)
	local m = ctx.module
	local f = Modules.roomFrame(ctx, m.facing or "N")
	local lv = ctx.level
	local w = f.sMax - f.sMin
	local d = f.vMax - f.vMin
	Modules.piece(lv, f, "PlaceholderFloor", Vector3.new(w, 0.1, d), (f.sMin + f.sMax) / 2, 0.05, (f.vMin + f.vMax) / 2, { Color = NEUTRAL_FLOOR })
	local placed = 0
	for _, side in { "left", "right", "back" } do
		if not ctx.facade[f.sideOf[side]] and placed < 2 then
			placed += 1
			if side == "back" then
				Modules.piece(lv, f, "PH_Bench", Vector3.new(6, 2.2, 2), 0, 1.1, f.vMax - 1.1, { Color = NEUTRAL_BLOCK })
				ctx.spot(f.pos(0, 3.1, f.vMax - 1.1), "Standard")
			else
				local s = if side == "left" then f.sMin + 1.1 else f.sMax - 1.1
				Modules.piece(lv, f, "PH_Bench", Vector3.new(2, 2.2, 6), s, 1.1, 8, { Color = NEUTRAL_BLOCK })
				ctx.spot(f.pos(s, 3.1, 8), "Standard")
			end
		end
	end
	local lamp = Modules.piece(lv, f, "LampShade", Vector3.new(1.6, 0.5, 1.6), 0, ctx.top - ctx.y - 0.25, 8, {
		CanCollide = false,
	})
	Geo.fixture(lamp, "plafonnier", ctx.rng)
	Modules.doorPlate(ctx, f, "SORTIE · TERRASSE", Color3.fromRGB(90, 255, 140))
	return f
end

return Modules
