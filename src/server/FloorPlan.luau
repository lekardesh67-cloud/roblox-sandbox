--!strict
-- Plan d'étages généré (logique pure : aucune Instance, testable partout).
--
-- La façade reste fixe (128 × 96 studs). L'intérieur de chaque étage est une grille
-- de 8 × 6 cellules de 16 studs, remplie de modules reliés par des portes standard :
--   · le repère d'étage occupe toujours le centre (4 × 2 cellules, l'ancien atrium) ;
--   · on y entre et on en sort par deux « foyers » (2 cellules devant une porte du repère) ;
--   · chemin principal : arrivée → palier → couloirs → foyer → REPÈRE → foyer → couloirs
--     → palier → escalier suivant (le verrou d'étage reste sur l'escalier) ;
--   · la zone A (côté arrivée) et la zone B (côté escalier) ne communiquent que par le
--     repère et par UN raccourci : une porte qui ne s'ouvre que depuis la zone B ;
--   · 3 à 5 branches dans les cellules restantes, terminées par des pièces en cul-de-sac
--     (plus de butin quand elles sont loin du chemin principal) ;
--   · une trémie (trou dans la dalle) d'où l'on voit l'eau monter à l'étage du dessous.
-- L'escalier d'un étage est l'arrivée de l'étage suivant : tout le bâtiment est tiré
-- d'un coup, avec une graine par partie. FloorPlan.check vérifie le résultat et
-- FloorPlan.toText le décrit en clair.

local FloorPlan = {}

local COLS, ROWS, CELL = 8, 6, 16
FloorPlan.COLS = COLS
FloorPlan.ROWS = ROWS
FloorPlan.CELL = CELL

local SIDES = { "N", "E", "S", "W" }
local DIR: { [string]: { number } } = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }
local OPP = { N = "S", S = "N", E = "W", W = "E" }
FloorPlan.DIR = DIR
FloorPlan.OPP = OPP

-- Repère d'étage : cellules x 2..5, z 2..3 (rectangle 32..96 × 32..64)
FloorPlan.LANDMARK = { x0 = 2, z0 = 2, w = 4, h = 2 }

-- Portes possibles du repère, chacune précédée d'un foyer de deux cellules.
FloorPlan.FOYERS = {
	S = { cells = { { 3, 1 }, { 4, 1 } }, door = { x = 64, z = 32, axis = "X" } },
	N = { cells = { { 3, 4 }, { 4, 4 } }, door = { x = 64, z = 64, axis = "X" } },
	W = { cells = { { 1, 2 }, { 1, 3 } }, door = { x = 32, z = 48, axis = "Z" } },
	E = { cells = { { 6, 2 }, { 6, 3 } }, door = { x = 96, z = 48, axis = "Z" } },
}
local FOYER_ORDER = { "S", "N", "W", "E" }

-- Types de modules
local CORRIDOR_LIKE = { Corridor = true, Palier = true, Foyer = true, Shaft = true, Entrance = true }
local ROOM_LIKE = { Room = true, Barricaded = true, Terrace = true }
FloorPlan.CORRIDOR_LIKE = CORRIDOR_LIKE
FloorPlan.ROOM_LIKE = ROOM_LIKE

-- Noms des pièces provisoires (modules v1 à construire après relecture)
local ROOM_LABELS = { "Chambre", "Chambre", "Chambre", "Suite", "Lingerie", "Cuisine", "Buanderie", "Local technique" }

export type Module = {
	id: number,
	kind: string,
	label: string?,
	x0: number,
	z0: number,
	w: number,
	h: number,
	zone: string,
	main: boolean,
	branch: number?,
	depth: number,
	facing: string?,
	parent: number?,
	window: string?,
	forcedLeaf: boolean?,
	number: number?,
}

export type Link = {
	a: number,
	b: number,
	ca: { number }?,
	cb: { number }?,
	side: string?,
	kind: string,
	oneWay: number?,
	door: { x: number, z: number, axis: string, width: number }?,
	loop: boolean?,
	tree: boolean?,
}

export type Floor = {
	index: number,
	name: string,
	roof: boolean,
	center: string?,
	modules: { Module },
	links: { Link },
	grid: { [number]: number },
	arrival: number,
	stair: number?,
	landmark: number?,
	shaft: number?,
	terrace: number?,
	shortcut: Link?,
	foyerIn: string?,
	foyerOut: string?,
	mainPath: { number },
}

export type Plan = { seed: number, attempts: number, floors: { Floor } }

type Footprint = { x0: number, z0: number, w: number, h: number, facing: string, palier: { number } }

---------------------------------------------------------------------------
-- Outils de grille
---------------------------------------------------------------------------

local function key(x: number, z: number): number
	return x * 16 + z
end
local function unkey(k: number): (number, number)
	return k // 16, k % 16
end
local function inGrid(x: number, z: number): boolean
	return x >= 0 and x < COLS and z >= 0 and z < ROWS
end
local function isLandmark(x: number, z: number): boolean
	return x >= 2 and x <= 5 and z >= 2 and z <= 3
end
FloorPlan.isLandmark = isLandmark
FloorPlan.inGrid = inGrid

local FOYER_CELL: { [number]: string } = {}
for side, f in FloorPlan.FOYERS do
	for _, c in f.cells do
		FOYER_CELL[key(c[1], c[2])] = side
	end
end

local function fpCells(fp: { x0: number, z0: number, w: number, h: number }): { number }
	local out = {}
	for x = fp.x0, fp.x0 + fp.w - 1 do
		for z = fp.z0, fp.z0 + fp.h - 1 do
			table.insert(out, key(x, z))
		end
	end
	return out
end

-- Côtés d'une cellule qui donnent sur la façade
local function facadeSides(x: number, z: number): { string }
	local out = {}
	for _, s in SIDES do
		local d = DIR[s]
		if not inGrid(x + d[1], z + d[2]) then
			table.insert(out, s)
		end
	end
	return out
end
FloorPlan.facadeSides = facadeSides

local function sideBetween(a: number, b: number): string?
	local ax, az = unkey(a)
	local bx, bz = unkey(b)
	for _, s in SIDES do
		local d = DIR[s]
		if ax + d[1] == bx and az + d[2] == bz then
			return s
		end
	end
	return nil
end

