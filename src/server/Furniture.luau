--!strict
-- Mobilier du Grand Hôtel Marée (sprint 03B) : palace Art déco des années 1920, low poly.
-- Marbre crème, noir et blanc, laiton, boiseries, velours bordeaux, vert émeraude,
-- motifs géométriques (éventails, gradins), traces d'humidité.
--
-- Chaque meuble : Furniture.ITEMS[nom] = { w, d, h, wall, build }.
--   w : largeur (gauche-droite), d : profondeur (avant-arrière), h : hauteur
--   wall : se pose dos au mur
--   build(parent, cf, rng) : cf au sol, LookVector = face avant (axe -Z local) ; le dos est
--   en +Z local. Renvoie les points de butin du meuble (positions monde).
-- Les meubles hauts (armoire, casiers, étagères, bibliothèque) cassent la ligne de vue et
-- servent de cachettes ; leurs dimensions sont réelles (collisions).

local Geo = require(script.Parent:WaitForChild("Geo"))

local Furniture = {}

local C = {
	cream = Color3.fromRGB(236, 228, 210),
	marble = Color3.fromRGB(232, 228, 220),
	marbleBlack = Color3.fromRGB(34, 33, 38),
	brass = Color3.fromRGB(176, 138, 64),
	gold = Color3.fromRGB(196, 156, 72),
	wood = Color3.fromRGB(112, 72, 46),
	woodDark = Color3.fromRGB(66, 42, 30),
	lacquer = Color3.fromRGB(30, 28, 30),
	velvet = Color3.fromRGB(118, 26, 40),
	emerald = Color3.fromRGB(28, 92, 72),
	linen = Color3.fromRGB(236, 232, 222),
	steel = Color3.fromRGB(150, 154, 160),
	steelDark = Color3.fromRGB(86, 90, 96),
	glass = Color3.fromRGB(150, 180, 190),
	tile = Color3.fromRGB(210, 220, 216),
	cork = Color3.fromRGB(150, 116, 80),
}
Furniture.C = C

local M = Enum.Material

type Props = { [string]: any }

local function pr(color: Color3, material: Enum.Material?, extra: Props?): Props
	local p: Props = { Color = color, Material = material or M.SmoothPlastic }
	for k, v in extra or {} do
		p[k] = v
	end
	return p
end
Furniture.pr = pr

local function put(parent: Instance, name: string, size: Vector3, cf: CFrame, props: Props): Part
	return Geo.part(parent, name, size, cf, props)
end

-- Pièce décorative (sans collision ni requête)
local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, props: Props): Part
	local p = table.clone(props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return Geo.part(parent, name, size, cf, p)
end

local function at(cf: CFrame, x: number, y: number, z: number, ry: number?): CFrame
	return cf * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(ry or 0), 0)
end

local function lamp(parent: Instance, pos: Vector3, rng: Random)
	Geo.cylinder(parent, "LampBase", pos + Vector3.new(0, 0.35, 0), 0.32, 0.7, pr(C.brass, M.Metal, { CanCollide = false }))
	local shade = Geo.cylinder(parent, "LampShade", pos + Vector3.new(0, 1.05, 0), 0.55, 0.7, { CanCollide = false })
	Geo.fixture(shade, "applique", rng)
end

local function fanMotif(parent: Instance, cf: CFrame, radius: number, color: Color3)
	-- éventail Art déco : demi-disque et rayons
	local disc = deco(parent, "FanMotif", Vector3.new(0.12, radius * 2, radius * 2), cf * CFrame.Angles(0, math.rad(90), 0), pr(color, M.Metal))
	disc.Shape = Enum.PartType.Cylinder
	for k = -2, 2 do
		deco(parent, "FanRay", Vector3.new(0.18, radius * 0.95, 0.14), cf * CFrame.new(0, 0, -0.08) * CFrame.Angles(0, 0, math.rad(k * 28)) * CFrame.new(0, radius * 0.48, 0), pr(C.lacquer, M.SmoothPlastic))
	end
end

---------------------------------------------------------------------------
-- Chambres et suites
---------------------------------------------------------------------------

