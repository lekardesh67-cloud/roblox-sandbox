--!strict
-- Lot 2 : calques des paliers 2 à 5 de la propriété (cumulatifs), construits dans le repère
-- local de la parcelle (voir Property.luau : -Z = façade). Exportés dans
-- assets/server/StandTiers.rbxm ; Displays les clone et les pose sur TierOrigin.
--   Pièces taguées Accent / AccentSoft : recolorées à la couleur de chaque propriétaire.
--   Pièces taguées Marquee (attribut Phase) : ampoules qui clignotent (client PortMood).
-- Dans Studio : require(game.ServerStorage.HubTools.Tiers).build()

local Kit = require(script.Parent.Kit)
local L = require(script.Parent.Layout)

local Tiers = {}

local C = L.C
local CREAM = C.Cream
local BRASS = C.Brass
local WOOD = C.Wood
local WOOD_DARK = Color3.fromRGB(112, 74, 46)
local STUCCO = Color3.fromRGB(250, 244, 230)
local VELVET = Color3.fromRGB(150, 28, 40)
local DEFAULT_ACCENT = C.Coral

local I = CFrame.identity

local function layer(folder: Folder, n: number, name: string): Model
	local m = Kit.model(folder, `Tier{n}`)
	m:SetAttribute("Tier", n)
	m:SetAttribute("TierName", name)
	Kit.marker(m, "Origin", I)
	-- Pivot sur Origin par WorldPivot (une valeur, fixée dans build) et non PrimaryPart (une
	-- référence) : la synchronisation Rojo efface les références des .rbxm (sprint 03A.1).
	-- Displays remet quand même Origin en PrimaryPart avant chaque pose.
	return m
end

