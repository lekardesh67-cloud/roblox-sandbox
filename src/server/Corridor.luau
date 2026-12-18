--!strict
-- VAGUE 1 · Modules de couloir : droit, angle, T, carrefour, et deux variantes
-- (effondré, à moitié inondé). Même exigence que la chambre barricadée :
--   · aucune surface nue : murs en texture (lambris, papier peint passé, ligne de crue
--     peinte à FLOOD avec son rebord de sel en relief), moquette détrempée, plafond taché ;
--   · lumière rare et froide : une source au plus par cellule (applique sur le réseau,
--     donc soumise à la coupure de l'étage, ou bloc de secours sur batterie), souvent aucune ;
--   · saleté : moisissure dans les angles, auréoles au plafond, flaques, papier qui se décolle.
-- Le passage reste dégagé (bande de 8 studs, objets à moins de 1,3 stud des murs).
--
-- Une cellule de 16 est découpée en 3 × 3 sous-cases (0-4, 4-12, 12-16) : la case centrale,
-- une branche vers chaque côté relié, et les coins quand le sommet est un carrefour ouvert
-- (HotelBuilder.openVertices). Les cellules ouvertes (palier, foyer) sont entièrement
-- praticables et reçoivent le même habillage, sans variante.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Geo = require(script.Parent:WaitForChild("Geo"))
local Modules = require(script.Parent:WaitForChild("HotelModules"))
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Textures = require(Config:WaitForChild("Textures"))

local Corridor = {}

local CELL = 16
local B = { 0, 4, 12, 16 }
local PART_T = 0.6 -- cloisons entre la bande praticable et les recoins
local LINE_T = 0.08 -- doublage posé contre les murs de grille (épaisseur 1)
local GRID_HALF = 0.5
local FLOOD = Textures.FLOOD
local DOOR_H = 9

local WOOD = Enum.Material.Wood
local FABRIC = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic

export type Opts = { open: boolean?, variant: string?, band: number? }

type Seg = {
	axis: string, -- "X" : mur le long de x (z constant) ; "Z" : le long de z (x constant)
	fixed: number, -- coordonnée du plan de la face praticable
	a: number,
	b: number,
	n: Vector3, -- normale vers la partie praticable
	used: { { number } }, -- intervalles déjà occupés par un objet
}

function Corridor.build(ctx: Modules.Ctx, opts: Opts?)
	local o = opts or {}
	-- bande praticable (8 par défaut ; 10 pour les couloirs du palace) : sous-cases 3 × 3
	local band = o.band or 8
	local B = if band == 8 then B else { 0, (CELL - band) / 2, CELL - (CELL - band) / 2, CELL }
	local L = ctx.links
	local corners = ctx.corners or {}
	local x0, z0, y, top = ctx.x0, ctx.z0, ctx.y, ctx.top
	local H = top - y
	local rng = ctx.rng
	local floorIndex = ctx.floor
	local theme = ctx.theme

	local open = o.open == true
	local arms = (if L.N then 1 else 0) + (if L.S then 1 else 0) + (if L.E then 1 else 0) + (if L.W then 1 else 0)
	local shape = if open then "Ouvert" elseif arms >= 4 then "Carrefour" elseif arms == 3 then "T" elseif arms == 2 and ((L.N and L.S) or (L.E and L.W)) then "Droit" elseif arms == 2 then "Angle" else "Impasse"
	local variant = o.variant or "normal"

	local root = Instance.new("Model")
	root.Name = `Module_Couloir_{shape}{if variant ~= "normal" then "_" .. variant else ""}`
	local lv: Instance = root

	local wallTex = Textures.corridorWall[floorIndex] or Textures.corridorWall[1]
	local carpetTex = Textures.carpet[floorIndex] or Textures.carpet[1]

	---------------------------------------------------------------------------
	-- Outils
	---------------------------------------------------------------------------
	local function props(color: Color3, material: Enum.Material?, collide: boolean?, extra: { [string]: any }?): { [string]: any }
		local p: { [string]: any } = { Color = color, Material = material or SMOOTH, CanCollide = collide == true }
		for k, v in extra or {} do
			p[k] = v
		end
		return p
	end
	local function put(name: string, size: Vector3, cf: CFrame, pr: { [string]: any }): Part
		return Geo.part(lv, name, size, cf, pr)
	end
	local function box(name: string, a: Vector3, b: Vector3, pr: { [string]: any }): Part?
		return Geo.box(lv, name, a, b, pr)
	end
	local function tex(p: BasePart, face: Enum.NormalId, id: string, tu: number, tv: number, offU: number?, offV: number?, transp: number?): Texture
		local t = Instance.new("Texture")
		t.Texture = id
		t.Face = face
		t.StudsPerTileU = tu
		t.StudsPerTileV = tv
		t.OffsetStudsU = offU or 0
		t.OffsetStudsV = offV or 0
		t.Transparency = transp or 0
		t.Parent = p
		return t
	end
	local function decal(name: string, size: Vector3, cf: CFrame, id: string, face: Enum.NormalId, transp: number?): Part
		local p = put(name, size, cf, props(Color3.new(0, 0, 0), SMOOTH, false, { Transparency = 1, CastShadow = false, CanQuery = false, CanTouch = false }))
		local d = Instance.new("Decal")
		d.Texture = id
		d.Face = face
		d.Transparency = transp or 0
		d.Parent = p
		return p
	end
	local function faceOf(n: Vector3): Enum.NormalId
		if n.X > 0.5 then
			return Enum.NormalId.Right
		elseif n.X < -0.5 then
			return Enum.NormalId.Left
		elseif n.Z > 0.5 then
			return Enum.NormalId.Back
		end
		return Enum.NormalId.Front
	end

	---------------------------------------------------------------------------
	-- Sous-cases praticables
	---------------------------------------------------------------------------
	local CORNER = { ["0,0"] = "SW", ["2,0"] = "SE", ["0,2"] = "NW", ["2,2"] = "NE" }
	local function walk(i: number, j: number): boolean
		if open or (i == 1 and j == 1) then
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
		local c = CORNER[`{i},{j}`]
		return c ~= nil and corners[c] == true
	end

	-- Rectangles praticables (pour la moquette et l'eau) : bande Nord-Sud, branches Est et
	-- Ouest, coins ouverts
	local rects: { { number } } = {}
	do
		local js = if walk(1, 0) then 0 else 1
		local je = if walk(1, 2) then 2 else 1
		local is = if walk(0, 1) then 0 else 1
		local ie = if walk(2, 1) then 2 else 1
		if open then
			table.insert(rects, { x0, z0, x0 + CELL, z0 + CELL })
		else
			table.insert(rects, { x0 + B[2], z0 + B[js + 1], x0 + B[3], z0 + B[je + 2] })
			if is < 1 then
				table.insert(rects, { x0 + B[1], z0 + B[2], x0 + B[2], z0 + B[3] })
			end
			if ie > 1 then
				table.insert(rects, { x0 + B[3], z0 + B[2], x0 + B[4], z0 + B[3] })
			end
			for key, c in CORNER do
				if corners[c] then
					local i, j = tonumber(key:sub(1, 1)) :: number, tonumber(key:sub(3, 3)) :: number
					table.insert(rects, { x0 + B[i + 1], z0 + B[j + 1], x0 + B[i + 2], z0 + B[j + 2] })
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- 1) Sol, plafond
	---------------------------------------------------------------------------
	local flooded = variant == "flooded"
	for _, r in rects do
		local carpetColor = if flooded then theme.carpet:Lerp(Color3.fromRGB(20, 18, 14), 0.5) else theme.carpet
		local c = box("Carpet", Vector3.new(r[1], y, r[2]), Vector3.new(r[3], y + 0.08, r[4]), props(carpetColor, FABRIC, true))
		if c then
			tex(c, Enum.NormalId.Top, carpetTex, 8, 8, (r[1] - x0) % 8, (r[2] - z0) % 8, if flooded then 0.35 else 0)
		end
	end
	-- Plafond de plâtre taché (une plaque pour la cellule ; les recoins restent dans le noir)
	local collapsed = variant == "collapsed"
	local holeRect: { number }? = nil
	local function ceilingPlate(a: number, b: number, c: number, d: number)
		local p = box("CeilingPlaster", Vector3.new(a, top - 0.07, b), Vector3.new(c, top - 0.02, d), props(Color3.fromRGB(120, 114, 100), SMOOTH, false, { CastShadow = false }))
		if p then
			tex(p, Enum.NormalId.Bottom, Textures.ceiling, 8, 8, (a - x0) % 8, (b - z0) % 8)
		end
	end
	if collapsed then
		-- trou dans le faux plafond, au-dessus de la bande (côté choisi plus bas)
		local alongZ = walk(1, 0) or walk(1, 2) or not (walk(0, 1) or walk(2, 1))
		if alongZ then
			holeRect = { x0 + 5, z0 + 5, x0 + 11, z0 + 11.5 }
		else
			holeRect = { x0 + 4.5, z0 + 5, x0 + 11.5, z0 + 11 }
		end
		Geo.fillRect({ x0, z0, x0 + CELL, z0 + CELL }, { holeRect :: { number } }, ceilingPlate)
	else
		ceilingPlate(x0, z0, x0 + CELL, z0 + CELL)
	end

	---------------------------------------------------------------------------
	-- 2) Murs : cloisons texturées et doublage des murs de grille
	---------------------------------------------------------------------------
	local segs: { Seg } = {}
	local function dress(p: BasePart, n: Vector3, axis: string, a: number, topY: number)
		-- texture murale : U le long du mur (raccord au monde), V depuis le haut du mur
		tex(p, faceOf(n), wallTex, 8, H, a % 8, top - topY)
	end
	-- Moulure en relief le long d'un mur : de yA à yB au-dessus du sol, saillie d
	local function ledge(name: string, axis: string, fixed: number, a: number, b: number, n: Vector3, yA: number, yB: number, d: number, color: Color3, material: Enum.Material)
		if axis == "X" then
			local zA, zB = fixed, fixed + n.Z * d
			box(name, Vector3.new(a, y + yA, math.min(zA, zB)), Vector3.new(b, y + yB, math.max(zA, zB)), props(color, material, false, { CastShadow = false }))
		else
			local xA, xB = fixed, fixed + n.X * d
			box(name, Vector3.new(math.min(xA, xB), y + yA, a), Vector3.new(math.max(xA, xB), y + yB, b), props(color, material, false, { CastShadow = false }))
		end
	end
	local SKIRT = theme.wainscot:Lerp(Color3.fromRGB(24, 18, 14), 0.55)
	local RAIL = theme.wainscot:Lerp(Color3.fromRGB(70, 52, 38), 0.4)
	local function crust(axis: string, fixed: number, a: number, b: number, n: Vector3)
		-- rebord de sel et de limon, clair, en relief sur la ligne de crue peinte
		ledge("FloodCrust", axis, fixed, a, b, n, FLOOD - 0.02, FLOOD + 0.1, 0.13, Color3.fromRGB(176, 166, 136), Enum.Material.Salt)
		ledge("Skirting", axis, fixed, a, b, n, 0, 0.62, 0.12, SKIRT, WOOD)
		ledge("ChairRail", axis, fixed, a, b, n, 3.18, 3.47, 0.16, RAIL, WOOD)
		ledge("Cornice", axis, fixed, a, b, n, H - 0.5, H - 0.08, 0.24, Color3.fromRGB(118, 112, 98), Enum.Material.Plaster)
	end
	-- Panneau mural (cloison ou doublage) de [a, b] entre yA et yB, épaisseur t, posé en arrière
	-- de la face praticable `fixed` (normale n)
	local function panel(name: string, axis: string, fixed: number, a: number, b: number, yA: number, yB: number, t: number, n: Vector3): Part?
		local back = fixed - (if axis == "X" then n.Z else n.X) * t
		local lo, hi = math.min(fixed, back), math.max(fixed, back)
		local p: Part?
		if axis == "X" then
			p = box(name, Vector3.new(a, yA, lo), Vector3.new(b, yB, hi), props(theme.wall:Lerp(Color3.new(0, 0, 0), 0.55), Enum.Material.Plaster, true))
		else
			p = box(name, Vector3.new(lo, yA, a), Vector3.new(hi, yB, b), props(theme.wall:Lerp(Color3.new(0, 0, 0), 0.55), Enum.Material.Plaster, true))
		end
		if p then
			dress(p, n, axis, a, yB)
			-- tranches : même papier, pour ne pas laisser de chant clair et nu au bout d'une cloison
			for _, f in (if axis == "X" then { Enum.NormalId.Left, Enum.NormalId.Right } else { Enum.NormalId.Front, Enum.NormalId.Back }) do
				tex(p, f, wallTex, 8, H, 0, top - yB)
			end
		end
		return p
	end
	local function addSeg(axis: string, fixed: number, a: number, b: number, n: Vector3)
		table.insert(segs, { axis = axis, fixed = fixed, a = a, b = b, n = n, used = {} })
		crust(axis, fixed, a, b, n)
	end

	-- Cloisons intérieures : frontière entre une sous-case praticable et un recoin
	local function runs(list: { { any } }, emit: (a: number, b: number, side: number) -> ())
		local cur: { any }? = nil
		for _, s in list do
			if cur and math.abs((cur[2] :: number) - (s[1] :: number)) < 0.01 and cur[3] == s[3] then
				cur[2] = s[2]
			else
				if cur then
					emit(cur[1] :: number, cur[2] :: number, cur[3] :: number)
				end
				cur = { s[1], s[2], s[3] }
			end
		end
		if cur then
			emit(cur[1] :: number, cur[2] :: number, cur[3] :: number)
		end
	end
	for i = 0, 1 do
		local list = {}
		for j = 0, 2 do
			local wa, wb = walk(i, j), walk(i + 1, j)
			if wa ~= wb then
				table.insert(list, { z0 + B[j + 1], z0 + B[j + 2], if wb then 1 else -1 })
			end
		end
		local xl = x0 + B[i + 2]
		runs(list, function(a, b, side)
			local n = Vector3.new(side, 0, 0)
			local face = xl + side * PART_T / 2
			panel("Partition", "Z", face, a - PART_T / 2, b + PART_T / 2, y, top, PART_T, n)
			addSeg("Z", face, a + PART_T / 2, b - PART_T / 2, n)
		end)
	end
	for j = 0, 1 do
		local list = {}
		for i = 0, 2 do
			local wa, wb = walk(i, j), walk(i, j + 1)
			if wa ~= wb then
				table.insert(list, { x0 + B[i + 1], x0 + B[i + 2], if wb then 1 else -1 })
			end
		end
		local zl = z0 + B[j + 2]
		runs(list, function(a, b, side)
			local n = Vector3.new(0, 0, side)
			local face = zl + side * PART_T / 2
			panel("Partition", "X", face, a - PART_T / 2, b + PART_T / 2, y, top, PART_T, n)
			addSeg("X", face, a + PART_T / 2, b - PART_T / 2, n)
		end)
	end

	-- Doublage des murs de grille au bout des sous-cases praticables (portes, palier)
	local SIDES = {
		W = { axis = "Z", line = x0, n = Vector3.new(1, 0, 0), base = z0, cell = function(t)
			return walk(0, t)
		end, c0 = "SW", c1 = "NW" },
		E = { axis = "Z", line = x0 + CELL, n = Vector3.new(-1, 0, 0), base = z0, cell = function(t)
			return walk(2, t)
		end, c0 = "SE", c1 = "NE" },
		S = { axis = "X", line = z0, n = Vector3.new(0, 0, 1), base = x0, cell = function(t)
			return walk(t, 0)
		end, c0 = "SW", c1 = "SE" },
		N = { axis = "X", line = z0 + CELL, n = Vector3.new(0, 0, -1), base = x0, cell = function(t)
			return walk(t, 2)
		end, c0 = "NW", c1 = "NE" },
	}
	local doorAt: { { any } } = {} -- portes vues du couloir : { centre, normale, axe, face }
	for side, sd in SIDES do
		if ctx.facade[side] or (ctx.inner and ctx.inner[side]) then
			continue -- la façade a déjà son doublage et ses fenêtres
		end
		local kind = L[side]
		if kind == "wide" or kind == "merge" then
			continue
		end
		-- portions praticables le long du bord
		local spans: { { number } } = {}
		for t = 0, 2 do
			if sd.cell(t) then
				local a, b = sd.base + B[t + 1], sd.base + B[t + 2]
				local last = spans[#spans]
				if last and math.abs(last[2] - a) < 0.01 then
					last[2] = b
				else
					table.insert(spans, { a, b })
				end
			end
		end
		if #spans == 0 then
			continue
		end
		local c = sd.base + CELL / 2
		local cut: { number }? = nil -- ouverture pleine hauteur
		local door: { number }? = nil -- ouverture de porte { a, b, haut }
		if kind == "open" then
			local half = ((ctx.openW and ctx.openW[side]) or band) / 2
			cut = { if corners[sd.c0] then sd.base - 1 else c - half, if corners[sd.c1] then sd.base + CELL + 1 else c + half }
		elseif kind == "door" then
			door = { c - 3, c + 3, y + DOOR_H }
		elseif kind == "shortcut" then
			door = { c - 2.5, c + 2.5, y + DOOR_H }
		elseif kind == "double" then
			door = { c - 6, c + 6, y + DOOR_H + 1 }
		elseif kind == "landmark" then
			door = { c - 3.6, c + 3.6, y + DOOR_H + 1 }
		end
		-- passage ouvert : chambranles de bois sur les tranches du mur de grille (posés
		-- par la cellule qui possède le bord Nord ou Est, pour ne pas les doubler)
		if cut and (side == "N" or side == "E") then
			for _, endAt in { { cut[1], -0.12, 0.26 }, { cut[2], -0.26, 0.12 } } do
				local e = endAt[1]
				if e > sd.base + 0.5 and e < sd.base + CELL - 0.5 then
					local a, b = e + endAt[2], e + endAt[3]
					local lo, hi = sd.line - GRID_HALF - 0.14, sd.line + GRID_HALF + 0.14
					local pr = props(RAIL, WOOD, true)
					if sd.axis == "X" then
						box("ArchCasing", Vector3.new(a, y, lo), Vector3.new(b, top - 0.5, hi), pr)
					else
						box("ArchCasing", Vector3.new(lo, y, a), Vector3.new(hi, top - 0.5, b), pr)
					end
				end
			end
		end
		local face = sd.line + (if sd.axis == "Z" then sd.n.X else sd.n.Z) * GRID_HALF
		local fixed = face + (if sd.axis == "Z" then sd.n.X else sd.n.Z) * LINE_T
		for _, s in spans do
			local pieces: { { number } } = { { s[1], s[2] } }
			if cut then
				local nxt = {}
				for _, p in pieces do
					if cut[1] > p[1] then
						table.insert(nxt, { p[1], math.min(p[2], cut[1]) })
					end
					if cut[2] < p[2] then
						table.insert(nxt, { math.max(p[1], cut[2]), p[2] })
					end
				end
				pieces = nxt
			end
			for _, p in pieces do
				if p[2] - p[1] < 0.05 then
					continue
				end
				if door and door[1] < p[2] and door[2] > p[1] then
					-- de part et d'autre de la porte, et au-dessus
					if door[1] - p[1] > 0.05 then
						panel("Lining", sd.axis, fixed, p[1], door[1], y, top, LINE_T, sd.n)
						addSeg(sd.axis, fixed, p[1], door[1], sd.n)
					end
					if p[2] - door[2] > 0.05 then
						panel("Lining", sd.axis, fixed, door[2], p[2], y, top, LINE_T, sd.n)
						addSeg(sd.axis, fixed, door[2], p[2], sd.n)
					end
					panel("Lining", sd.axis, fixed, door[1], door[2], door[3] + 0.6, top, LINE_T, sd.n)
					table.insert(doorAt, { c = c, n = sd.n, axis = sd.axis, fixed = fixed })
				else
					panel("Lining", sd.axis, fixed, p[1], p[2], y, top, LINE_T, sd.n)
					addSeg(sd.axis, fixed, p[1], p[2], sd.n)
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- Placement contre un mur : repère au pied du mur, x le long du mur, -z vers le couloir
	---------------------------------------------------------------------------
	local function segCF(s: Seg, along: number, h: number?): CFrame
		local p = if s.axis == "X" then Vector3.new(along, y + (h or 0), s.fixed) else Vector3.new(s.fixed, y + (h or 0), along)
		return CFrame.lookAt(p, p + s.n)
	end
	local function at(cf: CFrame, x: number, h: number, d: number, yaw: number?, pitch: number?, roll: number?): CFrame
		return cf * CFrame.new(x, h, -d) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch or 0), 0, math.rad(roll or 0))
	end
	-- Réserve une place de largeur w sur un mur ; renvoie le repère au centre de la place
	local function claim(w: number, minLen: number?): (CFrame?, Seg?)
		local order = {}
		for k in segs do
			table.insert(order, k)
		end
		for k = #order, 2, -1 do
			local r = rng:NextInteger(1, k)
			order[k], order[r] = order[r], order[k]
		end
		for _, k in order do
			local s = segs[k]
			local len = s.b - s.a
			if len < math.max(w + 0.4, minLen or 0) then
				continue
			end
			for _ = 1, 6 do
				local cen = rng:NextNumber(s.a + w / 2 + 0.2, s.b - w / 2 - 0.2)
				local free = true
				for _, u in s.used do
					if cen + w / 2 > u[1] - 0.3 and cen - w / 2 < u[2] + 0.3 then
						free = false
						break
					end
				end
				if free then
					table.insert(s.used, { cen - w / 2, cen + w / 2 })
					return segCF(s, cen), s
				end
			end
		end
		return nil, nil
	end

	---------------------------------------------------------------------------
	-- 3) Lumière : une source au plus, souvent aucune
	---------------------------------------------------------------------------
	local nearBarricade = false
	for _, k in ctx.near or {} do
		if k == "Barricaded" then
			nearBarricade = true
		end
	end
	-- Nuit lisible : le chemin principal est guidé par la lumière (applique qui grésille aux
	-- croisements, blocs de secours ailleurs) ; les couloirs de côté restent presque noirs.
	local guide = ctx.guide
	local junction = arms >= 3 or (open and next(corners) ~= nil)
	local roll = rng:NextNumber()
	local lightKind
	if nearBarricade then
		lightKind = "emergency"
	elseif guide then
		lightKind = if junction then "sconce" elseif roll < 0.6 then "emergency" else "none"
	else
		lightKind = if roll < 0.2 then "sconce" elseif roll < 0.3 then "emergency" else "none"
	end
	local forceFlicker = guide ~= nil and junction
	if lightKind == "sconce" then
		-- applique du réseau : la coupure de l'étage décide si elle s'allume (HotelBuilder.powerCut)
		local cf = claim(1.2, 3)
		if cf then
			put("SconceBracket", Vector3.new(0.3, 0.9, 0.3), at(cf, 0, 7.0, 0.15), props(Color3.fromRGB(96, 80, 52), METAL))
			put("SconceArm", Vector3.new(0.14, 0.14, 0.7), at(cf, 0, 7.2, 0.45), props(Color3.fromRGB(96, 80, 52), METAL))
			local shade = put("Sconce", Vector3.new(0.8, 0.7, 0.8), at(cf, 0, 7.5, 0.8), props(Color3.fromRGB(128, 124, 108), Enum.Material.Glass, false, { Transparency = 0.3 }))
			shade:AddTag("FloorLight")
			shade:SetAttribute("Floor", floorIndex)
			Geo.fixture(shade, "applique", rng, if forceFlicker then true else nil)
		end
	elseif lightKind == "emergency" then
		-- bloc de secours sur batterie : lueur froide et faible, toujours allumée
		local cf: CFrame? = nil
		if nearBarricade then
			-- au-dessus de la porte de la chambre barricadée : de quoi deviner l'embrasure
			for _, d in doorAt do
				local p = if d.axis == "X" then Vector3.new(d.c, y, d.fixed) else Vector3.new(d.fixed, y, d.c)
				cf = CFrame.lookAt(p, p + d.n) * CFrame.new(3.6, 0, 0)
				break
			end
		end
		if not cf then
			cf = claim(1.4, 2)
		end
		if cf then
			put("EmergencyBox", Vector3.new(1.3, 0.45, 0.3), at(cf, 0, 10.6, 0.15), props(Color3.fromRGB(92, 90, 84), SMOOTH))
			local lamp = put("EmergencyLamp", Vector3.new(0.9, 0.16, 0.2), at(cf, 0, 10.35, 0.2), props(Color3.fromRGB(58, 64, 74), Enum.Material.Glass, false, { Transparency = 0.2 }))
			Geo.fixture(lamp, "secours", rng)
		end
	end

	---------------------------------------------------------------------------
	-- 3 bis) Balisage du chemin principal, en matériau lumineux (aucune vraie lumière) :
	-- bandes phosphorescentes au sol, chevrons vers l'escalier, flèche peinte au mur,
	-- veilleuse verte au ras du sol.
	---------------------------------------------------------------------------
	if guide then
		local SIDE = { N = Vector3.new(0, 0, 1), S = Vector3.new(0, 0, -1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) }
		local PHOSPHOR = Color3.fromRGB(62, 150, 104)
		local CHEVRON = Color3.fromRGB(96, 214, 146)
		local cen = Vector3.new(x0 + CELL / 2, y + 0.1, z0 + CELL / 2)
		local glowProps = function(color: Color3, transp: number): { [string]: any }
			return props(color, Enum.Material.Neon, false, { Transparency = transp, CastShadow = false, CanQuery = false, CanTouch = false })
		end
		-- bandes en pointillés le long d'une jambe du trajet (du centre vers un bord)
		local function dashes(dir: Vector3, from: number, to: number)
			local lat = Vector3.new(-dir.Z, 0, dir.X)
			local t = from
			while t + 1.4 <= to do
				for _, off in { -3.3, 3.3 } do
					local p = cen + dir * (t + 0.7) + lat * off
					put("GlowStrip", Vector3.new(0.16, 0.02, 1.4), CFrame.lookAt(p, p + dir), glowProps(PHOSPHOR, 0.3))
				end
				t += 2.2
			end
		end
		local toward = if guide.toward then SIDE[guide.toward] else nil
		local from = if guide.from then SIDE[guide.from] else nil
		if toward and from and toward:Dot(from) < -0.5 then
			dashes(toward, -CELL / 2, CELL / 2) -- tout droit : une seule bande continue
		else
			for _, d in { toward, from } do
				if d then
					dashes(d, 3.6, CELL / 2)
				end
			end
		end
		-- chevrons peints au centre, pointés vers l'escalier
		if toward and not (collapsed and holeRect) then
			for k = 0, 1 do
				local tip = cen + toward * (0.4 + k * 1.3)
				local lat = Vector3.new(-toward.Z, 0, toward.X)
				for _, sgn in { -1, 1 } do
					local mid = tip - toward * 0.55 + lat * sgn * 0.55
					local cf = CFrame.lookAt(mid, mid + (tip - (tip - toward * 1.1 + lat * sgn * 1.1)))
					put("GlowChevron", Vector3.new(0.22, 0.02, 1.5), cf, glowProps(CHEVRON, 0.15))
				end
			end
		end
		-- flèche « ESCALIER » peinte en peinture luminescente sur un mur latéral
		if toward and not open then
			for _ = 1, 3 do
				local cf = claim(3.4, 3.6)
				if not cf then
					break
				end
				local right = -cf.RightVector -- droite de celui qui regarde le mur
				local dot = toward:Dot(right)
				if math.abs(dot) > 0.5 then
					local plate = Geo.plate(lv, "StairArrowPaint", at(cf, 0, 5.2, 0.12).Position, cf.LookVector, Vector2.new(3.2, 0.75), if dot > 0 then "ESCALIER  →" else "←  ESCALIER", Color3.fromRGB(110, 225, 160))
					plate.Transparency = 1
					plate.CastShadow = false
					local gui = plate:FindFirstChildOfClass("SurfaceGui")
					if gui then
						gui.Brightness = 1.1
					end
					break
				end
			end
		end
		-- veilleuse de secours au ras du sol
		local cfv = claim(0.8, 2)
		if cfv then
			put("PilotLightBox", Vector3.new(0.6, 0.32, 0.12), at(cfv, 0, 1.0, 0.06), props(Color3.fromRGB(70, 72, 70), SMOOTH))
			put("PilotLight", Vector3.new(0.44, 0.16, 0.04), at(cfv, 0, 1.0, 0.13), glowProps(Color3.fromRGB(120, 255, 170), 0.1))
		end
	end

	-- Plafonnier mort au milieu du passage : globe fêlé au bout de sa chaîne, ampoule grise
	if lightKind ~= "sconce" then
		local r0 = rects[1]
		local c = Vector3.new((r0[1] + r0[3]) / 2, top, (r0[2] + r0[4]) / 2)
		if not (holeRect and c.X > holeRect[1] - 1 and c.X < holeRect[3] + 1 and c.Z > holeRect[2] - 1 and c.Z < holeRect[4] + 1) then
			put("DeadFixtureRose", Vector3.new(0.9, 0.12, 0.9), CFrame.new(c - Vector3.new(0, 0.12, 0)), props(Color3.fromRGB(96, 80, 52), METAL))
			put("DeadFixtureChain", Vector3.new(0.06, 1.2, 0.06), CFrame.new(c - Vector3.new(0, 0.75, 0)), props(Color3.fromRGB(70, 60, 44), METAL))
			local tilt = CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), 0, math.rad(rng:NextNumber(-12, 12)))
			local globe = Geo.ball(lv, "DeadGlobe", c - Vector3.new(0, 1.65, 0), 1.0, props(Color3.fromRGB(110, 106, 92), Enum.Material.Glass, false, { Transparency = 0.35 }))
			globe.CFrame = globe.CFrame * tilt
			-- le globe a éclaté d'un côté : éclats au sol
			for k = 1, 2 do
				put("GlassShard", Vector3.new(0.3, 0.03, 0.22), CFrame.new(c.X + rng:NextNumber(-1.2, 1.2), y + 0.1 + k * 0.01, c.Z + rng:NextNumber(-1.2, 1.2)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), props(Color3.fromRGB(120, 126, 120), Enum.Material.Glass, false, { Transparency = 0.3 }))
			end
		end
	end
	-- applique morte : bras tordu, tulipe brisée (une sur deux cellules)
	if rng:NextNumber() < 0.55 then
		local cf = claim(1.2, 2.4)
		if cf then
			put("DeadSconceBracket", Vector3.new(0.3, 0.9, 0.3), at(cf, 0, 7.0, 0.15), props(Color3.fromRGB(88, 74, 50), METAL))
			put("DeadSconceArm", Vector3.new(0.14, 0.14, 0.7), at(cf, 0, 7.1, 0.45, 0, -25), props(Color3.fromRGB(88, 74, 50), METAL))
			put("BrokenTulip", Vector3.new(0.6, 0.35, 0.6), at(cf, 0.05, 6.9, 0.8, 0, 160, 20), props(Color3.fromRGB(130, 122, 100), Enum.Material.Glass, false, { Transparency = 0.25 }))
		end
	end

	---------------------------------------------------------------------------
	-- 4) Saleté : moisissure dans les angles, auréoles au plafond, papier qui se décolle
	---------------------------------------------------------------------------
	-- moisissure : au bout gauche d'un mur, vue depuis le couloir (l'image est dense à gauche)
	local mouldCount = if variant == "normal" then 1 else 2
	for _ = 1, mouldCount do
		local s = segs[rng:NextInteger(1, math.max(1, #segs))]
		if s and s.b - s.a > 2.4 then
			local leftEnd = s.a
			local cfA = segCF(s, s.a)
			local viewerRight = (-cfA.LookVector):Cross(Vector3.yAxis)
			local axisV = if s.axis == "X" then Vector3.xAxis else Vector3.zAxis
			if axisV:Dot(viewerRight) < 0 then
				leftEnd = s.b -- l'extrémité « gauche » est celle de plus grande coordonnée
			end
			local dir = if leftEnd == s.a then 1 else -1
			local cf = segCF(s, leftEnd + dir * 1.25)
			decal("Mould", Vector3.new(2.5, H - 0.8, 0.02), at(cf, 0, 0.6 + (H - 0.8) / 2, 0.03), Textures.mould, Enum.NormalId.Front)
		end
	end
	-- auréole d'eau au plafond
	do
		local r = rects[1]
		local cx, cz = rng:NextNumber(r[1] + 2, r[3] - 2), rng:NextNumber(r[2] + 2, r[4] - 2)
		local sz = rng:NextNumber(4, 6.5)
		decal("CeilingStain", Vector3.new(sz, 0.02, sz), CFrame.new(cx, top - 0.09, cz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Textures.stain, Enum.NormalId.Bottom, 0.3)
	end
	-- papier peint qui se décolle (lé courbé, au-dessus de la crue)
	if rng:NextNumber() < 0.6 then
		local cf = claim(1.6, 3)
		if cf then
			local strip = put("PeelingPaper", Vector3.new(1.5, 3.2, 0.03), at(cf, 0, 9.6, 0.5, 0, -24, 4), props(theme.wall:Lerp(Color3.fromRGB(150, 130, 90), 0.4), SMOOTH, false, { CastShadow = true }))
			tex(strip, Enum.NormalId.Front, wallTex, 8, H, rng:NextNumber(0, 8), 2.0)
			put("PeelingBack", Vector3.new(1.5, 3.2, 0.02), at(cf, 0, 9.6, 0.52, 0, -24, 4), props(Color3.fromRGB(176, 166, 140), SMOOTH))
			put("BarePlaster", Vector3.new(1.5, 3.0, 0.02), at(cf, 0, 9.5, 0.02), props(Color3.fromRGB(128, 122, 108), Enum.Material.Plaster))
		end
	end

	---------------------------------------------------------------------------
	-- 5) Objets (variante normale), choisis au hasard
	---------------------------------------------------------------------------
	local DARK_WOOD = theme.wainscot:Lerp(Color3.fromRGB(30, 22, 16), 0.35)
	local catalog: { [string]: () -> () } = {
		console = function()
			local cf = claim(2.8, 3)
			if not cf then
				return
			end
			put("ConsoleTop", Vector3.new(2.6, 0.15, 0.9), at(cf, 0, 2.9, 0.55), props(DARK_WOOD, WOOD, true))
			for _, x in { -1.15, 1.15 } do
				put("ConsoleLeg", Vector3.new(0.14, 2.8, 0.14), at(cf, x, 1.42, 0.25), props(DARK_WOOD, WOOD))
				put("ConsoleLeg", Vector3.new(0.14, 2.8, 0.14), at(cf, x, 1.42, 0.85), props(DARK_WOOD, WOOD))
			end
			local lamp = Geo.cylinder(lv, "LampBase", at(cf, -0.6, 3.25, 0.5).Position, 0.22, 0.6, props(Color3.fromRGB(110, 92, 58), METAL))
			lamp.CanCollide = false
			put("LampShade", Vector3.new(0.9, 0.6, 0.9), at(cf, -0.6, 3.85, 0.5, 0, 0, 14), props(Color3.fromRGB(122, 110, 84), FABRIC))
			local vase = Geo.cylinder(lv, "Vase", at(cf, 0.7, 3.35, 0.5).Position, 0.25, 0.75, props(Color3.fromRGB(70, 82, 86), Enum.Material.Glass))
			vase.CanCollide = false
			for k = -1, 1 do
				put("DeadStem", Vector3.new(0.05, 1.1, 0.05), at(cf, 0.7 + k * 0.12, 4.15, 0.5, 0, 0, k * 18 + 6), props(Color3.fromRGB(76, 62, 40)))
			end
		end,
		painting = function()
			local cf = claim(2.4, 3)
			if not cf then
				return
			end
			-- tableau tombé, appuyé contre le mur, toile assombrie
			put("FallenFrame", Vector3.new(2.4, 1.8, 0.14), at(cf, 0, 0.95, 0.45, 0, -14), props(Color3.fromRGB(96, 76, 48), WOOD, true))
			put("FallenCanvas", Vector3.new(2.0, 1.4, 0.04), at(cf, 0, 0.95, 0.54, 0, -14), props(Color3.fromRGB(52, 50, 44), SMOOTH))
			put("FrameNail", Vector3.new(0.08, 0.08, 0.2), at(cf, 0, 7.4, 0.08), props(Color3.fromRGB(70, 66, 60), METAL))
		end,
		cart = function()
			local cf = claim(2.8, 3.2)
			if not cf then
				return
			end
			-- chariot de service renversé sur le flanc, assiettes au sol
			local c = at(cf, 0, 0.7, 0.75, 4)
			put("CartBody", Vector3.new(2.6, 1.3, 1.2), c, props(Color3.fromRGB(150, 142, 128), METAL, true))
			put("CartTray", Vector3.new(2.6, 0.08, 1.0), c * CFrame.new(0, 0, -0.66), props(Color3.fromRGB(110, 104, 94), METAL))
			for _, x in { -1.1, 1.1 } do
				local w = put("CartWheel", Vector3.new(0.2, 0.5, 0.5), c * CFrame.new(x, -0.55, 0.65) * CFrame.Angles(0, math.rad(90), 0), props(Color3.fromRGB(30, 30, 30), Enum.Material.Rubber))
				w.Shape = Enum.PartType.Cylinder
			end
			for k = 1, 2 do
				local pl = Geo.cylinder(lv, "Plate", at(cf, -0.8 + k * 0.9, 0.12, 1.8 + k * 0.2).Position, 0.45, 0.06, props(Color3.fromRGB(176, 170, 156), SMOOTH))
				pl.CanCollide = false
			end
		end,
		chair = function()
			local cf = claim(2, 2.4)
			if not cf then
				return
			end
			-- chaise renversée sur le dos
			local c = at(cf, 0, 0.18, 0.9, rng:NextNumber(-20, 20))
			put("ChairBack", Vector3.new(1.6, 0.16, 2.0), c, props(DARK_WOOD, WOOD, true))
			put("ChairSeat", Vector3.new(1.6, 1.6, 0.18), c * CFrame.new(0, 0.85, 0.92), props(theme.carpet:Lerp(Color3.fromRGB(60, 50, 40), 0.5), FABRIC, true))
			for _, x in { -0.65, 0.65 } do
				put("ChairLeg", Vector3.new(0.14, 0.14, 1.6), c * CFrame.new(x, 1.55, 0.2), props(DARK_WOOD, WOOD))
			end
		end,
		papers = function()
			local cf = claim(2.2, 2.4)
			if not cf then
				return
			end
			for k = 1, 3 do
				put("WetPaper", Vector3.new(0.9, 0.02, 1.2), at(cf, rng:NextNumber(-0.8, 0.8), 0.1 + k * 0.006, rng:NextNumber(0.5, 1.4), rng:NextNumber(-40, 40)), props(Color3.fromRGB(150, 142, 118), SMOOTH))
			end
		end,
		plant = function()
			local cf = claim(1.4, 2)
			if not cf then
				return
			end
			local pot = Geo.cylinder(lv, "Pot", at(cf, 0, 0.8, 0.65).Position, 0.55, 1.6, props(Color3.fromRGB(104, 70, 50), Enum.Material.Slate))
			pot.CanCollide = true
			for k = 1, 3 do
				put("DryFrond", Vector3.new(0.08, 2.0 + k * 0.3, 0.3), at(cf, (k - 2) * 0.2, 2.6 + k * 0.15, 0.65, k * 40, 0, (k - 2) * 25), props(Color3.fromRGB(92, 78, 50), FABRIC))
			end
		end,
		extinguisher = function()
			local cf = claim(1.3, 2)
			if not cf then
				return
			end
			put("ExtCabinet", Vector3.new(1.2, 2.0, 0.35), at(cf, 0, 6.2, 0.18), props(Color3.fromRGB(118, 36, 30), METAL))
			put("ExtGlass", Vector3.new(1.0, 1.8, 0.04), at(cf, 0, 6.2, 0.37), props(Color3.fromRGB(70, 80, 80), Enum.Material.Glass, false, { Transparency = 0.5 }))
			put("ExtSign", Vector3.new(1.0, 0.3, 0.04), at(cf, 0, 7.5, 0.1), props(Color3.fromRGB(150, 40, 34), SMOOTH))
		end,
		suitcase = function()
			local cf = claim(2, 2.2)
			if not cf then
				return
			end
			put("Suitcase", Vector3.new(1.8, 1.3, 0.6), at(cf, 0, 0.65, 0.4, rng:NextNumber(-10, 10), -8), props(Color3.fromRGB(72, 52, 40), Enum.Material.Leather, true))
			put("SuitcaseHandle", Vector3.new(0.6, 0.12, 0.12), at(cf, 0, 1.38, 0.38), props(Color3.fromRGB(40, 32, 26), Enum.Material.Leather))
		end,
		rubble = function()
			local cf = claim(2.4, 2.6)
			if not cf then
				return
			end
			for k = 1, 4 do
				local s = rng:NextNumber(0.35, 0.8)
				put("PlasterChunk", Vector3.new(s * 1.4, s * 0.6, s), at(cf, rng:NextNumber(-1, 1), s * 0.3, rng:NextNumber(0.3, 1.1), rng:NextNumber(0, 90), rng:NextNumber(-10, 10)), props(Color3.fromRGB(150, 144, 130), Enum.Material.Concrete, k == 1))
			end
		end,
	}
	catalog.frame = function()
		local cf = claim(2.4, 3)
		if not cf then
			return
		end
		-- cadre resté accroché, de travers, verre fendu, toile noircie par l'humidité
		local tilt = rng:NextNumber(-9, 9)
		put("WallFrame", Vector3.new(2.2, 1.6, 0.12), at(cf, 0, 7.6, 0.07, 0, 0, tilt), props(Color3.fromRGB(96, 76, 48), WOOD))
		put("WallCanvas", Vector3.new(1.8, 1.2, 0.03), at(cf, 0, 7.6, 0.14, 0, 0, tilt), props(Color3.fromRGB(48, 50, 42), SMOOTH))
		put("GlassCrack", Vector3.new(1.6, 0.03, 0.02), at(cf, 0.1, 7.7, 0.17, 0, 0, tilt + 33), props(Color3.fromRGB(140, 144, 138), SMOOTH))
	end
	local CATALOG_KEYS = { "console", "painting", "cart", "chair", "papers", "plant", "extinguisher", "suitcase", "rubble", "frame", "frame" }

	if variant == "normal" then
		local count = if open then rng:NextInteger(2, 3) else rng:NextInteger(3, 4)
		local picked: { [string]: boolean } = {}
		for _ = 1, count do
			local key = CATALOG_KEYS[rng:NextInteger(1, #CATALOG_KEYS)]
			if not picked[key] then
				picked[key] = true
				catalog[key]()
			end
		end
		-- flaque (le toit fuit encore)
		if rng:NextNumber() < 0.4 then
			local r = rects[1]
			local px, pz = rng:NextNumber(r[1] + 1.5, r[3] - 1.5), rng:NextNumber(r[2] + 1.5, r[4] - 1.5)
			put("Puddle", Vector3.new(rng:NextNumber(2, 3.4), 0.02, rng:NextNumber(1.6, 2.6)), CFrame.new(px, y + 0.095, pz) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), props(Color3.fromRGB(30, 38, 38), Enum.Material.Glass, false, { Transparency = 0.3, Reflectance = 0.15, CastShadow = false }))
		end
	end
	if variant ~= "normal" then
		catalog[if rng:NextNumber() < 0.6 then "frame" else "extinguisher"]()
	end

	---------------------------------------------------------------------------
	-- 6) Variante « effondré » : le faux plafond a cédé, gravats contre un mur
	---------------------------------------------------------------------------
	if collapsed and holeRect then
		local hr = holeRect :: { number }
		local hc = Vector3.new((hr[1] + hr[3]) / 2, top, (hr[2] + hr[4]) / 2)
		-- cavité : béton brut de la dalle, sombre, armatures et conduites à nu
		box("SlabCavity", Vector3.new(hr[1], top - 0.03, hr[2]), Vector3.new(hr[3], top - 0.01, hr[4]), props(Color3.fromRGB(46, 44, 40), Enum.Material.Concrete, false, { CastShadow = false }))
		for k = 1, 3 do
			local alongX = (hr[3] - hr[1]) > (hr[4] - hr[2])
			local off = (k - 2) * 1.6
			local p = if alongX then Vector3.new(hc.X, top - 0.25, hc.Z + off) else Vector3.new(hc.X + off, top - 0.25, hc.Z)
			local len = (if alongX then hr[3] - hr[1] else hr[4] - hr[2]) + 1
			put("Rebar", if alongX then Vector3.new(len, 0.1, 0.1) else Vector3.new(0.1, 0.1, len), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(k * 3 - 6)), props(Color3.fromRGB(92, 56, 38), Enum.Material.CorrodedMetal))
		end
		local pipe = put("Pipe", Vector3.new(0.5, 0.5, 9), CFrame.new(hc + Vector3.new(1.2, -0.6, 0)) * CFrame.Angles(math.rad(6), if (hr[3] - hr[1]) > (hr[4] - hr[2]) then math.rad(90) else 0, 0) * CFrame.Angles(0, math.rad(90), 0), props(Color3.fromRGB(70, 66, 60), Enum.Material.CorrodedMetal))
		pipe.Shape = Enum.PartType.Cylinder
		-- plaques de plâtre pendantes au bord du trou
		put("HangingPlaster", Vector3.new(3.2, 0.12, 2.0), CFrame.new(hr[1] + 1.6, top - 1.0, hr[2] + 0.2) * CFrame.Angles(math.rad(-55), 0, math.rad(6)), props(Color3.fromRGB(128, 122, 108), Enum.Material.Plaster))
		put("HangingPlaster", Vector3.new(2.4, 0.12, 1.6), CFrame.new(hr[3] - 1.2, top - 0.8, hr[4] - 0.2) * CFrame.Angles(math.rad(48), 0, math.rad(-8)), props(Color3.fromRGB(120, 114, 100), Enum.Material.Plaster))
		for k = 1, 2 do
			put("DanglingWire", Vector3.new(0.05, 2.4 + k, 0.05), CFrame.new(hc + Vector3.new(-1 + k, -1.4 - k / 2, 0.6 * k)) * CFrame.Angles(0, 0, math.rad(8 * k - 12)), props(Color3.fromRGB(20, 20, 20), Enum.Material.Rubber))
		end
		-- poussière qui tombe encore
		local dust = put("DustSource", Vector3.new(hr[3] - hr[1] - 1, 0.2, hr[4] - hr[2] - 1), CFrame.new(hc - Vector3.new(0, 0.4, 0)), props(Color3.new(1, 1, 1), SMOOTH, false, { Transparency = 1, CastShadow = false, CanQuery = false }))
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = 4
		pe.Lifetime = NumberRange.new(4, 7)
		pe.Speed = NumberRange.new(0.6, 1.4)
		pe.EmissionDirection = Enum.NormalId.Bottom
		pe.SpreadAngle = Vector2.new(15, 15)
		pe.Size = NumberSequence.new(0.06)
		pe.LightInfluence = 1
		pe.Color = ColorSequence.new(Color3.fromRGB(190, 184, 170))
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(1, 1) })
		pe.Parent = dust
		-- gravats et poutre tombée contre un mur (le passage reste large de 5 studs au moins)
		local cf = claim(5, 5.4) or claim(3.6, 3.8)
		if cf then
			for k = 1, 7 do
				local s = rng:NextNumber(0.6, 1.3)
				local x = rng:NextNumber(-2, 2)
				local d = rng:NextNumber(0.4, 1.6)
				put("Rubble", Vector3.new(s * 1.5, s * 0.8, s * 1.2), at(cf, x, s * 0.35 + (if k > 4 then 0.5 else 0), d, rng:NextNumber(0, 180), rng:NextNumber(-15, 15), rng:NextNumber(-15, 15)), props(Color3.fromRGB(132, 126, 114):Lerp(Color3.fromRGB(80, 76, 70), rng:NextNumber()), Enum.Material.Concrete, true))
			end
			for k = 1, 3 do
				put("CeilingTile", Vector3.new(1.6, 0.1, 1.4), at(cf, rng:NextNumber(-2.5, 2.5), 0.15 + k * 0.04, rng:NextNumber(1.8, 2.6), rng:NextNumber(0, 90), rng:NextNumber(-8, 8)), props(Color3.fromRGB(130, 124, 110), Enum.Material.Plaster))
			end
			-- poutre : un bout au sol, l'autre appuyé haut contre le mur
			put("FallenBeam", Vector3.new(6, 0.6, 0.8), at(cf, 0, 1.7, 0.6, 0, 0, 28), props(Color3.fromRGB(78, 58, 40), WOOD, true))
		end
		put("Plank", Vector3.new(0.9, 0.18, 3.4), CFrame.new(hc.X + 1.6, y + 0.2, hc.Z - 1.2) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 180)), math.rad(4)), props(Color3.fromRGB(96, 74, 52), Enum.Material.WoodPlanks))
	end

	---------------------------------------------------------------------------
	-- 7) Variante « à moitié inondé » : le plancher a cédé, l'eau stagne au sol
	---------------------------------------------------------------------------
	if flooded then
		local depth = rng:NextNumber(0.5, 0.7)
		-- eau noire et lisse, retenue par un bourrelet de vase aux bords de la cellule
		local BANK = 1.4
		for _, r in rects do
			local a = { r[1], r[2], r[3], r[4] }
			local ends: { { any } } = {}
			if math.abs(r[1] - x0) < 0.01 then
				a[1] += BANK
				table.insert(ends, { Vector3.new(r[1] + BANK / 2, 0, (r[2] + r[4]) / 2), Vector3.new(-1, 0, 0), r[4] - r[2] })
			end
			if math.abs(r[3] - (x0 + CELL)) < 0.01 then
				a[3] -= BANK
				table.insert(ends, { Vector3.new(r[3] - BANK / 2, 0, (r[2] + r[4]) / 2), Vector3.new(1, 0, 0), r[4] - r[2] })
			end
			if math.abs(r[2] - z0) < 0.01 then
				a[2] += BANK
				table.insert(ends, { Vector3.new((r[1] + r[3]) / 2, 0, r[2] + BANK / 2), Vector3.new(0, 0, -1), r[3] - r[1] })
			end
			if math.abs(r[4] - (z0 + CELL)) < 0.01 then
				a[4] -= BANK
				table.insert(ends, { Vector3.new((r[1] + r[3]) / 2, 0, r[4] - BANK / 2), Vector3.new(0, 0, 1), r[3] - r[1] })
			end
			local w = box("StandingWater", Vector3.new(a[1], y + 0.08, a[2]), Vector3.new(a[3], y + depth, a[4]), props(Color3.fromRGB(10, 14, 13), SMOOTH, false, { Transparency = 0.12, Reflectance = 0.3, CastShadow = false, CanQuery = false }))
			if w then
				tex(w, Enum.NormalId.Top, Textures.silt, 6, 6, rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0.8)
			end
			for _, e in ends do
				-- talus de vase : du niveau de l'eau (côté intérieur) au sol (côté extérieur)
				local c = Vector3.new((e[1] :: Vector3).X, y + 0.08 + depth / 2, (e[1] :: Vector3).Z)
				local out = e[2] :: Vector3
				local cf = CFrame.lookAt(c, c - out) -- le WedgePart monte vers -z local
				local wedge = Instance.new("WedgePart")
				wedge.Name = "MudBank"
				wedge.Size = Vector3.new((e[3] :: number) + 0.02, depth + 0.04, BANK)
				wedge.CFrame = cf * CFrame.Angles(0, math.rad(180), 0)
				wedge.Anchored = true
				wedge.CanCollide = false
				wedge.Color = Color3.fromRGB(46, 40, 30)
				wedge.Material = Enum.Material.Mud
				wedge.Parent = lv
			end
		end
		local r = rects[1]
		local float = {
			{ "FloatingPlank", Vector3.new(0.8, 0.16, 3.2), Color3.fromRGB(92, 70, 50), WOOD },
			{ "FloatingPaper", Vector3.new(0.9, 0.02, 1.2), Color3.fromRGB(150, 142, 118), SMOOTH },
			{ "FloatingPaper", Vector3.new(0.8, 0.02, 1.1), Color3.fromRGB(140, 132, 110), SMOOTH },
			{ "FloatingCushion", Vector3.new(1.6, 0.35, 1.6), theme.carpet:Lerp(Color3.fromRGB(70, 60, 50), 0.6), FABRIC },
			{ "FloatingBottle", Vector3.new(0.35, 0.35, 1.0), Color3.fromRGB(90, 110, 96), Enum.Material.Glass },
		}
		for _, fl in float do
			local px, pz = rng:NextNumber(r[1] + 1, r[3] - 1), rng:NextNumber(r[2] + 1, r[4] - 1)
			put(fl[1] :: string, fl[2] :: Vector3, CFrame.new(px, y + depth + (fl[2] :: Vector3).Y * 0.2, pz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.rad(rng:NextNumber(-4, 4))), props(fl[3] :: Color3, fl[4] :: Enum.Material))
		end
		-- planche de plancher soulevée qui crève la surface
		put("BrokenFloorboard", Vector3.new(0.8, 0.16, 4.0), CFrame.new(r[1] + 2, y + depth, (r[2] + r[4]) / 2) * CFrame.Angles(math.rad(14), math.rad(70), 0), props(Color3.fromRGB(80, 60, 42), Enum.Material.WoodPlanks))
		-- gouttes depuis l'auréole du plafond, et leur son
		local drip = put("DripSource", Vector3.new(1.5, 0.2, 1.5), CFrame.new((r[1] + r[3]) / 2 + 1, top - 0.3, (r[2] + r[4]) / 2), props(Color3.new(1, 1, 1), SMOOTH, false, { Transparency = 1, CastShadow = false, CanQuery = false }))
		drip:AddTag("DripSound")
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = 2.5
		pe.Lifetime = NumberRange.new(1.0, 1.2)
		pe.Speed = NumberRange.new(9, 11)
		pe.EmissionDirection = Enum.NormalId.Bottom
		pe.SpreadAngle = Vector2.new(2, 2)
		pe.Size = NumberSequence.new(0.05)
		pe.LightInfluence = 1
		pe.Color = ColorSequence.new(Color3.fromRGB(170, 190, 190))
		pe.Transparency = NumberSequence.new(0.3)
		pe.Parent = drip
	end

	---------------------------------------------------------------------------
	-- Point de butin et budget mesuré
	---------------------------------------------------------------------------
	local r = rects[1]
	-- inondé : hors de la ligne de la planche soulevée (qui traverse le milieu en z)
	local dz = if flooded then (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(1.3, 1.8) else rng:NextNumber(-1.5, 1.5)
	ctx.spot(Vector3.new((r[1] + r[3]) / 2 + rng:NextNumber(-1.5, 1.5), y + (if flooded then 1.2 else 0.9), (r[2] + r[4]) / 2 + dz), "Corridor")
	local parts, lights = 0, 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	root:SetAttribute("Parts", parts)
	root:SetAttribute("Lights", lights)
	root:SetAttribute("Shape", shape)
	root:SetAttribute("Variant", variant)
	root.Parent = ctx.level
end

return Corridor
