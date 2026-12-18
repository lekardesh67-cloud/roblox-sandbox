--!strict
-- Lot 3 : le village tropical de Récup & Fils habillé (direction artistique validée).
-- Reprend exactement le plan du lot 1 (Layout) et remplace les volumes par le décor :
-- pavés et rose des vents, laverie, comptoir, quai et ponton avec rambardes, arche,
-- phare, palmiers, rochers, îlots, couronne Art déco et brume violette du palace.
-- Les éléments de vie du port viennent de l'ancien Port.rbxm (mêmes tags : PortLife et
-- PortMood les retrouvent) : cloche, plongeoir, point photo, tableaux, phare, bateau de Récup.
-- Dans Studio (copie fraîche, voir README) : require(HubTools.Village).build()

local ServerStorage = game:GetService("ServerStorage")

local Kit = require(script.Parent.Kit)
local L = require(script.Parent.Layout)
local Property = require(script.Parent.Property)

local Village = {}

local C = L.C
local D = L.Deck
local W = L.Water
local CREAM = C.Cream
local WOOD_DARK = Color3.fromRGB(112, 74, 46)
local INK = Color3.fromRGB(40, 32, 28)
local ROPE = Color3.fromRGB(214, 190, 140)
local STUCCO = Color3.fromRGB(250, 244, 230)
local PASTELS = {
	Color3.fromRGB(255, 205, 190), -- corail clair
	Color3.fromRGB(255, 226, 170), -- abricot
	Color3.fromRGB(190, 235, 220), -- menthe
	Color3.fromRGB(190, 220, 245), -- ciel
	Color3.fromRGB(250, 236, 200), -- vanille
	Color3.fromRGB(225, 205, 240), -- lilas
}

local rng = Random.new(1930)
local meshes: Folder? = nil
local oldPort: Model? = nil

---------------------------------------------------------------------------
-- Petits outils
---------------------------------------------------------------------------
local function flat(parent: Instance, name: string, r: { number }, top: number, color: Color3, mat: Enum.Material, props: Kit.Props?): Part
	local p: Kit.Props = { Color = color, Material = mat }
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	return Kit.slab(parent, name, r, top, 0.2, p)
end

-- Pièce plate et horizontale, orientée par lookAt (texte posé au sol, etc.)
local function sign(parent: Instance, name: string, size: Vector3, pos: Vector3, facing: Vector3, color: Color3, text: string?, textColor: Color3?, both: boolean?): Part
	local p = Kit.part(parent, name, size, CFrame.lookAt(pos, pos + facing), { Color = color, Material = Enum.Material.Wood })
	if text then
		Kit.text(p, text, textColor or CREAM, { PixelsPerStud = 40 })
		if both then
			Kit.text(p, text, textColor or CREAM, { Name = "LabelBack", Face = Enum.NormalId.Back, PixelsPerStud = 40 })
		end
	end
	return p
end

-- Copie d'un modèle de l'ancien port (ou d'un mesh généré), posée au sol en pos (bas du modèle
-- centré sur pos), tournée de yaw autour de la verticale
local function clone(src: Instance?, parent: Instance, pos: Vector3, yaw: number, scale: number?): Model?
	if not src or not src:IsA("Model") then
		return nil
	end
	local m = src:Clone()
	if scale then
		m:ScaleTo(m:GetScale() * scale)
	end
	local pivot = m:GetPivot()
	m:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, yaw, 0) * pivot.Rotation)
	local cf, size = m:GetBoundingBox()
	local bottom = cf.Position - Vector3.new(0, size.Y / 2, 0)
	m:PivotTo(m:GetPivot() + (pos - bottom))
	m.Parent = parent
	return m
end

local function mesh(name: string): Model?
	return meshes and meshes:FindFirstChild(name) :: Model?
end

local function palm(parent: Instance, pos: Vector3, scale: number?)
	local m = clone(mesh("Palm"), parent, pos, rng:NextNumber(0, math.pi * 2), scale or rng:NextNumber(1.1, 1.55))
	if m then
		-- Légère inclinaison, différente pour chaque palmier
		local tilt = CFrame.Angles(math.rad(rng:NextNumber(-7, 7)), 0, math.rad(rng:NextNumber(-7, 7)))
		local base = CFrame.new(pos)
		m:PivotTo(base * tilt * base:Inverse() * m:GetPivot())
		m:AddTag("Sway")
	end
end

local function bush(parent: Instance, pos: Vector3, scale: number?)
	clone(mesh("Hibiscus"), parent, pos, rng:NextNumber(0, math.pi * 2), scale or rng:NextNumber(0.5, 0.8))
end

local function rock(parent: Instance, pos: Vector3, scale: number?)
	clone(mesh("Rock"), parent, pos - Vector3.new(0, 0.6, 0), rng:NextNumber(0, math.pi * 2), scale or rng:NextNumber(0.6, 1.4))
end

-- Guirlande lumineuse entre deux points, avec flèche et ampoules (une lumière sur 6)
local function garland(parent: Instance, a: Vector3, b: Vector3, sag: number, spacing: number?, pennants: boolean?)
	local len = (b - a).Magnitude
	local n = math.max(2, math.floor(len / (spacing or 2.2)))
	local prev = a
	local colors = { C.Coral, C.Lagoon, C.Buoy, C.Brass, C.Green, C.Ocean }
	for k = 1, n do
		local t = k / n
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		Kit.beam(parent, "Wire", prev, p, 0.08, 0.08, { Color = INK, CanCollide = false, CastShadow = false, CanQuery = false })
		if k < n then
			if pennants then
				local dir = (b - a).Unit
				local flag = Kit.wedge(parent, "Pennant", Vector3.new(0.05, 1.1, 0.9), CFrame.lookAt(p, p + dir) * CFrame.new(0, -0.55, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), {
					Color = colors[(k % #colors) + 1],
					Material = Enum.Material.Fabric,
					CanCollide = false,
					CastShadow = false,
					CanQuery = false,
				})
				_ = flag
			else
				local bulb = Kit.ball(parent, "Bulb", p - Vector3.new(0, 0.2, 0), 0.32, { Color = Color3.fromRGB(255, 230, 170), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
				if k % 6 == 3 then
					local l = Instance.new("PointLight")
					l.Range = 9
					l.Brightness = 0.6
					l.Color = Color3.fromRGB(255, 214, 150)
					l.Shadows = false
					l.Parent = bulb
				end
			end
		end
		prev = p
	end
end

-- Pointe de la rose des vents (losange bicolore), à plat au sol
local function compassPoint(parent: Instance, center: Vector3, theta: number, len: number, w: number, a: Color3, b: Color3, y: number)
	local base = CFrame.new(center.X, y, center.Z) * CFrame.Angles(0, theta, 0)
	local rA = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 1, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1))
	local rB = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	Kit.wedge(parent, "CompassPoint", Vector3.new(0.06, w, len), base * CFrame.new(w / 2, 0, len / 2) * rA, { Color = a, Material = Enum.Material.Marble, CanCollide = false })
	Kit.wedge(parent, "CompassPoint", Vector3.new(0.06, w, len), base * CFrame.new(-w / 2, 0, len / 2) * rB, { Color = b, Material = Enum.Material.Marble, CanCollide = false })
end

-- Rambarde de corde entre des poteaux, avec mur invisible (on ne tombe pas à l'eau par erreur)
local function railing(parent: Instance, a: Vector3, b: Vector3, step: number?)
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / (step or 4)))
	for k = 0, n do
		local p = a:Lerp(b, k / n)
		Kit.post(parent, "RailPost", p, 2.6, 0.45, { Color = WOOD_DARK, Material = Enum.Material.Wood })
		Kit.ball(parent, "RailCap", p + Vector3.new(0, 2.7, 0), 0.5, { Color = WOOD_DARK, Material = Enum.Material.Wood, CanCollide = false })
	end
	for _, h in { 2.3, 1.3 } do
		Kit.beam(parent, "Rope", a + Vector3.new(0, h, 0), b + Vector3.new(0, h, 0), 0.16, 0.16, { Color = ROPE, Material = Enum.Material.Fabric, CanCollide = false, CastShadow = false })
	end
	local wall = Kit.beam(parent, "InvisibleWall", a + Vector3.new(0, 2.5, 0), b + Vector3.new(0, 2.5, 0), 0.6, 5, { Transparency = 1, CanQuery = false, CastShadow = false })
	_ = wall
end

local function bench(parent: Instance, pos: Vector3, facing: Vector3)
	local m = Kit.model(parent, "Bench")
	local cf = CFrame.lookAt(pos, pos + facing)
	for k = 0, 2 do
		Kit.part(m, "Slat", Vector3.new(5, 0.2, 0.42), cf * CFrame.new(0, 1.55, -0.5 + k * 0.5), { Color = C.Wood, Material = Enum.Material.Wood })
	end
	for k = 0, 1 do
		Kit.part(m, "BackSlat", Vector3.new(5, 0.4, 0.15), cf * CFrame.new(0, 2.2 + k * 0.6, 0.85) * CFrame.Angles(math.rad(-12), 0, 0), { Color = C.Wood, Material = Enum.Material.Wood })
	end
	for _, x in { -2.1, 2.1 } do
		Kit.part(m, "Leg", Vector3.new(0.3, 1.5, 1.6), cf * CFrame.new(x, 0.75, 0), { Color = C.Ocean, Material = Enum.Material.Metal })
		Kit.part(m, "BackLeg", Vector3.new(0.3, 1.8, 0.2), cf * CFrame.new(x, 2.4, 0.9), { Color = C.Ocean, Material = Enum.Material.Metal })
	end
end

local function planter(parent: Instance, pos: Vector3, d: number, withPalm: boolean?, palmScale: number?)
	Kit.post(parent, "Planter", pos, 1.2, d, { Color = Color3.fromRGB(236, 214, 176), Material = Enum.Material.Sandstone })
	Kit.post(parent, "PlanterRim", pos + Vector3.new(0, 1.2, 0), 0.25, d + 0.4, { Color = C.Coral, Material = Enum.Material.Sandstone, CanCollide = false })
	Kit.post(parent, "Soil", pos + Vector3.new(0, 1.2, 0), 0.08, d - 0.6, { Color = Color3.fromRGB(96, 70, 48), Material = Enum.Material.Ground, CanCollide = false })
	if withPalm then
		palm(parent, pos + Vector3.new(0, 1.25, 0), palmScale)
	else
		bush(parent, pos + Vector3.new(0, 1.25, 0), 0.6)
	end
end

local function crate(parent: Instance, pos: Vector3, s: number, yaw: number)
	local p = Kit.part(parent, "Crate", Vector3.new(s, s, s), CFrame.new(pos + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, yaw, 0), { Color = Color3.fromRGB(196, 150, 96), Material = Enum.Material.WoodPlanks })
	if s >= 2 then
		Kit.text(p, "R&F", Color3.fromRGB(120, 70, 40), { PixelsPerStud = 30 })
	end
	return p
end

local function barrel(parent: Instance, pos: Vector3)
	Kit.post(parent, "Barrel", pos, 2.4, 1.8, { Color = C.Wood, Material = Enum.Material.Wood })
	for _, h in { 0.4, 2 } do
		Kit.post(parent, "Hoop", pos + Vector3.new(0, h, 0), 0.15, 1.9, { Color = INK, Material = Enum.Material.Metal, CanCollide = false })
	end
end

local function lifebuoy(parent: Instance, cf: CFrame)
	-- Anneau orange (disque + trou couleur du support) et 4 bandes crème ; cf : axe X = normale
	Kit.cyl(parent, "Lifebuoy", 0.4, 2.2, cf, { Color = C.Buoy, CanCollide = false })
	Kit.cyl(parent, "LifebuoyHole", 0.44, 1.1, cf, { Color = C.Ocean, CanCollide = false })
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		Kit.part(parent, "LifebuoyBand", Vector3.new(0.46, 0.55, 0.4), cf * CFrame.new(0, math.cos(a) * 0.83, math.sin(a) * 0.83) * CFrame.Angles(-a, 0, 0), { Color = CREAM, CanCollide = false })
	end
end

local function buoy(parent: Instance, pos: Vector3)
	local m = Kit.model(parent, "Buoy")
	Kit.ball(m, "BuoyBody", pos, 2, { Color = C.Buoy, CanCollide = false })
	Kit.cyl(m, "BuoyBand", 0.5, 2.05, CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), { Color = CREAM, CanCollide = false })
	Kit.post(m, "BuoyMast", pos + Vector3.new(0, 0.8, 0), 2.2, 0.15, { Color = INK, CanCollide = false })
	Kit.part(m, "BuoyFlag", Vector3.new(0.05, 0.7, 1), CFrame.new(pos + Vector3.new(0, 2.6, 0.5)), { Color = C.Coral, CanCollide = false })
	m:AddTag("Bob")
