--!strict
-- Le hub : camp de « Récup & Fils », société de sauvetage (presque) légale installée
-- sur le toit d'une tour engloutie, face au Grand Hôtel Marée.
-- Tags posés ici : LobbySpawn, LobbyStart (départ d'expédition), ShopCounter (boutique).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))

local Hub = {}

local ORANGE = Color3.fromRGB(215, 110, 40)
local RUST = Color3.fromRGB(150, 80, 50)
local STEEL = Color3.fromRGB(90, 95, 100)
local WOOD = Color3.fromRGB(120, 90, 65)
local NEON_GREEN = Color3.fromRGB(120, 255, 160)

local function container(parent: Instance, cf: CFrame, size: Vector3, color: Color3, openFront: boolean)
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local props = { Color = color, Material = Enum.Material.CorrodedMetal }
	Geo.part(parent, "ContainerBack", Vector3.new(size.X, size.Y, 0.3), cf * CFrame.new(0, 0, hz - 0.15), props)
	Geo.part(parent, "ContainerSide", Vector3.new(0.3, size.Y, size.Z), cf * CFrame.new(-hx + 0.15, 0, 0), props)
	Geo.part(parent, "ContainerSide", Vector3.new(0.3, size.Y, size.Z), cf * CFrame.new(hx - 0.15, 0, 0), props)
	Geo.part(parent, "ContainerRoof", Vector3.new(size.X, 0.3, size.Z), cf * CFrame.new(0, hy - 0.15, 0), props)
	Geo.part(parent, "ContainerFloor", Vector3.new(size.X, 0.3, size.Z), cf * CFrame.new(0, -hy + 0.15, 0), { Color = WOOD, Material = Enum.Material.WoodPlanks })
	if not openFront then
		Geo.part(parent, "ContainerDoor", Vector3.new(size.X, size.Y, 0.3), cf * CFrame.new(0, 0, -hz + 0.15), props)
	end
	-- Nervures
	for k = -3, 3 do
		Geo.part(parent, "Rib", Vector3.new(0.15, size.Y, 0.35), cf * CFrame.new(k * size.X / 7.5, 0, hz), { Color = color:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Metal, CanCollide = false })
	end
end

local function stringLights(parent: Instance, a: Vector3, b: Vector3, count: number)
	for k = 0, count do
		local t = k / count
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * 1.6, 0)
		local bulb = Geo.ball(parent, "Bulb", p, 0.5, {
			Color = ({ Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 150, 90), Color3.fromRGB(150, 220, 255) })[(k % 3) + 1],
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		-- Le hub est la zone sûre : guirlandes chaudes et généreuses, en contraste avec l'hôtel
		if k % 2 == 0 then
			Geo.light(bulb, Color3.fromRGB(255, 200, 140), 1.3, 15)
		end
	end
	Geo.part(parent, "Wire", Vector3.new(0.06, 0.06, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) - Vector3.new(0, 1, 0), { Color = Color3.fromRGB(20, 20, 20), CanCollide = false })
end

local function helicopter(parent: Instance, at: Vector3, yaw: number)
	local cf = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	local body = Color3.fromRGB(220, 60, 50)
	Geo.part(parent, "HeliBody", Vector3.new(6, 5, 10), cf * CFrame.new(0, 3.5, 0), { Color = body, Material = Enum.Material.Metal })
	local nose = Geo.part(parent, "HeliNose", Vector3.new(5.6, 4.6, 4.6), cf * CFrame.new(0, 3.3, -5.5), { Color = body, Material = Enum.Material.Metal })
	nose.Shape = Enum.PartType.Ball
	Geo.part(parent, "HeliGlass", Vector3.new(5, 2.4, 3.4), cf * CFrame.new(0, 4.4, -6.2), { Color = Color3.fromRGB(120, 170, 200), Material = Enum.Material.Glass, Transparency = 0.3 })
	Geo.part(parent, "HeliTail", Vector3.new(1.2, 1.4, 12), cf * CFrame.new(0, 4.6, 10), { Color = body, Material = Enum.Material.Metal })
	Geo.part(parent, "HeliFin", Vector3.new(0.3, 3.4, 2), cf * CFrame.new(0, 6, 15.5), { Color = Color3.fromRGB(240, 240, 240), Material = Enum.Material.Metal })
	Geo.part(parent, "HeliStripe", Vector3.new(6.05, 0.8, 10.05), cf * CFrame.new(0, 2.6, 0), { Color = Color3.fromRGB(240, 240, 240), Material = Enum.Material.Metal, CanCollide = false })
	for _, side in { -1, 1 } do
		Geo.part(parent, "Skid", Vector3.new(0.4, 0.4, 11), cf * CFrame.new(side * 3.4, 0.2, 0), { Color = STEEL, Material = Enum.Material.Metal })
		Geo.part(parent, "SkidStrut", Vector3.new(0.3, 1.4, 0.3), cf * CFrame.new(side * 3.2, 0.9, -3), { Color = STEEL, Material = Enum.Material.Metal })
		Geo.part(parent, "SkidStrut", Vector3.new(0.3, 1.4, 0.3), cf * CFrame.new(side * 3.2, 0.9, 3), { Color = STEEL, Material = Enum.Material.Metal })
	end
	Geo.part(parent, "RotorHub", Vector3.new(0.8, 1, 0.8), cf * CFrame.new(0, 6.5, 0), { Color = STEEL, Material = Enum.Material.Metal })
	for k = 0, 1 do
		Geo.part(parent, "Rotor", Vector3.new(0.6, 0.15, 22), cf * CFrame.new(0, 7, 0) * CFrame.Angles(0, math.rad(45 + k * 90), 0), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal, CanCollide = false })
	end
	Geo.plate(parent, "HeliLogo", (cf * CFrame.new(3.05, 4, 1)).Position, cf.RightVector, Vector2.new(5, 1.4), "RÉCUP & FILS", Color3.fromRGB(255, 255, 255), body)
