--!strict
-- Génère le « Grand Hôtel Marée » et le camp de secours (lobby) à partir de
-- Config.Building (plan) et Config.Floors (escaliers, thèmes, variantes).
-- Les systèmes de jeu ne dépendent que des tags posés ici :
--   HotelStart, LootSpawn (attr Floor, Room, RoomKind), FirstItem, MidExit (attr Floor),
--   Radio, Helipad, LobbySpawn, LobbyStart, DoorSlot (attr Floor, Lockable, Axis, Width, Height).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Decor = require(script.Parent:WaitForChild("Decor"))
local CenterRooms = require(script.Parent:WaitForChild("CenterRooms"))

local HotelBuilder = {}

local O = B.Origin
local FH = B.FloorHeight
local SLAB = B.SlabThickness
local W_T = B.WallThickness
local SX, SZ = B.Size.X, B.Size.Z

local FACADE = Color3.fromRGB(226, 212, 186)
local FACADE_DARK = Color3.fromRGB(120, 92, 70)
local CEILING = Color3.fromRGB(196, 188, 176)
local MARBLE = Color3.fromRGB(230, 226, 216)
local BRASS = Color3.fromRGB(160, 122, 58)
local GLASS = Color3.fromRGB(130, 170, 190)
local EXIT_GREEN = Color3.fromRGB(90, 255, 140)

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

local function w(rect: { number }): { number }
	return { rect[1] + O.X, rect[2] + O.Z, rect[3] + O.X, rect[4] + O.Z }
end

local function roomById(id: string)
	for _, r in B.Rooms do
		if r.id == id then
			return r
		end
	end
	return nil
end

local function toSet(list: { string }?): { [string]: boolean }
	local s = {}
	for _, v in list or {} do
		s[v] = true
	end
	return s
end

-- Une pièce a-t-elle un voisin (autre pièce) qui partage ce côté ?
local function hasNeighbor(room, side: string): boolean
	local r = room.rect
	for _, other in B.Rooms do
		if other ~= room then
			local o = other.rect
			if side == "N" and math.abs(o[2] - r[4]) < 0.01 and o[1] < r[3] and o[3] > r[1] then
				return true
			elseif side == "E" and math.abs(o[1] - r[3]) < 0.01 and o[2] < r[4] and o[4] > r[2] then
				return true
			end
		end
	end
	return false
end

local function doorsOnRoom(room): number
	local r = room.rect
	local n = 0
	for _, d in B.Doors do
		local onX = d.axis == "X" and (math.abs(d.z - r[2]) < 0.01 or math.abs(d.z - r[4]) < 0.01) and d.x > r[1] and d.x < r[3]
		local onZ = d.axis == "Z" and (math.abs(d.x - r[1]) < 0.01 or math.abs(d.x - r[3]) < 0.01) and d.z > r[2] and d.z < r[4]
		if onX or onZ then
			n += 1
		end
	end
	return n
end

local function roomOfMainDoor(d): any
	for _, room in B.Rooms do
		local r = room.rect
		if d.axis == "X" and d.x > r[1] and d.x < r[3] and (math.abs(d.z - r[2]) < 0.01 or math.abs(d.z - r[4]) < 0.01) then
			return room
		elseif d.axis == "Z" and d.z > r[2] and d.z < r[4] and (math.abs(d.x - r[1]) < 0.01 or math.abs(d.x - r[3]) < 0.01) then
			return room
		end
	end
	return nil
end