end

local function rowboat(parent: Instance, pos: Vector3, yaw: number, color: Color3)
	local m = Kit.model(parent, "Rowboat")
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	Kit.part(m, "Hull", Vector3.new(3.2, 1.1, 6), cf * CFrame.new(0, 0.55, 0), { Color = color, Material = Enum.Material.WoodPlanks })
	Kit.wedge(m, "Bow", Vector3.new(3.2, 1.1, 1.8), cf * CFrame.new(0, 0.55, -3.9) * CFrame.Angles(0, math.rad(180), 0), { Color = color, Material = Enum.Material.WoodPlanks })
	Kit.part(m, "Inside", Vector3.new(2.6, 0.1, 5.4), cf * CFrame.new(0, 1.0, 0), { Color = C.Wood, Material = Enum.Material.WoodPlanks, CanCollide = false })
	Kit.part(m, "Gunwale", Vector3.new(3.3, 0.15, 6.1), cf * CFrame.new(0, 1.12, 0), { Color = CREAM, CanCollide = false })
	for _, z in { -1.4, 1.2 } do
		Kit.part(m, "Thwart", Vector3.new(2.8, 0.15, 0.6), cf * CFrame.new(0, 1.2, z), { Color = C.Wood, Material = Enum.Material.Wood, CanCollide = false })
	end
	Kit.part(m, "Oar", Vector3.new(0.15, 0.1, 5.5), cf * CFrame.new(0.9, 1.3, 0.2) * CFrame.Angles(0, math.rad(8), 0), { Color = C.Wood, Material = Enum.Material.Wood, CanCollide = false })
	return m
end

---------------------------------------------------------------------------
-- 1. Sol : fond marin, haut-fond découpé, terre, plages
---------------------------------------------------------------------------
local function ground(port: Model)
	local g = Kit.folder(port, "Ground")
	-- Fond marin : la mer prend sa couleur turquoise sur le sable clair, plus sombre au large
	Kit.box(g, "Seabed", Vector3.new(-420, -1, -620), Vector3.new(560, 0.4, -40), { Color = Color3.fromRGB(46, 128, 150), Material = Enum.Material.Sand })
	-- Au Nord (autour du palace) : même fond, visible au port seulement, sans collision (en
	-- expédition, la ville engloutie reste visible et accessible)
	Kit.box(g, "SeabedNorth", Vector3.new(-420, -1, -40), Vector3.new(560, 0.4, 420), { Color = Color3.fromRGB(46, 128, 150), Material = Enum.Material.Sand, CanCollide = false, CanQuery = false, Tags = { "PortOnly" } })
	-- Haut-fond aux bords irréguliers (disques de sable), on y marche dans l'eau peu profonde
	local land, beach = L.Land, L.Beach
	local function shoal(x: number, z: number, d: number)
		Kit.cyl(g, "Shoal", 1.2, d, CFrame.new(x, 1.0, z) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(236, 222, 180), Material = Enum.Material.Sand })
	end
	for x = beach[1] - 10, beach[3] + 10, 22 do
		shoal(x + rng:NextNumber(-6, 6), beach[2] - rng:NextNumber(4, 16), rng:NextNumber(34, 52))
	end
	for z = beach[2], beach[4] - 18, 22 do
		shoal(beach[1] - rng:NextNumber(2, 14), z + rng:NextNumber(-6, 6), rng:NextNumber(34, 50))
		shoal(beach[3] + rng:NextNumber(2, 14), z + rng:NextNumber(-6, 6), rng:NextNumber(34, 50))
	end
	-- Terre ferme
	Kit.slab(g, "Land", land, D, D, { Color = C.Sand, Material = Enum.Material.Sand })
	local slope = function(name: string, size: Vector3, cf: CFrame)
		Kit.wedge(g, name, size, cf, { Color = C.Sand, Material = Enum.Material.Sand })
	end
	slope("BeachS", Vector3.new(land[3] - land[1], D - 0.5, land[2] - beach[2]), CFrame.new((land[1] + land[3]) / 2, (D + 0.5) / 2, (land[2] + beach[2]) / 2))
	slope("BeachW", Vector3.new(land[4] - beach[2], D - 0.5, land[1] - beach[1]), CFrame.new((land[1] + beach[1]) / 2, (D + 0.5) / 2, (beach[2] + land[4]) / 2) * CFrame.Angles(0, math.rad(90), 0))
	slope("BeachE", Vector3.new(land[4] - beach[2], D - 0.5, beach[3] - land[3]), CFrame.new((land[3] + beach[3]) / 2, (D + 0.5) / 2, (beach[2] + land[4]) / 2) * CFrame.Angles(0, math.rad(-90), 0))
	-- Coins de plage arrondis (rochers et sable) pour casser les angles droits
	for _, c in { { beach[1], beach[2] }, { beach[3], beach[2] } } do
		Kit.cyl(g, "BeachCorner", 3, 40, CFrame.new(c[1] + (if c[1] < 0 then 18 else -18), 0.5, c[2] + 18) * CFrame.Angles(0, 0, math.rad(90)), { Color = C.Sand, Material = Enum.Material.Sand })
	end
end

