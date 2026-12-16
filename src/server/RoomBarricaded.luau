--!strict
-- MODULE ÉTALON · « La chambre barricadée » (qualité finale).
--
-- L'histoire se lit en entrant : quelqu'un s'est enfermé ici. Commode poussée contre la
-- porte, matelas plaqué sur la fenêtre, valise ouverte, provisions, mot griffonné, jours
-- comptés au mur. La barricade a cédé : porte arrachée au sol, commode repoussée de
-- biais, fauteuil renversé, traces de griffes sur le parquet. Glissé sous la porte, un
-- « avis de passage » de Récup & Fils : ils sont venus le sauver… il était absent.
--
-- Règles de l'étalon : aucune surface nue (plinthe, lambris, cimaise, papier peint,
-- corniche, ligne de crue), UNE source principale (la lanterne) et 2 lumières
-- dynamiques au plus, trois échelles de détail (volumes, meubles, petits objets),
-- porte encadrée de clair et lanterne en néon pour une lecture rapide sur mobile.
--
-- Repère : origine au milieu du mur de la porte, s vers la droite en entrant, v vers le
-- fond, h vers le haut. La fenêtre est au fond, ou sur un côté (alors ramené à droite
-- par symétrie : M = -1 quand elle est à gauche).

local Geo = require(script.Parent:WaitForChild("Geo"))
local Modules = require(script.Parent:WaitForChild("HotelModules"))

local RoomBarricaded = {}

local C = {
	wallpaper = Color3.fromRGB(92, 116, 104),
	stained = Color3.fromRGB(80, 82, 60),
	tide = Color3.fromRGB(46, 38, 28),
	wainscot = Color3.fromRGB(64, 44, 32),
	rail = Color3.fromRGB(122, 88, 60),
	skirting = Color3.fromRGB(38, 27, 20),
	crown = Color3.fromRGB(196, 186, 166),
	parquet = Color3.fromRGB(116, 82, 56),
	architrave = Color3.fromRGB(218, 208, 186),
	wood = Color3.fromRGB(96, 64, 44),
	woodDark = Color3.fromRGB(58, 40, 28),
	woodLight = Color3.fromRGB(150, 112, 76),
	fabricGreen = Color3.fromRGB(72, 90, 72),
	mattress = Color3.fromRGB(206, 198, 178),
	metal = Color3.fromRGB(110, 112, 116),
	iron = Color3.fromRGB(150, 146, 138),
	paper = Color3.fromRGB(232, 226, 208),
	ink = Color3.fromRGB(30, 28, 44),
	curtain = Color3.fromRGB(96, 30, 38),
	rug = Color3.fromRGB(112, 40, 44),
	rugInner = Color3.fromRGB(78, 30, 36),
	mustard = Color3.fromRGB(156, 122, 52),
	scratch = Color3.fromRGB(34, 26, 20),
	stain = Color3.fromRGB(70, 60, 46),
}

local WOOD = Enum.Material.Wood
local FABRIC = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic

local NOTE_TEXT = "JOUR 6\n\nL'eau a pris le hall.\nIl passe dans le couloir quand tout est calme.\n\nNE FAITES AUCUN BRUIT."
local INVOICE_TEXT = '<font color="#C04A1C"><b>RÉCUP &amp; FILS</b></font>\n<b>AVIS DE PASSAGE</b>\nNous sommes venus vous sauver.\nVous étiez absent.\n\nFrais de déplacement : 80 cr.\nMerci de votre confiance !'