-- Tous les escaliers possibles (1 × 2 ou 2 × 1 cellules, entrée par un petit côté)
local ALL_FOOTPRINTS: { Footprint } = {}
for x = 0, COLS - 1 do
	for z = 0, ROWS - 1 do
		if z + 1 < ROWS then
			table.insert(ALL_FOOTPRINTS, { x0 = x, z0 = z, w = 1, h = 2, facing = "S", palier = { x, z - 1 } })
			table.insert(ALL_FOOTPRINTS, { x0 = x, z0 = z, w = 1, h = 2, facing = "N", palier = { x, z + 2 } })
		end
		if x + 1 < COLS then
			table.insert(ALL_FOOTPRINTS, { x0 = x, z0 = z, w = 2, h = 1, facing = "W", palier = { x - 1, z } })
			table.insert(ALL_FOOTPRINTS, { x0 = x, z0 = z, w = 2, h = 1, facing = "E", palier = { x + 2, z } })
		end
	end
end

-- Cellules réservées par étage (fixes, indépendantes de la graine)
local function reservedOf(i: number, def: any, floorCount: number): { [number]: string }
	local r: { [number]: string } = {}
	if i == floorCount then
		-- Toit : hélistation et radio
		for _, c in { { 1, 4 }, { 2, 4 }, { 1, 5 }, { 2, 5 }, { 6, 5 }, { 7, 5 } } do
			r[key(c[1], c[2])] = "roof"
		end
	end
	if def.exit == "mid" then
		r[key(5, 0)] = "terrace" -- pièce du balcon de secours (façade Sud, fixe)
	end
	if i == 1 then
		for x = 3, 4 do
			for z = 0, 1 do
				r[key(x, z)] = "entrance"
			end
		end
	end
	return r
end

local function requiredFoyers(def: any): { string }
	if def.center == "mezzanine" then
		return { "S", "N" } -- la passerelle relie les portes Sud et Nord
	end
	return {}
end

---------------------------------------------------------------------------
-- Chemins
---------------------------------------------------------------------------

-- Plus court chemin pondéré (poids aléatoires par cellule : chemins moins rectilignes).
local function shortest(from: number, targets: { [number]: boolean }, passable: (number) -> boolean, weight: { [number]: number }): { number }?
	local dist: { [number]: number } = { [from] = 0 }
	local prev: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	while true do
		local best, bestD = nil, math.huge
		for k, d in dist do
			if not done[k] and d < bestD then
				best, bestD = k, d
			end
		end
		if not best then
			return nil
		end
		local cur = best :: number
		if targets[cur] then
			local path = { cur }
			while prev[path[1]] do
				table.insert(path, 1, prev[path[1]])
			end
			return path
		end
		done[cur] = true
		local cx, cz = unkey(cur)
		for _, s in SIDES do
			local d = DIR[s]
			local nx, nz = cx + d[1], cz + d[2]
			if inGrid(nx, nz) then
				local nk = key(nx, nz)
				if not done[nk] and (targets[nk] or passable(nk)) then
					local nd = bestD + (weight[nk] or 1)
					if nd < (dist[nk] or math.huge) then
						dist[nk] = nd
						prev[nk] = cur
					end
				end
			end
		end
	end
end

local function bfsDist(from: number, passable: (number) -> boolean): { [number]: number }
	local dist = { [from] = 0 }
	local queue = { from }
	local head = 1
	while queue[head] do
		local cur = queue[head]
		head += 1
		local cx, cz = unkey(cur)
		for _, s in SIDES do
			local d = DIR[s]
			local nx, nz = cx + d[1], cz + d[2]
			local nk = key(nx, nz)
			if inGrid(nx, nz) and dist[nk] == nil and passable(nk) then
				dist[nk] = dist[cur] + 1
				table.insert(queue, nk)
			end
		end
	end
	return dist
end

---------------------------------------------------------------------------
-- Génération d'un étage
---------------------------------------------------------------------------

type Ctx = {
	rng: Random,
	floorCount: number,
	defs: { any },
	floors: { Floor },
}

local function newFloor(i: number, def: any): Floor
	return {
		index = i,
		name = def.name,
		roof = def.rooms == false,
		center = def.center,
		modules = {},
		links = {},
		grid = {},
		arrival = 0,
		mainPath = {},
	}
end

local function addModule(f: Floor, m: { [string]: any }): Module
	local mod = m :: any
	mod.id = #f.modules + 1
	mod.depth = mod.depth or 0
	mod.main = mod.main or false
	mod.zone = mod.zone or "?"
	table.insert(f.modules, mod)
	for _, k in fpCells(mod) do
		f.grid[k] = mod.id
	end
	return mod
end

local function linkCells(f: Floor, ka: number, kb: number, kind: string, extra: { [string]: any }?): Link
	local ax, az = unkey(ka)
	local bx, bz = unkey(kb)
	local l: any = {
		a = f.grid[ka],
		b = f.grid[kb],
		ca = { ax, az },
		cb = { bx, bz },
		side = sideBetween(ka, kb),
		kind = kind,
	}
	for k, v in extra or {} do
		l[k] = v
	end
	table.insert(f.links, l)
	return l
end

local function linked(f: Floor, ka: number, kb: number): boolean
	for _, l in f.links do
		if l.ca and l.cb then
			local la, lb = key(l.ca[1], l.ca[2]), key(l.cb[1], l.cb[2])
			if (la == ka and lb == kb) or (la == kb and lb == ka) then
				return true
			end
		end
	end
	return false
end

local function stairValid(fp: Footprint, i: number, ctx: Ctx, occ: { [number]: boolean }, res: { [number]: string }, resNext: { [number]: string }, avoid: { [number]: boolean }): boolean
	local nextIsRoof = i + 1 == ctx.floorCount
	for _, k in fpCells(fp) do
		local x, z = unkey(k)
		if not inGrid(x, z) or isLandmark(x, z) or occ[k] or res[k] or resNext[k] or avoid[k] then
			return false
		end
	end
	local px, pz = fp.palier[1], fp.palier[2]
	if not inGrid(px, pz) or isLandmark(px, pz) then
		return false
	end
	local pk = key(px, pz)
	if occ[pk] or res[pk] or FOYER_CELL[pk] or avoid[pk] then
		return false
	end
	if not nextIsRoof and resNext[pk] then
		return false
	end
	return true
end

FloorPlan.rejects = {} :: { [string]: number }
local function reject(reason: string): nil
	FloorPlan.rejects[reason] = (FloorPlan.rejects[reason] or 0) + 1
	return nil
end