---------------------------------------------------------------------------
-- 2. Circulation : pavés clairs, rose des vents, allées en bois, terrasse d'arrivée
---------------------------------------------------------------------------
local function paving(port: Model)
	local z = Kit.folder(port, "Zones")
	local pave = Color3.fromRGB(246, 236, 214)
	local street = Color3.fromRGB(234, 210, 168)
	-- Ruelles et allée Sud : pavés sable
	flat(z, "WestAlley", L.WestAlley, D + 0.12, street, Enum.Material.Cobblestone)
	flat(z, "EastAlley", L.EastAlley, D + 0.12, street, Enum.Material.Cobblestone)
	-- Coupée par la promenade (sinon deux dallages se superposent et scintillent)
	local sw = L.SouthWalk
	flat(z, "SouthWalk", { sw[1], sw[2], L.Promenade[1], sw[4] }, D + 0.12, street, Enum.Material.Cobblestone)
	flat(z, "SouthWalk", { L.Promenade[2], sw[2], sw[3], sw[4] }, D + 0.12, street, Enum.Material.Cobblestone)
	-- Allées extérieures : caillebotis en bois
	flat(z, "WestWalk", { L.WestWalk[1], L.SouthWalk[4], L.WestWalk[3], L.WestWalk[4] }, D + 0.12, C.Wood, Enum.Material.WoodPlanks)
	flat(z, "EastWalk", { L.EastWalk[1], L.SouthWalk[4], L.EastWalk[3], L.EastWalk[4] }, D + 0.12, C.Wood, Enum.Material.WoodPlanks)
	-- Services : dallage clair
	flat(z, "Services", L.Services, D + 0.06, Color3.fromRGB(240, 226, 196), Enum.Material.Pavement)
	-- Promenade centrale : pavés crème bordés de carreaux corail (axe apparition → navettes)
	local pr = L.Promenade
	flat(z, "PromenadeN", { pr[1], L.Plaza[4], pr[2], L.Quay[2] }, D + 0.16, pave, Enum.Material.Limestone)
	flat(z, "PromenadeS", { pr[1], L.Terrace[4], pr[2], L.Plaza[2] }, D + 0.16, pave, Enum.Material.Limestone)
	for _, x in { pr[1], pr[2] - 0.8 } do
		flat(z, "PromenadeBorder", { x, L.Plaza[4], x + 0.8, L.Quay[2] }, D + 0.22, C.Coral, Enum.Material.Brick)
		flat(z, "PromenadeBorder", { x, L.Terrace[4], x + 0.8, L.Plaza[2] }, D + 0.22, C.Coral, Enum.Material.Brick)
	end
	-- Place 40 × 40
	local pz = L.Plaza
	flat(z, "Plaza", pz, D + 0.1, pave, Enum.Material.Limestone)
	flat(z, "PlazaBorder", { pz[1], pz[2], pz[3], pz[2] + 0.8 }, D + 0.18, C.Lagoon, Enum.Material.Brick)
	flat(z, "PlazaBorder", { pz[1], pz[4] - 0.8, pz[3], pz[4] }, D + 0.18, C.Lagoon, Enum.Material.Brick)
	-- Rose des vents
	local center = Vector3.new((pz[1] + pz[3]) / 2, D, (pz[2] + pz[4]) / 2)
	local rose = Kit.folder(z, "CompassRose")
	-- Sprint 03A.1 : couches franchement étagées (6 centièmes de stud au moins entre deux faces,
	-- 2 centièmes avant : elles scintillaient en bougeant la caméra) et pointes Nord-Sud au-dessus
	-- des pointes Est-Ouest (elles se chevauchaient au même niveau près du centre)
	local function disc(name: string, top: number, diameter: number, color: Color3, mat: Enum.Material)
		Kit.cyl(rose, name, 0.2, diameter, CFrame.new(center.X, top - 0.1, center.Z) * CFrame.Angles(0, 0, math.rad(90)), { Color = color, Material = mat, CanCollide = false })
	end
	disc("CompassRing", D + 0.16, 25, C.Ocean, Enum.Material.Marble)
	disc("CompassDisc", D + 0.22, 23.6, CREAM, Enum.Material.Marble)
	disc("CompassInner", D + 0.28, 12, Color3.fromRGB(236, 246, 244), Enum.Material.Marble)
	for k = 0, 3 do
		compassPoint(rose, center, math.rad(45 + k * 90), 7.2, 2.2, C.Coral, C.Buoy, D + 0.32)
	end
	for k = 0, 3 do
		compassPoint(rose, center, math.rad(k * 90), 11, 3, C.Ocean, C.Lagoon, if k % 2 == 0 then D + 0.46 else D + 0.39)
	end
	-- Moyeu assez large pour couvrir le croisement des pointes
	disc("CompassHub", D + 0.56, 4.6, C.Brass, Enum.Material.Metal)
	disc("CompassHubCap", D + 0.64, 1.8, CREAM, Enum.Material.Marble)
	local nPlate = Kit.part(rose, "CompassN", Vector3.new(2.4, 0.05, 2.4), CFrame.new(center.X, D + 0.2, center.Z + 13.6), { Color = CREAM, Material = Enum.Material.Marble, CanCollide = false, Transparency = 1 })
	Kit.text(nPlate, "N", C.Ocean, { Face = Enum.NormalId.Top, PixelsPerStud = 40 })
	-- Terrasse d'arrivée surélevée et ses marches
	local t = L.Terrace
	Kit.slab(z, "Terrace", { t[1], t[2], t[3], t[4] - 4 }, D + L.TerraceRise, L.TerraceRise, { Color = pave, Material = Enum.Material.Limestone })
	Kit.slab(z, "TerraceEdge", { t[1], t[4] - 4.5, t[3], t[4] - 4 }, D + L.TerraceRise + 0.05, 0.3, { Color = C.Coral, Material = Enum.Material.Brick })
	for k = 1, 4 do
		local z0 = t[4] - 4 + (k - 1)
		Kit.slab(z, "Step", { L.Promenade[1], z0, L.Promenade[2], z0 + 1 }, D + L.TerraceRise * (5 - k) / 5, L.TerraceRise, { Color = pave, Material = Enum.Material.Limestone })
	end
	-- Balustrade de la terrasse, sauf côté marches
	for _, x in { t[1] + 0.4, t[3] - 0.4 } do
		for zz = t[2] + 2, t[4] - 6, 3 do
			Kit.post(z, "Baluster", Vector3.new(x, D + L.TerraceRise, zz), 1.6, 0.5, { Color = STUCCO, Material = Enum.Material.Plaster })
		end
		Kit.box(z, "BalustradeRail", Vector3.new(x - 0.4, D + L.TerraceRise + 1.6, t[2] + 1), Vector3.new(x + 0.4, D + L.TerraceRise + 1.9, t[4] - 5), { Color = STUCCO, Material = Enum.Material.Plaster })
	end
	Kit.box(z, "BalustradeRail", Vector3.new(t[1] + 1, D + L.TerraceRise + 1.6, t[2] + 0.6), Vector3.new(t[3] - 1, D + L.TerraceRise + 1.9, t[2] + 1.4), { Color = STUCCO, Material = Enum.Material.Plaster })
	for _, x in { t[1] + 4, t[3] - 4 } do
		planter(z, Vector3.new(x, D + L.TerraceRise, t[2] + 5), 4.5, true, 1.05)
	end
	-- Panneau de bienvenue, lisible depuis la caméra du menu et en se retournant
	-- (sur la plage, derrière la caméra du joueur à l'apparition)
	local beachY = D - 10 * (D - 0.5) / 36
	local w = sign(z, "WelcomeSign", Vector3.new(16, 3.2, 0.4), Vector3.new(L.CX, beachY + 6.2, t[2] - 10), Vector3.new(0, 0, -1), C.Ocean, "VILLAGE DE RÉCUP & FILS", CREAM, true)
	for _, x in { -7.2, 7.2 } do
		Kit.post(z, "WelcomePost", Vector3.new(L.CX + x, beachY - 1, t[2] - 10), 8.8, 0.5, { Color = C.Wood, Material = Enum.Material.Wood })
	end
	_ = w
end

---------------------------------------------------------------------------
-- 3. Place : palmiers en jardinières, bancs, réverbères, guirlandes, fanions, panneau
---------------------------------------------------------------------------
local function plaza(port: Model)
	local f = Kit.folder(port, "Plaza")
	local pz = L.Plaza
	local corners = { { pz[1] + 4, pz[2] + 4 }, { pz[3] - 4, pz[2] + 4 }, { pz[1] + 4, pz[4] - 4 }, { pz[3] - 4, pz[4] - 4 } }
	local decor = oldPort and oldPort:FindFirstChild("Decor")
	local lampSrc = decor and decor:FindFirstChild("Lamppost")
	local tops = {}
	for _, c in corners do
		planter(f, Vector3.new(c[1], D + 0.1, c[2]), 5.5, true)
		local lp = Vector3.new(c[1] + (if c[1] < L.CX then 3.6 else -3.6), D + 0.1, c[2] + (if c[2] < -194 then 3.6 else -3.6))
		local lamp = clone(lampSrc, f, lp, 0)
		local height = 14
		if lamp then
			local _, size = lamp:GetBoundingBox()
			height = size.Y
		end
		table.insert(tops, lp + Vector3.new(0, height - 1.6, 0))
	end
	-- Guirlandes : pourtour en fanions, diagonales en ampoules
	garland(f, tops[1], tops[2], 1.2, 2, true)
	garland(f, tops[3], tops[4], 1.2, 2, true)
	garland(f, tops[1], tops[3], 1.2, 2, true)
	garland(f, tops[2], tops[4], 1.2, 2, true)
	garland(f, tops[1], tops[4], 2.2)
	garland(f, tops[2], tops[3], 2.2)
	-- Bancs face au centre, de part et d'autre des entrées des ruelles
	for _, b in { { pz[1] + 2.5, pz[4] - 12 }, { pz[3] - 2.5, pz[4] - 12 }, { pz[1] + 2.5, pz[2] + 7 }, { pz[3] - 2.5, pz[2] + 7 } } do
		bench(f, Vector3.new(b[1], D + 0.1, b[2]), Vector3.new(L.CX - b[1], 0, 0).Unit)
	end
	-- Panneau directionnel à l'entrée Sud de la place (on arrive de la terrasse)
	local post = Vector3.new(L.CX - 6, D + 0.1, pz[2] + 5)
	Kit.post(f, "SignPost", post, 9.5, 0.5, { Color = C.Wood, Material = Enum.Material.Wood })
	Kit.ball(f, "SignPostCap", post + Vector3.new(0, 9.7, 0), 0.8, { Color = C.Brass, Material = Enum.Material.Metal })
	-- { texte vu du Sud, texte vu du Nord, couleur, hauteur, décalage en X, hauteur du panneau }.
	-- Attention : vu du Sud (regard vers le Nord), l'Est (+X, Perles) est à GAUCHE de l'écran.
	-- Sprint 03A.1 : chaque rue affiche les numéros de ses stands (ceux de Layout.plots, peints
	-- aussi sur le panneau de chaque propriété), pour que « Coquillages / Perles » parle enfin.
	local numbers: { [string]: { string } } = { ["Rue des Coquillages"] = {}, ["Rue des Perles"] = {} }
	for _, plot in L.plots() do
		table.insert(numbers[plot.street], tostring(plot.index))
	end
	local west = "Stands n° " .. table.concat(numbers["Rue des Coquillages"], " · ")
	local east = "Stands n° " .. table.concat(numbers["Rue des Perles"], " · ")
	local arrows = {
		{ "▲ NAVETTES", "▼ NAVETTES", C.Buoy, 9, -1, 1 },
		{ `RUE DES COQUILLAGES ▶\n{west}`, `◀ RUE DES COQUILLAGES\n{west}`, C.Coral, 7.45, -1, 1.7 },
		{ `◀ RUE DES PERLES\n{east}`, `RUE DES PERLES ▶\n{east}`, C.Lagoon, 5.55, 1, 1.7 },
		{ "▲ LAVERIE · COMPTOIR", "▼ LAVERIE · COMPTOIR", C.Ocean, 4.1, 1, 1 },
	}
	for _, a in arrows do
		local h = a[6] :: number
		local w = if h > 1 then 7 else 4.6
		local p = post + Vector3.new((a[5] :: number) * (w / 2 + 0.25), a[4] :: number, 0)
		local board = Kit.part(f, "Arrow", Vector3.new(w, h, 0.25), CFrame.lookAt(p, p + Vector3.new(0, 0, -1)), { Color = a[3] :: Color3, Material = Enum.Material.Wood })
		Kit.text(board, a[1] :: string, CREAM, { PixelsPerStud = 50 })
		Kit.text(board, a[2] :: string, CREAM, { Name = "LabelBack", Face = Enum.NormalId.Back, PixelsPerStud = 50 })
	end
	-- Tableaux de l'ancien port (contrats, classement) au Nord de la place, face au Sud
	local boards = oldPort and oldPort:FindFirstChild("Boards")
	if boards then
		for _, spec in { { "ContractsBoard", pz[1] + 4 }, { "Leaderboard", pz[3] - 4 } } do
			local src = boards:FindFirstChild(spec[1] :: string) :: Model?
			if src then
				local panel = src:FindFirstChild("BoardPanel") :: BasePart?
				local gui = panel and panel:FindFirstChildWhichIsA("SurfaceGui")
				local normal = if panel and gui then panel.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face)) else Vector3.new(0, 0, -1)
				-- Rotation qui amène la face écrite vers le Sud (-Z)
				local yaw = math.atan2(0, -1) - math.atan2(normal.X, normal.Z)
				clone(src, f, Vector3.new(spec[2] :: number, D, pz[4] + 7), yaw)
			end
		end
	end
