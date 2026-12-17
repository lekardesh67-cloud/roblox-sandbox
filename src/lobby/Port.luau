--!strict
-- Le port de Récup & Fils (lieu lobby) : quai en bois face à l'hôtel, de l'autre côté de l'eau.
--   Nord  : bord du quai, navettes amarrées (module Shuttles), vue sur l'hôtel
--   Centre: place d'arrivée (SpawnLocation), brasero, lampadaires
--   Ouest : Comptoir de Récup (boutique), conteneurs et grue
--   Est   : marché des stands, un par joueur (tag Stand, attribut Index), quatre rangées
--   Place : bac de nettoyage des trouvailles (tag CleaningStation)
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

-- À changer quand la construction du port change : un port sauvegardé dans la place est refait.
local PORT_VERSION = 4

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

-- Stand d'un joueur dans le marché du port : comptoir et deux étagères (21 emplacements au
-- plus, tag StandSlot, attribut Slot), auvent rayé, caisse (tag StandTill), enseigne au-dessus
-- (BillboardGui « Sign » sur SignAnchor). Le modèle porte le tag Stand et l'attribut Index ;
-- le module Displays y pose les objets du joueur.
local AWNINGS = {
	{ Color3.fromRGB(176, 38, 44), Color3.fromRGB(236, 226, 206) },
	{ Color3.fromRGB(34, 96, 150), Color3.fromRGB(236, 226, 206) },
	{ Color3.fromRGB(46, 120, 70), Color3.fromRGB(236, 226, 206) },
	{ Color3.fromRGB(200, 130, 30), Color3.fromRGB(60, 40, 30) },
}
local function stand(parent: Instance, index: number, at: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(at, at + facing) -- avant du stand (allée) = -Z local
	local m = Instance.new("Model")
	m.Name = `Stand{index}`
	local function p(n: string, size: Vector3, local_: CFrame, props: { [string]: any }): Part
		return Geo.part(m, n, size, cf * local_, props)
	end
	local brass = { Color = Color3.fromRGB(176, 136, 64), Material = Enum.Material.Metal }
	p("Counter", Vector3.new(9, 2.5, 1.6), CFrame.new(0, 1.25, -1.0), { Color = WOOD, Material = Enum.Material.Wood })
	p("CounterTop", Vector3.new(9.3, 0.2, 1.9), CFrame.new(0, 2.6, -1.0), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	p("CounterTrim", Vector3.new(9.32, 0.12, 0.08), CFrame.new(0, 2.2, -1.96), brass)
	p("Back", Vector3.new(9, 6.6, 0.3), CFrame.new(0, 3.3, 1.65), { Color = WOOD_DARK, Material = Enum.Material.WoodPlanks })
	for k, y in { 4.0, 5.4 } do
		p("Shelf", Vector3.new(8.8, 0.16, 1.0), CFrame.new(0, y, 1.0), { Color = WOOD, Material = Enum.Material.Wood })
		p("ShelfLip", Vector3.new(8.8, 0.2, 0.06), CFrame.new(0, y + 0.08, 0.5), brass)
		local glow = p("ShelfGlow", Vector3.new(8.6, 0.05, 0.05), CFrame.new(0, y - 0.11, 0.6), { Color = WARM, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		glow.Transparency = 0.45
		glow.Name = `ShelfGlow{k}`
	end
	for _, s in { -1, 1 } do
		p("Post", Vector3.new(0.3, 7.4, 0.3), CFrame.new(s * 4.4, 3.7, -1.85), { Color = WOOD_DARK, Material = Enum.Material.Wood })
		p("Side", Vector3.new(0.2, 6.6, 3.4), CFrame.new(s * 4.55, 3.3, 0), { Color = WOOD_DARK, Material = Enum.Material.WoodPlanks })
	end
	-- Auvent rayé, légèrement incliné vers l'allée
	local colors = AWNINGS[(index - 1) % #AWNINGS + 1]
	for k = 0, 8 do
		p("Awning", Vector3.new(1, 0.12, 4.4), CFrame.new(-4 + k, 7.45, -0.3) * CFrame.Angles(math.rad(-12), 0, 0), { Color = colors[k % 2 + 1], Material = Enum.Material.Fabric, CastShadow = false })
	end
	-- Emplacements : 7 sur le comptoir, 7 sur chaque étagère
	local rows = { { 2.76, -1.0 }, { 4.14, 1.0 }, { 5.54, 1.0 } }
	for r, row in rows do
		for c = 1, 7 do
			local pad = p("SlotPad", Vector3.new(0.95, 0.1, 0.8), CFrame.new(-3.6 + (c - 1) * 1.2, row[1], row[2]), { Color = Color3.fromRGB(120, 30, 40), Material = Enum.Material.Fabric })
			pad:AddTag("StandSlot")
			pad:SetAttribute("Slot", (r - 1) * 7 + c)
		end
	end
	-- Caisse enregistreuse, au bout du comptoir
	local till = p("Till", Vector3.new(1.3, 0.8, 0.9), CFrame.new(5.3, 2.9, -1.0), { Color = Color3.fromRGB(60, 62, 70), Material = Enum.Material.Metal })
	p("TillTable", Vector3.new(1.6, 2.5, 1.4), CFrame.new(5.3, 1.25, -1.0), { Color = WOOD, Material = Enum.Material.Wood })
	p("TillDrawer", Vector3.new(1.32, 0.22, 0.92), CFrame.new(5.3, 2.6, -1.0), brass)
	p("TillScreen", Vector3.new(0.9, 0.5, 0.08), CFrame.new(5.3, 3.5, -1.1) * CFrame.Angles(math.rad(-20), 0, 0), { Color = Color3.fromRGB(90, 220, 140), Material = Enum.Material.Neon, CanCollide = false })
	till:AddTag("StandTill")
	local tillGui = Instance.new("BillboardGui")
	tillGui.Name = "TillGui"
	tillGui.Size = UDim2.new(3.2, 0, 0.8, 0)
	tillGui.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	tillGui.MaxDistance = 45
	tillGui.LightInfluence = 0
	local tillText = Instance.new("TextLabel")
	tillText.Name = "Amount"
	tillText.Size = UDim2.fromScale(1, 1)
	tillText.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
	tillText.BackgroundTransparency = 0.25
	tillText.TextColor3 = Color3.fromRGB(120, 240, 150)
	tillText.Font = Enum.Font.GothamBlack
	tillText.TextScaled = true
	tillText.Text = "💰 0 cr"
	tillText.Parent = tillGui
	local uic = Instance.new("UICorner")
	uic.CornerRadius = UDim.new(0, 8)
	uic.Parent = tillText
	tillGui.Parent = till
	-- Enseigne au-dessus du stand : nom, titre, revenu, 👍
	local anchor = p("SignAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 9.4, -0.4), { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.new(6, 0, 2, 0)
	sign.MaxDistance = 50
	sign.LightInfluence = 0
	local name = Instance.new("TextLabel")
	name.Name = "Title"
	name.Size = UDim2.fromScale(1, 0.44)
	name.BackgroundTransparency = 1
	name.TextColor3 = Color3.fromRGB(255, 226, 160)
	name.TextStrokeTransparency = 0.4
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.Text = `STAND N° {index}`
	name.Parent = sign
	local info = name:Clone()
	info.Name = "Info"
	info.Position = UDim2.fromScale(0, 0.46)
	info.Size = UDim2.fromScale(1, 0.28)
	info.TextColor3 = Color3.fromRGB(236, 237, 242)
	info.Font = Enum.Font.GothamBold
	info.Text = "Libre"
	info.Parent = sign
	local rate = info:Clone()
	rate.Name = "Rate"
	rate.Position = UDim2.fromScale(0, 0.75)
	rate.Size = UDim2.fromScale(1, 0.25)
	rate.TextColor3 = Color3.fromRGB(120, 240, 150)
	rate.Text = ""
	rate.Parent = sign
	sign.Parent = anchor
	-- Panneau en bois sous l'auvent (doré avec le bonus des Trésors de l'hôtel)
	local board = p("SignBoard", Vector3.new(5.2, 1.1, 0.16), CFrame.new(0, 6.75, -1.95), { Color = Color3.fromRGB(70, 48, 30), Material = Enum.Material.Wood, CanCollide = false })
	local bgui = Instance.new("SurfaceGui")
	bgui.Name = "BoardGui"
	bgui.Face = Enum.NormalId.Front
	bgui.LightInfluence = 0
	bgui.Brightness = 1.6
	bgui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	bgui.PixelsPerStud = 40
	local btext = Instance.new("TextLabel")
	btext.Name = "Text"
	btext.Size = UDim2.fromScale(1, 1)
	btext.BackgroundTransparency = 1
	btext.TextColor3 = Color3.fromRGB(240, 214, 160)
	btext.Font = Enum.Font.GothamBlack
	btext.TextScaled = true
	btext.Text = `N° {index} · LIBRE`
	btext.Parent = bgui
	bgui.Parent = board
	local lamp = p("StandLamp", Vector3.new(0.6, 0.3, 0.6), CFrame.new(0, 7.1, -0.6), { Color = WARM, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	Geo.light(lamp, Color3.fromRGB(255, 205, 150), 1.6, 12).Name = "StandLight"
	-- Projecteur sous l'auvent : les objets exposés doivent se voir de loin, de nuit
	local spot = Instance.new("SpotLight")
	spot.Name = "StandSpot"
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 110
	spot.Brightness = 2.2
	spot.Range = 12
	spot.Color = Color3.fromRGB(255, 226, 190)
	spot.Shadows = false
	spot.Parent = lamp
	m:AddTag("Stand")
	m:SetAttribute("Index", index)
	m.Parent = parent
end

-- Bac de nettoyage : on y lave les trouvailles en revenant de l'hôtel (tag CleaningStation)
local function cleaningStation(parent: Instance, at: Vector3)
	local cf = CFrame.lookAt(at, at + Vector3.new(-1, 0, 0))
	local function p(n: string, size: Vector3, local_: CFrame, props: { [string]: any }): Part
		return Geo.part(parent, n, size, cf * local_, props)
	end
	local steel = { Color = Color3.fromRGB(150, 156, 164), Material = Enum.Material.DiamondPlate }
	p("WashLeg", Vector3.new(0.3, 2.2, 0.3), CFrame.new(-1.6, 1.1, -0.9), steel)
	p("WashLeg", Vector3.new(0.3, 2.2, 0.3), CFrame.new(1.6, 1.1, -0.9), steel)
	p("WashLeg", Vector3.new(0.3, 2.2, 0.3), CFrame.new(-1.6, 1.1, 0.9), steel)
	p("WashLeg", Vector3.new(0.3, 2.2, 0.3), CFrame.new(1.6, 1.1, 0.9), steel)
	local tub = p("WashTub", Vector3.new(3.8, 1.0, 2.4), CFrame.new(0, 2.6, 0), { Color = Color3.fromRGB(170, 176, 184), Material = Enum.Material.Metal })
	local water = p("WashWater", Vector3.new(3.4, 0.1, 2.0), CFrame.new(0, 3.08, 0), { Color = Color3.fromRGB(120, 170, 160), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false })
	water.Reflectance = 0.2
	p("Tap", Vector3.new(0.2, 1.4, 0.2), CFrame.new(0, 3.6, 1.1), { Color = Color3.fromRGB(176, 136, 64), Material = Enum.Material.Metal })
	p("TapSpout", Vector3.new(0.2, 0.2, 0.7), CFrame.new(0, 4.2, 0.85), { Color = Color3.fromRGB(176, 136, 64), Material = Enum.Material.Metal })
	p("Brush", Vector3.new(0.9, 0.25, 0.4), CFrame.new(1.2, 3.25, -0.6) * CFrame.Angles(0, 0.4, 0), { Color = Color3.fromRGB(200, 120, 40), Material = Enum.Material.Wood })
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Rate = 4
	bubbles.Lifetime = NumberRange.new(1, 2)
	bubbles.Speed = NumberRange.new(0.3, 0.8)
	bubbles.Size = NumberSequence.new(0.18, 0)
	bubbles.Color = ColorSequence.new(Color3.fromRGB(230, 245, 255))
	bubbles.Transparency = NumberSequence.new(0.3, 1)
	bubbles.Parent = water
	Geo.plate(parent, "WashSign", (cf * CFrame.new(0, 5.4, 1.2)).Position, cf.LookVector, Vector2.new(4.4, 0.9), "🧽 BAC DE NETTOYAGE", Color3.fromRGB(200, 240, 255), Color3.fromRGB(24, 40, 52))
	p("WashSignPost", Vector3.new(0.2, 2.4, 0.2), CFrame.new(0, 4.4, 1.32), { Color = Color3.fromRGB(70, 74, 80), Material = Enum.Material.Metal })
	Geo.light(tub, Color3.fromRGB(190, 230, 255), 1.4, 12)
	tub:AddTag("CleaningStation")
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
	if existing and existing:GetAttribute("Kind") == "Port" and existing:GetAttribute("Version") == PORT_VERSION then
		return existing :: Model
	end
	if existing then
		existing:Destroy() -- ancien camp sur la tour, sauvegardé dans la place de test
	end
	local port = Instance.new("Model")
	port.Name = "Lobby"
	port:SetAttribute("Kind", "Port")
	port:SetAttribute("Version", PORT_VERSION)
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
	local poles = { Vector3.new(x0 + 18, top, spawnPos.Z + 14), Vector3.new(cx, top, spawnPos.Z - 12), Vector3.new(cx + 14, top, spawnPos.Z + 14) }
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

	-- Est : marché des stands, quatre rangées de cinq face à deux allées
	local market = Instance.new("Model")
	market.Name = "Market"
	local count = Tuning.Port.Displays
	local rowsX = { { 86, 1 }, { 98, -1 }, { 106, 1 }, { 118, -1 } }
	local perRow = math.ceil(count / #rowsX)
	for i = 1, count do
		local row = rowsX[(i - 1) // perRow + 1]
		local k = (i - 1) % perRow
		stand(market, i, Vector3.new(x0 + row[1] - 4, top, z0 + 9 + k * 11), Vector3.new(row[2], 0, 0))
	end
	for _, ax in { 92, 112 } do
		local x = x0 + ax - 4
		Geo.box(market, "Runner", Vector3.new(x - 1.6, top, z0 + 3), Vector3.new(x + 1.6, top + 0.06, z0 + 9 + (perRow - 1) * 11 + 5), { Color = Color3.fromRGB(110, 26, 34), Material = Enum.Material.Fabric })
		local archZ = z0 + 9 + (perRow - 1) * 11 + 7
		for _, dx in { -5, 5 } do
			Geo.box(market, "ArchPost", Vector3.new(x + dx - 0.4, top, archZ - 0.4), Vector3.new(x + dx + 0.4, top + 9, archZ + 0.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
		local arch = Geo.plate(market, "MarketSign", Vector3.new(x, top + 8.2, archZ), Vector3.new(0, 0, 1), Vector2.new(10.6, 1.6), "MARCHÉ DES RÉCUPS", Color3.fromRGB(255, 220, 150), Color3.fromRGB(46, 30, 24))
		Geo.light(arch, Color3.fromRGB(255, 200, 140), 2, 22)
	end
	-- Dos de la première rangée, côté place : grande enseigne
	Geo.plate(market, "MarketBanner", Vector3.new(x0 + 86 - 4 - 1.95, top + 5.2, z0 + 9 + 2 * 11), Vector3.new(-1, 0, 0), Vector2.new(30, 2.2), "MARCHÉ DES RÉCUPÉRATEURS · STANDS DES JOUEURS", Color3.fromRGB(255, 214, 140), Color3.fromRGB(40, 26, 22))
	market.Parent = port

	-- Place : bac de nettoyage, entre l'arrivée et le marché
	cleaningStation(port, Vector3.new(cx + 9, top, spawnPos.Z - 2))

	-- Sud : mur des trouvailles, au dos de la place d'arrivée
	findsWall(port, Vector3.new(cx, top, z0 + 1))


	port.Parent = workspace
	Geo.cleanZFighting(port)
	return port
end

return Port