local function genFloor(i: number, ctx: Ctx, arrivalFp: Footprint?): Floor?
	local rng = ctx.rng
	local def = ctx.defs[i]
	local f = newFloor(i, def)
	local res = reservedOf(i, def, ctx.floorCount)

	if f.roof then
		-- Toit : seulement l'arrivée de l'escalier
		local fp = arrivalFp :: Footprint
		local m = addModule(f, { kind = "Arrival", x0 = fp.x0, z0 = fp.z0, w = fp.w, h = fp.h, facing = fp.facing, zone = "A", main = true })
		f.arrival = m.id
		f.mainPath = { m.id }
		return f
	end

	-- 1) Repère au centre
	local lm = addModule(f, { kind = "Landmark", x0 = 2, z0 = 2, w = 4, h = 2, zone = "L", main = true })
	f.landmark = lm.id

	-- 2) Arrivée
	local arrival: Module
	local arrivalPalier: number? = nil
	if i == 1 then
		arrival = addModule(f, { kind = "Entrance", x0 = 3, z0 = 0, w = 2, h = 2, facing = "N", zone = "A", main = true })
	else
		local fp = arrivalFp :: Footprint
		arrival = addModule(f, { kind = "Arrival", x0 = fp.x0, z0 = fp.z0, w = fp.w, h = fp.h, facing = fp.facing, zone = "A", main = true })
		arrivalPalier = key(fp.palier[1], fp.palier[2])
	end
	f.arrival = arrival.id

	-- Foyers à garder libres (passerelle de la mezzanine) sur cet étage et le suivant
	local avoid: { [number]: boolean } = {}
	local nextDef = ctx.defs[i + 1]
	for _, d in { def, nextDef } do
		if d then
			for _, side in requiredFoyers(d) do
				for _, c in FloorPlan.FOYERS[side].cells do
					avoid[key(c[1], c[2])] = true
				end
			end
		end
	end
	local resNext = if nextDef then reservedOf(i + 1, nextDef, ctx.floorCount) else {}

	-- 3) Escalier : loin de l'arrivée
	local occ: { [number]: boolean } = {}
	for k in f.grid do
		occ[k] = true
	end
	if arrivalPalier then
		occ[arrivalPalier] = true
	end
	local startKey = arrivalPalier or key(3, 1)
	local reach = bfsDist(startKey, function(k)
		local x, z = unkey(k)
		return not isLandmark(x, z) and not f.grid[k]
	end)
	local candidates = {}
	for _, fp in ALL_FOOTPRINTS do
		if stairValid(fp, i, ctx, occ, res, resNext, avoid) then
			local pk = key(fp.palier[1], fp.palier[2])
			local d = reach[pk]
			if d then
				table.insert(candidates, { fp = fp, d = d + rng:NextNumber() })
			end
		end
	end
	if #candidates == 0 then
		return reject("L439")
	end
	table.sort(candidates, function(p, q)
		return p.d > q.d
	end)
	local fp = candidates[rng:NextInteger(1, math.max(1, math.ceil(#candidates * 0.4)))].fp
	local stair = addModule(f, { kind = "Stair", x0 = fp.x0, z0 = fp.z0, w = fp.w, h = fp.h, facing = fp.facing, zone = "B", main = true })
	f.stair = stair.id
	local stairPalier = key(fp.palier[1], fp.palier[2])
	f.grid[stairPalier] = nil

	-- 4) Foyers d'entrée et de sortie du repère
	local function foyerFree(side: string): boolean
		for _, c in FloorPlan.FOYERS[side].cells do
			local k = key(c[1], c[2])
			if f.grid[k] or k == arrivalPalier or k == stairPalier or res[k] == "terrace" then
				return false
			end
		end
		return true
	end
	local foyerPairs = {}
	if i == 1 then
		for _, s in { "W", "E" } do -- au Nord, le comptoir de réception masque la porte
			if foyerFree(s) then
				table.insert(foyerPairs, { "S", s })
			end
		end
	elseif def.center == "mezzanine" then
		if foyerFree("S") and foyerFree("N") then
			table.insert(foyerPairs, { "S", "N" })
			table.insert(foyerPairs, { "N", "S" })
		end
	else
		for _, a in FOYER_ORDER do
			for _, b in FOYER_ORDER do
				if a ~= b and foyerFree(a) and foyerFree(b) then
					table.insert(foyerPairs, { a, b })
				end
			end
		end
	end
	if #foyerPairs == 0 then
		return reject("L482")
	end
	-- Poids aléatoires : chemins qui serpentent un peu
	local weight: { [number]: number } = {}
	for x = 0, COLS - 1 do
		for z = 0, ROWS - 1 do
			weight[key(x, z)] = 1 + rng:NextNumber() * 1.6
		end
	end
	for k = #foyerPairs, 2, -1 do
		local j = rng:NextInteger(1, k)
		foyerPairs[k], foyerPairs[j] = foyerPairs[j], foyerPairs[k]
	end
	local chosen = nil
	for _, pr in foyerPairs do
		local fa, fb = pr[1], pr[2]
		local faCells, fbCells = {}, {}
		for _, c in FloorPlan.FOYERS[fa].cells do
			faCells[key(c[1], c[2])] = true
		end
		for _, c in FloorPlan.FOYERS[fb].cells do
			fbCells[key(c[1], c[2])] = true
		end
		local pathA: { number }? = nil
		if i == 1 then
			pathA = {}
		else
			local from = arrivalPalier :: number
			if faCells[from] then
				pathA = { from }
			else
				pathA = shortest(from, faCells, function(k)
					local x, z = unkey(k)
					return not isLandmark(x, z) and not f.grid[k] and not fbCells[k] and k ~= stairPalier and res[k] ~= "terrace"
				end, weight)
				if pathA then
					table.remove(pathA) -- dernière cellule = foyer
				end
			end
		end
		if pathA then
			local usedA: { [number]: boolean } = {}
			for _, k in pathA do
				usedA[k] = true
			end
			local pathB = shortest(stairPalier, fbCells, function(k)
				local x, z = unkey(k)
				return not isLandmark(x, z) and not f.grid[k] and not faCells[k] and not usedA[k] and k ~= arrivalPalier and res[k] ~= "terrace"
			end, weight)
			if pathB then
				table.remove(pathB)
				chosen = { fa = fa, fb = fb, pathA = pathA, pathB = pathB }
				break
			end
		end
	end
	if not chosen then
		return reject("L539")
	end
	f.foyerIn, f.foyerOut = chosen.fa, chosen.fb

	-- 5) Chemin principal en modules
	local mainA: { number } = {} -- modules côté arrivée, dans l'ordre
	table.insert(mainA, arrival.id)
	local prevKey: number? = nil
	for idx, k in chosen.pathA do
		local x, z = unkey(k)
		local kind = if idx == 1 and k == arrivalPalier then "Palier" else "Corridor"
		local m = addModule(f, { kind = kind, x0 = x, z0 = z, w = 1, h = 1, zone = "A", main = true })
		table.insert(mainA, m.id)
		if idx == 1 then
			-- palier ↔ arrivée : grande ouverture (toute la largeur de l'escalier)
			local ax = arrival
			local inside = nil
			for _, c in fpCells(ax) do
				if sideBetween(k, c) then
					inside = c
				end
			end
			linkCells(f, k, inside :: number, "wide")
		else
			linkCells(f, prevKey :: number, k, "open", { tree = true })
		end
		prevKey = k
	end
	local fa = FloorPlan.FOYERS[chosen.fa]
	local foyerA: Module
	if i == 1 then
		foyerA = arrival -- le hall d'entrée contient le foyer Sud
	else
		local c1, c2 = fa.cells[1], fa.cells[2]
		foyerA = addModule(f, {
			kind = "Foyer",
			x0 = math.min(c1[1], c2[1]),
			z0 = math.min(c1[2], c2[2]),
			w = math.abs(c1[1] - c2[1]) + 1,
			h = math.abs(c1[2] - c2[2]) + 1,
			zone = "A",
			main = true,
			facing = chosen.fa,
		})
		table.insert(mainA, foyerA.id)
		-- dernière cellule du chemin → foyer
		local last = prevKey :: number
		local target = nil
		for _, c in fa.cells do
			if sideBetween(last, key(c[1], c[2])) then
				target = key(c[1], c[2])
			end
		end
		if not target then
			return reject("L593")
		end
		linkCells(f, last, target :: number, "open", { tree = true })
	end
	table.insert(f.links, { a = foyerA.id, b = lm.id, kind = "landmark", door = { x = fa.door.x, z = fa.door.z, axis = fa.door.axis, width = 7 } })

	local fb = FloorPlan.FOYERS[chosen.fb]
	local c1, c2 = fb.cells[1], fb.cells[2]
	local foyerB = addModule(f, {
		kind = "Foyer",
		x0 = math.min(c1[1], c2[1]),
		z0 = math.min(c1[2], c2[2]),
		w = math.abs(c1[1] - c2[1]) + 1,
		h = math.abs(c1[2] - c2[2]) + 1,
		zone = "B",
		main = true,
		facing = chosen.fb,
	})
	table.insert(f.links, { a = lm.id, b = foyerB.id, kind = "landmark", door = { x = fb.door.x, z = fb.door.z, axis = fb.door.axis, width = 7 } })
	local mainB: { number } = { foyerB.id }
	-- pathB va de l'escalier vers le foyer : on le parcourt à l'envers
	local prevB: number? = nil
	for idx = #chosen.pathB, 1, -1 do
		local k = chosen.pathB[idx]
		local x, z = unkey(k)
		local kind = if k == stairPalier then "Palier" else "Corridor"
		local m = addModule(f, { kind = kind, x0 = x, z0 = z, w = 1, h = 1, zone = "B", main = true })
		table.insert(mainB, m.id)
		if idx == #chosen.pathB then
			local target = nil
			for _, c in fb.cells do
				if sideBetween(k, key(c[1], c[2])) then
					target = key(c[1], c[2])
				end
			end
			if not target then
				return reject("L629")
			end
			linkCells(f, target :: number, k, "open", { tree = true })
		else
			linkCells(f, prevB :: number, k, "open", { tree = true })
		end
		prevB = k
	end
	-- palier ↔ escalier
	do
		local inside = nil
		for _, c in fpCells(stair) do
			if sideBetween(stairPalier, c) then
				inside = c
			end
		end
		linkCells(f, stairPalier, inside :: number, "wide")
	end
	table.insert(mainB, stair.id)
	for _, id in mainA do
		table.insert(f.mainPath, id)
	end
	table.insert(f.mainPath, lm.id)
	for _, id in mainB do
		table.insert(f.mainPath, id)
	end

	-- 6) Branches
	local function free(k: number): boolean
		local x, z = unkey(k)
		return inGrid(x, z) and not isLandmark(x, z) and f.grid[k] == nil
	end
	local function canParent(id: number): boolean
		local m = f.modules[id]
		return m.kind ~= "Stair" and m.kind ~= "Arrival" and m.kind ~= "Landmark" and not m.forcedLeaf
	end
	local function neighbors(k: number): { number }
		local out = {}
		local x, z = unkey(k)
		for _, s in SIDES do
			local d = DIR[s]
			if inGrid(x + d[1], z + d[2]) then
				table.insert(out, key(x + d[1], z + d[2]))
			end
		end
		return out
	end
	local branchCount = 0
	local active: { number } = {}
	local function attach(parentKey: number, k: number, branch: number?, roomChance: number?)
		local pid = f.grid[parentKey]
		local p = f.modules[pid]
		local x, z = unkey(k)
		local b = branch or p.branch
		if not b then
			branchCount += 1
			b = branchCount
		end
		local m = addModule(f, {
			kind = "Corridor",
			x0 = x,
			z0 = z,
			w = 1,
			h = 1,
			zone = p.zone,
			main = false,
			branch = b,
			depth = (if p.main then 0 else p.depth) + 1,
			parent = pid,
			isTerrace = res[k] == "terrace",
			forcedLeaf = res[k] == "terrace" or rng:NextNumber() < (roomChance or 0),
		})
		linkCells(f, parentKey, k, "open", { tree = true })
		if not m.forcedLeaf then
			table.insert(active, k)
		end
	end
	-- Racines : 3 à 5 cellules libres au contact du chemin principal
	local wanted = rng:NextInteger(3, 5)
	local rootCandidates = {}
	for k in f.grid do
		local id = f.grid[k]
		if f.modules[id].main and canParent(id) then
			for _, n in neighbors(k) do
				if free(n) then
					table.insert(rootCandidates, { parent = k, cell = n })
				end
			end
		end
	end
	for k = #rootCandidates, 2, -1 do
		local j = rng:NextInteger(1, k)
		rootCandidates[k], rootCandidates[j] = rootCandidates[j], rootCandidates[k]
	end
	local roots = {}
	for _, rc in rootCandidates do
		if #roots >= wanted then
			break
		end
		if free(rc.cell) then
			-- racines espacées : pas collées à une racine déjà choisie
			local close = false
			for _, r in roots do
				local ax, az = unkey(r)
				local bx, bz = unkey(rc.cell)
				if math.abs(ax - bx) + math.abs(az - bz) < 2 then
					close = true
				end
			end
			if not close then
				table.insert(roots, rc.cell)
				attach(rc.parent, rc.cell, nil, 0.2)
			end
		end
	end
	-- Croissance (« growing tree » : surtout la dernière cellule, pour des branches profondes)
	local function grow()
		while #active > 0 do
			local idx = if rng:NextNumber() < 0.75 then #active else rng:NextInteger(1, #active)
			local k = active[idx]
			local opts = {}
			for _, n in neighbors(k) do
				if free(n) then
					table.insert(opts, n)
				end
			end
			if #opts == 0 then
				table.remove(active, idx)
			else
				attach(k, opts[rng:NextInteger(1, #opts)], nil, 0.5)
			end
		end
	end
	grow()
	-- Cellules restantes : rattachées à une branche voisine, sinon nouvelle branche
	for _ = 1, 60 do
		local left = {}
		for x = 0, COLS - 1 do
			for z = 0, ROWS - 1 do
				if free(key(x, z)) then
					table.insert(left, key(x, z))
				end
			end
		end
		if #left == 0 then
			break
		end
		local progress = false
		for _, k in left do
			if free(k) then
				local best = nil
				for _, n in neighbors(k) do
					local id = f.grid[n]
					if id and canParent(id) and not f.modules[id].main then
						best = n
					end
				end
				if not best then
					-- Une pièce de branche voisine redevient couloir (plutôt qu'une nouvelle branche)
					for _, n in neighbors(k) do
						local id = f.grid[n]
						local o = id and f.modules[id]
						if o and not o.main and o.forcedLeaf and not (o :: any).isTerrace then
							o.forcedLeaf = false
							best = n
							break
						end
					end
				end
				if not best then
					for _, n in neighbors(k) do
						local id = f.grid[n]
						if id and canParent(id) then
							best = n
						end
					end
				end
				if best then
					attach(best, k, nil, 0.7)
					grow()
					progress = true
				end
			end
		end
		if not progress then
			return reject("L802")
		end
	end
	for x = 0, COLS - 1 do
		for z = 0, ROWS - 1 do
			if free(key(x, z)) then
				return reject("L808")
			end
		end
	end
	if branchCount < 3 or branchCount > 5 then
		return reject("L813")
	end

	-- 7) Feuilles = pièces (culs-de-sac), le reste des branches = couloirs
	local children: { [number]: number } = {}
	for _, m in f.modules do
		if m.parent then
			children[m.parent] = (children[m.parent] or 0) + 1
		end
	end
	for _, m in f.modules do
		if not m.main and m.kind == "Corridor" and (children[m.id] or 0) == 0 then
			m.kind = if (m :: any).isTerrace then "Terrace" else "Room"
			if m.kind == "Terrace" then
				f.terrace = m.id
			end
		end
	end
	if def.exit == "mid" and not f.terrace then
		return reject("L832")
	end
	-- Au moins deux culs-de-sac loin du chemin principal (le butin y sera plus riche)
	local deep = 0
	for _, m in f.modules do
		if (m.kind == "Room" or m.kind == "Terrace") and m.depth >= 2 then
			deep += 1
		end
	end
	if deep < 3 then
		return reject("L842")
	end

	-- 8) Raccourci : une porte entre zone B et zone A, qui ne s'ouvre que côté B
	local function graphDist(fromId: number): { [number]: number }
		local adj: { [number]: { number } } = {}
		for _, l in f.links do
			if l.kind ~= "shortcut" then
				adj[l.a] = adj[l.a] or {}
				adj[l.b] = adj[l.b] or {}
				table.insert(adj[l.a], l.b)
				table.insert(adj[l.b], l.a)
			end
		end
		local dist = { [fromId] = 0 }
		local q = { fromId }
		local h = 1
		while q[h] do
			local cur = q[h]
			h += 1
			for _, n in adj[cur] or {} do
				if dist[n] == nil then
					dist[n] = dist[cur] + 1
					table.insert(q, n)
				end
			end
		end
		return dist
	end
	local cands = {}
	for pass = 1, 2 do
		for _, m in f.modules do
			if m.zone == "B" and m.w == 1 and m.h == 1 or (m.zone == "B" and m.kind == "Foyer") then
				local okB = CORRIDOR_LIKE[m.kind] or (pass == 2 and m.kind == "Room")
				if okB then
					for _, kb in fpCells(m) do
						for _, ka in neighbors(kb) do
							local id = f.grid[ka]
							local other = id and f.modules[id]
							if other and other.zone == "A" and (CORRIDOR_LIKE[other.kind] or (pass == 2 and other.kind == "Room")) then
								table.insert(cands, { ka = ka, kb = kb, a = other.id, b = m.id })
							end
						end
					end
				end
			end
		end
		if #cands > 0 then
			break
		end
	end
	if #cands == 0 then
		return reject("L894")
	end
	for _, c in cands do
		c.score = (graphDist(c.b)[c.a] or 0) + rng:NextNumber() * 2
	end
	table.sort(cands, function(p, q)
		return p.score > q.score
	end)
	local sc = cands[rng:NextInteger(1, math.min(3, #cands))]
	f.shortcut = linkCells(f, sc.kb, sc.ka, "shortcut", { oneWay = sc.b })

	-- 9) Trémie : sur un couloir (de préférence du chemin principal)
	local below = ctx.floors[i - 1]
	local belowBlocked: { [number]: boolean } = {}
	if below then
		local ba = below.modules[below.arrival]
		for _, k in fpCells(ba) do
			belowBlocked[k] = true
		end
		for _, m in below.modules do
			if m.kind == "Barricaded" or m.kind == "Shaft" then
				for _, k in fpCells(m) do
					belowBlocked[k] = true
				end
			end
		end
	end
	local shaftCands, shaftMain = {}, {}
	for _, m in f.modules do
		if m.kind == "Corridor" and not belowBlocked[key(m.x0, m.z0)] and m.id ~= sc.a and m.id ~= sc.b then
			table.insert(shaftCands, m)
			if m.main then
				table.insert(shaftMain, m)
			end
		end
	end
	local pool = if #shaftMain > 0 then shaftMain else shaftCands
	if #pool == 0 then
		return reject("L932")
	end
	local shaft = pool[rng:NextInteger(1, #pool)]
	shaft.kind = "Shaft"
	f.shaft = shaft.id

	-- 10) Boucles : 1 ou 2 passages en plus entre couloirs d'une même zone
	local loopCands = {}
	for _, m in f.modules do
		if m.w == 1 and m.h == 1 and (m.kind == "Corridor" or m.kind == "Palier" or m.kind == "Shaft") then
			local k = key(m.x0, m.z0)
			for _, n in neighbors(k) do
				local id = f.grid[n]
				local o = id and f.modules[id]
				if o and o.id > m.id and o.zone == m.zone and o.w == 1 and o.h == 1 and (o.kind == "Corridor" or o.kind == "Shaft") and not linked(f, k, n) then
					table.insert(loopCands, { k, n })
				end
			end
		end
	end
	for _ = 1, math.min(#loopCands, rng:NextInteger(1, 2)) do
		local idx = rng:NextInteger(1, #loopCands)
		local p = table.remove(loopCands, idx) :: { number }
		linkCells(f, p[1], p[2], "open", { loop = true })
	end

	-- 11) Types des liaisons et des pièces
	for _, l in f.links do
		if l.kind == "open" then
			local a, b = f.modules[l.a], f.modules[l.b]
			if ROOM_LIKE[a.kind] or ROOM_LIKE[b.kind] then
				l.kind = "door"
			end
		end
	end
	-- Orientation des pièces : la porte donne vers le parent
	for _, m in f.modules do
		if ROOM_LIKE[m.kind] and m.parent then
			local p = f.modules[m.parent]
			for _, l in f.links do
				if l.tree and ((l.a == m.id and l.b == p.id) or (l.b == m.id and l.a == p.id)) and l.side then
					m.facing = if l.a == m.id then l.side else OPP[l.side :: string]
				end
			end
		end
	end
	-- Chambre barricadée : un cul-de-sac sur la façade (fenêtre), loin si possible
	local deadEnds = {}
	for _, m in f.modules do
		if m.kind == "Room" then
			local isDead = true
			if f.shortcut and (f.shortcut.a == m.id or f.shortcut.b == m.id) then
				isDead = false
			end
			if isDead then
				table.insert(deadEnds, m)
			end
		end
	end
	local bestRooms = {}
	for _, m in deadEnds do
		local sides = facadeSides(m.x0, m.z0)
		local score = (if #sides > 0 then 10 else 0) + math.min(m.depth, 3) + rng:NextNumber()
		table.insert(bestRooms, { m = m, score = score })
	end
	table.sort(bestRooms, function(p, q)
		return p.score > q.score
	end)
	if bestRooms[1] then
		local m = bestRooms[1].m
		m.kind = "Barricaded"
		local sides = facadeSides(m.x0, m.z0)
		local opposite = OPP[m.facing or "N"]
		for _, s in sides do
			if s == opposite then
				m.window = s
			end
		end
		if not m.window and #sides > 0 then
			m.window = sides[1]
		end
	end
	-- Étiquettes des pièces provisoires : jamais deux identiques côte à côte
	local roomNo = 0
	for _, m in f.modules do
		if ROOM_LIKE[m.kind] then
			roomNo += 1
			m.number = i * 100 + roomNo
			if m.kind == "Room" then
				local near: { [string]: boolean } = {}
				for _, n in neighbors(key(m.x0, m.z0)) do
					local id = f.grid[n]
					local o = id and f.modules[id]
					if o and o.label then
						near[o.label] = true
					end
				end
				local opts = {}
				for _, lab in ROOM_LABELS do
					if not near[lab] then
						table.insert(opts, lab)
					end
				end
				m.label = if #opts > 0 then opts[rng:NextInteger(1, #opts)] else "Chambre"
			elseif m.kind == "Barricaded" then
				m.label = "Chambre barricadée"
			else
				m.label = "Terrasse"
			end
		end
	end
	-- Fenêtre des autres pièces (façade)
	for _, m in f.modules do
		if (m.kind == "Room" or m.kind == "Terrace") and not m.window then
			local sides = facadeSides(m.x0, m.z0)
			if #sides > 0 then
				m.window = sides[1]
			end
		end
	end
	return f
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

-- Tire un bâtiment complet. defs = Config.Floors.
function FloorPlan.generate(seed: number, defs: { any }): Plan
	local floorCount = #defs
	local deadline = os.clock() + 5
	for attempt = 1, 400 do
		if os.clock() > deadline then
			break
		end
		local ctx: Ctx = { rng = Random.new(seed * 7 + attempt * 104729), floorCount = floorCount, defs = defs, floors = {} }
		local ok = true
		local arrivalFp: Footprint? = nil
		for i = 1, floorCount do
			local floor: Floor? = nil
			for _ = 1, 12 do
				floor = genFloor(i, ctx, arrivalFp)
				if floor then
					break
				end
			end
			if not floor then
				ok = false
				break
			end
			ctx.floors[i] = floor :: Floor
			local st = (floor :: Floor).stair
			if st then
				local m = (floor :: Floor).modules[st]
				local d = DIR[m.facing :: string]
				local px, pz
				if m.facing == "S" then
					px, pz = m.x0, m.z0 - 1
				elseif m.facing == "N" then
					px, pz = m.x0, m.z0 + m.h
				elseif m.facing == "W" then
					px, pz = m.x0 - 1, m.z0
				else
					px, pz = m.x0 + m.w, m.z0
				end
				local _ = d
				arrivalFp = { x0 = m.x0, z0 = m.z0, w = m.w, h = m.h, facing = m.facing :: string, palier = { px, pz } }
			end
		end
		if ok then
			local plan: Plan = { seed = seed, attempts = attempt, floors = ctx.floors }
			local valid = FloorPlan.check(plan, defs)
			if valid then
				return plan
			end
		end
	end
	error(`FloorPlan : aucun plan valide pour la graine {seed}`)
end

-- Graphe orienté d'un étage. Le raccourci ne se franchit que depuis son côté « oneWay »
-- (sauf openShortcut = true : une fois ouvert, il marche dans les deux sens).
-- `without` : liaisons retirées (portes condamnées), `skip` : module interdit.
function FloorPlan.reach(f: Floor, fromId: number, without: { [Link]: boolean }?, skip: number?, openShortcut: boolean?): { [number]: boolean }
	local adj: { [number]: { number } } = {}
	local function add(a: number, b: number)
		adj[a] = adj[a] or {}
		table.insert(adj[a], b)
	end
	for _, l in f.links do
		if not (without and without[l]) then
			if l.kind == "shortcut" and not openShortcut then
				if l.oneWay == l.a then
					add(l.a, l.b)
				else
					add(l.b, l.a)
				end
			else
				add(l.a, l.b)
				add(l.b, l.a)
			end
		end
	end
	local seen = { [fromId] = true }
	local q = { fromId }
	local h = 1
	while q[h] do
		local cur = q[h]
		h += 1
		if cur ~= skip or cur == fromId then
			for _, n in adj[cur] or {} do
				if not seen[n] and n ~= skip then
					seen[n] = true
					table.insert(q, n)
				end
			end
		end
	end
	return seen
end

-- Vérifie un plan. Renvoie ok, liste d'erreurs, statistiques par étage.
function FloorPlan.check(plan: Plan, defs: { any }): (boolean, { string }, { any })
	local errors: { string } = {}
	local stats = {}
	local function err(i: number, msg: string)
		table.insert(errors, `étage {i} : {msg}`)
	end
	for i, f in plan.floors do
		local st = { branches = 0, deadEnds = 0, deepDeadEnds = 0, maxDepth = 0, modules = #f.modules, main = #f.mainPath }
		stats[i] = st
		if f.roof then
			local below = plan.floors[i - 1]
			if below and below.stair then
				local s, a = below.modules[below.stair], f.modules[f.arrival]
				if s.x0 ~= a.x0 or s.z0 ~= a.z0 or s.w ~= a.w or s.h ~= a.h then
					err(i, "l'arrivée sur le toit ne correspond pas à l'escalier du dessous")
				end
			end
			continue
		end
		-- Chaque cellule appartient à un module
		for x = 0, COLS - 1 do
			for z = 0, ROWS - 1 do
				if not f.grid[key(x, z)] then
					err(i, `cellule ({x},{z}) vide`)
				end
			end
		end
		-- Liaisons entre cellules voisines
		for _, l in f.links do
			if l.ca and l.cb then
				if not sideBetween(key(l.ca[1], l.ca[2]), key(l.cb[1], l.cb[2])) then
					err(i, "liaison entre cellules non voisines")
				end
				if f.grid[key(l.ca[1], l.ca[2])] ~= l.a or f.grid[key(l.cb[1], l.cb[2])] ~= l.b then
					err(i, "liaison incohérente avec la grille")
				end
			end
		end
		-- Tout est accessible depuis l'arrivée, raccourci fermé
		local seen = FloorPlan.reach(f, f.arrival)
		for _, m in f.modules do
			if not seen[m.id] then
				err(i, `module {m.id} ({m.kind}) inaccessible depuis l'arrivée`)
			end
		end
		if not f.stair or not seen[f.stair] then
			err(i, "escalier (sortie de l'étage) inaccessible")
		end
		if defs[i].exit == "mid" and (not f.terrace or not seen[f.terrace]) then
			err(i, "sortie du balcon inaccessible")
		end
		-- Depuis n'importe où, on rejoint l'escalier
		for _, m in f.modules do
			if f.stair and not FloorPlan.reach(f, m.id)[f.stair] then
				err(i, `depuis le module {m.id} ({m.kind}), l'escalier est inaccessible`)
				break
			end
		end
		-- Le repère est un passage obligé (raccourci fermé)
		if f.landmark and f.stair and FloorPlan.reach(f, f.arrival, nil, f.landmark)[f.stair] then
			err(i, "on peut atteindre l'escalier sans passer par le repère")
		end
		-- Raccourci : exactement un, entre les deux zones, à sens unique
		local shortcuts = 0
		for _, l in f.links do
			if l.kind == "shortcut" then
				shortcuts += 1
				local a, b = f.modules[l.a], f.modules[l.b]
				if a.zone == b.zone or not l.oneWay then
					err(i, "raccourci mal formé")
				end
				if f.modules[l.oneWay :: number].zone ~= "B" then
					err(i, "le raccourci doit s'ouvrir depuis la zone de l'escalier")
				end
			end
		end
		if shortcuts ~= 1 then
			err(i, `{shortcuts} raccourci(s) au lieu d'un`)
		end
		-- Branches et culs-de-sac
		local degree: { [number]: number } = {}
		for _, l in f.links do
			degree[l.a] = (degree[l.a] or 0) + 1
			degree[l.b] = (degree[l.b] or 0) + 1
			local a, b = f.modules[l.a], f.modules[l.b]
			if l.tree and a.main ~= b.main and l.kind ~= "shortcut" then
				st.branches += 1
			end
		end
		for _, m in f.modules do
			if not m.main and degree[m.id] == 1 then
				st.deadEnds += 1
				if m.depth >= 2 then
					st.deepDeadEnds += 1
				end
			end
			st.maxDepth = math.max(st.maxDepth, m.depth)
		end
		if st.branches < 3 or st.branches > 5 then
			err(i, `{st.branches} branches (attendu 3 à 5)`)
		end
		if st.deepDeadEnds < 2 then
			err(i, `seulement {st.deepDeadEnds} cul(s)-de-sac éloigné(s)`)
		end
		-- Passage vertical
		if not f.shaft then
			err(i, "pas de trémie")
		else
			local s = f.modules[f.shaft]
			local below = plan.floors[i - 1]
			if below then
				local ba = below.modules[below.arrival]
				if s.x0 >= ba.x0 and s.x0 < ba.x0 + ba.w and s.z0 >= ba.z0 and s.z0 < ba.z0 + ba.h then
					err(i, "trémie au-dessus de la cage d'escalier du dessous")
				end
			end
		end
		-- Alignement vertical
		local below = plan.floors[i - 1]
		if below and below.stair then
			local s, a = below.modules[below.stair], f.modules[f.arrival]
			if s.x0 ~= a.x0 or s.z0 ~= a.z0 or s.w ~= a.w or s.h ~= a.h or s.facing ~= a.facing then
				err(i, "l'arrivée ne correspond pas à l'escalier du dessous")
			end
		end
		if defs[i].center == "mezzanine" then
			local set = { [f.foyerIn or ""] = true, [f.foyerOut or ""] = true }
			if not (set.S and set.N) then
				err(i, "la passerelle de la mezzanine doit relier les portes Sud et Nord")
			end
		end
	end
	return #errors == 0, errors, stats
end

---------------------------------------------------------------------------
-- Plan en texte
---------------------------------------------------------------------------

local LETTER = {
	Landmark = "L",
	Entrance = "H",
	Arrival = "A",
	Stair = "E",
	Palier = "P",
	Foyer = "F",
	Corridor = "c",
	Shaft = "T",
	Room = "r",
	Barricaded = "B",
	Terrace = "X",
}

function FloorPlan.toText(plan: Plan, defs: { any }): string
	local out = {}
	local ok, errors, stats = FloorPlan.check(plan, defs)
	table.insert(out, `PLAN DE L'HÔTEL · graine {plan.seed} · tirage n°{plan.attempts} · vérification : {if ok then "OK" else "ÉCHEC"}`)
	for _, e in errors do
		table.insert(out, `  ! {e}`)
	end
	table.insert(out, "Légende : H hall d'entrée · A arrivée · E escalier · P palier · F foyer · L repère · C couloir du chemin principal")
	table.insert(out, "          c couloir de branche · r pièce · B chambre barricadée · T trémie · X sortie balcon")
	table.insert(out, "          | et --- mur · espace = passage ouvert · d porte · D porte du repère · > < ^ v raccourci (sens où il s'ouvre)")
	table.insert(out, "          chiffre = n° de branche · orienté comme la vue de dessus : façade d'entrée (Sud, z = 0) en haut, x vers la droite")
	for i = #plan.floors, 1, -1 do
		local f = plan.floors[i]
		table.insert(out, "")
		if f.roof then
			local a = f.modules[f.arrival]
			table.insert(out, `ÉTAGE {i} · {f.name} : arrivée de l'escalier en ({a.x0},{a.z0}) {a.w}×{a.h}, sortie {a.facing}`)
			continue
		end
		local st = stats[i]
		table.insert(out, `ÉTAGE {i} · {f.name} · repère {f.center or "?"} (entrée {f.foyerIn}, sortie {f.foyerOut}) · {st.branches} branches · {st.deadEnds} culs-de-sac (dont {st.deepDeadEnds} éloignés, profondeur max {st.maxDepth})`)
		-- Liaisons indexées par arête
		local edge: { [string]: Link } = {}
		for _, l in f.links do
			if l.ca and l.cb then
				local a, b = key(l.ca[1], l.ca[2]), key(l.cb[1], l.cb[2])
				edge[`{math.min(a, b)}:{math.max(a, b)}`] = l
			end
		end
		local function edgeOf(a: number, b: number): Link?
			return edge[`{math.min(a, b)}:{math.max(a, b)}`]
		end
		local function cellText(x: number, z: number): string
			local id = f.grid[key(x, z)]
			local m = id and f.modules[id]
			if not m then
				return " ? "
			end
			local letter = LETTER[m.kind] or "?"
			if m.kind == "Corridor" and m.main then
				letter = "C"
			end
			local suffix = " "
			if m.branch and not m.main then
				suffix = tostring(m.branch)
			elseif m.main and m.kind ~= "Landmark" then
				suffix = "*"
			end
			return ` {letter}{suffix}`
		end
		local function vEdge(x: number, z: number): string
			-- entre (x,z) et (x+1,z)
			if x < 0 or x + 1 >= COLS then
				return "|"
			end
			local a, b = key(x, z), key(x + 1, z)
			if f.grid[a] == f.grid[b] then
				return " "
			end
			local l = edgeOf(a, b)
			if not l then
				if (f.grid[a] == f.landmark or f.grid[b] == f.landmark) then
					for _, ll in f.links do
						if ll.door and ll.door.axis == "Z" and math.abs(ll.door.z - (z * CELL + CELL)) < 0.1 and math.abs(ll.door.x - (x + 1) * CELL) < 0.1 then
							return "D"
						end
					end
				end
				return "|"
			end
			if l.kind == "shortcut" then
				return if f.grid[a] == l.oneWay then ">" else "<"
			elseif l.kind == "door" then
				return "d"
			end
			return " "
		end
		local function hEdge(x: number, z: number): string
			-- entre (x,z) et (x,z+1)
			if z < 0 or z + 1 >= ROWS then
				return "---"
			end
			local a, b = key(x, z), key(x, z + 1)
			if f.grid[a] == f.grid[b] then
				return "   "
			end
			local l = edgeOf(a, b)
			if not l then
				return "---"
			end
			if l.kind == "shortcut" then
				return if f.grid[a] == l.oneWay then " v " else " ^ "
			elseif l.kind == "door" then
				return "-d-"
			end
			return "   "
		end
		local header = "     "
		for x = 0, COLS - 1 do
			header ..= ` {x}  `
		end
		table.insert(out, header)
		-- Bord Sud (façade d'entrée) en haut, comme la vue de dessus
		local top = "    +"
		for _ = 0, COLS - 1 do
			top ..= "---+"
		end
		table.insert(out, top)
		for z = 0, ROWS - 1 do
			local line = `  {z} |`
			for x = 0, COLS - 1 do
				line ..= cellText(x, z) .. vEdge(x, z)
			end
			table.insert(out, line)
			local sep = "    +"
			for x = 0, COLS - 1 do
				local h = if z < ROWS - 1 then hEdge(x, z) else "---"
				-- portes du repère (axe X) : sur les lignes z = 32 et z = 64
				if z < ROWS - 1 then
					local a, b = f.grid[key(x, z)], f.grid[key(x, z + 1)]
					if (a == f.landmark) ~= (b == f.landmark) then
						for _, ll in f.links do
							if ll.door and ll.door.axis == "X" and math.abs(ll.door.z - (z + 1) * CELL) < 0.1 and math.abs(ll.door.x - (x + 1) * CELL) < 0.1 then
								h = "--D"
							elseif ll.door and ll.door.axis == "X" and math.abs(ll.door.z - (z + 1) * CELL) < 0.1 and math.abs(ll.door.x - x * CELL) < 0.1 then
								h = "D--"
							end
						end
					end
				end
				sep ..= h .. "+"
			end
			table.insert(out, sep)
		end
		-- Chemin principal
		local names = {}
		for _, id in f.mainPath do
			local m = f.modules[id]
			local n = if m.kind == "Landmark" then `REPÈRE ({f.center})` elseif m.kind == "Foyer" then `foyer {m.facing}` else `{m.kind}({m.x0},{m.z0})`
			table.insert(names, n)
		end
		table.insert(out, "  Chemin principal : " .. table.concat(names, " → "))
		if f.shortcut then
			local l = f.shortcut
			local from = if l.oneWay == l.a then l.ca else l.cb
			local to = if l.oneWay == l.a then l.cb else l.ca
			table.insert(out, `  Raccourci : porte ({(from :: any)[1]},{(from :: any)[2]}) → ({(to :: any)[1]},{(to :: any)[2]}), ne s'ouvre que depuis la zone de l'escalier`)
		end
		if f.shaft then
			local s = f.modules[f.shaft]
			table.insert(out, `  Trémie : ({s.x0},{s.z0}), vue sur l'étage {i - 1 > 0 and i - 1 or "inondé du sous-sol"}`)
		end
		local rooms = {}
		for _, m in f.modules do
			if ROOM_LIKE[m.kind] then
				table.insert(rooms, `{m.number} {m.label} ({m.x0},{m.z0}) prof.{m.depth}`)
			end
		end
		table.insert(out, "  Pièces : " .. table.concat(rooms, " · "))
	end
	return table.concat(out, "\n")
end

return FloorPlan
