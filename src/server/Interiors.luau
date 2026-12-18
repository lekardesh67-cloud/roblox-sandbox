--!strict
-- Aménagement des pièces et des espaces du sprint 03B (plans écrits de HotelLayout).
--
--   1) analyse d'un module : cases, portes réelles (toutes ses liaisons), moyeu, allées de
--      8 studs de chaque porte vers le moyeu (jamais encombrées : on fuit toujours) ;
--   2) revêtement selon le style (boiseries, marbre, carrelage, béton), portes et fenêtres
--      comprises, jamais sur un bord ouvert (« merge ») ;
--   3) mobilier du style posé par le placeur de Landmarks (dos au mur ou en îlot) ;
--   4) points de butin, plafonniers, plaques et enseignes au-dessus des portes.
-- Les grands espaces écrits (hall, mezzanine, piscine, restaurant, salle de bal) ont leur
-- propre constructeur ; ils réutilisent analyze, lining et signs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Landmarks = require(script.Parent:WaitForChild("Landmarks"))
local Furniture = require(script.Parent:WaitForChild("Furniture"))

local Interiors = {}

local O = B.Origin
local CELL = 16
local COLS, ROWS = 8, 6
local kit = Landmarks.kit
local C = Furniture.C
local M = Enum.Material

local DOOR_W = 6
local DOUBLE_W = 12
local DOOR_H = B.DoorHeight
local LINTEL = 11

local function key(x: number, z: number): number
	return x * 16 + z
end

export type Door = { p: Vector3, n: Vector3, width: number, kind: string, entrance: boolean?, link: any?, other: any? }
export type Info = {
	set: { [number]: boolean },
	cells: { { number } },
	bbox: { number },
	doors: { Door },
	hub: Vector3,
	lanes: { { number } },
	module: any,
}

export type Env = {
	theme: any,
	rng: Random,
	y: number,
	top: number,
	floor: number,
	spot: (Vector3, string?) -> (),
	mark: (string, string, Vector3, { [string]: any }?) -> (),
	facadeOpenings: (string) -> { any },
}

---------------------------------------------------------------------------
-- Analyse
---------------------------------------------------------------------------

local function cellsOf(m: any): { { number } }
	if m.cells then
		return m.cells
	end
	local out = {}
	for x = m.x0, m.x0 + m.w - 1 do
		for z = m.z0, m.z0 + m.h - 1 do
			table.insert(out, { x, z })
		end
	end
	return out
end
Interiors.cellsOf = cellsOf

local function widthOf(l: any, other: any): number
	if l.kind == "door" then
		return DOOR_W
	elseif l.kind == "double" or l.kind == "landmark" then
		return DOUBLE_W
	elseif l.kind == "shortcut" then
		return 5
	elseif l.kind == "open" then
		return (other and other.band) or 10
	elseif l.kind == "wide" then
		return 14
	end
	return 15 -- merge : tout le bord
end
Interiors.widthOf = widthOf

function Interiors.analyze(pf: any, m: any, floorIndex: number): Info
	local cells = cellsOf(m)
	local set: { [number]: boolean } = {}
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
		if l.a == m.id or l.b == m.id then
			local inC = if l.a == m.id then l.ca else l.cb
			local outC = if l.a == m.id then l.cb else l.ca
			local other = pf.modules[if l.a == m.id then l.b else l.a]
			local n = Vector3.new(inC[1] - outC[1], 0, inC[2] - outC[2])
			local center = Vector3.new(O.X + (inC[1] + 0.5) * CELL, 0, O.Z + (inC[2] + 0.5) * CELL)
			table.insert(doors, { p = center - n * (CELL / 2), n = n, width = widthOf(l, other), kind = l.kind, link = l, other = other })
		end
	end
	if floorIndex == 1 and m.style == "grandHall" then
		table.insert(doors, { p = Vector3.new(O.X + 64, 0, O.Z), n = Vector3.new(0, 0, 1), width = 10, kind = "entrance", entrance = true })
	end
	local info: Info = { set = set, cells = cells, bbox = { bx0, bz0, bx1, bz1 }, doors = doors, hub = centroid, lanes = {}, module = m }
	-- Moyeu : centre de case ou coin intérieur, du plus central au moins central, qui permet
	-- une allée de chaque porte
	local hubs = {}
	for _, c in cells do
		table.insert(hubs, Vector3.new(O.X + (c[1] + 0.5) * CELL, 0, O.Z + (c[2] + 0.5) * CELL))
		if set[key(c[1] + 1, c[2])] and set[key(c[1], c[2] + 1)] and set[key(c[1] + 1, c[2] + 1)] then
			table.insert(hubs, Vector3.new(O.X + (c[1] + 1) * CELL, 0, O.Z + (c[2] + 1) * CELL))
		end
	end
	table.sort(hubs, function(p, q)
		return (p - centroid).Magnitude < (q - centroid).Magnitude
	end)
	for _, hub in hubs do
		local lanes = {}
		local ok = true
		for _, d in doors do
			-- une grande ouverture garde une allée de 8 en son milieu
			local r = kit.route(info :: any, { p = d.p, n = d.n, width = math.min(d.width, 8) } :: any, hub)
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
	info.hub = hubs[1]
	return info
end

---------------------------------------------------------------------------
-- Revêtement des murs
---------------------------------------------------------------------------

local SIDES = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }

-- upper / lower : propriétés des deux parties du revêtement (lambris jusqu'à 3,2)
function Interiors.lining(parent: Instance, info: Info, y: number, top: number, upper: { [string]: any }, lower: { [string]: any }?, facadeOpenings: (string) -> { any })
	-- bords ouverts (merge) : pas de mur
	local openEdge: { [string]: boolean } = {}
	for _, d in info.doors do
		if d.kind == "merge" then
			openEdge[`{math.floor(d.p.X + 0.5)},{math.floor(d.p.Z + 0.5)}`] = true
		end
	end
	for _, c in info.cells do
		for side, d in SIDES do
			local nx, nz = c[1] + d[1], c[2] + d[2]
			if info.set[key(nx, nz)] then
				continue
			end
			local facade = nx < 0 or nx >= COLS or nz < 0 or nz >= ROWS
			local cx, cz = O.X + (c[1] + 0.5) * CELL, O.Z + (c[2] + 0.5) * CELL
			local ex, ez = cx + d[1] * CELL / 2, cz + d[2] * CELL / 2
			if openEdge[`{math.floor(ex + 0.5)},{math.floor(ez + 0.5)}`] then
				continue
			end
			local inset = (if facade then 1.0 else 0.5) + 0.1
			local axis = if d[1] == 0 then "X" else "Z"
			local fixed = if axis == "X" then ez - d[2] * inset else ex - d[1] * inset
			local from = if axis == "X" then O.X + c[1] * CELL else O.Z + c[2] * CELL
			local to = from + CELL
			-- coin rentrant : on prolonge pour fermer l'angle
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
				local lineFixed = if axis == "X" then ez else ex
				local along = if axis == "X" then door.p.X else door.p.Z
				if math.abs(dFixed - lineFixed) < 0.05 and along > from - 0.01 and along < to + 0.01 then
					local h = if door.kind == "wide" then LINTEL elseif door.kind == "double" or door.kind == "entrance" then DOOR_H + 1 elseif door.kind == "open" then top - y else DOOR_H
					local half = if door.kind == "wide" then CELL / 2 - 0.6 else door.width / 2
					table.insert(openings, { a = along - half, b = along + half, bottom = y, top = y + h })
				end
			end
			if facade then
				for _, o in facadeOpenings(side) do
					table.insert(openings, o)
				end
			end
			Geo.wall(parent, axis, fixed, from, to, y, top, 0.2, openings, upper, lower, 3.2)
		end
	end
end

---------------------------------------------------------------------------
-- Enseignes et plaques de porte (côté circulation)
---------------------------------------------------------------------------

local ROOMISH = { Room = true, Barricaded = true, Terrace = true }

-- Plaque au-dessus de chaque porte simple qui donne sur une circulation ou un grand espace
-- (les portes doubles ont leur enseigne, posée avec le mur par HotelBuilder)
function Interiors.signs(parent: Instance, info: Info, y: number, text: string, color: Color3?)
	local n = utf8.len(text) or #text
	for _, d in info.doors do
		if d.kind ~= "door" then
			continue
		end
		local other = d.other
		if other and ROOMISH[other.kind] then
			continue -- porte communicante : pas de plaque
		end
		local out = -d.n
		Geo.plate(parent, "RoomPlate", d.p + out * 0.8 + Vector3.new(0, y + DOOR_H + 1.0, 0), out, Vector2.new(math.min(7, 1 + n * 0.42), 0.9), text, color or Color3.fromRGB(235, 220, 190), Color3.fromRGB(32, 26, 22))
	end
end

---------------------------------------------------------------------------
-- Styles de pièces
---------------------------------------------------------------------------

type Req = { string } -- { meuble, nombre, "wall"? }

type Style = {
	floor: { [string]: any },
	upper: { [string]: any }?,
	lower: { [string]: any }?,
	kind: string, -- RoomKind des points de butin (Objectives, Loot)
	light: string?,
	items: { { any } },
	spots: number?,
	rug: boolean?,
}

local WOOD_FLOOR = { Color = Color3.fromRGB(122, 84, 56), Material = M.WoodPlanks }
local PARQUET = { Color = Color3.fromRGB(150, 104, 66), Material = M.WoodPlanks }
local MARBLE_FLOOR = { Color = Color3.fromRGB(226, 222, 212), Material = M.Marble }
local DARK_MARBLE = { Color = Color3.fromRGB(46, 44, 50), Material = M.Marble }
local TILE_FLOOR = { Color = Color3.fromRGB(196, 204, 200), Material = M.CeramicTiles }
local CONCRETE = { Color = Color3.fromRGB(120, 118, 112), Material = M.Concrete }
local CARPET_RED = { Color = Color3.fromRGB(110, 30, 40), Material = M.Carpet }
local CARPET_GREEN = { Color = Color3.fromRGB(30, 70, 60), Material = M.Carpet }

local PANEL_UP = { Color = Color3.fromRGB(196, 176, 140) }
local PANEL_LOW = { Color = Color3.fromRGB(76, 50, 36), Material = M.Wood }
local SPA_UP = { Color = Color3.fromRGB(150, 186, 182), Material = M.Marble }
local SPA_LOW = { Color = Color3.fromRGB(40, 100, 96), Material = M.Marble }
local TILE_UP = { Color = Color3.fromRGB(214, 222, 218), Material = M.CeramicTiles }
local TILE_LOW = { Color = Color3.fromRGB(160, 176, 170), Material = M.CeramicTiles }
local RAW_UP = { Color = Color3.fromRGB(150, 146, 136), Material = M.Concrete }
local RAW_LOW = { Color = Color3.fromRGB(96, 92, 86), Material = M.Concrete }
local SAUNA_W = { Color = Color3.fromRGB(176, 128, 82), Material = M.WoodPlanks }
local VELVET_UP = { Color = Color3.fromRGB(110, 36, 50), Material = M.Fabric }
local GREEN_UP = { Color = Color3.fromRGB(46, 92, 76), Material = M.Fabric }
local CELLAR_UP = { Color = Color3.fromRGB(120, 92, 70), Material = M.Brick }

local STYLES: { [string]: Style } = {
	bedroom = { floor = CARPET_RED, kind = "Standard", rug = false, items = { { "bed", 1 }, { "wardrobe", 1 }, { "desk", 1 }, { "armchair", 1 }, { "suitcase", 1 }, { "painting", 1 } } },
	familySuite = { floor = CARPET_GREEN, kind = "Suite", items = { { "bed", 2 }, { "wardrobe", 2 }, { "sofa", 1 }, { "coffeeTable", 1 }, { "vanity", 1 }, { "suitcase", 2 }, { "painting", 2 } } },
	suite = { floor = PARQUET, upper = GREEN_UP, lower = PANEL_LOW, kind = "Suite", light = "lustre", rug = true, items = { { "bed", 1 }, { "bathtub", 1 }, { "wardrobe", 2 }, { "sofa", 1 }, { "coffeeTable", 1 }, { "armchair", 2 }, { "desk", 1 }, { "vanity", 1 }, { "safe", 1 }, { "screenDivider", 1 }, { "plant", 2 }, { "painting", 3 }, { "suitcase", 2 } }, spots = 5 },
	office = { floor = WOOD_FLOOR, upper = PANEL_UP, lower = PANEL_LOW, kind = "Service", items = { { "desk", 1 }, { "cabinet", 2 }, { "bookshelf", 1 }, { "armchair", 1 }, { "painting", 1 } } },
	director = { floor = PARQUET, upper = PANEL_UP, lower = PANEL_LOW, kind = "Suite", rug = true, items = { { "desk", 1 }, { "safe", 1 }, { "bookshelf", 2 }, { "armchair", 2 }, { "coffeeTable", 1 }, { "painting", 2 }, { "plant", 1 } }, spots = 4 },
	study = { floor = PARQUET, upper = PANEL_UP, lower = PANEL_LOW, kind = "Suite", rug = true, items = { { "desk", 1 }, { "bookshelf", 3 }, { "safe", 1 }, { "armchair", 2 }, { "pedestal", 1 }, { "painting", 2 } }, spots = 4 },
	secretOffice = { floor = DARK_MARBLE, upper = VELVET_UP, lower = PANEL_LOW, kind = "Vault", light = "applique", items = { { "desk", 1 }, { "safe", 2 }, { "bookshelf", 1 }, { "pedestal", 2 }, { "displayCase", 1 } }, spots = 5 },
	vault = { floor = DARK_MARBLE, upper = RAW_UP, lower = RAW_LOW, kind = "Vault", light = "secours", items = { { "safe", 4 }, { "cabinet", 2 }, { "displayCase", 1 } }, spots = 4 },
	safeDeposit = { floor = DARK_MARBLE, upper = PANEL_UP, lower = PANEL_LOW, kind = "Vault", items = { { "safe", 3 }, { "cabinet", 3 } }, spots = 3 },
	antiques = { floor = PARQUET, upper = VELVET_UP, lower = PANEL_LOW, kind = "Suite", light = "applique", items = { { "displayCase", 3 }, { "pedestal", 3 }, { "bookshelf", 1 }, { "painting", 2 } }, spots = 4 },
	artGallery = { floor = MARBLE_FLOOR, upper = { Color = Color3.fromRGB(226, 220, 206) }, lower = { Color = Color3.fromRGB(40, 38, 42), Material = M.Marble }, kind = "Suite", light = "applique", items = { { "pedestal", 5 }, { "displayCase", 2 }, { "painting", 6 }, { "sofa", 1 } }, spots = 5 },
	boutique = { floor = MARBLE_FLOOR, upper = PANEL_UP, lower = PANEL_LOW, kind = "Service", items = { { "displayCase", 3 }, { "counter", 1 }, { "plant", 1 } } },
	cloakroom = { floor = WOOD_FLOOR, kind = "Service", items = { { "coatRack", 2 }, { "counter", 1 }, { "suitcase", 2 } } },
	barber = { floor = TILE_FLOOR, upper = TILE_UP, lower = TILE_LOW, kind = "Service", items = { { "barberChair", 2 }, { "vanity", 2 }, { "cabinet", 1 } } },
	switchboard = { floor = WOOD_FLOOR, upper = PANEL_UP, lower = PANEL_LOW, kind = "Service", items = { { "switchboard", 1 }, { "cabinet", 2 }, { "desk", 1 } } },
	smoking = { floor = PARQUET, upper = VELVET_UP, lower = PANEL_LOW, kind = "Service", light = "applique", rug = true, items = { { "armchair", 3 }, { "coffeeTable", 1 }, { "bookshelf", 1 }, { "sofa", 1 }, { "painting", 1 } } },
	luggage = { floor = WOOD_FLOOR, kind = "Service", items = { { "luggagePile", 3 }, { "luggageCart", 2 }, { "shelves", 1 } }, spots = 4 },
	lifts = { floor = MARBLE_FLOOR, upper = { Color = Color3.fromRGB(214, 200, 170) }, lower = { Color = Color3.fromRGB(40, 38, 42), Material = M.Marble }, kind = "Hall", items = { { "plant", 2 }, { "sofa", 1 } }, spots = 1 },
	bar = { floor = DARK_MARBLE, upper = VELVET_UP, lower = PANEL_LOW, kind = "Service", light = "applique", items = { { "counter", 2 }, { "wineRack", 2 }, { "roundTable", 2 }, { "sofa", 1 }, { "piano", 0 }, { "plant", 1 } }, spots = 4 },
	winterGarden = { floor = TILE_FLOOR, upper = { Color = Color3.fromRGB(210, 226, 212) }, lower = { Color = Color3.fromRGB(40, 80, 64), Material = M.Marble }, kind = "Suite", items = { { "plant", 7 }, { "roundTable", 2 }, { "sofa", 1 }, { "armchair", 2 }, { "piano", 0 } }, spots = 4 },
	linen = { floor = CONCRETE, kind = "Small", light = "secours", items = { { "shelves", 3 }, { "laundryCart", 2 } }, spots = 3 },
	housekeeping = { floor = CONCRETE, kind = "Small", items = { { "laundryCart", 2 }, { "shelves", 2 }, { "lockers", 1 } }, spots = 3 },
	lockers = { floor = TILE_FLOOR, upper = TILE_UP, lower = TILE_LOW, kind = "Service", items = { { "lockers", 3 }, { "bench", 2 } }, spots = 3 },
	hammam = { floor = { Color = Color3.fromRGB(190, 204, 200), Material = M.Marble }, upper = SPA_UP, lower = SPA_LOW, kind = "Service", light = "secours", items = { { "steamBench", 2 }, { "plant", 1 } }, spots = 2 },
	sauna = { floor = SAUNA_W, upper = SAUNA_W, lower = SAUNA_W, kind = "Service", light = "applique", items = { { "saunaBench", 2 }, { "bench", 1 } }, spots = 2 },
	massage = { floor = TILE_FLOOR, upper = SPA_UP, lower = SPA_LOW, kind = "Service", items = { { "massageTable", 2 }, { "shelves", 1 }, { "plant", 1 } } },
	beauty = { floor = TILE_FLOOR, upper = SPA_UP, lower = SPA_LOW, kind = "Service", items = { { "vanity", 2 }, { "barberChair", 2 }, { "cabinet", 1 } } },
	infirmary = { floor = TILE_FLOOR, upper = TILE_UP, lower = TILE_LOW, kind = "Service", light = "secours", items = { { "massageTable", 1 }, { "cabinet", 2 }, { "shelves", 1 } } },
	technical = { floor = CONCRETE, upper = RAW_UP, lower = RAW_LOW, kind = "Service", light = "secours", items = { { "pipes", 1 }, { "shelves", 1 }, { "crates", 1 } }, spots = 2 },
	machinery = { floor = CONCRETE, upper = RAW_UP, lower = RAW_LOW, kind = "Service", light = "secours", items = { { "machinery", 2 }, { "pipes", 1 }, { "crates", 1 } }, spots = 3 },
	tropicalBar = { floor = TILE_FLOOR, upper = { Color = Color3.fromRGB(200, 222, 200) }, lower = { Color = Color3.fromRGB(120, 84, 50), Material = M.WoodPlanks }, kind = "Service", light = "applique", items = { { "counter", 1 }, { "plant", 5 }, { "roundTable", 2 }, { "barrels", 1 } }, spots = 4 },
	kitchen = { floor = TILE_FLOOR, upper = TILE_UP, lower = TILE_LOW, kind = "Service", items = { { "stove", 2 }, { "workIsland", 3 }, { "sink", 2 }, { "shelves", 2 } }, spots = 5 },
	pantry = { floor = TILE_FLOOR, upper = TILE_UP, lower = TILE_LOW, kind = "Service", items = { { "counter", 1 }, { "shelves", 2 }, { "laundryCart", 1 } }, spots = 3 },
	privateDining = { floor = PARQUET, upper = VELVET_UP, lower = PANEL_LOW, kind = "Suite", light = "lustre", items = { { "tableSet", 1 }, { "screenDivider", 1 }, { "wineRack", 1 }, { "painting", 2 }, { "plant", 1 } }, spots = 3 },
	wineCellar = { floor = CONCRETE, upper = CELLAR_UP, lower = CELLAR_UP, kind = "Service", light = "applique", items = { { "wineRack", 3 }, { "barrels", 2 } }, spots = 3 },
	grocery = { floor = TILE_FLOOR, kind = "Service", items = { { "shelves", 3 }, { "crates", 1 } }, spots = 3 },
	storage = { floor = CONCRETE, kind = "Small", light = "secours", items = { { "shelves", 2 }, { "crates", 2 }, { "barrels", 1 } }, spots = 3 },
	coldRoom = { floor = { Color = Color3.fromRGB(180, 196, 200), Material = M.DiamondPlate }, upper = { Color = Color3.fromRGB(200, 214, 220), Material = M.Metal }, lower = { Color = Color3.fromRGB(170, 186, 192), Material = M.Metal }, kind = "Service", light = "secours", items = { { "shelves", 3 }, { "crates", 1 } }, spots = 3 },
	dishwash = { floor = TILE_FLOOR, upper = TILE_UP, lower = TILE_LOW, kind = "Service", items = { { "sink", 2 }, { "shelves", 1 }, { "laundryCart", 1 } }, spots = 2 },
	terrace = { floor = TILE_FLOOR, upper = { Color = Color3.fromRGB(210, 226, 212) }, lower = { Color = Color3.fromRGB(40, 80, 64), Material = M.Marble }, kind = "Standard", light = "applique", items = { { "armchair", 2 }, { "coffeeTable", 1 }, { "plant", 3 } }, spots = 1 },
	default = { floor = WOOD_FLOOR, kind = "Standard", items = { { "shelves", 1 }, { "crates", 1 }, { "cabinet", 1 } } },
}
Interiors.STYLES = STYLES

---------------------------------------------------------------------------
-- Construction d'une pièce
---------------------------------------------------------------------------

local function ceilingLights(parent: Instance, info: Info, top: number, kind: string, rng: Random)
	local n = math.clamp(#info.cells, 1, 4)
	for k, p in kit.spread(info :: any, n, info.hub) do
		if kind == "lustre" then
			local hub = Geo.ball(parent, "ChandelierHub", Vector3.new(p.X, top - 2.2, p.Z), 1.2, Furniture.pr(C.brass, M.Metal, { CanCollide = false }))
			Geo.box(parent, "Chain", Vector3.new(p.X - 0.1, top - 1.8, p.Z - 0.1), Vector3.new(p.X + 0.1, top, p.Z + 0.1), Furniture.pr(C.brass, M.Metal, { CanCollide = false }))
			for j = 0, 5 do
				local a = j / 6 * math.pi * 2
				local cr = Geo.ball(parent, "Crystal", Vector3.new(p.X + math.cos(a) * 1.8, top - 2.8, p.Z + math.sin(a) * 1.8), 0.6, { CanCollide = false })
				local t = require(Config:WaitForChild("Lights")).get("lustre")
				cr.Color, cr.Material, cr.Transparency = t.glow, t.material, t.transparency
			end
			Geo.fixture(hub, "lustre", rng, k > 1 and rng:NextNumber() < 0.3)
			hub.Name = "CeilingLight"
		elseif kind == "applique" then
			local shade = Geo.cylinder(parent, "LampShade", Vector3.new(p.X, top - 0.6, p.Z), 1.1, 0.8, { CanCollide = false })
			Geo.fixture(shade, "applique", rng)
		elseif kind == "secours" then
			local box = Geo.box(parent, "EmergencyLight", Vector3.new(p.X - 0.6, top - 0.6, p.Z - 0.3), Vector3.new(p.X + 0.6, top - 0.05, p.Z + 0.3), { CanCollide = false }) :: Part
			Geo.fixture(box, "secours", rng)
		else
			local p0 = Geo.cylinder(parent, "CeilingLight", Vector3.new(p.X, top - 0.2, p.Z), 1.1, 0.3, { CanCollide = false })
			Geo.fixture(p0, "plafonnier", rng)
		end
	end
end
Interiors.ceilingLights = ceilingLights

-- Pose une liste de meubles avec le placeur ; renvoie les points de butin proposés
function Interiors.furnish(parent: Instance, pl: any, items: { { any } }, rng: Random, y: number): { Vector3 }
	local found: { { p: Vector3, owner: number } } = {}
	for _, req in items do
		local def = Furniture.ITEMS[req[1]]
		if not def then
			continue
		end
		for _ = 1, req[2] do
			local cf = kit.place(pl, def.w, def.d, def.wall, if def.wall then 0.8 else 1.4)
			if cf then
				local owner = #pl.occupied -- rectangle du meuble qu'on vient de poser
				for _, s in def.build(parent, cf, rng) do
					table.insert(found, { p = s, owner = owner })
				end
			end
		end
	end
	-- Un point posé au sol « devant » un meuble peut tomber sous un meuble placé après lui :
	-- on l'écarte s'il touche l'emprise d'un autre meuble (ou d'une zone réservée)
	local spots: { Vector3 } = {}
	for _, f in found do
		local s = f.p
		local ok = true
		if s.Y - y < 1.2 then
			local r = { s.X - 0.7, s.Z - 0.7, s.X + 0.7, s.Z + 0.7 }
			for oi, o in pl.occupied do
				if oi > pl.nLanes and oi ~= f.owner and kit.overlaps(r, o, 0) then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(spots, s)
		end
	end
	return spots
end

function Interiors.build(level: Instance, pf: any, m: any, i: number, env: Env)
	local style = STYLES[m.style or ""] or STYLES.default
	local info = Interiors.analyze(pf, m, i)
	local rng = env.rng
	local y, top = env.y, env.top
	local root = Instance.new("Model")
	root.Name = `Piece_{m.label or m.style or "?"}_{m.id}`
	root.Parent = level
	-- Sol et murs
	kit.floorFinish(root, info :: any, y, 0.08, style.floor)
	if style.upper then
		Interiors.lining(root, info, y, top, style.upper, style.lower, env.facadeOpenings)
	end
	if style.rug then
		Furniture.ITEMS.rug.build(root, CFrame.lookAt(Vector3.new(info.hub.X, y, info.hub.Z), Vector3.new(info.hub.X, y, info.hub.Z + 1)), rng)
	end
	-- Mobilier
	local pl = kit.newPlacer(info :: any, rng, y + 0.08)
	-- repères écrits dans la pièce (tableau électrique…) : place libre autour
	for _, mk in pf.marks or {} do
		local px, pz = O.X + mk.x, O.Z + mk.z
		if kit.insidePoint(info :: any, px, pz) then
			kit.reserve(pl, { px - 3, pz - 3.5, px + 3, pz + 3.5 })
		end
	end
	if m.style == "lifts" then
		Interiors.liftDoors(root, info, pl, y)
	end
	local spots = Interiors.furnish(root, pl, style.items, rng, y)
	ceilingLights(root, info, top, style.light or "plafonnier", rng)
	-- Butin : 2 de base, +1 par case en plus, +1 loin du chemin, +1 en impasse
	local count = (style.spots or 2) + math.min(#info.cells - 1, 2) + (if m.depth >= 2 then 1 else 0) + (if m.deadEnd then 1 else 0)
	-- Points valides : dans la pièce, à plus d'un stud de la ligne des murs (le point posé
	-- « devant » un meuble tourné vers le mur tomberait sinon dans la cloison)
	local valid: { Vector3 } = {}
	for _, s in spots do
		if kit.rectInside(info :: any, { s.X - 1, s.Z - 1, s.X + 1, s.Z + 1 }) then
			table.insert(valid, s)
		end
	end
	spots = valid
	if #spots == 0 then
		table.insert(spots, Vector3.new(info.hub.X + 2, y + 0.88, info.hub.Z + 2))
	end
	for k = 1, math.min(count, #spots) do
		env.spot(spots[k], style.kind)
	end
	-- Plaques : « 204 » pour une chambre, « SUITE FAMILIALE 212 », sinon le nom de la pièce
	local label = string.upper(m.label or "")
	local text = if m.number and m.label == "Chambre" then tostring(m.number) elseif m.number then `{label} {m.number}` else label
	Interiors.signs(root, info, y, text)
	return root
end

---------------------------------------------------------------------------
-- Ascenseurs hors service : portes de laiton fermées sur les murs latéraux
---------------------------------------------------------------------------

function Interiors.liftDoors(parent: Instance, info: Info, pl: any, y: number)
	local bb = info.bbox
	local zc = (bb[2] + bb[4]) / 2
	local brass = Furniture.pr(C.brass, M.Metal)
	local black = Furniture.pr(C.marbleBlack, M.Marble)
	for _, side in { { x = bb[1], n = 1 }, { x = bb[3], n = -1 } } do
		local face = side.x + side.n * 0.75
		local cf = CFrame.lookAt(Vector3.new(face, y, zc), Vector3.new(face + side.n, y, zc))
		-- encadrement de marbre noir, deux vantaux de laiton, éventail indicateur d'étage
		Geo.part(parent, "LiftFrame", Vector3.new(7.2, 10.2, 0.3), cf * CFrame.new(0, 5.1, 0.1), black)
		for _, x in { -1.45, 1.45 } do
			Geo.part(parent, "LiftDoor", Vector3.new(2.8, 8.4, 0.2), cf * CFrame.new(x, 4.3, -0.1), brass)
			Geo.part(parent, "LiftDoorPanel", Vector3.new(1.6, 6.4, 0.06), cf * CFrame.new(x, 4.4, -0.22), Furniture.pr(C.gold, M.Metal, { CanCollide = false }))
		end
		Furniture.fanMotif(parent, cf * CFrame.new(0, 9.4, -0.15), 1.1, C.brass)
		Geo.plate(parent, "LiftSign", (cf * CFrame.new(0, 6.6, -0.32)).Position, side.n * Vector3.xAxis, Vector2.new(4.6, 0.8), "HORS SERVICE", Color3.fromRGB(255, 120, 90), Color3.fromRGB(30, 24, 22))
		kit.reserve(pl, { math.min(face, face + side.n * 5) - 0.5, zc - 4, math.max(face, face + side.n * 5) + 0.5, zc + 4 })
	end
end

---------------------------------------------------------------------------
-- Grands espaces écrits
---------------------------------------------------------------------------

local function W(x: number, z: number, y: number): Vector3
	return Vector3.new(O.X + x, y, O.Z + z)
end

local function railing(parent: Instance, a: Vector3, b: Vector3, height: number)
	-- garde-corps Art déco : verre, main courante de laiton, poteaux tous les 8 studs
	local glass = { Color = Color3.fromRGB(150, 180, 190), Material = M.Glass, Transparency = 0.6 }
	local brass = Furniture.pr(C.brass, M.Metal)
	Geo.box(parent, "RailGlass", a + Vector3.new(0, 0.3, 0), b + Vector3.new(0, height - 0.3, 0), glass)
	Geo.box(parent, "RailTop", a + Vector3.new(0, height - 0.3, 0), b + Vector3.new(0, height, 0), brass)
	Geo.box(parent, "RailFoot", a, b + Vector3.new(0, 0.3, 0), Furniture.pr(C.marbleBlack, M.Marble))
	local len = math.max(math.abs(b.X - a.X), math.abs(b.Z - a.Z))
	local alongX = math.abs(b.X - a.X) > math.abs(b.Z - a.Z)
	local count = math.max(1, math.floor(len / 8 + 0.5))
	for k = 0, count do
		local t = k / count
		local p = a:Lerp(b, t)
		local q = if alongX then Vector3.new(p.X, a.Y, (a.Z + b.Z) / 2) else Vector3.new((a.X + b.X) / 2, a.Y, p.Z)
		Geo.box(parent, "RailPost", q - Vector3.new(0.35, 0, 0.35), q + Vector3.new(0.35, height + 0.5, 0.35), brass)
		Geo.ball(parent, "RailFinial", q + Vector3.new(0, height + 0.75, 0), 0.6, Furniture.pr(C.gold, M.Metal, { CanCollide = false }))
	end
end
Interiors.railing = railing

local function sconce(parent: Instance, pos: Vector3, facing: Vector3, rng: Random)
	local cf = CFrame.lookAt(pos, pos + facing)
	Geo.part(parent, "SconcePlate", Vector3.new(0.9, 1.4, 0.12), cf, Furniture.pr(C.brass, M.Metal, { CanCollide = false }))
	local shade = Geo.part(parent, "Sconce", Vector3.new(1.1, 0.9, 0.6), cf * CFrame.new(0, 0.5, -0.4), { CanCollide = false })
	Geo.fixture(shade, "applique", rng)
end

local function lounge(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- cf au pied du doublage, face à la pièce : canapé dos au mur, table basse, deux fauteuils
	-- en vis-à-vis, tapis
	local out: { Vector3 } = {}
	Furniture.ITEMS.rug.build(parent, cf * CFrame.new(0, 0, -4.2), rng)
	for _, s in Furniture.ITEMS.sofa.build(parent, cf * CFrame.new(0, 0, -1.5), rng) do
		table.insert(out, s)
	end
	for _, s in Furniture.ITEMS.coffeeTable.build(parent, cf * CFrame.new(0, 0, -4.6), rng) do
		table.insert(out, s)
	end
	for _, x in { -2.2, 2.2 } do
		Furniture.ITEMS.armchair.build(parent, cf * CFrame.new(x, 0, -7.6) * CFrame.Angles(0, math.rad(180), 0), rng)
	end
	return out
end

-- n points tirés sans remise
local function pick(rng: Random, list: { Vector3 }, n: number): { Vector3 }
	local pool = table.clone(list)
	local out = {}
	for _ = 1, math.min(n, #pool) do
		table.insert(out, table.remove(pool, rng:NextInteger(1, #pool)))
	end
	return out
end

function Interiors.grandHall(level: Instance, pf: any, m: any, i: number, env: Env): Model
	local rng = env.rng
	local y, top = env.y, env.top
	local fy = y + 0.08
	local root = Instance.new("Model")
	root.Name = "GrandHall"
	root.Parent = level
	local info = Interiors.analyze(pf, m, i)
	local brass = Furniture.pr(C.brass, M.Metal)
	local black = Furniture.pr(C.marbleBlack, M.Marble)
	local visual = function(p: { [string]: any }): { [string]: any }
		local q = table.clone(p)
		q.CanCollide = false
		q.CanQuery = false
		return q
	end

	-- Sol de marbre crème, murs de marbre clair sur soubassement noir
	kit.floorFinish(root, info :: any, y, 0.08, { Color = Color3.fromRGB(230, 224, 210), Material = M.Marble })
	Interiors.lining(root, info, y, top, { Color = Color3.fromRGB(226, 214, 186), Material = M.Marble }, { Color = C.marbleBlack, Material = M.Marble }, env.facadeOpenings)

	-- Médaillon sous le lustre et tapis rouge de l'entrée à l'escalier d'honneur
	local med = W(64, 20, 0)
	local disc = function(name: string, r: number, h: number, props: { [string]: any })
		Geo.cylinder(root, name, Vector3.new(med.X, h, med.Z), r, 0.05, visual(props))
	end
	disc("Medallion", 9, fy + 0.02, black)
	disc("MedallionRing", 8.3, fy + 0.05, brass)
	disc("MedallionCore", 7.6, fy + 0.08, { Color = Color3.fromRGB(236, 230, 214), Material = M.Marble })
	for k = 0, 7 do
		Geo.part(root, "MedallionRay", Vector3.new(0.7, 0.05, 14), CFrame.new(med.X, fy + 0.11, med.Z) * CFrame.Angles(0, math.rad(k * 22.5), 0), visual(if k % 2 == 0 then black else brass))
	end
	Geo.box(root, "RedCarpet", W(60, 1.4, fy + 0.1), W(68, 30.6, fy + 0.16), visual({ Color = Color3.fromRGB(128, 18, 30), Material = M.Fabric }))
	for _, x in { 59.6, 68 } do
		Geo.box(root, "CarpetBorder", W(x, 1.4, fy + 0.1), W(x + 0.4, 30.6, fy + 0.17), visual(Furniture.pr(C.gold, M.Fabric)))
	end

	-- Départ de la partie, mot d'accueil au-dessus de la porte
	env.mark("HotelStart", "HotelStart", W(64, 9, y + 3), { LookX = 0, LookZ = 1 })
	Geo.plate(root, "Welcome", W(64, 1.3, y + 11.4), Vector3.new(0, 0, 1), Vector2.new(14, 1.6), "BIENVENUE AU GRAND HÔTEL MARÉE", Color3.fromRGB(255, 215, 140))

	-- Réception (bas-côté Est) : comptoir de marbre noir, cannelures de laiton, casier à clés
	local dx0, dx1, dz0, dz1 = 88, 90.4, 22, 42
	Geo.box(root, "ReceptionDesk", W(dx0, dz0, fy), W(dx1, dz1, y + 3.6), Furniture.pr(C.woodDark, M.Wood))
	Geo.box(root, "ReceptionTop", W(dx0 - 0.3, dz0 - 0.3, y + 3.6), W(dx1 + 0.2, dz1 + 0.3, y + 3.9), black)
	for z = dz0 + 1.5, dz1 - 1, 2.5 do
		Geo.box(root, "DeskFlute", W(dx0 - 0.1, z - 0.12, fy + 0.4), W(dx0, z + 0.12, y + 3.4), visual(brass))
	end
	Geo.part(root, "Bell", Vector3.new(0.7, 0.45, 0.7), CFrame.new(W(dx0 + 0.9, 29, y + 4.13)), brass)
	Furniture.lamp(root, W(dx0 + 1.2, 39.5, y + 3.9), rng)
	local rack = Geo.box(root, "KeyRack", W(94.6, 25, y + 3.4), W(95.4, 39, y + 9.2), Furniture.pr(C.woodDark, M.Wood))
	local _ = rack
	for row = 0, 3 do
		for col = 0, 6 do
			local p = W(94.5, 26 + col * 2, y + 4.2 + row * 1.35)
			Geo.box(root, "KeyCubby", p + Vector3.new(-0.06, 0, -0.8), p + Vector3.new(0, 1.15, 0.8), visual(Furniture.pr(C.wood, M.Wood)))
			if rng:NextNumber() < 0.55 then
				Geo.part(root, "KeyTag", Vector3.new(0.08, 0.55, 0.3), CFrame.new(p + Vector3.new(-0.12, 0.45, rng:NextNumber(-0.4, 0.4))), visual(brass))
			end
		end
	end
	Geo.plate(root, "ReceptionSign", W(95.1, 32, y + 10.5), Vector3.new(-1, 0, 0), Vector2.new(10, 1.6), "RÉCEPTION", Color3.fromRGB(255, 215, 140), Color3.fromRGB(26, 22, 20))
	-- Passe-partout posé sur le comptoir (Objectives) et premier trésor, facile
	env.mark("LootSpawn_Reception", "LootSpawn", W(dx0 + 1, 34, y + 3.9 + 0.8), {
		Floor = i,
		Room = `F{i}Reception`,
		RoomKind = "Reception",
		Depth = 0,
		DeadEnd = false,
		KeySpot = true,
	})
	env.mark("FirstItem", "FirstItem", W(dx0 + 1, 25, y + 3.9 + 0.8), { Floor = 1, Room = "Hall", RoomKind = "Hall" })

	-- Salon d'attente (bas-côté Ouest), sous la mezzanine : deux salons, piano à queue dans la nef
	local spots: { Vector3 } = {}
	for _, z in { 26, 46 } do
		local cf = CFrame.lookAt(W(32.7, z, fy), W(40, z, fy))
		for _, s in lounge(root, cf, rng) do
			table.insert(spots, s)
		end
		Furniture.ITEMS.painting.build(root, CFrame.lookAt(W(33.2, z, fy), W(40, z, fy)), rng)
		sconce(root, W(32.75, z - 6, y + 7.2), Vector3.new(1, 0, 0), rng)
		sconce(root, W(32.75, z + 6, y + 7.2), Vector3.new(1, 0, 0), rng)
	end
	for _, s in Furniture.ITEMS.piano.build(root, CFrame.lookAt(W(52.4, 15.5, fy), W(60, 15.5, fy)), rng) do
		table.insert(spots, s)
	end
	-- Palmiers en vasques de marbre : entrée, pied de l'escalier, bout des bas-côtés
	for _, p in { { 50.5, 4 }, { 77.5, 4 }, { 50.6, 28.8 }, { 77.4, 28.8 }, { 34.5, 16.5 }, { 34.5, 57 }, { 93.5, 16.5 }, { 93.5, 57 } } do
		Furniture.ITEMS.plant.build(root, CFrame.new(W(p[1], p[2], fy)), rng)
	end
	-- Chariot à bagages abandonné près de l'entrée, côté réception
	for _, s in Furniture.ITEMS.luggageCart.build(root, CFrame.lookAt(W(76, 12, fy), W(76, 4, fy)), rng) do
		table.insert(spots, s)
	end
	for _, s in Furniture.ITEMS.luggagePile.build(root, CFrame.lookAt(W(91, 50, fy), W(84, 50, fy)), rng) do
		table.insert(spots, s)
	end
	-- Lustres des bas-côtés (sous la mezzanine)
	local smallInfo = { cells = {}, hub = W(40, 36, 0) } :: any
	local _ = smallInfo
	for _, p in { { 40, 12 }, { 40, 36 }, { 40, 56 }, { 88, 12 }, { 88, 46 } } do
		local hub = Geo.ball(root, "CeilingLight", W(p[1], p[2], top - 2), 1.2, Furniture.pr(C.brass, M.Metal, { CanCollide = false }))
		Geo.box(root, "Chain", W(p[1] - 0.1, p[2] - 0.1, top - 1.6), W(p[1] + 0.1, p[2] + 0.1, top), Furniture.pr(C.brass, M.Metal, { CanCollide = false }))
		Geo.fixture(hub, "lustre", rng, false)
	end
	-- Butin du hall : un peu, bien en vue
	for k = 1, math.min(4, #spots) do
		env.spot(spots[k], "Hall")
	end
	return root
end

function Interiors.mezzanine(level: Instance, pf: any, m: any, i: number, env: Env): Model
	local rng = env.rng
	local y, top = env.y, env.top
	local fy = y + 0.08
	local root = Instance.new("Model")
	root.Name = "Mezzanine"
	root.Parent = level
	local info = Interiors.analyze(pf, m, i)
	local voids: { { number } } = {}
	for _, v in pf.voids or {} do
		table.insert(voids, { O.X + v[1], O.Z + v[2], O.X + v[3], O.Z + v[4] })
	end
	local ar = pf.modules[pf.arrival]
	local holes = table.clone(voids)
	table.insert(holes, { O.X + ar.x0 * CELL, O.Z + ar.z0 * CELL, O.X + (ar.x0 + ar.w) * CELL, O.Z + (ar.z0 + ar.h) * CELL })

	-- Moquette bordeaux à motif (sans recouvrir le vide)
	local carpet = { Color = Color3.fromRGB(104, 26, 38), Material = M.Carpet }
	for _, c in info.cells do
		local r = { O.X + c[1] * CELL, O.Z + c[2] * CELL, O.X + (c[1] + 1) * CELL, O.Z + (c[2] + 1) * CELL }
		Geo.fillRect(r, holes, function(x0, z0, x1, z1)
			Geo.box(root, "MezzCarpet", Vector3.new(x0, y, z0), Vector3.new(x1, fy, z1), carpet)
		end)
	end
	Interiors.lining(root, info, y, top, { Color = Color3.fromRGB(46, 92, 76), Material = M.Fabric }, { Color = C.woodDark, Material = M.Wood }, env.facadeOpenings)

	-- Garde-corps et frise du bord de dalle (vus d'en bas depuis le hall)
	local vx0, vz0, vx1, vz1 = math.huge, math.huge, -math.huge, -math.huge
	for _, h in holes do
		vx0, vz0, vx1, vz1 = math.min(vx0, h[1]), math.min(vz0, h[2]), math.max(vx1, h[3]), math.max(vz1, h[4])
	end
	railing(root, Vector3.new(vx0 - 0.8, fy, vz0 - 0.8), Vector3.new(vx1 + 0.8, fy, vz0 - 0.4), 3.4)
	railing(root, Vector3.new(vx0 - 0.8, fy, vz0 - 0.8), Vector3.new(vx0 - 0.4, fy, vz1), 3.4)
	railing(root, Vector3.new(vx1 + 0.4, fy, vz0 - 0.8), Vector3.new(vx1 + 0.8, fy, vz1), 3.4)
	local frieze = { Color = Color3.fromRGB(226, 214, 186), Material = M.Marble }
	local band = Furniture.pr(C.brass, M.Metal, { CanCollide = false })
	for _, seg in {
		{ Vector3.new(vx0 - 0.2, 0, vz0 - 0.2), Vector3.new(vx1 + 0.2, 0, vz0 + 0.3) },
		{ Vector3.new(vx0 - 0.2, 0, vz0 - 0.2), Vector3.new(vx0 + 0.3, 0, vz1) },
		{ Vector3.new(vx1 - 0.3, 0, vz0 - 0.2), Vector3.new(vx1 + 0.2, 0, vz1) },
	} do
		Geo.box(root, "MezzFrieze", seg[1] + Vector3.new(0, y - 2.2, 0), seg[2] + Vector3.new(0, y + 0.06, 0), frieze)
		Geo.box(root, "MezzFriezeBand", seg[1] + Vector3.new(0, y - 1.5, 0) - Vector3.new(0.06, 0, 0.06), seg[2] + Vector3.new(0, y - 1.2, 0) + Vector3.new(0.06, 0, 0.06), band)
	end

	-- Bras de la mezzanine : fauteuils et guéridons contre les murs, vue sur le hall
	local spots: { Vector3 } = {}
	for _, wing in { { x = 32, n = 1 }, { x = 96, n = -1 } } do
		local face = wing.x + wing.n * 0.75
		for _, z in { 24, 40, 54 } do
			local cf = CFrame.lookAt(Vector3.new(O.X + face + wing.n * 1.5, fy, O.Z + z), Vector3.new(O.X + face + wing.n * 10, fy, O.Z + z))
			Furniture.ITEMS.armchair.build(root, cf * CFrame.new(-2, 0, 0) * CFrame.Angles(0, math.rad(-15), 0), rng)
			Furniture.ITEMS.armchair.build(root, cf * CFrame.new(2, 0, 0) * CFrame.Angles(0, math.rad(15), 0), rng)
			local tbl = Geo.cylinder(root, "Gueridon", (cf * CFrame.new(0, 1.3, 0.2)).Position, 0.9, 0.15, Furniture.pr(C.marbleBlack, M.Marble))
			Geo.box(root, "GueridonFoot", (cf * CFrame.new(0, 0, 0.2)).Position - Vector3.new(0.2, 0, 0.2), (cf * CFrame.new(0, 1.25, 0.2)).Position + Vector3.new(0.2, 0, 0.2), Furniture.pr(C.brass, M.Metal))
			table.insert(spots, tbl.Position + Vector3.new(0, 0.85, 0))
			Furniture.ITEMS.painting.build(root, CFrame.lookAt(Vector3.new(O.X + wing.x + wing.n * 1.2, fy, O.Z + z), Vector3.new(O.X + wing.x + wing.n * 5, fy, O.Z + z)), rng)
			sconce(root, Vector3.new(O.X + face, y + 7.4, O.Z + z + 7.5), Vector3.new(wing.n, 0, 0), rng)
		end
		Furniture.ITEMS.plant.build(root, CFrame.new(Vector3.new(O.X + wing.x + wing.n * 2.4, fy, O.Z + 62)), rng)
	end
	for _, s in Furniture.ITEMS.laundryCart.build(root, CFrame.lookAt(W(91, 31, fy), W(91, 40, fy)), rng) do
		table.insert(spots, s)
	end
	Furniture.ITEMS.plant.build(root, CFrame.new(W(50.5, 2.6, fy)), rng)
	Furniture.ITEMS.plant.build(root, CFrame.new(W(77.5, 2.6, fy)), rng)
	for _, s in pick(rng, spots, 3) do
		env.spot(s, "Hall")
	end
	return root
end

---------------------------------------------------------------------------
-- Étage 3 · Piscine couverte (lot C)
---------------------------------------------------------------------------

local EXIT_GREEN = Color3.fromRGB(90, 255, 140)
local POOL = { x0 = 46, x1 = 82, z0 = 18, z1 = 50 } -- bassin, coordonnées du plan (studs)

-- Éclairage « du réseau » : éteint pendant la coupure de l'étage, rallumé par le fusible
-- (Objectives.setFloorPower lit l'étiquette FloorLight)
local function powered(part: BasePart, floor: number)
	part:AddTag("FloorLight")
	part:SetAttribute("Floor", floor)
end

function Interiors.pool(level: Instance, pf: any, m: any, i: number, env: Env): Model
	local rng = env.rng
	local y, top = env.y, env.top
	local fy = y + 0.08
	local root = Instance.new("Model")
	root.Name = "Piscine"
	root.Parent = level
	local info = Interiors.analyze(pf, m, i)
	local brass = Furniture.pr(C.brass, M.Metal)
	local visual = function(p: { [string]: any }): { [string]: any }
		local q = table.clone(p)
		q.CanCollide = false
		q.CanQuery = false
		return q
	end

	-- Carrelage crème, murs de faïence vert d'eau sur soubassement de marbre vert
	kit.floorFinish(root, info :: any, y, 0.08, { Color = Color3.fromRGB(232, 228, 214), Material = M.CeramicTiles })
	Interiors.lining(root, info, y, top, { Color = Color3.fromRGB(206, 224, 216), Material = M.CeramicTiles }, { Color = Color3.fromRGB(30, 94, 86), Material = M.Marble }, env.facadeOpenings)

	-- Bassin surélevé à l'ancienne : margelle de marbre, fond de mosaïque, eau translucide
	local x0, x1, z0, z1 = POOL.x0, POOL.x1, POOL.z0, POOL.z1
	local RIM, RIM_H = 1.2, 1.3
	local rim = Furniture.pr(C.marble, M.Marble)
	Geo.box(root, "PoolRim", W(x0, z0, fy), W(x1, z0 + RIM, y + RIM_H), rim)
	Geo.box(root, "PoolRim", W(x0, z1 - RIM, fy), W(x1, z1, y + RIM_H), rim)
	Geo.box(root, "PoolRim", W(x0, z0 + RIM, fy), W(x0 + RIM, z1 - RIM, y + RIM_H), rim)
	Geo.box(root, "PoolRim", W(x1 - RIM, z0 + RIM, fy), W(x1, z1 - RIM, y + RIM_H), rim)
	-- frise de mosaïque verte et filet de laiton sur la face extérieure de la margelle
	local frieze = visual({ Color = Color3.fromRGB(30, 110, 100), Material = M.CeramicTiles })
	local band = visual(brass)
	Geo.box(root, "PoolFrieze", W(x0, z0 - 0.06, fy + 0.2), W(x1, z0, y + 0.9), frieze)
	Geo.box(root, "PoolFrieze", W(x0, z1, fy + 0.2), W(x1, z1 + 0.06, y + 0.9), frieze)
	Geo.box(root, "PoolFrieze", W(x0 - 0.06, z0, fy + 0.2), W(x0, z1, y + 0.9), frieze)
	Geo.box(root, "PoolFrieze", W(x1, z0, fy + 0.2), W(x1 + 0.06, z1, y + 0.9), frieze)
	Geo.box(root, "PoolBand", W(x0, z0 - 0.1, y + 0.95), W(x1, z0, y + 1.05), band)
	Geo.box(root, "PoolBand", W(x0, z1, y + 0.95), W(x1, z1 + 0.1, y + 1.05), band)
	Geo.box(root, "PoolBand", W(x0 - 0.1, z0, y + 0.95), W(x0, z1, y + 1.05), band)
	Geo.box(root, "PoolBand", W(x1, z0, y + 0.95), W(x1 + 0.1, z1, y + 1.05), band)
	local ix0, ix1, iz0, iz1 = x0 + RIM, x1 - RIM, z0 + RIM, z1 - RIM
	Geo.box(root, "PoolBottom", W(ix0, iz0, fy), W(ix1, iz1, fy + 0.04), visual({ Color = Color3.fromRGB(22, 84, 92), Material = M.CeramicTiles }))
	for _, x in { 52, 58, 70, 76 } do
		Geo.box(root, "PoolLane", W(x - 0.3, iz0 + 3, fy + 0.04), W(x + 0.3, iz1 - 3, fy + 0.08), visual({ Color = Color3.fromRGB(14, 40, 48), Material = M.CeramicTiles }))
	end
	-- soleil Art déco au fond du bassin
	local mid = W(64, (z0 + z1) / 2, 0)
	Geo.cylinder(root, "PoolSun", Vector3.new(mid.X, fy + 0.1, mid.Z), 3.4, 0.04, visual(Furniture.pr(C.gold, M.CeramicTiles)))
	for k = 0, 7 do
		Geo.part(root, "PoolSunRay", Vector3.new(0.6, 0.04, 13), CFrame.new(mid.X, fy + 0.06, mid.Z) * CFrame.Angles(0, math.rad(k * 22.5), 0), visual(Furniture.pr(if k % 2 == 0 then C.gold else Color3.fromRGB(14, 40, 48), M.CeramicTiles)))
	end
	Geo.box(root, "PoolWater", W(ix0, iz0, fy + 0.14), W(ix1, iz1, y + 1.0), visual({ Color = Color3.fromRGB(52, 140, 150), Material = M.SmoothPlastic, Transparency = 0.38, Reflectance = 0.12 }))
	-- projecteurs immergés (réseau)
	for _, z in { 26, 34, 42 } do
		local glow = Geo.part(root, "PoolGlow", Vector3.new(1.2, 0.3, 1.2), CFrame.new(W(64, z, fy + 0.3)), visual({ Color = Color3.fromRGB(120, 230, 240), Material = M.Neon, Transparency = 0.4 }))
		Geo.light(glow, Color3.fromRGB(110, 220, 230), 2.2, 16)
		powered(glow, i)
	end
	-- échelles de laiton sur les deux grands côtés
	for _, side in { { x = x0, n = 1 }, { x = x1, n = -1 } } do
		for _, dz in { -0.9, 0.9 } do
			local p = W(side.x + side.n * 0.6, 34 + dz, 0)
			Geo.box(root, "LadderRail", Vector3.new(p.X - 0.1, fy, p.Z - 0.1), Vector3.new(p.X + 0.1, y + 3.2, p.Z + 0.1), visual(brass))
		end
		Geo.box(root, "LadderTop", W(side.x + side.n * 0.6 - 0.1, 33, y + 3.1), W(side.x + side.n * 0.6 + 0.1, 35, y + 3.3), visual(brass))
	end
	-- plongeoir au milieu du petit côté Nord
	Geo.box(root, "DivingBase", W(62.6, z1 + 0.2, fy), W(65.4, z1 + 3.6, y + 1.9), Furniture.pr(C.cream, M.Concrete))
	Geo.part(root, "DivingBoard", Vector3.new(1.8, 0.25, 7.6), CFrame.new(W(64, z1 + 0.2, y + 2.05)), Furniture.pr(Color3.fromRGB(40, 120, 116), M.Wood))
	for _, dx in { -1.25, 1.25 } do
		Geo.box(root, "DivingRail", W(64 + dx - 0.08, z1 + 1.2, y + 1.9), W(64 + dx + 0.08, z1 + 3.4, y + 4.4), visual(brass))
	end

	-- Quatre colonnes Art déco aux angles du bassin (fût crème, bague et chapiteau de laiton)
	for _, c in { { 44, 18.2 }, { 84, 18.2 }, { 44, 49.8 }, { 84, 49.8 } } do
		local p = W(c[1], c[2], 0)
		Geo.box(root, "ColumnBase", Vector3.new(p.X - 1.5, fy, p.Z - 1.5), Vector3.new(p.X + 1.5, y + 1.0, p.Z + 1.5), Furniture.pr(C.marbleBlack, M.Marble))
		Geo.box(root, "Column", Vector3.new(p.X - 1.1, y + 1.0, p.Z - 1.1), Vector3.new(p.X + 1.1, top - 1.2, p.Z + 1.1), Furniture.pr(C.cream, M.Marble))
		Geo.box(root, "ColumnBand", Vector3.new(p.X - 1.16, y + 3.4, p.Z - 1.16), Vector3.new(p.X + 1.16, y + 3.8, p.Z + 1.16), visual(brass))
		Geo.box(root, "ColumnCap", Vector3.new(p.X - 1.4, top - 1.2, p.Z - 1.4), Vector3.new(p.X + 1.4, top - 0.6, p.Z + 1.4), brass)
		Geo.box(root, "ColumnCap", Vector3.new(p.X - 1.7, top - 0.6, p.Z - 1.7), Vector3.new(p.X + 1.7, top, p.Z + 1.7), Furniture.pr(C.cream, M.Marble))
	end

	-- Verrière Art déco au-dessus du bassin : caisson, vitres éclairées (réseau), meneaux
	local vx0, vx1, vz0, vz1 = x0 + 1, x1 - 1, z0 + 1, z1 - 1
	Geo.box(root, "SkylightFrame", W(vx0 - 1.2, vz0 - 1.2, top - 0.8), W(vx1 + 1.2, vz0, top), Furniture.pr(C.cream, M.SmoothPlastic))
	Geo.box(root, "SkylightFrame", W(vx0 - 1.2, vz1, top - 0.8), W(vx1 + 1.2, vz1 + 1.2, top), Furniture.pr(C.cream, M.SmoothPlastic))
	Geo.box(root, "SkylightFrame", W(vx0 - 1.2, vz0, top - 0.8), W(vx0, vz1, top), Furniture.pr(C.cream, M.SmoothPlastic))
	Geo.box(root, "SkylightFrame", W(vx1, vz0, top - 0.8), W(vx1 + 1.2, vz1, top), Furniture.pr(C.cream, M.SmoothPlastic))
	local NX, NZ = 4, 4
	local pw, pd = (vx1 - vx0) / NX, (vz1 - vz0) / NZ
	for a = 0, NX - 1 do
		for b = 0, NZ - 1 do
			local px0, pz0 = vx0 + a * pw, vz0 + b * pd
			local tint = if (a + b) % 2 == 0 then Color3.fromRGB(200, 226, 232) else Color3.fromRGB(176, 214, 206)
			local pane = Geo.box(root, "SkylightPane", W(px0, pz0, top - 0.3), W(px0 + pw, pz0 + pd, top - 0.1), visual({ Color = tint, Material = M.Neon, Transparency = 0.25 })) :: Part
			powered(pane, i)
			if (a == 1 or a == 2) and (b == 1 or b == 2) and (a + b) % 2 == 1 then
				local s = Instance.new("SpotLight")
				s.Face = Enum.NormalId.Bottom
				s.Angle = 100
				s.Range = 26
				s.Brightness = 1.6
				s.Color = Color3.fromRGB(196, 226, 236)
				s.Parent = pane
			end
			-- losange de laiton au centre de chaque vitre
			Geo.part(root, "SkylightDiamond", Vector3.new(1.6, 0.06, 1.6), CFrame.new(W(px0 + pw / 2, pz0 + pd / 2, top - 0.34)) * CFrame.Angles(0, math.rad(45), 0), visual(brass))
		end
	end
	for a = 1, NX - 1 do
		Geo.box(root, "SkylightMullion", W(vx0 + a * pw - 0.18, vz0, top - 0.6), W(vx0 + a * pw + 0.18, vz1, top - 0.3), visual(brass))
	end
	for b = 1, NZ - 1 do
		Geo.box(root, "SkylightMullion", W(vx0, vz0 + b * pd - 0.18, top - 0.6), W(vx1, vz0 + b * pd + 0.18, top - 0.3), visual(brass))
	end

	-- Appliques murales (réseau) et blocs de secours (batterie, toujours allumés)
	for _, s in { { 32.75, 22, 1 }, { 32.75, 56, 1 }, { 95.25, 56, -1 }, { 95.25, 12 + 16, -1 } } do
		local pos = W(s[1], s[2], y + 7.4)
		local cf = CFrame.lookAt(pos, pos + Vector3.new(s[3], 0, 0))
		Geo.part(root, "SconcePlate", Vector3.new(0.9, 1.4, 0.12), cf, Furniture.pr(C.brass, M.Metal, { CanCollide = false }))
		local shade = Geo.part(root, "Sconce", Vector3.new(1.1, 0.9, 0.6), cf * CFrame.new(0, 0.5, -0.4), { CanCollide = false })
		Geo.fixture(shade, "applique", rng)
		powered(shade, i)
	end
	for _, d in info.doors do
		if d.kind == "double" or d.other and d.other.kind == "Terrace" then
			-- bloc de secours à côté du chambranle (l'enseigne occupe le linteau)
			local along = Vector3.new(-d.n.Z, 0, d.n.X)
			local p = d.p + d.n * 0.85 + along * (d.width / 2 + 1.3) + Vector3.new(0, y + 8.4, 0)
			local box = Geo.part(root, "EmergencyLight", Vector3.new(1.4, 0.5, 0.3), CFrame.lookAt(p, p + d.n), { CanCollide = false, CanQuery = false })
			Geo.fixture(box, "secours", rng)
		end
		if d.other and d.other.kind == "Terrace" then
			-- Sortie intermédiaire : enseigne verte, lisible depuis tout le bassin
			Geo.plate(root, "ExitSign", d.p + d.n * 0.95 + Vector3.new(0, y + 11.5, 0), d.n, Vector2.new(10, 1.2), "SORTIE DE SECOURS · BALCON", EXIT_GREEN, Color3.fromRGB(16, 30, 22))
		end
	end

	-- Plage Sud, le long des fenêtres : transats par paires sous parasol, serviettes, palmiers
	local spots: { Vector3 } = {}
	local function add(list: { Vector3 })
		for _, s in list do
			table.insert(spots, s)
		end
	end
	for _, pair in { { 37, 41.4 }, { 51, 55.4 }, { 72.6, 77 } } do
		for _, x in pair do
			add(Furniture.ITEMS.lounger.build(root, CFrame.lookAt(W(x, 7.6, fy), W(x, 12, fy)), rng))
		end
		Furniture.ITEMS.parasol.build(root, CFrame.new(W((pair[1] + pair[2]) / 2, 4.6, fy)), rng)
	end
	add(Furniture.ITEMS.towelStack.build(root, CFrame.lookAt(W(64, 2.6, fy), W(64, 10, fy)), rng))
	for _, p in { { 59.5, 3.6 }, { 68.5, 3.6 }, { 34.6, 61 }, { 93.4, 61 } } do
		Furniture.ITEMS.plant.build(root, CFrame.new(W(p[1], p[2], fy)), rng)
	end
	-- Plage Ouest : chaise du maître-nageur face au bassin, banc contre le mur
	add(Furniture.ITEMS.lifeguardChair.build(root, CFrame.lookAt(W(39, 26, fy), W(46, 26, fy)), rng))
	add(Furniture.ITEMS.bench.build(root, CFrame.lookAt(W(34, 12, fy), W(40, 12, fy)), rng))
	-- Plage Est : desserte à serviettes contre le mur, au Nord des portes
	add(Furniture.ITEMS.towelStack.build(root, CFrame.lookAt(W(94, 55, fy), W(88, 55, fy)), rng))

	for _, s in pick(rng, spots, 5) do
		env.spot(s, "Center")
	end
	return root
end

-- Palier de l'accès VIP (étage 3) : enseigne au-dessus de l'arche, éteinte tant que le
-- tableau électrique n'a pas son fusible ; annonce du point de non-retour.
function Interiors.vip(level: Instance, pf: any, m: any, i: number, env: Env): Model
	local y, top = env.y, env.top
	local root = Instance.new("Model")
	root.Name = "AccesVIP"
	root.Parent = level
	local info = Interiors.analyze(pf, m, i)
	local GOLD_TXT = Color3.fromRGB(255, 214, 120)
	for _, d in info.doors do
		if d.kind == "wide" and d.other and d.other.kind == "Gallery" then
			-- côté galerie, sur le linteau de l'arche
			local out = -d.n
			local p = d.p + out * 0.65 + Vector3.new(0, y + 12, 0)
			Geo.plate(root, "VipSign", p, out, Vector2.new(14, 1.5), "ACCÈS VIP · SUITES PRÉSIDENTIELLES", GOLD_TXT, Color3.fromRGB(18, 16, 20))
			local strip = Geo.part(root, "VipNeon", Vector3.new(14.4, 0.16, 0.16), CFrame.lookAt(p - Vector3.new(0, 0.95, 0) + out * 0.05, p - Vector3.new(0, 0.95, 0) + out), { Color = C.gold, Material = M.Neon, CanCollide = false, CanQuery = false })
			Geo.light(strip, Color3.fromRGB(255, 200, 120), 1.6, 12)
			powered(strip, i)
		end
	end
	-- Panneau suspendu au milieu du palier, face à l'arche : plus de sortie avant le toit
	local cx = O.X + (m.x0 + 0.5) * CELL
	local cz = O.Z + (m.z0 + 0.5) * CELL
	local hang = Vector3.new(cx, y + 10.4, cz - 2)
	Geo.plate(root, "NoReturnSign", hang, Vector3.new(0, 0, -1), Vector2.new(10, 1.3), "↑ SORTIE SUIVANTE : TOIT", Color3.fromRGB(255, 120, 100), Color3.fromRGB(20, 16, 18))
	for _, dx in { -4.6, 4.6 } do
		Geo.box(root, "SignChain", Vector3.new(cx + dx - 0.06, y + 11.05, cz - 2.06), Vector3.new(cx + dx + 0.06, top, cz - 1.94), Furniture.pr(C.brass, M.Metal, { CanCollide = false, CanQuery = false }))
	end
	-- Cordons de velours le long du mur, comme à l'entrée d'un salon privé
	local wallX = O.X + (m.x0 + 1) * CELL - 1.6
	for k = 0, 2 do
		local z = O.Z + m.z0 * CELL + 3 + k * 5
		Geo.cylinder(root, "StanchionBase", Vector3.new(wallX, y + 0.13, z), 0.45, 0.1, Furniture.pr(C.brass, M.Metal))
		Geo.box(root, "Stanchion", Vector3.new(wallX - 0.1, y + 0.1, z - 0.1), Vector3.new(wallX + 0.1, y + 3.2, z + 0.1), Furniture.pr(C.brass, M.Metal))
		Geo.ball(root, "StanchionTop", Vector3.new(wallX, y + 3.35, z), 0.4, Furniture.pr(C.gold, M.Metal, { CanCollide = false }))
		if k < 2 then
			for s = 0, 3 do
				local t = (s + 0.5) / 4
				local sag = math.sin(t * math.pi) * 0.6
				Geo.part(root, "VelvetRope", Vector3.new(0.18, 0.18, 1.35), CFrame.new(wallX, y + 2.9 - sag, z + 5 * t), Furniture.pr(C.velvet, M.Fabric, { CanCollide = false, CanQuery = false }))
			end
		end
	end
	return root
end

-- Repères des étages 4 et 5 : version provisoire (salle de bal) en attendant le lot D
function Interiors.landmark(level: Instance, pf: any, m: any, i: number, env: Env)
	if m.style == "grandHall" then
		return Interiors.grandHall(level, pf, m, i, env)
	elseif m.style == "mezzanine" then
		return Interiors.mezzanine(level, pf, m, i, env)
	elseif m.style == "pool" then
		return Interiors.pool(level, pf, m, i, env)
	end
	local info = Interiors.analyze(pf, m, i)
	local root = Instance.new("Model")
	root.Name = `Repere_{m.style or "?"}`
	root.Parent = level
	local CenterRooms = require(script.Parent:WaitForChild("CenterRooms"))
	local center = if m.style == "pool" then "spa" else "ballroom"
	kit.lining(root, info :: any, env.y, env.top, CenterRooms.style(center, env.theme), env.facadeOpenings)
	local pl = kit.newPlacer(info :: any, env.rng, env.y)
	local spot = function(p: Vector3)
		env.spot(p, "Center")
	end
	if center == "spa" then
		kit.buildSpa(root, info :: any, pl, env.y, env.top - env.y, env.rng, spot)
	else
		kit.buildBallroom(root, info :: any, pl, env.y, env.top - env.y, env.rng, spot)
	end
	return root
end

return Interiors