-- Fenêtres d'une ligne de façade pour un étage (coordonnées le long de la ligne).
local function facadeOpenings(side: string, from: number, to: number, y: number, floorIndex: number): { Geo.Opening }
	local def = Floors[floorIndex]
	local list = {}
	local entrance = roomById(B.EntranceCore)
	local balcony = B.Balcony
	-- Ouvertures spéciales
	if floorIndex == 1 and entrance and side == "S" then
		local cx = (entrance.rect[1] + entrance.rect[3]) / 2 + O.X
		if cx > from and cx < to then
			table.insert(list, { a = cx - 5, b = cx + 5, bottom = y, top = y + 10, special = "entrance" })
		end
	end
	if def.exit == "mid" and side == "S" then
		local cx = (balcony.rect[1] + balcony.rect[3]) / 2 + O.X
		if cx > from and cx < to then
			table.insert(list, { a = cx - 3, b = cx + 3, bottom = y, top = y + B.DoorHeight, special = "balcony" })
		end
	end
	local n = math.floor((to - from) / 9)
	if n >= 1 then
		local step = (to - from) / n
		for k = 0, n - 1 do
			local c = from + step * (k + 0.5)
			local blocked = false
			for _, o in list do
				if c + 2.5 > o.a - 1 and c - 2.5 < o.b + 1 then
					blocked = true
				end
			end
			if not blocked then
				table.insert(list, { a = c - 2, b = c + 2, bottom = y + 3.5, top = y + 10.5 })
			end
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
	Geo.box(parent, "RailTop", a + Vector3.new(0, height - 0.3, 0) - Vector3.new(0.1, 0, 0.1) * 0, b + Vector3.new(0, height, 0), {
		Color = BRASS,
		Material = Enum.Material.Metal,
	})
end

local function coreFrame(core)
	return Geo.frame(core.rect, B.CoreEntry[core.id], O)
end

local function buildStairs(parent: Instance, core, i: number, theme)
	local f = coreFrame(core)
	local y = HotelBuilder.getLayout().floorY(i)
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
	-- Mur central et fermeture sous la volée retour
	Geo.lbox(parent, f, "StairWall", uA1, 0, y, uB0, back - landing, yHigh - SLAB, { Color = theme.wall })
	Geo.lbox(parent, f, "StairWall", uB0, 0, y, uB1, 0.4, yHigh - SLAB - 0.6, { Color = theme.wainscot, Material = Enum.Material.Wood })
	-- Signalétique au-dessus de l'entrée, côté couloir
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
	Geo.plate(parent, "StairsSign", f.toWorld((uA0 + uA1) / 2, -0.7, y + 10.2), out, Vector2.new(8, 1.4), text, color)
	-- Emplacement de la grille de sécurité (Objectives décide à chaque partie si elle est fermée)
	local gateH = FH - SLAB
	Geo.marker(parent, "StairGate", "StairGate", f.toWorld(f.W / 2, -0.4, y + gateH / 2), {
		Floor = i,
		Core = core.id,
		Axis = if math.abs(f.dirIn.X) > 0.5 then "Z" else "X",
		Width = f.W,
		Height = gateH,
		OutX = out.X,
		OutZ = out.Z,
	})
end

local function buildArrival(parent: Instance, core, i: number)
	local f = coreFrame(core)
	local y = HotelBuilder.getLayout().floorY(i)
	local fw = B.FlightWidth
	local uB0 = f.W - 0.6 - fw
	-- Garde-corps le long de l'entrée, sauf au débouché de la volée retour
	glassRail(parent, f.toWorld(0.5, 0.05, y), f.toWorld(uB0, 0.45, y), B.RailHeight)
	local def = Floors[i]
	Geo.plate(parent, "FloorSign", f.toWorld(f.W / 2, -0.7, y + 10.2), f.dirIn, Vector2.new(9, 1.5), `ÉTAGE {i} · {string.upper(def.name)}`, Color3.fromRGB(255, 230, 170))
end

---------------------------------------------------------------------------
-- Murs, portes
---------------------------------------------------------------------------

local function doorOpenings(axis: string, fixed: number, from: number, to: number, y: number): { Geo.Opening }
	local list = {}
	for _, d in B.Doors do
		if d.axis == axis then
			local dFixed = if axis == "X" then d.z + O.Z else d.x + O.X
			local along = if axis == "X" then d.x + O.X else d.z + O.Z
			local width = d.width or B.DoorWidth
			if math.abs(dFixed - fixed) < 0.01 and along > from and along < to then
				table.insert(list, { a = along - width / 2, b = along + width / 2, bottom = y, top = y + B.DoorHeight, door = d })
			end
		end
	end
	return list
end

local function doorTrim(parent: Instance, axis: string, fixed: number, o, color: Color3)
	local t = W_T / 2 + 0.25
	local props = { Color = color, Material = Enum.Material.Wood }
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