end

-- Comptoir de Récup (boutique), partagé avec le port. shopCF : centre du conteneur,
-- ouverture vers son -Z local. Tag ShopCounter sur le comptoir.
function Hub.shop(parent: Instance, shopCF: CFrame)
	local lobby = parent
	container(lobby, shopCF, Vector3.new(18, 9, 9), ORANGE, true)
	local counter = Geo.part(lobby, "ShopCounter", Vector3.new(16, 3.4, 1.6), shopCF * CFrame.new(0, -2.8, -3.6), { Color = Color3.fromRGB(70, 50, 35), Material = Enum.Material.Wood })
	counter:AddTag("ShopCounter")
	Geo.part(lobby, "CounterTop", Vector3.new(16.4, 0.3, 2), shopCF * CFrame.new(0, -1, -3.6), { Color = STEEL, Material = Enum.Material.DiamondPlate })
	Geo.part(lobby, "Shelf", Vector3.new(16, 0.3, 2), shopCF * CFrame.new(0, -0.5, 3.2), { Color = WOOD, Material = Enum.Material.Wood })
	Geo.part(lobby, "Shelf", Vector3.new(16, 0.3, 2), shopCF * CFrame.new(0, 2, 3.2), { Color = WOOD, Material = Enum.Material.Wood })
	-- Trouvailles exposées (les vrais modèles du butin)
	local display = { "golden_toilet", "rgb_headset", "snow_globe", "singing_fish", "viral_plush", "energy_can", "jewel" }
	for k, id in display do
		local m = ItemModels.build(id, Color3.new(1, 1, 1))
		local shelfY = if k <= 4 then -0.35 else 2.15
		local xk = if k <= 4 then -6 + (k - 1) * 4 else -4 + (k - 5) * 4
		m:PivotTo(shopCF * CFrame.new(xk, shelfY, 3.2) * CFrame.Angles(0, math.rad(180), 0))
		m.Parent = lobby
	end
	local sign = Geo.plate(lobby, "ShopSign", (shopCF * CFrame.new(0, 5.6, -4.7)).Position, shopCF.LookVector, Vector2.new(16, 2.4), "COMPTOIR DE RÉCUP", Color3.fromRGB(255, 200, 80), Color3.fromRGB(30, 25, 20))
	Geo.light(sign, Color3.fromRGB(255, 190, 90), 2.5, 18)
	local lamp = Geo.part(lobby, "ShopLamp", Vector3.new(14, 0.3, 0.6), shopCF * CFrame.new(0, 4.1, 0), { Color = Color3.fromRGB(255, 230, 180), Material = Enum.Material.Neon, CanCollide = false })
	Geo.light(lamp, Color3.fromRGB(255, 225, 170), 2, 16)
	Geo.plate(lobby, "ShopHint", (shopCF * CFrame.new(0, -0.4, -4.45)).Position, shopCF.LookVector, Vector2.new(8, 0.9), "AMÉLIORATIONS · PAIEMENT EN CRÉDITS", Color3.fromRGB(255, 240, 200), Color3.fromRGB(70, 50, 35))