end

---------------------------------------------------------------------------
-- 4. Laverie (ouverte sur la promenade) et Comptoir de Récup
---------------------------------------------------------------------------
local function tub(parent: Instance, pos: Vector3, tagged: boolean)
	local m = Kit.model(parent, "WashTub")
	Kit.post(m, "TubBody", pos, 2.4, 5, { Color = C.Wood, Material = Enum.Material.WoodPlanks, Tags = if tagged then { "CleaningStation" } else nil })
	for _, h in { 0.5, 1.9 } do
		Kit.post(m, "TubHoop", pos + Vector3.new(0, h, 0), 0.2, 5.12, { Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
	end
	local water = Kit.post(m, "TubWater", pos + Vector3.new(0, 1.95, 0), 0.12, 4.5, { Color = C.Lagoon, Material = Enum.Material.Glass, Transparency = 0.15, Reflectance = 0.2, CanCollide = false })
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(1.2, 2)
		Kit.ball(m, "Foam", pos + Vector3.new(math.cos(a) * r, 2.15, math.sin(a) * r), rng:NextNumber(0.5, 1.1), { Color = Color3.new(1, 1, 1), CanCollide = false, CastShadow = false })
	end
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Rate = 5
	bubbles.Lifetime = NumberRange.new(1.5, 2.5)
	bubbles.Speed = NumberRange.new(1, 2.2)
	bubbles.SpreadAngle = Vector2.new(25, 25)
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.55) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.85, 0.4), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255))
	bubbles.LightEmission = 0.3
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = water
	return m
end