local function buildRoomWalls(parent: Instance, room, i: number, theme, skipSide: string?)
	local r = w(room.rect)
	local y = HotelBuilder.getLayout().floorY(i)
	local top = y + FH - SLAB
	local sides = { "W", "S" }
	if not hasNeighbor(room, "N") then
		table.insert(sides, "N")
	end
	if not hasNeighbor(room, "E") then
		table.insert(sides, "E")
	end
	local upper = { Color = theme.wall }
	local lower = { Color = theme.wainscot, Material = Enum.Material.Wood }
	for _, side in sides do
		if side == skipSide then
			continue
		end
		local axis = if side == "N" or side == "S" then "X" else "Z"
		local fixed = if side == "S" then r[2] elseif side == "N" then r[4] elseif side == "W" then r[1] else r[3]
		local from = if axis == "X" then r[1] else r[2]
		local to = if axis == "X" then r[3] else r[4]
		local openings = doorOpenings(axis, fixed, from, to, y)
		local onFacade = (side == "S" and math.abs(fixed - O.Z) < 0.01)
			or (side == "N" and math.abs(fixed - (O.Z + SZ)) < 0.01)
			or (side == "W" and math.abs(fixed - O.X) < 0.01)
			or (side == "E" and math.abs(fixed - (O.X + SX)) < 0.01)
		local wallFixed = fixed
		if onFacade then
			for _, o in facadeOpenings(side, from, to, y, i) do
				table.insert(openings, o)
			end
			local inward = if side == "S" or side == "W" then 0.5 else -0.5
			wallFixed = fixed + inward
		end
		Geo.wall(parent, axis, wallFixed, from, to, y, top, W_T, openings, upper, lower, 3.2)
		for _, o in openings do
			if (o :: any).door then
				doorTrim(parent, axis, wallFixed, o, theme.wainscot)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Façade extérieure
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
		local openings = {}
		if not isRoof then
			-- Mêmes fenêtres que les murs intérieurs, pièce par pièce.
			for _, room in B.Rooms do
				local r = w(room.rect)
				local on = (s.side == "S" and math.abs(r[2] - z0) < 0.01)
					or (s.side == "N" and math.abs(r[4] - z1) < 0.01)
					or (s.side == "W" and math.abs(r[1] - x0) < 0.01)
					or (s.side == "E" and math.abs(r[3] - x1) < 0.01)
				if on then
					local from = if s.axis == "X" then r[1] else r[2]
					local to = if s.axis == "X" then r[3] else r[4]
					for _, o in facadeOpenings(s.side, from, to, y, i) do
						table.insert(openings, o)
					end
				end
			end
		end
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
			-- Appui de fenêtre
			if not special then
				local sa = if s.axis == "X" then Vector3.new(o.a - 0.3, o.bottom - 0.3, s.fixed - 0.8) else Vector3.new(s.fixed - 0.8, o.bottom - 0.3, o.a - 0.3)
				local sb = if s.axis == "X" then Vector3.new(o.b + 0.3, o.bottom + 0.06, s.fixed + 0.8) else Vector3.new(s.fixed + 0.8, o.bottom + 0.06, o.b + 0.3)
				Geo.box(parent, "Sill", sa, sb, { Color = Color3.fromRGB(245, 240, 230), Material = Enum.Material.Concrete })
			end
		end
	end
	-- Corniche en haut de chaque niveau
	local cy = y1 + 0.06
	local band = { Color = Color3.fromRGB(245, 238, 225), Material = Enum.Material.Concrete }
	Geo.box(parent, "Cornice", Vector3.new(x0 - 1.8, cy - 0.7, z0 - 1.8), Vector3.new(x1 + 1.8, cy, z0 - 0.5), band)
	Geo.box(parent, "Cornice", Vector3.new(x0 - 1.8, cy - 0.7, z1 + 0.5), Vector3.new(x1 + 1.8, cy, z1 + 1.8), band)
	Geo.box(parent, "Cornice", Vector3.new(x0 - 1.8, cy - 0.7, z0 - 0.5), Vector3.new(x0 - 0.5, cy, z1 + 0.5), band)
	Geo.box(parent, "Cornice", Vector3.new(x1 + 0.5, cy - 0.7, z0 - 0.5), Vector3.new(x1 + 1.8, cy, z1 + 0.5), band)
end