function RoomBarricaded.build(ctx: Modules.Ctx)
	local m = ctx.module
	local f = Modules.roomFrame(ctx, m.facing or "N")
	local root = Instance.new("Model")
	root.Name = `Module_ChambreBarricadee_{m.number or 0}`
	local lv: Instance = root
	local H = ctx.top - ctx.y -- hauteur sous plafond

	-- Fenêtre barricadée : au fond si le fond est en façade, sinon sur le côté en façade
	-- (ramené à droite par symétrie). Dans la disposition « fond », le mur du bureau
	-- (droite canonique) n'est jamais en façade : on retourne la pièce si besoin.
	local function fac(k: string): boolean
		return ctx.facade[f.sideOf[k]] == true
	end
	local winLocal: string? = nil
	if fac("back") then
		winLocal = "back"
	elseif fac("right") then
		winLocal = "right"
	elseif fac("left") then
		winLocal = "left"
	end
	local side = winLocal == "left" or winLocal == "right"
	local M = if winLocal == "left" or (winLocal == "back" and fac("right")) then -1 else 1
	-- Seconde fenêtre (pièce d'angle) : toujours sur le mur gauche canonique, rideaux tirés
	local extraLeft = winLocal == "back" and (fac("left") or fac("right"))
	local c0 = if M == 1 then f.sMin else -f.sMax -- côté gauche (canonique)
	local c1 = if M == 1 then f.sMax else -f.sMin -- côté droit (canonique)
	local v0, v1 = f.vMin, f.vMax

	---------------------------------------------------------------------------
	-- Outils de placement (symétrie M appliquée partout)
	---------------------------------------------------------------------------
	local function cfAt(s: number, h: number, v: number, yaw: number?, pitch: number?, roll: number?): CFrame
		return f.at(s * M, h, v) * CFrame.Angles(0, math.rad((yaw or 0) * M), 0) * CFrame.Angles(math.rad(pitch or 0), 0, math.rad((roll or 0) * M))
	end
	local function rel(base: CFrame, x: number, y: number, z: number, yaw: number?, pitch: number?, roll: number?): CFrame
		return base * CFrame.new(x * M, y, z) * CFrame.Angles(0, math.rad((yaw or 0) * M), 0) * CFrame.Angles(math.rad(pitch or 0), 0, math.rad((roll or 0) * M))
	end
	local function props(color: Color3, material: Enum.Material?, collide: boolean?, extra: { [string]: any }?): { [string]: any }
		local p: { [string]: any } = { Color = color, Material = material or SMOOTH, CanCollide = collide == true }
		for k, v in extra or {} do
			p[k] = v
		end
		return p
	end
	local function put(name: string, size: Vector3, cf: CFrame, pr: { [string]: any }): Part
		return Geo.part(lv, name, size, cf, pr)
	end
	local function cyl(name: string, r: number, len: number, cf: CFrame, pr: { [string]: any }): Part
		-- cylindre vertical (axe Y) centré sur cf
		local p = put(name, Vector3.new(len, r * 2, r * 2), cf * CFrame.Angles(0, 0, math.rad(90)), pr)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function ball(name: string, d: number, cf: CFrame, pr: { [string]: any }): Part
		local p = put(name, Vector3.one * d, cf, pr)
		p.Shape = Enum.PartType.Ball
		return p
	end
	-- Repère d'un mur : x le long du mur, z = -distance vers l'intérieur de la pièce
	local function wallCF(wall: string, along: number): CFrame
		if wall == "back" then
			return cfAt(along, 0, v1, 180)
		elseif wall == "right" then
			return cfAt(c1, 0, along, 90)
		elseif wall == "left" then
			return cfAt(c0, 0, along, -90)
		end
		return cfAt(along, 0, v0, 0)
	end
	local function paper(name: string, size: Vector3, cf: CFrame, face: Enum.NormalId, text: string, font: Enum.Font, rich: boolean?)
		local p = put(name, size, cf, props(C.paper))
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 70
		gui.LightInfluence = 1 -- lisible seulement à la lumière (lampe ou lanterne)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.88, 0.9)
		label.Position = UDim2.fromScale(0.06, 0.05)
		label.BackgroundTransparency = 1
		label.TextColor3 = C.ink
		label.Font = font
		label.TextScaled = true
		label.TextWrapped = true
		label.RichText = rich == true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.Text = text
		label.Parent = gui
		gui.Parent = p
		return p
	end

	---------------------------------------------------------------------------
	-- 1) Grands volumes : sol, habillage des murs, plafond, encadrement de porte
	---------------------------------------------------------------------------
	put("Parquet", Vector3.new(c1 - c0, 0.12, v1 - v0), cfAt((c0 + c1) / 2, 0.06, (v0 + v1) / 2), props(C.parquet, Enum.Material.WoodPlanks, true))
	put("Threshold", Vector3.new(5, 0.14, 1), cfAt(0, 0.07, 0), props(Color3.fromRGB(150, 140, 125), Enum.Material.Marble, true))

	local winOpens: { { wall: string, a: number, b: number } } = {}
	if winLocal == "back" then
		table.insert(winOpens, { wall = "back", a = -2, b = 2 })
	elseif side then
		table.insert(winOpens, { wall = "right", a = 6, b = 10 })
	end
	if extraLeft then
		table.insert(winOpens, { wall = "left", a = 6, b = 10 })
	end
	local function layer(h0: number, h1: number, t: number, color: Color3, material: Enum.Material, name: string)
		local pr = props(color, material)
		local function pieces(a0: number, a1: number, ops: { any }, emit: (number, number, number, number) -> ())
			table.sort(ops, function(p, q)
				return p.a < q.a
			end)
			local cur = a0
			local function piece(a: number, b: number, ya: number, yb: number)
				if b - a > 0.02 and yb - ya > 0.02 then
					emit(a, b, ya, yb)
				end
			end
			for _, o in ops do
				local a, b = math.max(o.a, a0), math.min(o.b, a1)
				if b > a and o.top > h0 and o.bottom < h1 then
					piece(cur, a, h0, h1)
					piece(a, b, h0, math.min(h1, o.bottom))
					piece(a, b, math.max(h0, o.top), h1)
					cur = b
				end
			end
			piece(cur, a1, h0, h1)
		end
		for _, wall in { "front", "back" } do
			local ops = {}
			if wall == "front" then
				table.insert(ops, { a = -2.5, b = 2.5, bottom = 0, top = 9 })
			end
			for _, wo in winOpens do
				if wo.wall == wall then
					table.insert(ops, { a = wo.a, b = wo.b, bottom = 3.5, top = 10.5 })
				end
			end
			pieces(c0, c1, ops, function(a, b, ya, yb)
				local vc = if wall == "front" then v0 + t / 2 else v1 - t / 2
				put(name, Vector3.new(b - a, yb - ya, t), cfAt((a + b) / 2, (ya + yb) / 2, vc), pr)
			end)
		end
		for _, wall in { "left", "right" } do
			local ops = {}
			for _, wo in winOpens do
				if wo.wall == wall then
					table.insert(ops, { a = wo.a, b = wo.b, bottom = 3.5, top = 10.5 })
				end
			end
			pieces(v0 + t, v1 - t, ops, function(a, b, ya, yb)
				local sc = if wall == "left" then c0 + t / 2 else c1 - t / 2
				put(name, Vector3.new(t, yb - ya, b - a), cfAt(sc, (ya + yb) / 2, (a + b) / 2), pr)
			end)
		end
	end
	layer(0, 3.2, 0.06, C.wainscot, WOOD, "Wainscot")
	layer(3.2, 3.45, 0.22, C.rail, WOOD, "ChairRail")
	layer(3.45, 4.7, 0.06, C.stained, FABRIC, "WallpaperStained") -- sous la ligne de crue
	layer(4.7, 4.84, 0.09, C.tide, SMOOTH, "FloodLine")
	layer(4.84, H - 0.45, 0.06, C.wallpaper, FABRIC, "Wallpaper")
	layer(H - 0.45, H, 0.3, C.crown, SMOOTH, "Crown")
	layer(0.12, 0.6, 0.16, C.skirting, WOOD, "Skirting")

	-- Encadrement clair autour de la porte : on repère la sortie au premier coup de lampe
	put("Architrave", Vector3.new(0.7, 8.88, 0.34), cfAt(-2.75, 4.56, v0 + 0.17), props(C.architrave, WOOD))
	put("Architrave", Vector3.new(0.7, 8.88, 0.34), cfAt(2.75, 4.56, v0 + 0.17), props(C.architrave, WOOD))
	put("Architrave", Vector3.new(6.2, 0.75, 0.34), cfAt(0, 9.375, v0 + 0.17), props(C.architrave, WOOD))

	-- Suspension morte (ampoule éclatée) et auréole d'humidité au plafond
	put("LampCord", Vector3.new(0.08, 1.8, 0.08), cfAt(0, H - 0.9, 8.2), props(C.woodDark))
	cyl("DeadShade", 0.85, 0.6, cfAt(0, H - 2.1, 8.2, 0, 0, 12), props(Color3.fromRGB(150, 140, 112), FABRIC))
	ball("BrokenBulb", 0.35, cfAt(0.1, H - 2.55, 8.2), props(Color3.fromRGB(40, 40, 36), Enum.Material.Glass, false, { Transparency = 0.3 }))

	---------------------------------------------------------------------------
	-- 2) La barricade qui a cédé (côté porte)
	---------------------------------------------------------------------------
	-- Commode repoussée de biais, tiroir du milieu à moitié sorti
	-- (position absolue : laisse toujours libre le passage de 5 studs de la porte,
	-- même dans une chambre d'angle où le mur latéral est plus épais)
	local dresser = cfAt(-4.75, 1.82, v0 + 2.9, 15)
	put("Dresser", Vector3.new(4.0, 3.4, 2.0), dresser, props(C.wood, WOOD, true))
	put("DresserTop", Vector3.new(4.2, 0.12, 2.15), rel(dresser, 0, 1.76, 0), props(C.woodDark, WOOD, true))
	for k, y in { -1.05, 0, 1.05 } do
		local pulled = k == 2
		local z = if pulled then -1.75 else -1.04
		put("Drawer", Vector3.new(3.6, 0.9, if pulled then 1.5 else 0.08), rel(dresser, 0, y, if pulled then -1.4 else z), props(C.woodLight, WOOD))
		ball("Knob", 0.2, rel(dresser, 0, y, (if pulled then -2.18 else -1.12)), props(Color3.fromRGB(170, 140, 70), METAL))
	end
	-- Sur la commode : rouleau de corde et… un canard en caoutchouc (clin d'œil au leurre)
	cyl("Rope", 0.55, 0.25, rel(dresser, -1.0, 1.95, 0.2), props(Color3.fromRGB(170, 140, 90), FABRIC))
	local duck = rel(dresser, 1.05, 2.18, -0.2, 140)
	ball("DuckBody", 0.7, duck, props(Color3.fromRGB(255, 214, 60)))
	ball("DuckHead", 0.45, rel(duck, 0, 0.42, -0.22), props(Color3.fromRGB(255, 214, 60)))
	put("DuckBeak", Vector3.new(0.18, 0.1, 0.24), rel(duck, 0, 0.38, -0.52), props(Color3.fromRGB(240, 120, 30)))

	-- Planches de la barricade, arrachées et tombées entre la commode et le lit
	put("BarricadePlank", Vector3.new(0.9, 0.2, 3.6), cfAt(-5.0, 0.22, v0 + 6.3, 80), props(C.woodLight, Enum.Material.WoodPlanks, true))
	put("BarricadePlank", Vector3.new(0.9, 0.2, 3.0), cfAt(-4.6, 0.42, v0 + 5.9, 60, 0, 4), props(C.woodLight:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.WoodPlanks, true))
	put("BentNail", Vector3.new(0.06, 0.06, 0.5), cfAt(-3.6, 0.55, v0 + 5.3, 30, 0, 35), props(C.metal, METAL))

	-- Fauteuil renversé sur le dos
	local arm = cfAt(4.95, 0, v0 + 3.2, -15)
	put("ArmchairBack", Vector3.new(3.2, 0.7, 3.2), rel(arm, 0, 0.47, 0), props(C.fabricGreen, FABRIC, true))
	put("ArmchairSeat", Vector3.new(3.2, 2.6, 1.0), rel(arm, 0, 1.42, 2.1), props(C.fabricGreen, FABRIC, true))
	for _, x in { -1.6, 1.6 } do
		put("ArmchairArm", Vector3.new(0.6, 1.3, 3.0), rel(arm, x, 0.77, 0.9), props(C.fabricGreen:Lerp(Color3.new(0, 0, 0), 0.15), FABRIC, true))
		put("ArmchairLeg", Vector3.new(0.3, 0.3, 0.6), rel(arm, x * 0.8, 2.3, 2.9), props(C.woodDark, WOOD))
	end

	-- Porte arrachée, fendue, à plat sur le parquet (on marche dessus)
	local leaf = cfAt(0.1, 0.29, v0 + 5.0, 4)
	put("TornDoor", Vector3.new(3.8, 0.22, 5.4), leaf, props(Color3.fromRGB(88, 58, 40), WOOD, true))
	put("TornDoorSplinter", Vector3.new(3.2, 0.2, 0.35), rel(leaf, 0.1, 0.02, -2.8, 0, 0, 3), props(C.woodLight, WOOD))
	put("TornDoorHinge", Vector3.new(0.35, 0.05, 0.8), rel(leaf, -1.8, 0.13, 1.2), props(C.metal, METAL))
	put("TornDoorHinge", Vector3.new(0.35, 0.05, 0.8), rel(leaf, -1.8, 0.13, -1.4), props(C.metal, METAL))
	Geo.plate(lv, "TornDoorNumber", (rel(leaf, 0.6, 0.13, 0.6)).Position, (rel(leaf, 0, 1, 0).Position - leaf.Position).Unit, Vector2.new(1.2, 0.5), tostring(m.number or ""), Color3.fromRGB(230, 200, 120), Color3.fromRGB(120, 92, 40))

	-- Griffures sur le parquet, de la porte vers l'intérieur
	for k, s in { -0.6, -0.1, 0.4 } do
		put("Scratch", Vector3.new(0.1, 0.01, 2.0), cfAt(s, 0.125, v0 + 1.6, ({ 3, -2, 5 })[k]), props(C.scratch))
	end

	-- L'avis de passage de Récup & Fils, glissé sous la porte
	paper("RescueInvoice", Vector3.new(1.4, 0.02, 1.8), cfAt(0.9, 0.135, v0 + 1.1, 28), Enum.NormalId.Top, INVOICE_TEXT, Enum.Font.SourceSans, true)

	---------------------------------------------------------------------------
	-- 3) Le lit sans matelas, la valise ouverte
	---------------------------------------------------------------------------
	local sb = c0 + 2.3
	local bedFront, bedBack = 7.6, v1 - 0.06
	local vb = (bedFront + bedBack) / 2
	local lb = bedBack - bedFront
	put("Headboard", Vector3.new(4.5, 4.4, 0.3), cfAt(sb, 2.32, bedBack - 0.15), props(C.woodDark, WOOD, true))
	put("Footboard", Vector3.new(4.5, 2.4, 0.3), cfAt(sb, 1.32, bedFront + 0.15), props(C.woodDark, WOOD, true))
	put("BedRail", Vector3.new(0.3, 0.6, lb - 0.6), cfAt(c0 + 0.2, 1.3, vb), props(C.wood, WOOD, true))
	put("BedRail", Vector3.new(0.3, 0.6, lb - 0.6), cfAt(c0 + 4.4, 1.3, vb), props(C.wood, WOOD, true))
	for k = 0, 6 do
		put("Slat", Vector3.new(3.9, 0.12, 0.6), cfAt(sb, 1.5, bedFront + 0.6 + k * (lb - 1.2) / 6), props(C.woodLight, WOOD, true))
	end
	put("Pillow", Vector3.new(2.2, 0.55, 1.3), cfAt(sb + 0.2, 1.84, bedBack - 1.2, 6), props(Color3.fromRGB(214, 208, 192), FABRIC))
	local case = cfAt(sb, 1.56, 10.6, 8)
	put("SuitcaseBase", Vector3.new(2.6, 1.0, 3.6), rel(case, 0, 0.5, 0), props(Color3.fromRGB(116, 52, 40), Enum.Material.Leather, true))
	put("SuitcaseLid", Vector3.new(2.6, 0.25, 3.6), rel(case, 0, 1.0 + 1.708, -1.8 - 0.582, 0, -105), props(Color3.fromRGB(116, 52, 40), Enum.Material.Leather))
	put("Clothes", Vector3.new(2.2, 0.35, 1.5), rel(case, 0, 0.88, 0.8, 4), props(Color3.fromRGB(150, 62, 72), FABRIC))
	put("Clothes", Vector3.new(2.2, 0.4, 1.5), rel(case, 0.1, 0.9, -0.8, 12), props(Color3.fromRGB(60, 80, 120), FABRIC))
	put("Sleeve", Vector3.new(0.5, 0.1, 1.6), rel(case, 1.45, 0.75, 0.3, 0, 0, -60), props(Color3.fromRGB(150, 62, 72), FABRIC))

	---------------------------------------------------------------------------
	-- 4) La fenêtre condamnée : radiateur, matelas, rideaux, chaise calée
	---------------------------------------------------------------------------
	local win = if side then wallCF("right", 8) elseif winLocal == "back" then wallCF("back", 0) else wallCF("back", 0)
	for k = 0, 4 do
		put("RadiatorFin", Vector3.new(0.32, 2.0, 0.8), rel(win, -1.6 + k * 0.8, 1.6, -0.6), props(C.iron, METAL, true))
	end
	cyl("RadiatorPipe", 0.12, 4.0, rel(win, 0, 2.45, -0.6, 0, 0, 90), props(C.iron, METAL))
	cyl("RadiatorPipe", 0.12, 4.0, rel(win, 0, 0.65, -0.6, 0, 0, 90), props(C.iron, METAL))
	local mat = rel(win, 0, 6.66, -0.69, 0, 0, 2)
	put("Mattress", Vector3.new(4.4, 8.0, 0.9), mat, props(C.mattress, FABRIC, true))
	put("MattressSeam", Vector3.new(4.2, 0.1, 0.06), rel(mat, 0, 2.2, -0.47), props(C.mattress:Lerp(Color3.new(0, 0, 0), 0.2), FABRIC))
	put("MattressSeam", Vector3.new(4.2, 0.1, 0.06), rel(mat, 0, -2.2, -0.47), props(C.mattress:Lerp(Color3.new(0, 0, 0), 0.2), FABRIC))
	put("MattressTide", Vector3.new(4.42, 1.1, 0.04), rel(mat, 0, -3.2, -0.46), props(C.stain, FABRIC, false, { Transparency = 0.2 }))
	local railPart = put("CurtainRail", Vector3.new(7.4, 0.18, 0.18), rel(win, 0, H - 1.7, -1.35), props(Color3.fromRGB(160, 122, 58), METAL))
	railPart.Shape = Enum.PartType.Cylinder
	put("Curtain", Vector3.new(1.5, 9.6, 0.22), rel(win, -3.0, H - 6.65, -1.35, 0, -2), props(C.curtain, FABRIC))
	put("CurtainTorn", Vector3.new(1.4, 4.5, 0.2), rel(win, 2.9, H - 4.0, -1.35, 0, 0, 5), props(C.curtain, FABRIC))
	put("CurtainHeap", Vector3.new(2.0, 0.5, 1.5), rel(win, 3.2, 0.37, -1.7, 20), props(C.curtain:Lerp(Color3.new(0, 0, 0), 0.15), FABRIC))
	-- Chaise de bureau calée contre le matelas
	local wedge = rel(win, 0, 0.12, -1.6, 0, 2)
	put("WedgeSeat", Vector3.new(2.0, 0.25, 2.0), rel(wedge, 0, 2.0, -0.9), props(C.wood, WOOD, true))
	put("WedgeBack", Vector3.new(2.0, 2.3, 0.2), rel(wedge, 0, 3.45, 0.05), props(C.wood, WOOD, true))
	for _, p in { { -0.85, 0.05 }, { 0.85, 0.05 }, { -0.85, -1.75 }, { 0.85, -1.75 } } do
		put("WedgeLeg", Vector3.new(0.2, 2.0, 0.2), rel(wedge, p[1], 1.0, p[2]), props(C.woodDark, WOOD))
	end
	-- Flaque sous la fenêtre (l'eau s'infiltre déjà)
	put("Puddle", Vector3.new(3.6, 0.03, 2.4), rel(win, 0.2, 0.135, -2.4), props(Color3.fromRGB(40, 60, 62), Enum.Material.Glass, false, { Transparency = 0.35, Reflectance = 0.2 }))
	put("CeilingStain", Vector3.new(3.4, 0.03, 2.6), rel(win, 1.0, H - 0.03, -2.2, 14), props(C.stain, SMOOTH, false, { Transparency = 0.3 }))

	---------------------------------------------------------------------------
	-- 5) Le bureau des provisions et la lanterne (source principale)
	---------------------------------------------------------------------------
	local desk = if side then wallCF("back", 4.0) else wallCF("right", 8.9)
	local L = 4.6
	put("DeskTop", Vector3.new(L, 0.2, 2.2), rel(desk, 0, 3.3, -1.16), props(C.wood, WOOD, true))
	put("DeskPanel", Vector3.new(L - 0.4, 1.4, 0.1), rel(desk, 0, 2.5, -0.25), props(C.woodDark, WOOD))
	for _, p in { { -L / 2 + 0.2, -0.25 }, { L / 2 - 0.2, -0.25 }, { -L / 2 + 0.2, -2.06 }, { L / 2 - 0.2, -2.06 } } do
		put("DeskLeg", Vector3.new(0.22, 3.2, 0.22), rel(desk, p[1], 1.72, p[2]), props(C.woodDark, WOOD, true))
	end
	-- Conserves empilées et bouteilles d'eau
	for _, p in { { -1.85, 3.7, -0.6 }, { -1.85, 3.7, -1.25 }, { -1.25, 3.7, -0.92 }, { -1.6, 4.3, -0.92 } } do
		cyl("Can", 0.3, 0.6, rel(desk, p[1], p[2], p[3]), props(Color3.fromRGB(176, 64, 52), METAL))
	end
	for _, p in { { -0.6, -0.55 }, { -0.15, -0.75 }, { -0.45, -1.25 } } do
		cyl("Bottle", 0.24, 1.2, rel(desk, p[1], 4.0, p[2]), props(Color3.fromRGB(120, 170, 200), Enum.Material.Glass, false, { Transparency = 0.4 }))
		cyl("BottleCap", 0.12, 0.15, rel(desk, p[1], 4.68, p[2]), props(Color3.fromRGB(40, 90, 170)))
	end
	-- Lanterne à piles : la seule vraie lumière de la pièce
	cyl("LanternBase", 0.5, 0.3, rel(desk, 0.8, 3.55, -1.0), props(Color3.fromRGB(46, 70, 52), METAL))
	local glass = cyl("LanternGlass", 0.4, 0.9, rel(desk, 0.8, 4.15, -1.0), props(Color3.fromRGB(255, 136, 48), Enum.Material.Neon, false, { Transparency = 0.1 }))
	cyl("LanternCap", 0.5, 0.25, rel(desk, 0.8, 4.72, -1.0), props(Color3.fromRGB(46, 70, 52), METAL))
	put("LanternHandle", Vector3.new(0.12, 0.12, 0.8), rel(desk, 0.8, 5.15, -1.0), props(C.metal, METAL))
	local main = Instance.new("PointLight")
	main.Name = "MainLight"
	main.Color = Color3.fromRGB(255, 188, 120)
	main.Brightness = 1.25
	main.Range = 22
	main.Shadows = true
	main.Parent = glass
	-- Mot griffonné et jours comptés, au mur au-dessus du bureau
	paper("Note", Vector3.new(1.9, 2.5, 0.04), rel(desk, -0.6, 6.5, -0.1, 0, 0, 3), Enum.NormalId.Front, NOTE_TEXT, Enum.Font.IndieFlower)
	ball("NotePin", 0.18, rel(desk, -0.6, 7.65, -0.14), props(Color3.fromRGB(200, 40, 40)))
	for k, x in { 1.0, 1.2, 1.4, 1.6, 2.2, 2.4 } do
		put("Tally", Vector3.new(0.08, 1.0, 0.03), rel(desk, x, 6.4, -0.075, 0, 0, if k % 2 == 0 then 3 else -2), props(C.scratch))
	end
	put("Tally", Vector3.new(0.08, 1.25, 0.03), rel(desk, 1.3, 6.4, -0.08, 0, 0, 62), props(C.scratch))

	---------------------------------------------------------------------------
	-- 6) Armoire entrouverte
	---------------------------------------------------------------------------
	local ward = if side then wallCF("back", -0.8) else wallCF("right", v1 - 1.56)
	put("WardrobeBack", Vector3.new(3.0, 7.6, 0.15), rel(ward, 0, 3.92, -0.25), props(C.woodDark, WOOD, true))
	put("WardrobeSide", Vector3.new(0.15, 7.6, 2.5), rel(ward, -1.425, 3.92, -1.4), props(C.wood, WOOD, true))
	put("WardrobeSide", Vector3.new(0.15, 7.6, 2.5), rel(ward, 1.425, 3.92, -1.4), props(C.wood, WOOD, true))
	put("WardrobeTop", Vector3.new(3.2, 0.3, 2.7), rel(ward, 0, 7.85, -1.4), props(C.woodDark, WOOD, true))
	put("WardrobeBottom", Vector3.new(3.0, 0.3, 2.5), rel(ward, 0, 0.27, -1.4), props(C.wood, WOOD, true))
	put("WardrobeDoor", Vector3.new(1.45, 7.2, 0.1), rel(ward, 0.72, 3.95, -2.6), props(C.wood, WOOD, true))
	put("WardrobeDoorOpen", Vector3.new(1.45, 7.2, 0.1), rel(ward, -1.2, 3.95, -3.28, 70), props(C.wood, WOOD, true))
	local rod = put("WardrobeRod", Vector3.new(2.7, 0.12, 0.12), rel(ward, 0, 6.6, -1.4), props(C.metal, METAL))
	rod.Shape = Enum.PartType.Cylinder
	put("Coat", Vector3.new(0.35, 3.4, 1.7), rel(ward, -0.9, 4.75, -1.4), props(Color3.fromRGB(70, 50, 38), FABRIC))
	put("Coat", Vector3.new(0.35, 3.0, 1.6), rel(ward, -0.35, 4.95, -1.4, 8), props(Color3.fromRGB(40, 48, 70), FABRIC))
	-- Pied-de-biche abandonné contre l'armoire
	local crow = if side then cfAt(1.05, 1.85, 12.7, 0, 0, 10) else cfAt(c1 - 2.75, 1.85, 11.65, 0, 0, -12)
	put("Crowbar", Vector3.new(0.15, 3.6, 0.15), crow, props(Color3.fromRGB(150, 40, 30), METAL))

	---------------------------------------------------------------------------
	-- 7) Petits objets, cadres, tapis, bougie (seconde lumière)
	---------------------------------------------------------------------------
	put("Rug", Vector3.new(5.6, 0.05, 3.6), cfAt(0.6, 0.145, 9.4, 5), props(C.rug, FABRIC))
	put("RugInner", Vector3.new(4.6, 0.01, 2.6), cfAt(0.6, 0.175, 9.4, 5), props(C.rugInner, FABRIC))
	put("Blanket", Vector3.new(2.6, 0.45, 2.0), cfAt(-1.0, 0.4, 10.2, 18), props(C.mustard, FABRIC))
	put("BlanketFold", Vector3.new(2.2, 0.4, 1.0), cfAt(-0.6, 0.62, 9.6, 25, 0, 10), props(C.mustard:Lerp(Color3.new(0, 0, 0), 0.12), FABRIC))
	put("Book", Vector3.new(1.5, 0.32, 1.1), cfAt(2.8, 0.34, 10.3, 30), props(Color3.fromRGB(90, 40, 40), Enum.Material.Leather))
	for k, p in { { 1.4, 9.0, 10 }, { 1.75, 9.3, 40 }, { 1.2, 9.5, -20 } } do
		put("Card", Vector3.new(0.45, 0.02, 0.65), cfAt(p[1], 0.18 + k * 0.01, p[2], p[3]), props(if k == 2 then Color3.fromRGB(200, 40, 40) else Color3.fromRGB(240, 236, 226)))
	end
	-- Miroir fendu au-dessus de la chaise renversée
	if extraLeft then
		local wl = wallCF("left", 8)
		local rail2 = put("CurtainRail", Vector3.new(5.4, 0.18, 0.18), rel(wl, 0, H - 1.7, -0.45), props(Color3.fromRGB(160, 122, 58), METAL))
		rail2.Shape = Enum.PartType.Cylinder
		put("CurtainDrawn", Vector3.new(2.3, 8.0, 0.22), rel(wl, -1.1, H - 5.75, -0.45, 0, 0, 1), props(C.curtain, FABRIC))
		put("CurtainDrawn", Vector3.new(2.3, 7.8, 0.22), rel(wl, 1.15, H - 5.65, -0.45, 0, 0, -2), props(C.curtain, FABRIC))
	else
		local mir = wallCF("left", 6.0)
		put("MirrorFrame", Vector3.new(2.0, 2.8, 0.12), rel(mir, 0, 6.6, -0.12), props(Color3.fromRGB(150, 118, 60), METAL))
		put("Mirror", Vector3.new(1.7, 2.5, 0.05), rel(mir, 0, 6.6, -0.2), props(Color3.fromRGB(150, 160, 165), Enum.Material.Glass, false, { Reflectance = 0.45 }))
		put("MirrorCrack", Vector3.new(0.05, 2.2, 0.03), rel(mir, 0.2, 6.6, -0.24, 0, 0, 25), props(C.scratch))
	end
	-- Tableau de travers au-dessus du fauteuil, portrait au-dessus du lit
	local fr = wallCF("right", 3.0)
	put("Frame", Vector3.new(2.6, 2.0, 0.14), rel(fr, 0, 7.4, -0.13, 0, 0, 7), props(Color3.fromRGB(150, 118, 60), WOOD))
	put("Painting", Vector3.new(2.2, 1.6, 0.05), rel(fr, 0, 7.4, -0.22, 0, 0, 7), props(Color3.fromRGB(60, 92, 112), FABRIC))
	local pt = wallCF("back", sb)
	put("Frame", Vector3.new(2.4, 1.8, 0.14), rel(pt, 0, 8.6, -0.13), props(Color3.fromRGB(150, 118, 60), WOOD))
	put("Painting", Vector3.new(2.0, 1.4, 0.05), rel(pt, 0, 8.6, -0.22), props(Color3.fromRGB(120, 100, 72), FABRIC))
	put("GlassCrack", Vector3.new(0.05, 1.5, 0.02), rel(pt, -0.3, 8.6, -0.255, 0, 0, -35), props(Color3.fromRGB(230, 230, 230)))
	-- Bougies sur une soucoupe : petite lumière près du lit
	local cv = if side then 12.2 else 12.4
	local cs = if side then -1.3 else 2.6
	local canDir = if side then 1 else -1 -- la conserve ouverte, du côté libre
	cyl("Saucer", 0.45, 0.08, cfAt(cs, 0.16, cv), props(Color3.fromRGB(220, 214, 200)))
	cyl("Candle", 0.12, 0.75, cfAt(cs - 0.1, 0.57, cv), props(Color3.fromRGB(236, 228, 206)))
	cyl("Candle", 0.1, 0.45, cfAt(cs + 0.18, 0.42, cv + 0.1), props(Color3.fromRGB(236, 228, 206)))
	local flame = ball("CandleFlame", 0.14, cfAt(cs - 0.1, 1.02, cv), props(Color3.fromRGB(255, 190, 90), Enum.Material.Neon))
	local candle = Instance.new("PointLight")
	candle.Name = "CandleLight"
	candle.Color = Color3.fromRGB(255, 160, 80)
	candle.Brightness = 0.7
	candle.Range = 9
	candle.Shadows = false
	candle.Parent = flame
	cyl("OpenCan", 0.3, 0.6, cfAt(cs + 0.85 * canDir, 0.42, cv - 0.4), props(Color3.fromRGB(176, 64, 52), METAL))
	put("Spoon", Vector3.new(0.06, 0.05, 0.8), cfAt(cs + 0.85 * canDir, 0.75, cv - 0.4, 30, 0, 12), props(C.metal, METAL))
	-- Chaussures et conserves écrasées près du bureau
	if side then
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(3.0, 0.35, 12.2, 15), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(3.55, 0.35, 12.3, -8), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
		cyl("CrushedCan", 0.3, 0.22, cfAt(2.0, 0.25, 11.5), props(Color3.fromRGB(176, 64, 52), METAL))
	else
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(c1 - 1.4, 0.35, 7.1, 15), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(c1 - 0.9, 0.35, 7.5, -8), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
		cyl("CrushedCan", 0.3, 0.22, cfAt(c1 - 3.2, 0.25, 6.4), props(Color3.fromRGB(176, 64, 52), METAL))
	end

	---------------------------------------------------------------------------
	-- Butin : plus de points dans les culs-de-sac éloignés du chemin principal
	---------------------------------------------------------------------------
	local spots = {
		rel(desk, 1.9, 4.1, -1.2).Position, -- sur le bureau, à côté de la lanterne
		cfAt(sb, 2.4, 8.0).Position, -- au pied du lit
		rel(ward, 0.2, 0.9, -3.7).Position, -- devant l'armoire
		rel(win, 2.6, 0.95, -3.4).Position, -- près de la fenêtre
	}
	local count = 3 + (if (m.depth or 0) >= 2 then 1 else 0)
	for k = 1, count do
		ctx.spot(spots[k], "Barricaded")
	end

	-- Budget mesuré (repris dans le rapport) : pièces et lumières du module
	local parts, lights = 0, 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	root:SetAttribute("Parts", parts)
	root:SetAttribute("Lights", lights)
	root.Parent = ctx.level
	Modules.doorPlate(ctx, f, `{m.number or ""} · NE PAS DÉRANGER`, Color3.fromRGB(255, 200, 150))
	return f
end

return RoomBarricaded
