--!strict
-- Lot 2 : la propriété de collectionneur, socle commun aux 20 emplacements (palier 1, « Petite
-- table »). Les paliers 2 à 5 sont des calques à part (Tiers.luau, StandTiers.rbxm) que
-- src/lobby/Displays.luau pose par-dessus, sur le repère TierOrigin.
--
-- Repère local (plot.cf) : origine au centre de la parcelle, au niveau des pavés ; -Z = façade
-- (côté rue), X = largeur. Parcelle 16 × 24 :
--   z -12 .. -6  terrasse ouverte (les visiteurs approchent, panneau, lutrin, caisse)
--   z  -6 .. +6  salle d'exposition : 5 meubles de 4 emplacements (StandSlot 1..20)
--                  1 table centrale (toujours là) · 2 et 3 gradins latéraux · 4 et 5 étagères du fond
--   z  +6 .. +12 atelier de restauration réservé (fermé, WorkshopSlot) : mécanique à venir
-- Contrat avec Displays : modèle tagué Stand (Index), Counter / CounterTop (invites du
-- propriétaire et 👍), StandTill (caisse, TillGui), SignAnchor (Sign : Title, Info, Rate),
-- SignBoard (BoardGui.Text), ShelfGlow1/2, Display1..5, Lectern, TierOrigin.

local Kit = require(script.Parent.Kit)
local L = require(script.Parent.Layout)

local Property = {}

local C = L.C
local WOOD = C.Wood
local WOOD_LIGHT = Color3.fromRGB(196, 150, 104)
local WOOD_DARK = Color3.fromRGB(112, 74, 46)
local CREAM = C.Cream
local INK = Color3.fromRGB(46, 38, 34)

-- Couleur d'accent par propriété (personnalisable plus tard) : auvents, nappe, liserés
Property.Accents = { C.Coral, C.Lagoon, C.Buoy, C.Green, C.Ocean, Color3.fromRGB(236, 120, 170), C.Brass, Color3.fromRGB(140, 110, 220) }

local SLOT_SIZE = Vector3.new(1.4, 0.12, 1.4)
local FIT = 1.5 -- taille des objets exposés (studs), lue par Displays

local function sign(anchor: BasePart)
	local b = Instance.new("BillboardGui")
	b.Name = "Sign"
	b.Size = UDim2.fromScale(8, 2.6)
	b.MaxDistance = 80
	b.LightInfluence = 0
	b.Enabled = false
	local function line(name: string, y: number, h: number, color: Color3, stroke: number)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0, y)
		t.Size = UDim2.fromScale(1, h)
		t.FontFace = Kit.Font
		t.TextScaled = true
		t.TextColor3 = color
		t.Text = ""
		local s = Instance.new("UIStroke")
		s.Thickness = stroke
		s.Color = INK
		s.Parent = t
		t.Parent = b
	end
	line("Title", 0, 0.44, Color3.fromRGB(255, 244, 220), 2.5)
	line("Info", 0.46, 0.27, Color3.fromRGB(255, 214, 120), 2)
	line("Rate", 0.75, 0.25, Color3.fromRGB(150, 255, 200), 2)
	b.Parent = anchor
end

local function tillGui(till: BasePart)
	local b = Instance.new("BillboardGui")
	b.Name = "TillGui"
	b.Size = UDim2.fromScale(3.4, 0.9)
	b.StudsOffset = Vector3.new(0, 1.3, 0)
	b.MaxDistance = 40
	b.LightInfluence = 0
	b.Enabled = false
	local t = Instance.new("TextLabel")
	t.Name = "Amount"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.fromRGB(34, 30, 28)
	t.BackgroundTransparency = 0.15
	t.FontFace = Kit.Font
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 214, 90)
	t.Text = "💰 —"
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.3, 0)
	c.Parent = t
	t.Parent = b
	b.Parent = till
end

