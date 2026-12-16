--!strict
-- Le port de Récup & Fils (lieu lobby) : quai en bois face à l'hôtel, de l'autre côté de l'eau.
--   Nord  : bord du quai, navettes amarrées (module Shuttles), vue sur l'hôtel
--   Centre: place d'arrivée (SpawnLocation), brasero, lampadaires
--   Ouest : Comptoir de Récup (boutique), conteneurs et grue
--   Est   : galerie des présentoirs, un par joueur (tag DisplaySlot, attribut Index)
--   Sud   : mur des trouvailles (emplacements vides, contenu prévu avec les raretés)
-- Le modèle s'appelle « Lobby » et porte LobbySpawn : le menu et l'ambiance s'y repèrent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Hub = require(script.Parent:WaitForChild("Hub"))

local Port = {}

local WOOD = Color3.fromRGB(112, 84, 60)
local WOOD_DARK = Color3.fromRGB(78, 58, 42)
local CONCRETE = Color3.fromRGB(96, 98, 100)
local STEEL = Color3.fromRGB(70, 74, 80)
local WARM = Color3.fromRGB(255, 196, 130)
local MARBLE = Color3.fromRGB(214, 208, 198)

-- Repères partagés avec Shuttles et Lobby
function Port.bounds(): (number, number, number, number, number)
	local r = B.Port.rect
	return r[1], r[2], r[3], r[4], B.Port.deckY
end

function Port.spawnPosition(): Vector3
	local x0, z0, x1, _, top = Port.bounds()
	return Vector3.new((x0 + x1) / 2, top, z0 + 26)
end

-- Abscisses des navettes le long du bord Nord
function Port.berths(): { number }
	local x0, _, x1 = Port.bounds()
	local list = {}
	local n = Tuning.Port.BoatCount
	for k = 1, n do
		table.insert(list, x0 + (x1 - x0) * k / (n + 1))
	end
	return list
end