local function cleaning(port: Model, f: Folder)
	local r = L.Cleaning -- { 20, -160, 50, -136 }, ouvert à l'Est
	local m = Kit.model(f, "Cleaning")
	flat(m, "LaundryFloor", r, D + 0.16, Color3.fromRGB(214, 238, 236), Enum.Material.Marble)
	local h = 11
	-- Mur du fond en carreaux lagon, murets latéraux bas
	Kit.box(m, "BackWall", Vector3.new(r[1], D, r[2] + 1), Vector3.new(r[1] + 0.8, D + h, r[4] - 1), { Color = C.Lagoon, Material = Enum.Material.Brick })
	for _, zz in { r[2] + 0.4, r[4] - 0.4 } do
		Kit.box(m, "SideWall", Vector3.new(r[1], D, zz - 0.4), Vector3.new(r[3] - 8, D + 3.2, zz + 0.4), { Color = STUCCO, Material = Enum.Material.Plaster })
	end
	-- Poteaux et toile rayée en pente vers la promenade
	for _, zz in { r[2] + 1, r[4] - 1 } do
		for _, xx in { r[1] + 1, r[3] - 1 } do
			Kit.post(m, "Pillar", Vector3.new(xx, D, zz), h, 1, { Color = STUCCO, Material = Enum.Material.Plaster })
		end
	end
	local stripes = 12
	local depth = r[4] - r[2]
	for k = 0, stripes - 1 do
		local z0 = r[2] + k * depth / stripes
		local col = if k % 2 == 0 then C.Lagoon else CREAM
		Kit.part(m, "Canopy", Vector3.new(r[3] - r[1] + 1.5, 0.2, depth / stripes), CFrame.new((r[1] + r[3]) / 2 + 0.5, D + h + 0.6, z0 + depth / stripes / 2) * CFrame.Angles(0, 0, math.rad(-5)), { Color = col, Material = Enum.Material.Fabric })
		Kit.cyl(m, "CanopyScallop", 0.15, depth / stripes * 0.95, CFrame.new(r[3] + 1.12, D + h - 1.1, z0 + depth / stripes / 2), { Color = col, Material = Enum.Material.Fabric, CanCollide = false })
	end
	-- Lambrequin qui cache le haut des festons, enseigne posée dessus
	Kit.box(m, "Valance", Vector3.new(r[3] + 1.2, D + h - 1.1, r[2] - 0.1), Vector3.new(r[3] + 1.45, D + h + 0.2, r[4] + 0.1), { Color = C.Lagoon, Material = Enum.Material.Fabric, CanCollide = false })
	local board = sign(m, "LaundrySign", Vector3.new(10, 2, 0.3), Vector3.new(r[3] + 1.6, D + h + 1.3, (r[2] + r[4]) / 2), Vector3.new(1, 0, 0), C.Ocean, "LAVERIE", CREAM)
	_ = board
	-- Trois bacs bien visibles depuis le point de retour ; le bac central porte la station
	local mid = (r[2] + r[4]) / 2
	for k, dz in { -7, 0, 7 } do
		tub(m, Vector3.new(r[3] - 5, D + 0.1, mid + dz), k == 2)
	end
	-- Robinets au mur, seaux, brosses, corde à linge
	for _, dz in { -7, 0, 7 } do
		Kit.box(m, "Pipe", Vector3.new(r[1] + 0.8, D + 4.2, mid + dz - 0.2), Vector3.new(r[3] - 6.5, D + 4.6, mid + dz + 0.2), { Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
		Kit.box(m, "Spout", Vector3.new(r[3] - 6.6, D + 3.2, mid + dz - 0.2), Vector3.new(r[3] - 6.2, D + 4.6, mid + dz + 0.2), { Color = C.Brass, Material = Enum.Material.Metal, CanCollide = false })
	end
	for _, p in { Vector3.new(r[1] + 3, D + 0.1, r[2] + 4), Vector3.new(r[1] + 4.4, D + 0.1, r[2] + 4.2) } do
		Kit.post(m, "Bucket", p, 1.2, 1.2, { Color = C.Coral, Material = Enum.Material.Metal })
	end
	local lineA, lineB = Vector3.new(r[1] + 2, D + 8.5, r[2] + 2), Vector3.new(r[1] + 2, D + 8.5, r[4] - 2)
	Kit.beam(m, "Clothesline", lineA, lineB, 0.06, 0.06, { Color = ROPE, CanCollide = false })
	for k = 1, 6 do
		local p = lineA:Lerp(lineB, k / 7)
		Kit.part(m, "Cloth", Vector3.new(0.05, 1.8, 1.6), CFrame.new(p - Vector3.new(0, 0.9, 0)), { Color = ({ C.Coral, C.Lagoon, CREAM, C.Buoy, C.Green, C.Brass })[k], Material = Enum.Material.Fabric, CanCollide = false })
	end
	_ = port
end

local function shop(port: Model, f: Folder)
	local r = L.Shop -- { 78, -160, 108, -136 }, façade à l'Ouest (x = 78)
	local m = Kit.model(f, "Shop")
	local h = 11
	local mid = (r[2] + r[4]) / 2
	local wall = Color3.fromRGB(255, 196, 160)
	flat(m, "ShopFloor", r, D + 0.16, C.Wood, Enum.Material.WoodPlanks)
	-- Murs Nord, Sud, Est en stuc abricot
	Kit.box(m, "WallE", Vector3.new(r[3] - 0.8, D, r[2]), Vector3.new(r[3], D + h, r[4]), { Color = wall, Material = Enum.Material.Plaster })
	for _, zz in { r[2], r[4] - 0.8 } do
		Kit.box(m, "WallSide", Vector3.new(r[1] + 0.8, D, zz), Vector3.new(r[3] - 0.8, D + h, zz + 0.8), { Color = wall, Material = Enum.Material.Plaster })
	end
	-- Façade : piliers, grande baie ouverte au centre (12 studs), linteau et enseigne
	local open0, open1 = mid - 6, mid + 6
	Kit.box(m, "FacadeS", Vector3.new(r[1], D, r[2]), Vector3.new(r[1] + 0.8, D + h, open0), { Color = wall, Material = Enum.Material.Plaster })
	Kit.box(m, "FacadeN", Vector3.new(r[1], D, open1), Vector3.new(r[1] + 0.8, D + h, r[4]), { Color = wall, Material = Enum.Material.Plaster })
	Kit.box(m, "Lintel", Vector3.new(r[1], D + 8, open0), Vector3.new(r[1] + 0.8, D + h, open1), { Color = wall, Material = Enum.Material.Plaster })
	for _, zz in { open0, open1 } do
		Kit.box(m, "Pilaster", Vector3.new(r[1] - 0.4, D, zz - 0.6), Vector3.new(r[1] + 0.2, D + h + 0.4, zz + 0.6), { Color = CREAM, Material = Enum.Material.Plaster })
	end
	Kit.box(m, "Cornice", Vector3.new(r[1] - 0.6, D + h, r[2] - 0.3), Vector3.new(r[3] + 0.3, D + h + 0.6, r[4] + 0.3), { Color = CREAM, Material = Enum.Material.Plaster })
	-- Toit à deux pentes, faîte Est-Ouest, en tôle bleu océan
	local roofH = 5
	local half = (r[4] - r[2]) / 2 + 0.6
	Kit.wedge(m, "Roof", Vector3.new(r[3] - r[1] + 1.2, roofH, half), CFrame.new((r[1] + r[3]) / 2, D + h + 0.6 + roofH / 2, mid - half / 2), { Color = C.Ocean, Material = Enum.Material.SmoothPlastic })
	Kit.wedge(m, "Roof", Vector3.new(r[3] - r[1] + 1.2, roofH, half), CFrame.new((r[1] + r[3]) / 2, D + h + 0.6 + roofH / 2, mid + half / 2) * CFrame.Angles(0, math.rad(180), 0), { Color = C.Ocean, Material = Enum.Material.SmoothPlastic })
	-- Enseignes
	sign(m, "ShopSign", Vector3.new(15, 2.6, 0.3), Vector3.new(r[1] - 0.6, D + h + 2.4, mid), Vector3.new(-1, 0, 0), C.Buoy, "COMPTOIR DE RÉCUP", CREAM)
	sign(m, "ShopSubSign", Vector3.new(11, 1.2, 0.2), Vector3.new(r[1] - 0.5, D + 9.4, mid), Vector3.new(-1, 0, 0), C.Ocean, "PLONGÉE · OUTILS · RÉPARATIONS", CREAM)
	-- Auvent rayé au-dessus de la baie
	for k = 0, 5 do
		local zz = open0 + k * 2 + 1
		Kit.part(m, "Awning", Vector3.new(3.4, 0.15, 2), CFrame.new(r[1] - 1.5, D + 7.6, zz) * CFrame.Angles(0, 0, math.rad(18)), { Color = if k % 2 == 0 then C.Buoy else CREAM, Material = Enum.Material.Fabric, CanCollide = false })
	end
	-- Comptoir (station du magasin) dans la baie
	local counter = Kit.box(m, "Counter", Vector3.new(r[1] + 2.2, D, open0 + 1.5), Vector3.new(r[1] + 3.8, D + 3.2, open1 - 1.5), { Color = C.Wood, Material = Enum.Material.WoodPlanks, Tags = { "ShopCounter" } })
	Kit.box(m, "CounterTop", Vector3.new(r[1] + 2, D + 3.2, open0 + 1.3), Vector3.new(r[1] + 4, D + 3.45, open1 - 1.3), { Color = C.Brass, Material = Enum.Material.Wood })
	_ = counter
	-- Étagères du fond : casques de scaphandre, bouteilles, palmes
	local back = r[3] - 2
	for k, y in { 2.4, 5.2 } do
		Kit.box(m, "Shelf", Vector3.new(back - 1, D + y - 0.2, open0 - 2), Vector3.new(back + 1, D + y, open1 + 2), { Color = C.Wood, Material = Enum.Material.Wood })
		_ = k
	end
	for k = 0, 3 do
		clone(mesh("DivingHelmet"), m, Vector3.new(back, D + 5.2, open0 + k * 4), math.rad(-90), 0.7)
	end
	for k = 0, 5 do
		local p = Vector3.new(back, D + 2.4, open0 - 1 + k * 2.6)
		Kit.post(m, "Tank", p, 2.2, 0.9, { Color = if k % 2 == 0 then Color3.fromRGB(255, 205, 60) else CREAM, Material = Enum.Material.Metal })
		Kit.post(m, "TankValve", p + Vector3.new(0, 2.2, 0), 0.4, 0.35, { Color = INK, Material = Enum.Material.Metal, CanCollide = false })
	end
	-- Devanture : grand casque sur socle, bouteilles, palmes, bouée, caisses
	local front = Vector3.new(r[1] - 3, D + 0.1, open1 + 3.5)
	Kit.post(m, "HelmetPlinth", front, 2.6, 2.2, { Color = CREAM, Material = Enum.Material.Marble })
	clone(mesh("DivingHelmet"), m, front + Vector3.new(0, 2.6, 0), math.rad(-90), 1.1)
	for k = 0, 1 do
		Kit.part(m, "Fin", Vector3.new(1.2, 0.15, 2.6), CFrame.new(r[1] - 2.2 + k * 1.4, D + 1.4, open0 - 2.2) * CFrame.Angles(math.rad(70), 0, 0), { Color = if k == 0 then C.Lagoon else C.Coral, Material = Enum.Material.Rubber, CanCollide = false })
	end
	lifebuoy(m, CFrame.new(r[1] - 0.55, D + 6, open0 - 3))
	crate(m, Vector3.new(r[1] - 3, D + 0.1, r[2] + 2.5), 2.4, 0.2)
	crate(m, Vector3.new(r[1] - 3.2, D + 2.5, r[2] + 2.6), 1.6, -0.3)
	barrel(m, Vector3.new(r[1] - 2.5, D + 0.1, r[4] - 2.5))
	_ = port
end

---------------------------------------------------------------------------
-- 5. Quai, ponton, arche, bouées, bateaux, phare
---------------------------------------------------------------------------
local function quay(port: Model, f: Folder)
	local q = Kit.model(f, "Quay")
	local qr = L.Quay
	flat(q, "QuayDeck", qr, D + 0.1, C.Wood, Enum.Material.WoodPlanks)
	Kit.box(q, "QuayEdge", Vector3.new(qr[1], 0, qr[4] - 0.6), Vector3.new(L.Pier[1], D + 0.3, qr[4] + 0.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Kit.box(q, "QuayEdge", Vector3.new(L.Pier[3], 0, qr[4] - 0.6), Vector3.new(qr[3], D + 0.3, qr[4] + 0.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	-- Pilotis sous le bord du quai
	for x = qr[1] + 2, qr[3] - 2, 8 do
		if x < L.Pier[1] - 1 or x > L.Pier[3] + 1 then
			Kit.post(q, "Piling", Vector3.new(x, 0, qr[4] + 0.6), D + 0.8, 1, { Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
	end
	-- Rambarde le long du quai, ouverte au ponton et au plongeoir (x = 0..8)
	local zr = qr[4] - 0.3
	railing(q, Vector3.new(qr[1] + 0.5, D, zr), Vector3.new(-0.5, D, zr))
	railing(q, Vector3.new(8.5, D, zr), Vector3.new(L.Pier[1] - 0.5, D, zr))
	railing(q, Vector3.new(L.Pier[3] + 0.5, D, zr), Vector3.new(qr[3] - 0.5, D, zr))
	-- Ponton principal : pilotis, rambardes, trouées des passerelles (navettes 1 à 3)
	local p = L.Pier
	-- Plancher du ponton (oublié au lot 3 : sans lui, on tombait à l'eau entre l'arche et les navettes)
	Kit.slab(q, "PierDeck", p, D + 0.1, D - 0.9, { Color = C.Wood, Material = Enum.Material.WoodPlanks })
	Kit.box(q, "PierEdge", Vector3.new(p[1] - 0.2, D - 1.2, p[4] - 0.4), Vector3.new(p[3] + 0.2, D + 0.15, p[4] + 0.2), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	for zz = p[2] + 3, p[4], 7 do
		for _, xx in { p[1] + 0.4, p[3] - 0.4 } do
			Kit.post(q, "PierPiling", Vector3.new(xx, 0, zz), D + 1.4, 1.1, { Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
	end
	for _, xx in { p[1] + 0.3, p[3] - 0.3 } do
		railing(q, Vector3.new(xx, D, p[2] + 0.5), Vector3.new(xx, D, -115.5), 3.5)
		railing(q, Vector3.new(xx, D, -108.5), Vector3.new(xx, D, p[4] - 0.5), 3.3)
	end
	railing(q, Vector3.new(p[1] + 0.3, D, p[4] - 0.3), Vector3.new(60.6, D, p[4] - 0.3), 2.3)
	railing(q, Vector3.new(67.4, D, p[4] - 0.3), Vector3.new(p[3] - 0.3, D, p[4] - 0.3), 2.3)
	-- Bittes d'amarrage, cordages, caisses, tonneaux
	for x = qr[1] + 6, qr[3] - 6, 18 do
		if x < L.Pier[1] - 3 or x > L.Pier[3] + 3 then
			Kit.post(q, "Bollard", Vector3.new(x, D + 0.1, qr[4] - 1.6), 1.4, 1.1, { Color = INK, Material = Enum.Material.Metal })
			Kit.post(q, "BollardCap", Vector3.new(x, D + 1.5, qr[4] - 1.6), 0.3, 1.5, { Color = INK, Material = Enum.Material.Metal })
			Kit.post(q, "RopeCoil", Vector3.new(x + 1.6, D + 0.1, qr[4] - 2.8), 0.4, 1.6, { Color = ROPE, Material = Enum.Material.Fabric, CanCollide = false })
		end
	end
	for _, c in { { -40, 0.3 }, { 18, -0.2 }, { 120, 0.5 }, { 150, -0.4 } } do
		crate(q, Vector3.new(c[1], D + 0.1, qr[2] + 2), 2.4, c[2])
		crate(q, Vector3.new(c[1] + 2.6, D + 0.1, qr[2] + 2.2), 2, -c[2])
		crate(q, Vector3.new(c[1] + 1.2, D + 2.5, qr[2] + 2.1), 1.8, c[2] * 2)
		barrel(q, Vector3.new(c[1] + 5.4, D + 0.1, qr[2] + 2))
	end
	-- Réverbères le long du quai
	local lampSrc = oldPort and oldPort:FindFirstChild("Decor") and (oldPort :: any).Decor:FindFirstChild("Lamppost")
	for _, x in { -30, 26, 102, 150 } do
		clone(lampSrc, q, Vector3.new(x, D + 0.1, qr[2] + 1.5), 0)
	end

	-- Arche RÉCUP & FILS à l'entrée du ponton : piliers Art déco, linteau à gradins, ampoules.
	-- Sprint 03A.1 : les piliers sont sortis du quai (ils coupaient la circulation le long de
	-- l'eau, x = 54 et 74) ; ils se dressent dans l'eau de part et d'autre du ponton.
	local a = Kit.model(f, "Arch")
	local az0, az1 = -125.6, -122.4 -- profondeur des piliers (le quai s'arrête à z = -126)
	for _, x in { 55.4, 72.6 } do
		Kit.box(a, "ArchPillar", Vector3.new(x - 1.5, 0, az0), Vector3.new(x + 1.5, D + 17, az1), { Color = C.Ocean, Material = Enum.Material.Plaster })
		Kit.box(a, "ArchBase", Vector3.new(x - 2, 0, az0 - 0.4), Vector3.new(x + 2, D + 2, az1 + 0.4), { Color = CREAM, Material = Enum.Material.Plaster })
		for _, y in { 6, 10, 14 } do
			Kit.box(a, "ArchBand", Vector3.new(x - 1.6, D + y, az0 - 0.1), Vector3.new(x + 1.6, D + y + 0.5, az1 + 0.1), { Color = C.Brass, Material = Enum.Material.Metal })
		end
		lifebuoy(a, CFrame.new(x, D + 4, az0 - 0.3) * CFrame.Angles(0, math.rad(90), 0))
		lifebuoy(a, CFrame.new(x, D + 4, az1 + 0.3) * CFrame.Angles(0, math.rad(90), 0))
	end
	local lintel = Kit.box(a, "ArchLintel", Vector3.new(53.4, D + 17, az0 - 0.4), Vector3.new(74.6, D + 21, az1 + 0.4), { Color = CREAM, Material = Enum.Material.Plaster })
	Kit.box(a, "ArchCrest", Vector3.new(58, D + 21, az0), Vector3.new(70, D + 22.6, az1), { Color = C.Ocean, Material = Enum.Material.Plaster })
	Kit.box(a, "ArchCrestTop", Vector3.new(61.5, D + 22.6, az0 + 0.4), Vector3.new(66.5, D + 23.8, az1 - 0.4), { Color = C.Brass, Material = Enum.Material.Metal })
	Kit.text(lintel, "RÉCUP & FILS", C.Ocean, { Face = Enum.NormalId.Front, PixelsPerStud = 30 })
	Kit.text(lintel, "RÉCUP & FILS", C.Ocean, { Name = "LabelBack", Face = Enum.NormalId.Back, PixelsPerStud = 30 })
	for k = 0, 13 do
		for _, zz in { az0 - 0.6, az1 + 0.6 } do
			Kit.ball(a, "ArchBulb", Vector3.new(54.2 + k * 1.507, D + 16.7, zz), 0.36, { Color = Color3.fromRGB(255, 232, 170), Material = Enum.Material.Neon, CanCollide = false, Tags = { "Marquee" }, Attrs = { Phase = k % 2 } })
		end
	end
	local pierSign = sign(a, "PierSign", Vector3.new(9, 1.4, 0.25), Vector3.new(64, D + 15.2, az0 - 0.4), Vector3.new(0, 0, -1), C.Buoy, "NAVETTES POUR LE PALACE", CREAM)
	_ = pierSign

	-- Bouées et barques décoratives (hors des trajectoires des navettes)
	local deco = Kit.folder(f, "Harbour")
	for _, b in { { 22, -108 }, { 100, -106 }, { 34, -88 }, { 94, -84 }, { -20, -112 }, { 140, -110 } } do
		buoy(deco, Vector3.new(b[1], W + 0.4, b[2]))
	end
	rowboat(deco, Vector3.new(-60, 1.7, -268), math.rad(30), C.Buoy)
	rowboat(deco, Vector3.new(196, 1.7, -250), math.rad(-60), C.Lagoon)
	rowboat(deco, Vector3.new(30, W - 0.6, -121), math.rad(90), C.Coral)
	-- Bateau de Récup (ancien port) amarré le long du quai Est
	local returnBoat = oldPort and oldPort:FindFirstChild("ReturnBoat")
	local boat = returnBoat and returnBoat:FindFirstChild("RecupBoat")
	if boat then
		-- Son pivot est à la ligne de flottaison : on le garde à la hauteur de la mer
		local b = boat:Clone()
		b:PivotTo(CFrame.new(124, W, -117) * CFrame.Angles(0, math.rad(90), 0) * b:GetPivot().Rotation)
		b.Parent = deco
	end

	-- Phare de l'ancien port, sur un éperon rocheux au bout du quai Est
	local lh = oldPort and oldPort:FindFirstChild("Shop") and (oldPort :: any).Shop:FindFirstChild("Lighthouse")
	local spot = Vector3.new(194, D, -128)
	Kit.cyl(f, "Promontory", D + 1, 16, CFrame.new(spot.X, (D + 1) / 2, spot.Z) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(150, 140, 128), Material = Enum.Material.Rock })
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2
		rock(f, spot + Vector3.new(math.cos(ang) * 8.5, -D + 2, math.sin(ang) * 8.5), rng:NextNumber(1.2, 1.8))
	end
	Kit.box(f, "PromontoryPath", Vector3.new(176, D - 0.4, -131), Vector3.new(187, D + 0.1, -127), { Color = C.Wood, Material = Enum.Material.WoodPlanks })
	if lh then
		local m = lh:Clone()
		local minY = math.huge
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.Size.Z < 30 then
				-- Demi-hauteur réelle d'une pièce tournée (cylindres couchés sur X)
				local r = d.CFrame
				local half = math.abs(r.RightVector.Y) * d.Size.X / 2 + math.abs(r.UpVector.Y) * d.Size.Y / 2 + math.abs(r.LookVector.Y) * d.Size.Z / 2
				minY = math.min(minY, d.Position.Y - half)
			end
		end
		local center = (m:FindFirstChild("TowerBand") :: BasePart?)
		local cx = if center then center.Position else m:GetPivot().Position
		m:PivotTo(m:GetPivot() + Vector3.new(spot.X - cx.X, spot.Y + 1 - minY, spot.Z - cx.Z))
		m.Parent = f
	end
end

---------------------------------------------------------------------------
-- 6. Vie du port (ancien Port.rbxm) : cloche, plongeoir, point photo
---------------------------------------------------------------------------
local function portLife(f: Folder)
	local fun = oldPort and oldPort:FindFirstChild("Fun")
	if not fun then
		return
	end
	local life = Kit.model(f, "Fun")
	-- Cloche : sur un duc-d'albe (îlot de pieux) dans l'eau, juste à l'Est de l'arche.
	-- Sprint 03A.1 : elle était sur le quai derrière le mur Nord de la boutique (x = 96), invisible
	-- depuis la place. Ici on la voit en remontant la promenade, la caméra a toute la mer pour
	-- tourner, elle ne gêne pas la circulation du quai et le prompt (9 studs) se déclenche depuis
	-- le garde-corps.
	local bell = fun:FindFirstChild("PortBell")
	if bell then
		local bx, bz = 81, -122.6
		local dolphin = Kit.model(life, "BellDolphin")
		Kit.box(dolphin, "DolphinDeck", Vector3.new(bx - 3, D - 0.4, bz - 2.8), Vector3.new(bx + 3, D, bz + 2.8), { Color = C.Wood, Material = Enum.Material.WoodPlanks })
		for _, c in { { -2.5, -2.3 }, { 2.5, -2.3 }, { -2.5, 2.3 }, { 2.5, 2.3 } } do
			Kit.post(dolphin, "DolphinPile", Vector3.new(bx + c[1], -2, bz + c[2]), D + 2.6, 0.9, { Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
		local m = bell:Clone()
		m:PivotTo(m:GetPivot() + Vector3.new(bx - 118, 0, bz + 122))
		m.Parent = life
	end
	-- Point photo : quai Ouest, l'hôtel en fond ; la caméra se place au Sud du joueur
	local photo = fun:FindFirstChild("PhotoSpot")
	if photo then
		local m = photo:Clone()
		local delta = Vector3.new(-20 - 97, 0, -129 + 121.8)
		m:PivotTo(m:GetPivot() + delta)
		-- Marque au sol posée au-dessus du quai (elle était 4 centièmes dessous et scintillait)
		local mark = m:FindFirstChild("PhotoMark", true)
		if mark and mark:IsA("BasePart") then
			mark.Position += Vector3.new(0, 0.12, 0)
		end
		local stand = m:FindFirstChild("PhotoStand", true) :: BasePart?
		if stand then
			stand:SetAttribute("CameraFrom", stand.Position + Vector3.new(0, 2.5, -12.2))
		end
		m.Parent = life
	end
	-- Plongeoir : petit ponton au bout du quai Ouest (x = 4), retour sur le quai
	local board, pier = fun:FindFirstChild("DiveBoard"), oldPort and oldPort:FindFirstChild("DivePier")
	local delta = Vector3.new(4 - 112, 0, -10)
	if pier then
		local m = pier:Clone()
		m:PivotTo(m:GetPivot() + delta)
		m.Parent = life
	end
	if board then
		local m = board:Clone()
		m:PivotTo(m:GetPivot() + delta)
		local ret = m:FindFirstChild("DiveReturn") :: BasePart?
		if ret then
			ret.Position = Vector3.new(4, D + 3, -131)
		end
		m.Parent = life
	end
end

---------------------------------------------------------------------------
-- 7. Le palace vu du port (sprint 03A.1) : façade lointaine, port seulement
---------------------------------------------------------------------------
-- Le vrai hôtel (place de test) et sa façade (lieu du port) sont trop proches et trop plats
-- vus du quai : au port, chaque client les masque (PortMood) et montre ce palace Art déco
-- trois fois plus loin, plus haut, à gradins, au pied noyé dans une brume sombre, sous un
-- nuage d'orage localisé traversé d'éclairs. L'hôtel jouable ne bouge pas.
-- Pièces taguées PortOnly (masquées en expédition), sans collision ni ombre.
local PALACE_Z = 300 -- façade Sud du corps central (le quai est à z -126)
local function palace(port: Model)
	local f = Kit.model(port, "DistantPalace")
	f:SetAttribute("PortOnly", true)
	local cx = L.CX
	local base = W - 1
	local ivory = Color3.fromRGB(214, 200, 206) -- ivoire passé, teinté de lilas
	local shade = Color3.fromRGB(150, 128, 152)
	local glass = Color3.fromRGB(26, 18, 40)
	local gold = C.Brass
	local storm = Color3.fromRGB(42, 34, 56)
	local function opts(color: Color3, mat: Enum.Material?, tags: { string }?): Kit.Props
		local t = { "PortOnly" }
		for _, x in tags or {} do
			table.insert(t, x)
		end
		return { Color = color, Material = mat or Enum.Material.Concrete, CanCollide = false, CanQuery = false, CastShadow = false, Tags = t }
	end
	local function box(name: string, a: Vector3, b: Vector3, color: Color3, mat: Enum.Material?, tags: { string }?): Part
		return Kit.box(f, name, a, b, opts(color, mat, tags))
	end
	local lit = Random.new(1931)
	-- Façade Sud d'un volume : piliers saillants (relief Art déco), baies sombres, quelques
	-- fenêtres allumées qui grésillent (tag Flicker, comme l'hôtel en expédition)
	local function facade(x0: number, x1: number, y0: number, y1: number, zf: number, bay: number, floor: number)
		local n = math.max(1, math.floor((x1 - x0) / bay))
		local step = (x1 - x0) / n
		for k = 0, n do
			local x = x0 + k * step
			box("Pier", Vector3.new(x - 0.9, y0, zf - 1.6), Vector3.new(x + 0.9, y1 + 1.5, zf + 0.5), ivory)
		end
		-- Un cordon par étage, puis une fenêtre percée par travée et par étage : on lit un hôtel
		-- (mur clair, fenêtres sombres), pas une tour de verre
		for y = y0 + floor, y1 - 1, floor do
			box("FloorBand", Vector3.new(x0, y - 0.4, zf - 0.5), Vector3.new(x1, y + 0.2, zf + 0.2), shade)
		end
		for k = 0, n - 1 do
			local xa, xb = x0 + k * step + 2, x0 + (k + 1) * step - 2
			for y = y0 + 1.6, y1 - floor * 0.7, floor do
				local a, b = Vector3.new(xa, y, zf - 0.3), Vector3.new(xb, y + floor * 0.58, zf + 0.1)
				if lit:NextNumber() < 0.22 then
					local w = box("PalaceWindow", a, b, C.Buoy:Lerp(Color3.fromRGB(255, 210, 140), lit:NextNumber()), Enum.Material.Neon, { "Flicker" })
					w:SetAttribute("FarFlicker", true)
				else
					box("PalaceGlass", a, b, glass, Enum.Material.Glass)
				end
			end
		end
	end
	-- Socle rocheux noyé et terrasse d'eau sombre
	box("PalaceRock", Vector3.new(cx - 120, -8, PALACE_Z - 18), Vector3.new(cx + 120, base + 3, PALACE_Z + 70), Color3.fromRGB(58, 50, 66), Enum.Material.Slate)
	box("PalaceQuay", Vector3.new(cx - 46, base + 3, PALACE_Z - 12), Vector3.new(cx + 46, base + 4, PALACE_Z), shade, Enum.Material.Concrete)
	-- Ailes en retrait, puis corps central et gradins Art déco
	local wingTop = base + 4 + 62
	for _, side in { -1, 1 } do
		local xa = cx + side * 42
		local xb = cx + side * 104
		local lo, hi = math.min(xa, xb), math.max(xa, xb)
		box("Wing", Vector3.new(lo, base + 4, PALACE_Z + 8), Vector3.new(hi, wingTop, PALACE_Z + 44), shade)
		facade(lo + 2, hi - 2, base + 6, wingTop - 4, PALACE_Z + 8, 8, 8)
		box("WingCornice", Vector3.new(lo - 1, wingTop - 1, PALACE_Z + 6.5), Vector3.new(hi + 1, wingTop + 1.2, PALACE_Z + 45), gold, Enum.Material.Metal)
		-- Tour d'angle à gradins au bout de l'aile
		local tx = cx + side * 98
		local ty = wingTop
		for _, w in { 16, 12, 8 } do
			box("CornerTower", Vector3.new(tx - w / 2, ty, PALACE_Z + 10), Vector3.new(tx + w / 2, ty + 12, PALACE_Z + 10 + w), ivory)
			box("CornerBand", Vector3.new(tx - w / 2 - 0.3, ty + 10.6, PALACE_Z + 9.6), Vector3.new(tx + w / 2 + 0.3, ty + 11.6, PALACE_Z + 10.6 + w), gold, Enum.Material.Metal)
			ty += 12
		end
		box("CornerFinial", Vector3.new(tx - 0.8, ty, PALACE_Z + 13), Vector3.new(tx + 0.8, ty + 16, PALACE_Z + 14.6), gold, Enum.Material.Metal)
	end
	local bodyTop = base + 4 + 86
	box("Body", Vector3.new(cx - 42, base + 4, PALACE_Z), Vector3.new(cx + 42, bodyTop, PALACE_Z + 46), ivory)
	facade(cx - 40, cx + 40, base + 14, bodyTop - 4, PALACE_Z, 8, 8)
	-- Porche monumental et marches
	box("Porch", Vector3.new(cx - 12, base + 4, PALACE_Z - 6), Vector3.new(cx + 12, base + 22, PALACE_Z), shade)
	box("PorchDoor", Vector3.new(cx - 6, base + 4, PALACE_Z - 6.4), Vector3.new(cx + 6, base + 17, PALACE_Z - 5.8), Color3.fromRGB(18, 10, 22), Enum.Material.SmoothPlastic)
	box("PorchCrest", Vector3.new(cx - 13, base + 22, PALACE_Z - 7), Vector3.new(cx + 13, base + 24, PALACE_Z), gold, Enum.Material.Metal)
	-- Enseigne
	local sign = box("PalaceSign", Vector3.new(cx - 30, bodyTop - 16, PALACE_Z - 2.2), Vector3.new(cx + 30, bodyTop - 8, PALACE_Z - 1.6), Color3.fromRGB(30, 20, 40), Enum.Material.SmoothPlastic)
	local g = Kit.text(sign, "GRAND HÔTEL MARÉE", Color3.fromRGB(255, 90, 120), { PixelsPerStud = 8, MaxDistance = 2000 })
	g.LightInfluence = 0
	-- Gradins du sommet, de plus en plus en retrait
	local y = bodyTop
	for i, s in { { 66, 20, 4 }, { 46, 16, 8 }, { 28, 14, 12 }, { 14, 10, 15 } } do
		local w, h, back = s[1], s[2], s[3]
		box("Setback", Vector3.new(cx - w / 2, y, PALACE_Z + back), Vector3.new(cx + w / 2, y + h, PALACE_Z + 40 - back), if i % 2 == 0 then ivory else shade)
		box("SetbackBand", Vector3.new(cx - w / 2 - 0.4, y + h - 1.2, PALACE_Z + back - 0.4), Vector3.new(cx + w / 2 + 0.4, y + h, PALACE_Z + 40.4 - back), gold, Enum.Material.Metal)
		-- Nervures verticales sur la face Sud de chaque gradin
		for xx = cx - w / 2 + 3, cx + w / 2 - 3, 6 do
			box("SetbackFin", Vector3.new(xx - 0.6, y + 1, PALACE_Z + back - 1), Vector3.new(xx + 0.6, y + h - 1.5, PALACE_Z + back), Color3.fromRGB(80, 56, 100))
		end
		y += h
	end
	-- Soleil Art déco éteint sur le premier gradin, flèche et feu rouge
	local sunC = Vector3.new(cx, bodyTop + 8, PALACE_Z + 3.4)
	for k = 0, 12 do
		local ang = math.rad(-90 + k * 15)
		local len = if k % 2 == 0 then 14 else 9
		local dir = Vector3.new(math.sin(ang), math.cos(ang), 0)
		Kit.part(f, "SunRay", Vector3.new(1.2, len, 0.4), CFrame.new(sunC + dir * (len / 2 + 3)) * CFrame.Angles(0, 0, -ang), opts(gold, Enum.Material.Metal))
	end
	box("Spire", Vector3.new(cx - 1.4, y, PALACE_Z + 18.6), Vector3.new(cx + 1.4, y + 34, PALACE_Z + 21.4), gold, Enum.Material.Metal)
	local beacon = box("SpireLight", Vector3.new(cx - 1.8, y + 34, PALACE_Z + 18.2), Vector3.new(cx + 1.8, y + 37, PALACE_Z + 21.8), Color3.fromRGB(255, 50, 80), Enum.Material.Neon)
	local bl = Instance.new("PointLight")
	bl.Color = Color3.fromRGB(255, 60, 100)
	bl.Range = 40
	bl.Brightness = 2
	bl.Parent = beacon
	local top = y + 37

	-- Brume sombre et violette au pied (émetteurs larges et lents)
	local mist = Kit.folder(f, "Mist")
	for k = -3, 3 do
		local p = Vector3.new(cx + k * 34, W + 4, PALACE_Z - 22 + math.abs(k) * 4)
		local e = Kit.part(mist, "MistSource", Vector3.new(36, 2, 14), CFrame.new(p), { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Tags = { "PortOnly" } })
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Mist"
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pe.Rate = 1.4
		pe.Lifetime = NumberRange.new(12, 18)
		pe.Speed = NumberRange.new(0.5, 1.4)
		pe.SpreadAngle = Vector2.new(70, 15)
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-6, 6)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 22), NumberSequenceKeypoint.new(1, 44) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.55), NumberSequenceKeypoint.new(0.75, 0.65), NumberSequenceKeypoint.new(1, 1) })
		pe.Color = ColorSequence.new(Color3.fromRGB(92, 52, 128), Color3.fromRGB(40, 24, 62))
		pe.LightEmission = 0.1
		pe.LightInfluence = 0.3
		pe.Acceleration = Vector3.new(0, 0.12, 0)
		pe.Parent = e
		if k % 2 == 0 then
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(130, 70, 190)
			pl.Range = 50
			pl.Brightness = 1.2
			pl.Shadows = false
			pl.Parent = e
		end
	end

	-- Nuage d'orage localisé : galette aplatie et bosselée (ellipsoïdes écrasés, le dessous plus
	-- sombre et plat, le dessus plus clair), bords adoucis par de la fumée
	local cloud = Kit.folder(f, "StormCloud")
	local cy = top + 26
	local crng = Random.new(77)
	local function puff(name: string, center: Vector3, scale: Vector3, color: Color3, transparency: number)
		local p = Kit.part(cloud, name, Vector3.new(1, 1, 1), CFrame.new(center), opts(color, Enum.Material.SmoothPlastic))
		p.Transparency = transparency
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = scale
		mesh.Parent = p
	end
	-- Base : large et plate, presque noire
	puff("CloudBase", Vector3.new(cx, cy - 12, PALACE_Z + 26), Vector3.new(130, 12, 76), Color3.fromRGB(30, 26, 40), 0)
	-- Bosses : un anneau bas qui casse le contour, puis le dôme, plus clair vers le haut
	for k = 1, 22 do
		local a = (k / 22) * math.pi * 2 + crng:NextNumber(-0.15, 0.15)
		local ring = k % 2 == 0
		local r = if ring then crng:NextNumber(0.75, 1) else crng:NextNumber(0, 0.6)
		local p = Vector3.new(cx + math.cos(a) * r * 80, cy - 12 + (if ring then crng:NextNumber(0, 6) else crng:NextNumber(6, 18)), PALACE_Z + 26 + math.sin(a) * r * 38)
		local w = if ring then crng:NextNumber(40, 62) else crng:NextNumber(60, 92)
		local tone = math.clamp((p.Y - (cy - 12)) / 18, 0, 1)
		puff("CloudPuff", p, Vector3.new(w, w * crng:NextNumber(0.45, 0.62), w * crng:NextNumber(0.6, 0.85)), storm:Lerp(Color3.fromRGB(96, 86, 118), tone * 0.85 + crng:NextNumber(0, 0.15)), 0)
	end
	-- Fumée sur les bords et voile qui pend sous le nuage (texture de fumée, pas l'étincelle
	-- par défaut des émetteurs)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local e = Kit.part(cloud, "CloudFringe", Vector3.new(40, 6, 30), CFrame.new(cx + math.cos(a) * 80, cy - 8, PALACE_Z + 26 + math.sin(a) * 40), { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Tags = { "PortOnly" } })
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "CloudFringe"
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pe.Rate = 1.2
		pe.Lifetime = NumberRange.new(12, 18)
		pe.Speed = NumberRange.new(0.3, 1.2)
		pe.SpreadAngle = Vector2.new(60, 20)
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-4, 4)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 26), NumberSequenceKeypoint.new(1, 44) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) })
		pe.Color = ColorSequence.new(Color3.fromRGB(52, 44, 68))
		pe.LightInfluence = 0.5
		pe.Parent = e
	end
	-- Éclair (PortMood l'allume de temps en temps) : zigzag sous le nuage vers la flèche,
	-- invisible au repos, et lumière d'orage dans le nuage
	local bolt = Kit.model(f, "Lightning")
	local from = Vector3.new(cx + 34, cy - 30, PALACE_Z + 10)
	local brng = Random.new(5)
	local pts = { from }
	for k = 1, 6 do
		local t = k / 6
		local p = from:Lerp(Vector3.new(cx + 3, top - 2, PALACE_Z + 20), t)
		table.insert(pts, if k < 6 then p + Vector3.new(brng:NextNumber(-6, 6), 0, brng:NextNumber(-2, 2)) else p)
	end
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local seg = Kit.part(bolt, "Bolt", Vector3.new(0.8, 0.8, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), opts(Color3.fromRGB(230, 210, 255), Enum.Material.Neon, { "LightningBolt" }))
		seg.Transparency = 1
	end
	local flash = Kit.part(cloud, "StormLight", Vector3.new(2, 2, 2), CFrame.new(cx, cy - 18, PALACE_Z), { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Tags = { "PortOnly", "StormFlash" } })
	local fl = Instance.new("PointLight")
	fl.Name = "Flash"
	fl.Color = Color3.fromRGB(200, 180, 255)
	fl.Range = 160
	fl.Brightness = 0
	fl.Shadows = false
	fl.Parent = flash
end

---------------------------------------------------------------------------
-- 8. Nature : palmiers, hibiscus, rochers, îlots
---------------------------------------------------------------------------
local function nature(port: Model)
	local f = Kit.folder(port, "Nature")
	local land, beach = L.Land, L.Beach
	-- Plage Sud : rangée irrégulière de palmiers, en laissant dégagée la vue depuis le menu
	for x = beach[1] + 8, beach[3] - 8, 21 do
		if math.abs(x - L.CX) > 26 then
			local zz = rng:NextNumber(land[2] - 18, land[2] - 6)
			palm(f, Vector3.new(x + rng:NextNumber(-4, 4), D - (land[2] - zz) * (D - 0.5) / (land[2] - beach[2]), zz))
		end
	end
	-- Plages Ouest et Est
	for z = beach[2] + 20, land[4] - 14, 21 do
		for _, side in { -1, 1 } do
			local edge = if side < 0 then land[1] else land[3]
			local off = rng:NextNumber(6, 20)
			local x = edge + side * off
			palm(f, Vector3.new(x, D - off * (D - 0.5) / 36, z + rng:NextNumber(-4, 4)))
		end
	end
	-- Hibiscus en bout de rangées et le long des allées
	-- (côté plage des allées extérieures, jamais sur un passage)
	for _, x in { land[1] - 4, land[3] + 4 } do
		for _, z in { -150, -170, -186, -202, -218, -240 } do
			bush(f, Vector3.new(x + rng:NextNumber(-1, 1), D - 4 * (D - 0.5) / 36, z + rng:NextNumber(-3, 3)))
		end
	end
	for _, p in { Vector3.new(14, D, -138), Vector3.new(114, D, -138), Vector3.new(40, D, -240), Vector3.new(88, D, -240), Vector3.new(40, D, -250), Vector3.new(88, D, -250) } do
		bush(f, p, rng:NextNumber(0.7, 1))
	end
	-- Coin services Ouest : petit jardin (palmiers, rochers) entre le quai et le marché
	for _, p in { Vector3.new(-30, D, -148), Vector3.new(-8, D, -152), Vector3.new(130, D, -150), Vector3.new(152, D, -146) } do
		planter(f, p, 5, true)
	end
	-- Rochers au bord de l'eau
	for k = 1, 14 do
		local side = k % 3
		local p
		if side == 0 then
			p = Vector3.new(rng:NextNumber(beach[1], beach[3]), 1.6, beach[2] + rng:NextNumber(-6, 2))
		elseif side == 1 then
			p = Vector3.new(beach[1] + rng:NextNumber(-6, 2), 1.6, rng:NextNumber(beach[2], beach[4] - 10))
		else
			p = Vector3.new(beach[3] + rng:NextNumber(-2, 6), 1.6, rng:NextNumber(beach[2], beach[4] - 30))
		end
		rock(f, p, rng:NextNumber(0.8, 1.8))
	end
	-- Îlots au large
	for _, isl in { { -130, -180, 24 }, { 250, -205, 28 }, { 10, -335, 22 }, { 170, -330, 18 } } do
		local p = Vector3.new(isl[1], 0, isl[2])
		Kit.cyl(f, "Islet", 4, isl[3], CFrame.new(p.X, 1.9, p.Z) * CFrame.Angles(0, 0, math.rad(90)), { Color = C.Sand, Material = Enum.Material.Sand })
		Kit.cyl(f, "IsletShoal", 1, isl[3] + 18, CFrame.new(p.X, 1.2, p.Z) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(236, 222, 180), Material = Enum.Material.Sand })
		palm(f, Vector3.new(p.X + 2, 3.9, p.Z - 1))
		if isl[3] > 20 then
			palm(f, Vector3.new(p.X - 4, 3.9, p.Z + 3), 1.2)
		end
		rock(f, Vector3.new(p.X + isl[3] / 2 - 3, 3.4, p.Z + 2), 1.1)
	end
end

---------------------------------------------------------------------------
-- 9. Marché : les 20 propriétés (socle commun) avec un atelier de couleur variée
---------------------------------------------------------------------------
local function market(port: Model)
	local f = Kit.folder(port, "Market")
	for _, plot in L.plots() do
		local m = Property.build(f, plot, Property.Accents[(plot.index - 1) % #Property.Accents + 1])
		local pastel = PASTELS[(plot.index * 5) % #PASTELS + 1]
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "WallBack" or d.Name == "WallSide" or d.Name == "WallFront" or d.Name == "WallLintel") then
				d.Color = pastel
				d.Material = Enum.Material.Plaster
			elseif d:IsA("BasePart") and d.Name == "Roof" then
				d.Color = Color3.fromRGB(196, 104, 74)
				d.Material = Enum.Material.Slate
			end
		end
		Kit.yield(4)
	end
end

local function markers(port: Model)
	local mk = Kit.folder(port, "Markers")
	Kit.marker(mk, "LobbySpawn", CFrame.lookAt(L.Spawn + Vector3.new(0, 3, 0), L.Spawn + Vector3.new(0, 3, 10)), { Tags = { "LobbySpawn" } })
	Kit.marker(mk, "ReturnSpawn", CFrame.lookAt(L.Return + Vector3.new(0, 3, 0), L.ReturnLook + Vector3.new(0, 3, 0)), { Tags = { "ReturnSpawn" } })
	local mc = L.MenuCamera
	Kit.marker(mk, "MenuCamera", CFrame.lookAt(mc.from, mc.lookAt), { Tags = { "MenuCamera" }, Attrs = { LookAt = mc.lookAt } })
	for _, berth in L.berths() do
		Kit.marker(mk, `Berth{berth.index}`, berth.cf, { Tags = { "ShuttleBerth" }, Attrs = { Index = berth.index, Dock = berth.dock } })
	end
end

-- Budget d'ombres (mesuré au lot 5 : la passe d'ombres faisait 74 % des triangles et 60 % des
-- appels de dessin à l'apparition). Les petites pièces ne projettent plus d'ombre, ni les
-- palmiers et rochers générés des plages et des îlots ; ceux de la place gardent la leur.
local SHADOW_MIN_VOLUME = 40
local function shadowBudget(port: Model)
	local nature = port:FindFirstChild("Nature")
	for _, d in port:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local s = d.Size
			if s.X * s.Y * s.Z < SHADOW_MIN_VOLUME or (nature and d:IsA("MeshPart") and d:IsDescendantOf(nature)) then
				d.CastShadow = false
			end
		end
	end
end

function Village.build(): Model
	local assets = ServerStorage:FindFirstChild("StudioAssets")
	meshes = assets and assets:FindFirstChild("HubMeshes") :: Folder?
	-- Pièces reprises de l'ancien port (sprint 02), conservées à part dans PortParts.rbxm
	oldPort = assets and assets:FindFirstChild("PortParts") :: Model?
	rng = Random.new(1930)
	local old = workspace:FindFirstChild("Lobby")
	if old then
		old:Destroy()
	end
	local port = Kit.model(nil, "Lobby")
	port:SetAttribute("Kind", "Port")
	port:SetAttribute("Version", L.Version)
	port.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	ground(port)
	paving(port)
	plaza(port)
	local services = Kit.folder(port, "Services")
	cleaning(port, services)
	shop(port, services)
	quay(port, services)
	portLife(services)
	palace(port)
	nature(port)
	market(port)
	markers(port)
	shadowBudget(port)
	port.Parent = workspace
	return port
end

return Village