local function bed(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local cover = ({ C.velvet, C.emerald, Color3.fromRGB(176, 150, 112), Color3.fromRGB(64, 74, 110) })[rng:NextInteger(1, 4)]
	put(parent, "BedFrame", Vector3.new(6, 1.2, 7.4), at(cf, 0, 0.6, 0), pr(C.woodDark, M.Wood))
	put(parent, "Mattress", Vector3.new(5.6, 0.9, 7), at(cf, 0, 1.6, -0.1), pr(C.linen, M.Fabric))
	local messy = rng:NextNumber() < 0.5
	deco(parent, "Duvet", Vector3.new(5.8, 0.35, 4.6), at(cf, 0, 2.2, -1.2) * CFrame.Angles(0, if messy then math.rad(rng:NextNumber(-8, 8)) else 0, 0), pr(cover, M.Fabric))
	deco(parent, "DuvetFold", Vector3.new(5.8, 0.4, 0.8), at(cf, 0, 2.25, 1.15), pr(C.linen, M.Fabric))
	for _, x in { -1.4, 1.4 } do
		deco(parent, "Pillow", Vector3.new(2.2, 0.55, 1.2), at(cf, x, 2.3, 2.6, rng:NextNumber(-6, 6)), pr(C.linen, M.Fabric))
	end
	-- tête de lit capitonnée, couronnée d'un éventail
	put(parent, "Headboard", Vector3.new(6.4, 4.2, 0.5), at(cf, 0, 2.1, 3.55), pr(cover:Lerp(C.lacquer, 0.35), M.Fabric))
	fanMotif(parent, at(cf, 0, 4.6, 3.45) * CFrame.Angles(0, math.rad(180), 0), 1.3, C.brass)
	return { (at(cf, 1.2, 3.2, -1.6)).Position }
end

local function nightstand(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Nightstand", Vector3.new(1.8, 2, 1.6), at(cf, 0, 1, 0), pr(C.woodDark, M.Wood))
	deco(parent, "DrawerPull", Vector3.new(0.6, 0.12, 0.1), at(cf, 0, 1.4, -0.82), pr(C.brass, M.Metal))
	lamp(parent, (at(cf, 0.2, 2, 0.1)).Position, rng)
	return { (at(cf, -0.4, 2.8, -0.2)).Position }
end

local function wardrobe(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Wardrobe", Vector3.new(4.2, 7.6, 2.2), at(cf, 0, 3.8, 0), pr(C.wood, M.Wood))
	deco(parent, "WardrobeSeam", Vector3.new(0.08, 6.6, 0.06), at(cf, 0, 3.9, -1.12), pr(C.woodDark, M.Wood))
	for _, x in { -0.35, 0.35 } do
		deco(parent, "WardrobeHandle", Vector3.new(0.1, 0.9, 0.12), at(cf, x, 4, -1.16), pr(C.brass, M.Metal))
	end
	deco(parent, "WardrobeCrown", Vector3.new(4.5, 0.35, 2.4), at(cf, 0, 7.75, 0), pr(C.woodDark, M.Wood))
	-- cachette : emplacement futur (joueur qui se cache dans l'armoire)
	local _ = rng
	return { (at(cf, 0, 0.8, -1.7)).Position }
end

local function desk(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Desk", Vector3.new(5, 0.3, 2.6), at(cf, 0, 2.85, 0), pr(C.woodDark, M.Wood))
	for _, x in { -2.1, 2.1 } do
		put(parent, "DeskSide", Vector3.new(0.6, 2.7, 2.4), at(cf, x, 1.35, 0), pr(C.woodDark, M.Wood))
	end
	deco(parent, "DeskLeather", Vector3.new(2.6, 0.04, 1.4), at(cf, 0, 3.02, -0.2), pr(C.emerald, M.Leather))
	put(parent, "ChairSeat", Vector3.new(1.8, 0.35, 1.8), at(cf, 0, 1.7, -2.2), pr(C.velvet, M.Fabric))
	put(parent, "ChairBack", Vector3.new(1.8, 2.2, 0.3), at(cf, 0, 2.9, -3.05), pr(C.woodDark, M.Wood))
	lamp(parent, (at(cf, 1.7, 3, 0.6)).Position, rng)
	return { (at(cf, -1.2, 3.8, -0.3)).Position }
end

local function armchair(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local col = if rng:NextNumber() < 0.5 then C.velvet else C.emerald
	put(parent, "ArmchairSeat", Vector3.new(2.6, 1.4, 2.4), at(cf, 0, 0.7, 0), pr(col, M.Fabric))
	put(parent, "ArmchairBack", Vector3.new(2.6, 2.4, 0.6), at(cf, 0, 1.9, 1.0), pr(col, M.Fabric))
	for _, x in { -1.15, 1.15 } do
		put(parent, "ArmchairArm", Vector3.new(0.4, 1.9, 2.4), at(cf, x, 0.95, 0), pr(col:Lerp(C.lacquer, 0.25), M.Fabric))
	end
	return {}
end

local function sofa(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local col = if rng:NextNumber() < 0.5 then C.velvet else C.emerald
	put(parent, "Sofa", Vector3.new(7, 1.6, 2.6), at(cf, 0, 0.8, 0), pr(col, M.Fabric))
	put(parent, "SofaBack", Vector3.new(7, 2.4, 0.7), at(cf, 0, 2, 1.0), pr(col, M.Fabric))
	for _, x in { -3.3, 3.3 } do
		put(parent, "SofaArm", Vector3.new(0.6, 2.2, 2.6), at(cf, x, 1.1, 0), pr(col:Lerp(C.lacquer, 0.25), M.Fabric))
	end
	deco(parent, "Cushion", Vector3.new(1.4, 1.2, 0.4), at(cf, -2.2, 2.1, 0.5, 8), pr(C.gold, M.Fabric))
	return { (at(cf, 1.5, 2.4, -0.3)).Position }
end

local function coffeeTable(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "CoffeeTable", Vector3.new(4, 0.25, 2.4), at(cf, 0, 1.4, 0), pr(C.marbleBlack, M.Marble))
	put(parent, "CoffeeTableBase", Vector3.new(2.6, 1.3, 1), at(cf, 0, 0.65, 0), pr(C.brass, M.Metal))
	if rng:NextNumber() < 0.6 then
		deco(parent, "Magazine", Vector3.new(1, 0.05, 1.4), at(cf, 0.8, 1.55, 0, rng:NextNumber(-30, 30)), pr(Color3.fromRGB(190, 170, 140)))
	end
	return { (at(cf, -1, 2.35, 0)).Position }
end

local function rug(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local col = ({ C.velvet, C.emerald, Color3.fromRGB(120, 96, 60) })[rng:NextInteger(1, 3)]
	deco(parent, "Rug", Vector3.new(8, 0.06, 5.5), at(cf, 0, 0.13, 0), pr(col, M.Fabric))
	deco(parent, "RugBorder", Vector3.new(8.6, 0.05, 6.1), at(cf, 0, 0.11, 0), pr(C.gold:Lerp(col, 0.4), M.Fabric))
	return {}
end

local function vanity(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Vanity", Vector3.new(4, 2.8, 1.6), at(cf, 0, 1.4, 0), pr(C.lacquer, M.SmoothPlastic))
	deco(parent, "VanityTop", Vector3.new(4.2, 0.12, 1.8), at(cf, 0, 2.86, 0), pr(C.marble, M.Marble))
	put(parent, "Mirror", Vector3.new(3, 3.6, 0.12), at(cf, 0, 5, 0.72), pr(Color3.fromRGB(70, 76, 78), M.Glass, { Reflectance = 0.2 }))
	deco(parent, "MirrorFrame", Vector3.new(3.4, 4, 0.08), at(cf, 0, 5, 0.8), pr(C.brass, M.Metal))
	local _ = rng
	return { (at(cf, 1.2, 3.7, 0)).Position }
end

local function suitcase(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local col = ({ Color3.fromRGB(110, 60, 42), Color3.fromRGB(60, 46, 38), Color3.fromRGB(150, 120, 80) })[rng:NextInteger(1, 3)]
	put(parent, "Suitcase", Vector3.new(2.6, 1.8, 0.9), at(cf, 0, 0.9, 0, rng:NextNumber(-12, 12)), pr(col, M.Leather))
	deco(parent, "SuitcaseStrap", Vector3.new(0.25, 1.85, 0.95), at(cf, 0.6, 0.9, 0), pr(C.brass, M.Metal))
	-- valise : emplacement futur (on l'ouvre pour fouiller)
	return { (at(cf, 0, 2.6, 0)).Position }
end

---------------------------------------------------------------------------
-- Bureaux, réception, salons
---------------------------------------------------------------------------

local function bookshelf(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Bookshelf", Vector3.new(5, 8, 1.4), at(cf, 0, 4, 0.1), pr(C.woodDark, M.Wood))
	local cols = { C.velvet, C.emerald, Color3.fromRGB(140, 110, 70), Color3.fromRGB(60, 60, 90), C.cream }
	for shelf = 0, 3 do
		local y = 1 + shelf * 1.8
		local x = -2.1
		while x < 2.0 do
			local w = rng:NextNumber(0.25, 0.5)
			local h = rng:NextNumber(1.0, 1.5)
			if rng:NextNumber() < 0.85 then
				deco(parent, "Book", Vector3.new(w, h, 0.9), at(cf, x + w / 2, y + h / 2, -0.4), pr(cols[rng:NextInteger(1, #cols)], M.SmoothPlastic))
			end
			x += w + 0.04
		end
	end
	return { (at(cf, 0, 0.8, -1.5)).Position }
end

local function safe(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Safe", Vector3.new(2.4, 3, 2.2), at(cf, 0, 1.5, 0), pr(Color3.fromRGB(50, 56, 54), M.Metal))
	deco(parent, "SafeDoor", Vector3.new(2, 2.6, 0.1), at(cf, 0, 1.5, -1.12), pr(Color3.fromRGB(64, 70, 68), M.Metal))
	local dial = deco(parent, "SafeDial", Vector3.new(0.2, 0.8, 0.8), at(cf, 0.3, 1.7, -1.22) * CFrame.Angles(0, math.rad(90), 0), pr(C.brass, M.Metal))
	dial.Shape = Enum.PartType.Cylinder
	deco(parent, "SafeHandle", Vector3.new(0.12, 0.9, 0.2), at(cf, -0.5, 1.5, -1.22), pr(C.brass, M.Metal))
	local _ = rng
	-- coffre : emplacement futur (crochetage)
	return { (at(cf, 0, 3.8, 0)).Position }
end

local function counter(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- comptoir Art déco : façade à gradins en laiton, plateau de marbre noir
	put(parent, "Counter", Vector3.new(10, 3.6, 2.4), at(cf, 0, 1.8, 0), pr(C.woodDark, M.Wood))
	deco(parent, "CounterTop", Vector3.new(10.6, 0.3, 2.9), at(cf, 0, 3.75, -0.1), pr(C.marbleBlack, M.Marble))
	for k = -2, 2 do
		deco(parent, "CounterFlute", Vector3.new(0.2, 3.2, 0.1), at(cf, k * 2, 1.8, -1.24), pr(C.brass, M.Metal))
	end
	local _ = rng
	return { (at(cf, -3, 4.7, -0.2)).Position, (at(cf, 3, 4.7, -0.2)).Position }
end

local function piano(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local body = pr(Color3.fromRGB(18, 16, 18), M.SmoothPlastic, { Reflectance = 0.08 })
	put(parent, "PianoBody", Vector3.new(4.8, 1.2, 6.2), at(cf, 0, 2.9, 0.4), body)
	put(parent, "PianoCurve", Vector3.new(3.2, 1.2, 3.2), at(cf, 0.8, 2.9, 3.1), body)
	for _, p in { { -2, -2.4 }, { 2, -2.4 }, { 1.2, 3.4 } } do
		put(parent, "PianoLeg", Vector3.new(0.4, 2.3, 0.4), at(cf, p[1], 1.15, p[2]), body)
	end
	deco(parent, "PianoLid", Vector3.new(4.6, 0.12, 5.8), at(cf, 0, 4.6, 0.8) * CFrame.Angles(math.rad(-28), 0, 0), body)
	deco(parent, "PianoKeys", Vector3.new(4.2, 0.15, 0.9), at(cf, 0, 3.05, -2.7), pr(C.linen))
	put(parent, "PianoBench", Vector3.new(3, 1.7, 1.2), at(cf, 0, 0.85, -4.2), body)
	local _ = rng
	return { (at(cf, 0.8, 2.5, -4.2)).Position }
end

local function plant(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local pos = cf.Position
	Geo.cylinder(parent, "PlanterPot", pos + Vector3.new(0, 1, 0), 1.1, 2, pr(C.marble, M.Marble))
	deco(parent, "PlanterBand", Vector3.new(2.3, 0.25, 2.3), CFrame.new(pos + Vector3.new(0, 1.7, 0)), pr(C.brass, M.Metal))
	local h = rng:NextNumber(5, 7.5)
	deco(parent, "PalmTrunk", Vector3.new(0.45, h - 2, 0.45), CFrame.new(pos + Vector3.new(0, 2 + (h - 2) / 2, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-5, 5)), 0, math.rad(rng:NextNumber(-5, 5))), pr(Color3.fromRGB(110, 84, 56), M.Wood))
	local top = pos + Vector3.new(0, h, 0)
	local dry = rng:NextNumber() < 0.35
	for k = 0, 6 do
		local ang = k / 7 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		deco(parent, "Frond", Vector3.new(0.8, 0.12, 3.6), CFrame.lookAt(top, top + dir) * CFrame.Angles(math.rad(-30), 0, 0) * CFrame.new(0, 0, -1.7), pr(if dry and k % 2 == 0 then Color3.fromRGB(150, 130, 70) else Color3.fromRGB(46, 120, 66), M.Grass))
	end
	return {}
end

local function luggageCart(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "CartBase", Vector3.new(3.6, 0.3, 2.4), at(cf, 0, 0.7, 0), pr(Color3.fromRGB(120, 30, 40), M.Fabric))
	for _, x in { -1.6, 1.6 } do
		put(parent, "CartPost", Vector3.new(0.18, 5, 0.18), at(cf, x, 3.2, 0), pr(C.brass, M.Metal))
	end
	deco(parent, "CartArch", Vector3.new(3.4, 0.18, 0.18), at(cf, 0, 5.7, 0), pr(C.brass, M.Metal))
	local out = {}
	for k = 0, rng:NextInteger(1, 3) do
		local col = ({ Color3.fromRGB(110, 60, 42), Color3.fromRGB(60, 46, 38), Color3.fromRGB(150, 120, 80) })[rng:NextInteger(1, 3)]
		put(parent, "CartSuitcase", Vector3.new(2.6, 1.2, 1.8), at(cf, rng:NextNumber(-0.3, 0.3), 1.45 + k * 1.2, 0, rng:NextNumber(-10, 10)), pr(col, M.Leather))
		table.insert(out, (at(cf, 0, 2.85 + k * 1.2, 0)).Position)
	end
	return { out[#out] }
end

local function luggagePile(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local out = {}
	for k = 1, rng:NextInteger(3, 5) do
		local col = ({ Color3.fromRGB(110, 60, 42), Color3.fromRGB(60, 46, 38), Color3.fromRGB(150, 120, 80), Color3.fromRGB(40, 60, 70) })[rng:NextInteger(1, 4)]
		local x, z = rng:NextNumber(-1.2, 1.2), rng:NextNumber(-0.8, 0.8)
		local y = if k > 3 then 1.8 else 0
		put(parent, "Trunk", Vector3.new(2.6, 1.6, 1.6), at(cf, x, y + 0.8, z, rng:NextNumber(-25, 25)), pr(col, M.Leather))
		table.insert(out, (at(cf, x, y + 2.4, z)).Position)
	end
	return { out[1] }
end

local function cabinet(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "FilingCabinet", Vector3.new(2, 5, 2.2), at(cf, 0, 2.5, 0), pr(C.steelDark, M.Metal))
	for k = 0, 3 do
		deco(parent, "Drawer", Vector3.new(1.8, 1.05, 0.06), at(cf, 0, 0.7 + k * 1.18, -1.12), pr(C.steel, M.Metal))
		deco(parent, "DrawerPull", Vector3.new(0.6, 0.1, 0.1), at(cf, 0, 0.9 + k * 1.18, -1.18), pr(C.brass, M.Metal))
	end
	local _ = rng
	-- tiroirs : emplacement futur (fouille)
	return { (at(cf, 0, 0.8, -1.8)).Position }
end

local function coatRack(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "RackBar", Vector3.new(5, 0.15, 0.15), at(cf, 0, 6, 0), pr(C.brass, M.Metal))
	for _, x in { -2.4, 2.4 } do
		put(parent, "RackPost", Vector3.new(0.2, 6, 0.2), at(cf, x, 3, 0), pr(C.brass, M.Metal))
	end
	for k = 0, rng:NextInteger(2, 4) do
		local col = ({ C.lacquer, Color3.fromRGB(80, 70, 60), C.velvet, Color3.fromRGB(150, 140, 120) })[rng:NextInteger(1, 4)]
		deco(parent, "Coat", Vector3.new(1.3, 3.6, 0.5), at(cf, -1.8 + k * 1.1, 4.1, 0, rng:NextNumber(-10, 10)), pr(col, M.Fabric))
	end
	return { (at(cf, 0, 0.8, -1.2)).Position }
end

local function displayCase(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "CaseBase", Vector3.new(4, 2.6, 2), at(cf, 0, 1.3, 0), pr(C.woodDark, M.Wood))
	deco(parent, "CaseTrim", Vector3.new(4.1, 0.15, 2.1), at(cf, 0, 2.62, 0), pr(C.brass, M.Metal))
	deco(parent, "CaseGlass", Vector3.new(3.8, 1.6, 1.8), at(cf, 0, 3.5, 0), pr(C.glass, M.Glass, { Transparency = 0.6 }))
	local _ = rng
	return { (at(cf, 0, 3.5, 0)).Position }
end

local function pedestal(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Pedestal", Vector3.new(1.8, 3.4, 1.8), at(cf, 0, 1.7, 0), pr(C.marbleBlack, M.Marble))
	deco(parent, "PedestalCap", Vector3.new(2.1, 0.2, 2.1), at(cf, 0, 3.5, 0), pr(C.brass, M.Metal))
	local roll = rng:NextNumber()
	if roll < 0.35 then
		local v = Geo.cylinder(parent, "Vase", (at(cf, 0, 4.4, 0)).Position, 0.55, 1.6, pr(C.emerald, M.Glass))
		v.CanCollide = false
	elseif roll < 0.65 then
		deco(parent, "Statuette", Vector3.new(0.6, 1.8, 0.5), at(cf, 0, 4.5, 0, rng:NextNumber(0, 360)), pr(C.gold, M.Metal))
	else
		-- socle vide : l'objet exposé attend d'être emporté
		return { (at(cf, 0, 4.4, 0)).Position }
	end
	return {}
end

local function paintingWall(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- tableau accroché : cf à 1,2 du mur (comme le placeur), le cadre à 0,85 du mur
	local w, h = rng:NextNumber(2.6, 4.4), rng:NextNumber(2.2, 3.2)
	deco(parent, "PaintingFrame", Vector3.new(w + 0.5, h + 0.5, 0.18), at(cf, 0, 6.4, 0.35), pr(C.gold, M.Metal))
	local tones = { Color3.fromRGB(60, 80, 90), Color3.fromRGB(110, 70, 50), Color3.fromRGB(70, 90, 60), Color3.fromRGB(150, 120, 90) }
	deco(parent, "PaintingCanvas", Vector3.new(w, h, 0.06), at(cf, 0, 6.4, 0.25), pr(tones[rng:NextInteger(1, #tones)], M.SmoothPlastic))
	return {}
end

---------------------------------------------------------------------------
-- Service, spa, cuisine
---------------------------------------------------------------------------

local function shelves(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	for _, x in { -2.9, 2.9 } do
		put(parent, "ShelfPost", Vector3.new(0.2, 7, 1.8), at(cf, x, 3.5, 0), pr(C.steelDark, M.Metal))
	end
	local cols = { C.linen, Color3.fromRGB(210, 200, 180), Color3.fromRGB(130, 110, 80), Color3.fromRGB(80, 110, 120) }
	-- place du butin : deuxième tablette, un vide de 1,6 réservé dans les cartons
	local spotX = rng:NextNumber(-2, 2)
	for k = 0, 3 do
		local top = 0.675 + k * 1.9
		put(parent, "Shelf", Vector3.new(6, 0.15, 1.8), at(cf, 0, 0.6 + k * 1.9, 0), pr(C.steel, M.Metal))
		local x = -2.5
		while x < 2.4 do
			if k == 1 and x > spotX - 1.3 and x < spotX + 0.8 then
				x = spotX + 0.8
				continue
			end
			if rng:NextNumber() < 0.7 then
				local w = math.min(rng:NextNumber(0.8, 1.6), 2.6 - x)
				if k == 1 and x < spotX - 0.8 then
					w = math.min(w, spotX - 0.8 - x)
				end
				if w >= 0.5 then
					local h = rng:NextNumber(0.5, 1.2)
					deco(parent, "ShelfStock", Vector3.new(w, h, 1.4), at(cf, x + w / 2, top + h / 2, 0), pr(cols[rng:NextInteger(1, #cols)], M.Fabric))
				end
				x += w + 0.15
			else
				x += 1
			end
		end
	end
	return { (at(cf, spotX, 0.675 + 1.9 + 0.8, -0.3)).Position }
end

local function lockers(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	for k = 0, 3 do
		local open = rng:NextNumber() < 0.2
		put(parent, "Locker", Vector3.new(1.45, 7, 1.6), at(cf, -2.2 + k * 1.47, 3.5, 0), pr(Color3.fromRGB(84, 104, 98), M.Metal))
		deco(parent, "LockerVent", Vector3.new(0.9, 0.5, 0.06), at(cf, -2.2 + k * 1.47, 6.2, -0.82), pr(C.steelDark, M.Metal))
		if open then
			deco(parent, "LockerDoorOpen", Vector3.new(0.08, 6.6, 1.4), at(cf, -2.9 + k * 1.47, 3.5, -1.5, 0), pr(Color3.fromRGB(84, 104, 98), M.Metal))
		end
	end
	-- casier : emplacement futur (fouille)
	return { (at(cf, -0.7, 0.8, -1.5)).Position }
end

local function bench(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Bench", Vector3.new(5, 0.3, 1.6), at(cf, 0, 1.6, 0), pr(C.wood, M.WoodPlanks))
	for _, x in { -2.1, 2.1 } do
		put(parent, "BenchLeg", Vector3.new(0.3, 1.5, 1.4), at(cf, x, 0.75, 0), pr(C.steelDark, M.Metal))
	end
	if rng:NextNumber() < 0.5 then
		deco(parent, "Towel", Vector3.new(1.4, 0.1, 1.2), at(cf, rng:NextNumber(-1.5, 1.5), 1.8, 0, rng:NextNumber(-20, 20)), pr(C.linen, M.Fabric))
	end
	return { (at(cf, 1.4, 2.55, 0)).Position }
end

local function massageTable(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "MassageTable", Vector3.new(2.8, 0.6, 6.4), at(cf, 0, 2.6, 0), pr(Color3.fromRGB(200, 190, 175), M.Leather))
	for _, p in { { -1.1, -2.8 }, { 1.1, -2.8 }, { -1.1, 2.8 }, { 1.1, 2.8 } } do
		put(parent, "TableLeg", Vector3.new(0.3, 2.3, 0.3), at(cf, p[1], 1.15, p[2]), pr(C.wood, M.Wood))
	end
	deco(parent, "Towel", Vector3.new(2.4, 0.1, 2.4), at(cf, 0, 2.95, 1.6), pr(C.linen, M.Fabric))
	local _ = rng
	return { (at(cf, 0, 3.7, -1.5)).Position }
end

local function steamBench(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "SteamBench", Vector3.new(8, 1.8, 2.2), at(cf, 0, 0.9, 0), pr(Color3.fromRGB(196, 208, 204), M.Marble))
	put(parent, "SteamBenchHigh", Vector3.new(8, 3.4, 1.2), at(cf, 0, 1.7, 1.2), pr(Color3.fromRGB(176, 196, 192), M.Marble))
	local _ = rng
	return { (at(cf, 2, 2.6, -0.4)).Position }
end

local function saunaBench(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "SaunaBench", Vector3.new(8, 1.6, 2.4), at(cf, 0, 0.8, -0.6), pr(Color3.fromRGB(176, 128, 82), M.WoodPlanks))
	put(parent, "SaunaBenchHigh", Vector3.new(8, 3.2, 1.6), at(cf, 0, 1.6, 0.9), pr(Color3.fromRGB(160, 112, 70), M.WoodPlanks))
	local _ = rng
	return { (at(cf, -2.5, 2.4, -0.6)).Position }
end

local function stove(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- piano de cuisson central (îlot)
	put(parent, "Range", Vector3.new(7, 3.2, 3.4), at(cf, 0, 1.6, 0), pr(C.steel, M.DiamondPlate))
	deco(parent, "RangeTop", Vector3.new(7.2, 0.15, 3.6), at(cf, 0, 3.27, 0), pr(C.steelDark, M.Metal))
	for k = 0, 3 do
		local b = deco(parent, "Burner", Vector3.new(0.12, 1, 1), at(cf, -2.6 + k * 1.75, 3.38, 0) * CFrame.Angles(0, 0, math.rad(90)), pr(Color3.fromRGB(30, 30, 30), M.Metal))
		b.Shape = Enum.PartType.Cylinder
	end
	if rng:NextNumber() < 0.7 then
		local pot = Geo.cylinder(parent, "Stockpot", (at(cf, 1, 4.2, 0)).Position, 0.8, 1.6, pr(C.steel, M.Metal))
		pot.CanCollide = false
	end
	return { (at(cf, -1.5, 4.15, 0.8)).Position }
end

local function workIsland(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Island", Vector3.new(8, 3.2, 3), at(cf, 0, 1.6, 0), pr(C.steel, M.Metal))
	deco(parent, "IslandShelf", Vector3.new(7.6, 0.15, 2.6), at(cf, 0, 0.6, 0), pr(C.steelDark, M.Metal))
	-- ustensiles sur la moitié gauche : la droite (x > 1) reste libre pour le butin
	for k = 1, rng:NextInteger(2, 4) do
		deco(parent, "Utensil", Vector3.new(rng:NextNumber(0.8, 1.6), 0.3, rng:NextNumber(0.8, 1.4)), at(cf, rng:NextNumber(-3, -0.4), 3.35, rng:NextNumber(-0.8, 0.8), rng:NextNumber(0, 90)), pr(C.steel, M.Metal))
		local _ = k
	end
	return { (at(cf, 2.5, 4.0, 0)).Position }
end

local function sink(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "SinkUnit", Vector3.new(6, 3.2, 2.4), at(cf, 0, 1.6, 0), pr(C.steel, M.Metal))
	deco(parent, "Basin", Vector3.new(2.4, 0.1, 1.6), at(cf, -1.4, 3.22, -0.1), pr(C.steelDark, M.Metal))
	deco(parent, "Tap", Vector3.new(0.2, 1.4, 0.2), at(cf, -1.4, 3.9, 0.8), pr(C.steel, M.Metal))
	for k = 1, rng:NextInteger(2, 5) do
		local pl = Geo.cylinder(parent, "Plate", (at(cf, 1.2 + rng:NextNumber(-0.3, 0.3), 3.25 + k * 0.08, 0)).Position, 0.6, 0.06, pr(C.linen, M.SmoothPlastic))
		pl.CanCollide = false
	end
	return { (at(cf, 2.45, 4.0, -0.3)).Position }
end

local function crates(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local n = rng:NextInteger(2, 4)
	for k = 1, n do
		local y = if k == 3 then 2.6 else 0
		local x = if k == 3 then 0 elseif k == 4 then 0.4 else (k - 1.5) * 2.6
		put(parent, "Crate", Vector3.new(2.4, 2.4, 2.4), at(cf, math.clamp(x, -1.4, 1.4), y + 1.2, 0, rng:NextNumber(-12, 12)), pr(Color3.fromRGB(150, 112, 70), M.WoodPlanks))
	end
	return { (at(cf, 0, 0.8, -2.2)).Position }
end

local function barrels(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	for k = 0, 1 do
		local b = Geo.cylinder(parent, "Barrel", (at(cf, -0.9 + k * 1.8, 1.6, 0)).Position, 0.9, 3.2, pr(Color3.fromRGB(110, 70, 42), M.Wood))
		local _ = b
		Geo.cylinder(parent, "BarrelHoop", (at(cf, -0.9 + k * 1.8, 2.4, 0)).Position, 0.95, 0.15, pr(C.steelDark, M.Metal, { CanCollide = false }))
	end
	local _ = rng
	return { (at(cf, 0.9, 4.0, 0)).Position }
end

local function wineRack(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "WineRack", Vector3.new(6, 7, 1.6), at(cf, 0, 3.5, 0), pr(C.woodDark, M.Wood))
	for row = 0, 5 do
		for col = 0, 7 do
			if rng:NextNumber() < 0.75 then
				local b = deco(parent, "Bottle", Vector3.new(0.3, 0.3, 1.2), at(cf, -2.6 + col * 0.75, 0.8 + row * 1.05, -0.5), pr(Color3.fromRGB(40, 70, 40), M.Glass))
				local _ = b
			end
		end
	end
	return { (at(cf, 1, 0.8, -1.5)).Position }
end

local function machinery(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Pump", Vector3.new(4, 3, 3), at(cf, -1, 1.5, 0), pr(Color3.fromRGB(70, 96, 120), M.Metal))
	local tank = Geo.cylinder(parent, "FilterTank", (at(cf, 2, 3, 0)).Position, 1.4, 6, pr(Color3.fromRGB(110, 120, 120), M.CorrodedMetal))
	local _ = tank
	deco(parent, "Pipe", Vector3.new(0.6, 0.6, 5), at(cf, 0.5, 5.5, 0), pr(C.steelDark, M.Metal))
	local gauge = deco(parent, "Gauge", Vector3.new(0.15, 0.9, 0.9), at(cf, -1, 3.4, -1.55) * CFrame.Angles(0, math.rad(90), 0), pr(C.linen, M.SmoothPlastic))
	gauge.Shape = Enum.PartType.Cylinder
	local _ = rng
	return { (at(cf, -1, 3.8, 0)).Position }
end

local function electricPanel(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "ElectricCabinet", Vector3.new(4, 7, 1.4), at(cf, 0, 3.5, 0.2), pr(Color3.fromRGB(110, 116, 104), M.Metal))
	for k = 0, 5 do
		deco(parent, "Breaker", Vector3.new(0.4, 0.8, 0.1), at(cf, -1.4 + k * 0.56, 4.2, -0.52), pr(C.lacquer, M.SmoothPlastic))
	end
	deco(parent, "HazardStripe", Vector3.new(4, 0.4, 0.06), at(cf, 0, 6.6, -0.52), pr(Color3.fromRGB(240, 190, 30), M.SmoothPlastic))
	local _ = rng
	return { (at(cf, 0, 0.8, -1.4)).Position }
end

local function laundryCart(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "HousekeepingCart", Vector3.new(4, 3.2, 2), at(cf, 0, 1.9, 0), pr(Color3.fromRGB(70, 60, 54), M.Metal))
	deco(parent, "LinenBag", Vector3.new(1.6, 2.4, 1.8), at(cf, 1.6, 2.4, 0), pr(C.linen, M.Fabric))
	for k = 0, 2 do
		deco(parent, "TowelStack", Vector3.new(1.2, 0.5, 1.2), at(cf, -1 + k * 0.4, 3.75 + k * 0.5, 0), pr(C.linen, M.Fabric))
	end
	local _ = rng
	return { (at(cf, 0, 0.8, -1.6)).Position }
end

local function barberChair(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "BarberBase", Vector3.new(1.2, 1.6, 1.2), at(cf, 0, 0.8, 0), pr(C.steel, M.Metal))
	put(parent, "BarberSeat", Vector3.new(2.4, 0.8, 2.4), at(cf, 0, 2, 0), pr(C.velvet, M.Leather))
	put(parent, "BarberBack", Vector3.new(2.4, 2.6, 0.5), at(cf, 0, 3.3, 1.0), pr(C.velvet, M.Leather))
	local _ = rng
	return {}
end

local function switchboard(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "Switchboard", Vector3.new(6, 6, 2), at(cf, 0, 3, 0), pr(C.woodDark, M.Wood))
	for row = 0, 4 do
		for col = 0, 9 do
			if rng:NextNumber() < 0.7 then
				deco(parent, "Jack", Vector3.new(0.18, 0.18, 0.08), at(cf, -2.3 + col * 0.5, 3 + row * 0.5, -1.02), pr(C.brass, M.Metal))
			end
		end
	end
	put(parent, "SwitchDesk", Vector3.new(6, 0.25, 1.6), at(cf, 0, 2.8, -1.6), pr(C.woodDark, M.Wood))
	return { (at(cf, 1.5, 3.75, -1.6)).Position }
end

local function tableSet(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- table carrée pour quatre, nappe blanche, couverts
	put(parent, "TableCloth", Vector3.new(4, 2.8, 4), at(cf, 0, 1.4, 0), pr(C.linen, M.Fabric))
	deco(parent, "TableTop", Vector3.new(4.2, 0.1, 4.2), at(cf, 0, 2.85, 0), pr(C.linen, M.Fabric))
	local candle = deco(parent, "Candle", Vector3.new(0.25, 0.9, 0.25), at(cf, 0, 3.35, 0), pr(Color3.fromRGB(255, 236, 200), M.Neon))
	if rng:NextNumber() < 0.35 then
		Geo.light(candle, Color3.fromRGB(255, 190, 120), 1, 8)
		if rng:NextNumber() < 0.5 then
			candle:AddTag("Flicker")
		end
	end
	for k = 0, 3 do
		local ang = k * 90
		local seat = at(cf, 0, 0, 0, ang) * CFrame.new(0, 0, -3.1)
		local fallen = rng:NextNumber() < 0.12
		put(parent, "Chair", Vector3.new(1.6, 0.3, 1.6), seat * CFrame.new(0, 1.55, 0) * (if fallen then CFrame.Angles(math.rad(80), 0, 0) else CFrame.identity), pr(C.velvet, M.Fabric))
		put(parent, "ChairBack", Vector3.new(1.6, 2.2, 0.25), seat * CFrame.new(0, 2.7, -0.75) * (if fallen then CFrame.Angles(math.rad(80), 0, 0) else CFrame.identity), pr(C.woodDark, M.Wood))
		deco(parent, "Plate", Vector3.new(1, 0.06, 1), at(cf, 0, 2.93, 0, ang) * CFrame.new(0, 0, -1.4), pr(C.linen, M.SmoothPlastic))
	end
	return { (at(cf, 1, 3.7, 1)).Position }
end

local function roundTable(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	local top = Geo.cylinder(parent, "RoundCloth", (at(cf, 0, 1.45, 0)).Position, 2.6, 2.9, pr(C.linen, M.Fabric))
	local _ = top
	for k = 0, 5 do
		local ang = k * 60 + rng:NextNumber(-8, 8)
		local seat = at(cf, 0, 0, 0, ang) * CFrame.new(0, 0, -3.6)
		put(parent, "ChairSeat", Vector3.new(1.6, 0.3, 1.6), seat * CFrame.new(0, 1.55, 0), pr(C.gold, M.Metal))
		put(parent, "ChairBack", Vector3.new(1.6, 2.2, 0.25), seat * CFrame.new(0, 2.7, -0.75), pr(C.velvet, M.Fabric))
	end
	local candle = deco(parent, "Candelabra", Vector3.new(0.4, 1.6, 0.4), at(cf, 0, 3.7, 0), pr(C.gold, M.Metal))
	if rng:NextNumber() < 0.4 then
		Geo.light(candle, Color3.fromRGB(255, 190, 120), 1.1, 9)
	end
	return { (at(cf, 1.2, 3.7, 0.6)).Position }
end

local function screenDivider(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- paravent laqué : casse la ligne de vue
	for k = -1, 1 do
		put(parent, "ScreenPanel", Vector3.new(2, 6.5, 0.25), at(cf, k * 2, 3.25, 0, k * 18), pr(C.lacquer, M.SmoothPlastic))
		deco(parent, "ScreenGilt", Vector3.new(1.6, 0.15, 0.3), at(cf, k * 2, 5.6, 0, k * 18), pr(C.gold, M.Metal))
	end
	local _ = rng
	return {}
end

local function bathtub(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- baignoire creuse : fond, flancs, eau trouble ; le butin repose sur le porte-savon en laiton
	local tub = pr(C.linen, M.Marble)
	put(parent, "Bathtub", Vector3.new(3.2, 0.8, 6), at(cf, 0, 0.4, 0), tub)
	for _, x in { -1.425, 1.425 } do
		put(parent, "BathtubSide", Vector3.new(0.35, 1.4, 6), at(cf, x, 1.5, 0), tub)
	end
	for _, z in { -2.825, 2.825 } do
		put(parent, "BathtubEnd", Vector3.new(2.5, 1.4, 0.35), at(cf, 0, 1.5, z), tub)
	end
	deco(parent, "BathWater", Vector3.new(2.5, 0.1, 5.3), at(cf, 0, 1.75, 0), pr(Color3.fromRGB(80, 110, 100), M.Glass, { Transparency = 0.3 }))
	put(parent, "BathCaddy", Vector3.new(3.4, 0.12, 1), at(cf, 0, 2.26, 1.4), pr(C.brass, M.Metal))
	for _, z in { -2.6, 2.6 } do
		for _, x in { -1.4, 1.4 } do
			deco(parent, "TubFoot", Vector3.new(0.4, 0.3, 0.4), at(cf, x, 0.15, z), pr(C.brass, M.Metal))
		end
	end
	local _ = rng
	return { (at(cf, 0, 3.12, 1.4)).Position }
end

local function pipes(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	for k = 0, 2 do
		deco(parent, "WallPipe", Vector3.new(6, 0.5, 0.5), at(cf, 0, 7 + k * 1.1, 0.5), pr(if k == 1 then Color3.fromRGB(150, 60, 40) else C.steelDark, M.Metal))
	end
	put(parent, "Boiler", Vector3.new(3, 6, 2.6), at(cf, 1.2, 3, 0), pr(Color3.fromRGB(120, 116, 104), M.CorrodedMetal))
	local _ = rng
	return { (at(cf, -1.6, 0.8, -0.6)).Position }
end

---------------------------------------------------------------------------
-- Piscine : transats, parasols, chaise de maître-nageur, serviettes
---------------------------------------------------------------------------

local POOL_TEAL = Color3.fromRGB(40, 132, 128)
local PAINTED = Color3.fromRGB(226, 222, 208)

local function lounger(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- tête au dos (+Z), pieds devant : cadre de bois peint, coussin rayé, dossier relevé
	put(parent, "LoungerFrame", Vector3.new(2.4, 0.3, 6.2), at(cf, 0, 1.1, -0.1), pr(PAINTED, M.Wood))
	for _, x in { -1.05, 1.05 } do
		for _, z in { -2.9, 2.7 } do
			deco(parent, "LoungerLeg", Vector3.new(0.25, 0.95, 0.25), at(cf, x, 0.475, z), pr(PAINTED, M.Wood))
		end
	end
	local stripe = if rng:NextNumber() < 0.5 then POOL_TEAL else C.velvet
	for k = 0, 4 do
		deco(parent, "LoungerCushion", Vector3.new(2.2, 0.3, 0.84), at(cf, 0, 1.4, -2.9 + k * 0.86), pr(if k % 2 == 0 then stripe else C.linen, M.Fabric))
	end
	-- dossier incliné à 35° vers l'arrière
	local back = at(cf, 0, 2.1, 1.75) * CFrame.Angles(math.rad(-35), 0, 0)
	put(parent, "LoungerBack", Vector3.new(2.4, 0.25, 2.6), back, pr(PAINTED, M.Wood))
	for k = 0, 2 do
		deco(parent, "LoungerCushion", Vector3.new(2.2, 0.28, 0.84), back * CFrame.new(0, 0.26, -0.86 + k * 0.86), pr(if k % 2 == 0 then C.linen else stripe, M.Fabric))
	end
	return { (at(cf, 0, 2.35, -1.6)).Position }
end

local function parasol(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	Geo.cylinder(parent, "ParasolBase", (at(cf, 0, 0.2, 0)).Position, 0.8, 0.4, pr(C.marble, M.Concrete))
	put(parent, "ParasolPole", Vector3.new(0.22, 7.4, 0.22), at(cf, 0, 4.1, 0), pr(C.brass, M.Metal))
	local a = rng:NextNumber(0, 45)
	for k = 0, 7 do
		local panel = at(cf, 0, 7.6, 0, a + k * 45) * CFrame.Angles(math.rad(14), 0, 0) * CFrame.new(0, 0, -1.55)
		deco(parent, "ParasolPanel", Vector3.new(2.5, 0.08, 3.1), panel, pr(if k % 2 == 0 then POOL_TEAL else C.linen, M.Fabric))
	end
	Geo.ball(parent, "ParasolFinial", (at(cf, 0, 8, 0)).Position, 0.4, pr(C.gold, M.Metal, { CanCollide = false, CanQuery = false }))
	return {}
end

local function lifeguardChair(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	-- chaise haute de maître-nageur, face au bassin ; échelle à l'avant
	for _, x in { -1.3, 1.3 } do
		for _, z in { -1.2, 1.2 } do
			put(parent, "ChairPost", Vector3.new(0.3, 5.2, 0.3), at(cf, x, 2.6, z), pr(PAINTED, M.Wood))
		end
		put(parent, "ChairArm", Vector3.new(0.25, 0.25, 2.4), at(cf, x, 6.4, 0), pr(PAINTED, M.Wood))
		put(parent, "ChairArmPost", Vector3.new(0.25, 1.1, 0.25), at(cf, x, 5.9, -1.1), pr(PAINTED, M.Wood))
	end
	put(parent, "ChairSeat", Vector3.new(3, 0.3, 2.6), at(cf, 0, 5.35, 0), pr(PAINTED, M.Wood))
	put(parent, "ChairBack", Vector3.new(3, 2.4, 0.25), at(cf, 0, 6.7, 1.25), pr(PAINTED, M.Wood))
	for k = 1, 4 do
		deco(parent, "ChairRung", Vector3.new(2.6, 0.18, 0.3), at(cf, 0, k * 1.05, -1.2), pr(PAINTED, M.Wood))
	end
	-- bouée rouge et blanche accrochée au dossier
	local buoy = at(cf, 0, 6.5, 1.45) * CFrame.Angles(0, math.rad(90), 0)
	local ring = Geo.cylinder(parent, "Lifebuoy", buoy.Position, 0.95, 0.3, pr(Color3.fromRGB(196, 40, 36), M.SmoothPlastic, { CanCollide = false, CanQuery = false }))
	ring.CFrame = buoy -- axe du cylindre (X local) dans l'axe du dossier
	for k = 0, 3 do
		deco(parent, "LifebuoyBand", Vector3.new(0.34, 0.5, 0.42), buoy * CFrame.Angles(math.rad(k * 90 + 45), 0, 0) * CFrame.new(0, 0.68, 0), pr(C.linen, M.SmoothPlastic))
	end
	deco(parent, "LifebuoyHole", Vector3.new(0.36, 0.9, 0.9), buoy, pr(PAINTED, M.Wood))
	local _ = rng
	return { (at(cf, 0, 6.3, -0.2)).Position }
end

local function towelStack(parent: Instance, cf: CFrame, rng: Random): { Vector3 }
	put(parent, "TowelTable", Vector3.new(3.2, 0.2, 2), at(cf, 0, 2.6, 0), pr(C.wood, M.Wood))
	deco(parent, "TowelShelf", Vector3.new(3, 0.15, 1.8), at(cf, 0, 0.8, 0), pr(C.wood, M.Wood))
	for _, x in { -1.45, 1.45 } do
		for _, z in { -0.85, 0.85 } do
			put(parent, "TowelLeg", Vector3.new(0.2, 2.5, 0.2), at(cf, x, 1.25, z), pr(C.woodDark, M.Wood))
		end
	end
	local colors = { C.linen, POOL_TEAL, C.cream, Color3.fromRGB(200, 220, 214) }
	for k = 0, rng:NextInteger(3, 5) do
		deco(parent, "Towel", Vector3.new(1.5, 0.3, 1.2), at(cf, -0.7, 2.85 + k * 0.3, 0, rng:NextNumber(-6, 6)), pr(colors[k % 4 + 1], M.Fabric))
	end
	for k = 0, 2 do
		deco(parent, "Towel", Vector3.new(1.4, 0.3, 1.1), at(cf, -0.4, 1.03 + k * 0.3, 0, rng:NextNumber(-8, 8)), pr(colors[(k + 2) % 4 + 1], M.Fabric))
	end
	return { (at(cf, 0.85, 3.5, 0)).Position }
end

---------------------------------------------------------------------------
-- Registre
---------------------------------------------------------------------------

export type Item = { w: number, d: number, h: number, wall: boolean?, build: (Instance, CFrame, Random) -> { Vector3 } }

Furniture.ITEMS = {
	bed = { w = 6.4, d = 7.8, h = 4.8, wall = true, build = bed },
	nightstand = { w = 1.8, d = 1.6, h = 2, wall = true, build = nightstand },
	wardrobe = { w = 4.2, d = 2.2, h = 7.8, wall = true, build = wardrobe },
	desk = { w = 5, d = 4, h = 3.6, wall = true, build = desk },
	armchair = { w = 2.6, d = 2.6, h = 3, build = armchair },
	sofa = { w = 7, d = 2.8, h = 3.2, build = sofa },
	coffeeTable = { w = 4, d = 2.4, h = 1.6, build = coffeeTable },
	rug = { w = 8.6, d = 6.1, h = 0.1, build = rug },
	vanity = { w = 4, d = 1.6, h = 7, wall = true, build = vanity },
	suitcase = { w = 2.6, d = 1.2, h = 1.8, build = suitcase },
	bookshelf = { w = 5, d = 1.6, h = 8, wall = true, build = bookshelf },
	safe = { w = 2.4, d = 2.4, h = 3, wall = true, build = safe },
	counter = { w = 10.6, d = 2.9, h = 3.9, build = counter },
	piano = { w = 5, d = 9.6, h = 5, build = piano },
	plant = { w = 2.4, d = 2.4, h = 7, build = plant },
	luggageCart = { w = 3.8, d = 2.6, h = 6, build = luggageCart },
	luggagePile = { w = 4, d = 3, h = 3.4, build = luggagePile },
	cabinet = { w = 2, d = 2.2, h = 5, wall = true, build = cabinet },
	coatRack = { w = 5, d = 1.4, h = 6.2, wall = true, build = coatRack },
	displayCase = { w = 4, d = 2, h = 4.3, build = displayCase },
	pedestal = { w = 2.1, d = 2.1, h = 5.4, build = pedestal },
	painting = { w = 4.8, d = 0.8, h = 8, wall = true, build = paintingWall },
	shelves = { w = 6.2, d = 1.8, h = 7, wall = true, build = shelves },
	lockers = { w = 6, d = 1.6, h = 7, wall = true, build = lockers },
	bench = { w = 5, d = 1.6, h = 1.8, build = bench },
	massageTable = { w = 2.8, d = 6.4, h = 3, build = massageTable },
	steamBench = { w = 8, d = 2.4, h = 3.4, wall = true, build = steamBench },
	saunaBench = { w = 8, d = 3.2, h = 3.2, wall = true, build = saunaBench },
	stove = { w = 7.2, d = 3.6, h = 3.4, build = stove },
	workIsland = { w = 8, d = 3, h = 3.4, build = workIsland },
	sink = { w = 6, d = 2.4, h = 3.2, wall = true, build = sink },
	crates = { w = 5.4, d = 2.6, h = 5, build = crates },
	barrels = { w = 3.8, d = 1.9, h = 3.2, build = barrels },
	wineRack = { w = 6, d = 1.6, h = 7, wall = true, build = wineRack },
	machinery = { w = 6, d = 3, h = 6, build = machinery },
	electricPanel = { w = 4, d = 1.6, h = 7, wall = true, build = electricPanel },
	laundryCart = { w = 4.6, d = 2, h = 4, build = laundryCart },
	barberChair = { w = 2.4, d = 2.6, h = 4.6, build = barberChair },
	switchboard = { w = 6, d = 3.6, h = 6, wall = true, build = switchboard },
	tableSet = { w = 8.4, d = 8.4, h = 3.6, build = tableSet },
	roundTable = { w = 9, d = 9, h = 4.5, build = roundTable },
	screenDivider = { w = 6.4, d = 2, h = 6.5, build = screenDivider },
	bathtub = { w = 3.2, d = 6, h = 2.2, wall = true, build = bathtub },
	pipes = { w = 6, d = 2.6, h = 9.5, wall = true, build = pipes },
	lounger = { w = 2.4, d = 6.6, h = 2.8, build = lounger },
	parasol = { w = 2, d = 2, h = 8.2, build = parasol },
	lifeguardChair = { w = 3, d = 3, h = 8, build = lifeguardChair },
	towelStack = { w = 3.2, d = 2, h = 4.5, build = towelStack },
} :: { [string]: Item }

Furniture.fanMotif = fanMotif
Furniture.lamp = lamp

return Furniture