local function lamppost(parent: Instance, base: Vector3)
	Geo.box(parent, "LampBase", base + Vector3.new(-0.5, 0, -0.5), base + Vector3.new(0.5, 0.6, 0.5), { Color = STEEL, Material = Enum.Material.Metal })
	Geo.box(parent, "LampPole", base + Vector3.new(-0.18, 0.6, -0.18), base + Vector3.new(0.18, 9, 0.18), { Color = STEEL, Material = Enum.Material.Metal })
	Geo.box(parent, "LampArm", base + Vector3.new(-0.12, 8.7, -0.12), base + Vector3.new(0.12, 8.95, 1.4), { Color = STEEL, Material = Enum.Material.Metal })
	local bulb = Geo.part(parent, "LampHead", Vector3.new(0.9, 0.5, 0.9), CFrame.new(base + Vector3.new(0, 8.6, 1.3)), { Color = WARM, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	Geo.light(bulb, Color3.fromRGB(255, 190, 120), 2.4, 20, true)
end

local function bollard(parent: Instance, at: Vector3)
	local b = Geo.part(parent, "Bollard", Vector3.new(1.4, 0.9, 0.9), CFrame.new(at + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal })
	b.Shape = Enum.PartType.Cylinder
	local cap = Geo.part(parent, "BollardCap", Vector3.new(0.3, 1.2, 1.2), CFrame.new(at + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal })
	cap.Shape = Enum.PartType.Cylinder
end

-- Galerie des présentoirs : un emplacement par joueur, nominatif, vitrine encore vide.
local function display(parent: Instance, index: number, at: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(at, at + facing)
	local slot = Instance.new("Model")
	slot.Name = `Display{index}`
	local function p(n: string, size: Vector3, local_: CFrame, props: { [string]: any }): Part
		return Geo.part(slot, n, size, cf * local_, props)
	end
	p("Plinth", Vector3.new(3.4, 0.5, 3.4), CFrame.new(0, 0.25, 0), { Color = Color3.fromRGB(46, 44, 46), Material = Enum.Material.Slate })
	p("Column", Vector3.new(2.4, 2.8, 2.4), CFrame.new(0, 1.9, 0), { Color = MARBLE, Material = Enum.Material.Marble })
	p("Top", Vector3.new(2.8, 0.25, 2.8), CFrame.new(0, 3.42, 0), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	-- Vitrine : arêtes en laiton et verre ; le socle intérieur recevra l'objet rare
	local glass = { Color = Color3.fromRGB(190, 220, 235), Material = Enum.Material.Glass, Transparency = 0.7, CastShadow = false, CanCollide = false }
	for _, s in { -1, 1 } do
		p("CaseGlass", Vector3.new(0.08, 2.2, 2.4), CFrame.new(s * 1.2, 4.65, 0), glass)
		p("CaseGlass", Vector3.new(2.32, 2.2, 0.08), CFrame.new(0, 4.65, s * 1.2), glass)
	end
	p("CaseLid", Vector3.new(2.6, 0.15, 2.6), CFrame.new(0, 5.83, 0), { Color = Color3.fromRGB(160, 122, 58), Material = Enum.Material.Metal })
	p("Cushion", Vector3.new(1.2, 0.25, 1.2), CFrame.new(0, 3.67, 0), { Color = Color3.fromRGB(120, 30, 40), Material = Enum.Material.Fabric })
	local strip = p("Glow", Vector3.new(2.5, 0.08, 0.08), CFrame.new(0, 0.53, -1.25), { Color = Color3.fromRGB(255, 200, 120), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	strip.Transparency = 0.4
	-- Plaque nominative sur la colonne, face à l'allée
	local plate = Geo.plate(slot, "NamePlate", (cf * CFrame.new(0, 2.2, -1.22)).Position, facing, Vector2.new(2.2, 1.1), `N° {index}\nLIBRE`, Color3.fromRGB(70, 52, 30), Color3.fromRGB(214, 190, 140))
	plate.Name = "NamePlate"
	local anchor = slot:FindFirstChild("Cushion") :: BasePart
	anchor:AddTag("DisplaySlot")
	anchor:SetAttribute("Index", index)
	slot.Parent = parent
end

-- Mur des trouvailles : cadres vides (bientôt les plus belles prises du port).
local function findsWall(parent: Instance, center: Vector3)
	local w, h = 40, 12
	local cf = CFrame.lookAt(center, center + Vector3.new(0, 0, 1)) -- face au Nord
	local function p(n: string, size: Vector3, local_: CFrame, props: { [string]: any }): Part
		return Geo.part(parent, n, size, cf * local_, props)
	end
	p("FindsWall", Vector3.new(w, h, 1.2), CFrame.new(0, h / 2, 0.6), { Color = Color3.fromRGB(96, 58, 46), Material = Enum.Material.Brick })
	p("FindsCap", Vector3.new(w + 1, 0.6, 2), CFrame.new(0, h + 0.3, 0.4), { Color = CONCRETE, Material = Enum.Material.Concrete })
	local cols, rows = 8, 3
	for r = 1, rows do
		for c = 1, cols do
			local x = -w / 2 + (c - 0.5) * (w / cols)
			local y = 1.6 + (r - 0.5) * ((h - 4) / rows)
			p("FrameBack", Vector3.new(3.6, 2.2, 0.2), CFrame.new(x, y, -0.05), { Color = Color3.fromRGB(26, 24, 26), Material = Enum.Material.Fabric })
			p("FrameTop", Vector3.new(4, 0.25, 0.35), CFrame.new(x, y + 1.2, -0.12), { Color = Color3.fromRGB(160, 122, 58), Material = Enum.Material.Metal })
			p("FrameBottom", Vector3.new(4, 0.25, 0.35), CFrame.new(x, y - 1.2, -0.12), { Color = Color3.fromRGB(160, 122, 58), Material = Enum.Material.Metal })
			p("FrameSide", Vector3.new(0.25, 2.2, 0.35), CFrame.new(x - 1.88, y, -0.12), { Color = Color3.fromRGB(160, 122, 58), Material = Enum.Material.Metal })
			p("FrameSide", Vector3.new(0.25, 2.2, 0.35), CFrame.new(x + 1.88, y, -0.12), { Color = Color3.fromRGB(160, 122, 58), Material = Enum.Material.Metal })
			local slot = p("FindSlot", Vector3.new(0.6, 0.6, 0.6), CFrame.new(x, y, -0.4), { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
			slot:AddTag("FindSlot")
			slot:SetAttribute("Index", (r - 1) * cols + c)
		end
	end
	local title = Geo.plate(parent, "FindsTitle", (cf * CFrame.new(0, h - 1.4, -0.15)).Position, Vector3.new(0, 0, 1), Vector2.new(22, 1.8), "MUR DES TROUVAILLES", Color3.fromRGB(255, 214, 120), Color3.fromRGB(40, 26, 22))
	Geo.light(title, Color3.fromRGB(255, 200, 130), 1.8, 18)
	Geo.plate(parent, "FindsSoon", (cf * CFrame.new(0, 0.75, -0.15)).Position, Vector3.new(0, 0, 1), Vector2.new(16, 0.8), "Les plus belles prises du port · bientôt", Color3.fromRGB(240, 220, 190), Color3.fromRGB(40, 26, 22))
	-- Grande enseigne de la société au-dessus du mur
	for _, dx in { -9, 9 } do
		p("SignPost", Vector3.new(0.4, 5, 0.4), CFrame.new(dx, h + 3.1, 0.6), { Color = STEEL, Material = Enum.Material.Metal })
	end
	local sign = Geo.plate(parent, "CompanySign", (cf * CFrame.new(0, h + 4.2, 0.3)).Position, Vector3.new(0, 0, 1), Vector2.new(24, 3.4), "RÉCUP & FILS", Color3.fromRGB(255, 150, 70), Color3.fromRGB(28, 24, 22))
	Geo.light(sign, Color3.fromRGB(255, 140, 70), 2.4, 26)
	sign:AddTag("Flicker")
end

function Port.build(): Model
	local existing = workspace:FindFirstChild("Lobby")
	if existing and existing:GetAttribute("Kind") == "Port" then
		return existing :: Model
	end
	if existing then
		existing:Destroy() -- ancien camp sur la tour, sauvegardé dans la place de test
	end
	local port = Instance.new("Model")
	port.Name = "Lobby"
	port:SetAttribute("Kind", "Port")
	local x0, z0, x1, z1, top = Port.bounds()
	local cx = (x0 + x1) / 2
	local rng = Random.new(11)

	-- Quai : massif de béton dans l'eau, plancher en lattes, piliers visibles côté eau
	Geo.box(port, "Pier", Vector3.new(x0, top - 14, z0), Vector3.new(x1, top - 0.4, z1), { Color = CONCRETE, Material = Enum.Material.Concrete })
	for k = 0, math.floor((x1 - x0) / 4) - 1 do
		local shade = WOOD:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.22))
		Geo.box(port, "Planks", Vector3.new(x0 + k * 4 + 0.05, top - 0.4, z0 + 0.05), Vector3.new(x0 + (k + 1) * 4 - 0.05, top, z1 - 0.05), { Color = shade, Material = Enum.Material.WoodPlanks })
	end
	Geo.box(port, "Edge", Vector3.new(x0 - 0.4, top - 1.6, z1), Vector3.new(x1 + 0.4, top - 0.2, z1 + 0.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	for x = x0 + 2, x1 - 2, 8 do
		Geo.box(port, "Pile", Vector3.new(x - 0.5, top - 14, z1 + 0.4), Vector3.new(x + 0.5, top - 0.2, z1 + 1.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
		local tire = Geo.part(port, "QuayFender", Vector3.new(0.5, 1.6, 1.6), CFrame.new(x + 4, top - 1.8, z1 + 0.65) * CFrame.Angles(0, math.rad(90), 0), { Color = Color3.fromRGB(28, 28, 30), Material = Enum.Material.Rubber, CanCollide = false })
		tire.Shape = Enum.PartType.Cylinder
	end

	-- Garde-corps (cordes entre poteaux) et murs invisibles : on ne tombe pas à l'eau,
	-- sauf par les passerelles des navettes, au bord Nord.
	local berths = Port.berths()
	local gaps: { { number } } = {}
	for _, bx in berths do
		table.insert(gaps, { bx - 2, bx + 2 })
	end
	local function blocked(x: number): boolean
		for _, g in gaps do
			if x > g[1] - 0.5 and x < g[2] + 0.5 then
				return true
			end
		end
		return false
	end
	local wallProps = { Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false }
	-- Nord : segments entre les passerelles
	local cursor = x0
	for _, g in gaps do
		Geo.box(port, "InvisibleWall", Vector3.new(cursor, top, z1 - 0.4), Vector3.new(g[1], top + 8, z1), wallProps)
		cursor = g[2]
	end
	Geo.box(port, "InvisibleWall", Vector3.new(cursor, top, z1 - 0.4), Vector3.new(x1, top + 8, z1), wallProps)
	Geo.box(port, "InvisibleWall", Vector3.new(x0, top, z0), Vector3.new(x0 + 0.4, top + 8, z1), wallProps)
	Geo.box(port, "InvisibleWall", Vector3.new(x1 - 0.4, top, z0), Vector3.new(x1, top + 8, z1), wallProps)
	Geo.box(port, "InvisibleWall", Vector3.new(x0, top, z0), Vector3.new(x1, top + 8, z0 + 0.4), wallProps)
	local ropeProps = { Color = Color3.fromRGB(170, 140, 90), Material = Enum.Material.Fabric, CanCollide = false }
	local x = x0 + 1
	while x < x1 - 1 do
		local nx = math.min(x + 6, x1 - 1)
		if not blocked(x) then
			Geo.box(port, "RailPost", Vector3.new(x - 0.2, top, z1 - 0.9), Vector3.new(x + 0.2, top + 3, z1 - 0.5), { Color = STEEL, Material = Enum.Material.Metal })
			if not blocked(nx) and not blocked((x + nx) / 2) then
				Geo.box(port, "Rope", Vector3.new(x, top + 2.5, z1 - 0.76), Vector3.new(nx, top + 2.64, z1 - 0.64), ropeProps)
			end
		end
		x = nx
	end
	for _, bx in berths do
		bollard(port, Vector3.new(bx - 3.2, top, z1 - 1.2))
		bollard(port, Vector3.new(bx + 3.2, top, z1 - 1.2))
	end

	-- Lampadaires le long du quai, et deux sur la place
	for k = 0, 5 do
		lamppost(port, Vector3.new(x0 + 10 + k * ((x1 - x0 - 20) / 5), top, z1 - 3))
	end

	-- Place d'arrivée : point d'apparition face à l'hôtel (plan de la vignette)
	local spawnPos = Port.spawnPosition()
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PortSpawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.lookAt(spawnPos + Vector3.new(0, 0.5, 0), spawnPos + Vector3.new(0, 0.5, 1))
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = port
	Geo.marker(port, "LobbySpawn", "LobbySpawn", spawnPos + Vector3.new(0, 3, 0))
	-- Plan d'accueil du menu : depuis le fond du port, l'hôtel en face
	Geo.marker(port, "MenuCamera", "MenuCamera", Vector3.new(cx + 8, top + 7, z0 + 8), {
		LookAt = Vector3.new(B.Origin.X + B.Size.X / 2, B.Origin.Y + 32, B.Origin.Z),
	})

	-- Brasero et caisses au milieu de la place
	local fireAt = Vector3.new(cx - 14, top, spawnPos.Z + 6)
	local barrel = Geo.cylinder(port, "FireBarrel", fireAt + Vector3.new(0, 1.6, 0), 1.3, 3.2, { Color = Color3.fromRGB(150, 80, 50), Material = Enum.Material.CorrodedMetal })
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = barrel
	Geo.light(barrel, Color3.fromRGB(255, 150, 70), 2.6, 22, true).Name = "FireLight"
	barrel:AddTag("Flicker")
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + 0.4
		local c = fireAt + Vector3.new(math.cos(a) * 4, 0, math.sin(a) * 4)
		Geo.box(port, "Crate", c - Vector3.new(0.9, 0, 0.9), c + Vector3.new(0.9, 1.6, 0.9), { Color = WOOD, Material = Enum.Material.Wood })
	end
	-- Guirlandes en V derrière le point d'arrivée : rien ne cache l'hôtel dans le plan d'accueil
	local poles = { Vector3.new(x0 + 18, top, spawnPos.Z + 14), Vector3.new(cx, top, spawnPos.Z - 12), Vector3.new(x1 - 36, top, spawnPos.Z + 14) }
	Hub.stringLights(port, poles[1] + Vector3.new(0, 9, 0), poles[2] + Vector3.new(0, 9, 0), 10)
	Hub.stringLights(port, poles[2] + Vector3.new(0, 9, 0), poles[3] + Vector3.new(0, 9, 0), 10)
	for _, pole in poles do
		Geo.box(port, "LightPole", pole + Vector3.new(-0.2, 0, -0.2), pole + Vector3.new(0.2, 9, 0.2), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal })
	end

	-- Ouest : Comptoir de Récup (ouvert vers l'Est), conteneurs empilés et grue
	local shopPos = Vector3.new(x0 + 5.5, top + 4.5, spawnPos.Z + 4)
	Hub.shop(port, CFrame.lookAt(shopPos, shopPos + Vector3.new(1, 0, 0)))
	Hub.container(port, CFrame.new(x0 + 8, top + 4.5, z0 + 7) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(14, 9, 8), Color3.fromRGB(40, 90, 140), false)
	Hub.container(port, CFrame.new(x0 + 8, top + 13.5, z0 + 7) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(14, 9, 8), Color3.fromRGB(160, 40, 40), false)
	Hub.container(port, CFrame.new(x0 + 24, top + 4.5, z0 + 5), Vector3.new(14, 9, 8), Color3.fromRGB(60, 120, 70), false)
	local craneBase = Vector3.new(x0 + 6, top, z1 - 12)
	Geo.box(port, "CraneMast", craneBase + Vector3.new(-1, 0, -1), craneBase + Vector3.new(1, 30, 1), { Color = Color3.fromRGB(230, 180, 40), Material = Enum.Material.Metal })
	Geo.part(port, "CraneJib", Vector3.new(1.4, 1.4, 40), CFrame.lookAt(craneBase + Vector3.new(0, 30, 0), craneBase + Vector3.new(26, 30, 30)) * CFrame.new(0, 0, -14), { Color = Color3.fromRGB(230, 180, 40), Material = Enum.Material.Metal })
	local beacon = Geo.ball(port, "CraneBeacon", craneBase + Vector3.new(0, 31, 0), 0.9, { Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon })
	beacon:AddTag("Flicker")

	-- Est : galerie des présentoirs (deux rangées face à une allée)
	local gallery = Instance.new("Model")
	gallery.Name = "Gallery"
	local count = Tuning.Port.Displays
	local perRow = math.ceil(count / 2)
	local gx = x1 - 18
	local gz0, gz1 = z0 + 10, z1 - 16
	for i = 1, count do
		local row = if i <= perRow then 0 else 1
		local k = if row == 0 then i - 1 else i - perRow - 1
		local z = gz0 + (gz1 - gz0) * k / math.max(1, perRow - 1)
		local xr = if row == 0 then gx - 7 else gx + 7
		display(gallery, i, Vector3.new(xr, top, z), Vector3.new(if row == 0 then 1 else -1, 0, 0))
	end
	Geo.box(gallery, "Runner", Vector3.new(gx - 2.5, top, gz0 - 3), Vector3.new(gx + 2.5, top + 0.06, gz1 + 3), { Color = Color3.fromRGB(110, 26, 34), Material = Enum.Material.Fabric })
	local archZ = gz1 + 6
	for _, dx in { -9.5, 9.5 } do
		Geo.box(gallery, "ArchPost", Vector3.new(gx + dx - 0.4, top, archZ - 0.4), Vector3.new(gx + dx + 0.4, top + 9, archZ + 0.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	local arch = Geo.plate(gallery, "GallerySign", Vector3.new(gx, top + 8.2, archZ), Vector3.new(0, 0, 1), Vector2.new(19.8, 1.8), "GALERIE DES PRÉSENTOIRS", Color3.fromRGB(255, 220, 150), Color3.fromRGB(46, 30, 24))
	Geo.light(arch, Color3.fromRGB(255, 200, 140), 2, 24)
	for _, z in { gz0 + 4, (gz0 + gz1) / 2, gz1 - 4 } do
		local hang = Geo.part(gallery, "GalleryLamp", Vector3.new(1.2, 0.4, 1.2), CFrame.new(gx, top + 8, z), { Color = WARM, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		Geo.light(hang, Color3.fromRGB(255, 205, 150), 2, 16)
		Geo.box(gallery, "LampWire", Vector3.new(gx - 0.05, top + 8.2, z - 0.05), Vector3.new(gx + 0.05, top + 14, z + 0.05), { Color = Color3.fromRGB(20, 20, 20), CanCollide = false })
	end
	gallery.Parent = port

	-- Sud : mur des trouvailles, au dos de la place d'arrivée
	findsWall(port, Vector3.new(cx, top, z0 + 1))


	port.Parent = workspace
	Geo.cleanZFighting(port)
	return port
end

return Port
