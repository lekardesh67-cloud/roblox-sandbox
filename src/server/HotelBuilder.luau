--!strict
-- Construit le « Grand Hôtel Marée » à partir d'un plan généré (FloorPlan) : une graine
-- par partie, façade fixe (Config.Building), étages en modules de 16 studs.
-- Les systèmes de jeu ne dépendent que des tags posés ici :
--   HotelStart, LootSpawn (attr Floor, Room, RoomKind, Depth), FirstItem, MidExit (attr Floor),
--   Radio, Helipad, DoorSlot (attr Floor, Lockable, Axis, Width, Height, Link),
--   StairGate (attr Floor, Axis, Width, Height, OutX, OutZ, Fuse*), FloorLight, Flicker,
--   OneWayDoor (raccourci : attr OpenX, OpenZ = côté depuis lequel il s'ouvre).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Decor = require(script.Parent:WaitForChild("Decor"))
local CenterRooms = require(script.Parent:WaitForChild("CenterRooms"))
local FloorPlan = require(script.Parent:WaitForChild("FloorPlan"))
local Modules = require(script.Parent:WaitForChild("HotelModules"))
local RoomBarricaded = require(script.Parent:WaitForChild("RoomBarricaded"))
local Corridor = require(script.Parent:WaitForChild("Corridor"))
local Landmarks = require(script.Parent:WaitForChild("Landmarks"))

local HotelBuilder = {}

local O = B.Origin
local FH = B.FloorHeight
local SLAB = B.SlabThickness
local W_T = B.WallThickness
local SX, SZ = B.Size.X, B.Size.Z
local CELL = FloorPlan.CELL
local LINTEL = 11 -- bas du linteau au-dessus des grandes ouvertures (escaliers)

local FACADE = Color3.fromRGB(226, 212, 186)
local FACADE_DARK = Color3.fromRGB(120, 92, 70)
local CEILING = Color3.fromRGB(196, 188, 176)
local MARBLE = Color3.fromRGB(230, 226, 216)
local BRASS = Color3.fromRGB(160, 122, 58)
local GLASS = Color3.fromRGB(130, 170, 190)
local EXIT_GREEN = Color3.fromRGB(90, 255, 140)

local DIR = Modules.DIR
local OPP = { N = "S", S = "N", E = "W", W = "E" }

-- Balcon de secours : devant la cellule (5,0), façade Sud (fixe, comme la façade)
local BALCONY_X = 88
local BALCONY_RECT = { BALCONY_X - 6, -10, BALCONY_X + 6, 0 }

local currentPlan: FloorPlan.Plan? = nil

---------------------------------------------------------------------------
-- Géométrie dérivée
---------------------------------------------------------------------------

function HotelBuilder.getLayout()
	local floorCount = #Floors
	local layout = {
		floorCount = floorCount,
		minX = O.X,
		maxX = O.X + SX,
		minZ = O.Z,
		maxZ = O.Z + SZ,
		center = O + Vector3.new(SX / 2, 0, SZ / 2),
	}
	function layout.floorY(i: number): number
		return O.Y + (i - 1) * FH
	end
	function layout.floorAt(y: number): number
		return math.clamp(math.floor((y - O.Y) / FH) + 1, 1, floorCount)
	end
	layout.roofY = layout.floorY(floorCount)
	layout.lobbyCenter = O + B.LobbyOffset
	return layout
end

function HotelBuilder.currentPlan(): FloorPlan.Plan?
	return currentPlan
end

local function w(rect: { number }): { number }
	return { rect[1] + O.X, rect[2] + O.Z, rect[3] + O.X, rect[4] + O.Z }
end

local function modRect(m: any): { number }
	return { m.x0 * CELL, m.z0 * CELL, (m.x0 + m.w) * CELL, (m.z0 + m.h) * CELL }
end

local function key(x: number, z: number): number
	return x * 16 + z
end

local function floorY(i: number): number
	return O.Y + (i - 1) * FH
end

-- Liaisons par cellule et par côté : { [clé de cellule] = { [côté] = type de liaison } }
local function linksByCell(pf: FloorPlan.Floor): { [number]: { [string]: string } }
	local cellLinks: { [number]: { [string]: string } } = {}
	local function note(c: { number }, side: string, kind: string)
		local k = key(c[1], c[2])
		cellLinks[k] = cellLinks[k] or {}
		cellLinks[k][side] = kind
	end
	for _, l in pf.links do
		if l.ca and l.cb and l.side then
			note(l.ca :: { number }, l.side :: string, l.kind)
			note(l.cb :: { number }, OPP[l.side :: string], l.kind)
		end
	end
	return cellLinks
end


-- Carrefours ouverts : sommet intérieur entouré de 4 cellules de circulation (couloir,
-- palier, foyer) reliées entre elles par des passages ouverts. Sans traitement, les recoins
-- des quatre couloirs y formaient un bloc carré de 2 × 2 au milieu du passage : on ouvre
-- ces recoins (sols et murs) pour un vrai carrefour d'un seul tenant.
-- Renvoie l'ensemble des sommets ouverts et, par cellule, les coins à ouvrir.
local OPEN_KINDS = { Corridor = true, Palier = true, Foyer = true }
local function openVertices(pf: FloorPlan.Floor, cellLinks: { [number]: { [string]: string } }): ({ [number]: boolean }, { [number]: { [string]: boolean } })
	local verts: { [number]: boolean } = {}
	local corners: { [number]: { [string]: boolean } } = {}
	local function kindAt(x: number, z: number): string?
		local id = pf.grid[key(x, z)]
		return id and pf.modules[id] and pf.modules[id].kind
	end
	local function joined(x: number, z: number, side: string, nx: number, nz: number): boolean
		if pf.grid[key(x, z)] == pf.grid[key(nx, nz)] then
			return true
		end
		local kind = (cellLinks[key(x, z)] or {})[side]
		return kind == "open" or kind == "wide"
	end
	for gx = 1, FloorPlan.COLS - 1 do
		for gz = 1, FloorPlan.ROWS - 1 do
			local cells = { { gx - 1, gz - 1, "NE" }, { gx, gz - 1, "NW" }, { gx - 1, gz, "SE" }, { gx, gz, "SW" } }
			local ok, anyCorridor = true, false
			for _, c in cells do
				local k = kindAt(c[1] :: number, c[2] :: number)
				if not k or not OPEN_KINDS[k] then
					ok = false
					break
				end
				anyCorridor = anyCorridor or k == "Corridor"
			end
			ok = ok
				and anyCorridor
				and joined(gx - 1, gz - 1, "E", gx, gz - 1)
				and joined(gx - 1, gz, "E", gx, gz)
				and joined(gx - 1, gz - 1, "N", gx - 1, gz)
				and joined(gx, gz - 1, "N", gx, gz)
			if ok then
				verts[key(gx, gz)] = true
				for _, c in cells do
					local k = key(c[1] :: number, c[2] :: number)
					corners[k] = corners[k] or {}
					corners[k][c[3] :: string] = true
				end
			end
		end
	end
	return verts, corners
end

-- Trou de la trémie de l'étage (coordonnées monde), le même que celui du module Shaft
local function shaftHole(pf: FloorPlan.Floor): { number }?
	if not pf.shaft then
		return nil
	end
	local s = pf.modules[pf.shaft]
	local facade = {}
	for _, side in FloorPlan.facadeSides(s.x0, s.z0) do
		facade[side] = true
	end
	return Modules.shaftRect(O.X + s.x0 * CELL, O.Z + s.z0 * CELL, linksByCell(pf)[key(s.x0, s.z0)] or {}, facade)
end

---------------------------------------------------------------------------
-- Façade fixe : une fenêtre par cellule, ouvertures spéciales (entrée, balcon)
---------------------------------------------------------------------------

local function facadeOpenings(side: string, floorIndex: number): { Geo.Opening }
	local def = Floors[floorIndex]
	local y = floorY(floorIndex)
	local list: { any } = {}
	if floorIndex == 1 and side == "S" then
		table.insert(list, { a = O.X + 59, b = O.X + 69, bottom = y, top = y + 10, special = "entrance" })
	end
	if def.exit == "mid" and side == "S" then
		table.insert(list, { a = O.X + BALCONY_X - 3, b = O.X + BALCONY_X + 3, bottom = y, top = y + B.DoorHeight, special = "balcony" })
	end
	local count = if side == "N" or side == "S" then SX / CELL else SZ / CELL
	local base = if side == "N" or side == "S" then O.X else O.Z
	local specials = table.clone(list)
	for k = 0, count - 1 do
		local c = base + k * CELL + CELL / 2
		local blocked = false
		for _, o in specials do
			if c + 2.5 > o.a - 1 and c - 2.5 < o.b + 1 then
				blocked = true
			end
		end
		if not blocked then
			table.insert(list, { a = c - 2, b = c + 2, bottom = y + 3.5, top = y + 10.5 })
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Escaliers
---------------------------------------------------------------------------

local function buildFlight(parent: Instance, f: Geo.Frame, u0: number, u1: number, vA: number, yA: number, vB: number, yB: number, color: Color3)
	local uc = (u0 + u1) / 2
	local a = f.toWorld(uc, vA, yA)
	local b = f.toWorld(uc, vB, yB)
	Geo.part(parent, "StairCollider", Vector3.new(u1 - u0, 1, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.5, 0), {
		Transparency = 1,
	})
	local n = B.StepsPerFlight
	local dv = (vB - vA) / n
	local rise = (yB - yA) / n
	for k = 1, n do
		local top = yA + k * rise
		Geo.lbox(parent, f, "Step", u0, vA + (k - 1) * dv, top - rise - 0.3, u1, vA + k * dv, top, {
			Color = color,
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
		})
		Geo.lbox(parent, f, "StepNose", u0 - 0.04, vA + k * dv - 0.25, top, u1 + 0.04, vA + k * dv + 0.05, top + 0.06, {
			Color = BRASS,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
		})
	end
end

local function glassRail(parent: Instance, a: Vector3, b: Vector3, height: number)
	Geo.box(parent, "RailGlass", a, b + Vector3.new(0, height - 0.3, 0), {
		Color = GLASS,
		Material = Enum.Material.Glass,
		Transparency = 0.55,
	})
	Geo.box(parent, "RailTop", a + Vector3.new(0, height - 0.3, 0), b + Vector3.new(0, height, 0), {
		Color = BRASS,
		Material = Enum.Material.Metal,
	})
end

local function stairFrame(m: any): Geo.Frame
	return Geo.frame(modRect(m), m.facing, O)
end

-- Position du tableau électrique : sur le mur latéral du palier, tout près de l'escalier
local function fusePlacement(stair: any, y: number): (Vector3, Vector3)
	local out = DIR[stair.facing]
	local px, pz
	if stair.facing == "S" then
		px, pz = stair.x0, stair.z0 - 1
	elseif stair.facing == "N" then
		px, pz = stair.x0, stair.z0 + stair.h
	elseif stair.facing == "W" then
		px, pz = stair.x0 - 1, stair.z0
	else
		px, pz = stair.x0 + stair.w, stair.z0
	end
	local along = Vector3.new(-out.Z, 0, out.X)
	local sideName = "N"
	for s, d in DIR do
		if d:Dot(along) > 0.9 then
			sideName = s
		end
	end
	local nd = FloorPlan.DIR[sideName]
	local facadeSide = not FloorPlan.inGrid(px + nd[1], pz + nd[2])
	local face = if facadeSide then 1 else 0.5
	local center = Vector3.new(O.X + px * CELL + CELL / 2, y + 4.5, O.Z + pz * CELL + CELL / 2)
	local edge = center - out * (CELL / 2)
	local pos = edge + out * 2.6 + along * (CELL / 2 - face - 0.45)
	return pos, -along
end

local function buildStairs(parent: Instance, stair: any, i: number, theme)
	local f = stairFrame(stair)
	local y = floorY(i)
	local yMid = y + FH / 2
	local yHigh = y + FH
	local landing = B.LandingDepth
	local back = f.D - 1
	local fw = B.FlightWidth
	local uA0, uA1 = 0.6, 0.6 + fw
	local uB1 = f.W - 0.6
	local uB0 = uB1 - fw
	local wood = Color3.fromRGB(105, 72, 50)

	Geo.lbox(parent, f, "StairFloor", 0, 0, y, f.W, back, y + 0.08, { Color = MARBLE, Material = Enum.Material.Marble })
	buildFlight(parent, f, uA0, uA1, 0, y, back - landing, yMid, wood)
	Geo.lbox(parent, f, "Landing", 0.6, back - landing, yMid - 1, f.W - 0.6, back, yMid, { Color = wood, Material = Enum.Material.Wood })
	buildFlight(parent, f, uB0, uB1, back - landing, yMid, 0, yHigh, wood)
	Geo.lbox(parent, f, "StairWall", uA1, 0, y, uB0, back - landing, yHigh - SLAB, { Color = theme.wall })
	Geo.lbox(parent, f, "StairWall", uB0, 0, y, uB1, 0.4, yHigh - SLAB - 0.6, { Color = theme.wainscot, Material = Enum.Material.Wood })
	local def = Floors[i]
	local text = `↑ ÉTAGE {i + 1}`
	local color = EXIT_GREEN
	if def.commitWarning then
		text = `↑ ÉTAGE {i + 1} · SORTIE SUIVANTE : TOIT`
		color = Color3.fromRGB(255, 120, 90)
	elseif i + 1 == #Floors then
		text = "↑ TOIT · HÉLICOPTÈRE"
	end
	local out = -f.dirIn
	Geo.plate(parent, "StairsSign", f.toWorld(f.W / 2, -0.65, y + 12), out, Vector2.new(10, 1.4), text, color)
	-- Lueur froide qui descend de la cage d'escalier : visible du palier, elle attire vers la montée
	local glow = Geo.part(parent, "StairGlow", Vector3.new(0.4, 0.2, 0.4), CFrame.new(f.toWorld(f.W / 2, back - landing / 2, yMid + 3.5)), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	Geo.light(glow, Color3.fromRGB(165, 185, 230), 1.8, 20)
	-- Grille de sécurité (Objectives décide à chaque partie si elle est fermée)
	local gateH = LINTEL
	local fusePos, fuseLook = fusePlacement(stair, y)
	Geo.marker(parent, "StairGate", "StairGate", f.toWorld(f.W / 2, -0.4, y + gateH / 2), {
		Floor = i,
		Axis = if math.abs(f.dirIn.X) > 0.5 then "Z" else "X",
		Width = f.W,
		Height = gateH,
		OutX = out.X,
		OutZ = out.Z,
		FuseX = fusePos.X,
		FuseY = fusePos.Y,
		FuseZ = fusePos.Z,
		FuseLookX = fuseLook.X,
		FuseLookZ = fuseLook.Z,
	})
end

local function buildArrival(parent: Instance, arrival: any, i: number)
	local f = stairFrame(arrival)
	local y = floorY(i)
	local uB0 = f.W - 0.6 - B.FlightWidth
	glassRail(parent, f.toWorld(0.5, 0.55, y), f.toWorld(uB0, 0.95, y), B.RailHeight)
	glassRail(parent, f.toWorld(0.5, f.D - 0.95, y), f.toWorld(f.W - 0.5, f.D - 0.55, y), B.RailHeight)
	glassRail(parent, f.toWorld(0.55, 0.95, y), f.toWorld(0.95, f.D - 0.95, y), B.RailHeight)
	glassRail(parent, f.toWorld(f.W - 0.95, 0.95, y), f.toWorld(f.W - 0.55, f.D - 0.95, y), B.RailHeight)
	local def = Floors[i]
	Geo.plate(parent, "FloorSign", f.toWorld(f.W / 2, 0.65, y + 12), f.dirIn, Vector2.new(10, 1.5), `ÉTAGE {i} · {string.upper(def.name)}`, Color3.fromRGB(255, 230, 170))
end

---------------------------------------------------------------------------
-- Murs et portes
---------------------------------------------------------------------------

local function doorTrim(parent: Instance, axis: string, fixed: number, o, color: Color3, depth: number?)
	local t = depth or (W_T / 2 + 0.25)
	local props = { Color = color, Material = if depth then Enum.Material.Metal else Enum.Material.Wood }
	if axis == "X" then
		Geo.box(parent, "DoorFrame", Vector3.new(o.a - 0.5, o.bottom, fixed - t), Vector3.new(o.a + 0.06, o.top - 0.06, fixed + t), props)
		Geo.box(parent, "DoorFrame", Vector3.new(o.b - 0.06, o.bottom, fixed - t), Vector3.new(o.b + 0.5, o.top - 0.06, fixed + t), props)
		Geo.box(parent, "DoorFrame", Vector3.new(o.a - 0.5, o.top - 0.06, fixed - t), Vector3.new(o.b + 0.5, o.top + 0.6, fixed + t), props)
	else
		Geo.box(parent, "DoorFrame", Vector3.new(fixed - t, o.bottom, o.a - 0.5), Vector3.new(fixed + t, o.top - 0.06, o.a + 0.06), props)
		Geo.box(parent, "DoorFrame", Vector3.new(fixed - t, o.bottom, o.b - 0.06), Vector3.new(fixed + t, o.top - 0.06, o.b + 0.5), props)
		Geo.box(parent, "DoorFrame", Vector3.new(fixed - t, o.top - 0.06, o.a - 0.5), Vector3.new(fixed + t, o.top + 0.6, o.b + 0.5), props)
	end
end

-- Porte du raccourci : battant fermé, barre anti-panique du côté qui l'ouvre (zone B)
local function oneWayDoor(parent: Instance, axis: string, fixed: number, along: number, y: number, openerSide: Vector3, floorIndex: number)
	local width, height = 4.8, B.DoorHeight - 0.1
	local alongV = if axis == "X" then Vector3.xAxis else Vector3.zAxis
	local center = if axis == "X" then Vector3.new(along, y + height / 2, fixed) else Vector3.new(fixed, y + height / 2, along)
	local cf = CFrame.lookAt(center, center + openerSide)
	local leaf = Geo.part(parent, "ShortcutDoor", Vector3.new(width, height, 0.35), cf, {
		Color = Color3.fromRGB(92, 62, 44),
		Material = Enum.Material.Wood,
	})
	leaf:AddTag("OneWayDoor")
	leaf:SetAttribute("OpenX", openerSide.X)
	leaf:SetAttribute("OpenZ", openerSide.Z)
	leaf:SetAttribute("Floor", floorIndex)
	local hinge = center - alongV * width / 2
	leaf:SetAttribute("HingeX", hinge.X)
	leaf:SetAttribute("HingeZ", hinge.Z)
	-- Barre anti-panique verte (bien visible à la lampe) côté ouverture
	Geo.part(leaf, "PanicBar", Vector3.new(width - 1, 0.25, 0.25), cf * CFrame.new(0, -0.6, -0.4), {
		Color = Color3.fromRGB(70, 200, 110),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	Geo.plate(leaf, "PushSign", (cf * CFrame.new(0, 1.2, -0.3)).Position, openerSide, Vector2.new(2.4, 0.6), "POUSSER", Color3.fromRGB(90, 255, 140), Color3.fromRGB(25, 30, 25))
	Geo.plate(leaf, "PrivateSign", (cf * CFrame.new(0, 1.2, 0.3)).Position, -openerSide, Vector2.new(2.6, 0.6), "SERVICE · PRIVÉ", Color3.fromRGB(220, 200, 170), Color3.fromRGB(35, 28, 24))
end

---------------------------------------------------------------------------
-- Repère d'étage : style des portes (encadrement, enseigne côté couloir)
---------------------------------------------------------------------------

local function landmarkStyle(center: string, theme): { trim: Color3, sign: string, signColor: Color3 }
	if center == "hall" then
		return { trim = BRASS, sign = "HALL · RÉCEPTION", signColor = Color3.fromRGB(255, 215, 140) }
	elseif center == "mezzanine" then
		return { trim = BRASS, sign = "MEZZANINE · VUE SUR LE HALL", signColor = Color3.fromRGB(200, 220, 255) }
	end
	local s = CenterRooms.style(center, theme)
	return { trim = s.trim, sign = s.sign, signColor = s.signColor }
end

---------------------------------------------------------------------------
-- Façade extérieure et doublage intérieur
---------------------------------------------------------------------------

local function buildShell(parent: Instance, i: number)
	local layout = HotelBuilder.getLayout()
	local y = layout.floorY(i)
	local isRoof = i == layout.floorCount
	local y0 = y - SLAB
	local y1 = if isRoof then y + B.RoofParapet else y + FH - SLAB
	local color = if i == 1 then FACADE_DARK else FACADE
	local props = { Color = color, Material = Enum.Material.Concrete }
	local x0, x1, z0, z1 = O.X, O.X + SX, O.Z, O.Z + SZ
	local sides = {
		{ side = "S", axis = "X", fixed = z0 - 0.5, from = x0 - 1, to = x1 + 1 },
		{ side = "N", axis = "X", fixed = z1 + 0.5, from = x0 - 1, to = x1 + 1 },
		{ side = "W", axis = "Z", fixed = x0 - 0.5, from = z0, to = z1 },
		{ side = "E", axis = "Z", fixed = x1 + 0.5, from = z0, to = z1 },
	}
	for _, s in sides do
		local openings = if isRoof then {} else facadeOpenings(s.side, i)
		Geo.wall(parent, s.axis, s.fixed, s.from, s.to, y0, y1, W_T, openings, props)
		for _, o in openings do
			local special = (o :: any).special
			local glassProps = {
				Color = GLASS,
				Material = Enum.Material.Glass,
				Transparency = if special then 0.45 else 0.55,
				Reflectance = 0.15,
			}
			local a = if s.axis == "X" then Vector3.new(o.a, o.bottom, s.fixed - 0.1) else Vector3.new(s.fixed - 0.1, o.bottom, o.a)
			local b = if s.axis == "X" then Vector3.new(o.b, o.top, s.fixed + 0.1) else Vector3.new(s.fixed + 0.1, o.top, o.b)
			if special ~= "balcony" then
				Geo.box(parent, if special == "entrance" then "EntranceGlass" else "Window", a, b, glassProps)
			end
			if not special then
				local sa = if s.axis == "X" then Vector3.new(o.a - 0.3, o.bottom - 0.3, s.fixed - 0.8) else Vector3.new(s.fixed - 0.8, o.bottom - 0.3, o.a - 0.3)
				local sb = if s.axis == "X" then Vector3.new(o.b + 0.3, o.bottom + 0.06, s.fixed + 0.8) else Vector3.new(s.fixed + 0.8, o.bottom + 0.06, o.b + 0.3)
				Geo.box(parent, "Sill", sa, sb, { Color = Color3.fromRGB(245, 240, 230), Material = Enum.Material.Concrete })
			end
		end
	end
	local cy = y1 + 0.06
	local band = { Color = Color3.fromRGB(245, 238, 225), Material = Enum.Material.Concrete }
	Geo.box(parent, "Cornice", Vector3.new(x0 - 1.8, cy - 0.7, z0 - 1.8), Vector3.new(x1 + 1.8, cy, z0 - 0.5), band)
	Geo.box(parent, "Cornice", Vector3.new(x0 - 1.8, cy - 0.7, z1 + 0.5), Vector3.new(x1 + 1.8, cy, z1 + 1.8), band)
	Geo.box(parent, "Cornice", Vector3.new(x0 - 1.8, cy - 0.7, z0 - 0.5), Vector3.new(x0 - 0.5, cy, z1 + 0.5), band)
	Geo.box(parent, "Cornice", Vector3.new(x1 + 0.5, cy - 0.7, z0 - 0.5), Vector3.new(x1 + 1.8, cy, z1 + 0.5), band)
end

local function buildFacadeLining(level: Instance, i: number, theme)
	local y = floorY(i)
	local top = y + FH - SLAB
	local upper = { Color = theme.wall }
	local lower = { Color = theme.wainscot, Material = Enum.Material.Wood }
	local x0, x1, z0, z1 = O.X, O.X + SX, O.Z, O.Z + SZ
	for _, s in {
		{ side = "S", axis = "X", fixed = z0 + 0.5, from = x0, to = x1 },
		{ side = "N", axis = "X", fixed = z1 - 0.5, from = x0, to = x1 },
		{ side = "W", axis = "Z", fixed = x0 + 0.5, from = z0 + 1, to = z1 - 1 },
		{ side = "E", axis = "Z", fixed = x1 - 0.5, from = z0 + 1, to = z1 - 1 },
	} do
		Geo.wall(level, s.axis, s.fixed, s.from, s.to, y, top, W_T, facadeOpenings(s.side, i), upper, lower, 3.2)
	end
end

---------------------------------------------------------------------------
-- Coupure de courant : une partie des luminaires reste alimentée
---------------------------------------------------------------------------

local POWERED_FIXTURES = { CeilingLight = true, LampShade = true, CenterLight = true, Sconce = true }

local function powerCut(level: Instance, theme, rng: Random)
	local ratio = theme.lightsOn or 0.35
	for _, d in level:GetDescendants() do
		if not d:IsA("PointLight") then
			continue
		end
		local fixture = d.Parent
		if not fixture or not fixture:IsA("BasePart") or not POWERED_FIXTURES[fixture.Name] then
			continue
		end
		if rng:NextNumber() > ratio then
			d:Destroy()
			fixture.Material = Enum.Material.SmoothPlastic
			fixture.Color = fixture.Color:Lerp(Color3.fromRGB(20, 20, 22), 0.75)
			fixture:RemoveTag("Flicker")
		else
			d.Brightness *= 1.3
			d.Shadows = rng:NextNumber() < 0.5
			if rng:NextNumber() < 0.45 then
				fixture:AddTag("Flicker")
			end
		end
	end
end

---------------------------------------------------------------------------
-- Toit
---------------------------------------------------------------------------

local function buildRoof(level: Instance, pf: FloorPlan.Floor, i: number)
	local y = floorY(i)
	local arrival = pf.modules[pf.arrival]
	local f = stairFrame(arrival)
	local uB0 = f.W - 0.6 - B.FlightWidth
	glassRail(level, f.toWorld(0, 0.05, y), f.toWorld(uB0, 0.45, y), B.RailHeight)
	glassRail(level, f.toWorld(0, f.D - 0.45, y), f.toWorld(f.W, f.D - 0.05, y), B.RailHeight)
	glassRail(level, f.toWorld(0.05, 0, y), f.toWorld(0.45, f.D, y), B.RailHeight)
	glassRail(level, f.toWorld(f.W - 0.45, 0.45, y), f.toWorld(f.W - 0.05, f.D, y), B.RailHeight)
	local lamp = Geo.part(level, "StairBeacon", Vector3.new(0.8, 0.8, 0.8), CFrame.new(f.toWorld(f.W - 0.25, 0.25, y + B.RailHeight + 0.4)), {
		Color = EXIT_GREEN,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	Geo.light(lamp, EXIT_GREEN, 1.5, 10)
	local hp = B.Helipad
	local pad = Geo.cylinder(level, "Helipad", Vector3.new(O.X + hp.x, y + 0.15, O.Z + hp.z), hp.radius, 0.3, {
		Color = Color3.fromRGB(55, 60, 66),
		CanCollide = false,
	})
	pad:AddTag("Helipad")
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Right
	light.Range = 40
	light.Angle = 70
	light.Brightness = 0
	light.Color = Color3.fromRGB(255, 240, 200)
	light.Parent = pad
	Geo.plate(level, "HelipadH", Vector3.new(O.X + hp.x, y + 0.32, O.Z + hp.z), Vector3.new(0, 1, 0), Vector2.new(8, 8), "H", Color3.fromRGB(255, 220, 90), Color3.fromRGB(55, 60, 66))
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		Geo.ball(level, "PadLight", Vector3.new(O.X + hp.x + math.cos(ang) * hp.radius, y + 0.4, O.Z + hp.z + math.sin(ang) * hp.radius), 0.6, {
			Color = Color3.fromRGB(255, 120, 60),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	local rd = B.Radio
	local radio = Geo.box(level, "Radio", Vector3.new(O.X + rd.x - 1.5, y, O.Z + rd.z - 1), Vector3.new(O.X + rd.x + 1.5, y + 3.5, O.Z + rd.z + 1), {
		Color = Color3.fromRGB(60, 70, 60),
		Material = Enum.Material.Metal,
	}) :: Part
	radio:AddTag("Radio")
	Geo.box(level, "RadioScreen", Vector3.new(O.X + rd.x - 1, y + 2, O.Z + rd.z - 1.05), Vector3.new(O.X + rd.x + 1, y + 3, O.Z + rd.z - 1), {
		Color = Color3.fromRGB(120, 255, 140),
		Material = Enum.Material.Neon,
	})
	Geo.box(level, "Antenna", Vector3.new(O.X + rd.x + 3, y, O.Z + rd.z + 2), Vector3.new(O.X + rd.x + 3.4, y + 16, O.Z + rd.z + 2.4), { Color = Color3.fromRGB(180, 180, 185), Material = Enum.Material.Metal })
	local beacon = Geo.ball(level, "Beacon", Vector3.new(O.X + rd.x + 3.2, y + 16.4, O.Z + rd.z + 2.2), 0.8, { Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon })
	Geo.light(beacon, Color3.fromRGB(255, 60, 60), 2, 16)
	beacon:AddTag("Flicker")
	-- Équipements de toit, sauf autour de la cage d'escalier
	local ar = w(modRect(arrival))
	for k, pos in { Vector3.new(16, 0, 14), Vector3.new(56, 0, 88), Vector3.new(84, 0, 10), Vector3.new(118, 0, 16), Vector3.new(100, 0, 60) } do
		local px, pz = O.X + pos.X, O.Z + pos.Z
		if px > ar[1] - 5 and px < ar[3] + 5 and pz > ar[2] - 5 and pz < ar[4] + 5 then
			continue
		end
		if k % 2 == 1 then
			Geo.cylinder(level, "WaterTank", Vector3.new(px, y + 3.5, pz), 3, 7, { Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.CorrodedMetal })
		else
			Geo.box(level, "ACUnit", Vector3.new(px - 3, y, pz - 2), Vector3.new(px + 3, y + 3.5, pz + 2), { Color = Color3.fromRGB(190, 190, 195), Material = Enum.Material.DiamondPlate })
		end
	end
	buildShell(level, i)
	local signPos = Vector3.new(O.X + SX / 2, y + B.RoofParapet + 4, O.Z - 0.2)
	Geo.box(level, "SignFrame", signPos - Vector3.new(22, 3.2, 0.6), signPos + Vector3.new(22, 3.2, 0.1), { Color = Color3.fromRGB(30, 25, 25), Material = Enum.Material.Metal })
	Geo.plate(level, "HotelSign", signPos - Vector3.new(0, 0, 0.75), Vector3.new(0, 0, -1), Vector2.new(42, 5), B.HotelName, Color3.fromRGB(255, 90, 80), Color3.fromRGB(30, 25, 25))
	local glow = Geo.box(level, "SignGlow", signPos - Vector3.new(1, 1, 3), signPos + Vector3.new(1, 1, -2), { Transparency = 1, CanCollide = false }) :: Part
	Geo.light(glow, Color3.fromRGB(255, 90, 80), 3, 30)
	glow:AddTag("Flicker")
end

---------------------------------------------------------------------------
-- Étage en modules
---------------------------------------------------------------------------

local function buildLevel(i: number, pf: FloorPlan.Floor, seed: number): Folder
	local def = Floors[i]
	local theme = def.theme or Floors[1].theme :: any
	local y = floorY(i)
	local top = y + FH - SLAB
	local level = Instance.new("Folder")
	level.Name = `Level{i}`
	level:SetAttribute("Floor", i)
	local rng = Random.new(seed * 31 + i)

	-- Dalle : trémie d'arrivée de l'escalier, mezzanine, trémie de l'étage
	local holes: { { number } } = {}
	if i > 1 then
		table.insert(holes, w(modRect(pf.modules[pf.arrival])))
	end
	if def.center == "mezzanine" then
		-- vide au-dessus du hall, sauf la passerelle (les allées entre les deux portes)
		local info = Landmarks.analyze(pf, i)
		if info then
			for _, r in Landmarks.mezzanineHoles(info) do
				table.insert(holes, r)
			end
		end
	end
	local hole = shaftHole(pf)
	if hole then
		table.insert(holes, hole)
	end
	Geo.fillRect({ O.X, O.Z, O.X + SX, O.Z + SZ }, holes, function(x0, z0, x1, z1)
		Geo.box(level, "Slab", Vector3.new(x0, y - SLAB, z0), Vector3.new(x1, y, z1), {
			Color = if pf.roof then Color3.fromRGB(110, 110, 115) else CEILING,
			Material = if pf.roof then Enum.Material.Asphalt else Enum.Material.SmoothPlastic,
		})
	end)

	if pf.roof then
		buildRoof(level, pf, i)
		return level
	end

	local cellLinks = linksByCell(pf)
	local openVerts, openCorners = openVertices(pf, cellLinks)

	-- Chemin principal : pour chaque case, le côté qui mène vers l'escalier (module suivant
	-- du chemin) et celui d'où l'on vient. Sert au balisage lumineux des couloirs.
	local guide: { [number]: { toward: string?, from: string? } } = {}
	do
		local DIRS = { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } }
		local mp = pf.mainPath or {}
		local function center(mm: any): (number, number)
			return mm.x0 + mm.w / 2, mm.z0 + mm.h / 2
		end
		for k, id in mp do
			local m = pf.modules[id]
			local nextM = if mp[k + 1] then pf.modules[mp[k + 1]] else nil
			local prevM = if mp[k - 1] then pf.modules[mp[k - 1]] else nil
			for cx = m.x0, m.x0 + m.w - 1 do
				for cz = m.z0, m.z0 + m.h - 1 do
					local g: { toward: string?, from: string? } = {}
					local links = cellLinks[key(cx, cz)] or {}
					for side, d in DIRS do
						local nid = pf.grid[key(cx + d[1], cz + d[2])]
						if nextM and nid == nextM.id and links[side] then
							g.toward = side
						elseif prevM and nid == prevM.id and links[side] then
							g.from = side
						end
					end
					-- case intérieure d'un grand palier : direction dominante vers le module suivant
					if not g.toward and nextM then
						local nx, nz = center(nextM)
						local dx, dz = nx - (cx + 0.5), nz - (cz + 0.5)
						g.toward = if math.abs(dx) > math.abs(dz) then (if dx > 0 then "E" else "W") else (if dz > 0 then "N" else "S")
					end
					guide[key(cx, cz)] = g
				end
			end
		end
	end

	-- Carte des zones pour l'éclairage client (une lettre par case, ligne après ligne) :
	-- M chemin principal, C autre couloir ou palier, R pièce, « . » hors plan.
	do
		local chars = table.create(FloorPlan.COLS * FloorPlan.ROWS, ".")
		for cz = 0, FloorPlan.ROWS - 1 do
			for cx = 0, FloorPlan.COLS - 1 do
				local id = pf.grid[key(cx, cz)]
				local m = id and pf.modules[id]
				if m then
					chars[cz * FloorPlan.COLS + cx + 1] = if m.main
						then "M"
						elseif m.kind == "Corridor" or m.kind == "Palier" or m.kind == "Foyer" then "C"
						else "R"
				end
			end
		end
		level:SetAttribute("ZoneMap", table.concat(chars))
		level:SetAttribute("ZoneOrigin", Vector3.new(O.X, y, O.Z))
		level:SetAttribute("ZoneCols", FloorPlan.COLS)
	end

	local spotCount = 0
	local function makeCtx(m: any, cx: number, cz: number): Modules.Ctx
		local facade = {}
		for _, s in FloorPlan.facadeSides(cx, cz) do
			facade[s] = true
		end
		local inner, near = {}, {}
		for side, d in { N = { 0, 1 }, S = { 0, -1 }, E = { 1, 0 }, W = { -1, 0 } } do
			local nid = pf.grid[key(cx + d[1], cz + d[2])]
			if nid and nid == m.id then
				inner[side] = true
			elseif nid and (cellLinks[key(cx, cz)] or {})[side] then
				near[side] = pf.modules[nid].kind
			end
		end
		return {
			level = level,
			floor = i,
			y = y,
			top = top,
			theme = theme,
			rng = rng,
			x0 = O.X + cx * CELL,
			z0 = O.Z + cz * CELL,
			links = cellLinks[key(cx, cz)] or {},
			corners = openCorners[key(cx, cz)] or {},
			inner = inner,
			near = near,
			guide = if m.main then guide[key(cx, cz)] else nil,
			facade = facade,
			module = m,
			spot = function(pos: Vector3, roomKind: string?)
				spotCount += 1
				Geo.marker(level, `LootSpawn_{m.id}_{spotCount}`, "LootSpawn", pos, {
					Floor = i,
					Room = `F{i}M{m.id}`,
					RoomKind = roomKind or "Standard",
					Depth = m.depth or 0,
					DeadEnd = m.deadEnd == true,
				})
			end,
		}
	end

	-- Intérieur des modules
	for _, m in pf.modules do
		if m.kind == "Corridor" then
			local roll = rng:NextNumber()
			Corridor.build(makeCtx(m, m.x0, m.z0), { variant = if roll < 0.14 then "collapsed" elseif roll < 0.28 then "flooded" else "normal" })
		elseif m.kind == "Palier" or m.kind == "Foyer" then
			for cx = m.x0, m.x0 + m.w - 1 do
				for cz = m.z0, m.z0 + m.h - 1 do
					Corridor.build(makeCtx(m, cx, cz), { open = true })
				end
			end
			if m.kind == "Foyer" then
				local c = makeCtx(m, m.x0, m.z0)
				c.spot(Vector3.new(O.X + (m.x0 + m.w / 2) * CELL + 3, y + 0.9, O.Z + (m.z0 + m.h / 2) * CELL - 3), "Corridor")
			end
		elseif m.kind == "Shaft" then
			Modules.shaft(makeCtx(m, m.x0, m.z0))
		elseif m.kind == "Barricaded" then
			RoomBarricaded.build(makeCtx(m, m.x0, m.z0))
		elseif m.kind == "Room" then
			Modules.placeholderRoom(makeCtx(m, m.x0, m.z0))
		elseif m.kind == "Terrace" then
			Modules.terraceRoom(makeCtx(m, m.x0, m.z0))
		elseif m.kind == "Stair" then
			buildStairs(level, m, i, theme)
		elseif m.kind == "Arrival" then
			buildArrival(level, m, i)
		elseif m.kind == "Landmark" then
			Landmarks.build(level, pf, i, def.center or "hall", theme, rng, y, FH - SLAB, function(side: string)
				return facadeOpenings(side, i)
			end)
		end
	end
	local lmStyle = landmarkStyle(def.center or "hall", theme)

	-- Murs entre cellules : une ligne de grille à la fois, en tronçons continus
	local upper = { Color = theme.wall }
	local lower = { Color = theme.wainscot, Material = Enum.Material.Wood }
	local linkAt: { [string]: any } = {}
	for idx, l in pf.links do
		if l.ca and l.cb then
			local a, b = key(l.ca[1], l.ca[2]), key(l.cb[1], l.cb[2])
			linkAt[`{math.min(a, b)}:{math.max(a, b)}`] = { link = l, index = idx }
		end
	end
	local function edgeInfo(ka: number, kb: number): (string, any)
		local ma, mb = pf.grid[ka], pf.grid[kb]
		if ma == mb then
			return "none", nil
		end
		local e = linkAt[`{math.min(ka, kb)}:{math.max(ka, kb)}`]
		if e and e.link.kind == "wide" then
			return "wide", e
		end
		return "wall", e
	end
	local function lintel(axis: string, fixed: number, a: number, b: number)
		if axis == "X" then
			Geo.box(level, "Lintel", Vector3.new(a, y + LINTEL, fixed - W_T / 2), Vector3.new(b, top, fixed + W_T / 2), upper)
		else
			Geo.box(level, "Lintel", Vector3.new(fixed - W_T / 2, y + LINTEL, a), Vector3.new(fixed + W_T / 2, top, b), upper)
		end
	end
	local function processLine(axis: string, fixed: number, count: number, cellsOf: (number) -> (number, number), vertexAt: (number) -> number)
		local runStart: number? = nil
		local openings: { any } = {}
		local slots: { any } = {}
		local function flush(runEnd: number)
			if runStart then
				-- passages ouverts contigus (carrefour ouvert) : une seule ouverture, bornée au tronçon
				table.sort(openings, function(p, q)
					return p.a < q.a
				end)
				local merged: { any } = {}
				for _, o in openings do
					o.a = math.max(o.a, (runStart :: number) - 0.5)
					o.b = math.min(o.b, runEnd + 0.5)
					local last = merged[#merged]
					if last and last.wide and o.wide and o.a <= last.b + 0.01 then
						last.b = math.max(last.b, o.b)
					else
						table.insert(merged, o)
					end
				end
				openings = merged
				Geo.wall(level, axis, fixed, (runStart :: number) - 0.5, runEnd + 0.5, y, top, W_T, openings, upper, lower, 3.2)
				for _, o in openings do
					if o.landmark then
						-- encadrement métallique qui dépasse du doublage des deux côtés
						doorTrim(level, axis, fixed, o, lmStyle.trim, 0.95)
					elseif o.door then
						doorTrim(level, axis, fixed, o, theme.wainscot)
					end
				end
			end
			runStart = nil
			openings = {}
		end
		local base = if axis == "Z" then O.Z else O.X
		for k = 0, count - 1 do
			local ka, kb = cellsOf(k)
			local kind, e = edgeInfo(ka, kb)
			local a = base + k * CELL
			if kind == "wall" then
				if not runStart then
					runStart = a
				end
				if e then
					local l = e.link
					local c = a + CELL / 2
					if l.kind == "landmark" then
						local hw = (l.door and l.door.width or 7) / 2
						table.insert(openings, { a = c - hw, b = c + hw, bottom = y, top = y + B.DoorHeight + 1, landmark = true })
						-- enseigne au-dessus de la porte, côté couloir (foyer)
						local inC = if l.a == pf.landmark then l.ca else l.cb
						local outC = if l.a == pf.landmark then l.cb else l.ca
						local out = Vector3.new(outC[1] - inC[1], 0, outC[2] - inC[2])
						local pos = if axis == "X" then Vector3.new(c, y + B.DoorHeight + 2.6, fixed) else Vector3.new(fixed, y + B.DoorHeight + 2.6, c)
						Geo.plate(level, "CenterSign", pos + out * 1.05, out, Vector2.new(8, 1.4), lmStyle.sign, lmStyle.signColor)
					elseif l.kind == "open" then
						local o = { a = c - 4, b = c + 4, bottom = y, top = top, wide = true }
						local v0, v1 = openVerts[vertexAt(k)], openVerts[vertexAt(k + 1)]
						if v0 then
							o.a = a - 0.6
						end
						if v1 then
							o.b = a + CELL + 0.6
						end
						table.insert(openings, o)
						-- au bord d'un carrefour ouvert, on contournerait la barricade : pas condamnable
						table.insert(slots, { c = c, width = 8, link = l, index = e.index, nearOpen = v0 or v1 })
					elseif l.kind == "door" or l.kind == "shortcut" then
						table.insert(openings, { a = c - 2.5, b = c + 2.5, bottom = y, top = y + B.DoorHeight, door = true })
						if l.kind == "door" then
							table.insert(slots, { c = c, width = 5, link = l, index = e.index })
						else
							-- Le raccourci s'ouvre depuis la cellule de la zone B
							local fromCell = if l.oneWay == l.a then l.ca else l.cb
							local toCell = if l.oneWay == l.a then l.cb else l.ca
							local opener = Vector3.new(fromCell[1] - toCell[1], 0, fromCell[2] - toCell[2])
							oneWayDoor(level, axis, fixed, c, y, opener, i)
						end
					end
				end
			else
				flush(a)
				if kind == "wide" then
					lintel(axis, fixed, a - 0.5, a + CELL + 0.5)
				end
			end
		end
		flush(base + count * CELL)
		-- Emplacements de portes condamnables (Doors choisit lesquelles à chaque partie)
		for _, s in slots do
			local l = s.link
			local ma, mb = pf.modules[l.a], pf.modules[l.b]
			local special = ma.kind == "Terrace" or mb.kind == "Terrace" or ma.kind == "Barricaded" or mb.kind == "Barricaded"
			local slotH = if s.width > 5 then FH - SLAB else B.DoorHeight
			local pos = if axis == "X" then Vector3.new(s.c, y + slotH / 2, fixed) else Vector3.new(fixed, y + slotH / 2, s.c)
			Geo.marker(level, "DoorSlot", "DoorSlot", pos, {
				Floor = i,
				Lockable = not special and not s.nearOpen,
				Axis = axis,
				Width = s.width,
				Height = slotH, -- un passage ouvert monte jusqu'au plafond
				Link = s.index,
			})
		end
	end
	for gx = 1, FloorPlan.COLS - 1 do
		processLine("Z", O.X + gx * CELL, FloorPlan.ROWS, function(k)
			return key(gx - 1, k), key(gx, k)
		end, function(k)
			return key(gx, k)
		end)
	end
	for gz = 1, FloorPlan.ROWS - 1 do
		processLine("X", O.Z + gz * CELL, FloorPlan.COLS, function(k)
			return key(k, gz - 1), key(k, gz)
		end, function(k)
			return key(k, gz)
		end)
	end
	buildFacadeLining(level, i, theme)

	-- Balcon de secours (sortie intermédiaire)
	if def.exit == "mid" then
		local bal = w(BALCONY_RECT)
		Geo.box(level, "Balcony", Vector3.new(bal[1], y - SLAB, bal[2]), Vector3.new(bal[3], y, bal[4]), { Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
		glassRail(level, Vector3.new(bal[1], y, bal[2]), Vector3.new(bal[3], y, bal[2] + 0.4), B.RailHeight)
		glassRail(level, Vector3.new(bal[1], y, bal[2]), Vector3.new(bal[1] + 0.4, y, bal[4] - 1.5), B.RailHeight)
		glassRail(level, Vector3.new(bal[3] - 0.4, y, bal[2]), Vector3.new(bal[3], y, bal[4] - 1.5), B.RailHeight)
		local pad = Geo.box(level, "MidExit", Vector3.new(bal[1] + 2, y, bal[2] + 1.5), Vector3.new(bal[3] - 2, y + 0.15, bal[4] - 2.5), {
			Color = Color3.fromRGB(60, 220, 120),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}) :: Part
		pad:AddTag("MidExit")
		pad:SetAttribute("Floor", i)
		Geo.plate(level, "ExitSign", Vector3.new((bal[1] + bal[3]) / 2, y + 10.4, O.Z + 1.2), Vector3.new(0, 0, 1), Vector2.new(9, 1.4), "SORTIE DE SECOURS →", EXIT_GREEN)
	end

	-- Entrée : marquise extérieure
	if i == 1 then
		local cx = O.X + SX / 2
		Geo.box(level, "Canopy", Vector3.new(cx - 9, y + 11, O.Z - 9), Vector3.new(cx + 9, y + 11.6, O.Z - 1), { Color = Color3.fromRGB(120, 20, 30), Material = Enum.Material.Fabric })
		for _, dx in { -8.5, 8 } do
			Geo.box(level, "CanopyPost", Vector3.new(cx + dx, y, O.Z - 8.5), Vector3.new(cx + dx + 0.5, y + 11, O.Z - 8), { Color = BRASS, Material = Enum.Material.Metal })
		end
		Geo.box(level, "OutsideCarpet", Vector3.new(cx - 3, y, O.Z - 9), Vector3.new(cx + 3, y + 0.1, O.Z - 1), { Color = Color3.fromRGB(150, 20, 30), Material = Enum.Material.Fabric })
	end

	buildShell(level, i)
	powerCut(level, theme, rng)
	return level
end

---------------------------------------------------------------------------
-- Points d'entrée
---------------------------------------------------------------------------

-- (Re)construit tout l'hôtel à partir d'un nouveau plan : une graine par partie.
function HotelBuilder.build(seed: number?): Model
	local s = seed or Random.new():NextInteger(1, 999999)
	local plan = FloorPlan.generate(s, Floors)
	currentPlan = plan
	local existing = workspace:FindFirstChild("Hotel")
	if existing then
		existing:Destroy()
	end
	local hotel = Instance.new("Model")
	hotel.Name = "Hotel"
	hotel:SetAttribute("Seed", s)
	local layout = HotelBuilder.getLayout()

	-- Fondation (percée sous la trémie du rez-de-chaussée), piliers et lustre du hall
	local structure = Instance.new("Folder")
	structure.Name = "Structure"
	local pitHoles = {}
	local f1 = plan.floors[1]
	local pit: { number }? = nil
	pit = shaftHole(f1)
	if pit then
		table.insert(pitHoles, pit :: { number })
	end
	Geo.fillRect({ O.X - 2, O.Z - 2, O.X + SX + 2, O.Z + SZ + 2 }, pitHoles, function(x0, z0, x1, z1)
		Geo.box(structure, "Foundation", Vector3.new(x0, 0, z0), Vector3.new(x1, O.Y - SLAB, z1), {
			Color = Color3.fromRGB(110, 100, 90),
			Material = Enum.Material.Slate,
		})
	end)
	if pit then
		-- Puits inondé sous la trémie : l'eau y est visible dès le début
		local p = pit :: { number }
		local wall = { Color = Color3.fromRGB(70, 74, 70), Material = Enum.Material.Concrete }
		Geo.box(structure, "PitWall", Vector3.new(p[1] - 0.6, -8, p[2] - 0.6), Vector3.new(p[3] + 0.6, 0, p[2]), wall)
		Geo.box(structure, "PitWall", Vector3.new(p[1] - 0.6, -8, p[4]), Vector3.new(p[3] + 0.6, 0, p[4] + 0.6), wall)
		Geo.box(structure, "PitWall", Vector3.new(p[1] - 0.6, -8, p[2]), Vector3.new(p[1], 0, p[4]), wall)
		Geo.box(structure, "PitWall", Vector3.new(p[3], -8, p[2]), Vector3.new(p[3] + 0.6, 0, p[4]), wall)
		Geo.box(structure, "PitFloor", Vector3.new(p[1], -8.6, p[2]), Vector3.new(p[3], -8, p[4]), wall)
	end
	for k = 1, 3 do
		Geo.box(structure, "EntranceStep", Vector3.new(O.X + SX / 2 - 7, 0, O.Z - 2 - k * 2), Vector3.new(O.X + SX / 2 + 7, O.Y - SLAB * k, O.Z - 2), {
			Color = MARBLE,
			Material = Enum.Material.Marble,
		})
	end
	-- Hall double hauteur (rez-de-chaussée + mezzanine) : piliers aux angles intérieurs
	-- du pourtour, lustre suspendu au-dessus du plus grand vide (pas sur la passerelle)
	local atriumTop = layout.floorY(3) - SLAB
	local hall = plan.floors[1]
	if hall.landmark then
		local set: { [number]: boolean } = {}
		for _, c in hall.modules[hall.landmark].cells or {} do
			set[key(c[1], c[2])] = true
		end
		local done: { [number]: boolean } = {}
		for _, c in hall.modules[hall.landmark].cells or {} do
			for _, v in { { c[1], c[2] }, { c[1] + 1, c[2] }, { c[1], c[2] + 1 }, { c[1] + 1, c[2] + 1 } } do
				local vx, vz = v[1], v[2]
				local around = 0
				for _, d in { { 0, 0 }, { -1, 0 }, { 0, -1 }, { -1, -1 } } do
					if set[key(vx + d[1], vz + d[2])] then
						around += 1
					end
				end
				local outer = vx == 0 or vz == 0 or vx == FloorPlan.COLS or vz == FloorPlan.ROWS
				if around < 4 and not outer and not done[key(vx, vz)] then
					done[key(vx, vz)] = true
					local x, z = O.X + vx * CELL, O.Z + vz * CELL
					Geo.box(structure, "Pillar", Vector3.new(x - 0.9, O.Y, z - 0.9), Vector3.new(x + 0.9, atriumTop, z + 0.9), {
						Color = MARBLE,
						Material = Enum.Material.Marble,
					})
				end
			end
		end
		local mezz = plan.floors[2] and Landmarks.analyze(plan.floors[2], 2)
		local hang = mezz and Landmarks.voidCenter(mezz)
		if hang then
			Decor.chandelier(structure, Vector3.new(hang.X, atriumTop - 5.5, hang.Z))
		end
	end
	structure.Parent = hotel

	local planText = Instance.new("StringValue")
	planText.Name = "PlanText"
	planText.Value = FloorPlan.toText(plan, Floors)
	planText.Parent = hotel

	for i = 1, layout.floorCount do
		local level = buildLevel(i, plan.floors[i], s)
		Geo.cleanZFighting(level)
		level.Parent = hotel
		task.wait()
	end
	hotel.Parent = workspace
	return hotel
end

-- Le hub (camp de Récup & Fils) est construit par le module Hub.
function HotelBuilder.buildLobby(): Model
	return require(script.Parent:WaitForChild("Hub")).build()
end

return HotelBuilder
