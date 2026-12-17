--!strict
-- Mobilier et décor de l'hôtel. Chaque fonction de pièce travaille dans le repère local
-- (u le long de l'entrée, v vers le fond) et renvoie les points d'apparition du butin.

local Geo = require(script.Parent:WaitForChild("Geo"))

local Decor = {}

local WOOD_DARK = Color3.fromRGB(70, 45, 32)
local WOOD = Color3.fromRGB(120, 82, 55)
local WHITE = Color3.fromRGB(236, 234, 228)
local BRASS = Color3.fromRGB(160, 122, 58)
local GREEN = Color3.fromRGB(60, 120, 60)

type Theme = { wall: Color3, wainscot: Color3, floor: Color3, carpet: Color3, light: Color3, lightBrightness: number }

local function lamp(parent: Instance, pos: Vector3, theme: Theme, flicker: boolean)
	Geo.cylinder(parent, "LampBase", pos + Vector3.new(0, 0.6, 0), 0.25, 1.2, { Color = BRASS, Material = Enum.Material.Metal })
	local shade = Geo.cylinder(parent, "LampShade", pos + Vector3.new(0, 1.6, 0), 0.7, 0.9, {
		Color = theme.light,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	Geo.light(shade, theme.light, theme.lightBrightness, 18)
	if flicker then
		shade:AddTag("Flicker")
	end
end

function Decor.plant(parent: Instance, pos: Vector3, scale: number)
	Geo.cylinder(parent, "Pot", pos + Vector3.new(0, 0.7 * scale, 0), 0.8 * scale, 1.4 * scale, { Color = Color3.fromRGB(150, 80, 50) })
	Geo.ball(parent, "Leaves", pos + Vector3.new(0, 2.4 * scale, 0), 2.6 * scale, { Color = GREEN, Material = Enum.Material.Grass, CanCollide = false })
	Geo.ball(parent, "Leaves", pos + Vector3.new(0.5, 3.3 * scale, 0.3), 1.8 * scale, { Color = GREEN:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Grass, CanCollide = false })
end

local function scatterDebris(parent: Instance, f: Geo.Frame, y: number, rng: Random)
	for _ = 1, rng:NextInteger(2, 4) do
		local u, v = rng:NextNumber(2, f.W - 2), rng:NextNumber(4, f.D - 4)
		local pos = f.toWorld(u, v, y + 0.4)
		Geo.part(parent, "Debris", Vector3.new(rng:NextNumber(4, 8), 0.4, 0.9), CFrame.new(pos) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), rng:NextNumber(0, math.pi), math.rad(rng:NextNumber(-8, 8))), {
			Color = WOOD:Lerp(Color3.new(0.2, 0.2, 0.2), 0.4),
			Material = Enum.Material.Wood,
		})
	end
	-- Plaque de plafond tombée
	local pos = f.toWorld(rng:NextNumber(3, f.W - 3), rng:NextNumber(6, f.D - 6), y + 1)
	Geo.part(parent, "FallenCeiling", Vector3.new(6, 0.3, 4), CFrame.new(pos) * CFrame.Angles(math.rad(25), rng:NextNumber(0, math.pi), 0), {
		Color = Color3.fromRGB(200, 196, 188),
	})
end

local function floorLayer(parent: Instance, f: Geo.Frame, y: number, color: Color3, material: Enum.Material)
	Geo.lbox(parent, f, "Floor", 0, 0, y, f.W, f.D, y + 0.08, { Color = color, Material = material })
end

function Decor.standard(parent: Instance, f: Geo.Frame, y: number, theme: Theme, rng: Random, debris: boolean, backDoor: boolean?): { Vector3 }
	local W, D = f.W, f.D
	local c = W / 2
	floorLayer(parent, f, y, theme.floor, Enum.Material.WoodPlanks)
	local fy = y + 0.08
	-- Lit (décalé contre le mur de gauche si une porte s'ouvre dans le mur du fond)
	local bc = if backDoor then 3.8 else c
	Geo.lbox(parent, f, "BedFrame", bc - 3, D - 8.5, fy, bc + 3, D - 0.6, fy + 1.2, { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Geo.lbox(parent, f, "Mattress", bc - 2.8, D - 8.3, fy + 1.2, bc + 2.8, D - 0.8, fy + 2, { Color = WHITE })
	Geo.lbox(parent, f, "Blanket", bc - 2.9, D - 8.4, fy + 1.9, bc + 2.9, D - 3.4, fy + 2.25, { Color = theme.carpet, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "Pillow", bc - 2.5, D - 2.8, fy + 2, bc - 0.3, D - 1.2, fy + 2.6, { Color = WHITE, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "Pillow", bc + 0.3, D - 2.8, fy + 2, bc + 2.5, D - 1.2, fy + 2.6, { Color = WHITE, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "Headboard", bc - 3.4, D - 0.9, fy, bc + 3.4, D - 0.5, fy + 4.8, { Color = theme.wainscot, Material = Enum.Material.Wood })
	-- Tables de chevet + lampe
	local nightstandU = if backDoor then W - 2.6 else c + 3.5
	if not backDoor then
		Geo.lbox(parent, f, "Nightstand", c - 5.2, D - 2.4, fy, c - 3.5, D - 0.6, fy + 2.2, { Color = WOOD, Material = Enum.Material.Wood })
		lamp(parent, f.toWorld(c - 4.35, D - 1.5, fy + 2.2), theme, rng:NextNumber() < 0.25)
	else
		lamp(parent, f.toWorld(W - 1.75, D - 1.5, fy + 2.2), theme, rng:NextNumber() < 0.25)
	end
	Geo.lbox(parent, f, "Nightstand", nightstandU, D - 2.4, fy, nightstandU + 1.7, D - 0.6, fy + 2.2, { Color = WOOD, Material = Enum.Material.Wood })
	-- Armoire et bureau près de l'entrée : les côtés (v 7 à 15) restent libres pour les portes communicantes.
	Geo.lbox(parent, f, "Wardrobe", 0.6, 0.8, fy, 2.8, 6, fy + 7.5, { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Geo.lbox(parent, f, "WardrobeHandle", 2.8, 3.2, fy + 3.5, 2.95, 3.6, fy + 4.5, { Color = BRASS, Material = Enum.Material.Metal })
	Geo.lbox(parent, f, "Desk", W - 2.6, 1.2, fy, W - 0.6, 6.4, fy + 2.6, { Color = WOOD, Material = Enum.Material.Wood })
	Geo.lbox(parent, f, "Chair", W - 4.4, 2.8, fy, W - 2.8, 4.6, fy + 1.6, { Color = theme.carpet, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "ChairBack", W - 4.4, 2.8, fy + 1.6, W - 4.0, 4.6, fy + 3.6, { Color = theme.carpet, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "TV", W - 1.2, 1.8, fy + 2.6, W - 0.9, 5.2, fy + 4.8, { Color = Color3.fromRGB(15, 15, 18) })
	-- Tapis et plante
	Geo.lbox(parent, f, "Rug", c - 4, 7, fy, c + 4, D - 10, fy + 0.06, { Color = theme.carpet:Lerp(Color3.new(1, 1, 1), 0.25), Material = Enum.Material.Fabric })
	if not backDoor then
		Decor.plant(parent, f.toWorld(1.6, D - 1.8, fy), 0.8)
	end
	if debris then
		scatterDebris(parent, f, fy, rng)
	end
	return {
		f.toWorld(bc - 1, D - 5.5, fy + 3),
		f.toWorld(W - 1.6, 3.6, fy + 3.3),
		f.toWorld(nightstandU + 0.85, D - 1.5, fy + 2.9),
		f.toWorld(c, 11, fy + 0.8),
	}
end

function Decor.small(parent: Instance, f: Geo.Frame, y: number, theme: Theme, rng: Random, debris: boolean): { Vector3 }
	local W, D = f.W, f.D
	floorLayer(parent, f, y, Color3.fromRGB(220, 222, 226), Enum.Material.Marble)
	local fy = y + 0.08
	-- Baignoire au fond
	Geo.lbox(parent, f, "Bathtub", 1, D - 5.5, fy, W - 1, D - 0.6, fy + 2.2, { Color = WHITE, Material = Enum.Material.Marble })
	Geo.lbox(parent, f, "BathWater", 1.5, D - 5, fy + 1.4, W - 1.5, D - 1.1, fy + 1.9, {
		Color = Color3.fromRGB(120, 170, 190),
		Material = Enum.Material.Glass,
		Transparency = 0.4,
		CanCollide = false,
	})
	-- Lavabo + miroir
	Geo.lbox(parent, f, "Sink", 0.6, 13.5, fy, 2.4, 17, fy + 3, { Color = WHITE, Material = Enum.Material.Marble })
	Geo.lbox(parent, f, "Mirror", 0.55, 13.7, fy + 4, 0.7, 16.8, fy + 7.5, { Color = Color3.fromRGB(200, 220, 230), Material = Enum.Material.Glass, Reflectance = 0.4 })
	-- Étagère à serviettes et chariot de ménage
	Geo.lbox(parent, f, "Shelf", W - 2.2, 1, fy, W - 0.6, 6, fy + 6, { Color = WOOD, Material = Enum.Material.Wood })
	for i = 0, 2 do
		local col = ({ WHITE, theme.carpet, Color3.fromRGB(230, 200, 120) })[(i % 3) + 1]
		Geo.lbox(parent, f, "Towels", W - 2.1, 1.3, fy + 1 + i * 1.8, W - 0.7, 5.7, fy + 1.9 + i * 1.8, { Color = col, Material = Enum.Material.Fabric })
	end
	Geo.lbox(parent, f, "Cart", 0.8, 1, fy + 0.6, 3.2, 4.5, fy + 3, { Color = Color3.fromRGB(80, 80, 90), Material = Enum.Material.Metal })
	local light = Geo.lbox(parent, f, "CeilingLight", W / 2 - 1, D / 2 - 1, y + 12.6, W / 2 + 1, D / 2 + 1, y + 12.8, {
		Color = theme.light,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	if light then
		Geo.light(light, theme.light, theme.lightBrightness * 0.8, 14)
		if rng:NextNumber() < 0.3 then
			light:AddTag("Flicker")
		end
	end
	if debris then
		scatterDebris(parent, f, fy, rng)
	end
	return {
		f.toWorld(W / 2, D - 3, fy + 2.3),
		f.toWorld(2, 2.8, fy + 3.6),
		f.toWorld(W - 1.4, 3.5, fy + 6.6),
	}
end

-- Pianos. Repère local : le clavier regarde vers -Z (côté du pianiste), le corps part vers +Z,
-- y = 0 au sol. Le banc est devant le clavier : le joueur s'assoit face à l'instrument.
local PIANO_BLACK = Color3.fromRGB(14, 14, 16)
local PIANO_WOOD = Color3.fromRGB(45, 30, 24)

local function pianoKeys(parent: Instance, base: CFrame, y: number, width: number)
	local lacquer = { Color = PIANO_BLACK, Material = Enum.Material.SmoothPlastic, Reflectance = 0.12 }
	Geo.part(parent, "Keybed", Vector3.new(width, 0.3, 1), base * CFrame.new(0, y, -0.5), lacquer)
	Geo.part(parent, "Keys", Vector3.new(width - 0.5, 0.1, 0.8), base * CFrame.new(0, y + 0.2, -0.55), { Color = WHITE })
	Geo.part(parent, "BlackKeys", Vector3.new(width - 0.5, 0.1, 0.32), base * CFrame.new(0, y + 0.29, -0.3), { Color = PIANO_BLACK })
	for _, side in { -1, 1 } do
		Geo.part(parent, "KeyCheek", Vector3.new(0.25, 0.5, 1), base * CFrame.new(side * (width / 2 - 0.125), y + 0.25, -0.5), lacquer)
	end
end

local function pianoBench(parent: Instance, base: CFrame, z: number)
	Geo.part(parent, "BenchSeat", Vector3.new(2.6, 0.35, 1.1), base * CFrame.new(0, 1.6, z), { Color = PIANO_BLACK, Material = Enum.Material.Leather })
	for _, x in { -1.1, 1.1 } do
		for _, dz in { -0.4, 0.4 } do
			Geo.part(parent, "BenchLeg", Vector3.new(0.2, 1.42, 0.2), base * CFrame.new(x, 0.71, z + dz), { Color = PIANO_WOOD, Material = Enum.Material.Wood })
		end
	end
end

-- Piano droit, dos contre un mur.
function Decor.uprightPiano(parent: Instance, base: CFrame)
	local lacquer = { Color = PIANO_BLACK, Material = Enum.Material.SmoothPlastic, Reflectance = 0.12 }
	Geo.part(parent, "Piano", Vector3.new(5, 4.4, 1.6), base * CFrame.new(0, 2.2, 0.8), lacquer)
	Geo.part(parent, "PianoTop", Vector3.new(5.2, 0.15, 1.8), base * CFrame.new(0, 4.475, 0.8), lacquer)
	pianoKeys(parent, base, 2.45, 5)
	Geo.part(parent, "MusicSheet", Vector3.new(1.6, 1.1, 0.05), base * CFrame.new(0, 3.5, -0.05) * CFrame.Angles(math.rad(-12), 0, 0), { Color = Color3.fromRGB(235, 228, 205) })
	pianoBench(parent, base, -2)
end

-- Piano à queue, couvercle ouvert.
function Decor.grandPiano(parent: Instance, base: CFrame)
	local lacquer = { Color = PIANO_BLACK, Material = Enum.Material.SmoothPlastic, Reflectance = 0.18 }
	Geo.part(parent, "Piano", Vector3.new(5, 1, 4.6), base * CFrame.new(0, 2.9, 2.3), lacquer)
	Geo.part(parent, "PianoTail", Vector3.new(3.2, 1, 2.2), base * CFrame.new(0.9, 2.9, 5.6), lacquer)
	Geo.part(parent, "PianoTailEnd", Vector3.new(1.8, 1, 1.1), base * CFrame.new(1.4, 2.9, 7.2), lacquer)
	for _, leg in { Vector3.new(-2.1, 0, 0.5), Vector3.new(2.1, 0, 0.5), Vector3.new(1.2, 0, 6.6) } do
		Geo.part(parent, "PianoLeg", Vector3.new(0.4, 2.4, 0.4), base * CFrame.new(leg.X, 1.2, leg.Z), lacquer)
	end
	pianoKeys(parent, base, 2.5, 5)
	-- Couvercle relevé sur sa béquille, côté droit du pianiste
	Geo.part(parent, "PianoLid", Vector3.new(4.8, 0.1, 6.4), base * CFrame.new(2.5, 3.42, 3.6) * CFrame.Angles(0, 0, math.rad(32)) * CFrame.new(-2.4, 0, 0), lacquer)
	Geo.part(parent, "LidProp", Vector3.new(0.08, 2.4, 0.08), base * CFrame.new(-1.6, 4.5, 3.6) * CFrame.Angles(0, 0, math.rad(-18)), { Color = PIANO_BLACK })
	Geo.part(parent, "MusicSheet", Vector3.new(1.6, 1.1, 0.05), base * CFrame.new(0, 4, 0.3) * CFrame.Angles(math.rad(-15), 0, 0), { Color = Color3.fromRGB(235, 228, 205) })
	pianoBench(parent, base, -2.2)
end

function Decor.suite(parent: Instance, f: Geo.Frame, y: number, theme: Theme, rng: Random, debris: boolean): { Vector3 }
	local W, D = f.W, f.D
	floorLayer(parent, f, y, theme.floor:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.WoodPlanks)
	local fy = y + 0.08
	local c = W / 2
	-- Grand lit à baldaquin
	Geo.lbox(parent, f, "BedFrame", c - 4.2, D - 10, fy, c + 4.2, D - 0.6, fy + 1.3, { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Geo.lbox(parent, f, "Mattress", c - 4, D - 9.8, fy + 1.3, c + 4, D - 0.8, fy + 2.2, { Color = WHITE })
	Geo.lbox(parent, f, "Blanket", c - 4.1, D - 9.9, fy + 2.1, c + 4.1, D - 4, fy + 2.45, { Color = Color3.fromRGB(150, 30, 45), Material = Enum.Material.Fabric })
	for _, du in { -4.2, 3.7 } do
		for _, dv in { 10, 0.6 } do
			Geo.lbox(parent, f, "Post", c + du, D - dv - 0.5, fy, c + du + 0.5, D - dv, fy + 9, { Color = BRASS, Material = Enum.Material.Metal })
		end
	end
	Geo.lbox(parent, f, "Canopy", c - 4.4, D - 10.2, fy + 9, c + 4.4, D - 0.4, fy + 9.3, { Color = Color3.fromRGB(150, 30, 45), Material = Enum.Material.Fabric })
	-- Salon : canapé, table basse, piano
	Geo.lbox(parent, f, "Sofa", 2, 4, fy, 9, 6.2, fy + 1.8, { Color = theme.carpet, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "SofaBack", 2, 6.2, fy, 9, 7, fy + 3.6, { Color = theme.carpet, Material = Enum.Material.Fabric })
	Geo.lbox(parent, f, "CoffeeTable", 3.5, 1, fy, 7.5, 3, fy + 1.4, { Color = Color3.fromRGB(30, 30, 34), Material = Enum.Material.Glass })
	do
		local pos = f.toWorld(W - 2.5, 5.5, fy)
		local wallDir = f.toWorld(W, 5.5, fy) - pos
		Decor.uprightPiano(parent, CFrame.lookAt(pos, pos - wallDir.Unit))
	end
	-- Lampadaire et plantes
	lamp(parent, f.toWorld(1.6, 8.5, fy + 4), theme, rng:NextNumber() < 0.2)
	Geo.lbox(parent, f, "LampPole", 1.45, 8.35, fy, 1.75, 8.65, fy + 4, { Color = BRASS, Material = Enum.Material.Metal })
	Decor.plant(parent, f.toWorld(1.8, D - 1.8, fy), 1.1)
	Decor.plant(parent, f.toWorld(W - 1.8, D - 1.8, fy), 1.1)
	Geo.lbox(parent, f, "Rug", c - 6, 1, fy, c + 6, D - 11, fy + 0.06, { Color = Color3.fromRGB(170, 140, 90), Material = Enum.Material.Fabric })
	if debris then
		scatterDebris(parent, f, fy, rng)
	end
	return {
		f.toWorld(c, D - 6, fy + 3.2),
		f.toWorld(5.5, 2, fy + 2.1),
		f.toWorld(W - 1.6, 5.5, fy + 5.35),
		f.toWorld(W - 2, D - 6, fy + 0.8),
	}
end

function Decor.storage(parent: Instance, f: Geo.Frame, y: number, theme: Theme, rng: Random): { Vector3 }
	floorLayer(parent, f, y, Color3.fromRGB(110, 110, 115), Enum.Material.Concrete)
	local fy = y + 0.08
	for i = 0, 2 do
		Geo.lbox(parent, f, "Rack", 0.6, 3 + i * 6, fy, 2.6, 7 + i * 6, fy + 7, { Color = Color3.fromRGB(90, 90, 96), Material = Enum.Material.DiamondPlate })
		Geo.lbox(parent, f, "Box", 0.8, 3.5 + i * 6, fy + 2, 2.4, 6.5 + i * 6, fy + 3.5, { Color = Color3.fromRGB(170, 130, 80), Material = Enum.Material.Cardboard })
	end
	Geo.cylinder(parent, "Bucket", f.toWorld(f.W - 2, 4, fy + 0.8), 0.9, 1.6, { Color = Color3.fromRGB(220, 180, 40) })
	Geo.lbox(parent, f, "Pipe", f.W - 1, 0, fy + 10, f.W - 0.4, f.D, fy + 10.6, { Color = Color3.fromRGB(120, 120, 130), Material = Enum.Material.Metal })
	local light = Geo.lbox(parent, f, "CeilingLight", f.W / 2 - 1, f.D / 2 - 1, y + 12.6, f.W / 2 + 1, f.D / 2 + 1, y + 12.8, {
		Color = Color3.fromRGB(210, 230, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	if light then
		Geo.light(light, Color3.fromRGB(210, 230, 255), 0.7, 14)
		light:AddTag("Flicker")
	end
	return { f.toWorld(1.6, 5, fy + 3.9), f.toWorld(f.W / 2, f.D - 4, fy + 0.8) }
end

-- Hall de réception (atrium du niveau 1).
function Decor.lobbyHall(parent: Instance, origin: Vector3, atrium: { number }, y: number): { Vector3 }
	local x0, z0, x1, z1 = origin.X + atrium[1], origin.Z + atrium[2], origin.X + atrium[3], origin.Z + atrium[4]
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local fy = y + 0.08
	-- Sol en marbre avec bordure
	Geo.box(parent, "HallFloor", Vector3.new(x0, y, z0), Vector3.new(x1, fy, z1), { Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble })
	Geo.box(parent, "HallInlay", Vector3.new(cx - 14, fy, cz - 10), Vector3.new(cx + 14, fy + 0.04, cz + 10), { Color = Color3.fromRGB(120, 30, 40), Material = Enum.Material.Marble })
	-- Fontaine
	Geo.cylinder(parent, "FountainBasin", Vector3.new(cx, fy + 0.8, cz), 6, 1.6, { Color = Color3.fromRGB(210, 205, 195), Material = Enum.Material.Marble })
	Geo.cylinder(parent, "FountainWater", Vector3.new(cx, fy + 1.4, cz), 5.4, 0.6, {
		Color = Color3.fromRGB(90, 160, 190),
		Material = Enum.Material.Glass,
		Transparency = 0.3,
		CanCollide = false,
	})
	Geo.cylinder(parent, "FountainColumn", Vector3.new(cx, fy + 3, cz), 0.8, 6, { Color = Color3.fromRGB(210, 205, 195), Material = Enum.Material.Marble })
	Geo.cylinder(parent, "FountainBowl", Vector3.new(cx, fy + 6, cz), 2.6, 0.6, { Color = BRASS, Material = Enum.Material.Metal })
	-- Comptoir de réception (côté Nord de l'atrium)
	Geo.box(parent, "Desk", Vector3.new(cx - 12, fy, z1 - 7), Vector3.new(cx + 12, fy + 3.6, z1 - 4.5), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Geo.box(parent, "DeskTop", Vector3.new(cx - 12.3, fy + 3.6, z1 - 7.3), Vector3.new(cx + 12.3, fy + 3.9, z1 - 4.2), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Marble })
	Geo.box(parent, "Bell", Vector3.new(cx - 0.3, fy + 3.9, z1 - 6.2), Vector3.new(cx + 0.3, fy + 4.3, z1 - 5.6), { Color = BRASS, Material = Enum.Material.Metal })
	Geo.plate(parent, "ReceptionSign", Vector3.new(cx, fy + 6.5, z1 - 4.4), Vector3.new(0, 0, -1), Vector2.new(10, 1.6), "RÉCEPTION", Color3.fromRGB(255, 215, 140))
	-- Canapés et plantes
	for _, side in { -1, 1 } do
		Geo.box(parent, "Sofa", Vector3.new(cx + side * 13, fy, cz - 4), Vector3.new(cx + side * 15.5, fy + 1.8, cz + 4), { Color = Color3.fromRGB(40, 70, 60), Material = Enum.Material.Fabric })
		Geo.box(parent, "SofaBack", Vector3.new(cx + side * 15.5, fy, cz - 4), Vector3.new(cx + side * 16.3, fy + 3.6, cz + 4), { Color = Color3.fromRGB(40, 70, 60), Material = Enum.Material.Fabric })
		Decor.plant(parent, Vector3.new(cx + side * 26, fy, z0 + 3), 1.4)
		Decor.plant(parent, Vector3.new(cx + side * 26, fy, z1 - 3), 1.4)
	end
	-- Chariot à bagages
	Geo.box(parent, "LuggageCart", Vector3.new(cx + 6, fy + 0.5, z0 + 1), Vector3.new(cx + 10, fy + 0.8, z0 + 4), { Color = BRASS, Material = Enum.Material.Metal })
	Geo.box(parent, "Suitcase", Vector3.new(cx + 6.5, fy + 0.8, z0 + 1.5), Vector3.new(cx + 8.5, fy + 3.5, z0 + 3.5), { Color = Color3.fromRGB(110, 50, 40), Material = Enum.Material.Leather })
	return {
		Vector3.new(cx - 4, fy + 4.6, z1 - 5.8),
		Vector3.new(cx + 14, fy + 2.6, cz),
		Vector3.new(cx - 14, fy + 2.6, cz),
		Vector3.new(cx + 9.5, fy + 1.5, z0 + 2.5),
	}
end

function Decor.chandelier(parent: Instance, center: Vector3)
	Geo.box(parent, "Chain", center + Vector3.new(-0.15, 0, -0.15), center + Vector3.new(0.15, 6, 0.15), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	local hub = Geo.ball(parent, "ChandelierHub", center, 2, { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local r = if i % 2 == 0 then 5 else 3.4
		local pos = center + Vector3.new(math.cos(a) * r, -1 - (i % 2) * 1.2, math.sin(a) * r)
		Geo.ball(parent, "Crystal", pos, 0.9, {
			Color = Color3.fromRGB(255, 236, 200),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	Geo.light(hub, Color3.fromRGB(255, 210, 160), 2, 40)
	hub:AddTag("Flicker")
end

return Decor