---------------------------------------------------------------------------
-- Niveaux
---------------------------------------------------------------------------

local function corridorLights(parent: Instance, y: number, theme, rng: Random, dim: boolean, floorIndex: number)
	local c = w(B.Corridor)
	local inset = 4
	local x0, z0, x1, z1 = c[1] + inset, c[2] + inset, c[3] - inset, c[4] - inset
	local points = {}
	local step = 16
	for x = x0, x1, step do
		table.insert(points, Vector3.new(x, 0, z0))
		table.insert(points, Vector3.new(x, 0, z1))
	end
	for z = z0 + step, z1 - step / 2, step do
		table.insert(points, Vector3.new(x0, 0, z))
		table.insert(points, Vector3.new(x1, 0, z))
	end
	for _, p in points do
		local fixture = Geo.cylinder(parent, "CeilingLight", Vector3.new(p.X, y + FH - SLAB - 0.15, p.Z), 1, 0.3, {
			Color = theme.light,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		-- Tag par étage : le verrou « coupure de courant » éteint ces lumières.
		fixture:AddTag("FloorLight")
		fixture:SetAttribute("Floor", floorIndex)
		local dead = dim and rng:NextNumber() < 0.3
		if dead then
			fixture.Material = Enum.Material.SmoothPlastic
			fixture.Color = Color3.fromRGB(80, 80, 80)
		else
			Geo.light(fixture, theme.light, theme.lightBrightness, 20)
			if rng:NextNumber() < (if dim then 0.4 else 0.12) then
				fixture:AddTag("Flicker")
			end
		end
	end
end

local function atriumRails(parent: Instance, y: number, bridge: boolean)
	local a = w(B.Atrium)
	local br = w(B.Bridge)
	local h = B.RailHeight
	local t = 0.4
	for _, zLine in { a[2], a[4] } do
		local zz0 = if zLine == a[2] then zLine - t else zLine
		if bridge then
			glassRail(parent, Vector3.new(a[1], y, zz0), Vector3.new(br[1], y, zz0 + t), h)
			glassRail(parent, Vector3.new(br[3], y, zz0), Vector3.new(a[3], y, zz0 + t), h)
		else
			glassRail(parent, Vector3.new(a[1], y, zz0), Vector3.new(a[3], y, zz0 + t), h)
		end
	end
	glassRail(parent, Vector3.new(a[1] - t, y, a[2]), Vector3.new(a[1], y, a[4]), h)
	glassRail(parent, Vector3.new(a[3], y, a[2]), Vector3.new(a[3] + t, y, a[4]), h)
	if bridge then
		glassRail(parent, Vector3.new(br[1], y, br[2]), Vector3.new(br[1] + t, y, br[4]), h)
		glassRail(parent, Vector3.new(br[3] - t, y, br[2]), Vector3.new(br[3], y, br[4]), h)
	end
end

-- Pièce centrale (étages fermés) : murs percés de quatre portes + décor du thème.
local function buildCenterRoom(level: Instance, i: number, center: string, theme, rng: Random)
	local y = HotelBuilder.getLayout().floorY(i)
	local top = y + FH - SLAB
	local a = w(B.Atrium)
	local lines = {
		{ axis = "X", fixed = a[2], from = a[1], to = a[3] },
		{ axis = "X", fixed = a[4], from = a[1], to = a[3] },
		{ axis = "Z", fixed = a[1], from = a[2], to = a[4] },
		{ axis = "Z", fixed = a[3], from = a[2], to = a[4] },
	}
	local style = CenterRooms.style(center, theme)
	for _, l in lines do
		local openings = {}
		for _, d in B.CenterDoors do
			local dFixed = if l.axis == "X" then d.z + O.Z else d.x + O.X
			local along = if l.axis == "X" then d.x + O.X else d.z + O.Z
			if d.axis == l.axis and math.abs(dFixed - l.fixed) < 0.01 then
				local width = d.width or B.DoorWidth
				table.insert(openings, { a = along - width / 2, b = along + width / 2, bottom = y, top = y + B.DoorHeight + 1, door = d })
			end
		end
		Geo.wall(level, l.axis, l.fixed, l.from - 0.5, l.to + 0.5, y, top, W_T, openings, style.upper, style.lower, 3.2)
		for _, o in openings do
			doorTrim(level, l.axis, l.fixed, o, style.trim)
		end
	end
	local spots = CenterRooms.build(center, level, a, y, FH - SLAB, theme, rng)
	for k, pos in spots do
		Geo.marker(level, `LootSpawn_Center_{k}`, "LootSpawn", pos, { Floor = i, Room = `F{i}Center{math.ceil(k / 3)}`, RoomKind = "Center" })
	end
	-- Enseigne du cœur d'étage, au-dessus de chaque porte, côté couloir
	for _, d in B.CenterDoors do
		local pos = Vector3.new(O.X + d.x, y + B.DoorHeight + 2.4, O.Z + d.z)
		local c = Vector3.new(O.X + (B.Atrium[1] + B.Atrium[3]) / 2, pos.Y, O.Z + (B.Atrium[2] + B.Atrium[4]) / 2)
		local out = (pos - c) * Vector3.new(1, 0, 1)
		out = if math.abs(out.X) > math.abs(out.Z) then Vector3.new(math.sign(out.X), 0, 0) else Vector3.new(0, 0, math.sign(out.Z))
		Geo.plate(level, "CenterSign", pos + out * 0.7, out, Vector2.new(8, 1.4), style.sign, style.signColor)
	end
end

-- Coupure de courant : sur chaque étage, seule une partie des luminaires reste alimentée
-- (theme.lightsOn). Les survivants sont plus contrastés, souvent instables, et une partie
-- projette des ombres : des flaques de lumière dans le noir, c'est ce qui crée la tension.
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
			-- Avec LightingStyle Realistic, chaque lampe porte plus loin : on reste sobre.
			d.Brightness *= 1.3
			d.Shadows = rng:NextNumber() < 0.5
			if rng:NextNumber() < 0.45 then
				fixture:AddTag("Flicker")
			end
		end
	end
end

local function buildLevel(i: number): Folder
	local layout = HotelBuilder.getLayout()
	local def = Floors[i]
	local theme = def.theme or Floors[1].theme :: any
	local y = layout.floorY(i)
	local isRoof = i == layout.floorCount
	local level = Instance.new("Folder")
	level.Name = `Level{i}`
	level:SetAttribute("Floor", i)
	local rng = Random.new(1000 + i)

	local up = toSet(def.stairsUp)
	local arrive = if i > 1 then toSet(Floors[i - 1].stairsUp) else {}
	local entranceId = if i == 1 then B.EntranceCore else nil

	-- Dalle (plafond du niveau inférieur) avec trémies et atrium
	local holes: { { number } } = {}
	for id in arrive do
		local core = roomById(id)
		if core then
			table.insert(holes, w(core.rect))
		end
	end
	if def.center == "mezzanine" then
		local a = w(B.Atrium)
		if def.bridge then
			local br = w(B.Bridge)
			table.insert(holes, { a[1], a[2], br[1], a[4] })
			table.insert(holes, { br[3], a[2], a[3], a[4] })
		else
			table.insert(holes, a)
		end
	end
	Geo.fillRect({ O.X, O.Z, O.X + SX, O.Z + SZ }, holes, function(x0, z0, x1, z1)
		Geo.box(level, "Slab", Vector3.new(x0, y - SLAB, z0), Vector3.new(x1, y, z1), {
			Color = if isRoof then Color3.fromRGB(110, 110, 115) else CEILING,
			Material = if isRoof then Enum.Material.Asphalt else Enum.Material.SmoothPlastic,
		})
	end)

	if isRoof then
		for id in arrive do
			local core = roomById(id)
			if core then
				-- Trémie ouverte sur le toit : garde-corps sur 4 côtés, sauf au débouché de la volée
				local f = coreFrame(core)
				local uB0 = f.W - 0.6 - B.FlightWidth
				glassRail(level, f.toWorld(0, 0.05, y), f.toWorld(uB0, 0.45, y), B.RailHeight)
				glassRail(level, f.toWorld(0, f.D - 0.45, y), f.toWorld(f.W, f.D - 0.05, y), B.RailHeight)
				glassRail(level, f.toWorld(0.05, 0, y), f.toWorld(0.45, f.D, y), B.RailHeight)
				glassRail(level, f.toWorld(f.W - 0.45, 0.45, y), f.toWorld(f.W - 0.05, f.D, y), B.RailHeight)
				-- Petit édicule lumineux pour repérer la sortie d'escalier
				local lamp = Geo.part(level, "StairBeacon", Vector3.new(0.8, 0.8, 0.8), CFrame.new(f.toWorld(f.W - 0.25, 0.25, y + B.RailHeight + 0.4)), {
					Color = EXIT_GREEN,
					Material = Enum.Material.Neon,
					CanCollide = false,
				})
				Geo.light(lamp, EXIT_GREEN, 1.5, 10)
			end
		end
		-- Hélistation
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
		-- Radio et mât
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
		-- Équipements de toit (couverts pour plus tard)
		for k, pos in { Vector3.new(16, 0, 14), Vector3.new(44, 0, 88), Vector3.new(84, 0, 10), Vector3.new(118, 0, 16) } do
			if k % 2 == 1 then
				Geo.cylinder(level, "WaterTank", Vector3.new(O.X + pos.X, y + 3.5, O.Z + pos.Z), 3, 7, { Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.CorrodedMetal })
			else
				Geo.box(level, "ACUnit", Vector3.new(O.X + pos.X - 3, y, O.Z + pos.Z - 2), Vector3.new(O.X + pos.X + 3, y + 3.5, O.Z + pos.Z + 2), { Color = Color3.fromRGB(190, 190, 195), Material = Enum.Material.DiamondPlate })
			end
		end
		buildShell(level, i)
		-- Enseigne
		local signPos = Vector3.new(O.X + SX / 2, y + B.RoofParapet + 4, O.Z - 0.2)
		Geo.box(level, "SignFrame", signPos - Vector3.new(22, 3.2, 0.6), signPos + Vector3.new(22, 3.2, 0.1), { Color = Color3.fromRGB(30, 25, 25), Material = Enum.Material.Metal })
		Geo.plate(level, "HotelSign", signPos - Vector3.new(0, 0, 0.75), Vector3.new(0, 0, -1), Vector2.new(42, 5), B.HotelName, Color3.fromRGB(255, 90, 80), Color3.fromRGB(30, 25, 25))
		local glow = Geo.box(level, "SignGlow", signPos - Vector3.new(1, 1, 3), signPos + Vector3.new(1, 1, -2), { Transparency = 1, CanCollide = false }) :: Part
		Geo.light(glow, Color3.fromRGB(255, 90, 80), 3, 30)
		glow:AddTag("Flicker")
		return level
	end

	-- Moquette du couloir en anneau (+ passerelle)
	local carpetHoles = if i > 1 then { w(B.Atrium) } else { w(B.Atrium) }
	Geo.fillRect(w(B.Corridor), carpetHoles, function(x0, z0, x1, z1)
		Geo.box(level, "Carpet", Vector3.new(x0, y, z0), Vector3.new(x1, y + 0.08, z1), { Color = theme.carpet, Material = Enum.Material.Fabric })
	end)
	if def.bridge then
		local br = w(B.Bridge)
		Geo.box(level, "BridgeCarpet", Vector3.new(br[1] + 1, y, br[2]), Vector3.new(br[3] - 1, y + 0.08, br[4]), { Color = theme.carpet, Material = Enum.Material.Fabric })
	end
	if def.center == "hall" then
		local spots = Decor.lobbyHall(level, O, B.Atrium, y)
		Geo.marker(level, "FirstItem", "FirstItem", spots[1], { Floor = 1, Room = "Hall", RoomKind = "Hall" })
		for k = 2, #spots do
			Geo.marker(level, `LootSpawn_Hall_{k}`, "LootSpawn", spots[k], { Floor = 1, Room = "Hall", RoomKind = "Hall" })
		end
	elseif def.center == "mezzanine" then
		atriumRails(level, y, def.bridge == true)
	elseif def.center then
		buildCenterRoom(level, i, def.center, theme, rng)
	end
	corridorLights(level, y, theme, rng, def.debris == true, i)

	-- Pièces
	for _, room in B.Rooms do
		local isCore = room.kind == "Core"
		local active = isCore and (up[room.id] or arrive[room.id] or entranceId == room.id)
		buildRoomWalls(level, room, i, theme, if active then B.CoreEntry[room.id] else nil)
		local f = Geo.frame(room.rect, room.facing, O)
		local spots: { Vector3 } = {}
		if isCore then
			if up[room.id] then
				buildStairs(level, room, i, theme)
			elseif arrive[room.id] then
				buildArrival(level, room, i)
			elseif entranceId == room.id then
				Geo.lbox(level, f, "EntranceFloor", 0, 0, y, f.W, f.D, y + 0.08, { Color = MARBLE, Material = Enum.Material.Marble })
				Geo.lbox(level, f, "RedCarpet", f.W / 2 - 3, 0, y + 0.08, f.W / 2 + 3, f.D - 1, y + 0.12, { Color = Color3.fromRGB(150, 20, 30), Material = Enum.Material.Fabric })
				-- Regard vers l'intérieur de l'hôtel (et non vers la porte de sortie)
					Geo.marker(level, "HotelStart", "HotelStart", f.toWorld(f.W / 2, f.D - 8, y + 3), { LookX = -f.dirIn.X, LookZ = -f.dirIn.Z })
				Geo.plate(level, "Welcome", f.toWorld(f.W / 2, 0.6, y + 10.5), f.dirIn, Vector2.new(12, 1.6), "BIENVENUE", Color3.fromRGB(255, 215, 140))
			else
				spots = Decor.storage(level, f, y, theme, rng)
			end
		elseif room.kind == "Standard" then
			local backDoor = def.exit == "mid" and room.id == B.Balcony.room
			spots = Decor.standard(level, f, y, theme, rng, def.debris == true, backDoor)
		elseif room.kind == "Small" then
			spots = Decor.small(level, f, y, theme, rng, def.debris == true)
		elseif room.kind == "Suite" then
			spots = Decor.suite(level, f, y, theme, rng, def.debris == true)
		end
		for k, pos in spots do
			Geo.marker(level, `LootSpawn_{room.id}_{k}`, "LootSpawn", pos, { Floor = i, Room = `F{i}{room.id}`, RoomKind = room.kind })
		end
	end

	-- Emplacements de portes condamnables (porte principale d'une pièce à plusieurs accès)
	for _, d in B.Doors do
		if d.main then
			local room = roomOfMainDoor(d)
			if room then
				local exitRoom = def.exit == "mid" and room.id == B.Balcony.room
				local lockable = room.kind ~= "Core" and doorsOnRoom(room) >= 2 and not exitRoom
				Geo.marker(level, "DoorSlot", "DoorSlot", Vector3.new(O.X + d.x, y + B.DoorHeight / 2, O.Z + d.z), {
					Floor = i,
					Lockable = lockable,
					Axis = d.axis,
					Width = d.width or B.DoorWidth,
					Height = B.DoorHeight,
					Room = room.id,
				})
			end
		end
	end

	-- Balcon de secours
	if def.exit == "mid" then
		local bal = w(B.Balcony.rect)
		Geo.box(level, "Balcony", Vector3.new(bal[1], y - SLAB, bal[2]), Vector3.new(bal[3], y, bal[4] - 1), { Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
		glassRail(level, Vector3.new(bal[1], y, bal[2]), Vector3.new(bal[3], y, bal[2] + 0.4), B.RailHeight)
		glassRail(level, Vector3.new(bal[1], y, bal[2]), Vector3.new(bal[1] + 0.4, y, bal[4] - 1), B.RailHeight)
		glassRail(level, Vector3.new(bal[3] - 0.4, y, bal[2]), Vector3.new(bal[3], y, bal[4] - 1), B.RailHeight)
		local pad = Geo.box(level, "MidExit", Vector3.new(bal[1] + 2, y, bal[2] + 1.5), Vector3.new(bal[3] - 2, y + 0.15, bal[4] - 2.5), {
			Color = Color3.fromRGB(60, 220, 120),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}) :: Part
		pad:AddTag("MidExit")
		pad:SetAttribute("Floor", i)
		Geo.plate(level, "ExitSign", Vector3.new((bal[1] + bal[3]) / 2, y + 10.8, O.Z + 1.2), Vector3.new(0, 0, 1), Vector2.new(9, 1.4), "SORTIE DE SECOURS →", EXIT_GREEN)
		local exitRoom = roomById(B.Balcony.room)
		if exitRoom then
			local r = w(exitRoom.rect)
			Geo.plate(level, "ExitSignCorridor", Vector3.new((r[1] + r[3]) / 2, y + 10.4, r[4] + 0.7), Vector3.new(0, 0, 1), Vector2.new(9, 1.4), "TERRASSE · SORTIE", EXIT_GREEN)
		end
	end

	-- Entrée : marquise extérieure
	if i == 1 then
		local entrance = roomById(B.EntranceCore)
		if entrance then
			local cx = O.X + (entrance.rect[1] + entrance.rect[3]) / 2
			Geo.box(level, "Canopy", Vector3.new(cx - 9, y + 11, O.Z - 9), Vector3.new(cx + 9, y + 11.6, O.Z - 1), { Color = Color3.fromRGB(120, 20, 30), Material = Enum.Material.Fabric })
			for _, dx in { -8.5, 8 } do
				Geo.box(level, "CanopyPost", Vector3.new(cx + dx, y, O.Z - 8.5), Vector3.new(cx + dx + 0.5, y + 11, O.Z - 8), { Color = BRASS, Material = Enum.Material.Metal })
			end
			Geo.box(level, "OutsideCarpet", Vector3.new(cx - 3, y, O.Z - 9), Vector3.new(cx + 3, y + 0.1, O.Z - 1), { Color = Color3.fromRGB(150, 20, 30), Material = Enum.Material.Fabric })
		end
	end

	buildShell(level, i)
	powerCut(level, theme, rng)
	return level
end

---------------------------------------------------------------------------
-- Points d'entrée
---------------------------------------------------------------------------

function HotelBuilder.build(): Model
	local existing = workspace:FindFirstChild("Hotel")
	if existing and existing:IsA("Model") then
		return existing
	end
	local hotel = Instance.new("Model")
	hotel.Name = "Hotel"
	hotel.Parent = workspace

	-- Piliers de l'atrium, sur toute la hauteur
	local a = w(B.Atrium)
	local layout = HotelBuilder.getLayout()
	local structure = Instance.new("Folder")
	structure.Name = "Structure"
	Geo.box(structure, "Foundation", Vector3.new(O.X - 2, 0, O.Z - 2), Vector3.new(O.X + SX + 2, O.Y - SLAB, O.Z + SZ + 2), {
		Color = Color3.fromRGB(110, 100, 90),
		Material = Enum.Material.Slate,
	})
	local entrance = roomById(B.EntranceCore)
	if entrance then
		local cx = O.X + (entrance.rect[1] + entrance.rect[3]) / 2
		for k = 1, 3 do
			Geo.box(structure, "EntranceStep", Vector3.new(cx - 7, 0, O.Z - 2 - k * 2), Vector3.new(cx + 7, O.Y - SLAB * k, O.Z - 2), {
				Color = MARBLE,
				Material = Enum.Material.Marble,
			})
		end
	end
	-- Le vide central ne traverse que la réception et la mezzanine du 2e : au-dessus,
	-- chaque étage a son propre cœur (spa, ruines, salle de bal).
	local atriumTop = layout.floorY(3) - SLAB
	for _, x in { a[1], a[1] + 16, a[3] - 16, a[3] } do
		for _, z in { a[2], a[4] } do
			Geo.box(structure, "Pillar", Vector3.new(x - 0.9, O.Y, z - 0.9), Vector3.new(x + 0.9, atriumTop, z + 0.9), {
				Color = MARBLE,
				Material = Enum.Material.Marble,
			})
		end
	end
	Decor.chandelier(structure, Vector3.new((a[1] + a[3]) / 2, atriumTop - 5.5, (a[2] + a[4]) / 2))
	structure.Parent = hotel

	for i = 1, layout.floorCount do
		local level = buildLevel(i)
		level.Parent = hotel
		task.wait()
	end
	Geo.cleanZFighting(hotel)
	return hotel
end

-- Le hub (camp de Récup & Fils) est construit par le module Hub.
function HotelBuilder.buildLobby(): Model
	return require(script.Parent:WaitForChild("Hub")).build()
end

return HotelBuilder