end

function Hub.build(): Model
	local existing = workspace:FindFirstChild("Lobby")
	if existing and existing:IsA("Model") then
		return existing
	end
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	local c = B.Origin + B.LobbyOffset
	local s = B.LobbySize
	local top = c.Y
	local x0, x1, z0, z1 = c.X - s.X / 2, c.X + s.X / 2, c.Z - s.Z / 2, c.Z + s.Z / 2
	local rng = Random.new(7)

	-- Tour engloutie : fût de béton avec bandeaux de fenêtres sombres
	Geo.box(lobby, "Tower", Vector3.new(x0 + 1, 0, z0 + 1), Vector3.new(x1 - 1, top - 1, z1 - 1), { Color = Color3.fromRGB(105, 108, 112), Material = Enum.Material.Concrete })
	for y = 10, top - 8, 9 do
		for _, z in { z0 + 0.95, z1 - 0.95 } do
			Geo.box(lobby, "TowerWindows", Vector3.new(x0 + 3, y, z - 0.1), Vector3.new(x1 - 3, y + 4, z + 0.1), { Color = Color3.fromRGB(35, 45, 55), Material = Enum.Material.Glass, Reflectance = 0.2 })
		end
		for _, x in { x0 + 0.95, x1 - 0.95 } do
			Geo.box(lobby, "TowerWindows", Vector3.new(x - 0.1, y, z0 + 3), Vector3.new(x + 0.1, y + 4, z1 - 3), { Color = Color3.fromRGB(35, 45, 55), Material = Enum.Material.Glass, Reflectance = 0.2 })
		end
	end
	-- Toit-terrasse : dalle, parapet, planchers de chantier
	Geo.box(lobby, "Deck", Vector3.new(x0, top - 1, z0), Vector3.new(x1, top, z1), { Color = Color3.fromRGB(120, 118, 115), Material = Enum.Material.Concrete })
	local parapet = { Color = Color3.fromRGB(130, 128, 124), Material = Enum.Material.Concrete }
	Geo.box(lobby, "Parapet", Vector3.new(x0, top, z0), Vector3.new(x1, top + 3, z0 + 1), parapet)
	Geo.box(lobby, "Parapet", Vector3.new(x0, top, z1 - 1), Vector3.new(x1, top + 3, z1), parapet)
	Geo.box(lobby, "Parapet", Vector3.new(x0, top, z0), Vector3.new(x0 + 1, top + 3, z1), parapet)
	-- Côté hôtel (Est) : parapet ouvert au centre pour la navette
	Geo.box(lobby, "Parapet", Vector3.new(x1 - 1, top, z0), Vector3.new(x1, top + 3, c.Z - 6), parapet)
	Geo.box(lobby, "Parapet", Vector3.new(x1 - 1, top, c.Z + 6), Vector3.new(x1, top + 3, z1), parapet)
	for k = 0, 5 do
		Geo.box(lobby, "Planks", Vector3.new(x0 + 4 + k * 4.2, top, z0 + 6), Vector3.new(x0 + 7.8 + k * 4.2, top + 0.15, z1 - 18), { Color = WOOD:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25)), Material = Enum.Material.WoodPlanks })
	end

	-- Coin des récupérateurs (Ouest) : tentes, baril-brasero, caisses
	for k, dz in { -9, 3 } do
		local tc = Vector3.new(x0 + 9, top + 3.5, c.Z + dz)
		for _, yaw in { 90, -90 } do
			local tent = Geo.part(lobby, "Tent", Vector3.new(9, 7, 4.5), CFrame.new(tc) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, 0, -2.25), {
				Color = if k == 1 then Color3.fromRGB(70, 110, 70) else Color3.fromRGB(60, 100, 150),
				Material = Enum.Material.Fabric,
			})
			tent.Shape = Enum.PartType.Wedge
		end
	end
	local barrel = Geo.cylinder(lobby, "FireBarrel", Vector3.new(x0 + 18, top + 1.6, c.Z - 3), 1.3, 3.2, { Color = RUST, Material = Enum.Material.CorrodedMetal })
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = barrel
	local fireLight = Geo.light(barrel, Color3.fromRGB(255, 150, 70), 2.6, 22, true)
	barrel:AddTag("Flicker")
	fireLight.Name = "FireLight"
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + 0.4
		Geo.box(lobby, "Crate", Vector3.new(x0 + 18 + math.cos(a) * 4 - 0.9, top, c.Z - 3 + math.sin(a) * 4 - 0.9), Vector3.new(x0 + 18 + math.cos(a) * 4 + 0.9, top + 1.6, c.Z - 3 + math.sin(a) * 4 + 0.9), { Color = WOOD, Material = Enum.Material.Wood })
	end
	Geo.marker(lobby, "LobbySpawn", "LobbySpawn", Vector3.new(x0 + 20, top + 3, c.Z + 4))

	-- Comptoir de Récup (boutique) : conteneur ouvert, enseigne néon, étagères de trouvailles
	Hub.shop(lobby, CFrame.new(c.X - 4, top + 4.5, z1 - 7)) -- ouverture vers le Sud

	-- Conteneurs empilés (décor) et grue
	container(lobby, CFrame.new(x0 + 8, top + 4.5, z1 - 6) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(14, 9, 8), Color3.fromRGB(40, 90, 140), false)
	container(lobby, CFrame.new(x0 + 8, top + 13.5, z1 - 6) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(14, 9, 8), Color3.fromRGB(160, 40, 40), false)
	local craneBase = Vector3.new(x0 + 6, top, z0 + 6)
	Geo.box(lobby, "CraneMast", craneBase + Vector3.new(-1, 0, -1), craneBase + Vector3.new(1, 30, 1), { Color = Color3.fromRGB(230, 180, 40), Material = Enum.Material.Metal })
	Geo.part(lobby, "CraneJib", Vector3.new(1.4, 1.4, 40), CFrame.lookAt(craneBase + Vector3.new(0, 30, 0), craneBase + Vector3.new(30, 30, 25)) * CFrame.new(0, 0, -14), { Color = Color3.fromRGB(230, 180, 40), Material = Enum.Material.Metal })
	local beacon = Geo.ball(lobby, "CraneBeacon", craneBase + Vector3.new(0, 31, 0), 0.9, { Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon })
	beacon:AddTag("Flicker")

	-- Grand panneau « Récup & Fils » tourné vers les joueurs
	local boardPos = Vector3.new(c.X + 6, top + 9, z0 + 3)
	Geo.box(lobby, "BoardPost", boardPos + Vector3.new(-12, -9, -0.3), boardPos + Vector3.new(-11.4, 3, 0.3), { Color = STEEL, Material = Enum.Material.Metal })
	Geo.box(lobby, "BoardPost", boardPos + Vector3.new(11.4, -9, -0.3), boardPos + Vector3.new(12, 3, 0.3), { Color = STEEL, Material = Enum.Material.Metal })
	Geo.plate(lobby, "CompanyBoard", boardPos, Vector3.new(0, 0, 1), Vector2.new(24, 5), "RÉCUP & FILS\nSauvetage (presque) légal depuis la Grande Marée", Color3.fromRGB(255, 235, 200), Color3.fromRGB(150, 60, 30))
	-- Tableau des contrats (lore + règles)
	local noticePos = Vector3.new(x0 + 22, top + 4, z0 + 1.6)
	Geo.box(lobby, "NoticeBoard", noticePos + Vector3.new(-4.5, -3, -0.3), noticePos + Vector3.new(4.5, 3, 0.3), { Color = Color3.fromRGB(110, 80, 50), Material = Enum.Material.Wood })
	Geo.plate(lobby, "NoticeText", noticePos + Vector3.new(0, 0, 0.45), Vector3.new(0, 0, 1), Vector2.new(8.4, 5.4), "CONTRAT DU JOUR\nGrand Hôtel Marée · 6 étages\n\n• Chaque étage est verrouillé : fouille !\n• Sortie de secours : balcon du 3e\n• Toit : batterie → radio → hélico\n\n« Ramenez du butin, pas des excuses. » — Le Patron", Color3.fromRGB(40, 30, 20), Color3.fromRGB(235, 225, 195))

	-- Hélistation du camp : l'hélicoptère de secours ramène les équipes ici
	local hp = Vector3.new(c.X + 8, top, c.Z - 8)
	Geo.cylinder(lobby, "CampHelipad", hp + Vector3.new(0, 0.1, 0), 9, 0.2, { Color = Color3.fromRGB(60, 62, 66), CanCollide = false })
	Geo.plate(lobby, "CampHelipadH", hp + Vector3.new(0, 0.25, 0), Vector3.new(0, 1, 0), Vector2.new(7, 7), "H", Color3.fromRGB(255, 220, 90), Color3.fromRGB(60, 62, 66))
	helicopter(lobby, hp + Vector3.new(0, 0.2, 0), math.rad(-60))

	-- Navette vers l'hôtel (départ des expéditions), côté Est
	local start = Geo.box(lobby, "StartPad", Vector3.new(x1 - 9, top, c.Z - 5), Vector3.new(x1 - 1, top + 0.3, c.Z + 5), { Color = Color3.fromRGB(60, 220, 120), Material = Enum.Material.Neon }) :: Part
	start:AddTag("LobbyStart")
	Geo.box(lobby, "Gangway", Vector3.new(x1, top - 0.5, c.Z - 3), Vector3.new(x1 + 10, top - 0.2, c.Z + 3), { Color = STEEL, Material = Enum.Material.DiamondPlate })
	Geo.plate(lobby, "StartSign", Vector3.new(x1 - 5, top + 7, c.Z - 6), Vector3.new(-1, 0, 0), Vector2.new(9, 2), "NAVETTE · HÔTEL", NEON_GREEN)
	Geo.box(lobby, "StartSignPost", Vector3.new(x1 - 5.2, top, c.Z - 6.2), Vector3.new(x1 - 4.8, top + 6, c.Z - 5.8), { Color = STEEL, Material = Enum.Material.Metal })
	local spot = Geo.box(lobby, "Searchlight", Vector3.new(x1 - 3, top, c.Z + 9), Vector3.new(x1 - 1, top + 2, c.Z + 11), { Color = STEEL, Material = Enum.Material.Metal }) :: Part
	local sl = Instance.new("SpotLight")
	sl.Face = Enum.NormalId.Right
	sl.Range = 60
	sl.Angle = 40
	sl.Brightness = 3
	sl.Color = Color3.fromRGB(230, 240, 255)
	sl.Parent = spot

	-- Guirlandes lumineuses entre des poteaux
	local poles = {
		Vector3.new(x0 + 3, top, c.Z + 12),
		Vector3.new(c.X - 10, top, c.Z + 10),
		Vector3.new(c.X + 14, top, c.Z + 12),
		Vector3.new(x1 - 3, top, c.Z + 16),
	}
	for k, p in poles do
		Geo.box(lobby, "LightPole", p + Vector3.new(-0.2, 0, -0.2), p + Vector3.new(0.2, 9, 0.2), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal })
		if k > 1 then
			stringLights(lobby, poles[k - 1] + Vector3.new(0, 9, 0), p + Vector3.new(0, 9, 0), 10)
		end
	end

	lobby.Parent = workspace
	Geo.cleanZFighting(lobby)
	return lobby
end

-- Briques de décor réutilisées par le port
Hub.container = container
Hub.stringLights = stringLights
Hub.helicopter = helicopter

return Hub