local function light(part: BasePart, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color or part.Color
	l.Shadows = false
	l.Parent = part
end

-- Petit buisson fleuri (mesh généré si présent dans les outils, sinon boules)
local function bush(m: Model, at: CFrame, scale: number)
	local assets = game:GetService("ServerStorage"):FindFirstChild("StudioAssets")
	local meshes = assets and assets:FindFirstChild("HubMeshes")
	local src = meshes and meshes:FindFirstChild("Hibiscus")
	if src then
		local b = src:Clone()
		b:ScaleTo(scale)
		b:PivotTo(at)
		b.Parent = m
		return
	end
	Kit.ball(m, "Leaves", (at * CFrame.new(0, 0.7 * scale, 0)).Position, 1.8 * scale, { Color = C.Green, Material = Enum.Material.Grass, CanCollide = false })
	Kit.ball(m, "Flower", (at * CFrame.new(0.4, 1.3 * scale, -0.3)).Position, 0.5 * scale, { Color = C.Coral, CanCollide = false })
end

-- 2. STAND ORGANISÉ : poteaux, auvent rayé, lambrequin festonné, guirlande, plantes
local function tier2(folder: Folder)
	local m = layer(folder, 2, "Stand organisé")
	local frontY, backY, zf, zb = 6.9, 7.9, -6.6, 6.0
	for _, x in { -7.3, 7.3 } do
		Kit.part(m, "Post", Vector3.new(0.5, frontY, 0.5), I * CFrame.new(x, frontY / 2, zf + 0.3), { Color = CREAM, Material = Enum.Material.Wood })
		Kit.part(m, "Post", Vector3.new(0.5, backY, 0.5), I * CFrame.new(x, backY / 2, zb - 0.3), { Color = CREAM, Material = Enum.Material.Wood })
		Kit.part(m, "PostFoot", Vector3.new(0.8, 0.4, 0.8), I * CFrame.new(x, 0.5, zf + 0.3), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	-- Auvent : 8 bandes alternées accent / crème, en pente vers la rue
	local len = math.sqrt((zb - zf) ^ 2 + (backY - frontY) ^ 2)
	local tilt = math.atan2(backY - frontY, zb - zf)
	for k = 0, 7 do
		local x = -7 + k * 2
		local accent = k % 2 == 0
		Kit.part(m, "Awning", Vector3.new(2, 0.16, len + 0.6), I * CFrame.new(x, (frontY + backY) / 2 + 0.25, (zf + zb) / 2) * CFrame.Angles(tilt, 0, 0), {
			Color = if accent then DEFAULT_ACCENT else CREAM,
			Material = Enum.Material.Fabric,
			Tags = if accent then { "Accent" } else nil,
			CastShadow = true,
		})
		-- Feston : demi-disque sous le bord de l'auvent
		local scallop = Kit.cyl(m, "Scallop", 0.12, 1.7, I * CFrame.new(x, frontY - 0.3, zf - 0.38) * CFrame.Angles(0, math.rad(90), 0), {
			Color = if accent then DEFAULT_ACCENT else CREAM,
			Material = Enum.Material.Fabric,
			Tags = if accent then { "Accent" } else nil,
			CanCollide = false,
		})
		_ = scallop
	end
	Kit.part(m, "Valance", Vector3.new(16.2, 1.2, 0.14), I * CFrame.new(0, frontY + 0.3, zf - 0.47), { Color = DEFAULT_ACCENT, Material = Enum.Material.Fabric, Tags = { "Accent" }, CanCollide = false })
	-- Guirlande d'ampoules le long du lambrequin
	for k = 0, 11 do
		local x = -6.6 + k * 1.2
		local y = frontY - 1.4 - math.sin(k / 11 * math.pi) * 0.3
		local bulb = Kit.ball(m, "Bulb", Vector3.new(x, y, zf - 0.6), 0.28, { Color = Color3.fromHSV((k * 0.11) % 1, 0.35, 1), Material = Enum.Material.Neon, CanCollide = false })
		if k % 4 == 2 then
			light(bulb, 7, 0.5)
		end
	end
	-- Plantes en pot de part et d'autre de l'entrée
	for _, x in { -6.4, 6.4 } do
		Kit.post(m, "Pot", Vector3.new(x, 0.3, -11), 1.2, 1.3, { Color = Color3.fromRGB(205, 110, 70), Material = Enum.Material.Slate })
		bush(m, I * CFrame.new(x, 1.5, -11), 0.42)
	end
	return m
end

-- 3. BOUTIQUE DE COLLECTION : murs latéraux à clins, volets, jardinières, lanternes, tapis
local function tier3(folder: Folder)
	local m = layer(folder, 3, "Boutique de collection")
	for _, side in { -1, 1 } do
		local x = side * 7.85
		-- Clins : 5 planches superposées, légèrement débordantes (relief, sans z-fighting)
		for k = 0, 4 do
			Kit.part(m, "Clapboard", Vector3.new(0.3 + (k % 2) * 0.08, 1.42, 12.4), I * CFrame.new(x, 0.71 + k * 1.4, -0.2), {
				Color = DEFAULT_ACCENT:Lerp(CREAM, 0.6),
				Material = Enum.Material.WoodPlanks,
				Tags = { "AccentSoft" },
			})
		end
		Kit.part(m, "WallCap", Vector3.new(0.5, 0.3, 12.6), I * CFrame.new(x, 7.1, -0.2), { Color = CREAM, Material = Enum.Material.Wood })
		-- Fenêtre décorative côté rue voisine : cadre, volets, jardinière fleurie
		local out = side * 8.05
		Kit.part(m, "WindowFrame", Vector3.new(0.12, 2.6, 2.4), I * CFrame.new(out, 4, -1.5), { Color = CREAM, CanCollide = false })
		Kit.part(m, "WindowGlass", Vector3.new(0.1, 2.2, 2), I * CFrame.new(out + side * 0.02, 4, -1.5), { Color = Color3.fromRGB(140, 200, 220), Reflectance = 0.25, CanCollide = false })
		for _, dz in { -1.9, 1.9 } do
			Kit.part(m, "Shutter", Vector3.new(0.12, 2.6, 1.2), I * CFrame.new(out + side * 0.04, 4, -1.5 + dz), { Color = DEFAULT_ACCENT, Material = Enum.Material.WoodPlanks, Tags = { "Accent" }, CanCollide = false })
		end
		Kit.part(m, "FlowerBox", Vector3.new(0.6, 0.5, 2.6), I * CFrame.new(out + side * 0.3, 2.5, -1.5), { Color = WOOD, Material = Enum.Material.Wood, CanCollide = false })
		for k = 0, 3 do
			Kit.ball(m, "Flower", Vector3.new(out + side * 0.35, 2.95, -2.5 + k * 0.66), 0.42, { Color = if k % 2 == 0 then C.Coral else Color3.fromRGB(255, 200, 70), CanCollide = false })
		end
		-- Lanterne sur le poteau avant
		local lantern = Kit.part(m, "Lantern", Vector3.new(0.5, 0.7, 0.5), I * CFrame.new(side * 6.75, 5.2, -6.3), { Color = Color3.fromRGB(255, 214, 120), Material = Enum.Material.Neon, CanCollide = false })
		Kit.part(m, "LanternCap", Vector3.new(0.7, 0.15, 0.7), I * CFrame.new(side * 6.75, 5.62, -6.3), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		Kit.part(m, "LanternArm", Vector3.new(0.5, 0.1, 0.1), I * CFrame.new(side * 7.05, 5.75, -6.3), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		light(lantern, 10, 0.9)
	end
	-- Tapis de la rue jusqu'à la table
	Kit.part(m, "Carpet", Vector3.new(3.2, 0.05, 7.4), I * CFrame.new(0, 0.33, -8.3), { Color = VELVET, Material = Enum.Material.Fabric, CanCollide = false })
	Kit.part(m, "CarpetEdge", Vector3.new(3.5, 0.04, 7.6), I * CFrame.new(0, 0.32, -8.3), { Color = BRASS, Material = Enum.Material.Fabric, CanCollide = false })
	-- Enseigne en potence « BOUTIQUE », accrochée au poteau gauche
	local sign = Kit.part(m, "ShopSign", Vector3.new(0.15, 1, 2.8), I * CFrame.new(-8.6, 5.8, -7.6), { Color = WOOD_DARK, Material = Enum.Material.Wood, CanCollide = false })
	Kit.part(m, "ShopSignArm", Vector3.new(0.12, 0.12, 3.2), I * CFrame.new(-8.6, 6.4, -7.3), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	Kit.text(sign, "BOUTIQUE", Color3.fromRGB(255, 226, 150), { Face = Enum.NormalId.Left, PixelsPerStud = 50 })
	Kit.text(sign, "BOUTIQUE", Color3.fromRGB(255, 226, 150), { Name = "Label2", Face = Enum.NormalId.Right, PixelsPerStud = 50 })
	return m
end

-- 4. GALERIE : portique Art déco (pilastres en stuc, bandeau à gradins), vitrine,
-- projecteurs sur l'étalage, cordons de velours
local function tier4(folder: Folder)
	local m = layer(folder, 4, "Galerie")
	local zf = -7.05
	for _, side in { -1, 1 } do
		local x = side * 7.55
		Kit.part(m, "Pilaster", Vector3.new(1.3, 10.6, 1.1), I * CFrame.new(x, 5.3, zf), { Color = STUCCO, Material = Enum.Material.Plaster })
		Kit.part(m, "PilasterFlute", Vector3.new(0.25, 9.4, 0.1), I * CFrame.new(x, 5.4, zf - 0.58), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		Kit.part(m, "PilasterBase", Vector3.new(1.6, 0.8, 1.4), I * CFrame.new(x, 0.7, zf), { Color = Color3.fromRGB(60, 120, 130), Material = Enum.Material.Marble })
		Kit.part(m, "PilasterCap", Vector3.new(1.7, 0.5, 1.5), I * CFrame.new(x, 10.85, zf), { Color = BRASS, Material = Enum.Material.Metal })
		-- Cordons de velours entre deux potelets dorés, de part et d'autre de l'entrée
		for _, z in { -11.2, -8.2 } do
			Kit.post(m, "Stanchion", Vector3.new(side * 2.4, 0.3, z), 2.4, 0.3, { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
			Kit.ball(m, "StanchionTop", Vector3.new(side * 2.4, 2.8, z), 0.45, { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		end
		Kit.beam(m, "Rope", Vector3.new(side * 2.4, 2.3, -11.2), Vector3.new(side * 2.4, 2.3, -8.2), 0.16, 0.16, { Color = VELVET, Material = Enum.Material.Fabric, CanCollide = false })
		-- Projecteur sous l'auvent, braqué sur la table
		local spot = Kit.cyl(m, "Spot", 0.6, 0.45, I * CFrame.new(side * 3.4, 6.4, -5.2), { Color = Color3.fromRGB(40, 40, 46), Material = Enum.Material.Metal, CanCollide = false })
		spot.CFrame = CFrame.lookAt(spot.Position, Vector3.new(side * 1.2, 2.6, -3)) * CFrame.Angles(0, math.rad(-90), 0)
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Left
		sl.Range = 12
		sl.Angle = 60
		sl.Brightness = 2.5
		sl.Color = Color3.fromRGB(255, 240, 210)
		sl.Shadows = false
		sl.Parent = spot
	end
	-- Bandeau à gradins au-dessus de l'auvent
	-- 16,2 de large : ses bouts restent dans les pilastres (16,4 doublait leur face extérieure)
	Kit.part(m, "Frieze", Vector3.new(16.2, 2.6, 0.8), I * CFrame.new(0, 9.3, zf), { Color = STUCCO, Material = Enum.Material.Plaster })
	Kit.part(m, "FriezeLine", Vector3.new(16.5, 0.18, 0.1), I * CFrame.new(0, 8.3, zf - 0.43), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	Kit.part(m, "FriezeLine", Vector3.new(16.5, 0.18, 0.1), I * CFrame.new(0, 10.3, zf - 0.43), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	Kit.part(m, "FriezeBand", Vector3.new(16.5, 0.7, 0.1), I * CFrame.new(0, 9.3, zf - 0.42), { Color = DEFAULT_ACCENT, Tags = { "Accent" }, CanCollide = false })
	local steps = { { 9, 0.9 }, { 6.2, 0.8 }, { 3.6, 0.8 } }
	local y = 10.6
	for _, s in steps do
		Kit.part(m, "Ziggurat", Vector3.new(s[1], s[2], 0.8), I * CFrame.new(0, y + s[2] / 2, zf), { Color = STUCCO, Material = Enum.Material.Plaster })
		Kit.part(m, "ZigguratLine", Vector3.new(s[1] + 0.05, 0.12, 0.1), I * CFrame.new(0, y + s[2] - 0.06, zf - 0.42), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		y += s[2]
	end
	m:SetAttribute("CrownTop", y)
	-- Vitrine sur la table : arêtes dorées et verre léger (pas de matériau Glass : il masque
	-- les objets lumineux placés derrière)
	local w, h, d = 7.9, 2.1, 2.7
	local base = I * CFrame.new(0, 2.5 + h / 2, -3)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(m, "CaseEdge", Vector3.new(0.12, h, 0.12), base * CFrame.new(sx * w / 2, 0, sz * d / 2), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		end
	end
	Kit.part(m, "CaseTop", Vector3.new(w + 0.1, 0.12, d + 0.1), base * CFrame.new(0, h / 2, 0), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	for _, sz in { -1, 1 } do
		Kit.part(m, "CasePane", Vector3.new(w, h, 0.05), base * CFrame.new(0, 0, sz * d / 2), { Color = Color3.fromRGB(210, 240, 250), Transparency = 0.82, Reflectance = 0.15, CanCollide = false, CastShadow = false })
	end
	return m
end

-- 5. EXPOSITION PRESTIGIEUSE : soleil Art déco, étoile, oriflammes, tapis rouge, ampoules
local function tier5(folder: Folder, crownTop: number)
	local m = layer(folder, 5, "Exposition prestigieuse")
	local zf = -7.05
	-- Soleil levant : éventail de rayons dorés au sommet du portique
	local center = Vector3.new(0, crownTop, zf)
	for k = 0, 8 do
		local a = math.rad(-80 + k * 20)
		local len = if k % 2 == 0 then 3.4 else 2.6
		local dir = Vector3.new(math.sin(a), math.cos(a), 0)
		Kit.part(m, "Ray", Vector3.new(0.35, len, 0.3), CFrame.new(center + dir * (len / 2 + 0.3), center + dir * (len / 2 + 0.3) + Vector3.new(0, 0, -1)) * CFrame.Angles(0, 0, -a), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	end
	Kit.cyl(m, "SunDisc", 0.5, 2, CFrame.new(center + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, math.rad(90), 0), { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
	-- Étoile au sommet, qui scintille
	local starAt = center + Vector3.new(0, 4.6, 0)
	local star = Kit.part(m, "Star", Vector3.new(1.3, 1.3, 0.25), CFrame.new(starAt) * CFrame.Angles(0, 0, math.rad(45)), { Color = Color3.fromRGB(255, 222, 110), Material = Enum.Material.Neon, CanCollide = false })
	Kit.part(m, "Star", Vector3.new(1.3, 1.3, 0.25), CFrame.new(starAt), { Color = Color3.fromRGB(255, 222, 110), Material = Enum.Material.Neon, CanCollide = false })
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Rate = 5
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(0.3, 0)
	sparkle.LightEmission = 1
	sparkle.Color = ColorSequence.new(BRASS)
	sparkle.Parent = star
	-- Ampoules sur le bandeau (clignotent, tag Marquee)
	for k = 0, 13 do
		local bulb = Kit.ball(m, "MarqueeBulb", Vector3.new(-7.15 + k * 1.1, 8.0, zf - 0.5), 0.32, { Color = Color3.fromRGB(255, 236, 170), Material = Enum.Material.Neon, CanCollide = false, Tags = { "Marquee" }, Attrs = { Phase = k % 2 } })
		_ = bulb
	end
	-- Oriflammes sur les pilastres
	for _, side in { -1, 1 } do
		local x = side * 7.55
		Kit.post(m, "FlagPole", Vector3.new(x, 11.1, zf), 4.6, 0.2, { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		Kit.ball(m, "FlagFinial", Vector3.new(x, 15.8, zf), 0.4, { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		Kit.part(m, "Flag", Vector3.new(1.8, 1.2, 0.06), I * CFrame.new(x + side * 0.95, 14.9, zf), { Color = if side < 0 then DEFAULT_ACCENT else BRASS, Material = Enum.Material.Fabric, Tags = if side < 0 then { "Accent" } else nil, CanCollide = false })
	end
	-- Tapis rouge sur la terrasse et urnes dorées fleuries
	Kit.part(m, "RedCarpet", Vector3.new(3.6, 0.06, 5.6), I * CFrame.new(0, 0.36, -9.4), { Color = Color3.fromRGB(190, 30, 40), Material = Enum.Material.Fabric, CanCollide = false })
	for _, side in { -1, 1 } do
		Kit.post(m, "Urn", Vector3.new(side * 4.2, 0.3, -11.4), 1.3, 1.1, { Color = BRASS, Material = Enum.Material.Metal })
		Kit.post(m, "UrnLip", Vector3.new(side * 4.2, 1.6, -11.4), 0.25, 1.5, { Color = BRASS, Material = Enum.Material.Metal, CanCollide = false })
		bush(m, I * CFrame.new(side * 4.2, 1.8, -11.4), 0.38)
	end
	return m
end

function Tiers.build(): Folder
	local old = workspace:FindFirstChild("StandTiers")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "StandTiers"
	tier2(folder)
	tier3(folder)
	local t4 = tier4(folder)
	tier5(folder, (t4:GetAttribute("CrownTop") :: number?) or 13)
	-- Pivot de chaque calque sur son Origin, une fois toutes les pièces posées
	for _, m in folder:GetChildren() do
		local origin = m:FindFirstChild("Origin")
		if m:IsA("Model") and origin and origin:IsA("BasePart") then
			m.WorldPivot = origin.CFrame
		end
	end
	folder.Parent = workspace
	return folder
end

return Tiers