-- Emplacement d'exposition, tourné vers rel (direction vers laquelle l'objet regarde, en local)
local function slot(parent: Instance, cf: CFrame, index: number, at: Vector3, facing: Vector3)
	local p = Kit.part(parent, "SlotPad", SLOT_SIZE, cf * CFrame.lookAt(at, at + facing), {
		Color = Color3.fromRGB(120, 30, 40),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Tags = { "StandSlot" },
		Attrs = { Slot = index, Fit = FIT },
	})
	return p
end

-- 1. Table centrale : 4 emplacements en ligne, face à la rue
local function tableUnit(m: Model, cf: CFrame, accent: Color3)
	local u = Kit.model(m, "Display1")
	local top = 2.5
	Kit.part(u, "TableTop", Vector3.new(7.6, 0.3, 2.4), cf * CFrame.new(0, top - 0.15, -3), { Color = WOOD_LIGHT, Material = Enum.Material.Wood })
	Kit.part(u, "Cloth", Vector3.new(7.7, 1.2, 2.5), cf * CFrame.new(0, top - 0.85, -3), { Color = accent, Material = Enum.Material.Fabric, Tags = { "Accent" } })
	Kit.part(u, "ClothHem", Vector3.new(7.75, 0.18, 2.55), cf * CFrame.new(0, top - 1.45, -3), { Color = CREAM, Material = Enum.Material.Fabric })
	for _, x in { -3.5, 3.5 } do
		for _, z in { -4, -2 } do
			Kit.part(u, "Leg", Vector3.new(0.3, top - 1.5, 0.3), cf * CFrame.new(x, (top - 1.5) / 2, z), { Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
	end
	for k, x in { -2.55, -0.85, 0.85, 2.55 } do
		slot(u, cf, k, Vector3.new(x, top + 0.06, -3), Vector3.new(0, 0, -1))
	end
	Kit.part(m, "ShelfGlow1", Vector3.new(7.4, 0.08, 0.08), cf * CFrame.new(0, top - 0.2, -4.27), { Color = Color3.fromRGB(255, 196, 130), Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = false })
	Kit.part(m, "ShelfGlow2", Vector3.new(7.4, 0.08, 0.08), cf * CFrame.new(0, top - 0.2, -1.73), { Color = Color3.fromRGB(255, 196, 130), Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = false })
end

-- 2 et 3. Gradins latéraux (deux marches de deux emplacements), tournés vers le centre ;
-- placés en retrait de la table pour laisser une allée vers les étagères du fond
local function sideUnit(m: Model, cf: CFrame, side: number, first: number)
	local u = Kit.model(m, if side < 0 then "Display2" else "Display3")
	local x0 = side * 5.4
	local x1 = side * 6.7
	Kit.part(u, "StepLow", Vector3.new(1.3, 1.8, 5.4), cf * CFrame.new(x0, 0.9, 1), { Color = WOOD_LIGHT, Material = Enum.Material.WoodPlanks })
	Kit.part(u, "StepHigh", Vector3.new(1.3, 3.2, 5.4), cf * CFrame.new(x1, 1.6, 1), { Color = WOOD_LIGHT, Material = Enum.Material.WoodPlanks })
	Kit.part(u, "StepTrim", Vector3.new(0.12, 0.2, 5.45), cf * CFrame.new(x0 - side * 0.66, 1.75, 1), { Color = C.Brass, Material = Enum.Material.Metal })
	local k = first
	for _, step in { { x0, 1.86 }, { x1, 3.26 } } do
		for _, z in { -0.4, 2.4 } do
			slot(u, cf, k, Vector3.new(step[1], step[2], z), Vector3.new(-side, 0, 0))
			k += 1
		end
	end
end

-- 4 et 5. Étagères contre le mur de l'atelier, de part et d'autre de sa porte
local function backUnit(m: Model, cf: CFrame, side: number, first: number)
	local u = Kit.model(m, if side < 0 then "Display4" else "Display5")
	local xc = side * 3.9
	Kit.part(u, "Cabinet", Vector3.new(4.2, 1.6, 1.6), cf * CFrame.new(xc, 0.8, 5.1), { Color = WOOD, Material = Enum.Material.Wood })
	Kit.part(u, "Shelf", Vector3.new(3.8, 0.2, 1.3), cf * CFrame.new(xc, 3.3, 5.3), { Color = WOOD_LIGHT, Material = Enum.Material.Wood })
	for _, sx in { -2, 2 } do
		Kit.part(u, "Upright", Vector3.new(0.2, 3.4, 1.3), cf * CFrame.new(xc + sx, 1.7 + 1.6, 5.3), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	local k = first
	for _, y in { 1.66, 3.46 } do
		for _, dx in { -1, 1 } do
			slot(u, cf, k, Vector3.new(xc + dx, y, 5.1), Vector3.new(0, 0, -1))
			k += 1
		end
	end
end

function Property.build(parent: Instance, plot: L.Plot, accent: Color3): Model
	local cf = plot.cf
	local m = Kit.model(nil, `Stand{plot.index}`)
	m:AddTag("Stand")
	m:SetAttribute("Index", plot.index)
	m:SetAttribute("Quarter", plot.quarter)
	m:SetAttribute("Street", plot.street)
	m:SetAttribute("Accent", accent)
	Kit.marker(m, "TierOrigin", cf)

	-- Plancher de la parcelle, liseré d'accent sur la façade
	-- Sprint 03A.1 : aucune face de deux pièces dans le même plan (bordures, plancher de
	-- l'atelier, étagères, toits voisins), sinon les textures scintillent en bougeant la caméra
	Kit.part(m, "Floor", Vector3.new(15.6, 0.3, 17.6), cf * CFrame.new(0, 0.15, -3), { Color = WOOD_LIGHT, Material = Enum.Material.WoodPlanks })
	Kit.part(m, "FloorEdge", Vector3.new(15.5, 0.4, 0.5), cf * CFrame.new(0, 0.2, -11.75), { Color = accent, Tags = { "Accent" } })
	-- Bordures basses entre voisins (palier 1 : on voit la parcelle, pas encore de murs)
	for _, side in { -1, 1 } do
		Kit.part(m, "Curb", Vector3.new(0.5, 0.9, 17.4), cf * CFrame.new(side * 7.65, 0.45, -3), { Color = CREAM, Material = Enum.Material.Concrete })
	end

	-- Atelier réservé : petite remise fermée au fond, toujours là (la propriété a un fond)
	local w = Kit.model(m, "Workshop")
	local wallH = 8
	Kit.part(w, "WorkshopFloor", Vector3.new(15.2, 0.3, 5.7), cf * CFrame.new(0, 0.15, 8.95), { Color = WOOD_DARK, Material = Enum.Material.WoodPlanks })
	Kit.part(w, "WallBack", Vector3.new(15.6, wallH, 0.5), cf * CFrame.new(0, wallH / 2, 11.75), { Color = Color3.fromRGB(232, 220, 196), Material = Enum.Material.WoodPlanks })
	for _, side in { -1, 1 } do
		Kit.part(w, "WallSide", Vector3.new(0.5, wallH, 5), cf * CFrame.new(side * 7.55, wallH / 2, 9), { Color = Color3.fromRGB(232, 220, 196), Material = Enum.Material.WoodPlanks })
		-- Mur de façade de l'atelier, de part et d'autre de la porte
		Kit.part(w, "WallFront", Vector3.new(6.3, wallH, 0.5), cf * CFrame.new(side * 4.65, wallH / 2, 6.25), { Color = Color3.fromRGB(232, 220, 196), Material = Enum.Material.WoodPlanks })
	end
	Kit.part(w, "WallLintel", Vector3.new(3, wallH - 5.6, 0.5), cf * CFrame.new(0, 5.6 + (wallH - 5.6) / 2, 6.25), { Color = Color3.fromRGB(232, 220, 196), Material = Enum.Material.WoodPlanks })
	local door = Kit.part(w, "WorkshopDoor", Vector3.new(3, 5.6, 0.3), cf * CFrame.new(0, 2.8, 6.3), { Color = WOOD, Material = Enum.Material.WoodPlanks })
	Kit.part(w, "DoorBrace", Vector3.new(0.25, 6, 0.1), cf * CFrame.new(0, 2.8, 6.13) * CFrame.Angles(0, 0, math.rad(28)), { Color = WOOD_DARK, Material = Enum.Material.Wood, CanCollide = false })
	local plate = Kit.part(w, "WorkshopPlate", Vector3.new(2.6, 0.7, 0.08), cf * CFrame.new(0, 4.8, 6.1), { Color = CREAM, CanCollide = false })
	Kit.text(plate, "ATELIER · BIENTÔT", INK, { PixelsPerStud = 60 })
	Kit.part(w, "Roof", Vector3.new(16, 0.5, 7), cf * CFrame.new(0, wallH + 0.25, 9), { Color = WOOD_DARK, Material = Enum.Material.WoodPlanks })
	Kit.part(w, "RoofEdge", Vector3.new(15.9, 0.35, 0.4), cf * CFrame.new(0, wallH + 0.2, 5.6), { Color = accent, Tags = { "Accent" } })
	-- Place réservée à la future mécanique (coffres temporisés) : volume repéré, rien d'actif
	Kit.marker(w, "WorkshopSlot", cf * CFrame.new(0, 3, 9), { Tags = { "WorkshopSlot" }, Attrs = { Index = plot.index } })
	_ = door

	-- Meubles d'exposition (20 emplacements)
	tableUnit(m, cf, accent)
	sideUnit(m, cf, -1, 5)
	sideUnit(m, cf, 1, 9)
	backUnit(m, cf, -1, 13)
	backUnit(m, cf, 1, 17)

	-- Comptoir et caisse (devant à droite), lutrin des collections (devant à gauche)
	local counter = Kit.part(m, "Counter", Vector3.new(3.2, 2.5, 1.5), cf * CFrame.new(5.4, 1.25, -7.2), { Color = WOOD, Material = Enum.Material.WoodPlanks })
	Kit.part(m, "CounterTop", Vector3.new(3.5, 0.2, 1.8), cf * CFrame.new(5.4, 2.6, -7.2), { Color = WOOD_LIGHT, Material = Enum.Material.Wood })
	Kit.part(m, "CounterTrim", Vector3.new(3.25, 0.25, 0.08), cf * CFrame.new(5.4, 2.1, -7.98), { Color = accent, Tags = { "Accent" }, CanCollide = false })
	_ = counter
	local till = Kit.part(m, "Till", Vector3.new(1.3, 0.8, 0.9), cf * CFrame.new(6.2, 3.1, -7.2), { Color = C.Brass, Material = Enum.Material.Metal, Tags = { "StandTill" } })
	Kit.part(m, "TillScreen", Vector3.new(0.8, 0.45, 0.1), cf * CFrame.new(6.2, 3.65, -7.55) * CFrame.Angles(math.rad(-15), 0, 0), { Color = Color3.fromRGB(150, 255, 190), Material = Enum.Material.Neon, CanCollide = false })
	tillGui(till)
	local lectern = Kit.model(m, "Lectern")
	Kit.part(lectern, "LecternFoot", Vector3.new(1.4, 0.3, 1.4), cf * CFrame.new(-5.6, 0.45, -7.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Kit.part(lectern, "LecternPost", Vector3.new(0.4, 2.4, 0.4), cf * CFrame.new(-5.6, 1.6, -7.4), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	local desk = Kit.part(lectern, "LecternDesk", Vector3.new(1.8, 0.2, 1.3), cf * CFrame.new(-5.6, 2.9, -7.4) * CFrame.Angles(math.rad(-25), 0, 0), { Color = WOOD, Material = Enum.Material.Wood, Tags = { "CollectionBook" } })
	Kit.part(lectern, "Book", Vector3.new(1.5, 0.16, 1.05), desk.CFrame * CFrame.new(0, 0.18, 0), { Color = Color3.fromRGB(150, 40, 50), Material = Enum.Material.Fabric, CanCollide = false })
	Kit.part(lectern, "BookPages", Vector3.new(1.35, 0.1, 0.95), desk.CFrame * CFrame.new(0, 0.29, 0), { Color = CREAM, CanCollide = false })

	-- Panneau en A sur la terrasse : numéro et nom du propriétaire, lisible depuis la rue
	local boardCf = cf * CFrame.new(0, 1.35, -10.4)
	local board = Kit.part(m, "SignBoard", Vector3.new(3.4, 1.9, 0.15), boardCf * CFrame.Angles(math.rad(-12), 0, 0), { Color = Color3.fromRGB(70, 48, 30), Material = Enum.Material.Wood })
	Kit.part(m, "SignBoardBack", Vector3.new(3.4, 1.9, 0.15), boardCf * CFrame.new(0, 0, 0.75) * CFrame.Angles(math.rad(12), 0, 0), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	Kit.part(m, "SignBoardTrim", Vector3.new(3.5, 0.18, 0.2), boardCf * CFrame.new(0, 0.95, 0.3), { Color = accent, Tags = { "Accent" }, CanCollide = false })
	Kit.text(board, `N° {plot.index} · LIBRE`, Color3.fromRGB(255, 244, 220), { Name = "BoardGui", PixelsPerStud = 50 })

	-- Panneau des travaux (sprint 03A.1) : chevalet de chantier devant à gauche, face à la rue.
	-- Displays y écrit le niveau et la prochaine construction ; le propriétaire y améliore sa
	-- propriété (invite « Améliorer ma propriété »).
	local works = Kit.model(m, "Works")
	-- Au bord de la rue, devant les pots et les urnes des niveaux 2 à 5 (ils le masquaient)
	local worksCf = cf * CFrame.new(-4.7, 0, -12.7)
	for _, side in { -1, 1 } do
		Kit.part(works, "WorksLeg", Vector3.new(0.22, 3.4, 0.22), worksCf * CFrame.new(side * 1.45, 1.6, 0.35) * CFrame.Angles(math.rad(-8), 0, 0), { Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	local upgrade = Kit.part(works, "UpgradeBoard", Vector3.new(3.2, 2.1, 0.14), worksCf * CFrame.new(0, 2.25, 0.1) * CFrame.Angles(math.rad(-8), 0, 0), { Color = Color3.fromRGB(28, 72, 84), Material = Enum.Material.SmoothPlastic })
	Kit.part(works, "UpgradeFrame", Vector3.new(3.4, 0.22, 0.2), upgrade.CFrame * CFrame.new(0, 1.12, -0.03), { Color = Color3.fromRGB(255, 196, 61), CanCollide = false })
	Kit.part(works, "UpgradeFrameLow", Vector3.new(3.4, 0.16, 0.2), upgrade.CFrame * CFrame.new(0, -1.1, -0.03), { Color = WOOD_DARK, Material = Enum.Material.Wood, CanCollide = false })
	Kit.part(works, "UpgradeSill", Vector3.new(3.4, 0.12, 0.5), upgrade.CFrame * CFrame.new(0, -1.2, -0.2), { Color = WOOD, Material = Enum.Material.Wood, CanCollide = false })

	-- Enseigne flottante (nom, titre, revenu, palier) au-dessus de l'entrée
	local anchor = Kit.marker(m, "SignAnchor", cf * CFrame.new(0, 10.2, -9.5))
	sign(anchor)

	m.Parent = parent
	return m
end

return Property
