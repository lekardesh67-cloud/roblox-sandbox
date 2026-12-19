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
local Textures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Textures"))

local RoomBarricaded = {}

-- Palette « englouti depuis des semaines » : tout est passé, terni, sali par la boue.
local C = {
	tide = Color3.fromRGB(24, 19, 14),
	wainscot = Color3.fromRGB(46, 34, 26), -- bois gorgé d'eau
	rail = Color3.fromRGB(78, 58, 42),
	skirting = Color3.fromRGB(30, 22, 17),
	crown = Color3.fromRGB(142, 134, 116),
	parquet = Color3.fromRGB(82, 60, 42),
	architrave = Color3.fromRGB(150, 140, 122),
	wood = Color3.fromRGB(84, 58, 42),
	woodDark = Color3.fromRGB(56, 40, 30),
	woodLight = Color3.fromRGB(116, 88, 62),
	mattress = Color3.fromRGB(168, 158, 132),
	metal = Color3.fromRGB(92, 90, 86),
	iron = Color3.fromRGB(104, 98, 90),
	paper = Color3.fromRGB(206, 196, 168),
	ink = Color3.fromRGB(30, 28, 44),
	curtain = Color3.fromRGB(74, 40, 40),
	rug = Color3.fromRGB(82, 46, 42),
	rugInner = Color3.fromRGB(62, 38, 34),
	mustard = Color3.fromRGB(112, 92, 56),
	velvet = Color3.fromRGB(84, 82, 64), -- velours olive délavé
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
	-- Ellipsoïde (maillage intégré « Sphere » étiré à la taille de la pièce : rien à téléverser)
	local function egg(name: string, size: Vector3, cf: CFrame, pr: { [string]: any }): Part
		local p = put(name, size, cf, pr)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end

	---------------------------------------------------------------------------
	-- Motifs dessinés en interface de surface (aucune image à téléverser)
	---------------------------------------------------------------------------
	local function surface(p: BasePart, face: Enum.NormalId): SurfaceGui
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 1
		gui.ClipsDescendants = true
		gui.Parent = p
		return gui
	end
	local function rect(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, transp: number?): Frame
		local fr = Instance.new("Frame")
		fr.BorderSizePixel = 0
		fr.BackgroundColor3 = color
		fr.BackgroundTransparency = transp or 0
		fr.Position = UDim2.fromScale(x, y)
		fr.Size = UDim2.fromScale(w, h)
		fr.Parent = parent
		return fr
	end
	local function gradient(fr: Frame, rotation: number, color: ColorSequence?, transp: NumberSequence?)
		local g = Instance.new("UIGradient")
		g.Rotation = rotation
		if color then
			g.Color = color
		end
		if transp then
			g.Transparency = transp
		end
		g.Parent = fr
	end
	-- Bandes verticales répétées : séquence de couleurs franche sur une période
	local function bands(cols: { { any } }): ColorSequence
		local kp = {}
		for k, c in cols do
			local t0, t1 = c[1] :: number, c[2] :: number
			table.insert(kp, ColorSequenceKeypoint.new(if k == 1 then 0 else t0 + 0.002, c[3]))
			table.insert(kp, ColorSequenceKeypoint.new(if k == #cols then 1 else t1, c[3]))
		end
		return ColorSequence.new(kp)
	end
	local function stripes(gui: SurfaceGui, width: number, period: number, offset: number, seq: ColorSequence)
		local n = math.ceil(width / period) + 1
		for k = 0, n - 1 do
			local fr = rect(gui, (k * period - offset) / width, 0, period / width, 1, Color3.new(1, 1, 1))
			gradient(fr, 0, seq)
		end
	end
	-- Textures téléversées (Config.Textures) : répétées sur la face, décalage en studs
	local function tex(p: BasePart, face: Enum.NormalId, id: string, tu: number, tv: number, offU: number?, offV: number?, transp: number?): Texture
		local t = Instance.new("Texture")
		t.Texture = id
		t.Face = face
		t.StudsPerTileU = tu
		t.StudsPerTileV = tv
		t.OffsetStudsU = offU or 0
		t.OffsetStudsV = offV or 0
		t.Transparency = transp or 0
		t.Parent = p
		return t
	end
	local rng = ctx.rng
	-- voile de boue séchée sur les faces d'un meuble resté sous l'eau
	local function silt(p: BasePart, faces: { Enum.NormalId })
		for _, fc in faces do
			tex(p, fc, Textures.silt, 4, 4, rng:NextNumber(0, 4), rng:NextNumber(0, 4))
		end
	end
	local SAND = Color3.fromRGB(46, 36, 24)
	local FLOOD = Textures.FLOOD -- hauteur de la crue (même valeur sur les meubles)

	---------------------------------------------------------------------------
	-- 1) Grands volumes : sol, habillage des murs, plafond, encadrement de porte
	---------------------------------------------------------------------------
	local parquet = put("Parquet", Vector3.new(c1 - c0, 0.12, v1 - v0), cfAt((c0 + c1) / 2, 0.06, (v0 + v1) / 2), props(C.parquet, Enum.Material.WoodPlanks, true))
	tex(parquet, Enum.NormalId.Top, Textures.silt, 7, 7, 0, 0, 0.05) -- limon déposé par la crue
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
	-- Face de chaque mur tournée vers la pièce (la symétrie M inverse gauche et droite)
	local FACE = {
		front = Enum.NormalId.Front,
		back = Enum.NormalId.Back,
		left = if M == 1 then Enum.NormalId.Right else Enum.NormalId.Left,
		right = if M == 1 then Enum.NormalId.Left else Enum.NormalId.Right,
	}
	type Deco = (Part, Enum.NormalId, number, number, number, number) -> ()
	local function layer(h0: number, h1: number, t: number, color: Color3, material: Enum.Material, name: string, deco: Deco?)
		-- habillage mural : pas d'ombre portée (sinon crénelage en marches sous la lanterne)
		local pr = props(color, material, false, { CastShadow = false })
		-- Découpe en bandes horizontales aux hauts et bas des ouvertures : au-dessus d'une
		-- porte, le mur est d'un seul tenant (plus de jointure verticale dans le prolongement
		-- du chambranle) ; les seules coupes verticales longent les ouvertures.
		local function pieces(a0: number, a1: number, ops: { any }, emit: (number, number, number, number) -> ())
			local cuts = { h0, h1 }
			for _, o in ops do
				for _, yy in { o.bottom, o.top } do
					if yy > h0 + 0.02 and yy < h1 - 0.02 then
						table.insert(cuts, yy)
					end
				end
			end
			table.sort(cuts)
			for k = 1, #cuts - 1 do
				local ya, yb = cuts[k], cuts[k + 1]
				if yb - ya > 0.02 then
					local gaps = {}
					for _, o in ops do
						local a, b = math.max(o.a, a0), math.min(o.b, a1)
						if b > a and o.bottom <= ya + 0.001 and o.top >= yb - 0.001 then
							table.insert(gaps, { a, b })
						end
					end
					table.sort(gaps, function(p, q)
						return p[1] < q[1]
					end)
					local cur = a0
					for _, g in gaps do
						if g[1] - cur > 0.02 then
							emit(cur, g[1], ya, yb)
						end
						cur = math.max(cur, g[2])
					end
					if a1 - cur > 0.02 then
						emit(cur, a1, ya, yb)
					end
				end
			end
		end
		for _, wall in { "front", "back" } do
			local ops = {}
			if wall == "front" then
				table.insert(ops, { a = -3, b = 3, bottom = 0, top = 9 })
			end
			for _, wo in winOpens do
				if wo.wall == wall then
					table.insert(ops, { a = wo.a, b = wo.b, bottom = 3.5, top = 10.5 })
				end
			end
			pieces(c0, c1, ops, function(a, b, ya, yb)
				local vc = if wall == "front" then v0 + t / 2 else v1 - t / 2
				local p = put(name, Vector3.new(b - a, yb - ya, t), cfAt((a + b) / 2, (ya + yb) / 2, vc), pr)
				if deco then
					deco(p, FACE[wall], a, b - a, ya, yb)
				end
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
				local p = put(name, Vector3.new(t, yb - ya, b - a), cfAt(sc, (ya + yb) / 2, (a + b) / 2), pr)
				if deco then
					deco(p, FACE[wall], a, b - a, ya, yb)
				end
			end)
		end
	end

	-- Habillage : papier peint défraîchi en texture (la ligne de crue y est peinte à FLOOD),
	-- lambris gorgé d'eau voilé de boue. L'image couvre 3,45 .. 12,55 studs ; une texture
	-- se lit depuis le haut de la face, d'où le décalage V calculé pour chaque morceau.
	local WP_BOTTOM, WP_TOP = 3.45, 12.55
	local function wallpaperDeco(p: Part, face: Enum.NormalId, a: number, _len: number, _ya: number, yb: number)
		tex(p, face, Textures.roomWallpaper, 6.4, WP_TOP - WP_BOTTOM, a % 6.4, WP_TOP - yb)
	end
	local function wainscotDeco(p: Part, face: Enum.NormalId, a: number, _len: number, _ya: number, _yb: number)
		tex(p, face, Textures.silt, 5, 5, a % 5, 0, 0.1)
	end

	layer(0, 3.2, 0.06, C.wainscot, WOOD, "Wainscot", wainscotDeco)
	layer(3.2, 3.45, 0.22, C.rail, WOOD, "ChairRail")
	layer(WP_BOTTOM, H - 0.45, 0.06, Color3.fromRGB(110, 108, 82), SMOOTH, "Wallpaper", wallpaperDeco)
	-- rebord de sel et de limon séché, clair, en léger relief juste au-dessus de la bande sombre
	-- peinte : le contraste clair/sombre se lit dans la pénombre, même de biais ; les débris
	-- de la crue reposent dessus
	layer(FLOOD - 0.02, FLOOD + 0.1, 0.13, Color3.fromRGB(176, 166, 136), Enum.Material.Salt, "FloodCrust")
	layer(H - 0.45, H, 0.3, C.crown, SMOOTH, "Crown")
	layer(0.12, 0.6, 0.16, C.skirting, WOOD, "Skirting")

	-- Moisissure dans les quatre angles : sur le mur où l'angle tombe à gauche du regard
	-- (l'image est dense contre son bord gauche)
	do
		local corners = { { c0, v0 }, { c1, v0 }, { c0, v1 }, { c1, v1 } }
		local mh = WP_TOP - WP_BOTTOM
		for _, cn in corners do
			for _, wall in { "front", "back", "left", "right" } do
				local along = if wall == "front" or wall == "back" then cn[1] else cn[2]
				local onWall = (wall == "front" and cn[2] == v0) or (wall == "back" and cn[2] == v1) or (wall == "left" and cn[1] == c0) or (wall == "right" and cn[1] == c1)
				if not onWall then
					continue
				end
				local inward = if along == c0 or along == v0 then 1.3 else -1.3
				local w = wallCF(wall, along + inward)
				local cf = rel(w, 0, WP_BOTTOM + mh / 2, -0.1)
				local cornerPos = wallCF(wall, along).Position
				local viewerRight = (-cf.LookVector):Cross(Vector3.yAxis)
				if (cornerPos - cf.Position):Dot(viewerRight) < 0 then
					local p = put("CornerMould", Vector3.new(2.6, mh, 0.02), cf, props(Color3.new(0, 0, 0), SMOOTH, false, { Transparency = 1, CastShadow = false, CanQuery = false }))
					local d = Instance.new("Decal")
					d.Texture = Textures.mould
					d.Face = Enum.NormalId.Front
					d.Parent = p
					break
				end
			end
		end
	end

	-- Encadrement clair autour de la porte : on repère la sortie au premier coup de lampe
	put("Architrave", Vector3.new(0.7, 8.88, 0.34), cfAt(-2.75, 4.56, v0 + 0.17), props(C.architrave, WOOD))
	put("Architrave", Vector3.new(0.7, 8.88, 0.34), cfAt(2.75, 4.56, v0 + 0.17), props(C.architrave, WOOD))
	put("Architrave", Vector3.new(6.2, 0.75, 0.34), cfAt(0, 9.375, v0 + 0.17), props(C.architrave, WOOD))

	-- Suspension morte (ampoule éclatée) et auréole d'humidité au plafond
	put("LampCord", Vector3.new(0.08, 1.8, 0.08), cfAt(0, H - 0.9, 8.2), props(C.woodDark, SMOOTH, false, { CastShadow = false }))
	cyl("DeadShade", 0.85, 0.6, cfAt(0, H - 2.1, 8.2, 0, 0, 12), props(Color3.fromRGB(150, 140, 112), FABRIC, false, { CastShadow = false }))
	ball("BrokenBulb", 0.35, cfAt(0.1, H - 2.55, 8.2), props(Color3.fromRGB(40, 40, 36), Enum.Material.Glass, false, { Transparency = 0.3 }))

	---------------------------------------------------------------------------
	-- 2) La barricade qui a cédé (côté porte)
	---------------------------------------------------------------------------
	-- Griffures franches : 3 entailles parallèles, bois clair mis à nu (ou sombre sur clair)
	local function claws(base: CFrame, len: number, color: Color3)
		for k = 1, 3 do
			local x = (k - 2) * 0.34
			local l = len * (0.78 + 0.08 * ((k * 7) % 4))
			put("ClawMark", Vector3.new(0.13, 0.025, l), rel(base, x, 0, (k - 2) * 0.12, (k - 2) * 2.2), props(color))
		end
	end
	local RAW_WOOD = Color3.fromRGB(206, 168, 118)

	-- Commode repoussée de biais, tiroir du milieu à moitié sorti
	-- (position absolue : laisse toujours libre le passage de 5 studs de la porte,
	-- même dans une chambre d'angle où le mur latéral est plus épais).
	-- Un ton plus clair que le reste du mobilier (silhouette lisible), mais sali : la commode
	-- est restée sous l'eau, voile de boue sur toutes ses faces.
	local dresser = cfAt(-4.75, 1.82, v0 + 2.9, 15)
	local dresserWood = Color3.fromRGB(104, 74, 52)
	local dresserBody = put("Dresser", Vector3.new(4.0, 3.2, 2.0), rel(dresser, 0, 0.1, 0), props(dresserWood, WOOD, true))
	local dresserTop = put("DresserTop", Vector3.new(4.3, 0.16, 2.2), rel(dresser, 0, 1.76, 0), props(C.woodLight, WOOD, true))
	silt(dresserBody, { Enum.NormalId.Front, Enum.NormalId.Left, Enum.NormalId.Right })
	silt(dresserTop, { Enum.NormalId.Top })
	put("DresserPlinth", Vector3.new(4.2, 0.3, 2.1), rel(dresser, 0, -1.4, 0), props(C.woodDark, WOOD, true))
	for k, y in { -0.95, 0.1, 1.05 } do
		local pulled = k == 2
		local z = if pulled then -1.75 else -1.04
		local dr = put("Drawer", Vector3.new(3.6, 0.85, if pulled then 1.5 else 0.08), rel(dresser, 0, y, if pulled then -1.4 else z), props(C.woodLight, WOOD))
		silt(dr, { Enum.NormalId.Front })
		ball("Knob", 0.22, rel(dresser, 0, y, (if pulled then -2.18 else -1.12)), props(Color3.fromRGB(118, 98, 58), METAL))
	end

	-- Sur la commode : rouleau de corde et le canard leurre (bec, ailes, queue relevée)
	cyl("Rope", 0.55, 0.25, rel(dresser, -1.0, 1.97, 0.2), props(Color3.fromRGB(170, 140, 90), FABRIC))
	local duck = rel(dresser, 0.95, 1.84, -0.1, -135) -- de trois quarts vers la porte
	-- caoutchouc mat, un peu terni (plus de reflet)
	local PLASTIC = Enum.Material.Plastic
	local yellow = props(Color3.fromRGB(232, 190, 52), PLASTIC)
	local wingY = props(Color3.fromRGB(212, 162, 40), PLASTIC)
	local orange = props(Color3.fromRGB(214, 104, 30), PLASTIC)
	egg("DuckBody", Vector3.new(1.15, 0.85, 1.6), rel(duck, 0, 0.44, 0.08), yellow)
	egg("DuckBreast", Vector3.new(0.95, 0.75, 0.8), rel(duck, 0, 0.5, -0.42), yellow)
	egg("DuckTail", Vector3.new(0.5, 0.42, 0.7), rel(duck, 0, 0.78, 0.72, 0, -38), yellow)
	egg("DuckNeck", Vector3.new(0.6, 0.6, 0.6), rel(duck, 0, 0.92, -0.42), yellow)
	ball("DuckHead", 0.82, rel(duck, 0, 1.3, -0.5), yellow)
	egg("DuckBeak", Vector3.new(0.5, 0.16, 0.56), rel(duck, 0, 1.2, -0.98, 0, 6), orange)
	egg("DuckBeakLow", Vector3.new(0.4, 0.1, 0.42), rel(duck, 0, 1.1, -0.92), orange)
	for _, x in { -1, 1 } do
		egg("DuckWing", Vector3.new(0.2, 0.5, 0.95), rel(duck, 0.56 * x, 0.6, 0.12, 0, -10, 14 * x), wingY)
		ball("DuckEye", 0.17, rel(duck, 0.27 * x, 1.42, -0.8), props(Color3.fromRGB(20, 20, 24), PLASTIC))
		ball("DuckEyeGlint", 0.06, rel(duck, 0.3 * x, 1.47, -0.86), props(Color3.fromRGB(210, 206, 196), PLASTIC))
	end

	-- Fauteuil renversé sur le dos, pieds en l'air vers la porte, coussin tombé
	local arm = cfAt(4.95, 0, v0 + 3.2, -15)
	local velvet = C.velvet
	put("ArmchairBack", Vector3.new(3.2, 0.7, 3.2), rel(arm, 0, 0.47, 0), props(velvet, FABRIC, true))
	put("ArmchairSeat", Vector3.new(3.2, 2.6, 1.0), rel(arm, 0, 1.42, 2.1), props(velvet, FABRIC, true))
	for _, x in { -1.6, 1.6 } do
		put("ArmchairArm", Vector3.new(0.6, 1.3, 3.0), rel(arm, x, 0.77, 0.9), props(velvet:Lerp(Color3.new(0, 0, 0), 0.18), FABRIC, true))
		put("ArmchairLeg", Vector3.new(0.32, 0.32, 1.3), rel(arm, x * 0.85, 2.3, 3.2), props(C.woodLight, WOOD))
	end
	put("Cushion", Vector3.new(2.4, 0.5, 2.2), cfAt(5.2, 0.39, v0 + 6.6, 35, 0, 6), props(velvet:Lerp(Color3.fromRGB(60, 48, 34), 0.25), FABRIC, true))

	-- Porte arrachée de ses gonds, tombée en biais dans la pièce : le bas contre le seuil,
	-- le haut relevé sur les planches de la barricade. Bois sombre gorgé d'eau, peinture
	-- presque partie, ligne de crue en travers (elle était en place quand l'eau est montée) ;
	-- seuls les éclats frais, côté gonds, sont clairs.
	local leafLen, leafW = 8.6, 4.4
	local leaf = cfAt(0.5, 0.66, v0 + 4.5, 22, 6)
	local doorPaint = Color3.fromRGB(70, 54, 40)
	local doorPart = put("TornDoor", Vector3.new(leafW, 0.3, leafLen), leaf, props(doorPaint, WOOD, true))
	silt(doorPart, { Enum.NormalId.Top })
	for _, p in { { -1.05, -0.1 }, { 1.05, -0.1 } } do
		put("TornDoorPanel", Vector3.new(1.55, 0.06, 7.1), rel(leaf, p[1], 0.17, p[2]), props(doorPaint:Lerp(Color3.fromRGB(96, 88, 70), 0.3), WOOD))
	end
	put("TornDoorFlood", Vector3.new(leafW + 0.04, 0.36, 0.28), rel(leaf, 0, 0, leafLen / 2 - FLOOD), props(C.tide))
	put("TornDoorSoak", Vector3.new(leafW + 0.02, 0.34, FLOOD - 0.15), rel(leaf, 0, 0, leafLen / 2 - FLOOD / 2 + 0.07), props(SAND, SMOOTH, false, { Transparency = 0.35 }))
	-- côté gonds arraché : éclats et charnières tordues
	for k, z in { -3.2, 2.6 } do
		put("TornDoorSplinter", Vector3.new(0.5, 0.22, 0.9), rel(leaf, -leafW / 2 - 0.15, 0, z, 18 * (k % 2 == 0 and 1 or -1)), props(RAW_WOOD, WOOD))
	end
	put("TornDoorHinge", Vector3.new(0.7, 0.05, 0.9), rel(leaf, -leafW / 2 - 0.2, 0.16, -2.8, -25), props(C.metal, METAL))
	Geo.plate(lv, "TornDoorNumber", (rel(leaf, 0, 0.21, -1.0)).Position, (rel(leaf, 0, 1, 0).Position - leaf.Position).Unit, Vector2.new(1.3, 0.55), tostring(m.number or ""), Color3.fromRGB(230, 200, 120), Color3.fromRGB(120, 92, 40))
	claws(rel(leaf, 0.3, 0.2, -2.6, 12), 2.4, Color3.fromRGB(70, 44, 30))
	-- planches de la barricade sous le haut de la porte
	local top = rel(leaf, 0, 0, -leafLen / 2 + 0.9)
	local tp = top.Position
	local base = CFrame.new(tp.X, ctx.y + 0.12, tp.Z) * (cfAt(0, 0, 0, 22).Rotation)
	put("BarricadePlank", Vector3.new(4.8, 0.45, 0.9), base * CFrame.new(0, 0.225, 0.2) * CFrame.Angles(0, math.rad(8), 0), props(C.woodLight, Enum.Material.WoodPlanks, true))
	put("BarricadePlank", Vector3.new(4.4, 0.3, 0.9), base * CFrame.new(0.3, 0.6, -0.3) * CFrame.Angles(0, math.rad(-14), 0), props(C.woodLight:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.WoodPlanks, true))
	put("BarricadePlank", Vector3.new(0.9, 0.2, 3.6), cfAt(-5.2, 0.22, v0 + 5.6, 80), props(C.woodLight, Enum.Material.WoodPlanks, true))

	-- Chambranle : charnières arrachées côté gonds, gâche et éclats côté serrure
	for _, hh in { 1.6, 7.4 } do
		put("JambHinge", Vector3.new(0.08, 0.9, 0.6), cfAt(-2.92, hh, v0 + 0.45, -35), props(C.metal, METAL))
	end
	for k, hh in { 4.0, 5.1 } do
		put("JambSplinter", Vector3.new(0.14, 0.6 + k * 0.15, 0.22), cfAt(2.95, hh, v0 + 0.25, 0, 0, -20 + k * 12), props(RAW_WOOD, WOOD))
	end

	-- Griffures : sur le parquet devant la porte, et dans le mur près du chambranle
	claws(cfAt(-3.3, 0.135, v0 + 6.2, 12), 2.6, RAW_WOOD)
	claws(cfAt(4.3, 6.4, v0 + 0.1, 0, 90), 2.2, Color3.fromRGB(214, 204, 178))

	-- L'avis de passage de Récup & Fils, glissé sous la porte
	paper("RescueInvoice", Vector3.new(1.4, 0.02, 1.8), cfAt(-1.6, 0.135, v0 + 1.2, -20), Enum.NormalId.Top, INVOICE_TEXT, Enum.Font.SourceSans, true)

	---------------------------------------------------------------------------
	-- 3) Le lit sans matelas, la valise ouverte
	---------------------------------------------------------------------------
	local sb = c0 + 2.3
	local bedFront, bedBack = 7.6, v1 - 0.06
	local vb = (bedFront + bedBack) / 2
	local lb = bedBack - bedFront
	put("Headboard", Vector3.new(4.5, 4.4, 0.3), cfAt(sb, 2.32, bedBack - 0.15), props(C.woodDark, WOOD, true))
	-- Débris déposés par la crue sur le haut de la tête de lit (juste sous la ligne)
	put("Driftwood", Vector3.new(2.6, 0.16, 0.16), cfAt(sb - 0.4, 4.6, bedBack - 0.2, 6, 0, 3), props(Color3.fromRGB(120, 100, 76), WOOD))
	put("Weed", Vector3.new(0.08, 0.9, 0.03), cfAt(sb - 1.4, 4.12, bedBack - 0.33, 0, 0, 8), props(Color3.fromRGB(44, 58, 36)))
	put("Footboard", Vector3.new(4.5, 2.4, 0.3), cfAt(sb, 1.32, bedFront + 0.15), props(C.woodDark, WOOD, true))
	put("BedRail", Vector3.new(0.3, 0.6, lb - 0.6), cfAt(c0 + 0.2, 1.3, vb), props(C.wood, WOOD, true))
	put("BedRail", Vector3.new(0.3, 0.6, lb - 0.6), cfAt(c0 + 4.4, 1.3, vb), props(C.wood, WOOD, true))
	for k = 0, 4 do
		put("Slat", Vector3.new(3.9, 0.12, 0.8), cfAt(sb, 1.5, bedFront + 0.6 + k * (lb - 1.2) / 4), props(C.woodLight, WOOD, true))
	end
	put("Pillow", Vector3.new(2.2, 0.55, 1.3), cfAt(sb + 0.2, 1.84, bedBack - 1.2, 6), props(Color3.fromRGB(146, 136, 112), FABRIC))
	local case = cfAt(sb, 1.56, 10.6, 8)
	put("SuitcaseBase", Vector3.new(2.6, 1.0, 3.6), rel(case, 0, 0.5, 0), props(Color3.fromRGB(82, 48, 38), Enum.Material.Leather, true))
	put("SuitcaseLid", Vector3.new(2.6, 0.25, 3.6), rel(case, 0, 1.0 + 1.708, -1.8 - 0.582, 0, -105), props(Color3.fromRGB(82, 48, 38), Enum.Material.Leather))
	put("Clothes", Vector3.new(2.2, 0.35, 1.5), rel(case, 0, 0.88, 0.8, 4), props(Color3.fromRGB(104, 60, 62), FABRIC))
	put("Clothes", Vector3.new(2.2, 0.4, 1.5), rel(case, 0.1, 0.9, -0.8, 12), props(Color3.fromRGB(56, 62, 78), FABRIC))
	put("Sleeve", Vector3.new(0.5, 0.1, 1.6), rel(case, 1.45, 0.75, 0.3, 0, 0, -60), props(Color3.fromRGB(104, 60, 62), FABRIC))

	---------------------------------------------------------------------------
	-- 4) La fenêtre condamnée : radiateur, matelas, rideaux, chaise calée
	---------------------------------------------------------------------------
	local win = if side then wallCF("right", 8) elseif winLocal == "back" then wallCF("back", 0) else wallCF("back", 0)
	for k = 0, 2 do
		put("RadiatorFin", Vector3.new(0.6, 2.0, 0.8), rel(win, -1.4 + k * 1.4, 1.6, -0.6), props(C.iron, METAL, true))
	end
	cyl("RadiatorPipe", 0.12, 4.0, rel(win, 0, 2.45, -0.6, 0, 0, 90), props(C.iron, METAL))
	local mat = rel(win, 0, 6.66, -0.69, 0, 0, 2)
	-- Matelas à coutil rayé bleu et crème, capitonné : on lit tout de suite « matelas »
	local matPart = put("Mattress", Vector3.new(4.4, 8.0, 0.9), mat, props(Color3.fromRGB(122, 112, 92), FABRIC, true))
	do
		local gui = surface(matPart, Enum.NormalId.Front)
		stripes(gui, 4.4, 0.7, 0, bands({
			{ 0, 0.5, Color3.fromRGB(118, 108, 88) },
			{ 0.5, 0.62, Color3.fromRGB(58, 62, 66) },
			{ 0.62, 0.8, Color3.fromRGB(118, 108, 88) },
			{ 0.8, 1, Color3.fromRGB(58, 62, 66) },
		}))
		-- trace de crue : ligne sombre et auréole en dessous
		local below = (FLOOD - 2.66) / 8 -- part du matelas sous la crue
		local soak = rect(gui, 0, 1 - below, 1, below, SAND)
		gradient(soak, 90, nil, NumberSequence.new(0.2, 0.7))
		rect(gui, 0, 1 - below - 0.02, 1, 0.035, C.tide)
	end
	put("MattressPiping", Vector3.new(4.5, 0.14, 0.14), rel(mat, 0, 4.0, -0.4), props(Color3.fromRGB(58, 62, 66), FABRIC))
	put("MattressPiping", Vector3.new(4.5, 0.14, 0.14), rel(mat, 0, -4.0, -0.4), props(Color3.fromRGB(58, 62, 66), FABRIC))
	local railPart = put("CurtainRail", Vector3.new(7.4, 0.18, 0.18), rel(win, 0, H - 1.7, -1.35), props(Color3.fromRGB(104, 86, 52), METAL))
	railPart.Shape = Enum.PartType.Cylinder
	-- Rideau gauche : partie trempée sous la crue, plus sombre, avec la ligne
	local cur = rel(win, -3.0, 0, -1.35, 0, -2)
	local curTop, curBot = H - 1.85, H - 11.45
	put("Curtain", Vector3.new(1.5, curTop - FLOOD - 0.25, 0.22), rel(cur, 0, (curTop + FLOOD + 0.25) / 2, 0), props(C.curtain, FABRIC))
	put("CurtainFlood", Vector3.new(1.54, 0.25, 0.26), rel(cur, 0, FLOOD + 0.125, 0), props(C.tide))
	put("CurtainSoaked", Vector3.new(1.5, FLOOD - curBot, 0.22), rel(cur, 0, (FLOOD + curBot) / 2, 0), props(C.curtain:Lerp(SAND, 0.45), FABRIC))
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
	-- auréoles d'eau au plafond (fuites de l'étage du dessus)
	for _, st in { { rel(win, 1.0, H - 0.02, -3.2, 14), 4.2 }, { cfAt(-1.5, H - 0.02, 7.6, -30), 5.0 } } do
		local sp = put("CeilingStain", Vector3.new(st[2], 0.02, st[2]), st[1], props(C.stain, SMOOTH, false, { Transparency = 1, CastShadow = false, CanQuery = false }))
		local d = Instance.new("Decal")
		d.Texture = Textures.stain
		d.Face = Enum.NormalId.Bottom
		d.Parent = sp
	end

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
	for _, p in { { -1.85, 3.7, -0.6 }, { -1.85, 3.7, -1.25 }, { -1.85, 4.3, -0.92 } } do
		cyl("Can", 0.3, 0.6, rel(desk, p[1], p[2], p[3]), props(Color3.fromRGB(124, 62, 48), METAL))
	end
	for _, p in { { -0.9, -0.6 }, { -0.4, -1.2 } } do
		cyl("Bottle", 0.24, 1.2, rel(desk, p[1], 4.0, p[2]), props(Color3.fromRGB(104, 122, 112), Enum.Material.Glass, false, { Transparency = 0.35 }))
	end
	-- Lanterne à piles : la seule vraie lumière de la pièce
	cyl("LanternBase", 0.5, 0.3, rel(desk, 0.8, 3.55, -1.0), props(Color3.fromRGB(46, 70, 52), METAL))
	local glass = cyl("LanternGlass", 0.4, 0.9, rel(desk, 0.8, 4.15, -1.0), props(Color3.fromRGB(255, 136, 48), Enum.Material.Neon, false, { Transparency = 0.1 }))
	cyl("LanternCap", 0.5, 0.25, rel(desk, 0.8, 4.72, -1.0), props(Color3.fromRGB(46, 70, 52), METAL))
	put("LanternHandle", Vector3.new(0.12, 0.12, 0.8), rel(desk, 0.8, 5.15, -1.0), props(C.metal, METAL))
	local main = Instance.new("PointLight")
	main.Name = "MainLight"
	main.Color = Color3.fromRGB(255, 188, 120)
	main.Brightness = 0.9
	main.Range = 15 -- une flaque de lumière autour du bureau, le reste dans l'ombre
	main.Shadows = true
	main.Parent = glass
	-- Mot griffonné et jours comptés, au mur au-dessus du bureau
	paper("Note", Vector3.new(1.9, 2.5, 0.04), rel(desk, -0.6, 6.5, -0.1, 0, 0, 3), Enum.NormalId.Front, NOTE_TEXT, Enum.Font.IndieFlower)
	ball("NotePin", 0.18, rel(desk, -0.6, 7.65, -0.14), props(Color3.fromRGB(200, 40, 40)))
	for k, x in { 1.0, 1.2, 1.4, 1.6 } do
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
	local wd1 = put("WardrobeDoor", Vector3.new(1.45, 7.2, 0.1), rel(ward, 0.72, 3.95, -2.6), props(C.wood, WOOD, true))
	local wd2 = put("WardrobeDoorOpen", Vector3.new(1.45, 7.2, 0.1), rel(ward, -1.2, 3.95, -3.28, 70), props(C.wood, WOOD, true))
	silt(wd1, { Enum.NormalId.Front })
	silt(wd2, { Enum.NormalId.Front, Enum.NormalId.Back })
	-- Ligne de crue sur l'armoire (même hauteur que sur les murs)
	put("WardrobeFlood", Vector3.new(1.49, 0.24, 0.14), rel(ward, 0.72, FLOOD + 0.12, -2.6), props(C.tide))
	put("WardrobeFlood", Vector3.new(1.49, 0.24, 0.14), rel(ward, -1.2, FLOOD + 0.12, -3.28, 70), props(C.tide))
	local rod = put("WardrobeRod", Vector3.new(2.7, 0.12, 0.12), rel(ward, 0, 6.6, -1.4), props(C.metal, METAL))
	rod.Shape = Enum.PartType.Cylinder
	put("Coat", Vector3.new(0.35, 3.4, 1.7), rel(ward, -0.9, 4.75, -1.4), props(Color3.fromRGB(62, 48, 38), FABRIC))
	put("Coat", Vector3.new(0.35, 3.0, 1.6), rel(ward, -0.35, 4.95, -1.4, 8), props(Color3.fromRGB(44, 48, 58), FABRIC))
	-- Pied-de-biche abandonné contre l'armoire
	local crow = if side then cfAt(1.05, 1.85, 12.7, 0, 0, 10) else cfAt(c1 - 2.75, 1.85, 11.65, 0, 0, -12)
	put("Crowbar", Vector3.new(0.15, 3.6, 0.15), crow, props(Color3.fromRGB(104, 52, 38), Enum.Material.CorrodedMetal))

	---------------------------------------------------------------------------
	-- 7) Petits objets, cadres, tapis, bougie (seconde lumière)
	---------------------------------------------------------------------------
	local rug = put("Rug", Vector3.new(5.6, 0.05, 3.6), cfAt(0.6, 0.145, 9.4, 5), props(C.rug, FABRIC))
	silt(rug, { Enum.NormalId.Top })
	put("Blanket", Vector3.new(2.6, 0.45, 2.0), cfAt(-1.0, 0.4, 10.2, 18), props(C.mustard, FABRIC))
	put("Book", Vector3.new(1.5, 0.32, 1.1), cfAt(2.8, 0.34, 10.3, 30), props(Color3.fromRGB(90, 40, 40), Enum.Material.Leather))
	for k, p in { { 2.3, 9.0, 10 } } do
		put("Card", Vector3.new(0.45, 0.02, 0.65), cfAt(p[1], 0.18 + k * 0.01, p[2], p[3]), props(if k == 2 then Color3.fromRGB(140, 46, 40) else Color3.fromRGB(176, 168, 146)))
	end
	-- Miroir brisé (impact en étoile) au-dessus de la chaise renversée
	if extraLeft then
		local wl = wallCF("left", 8)
		local rail2 = put("CurtainRail", Vector3.new(5.4, 0.18, 0.18), rel(wl, 0, H - 1.7, -0.45), props(Color3.fromRGB(104, 86, 52), METAL))
		rail2.Shape = Enum.PartType.Cylinder
		put("CurtainDrawn", Vector3.new(2.3, 8.0, 0.22), rel(wl, -1.1, H - 5.75, -0.45, 0, 0, 1), props(C.curtain, FABRIC))
		put("CurtainDrawn", Vector3.new(2.3, 7.8, 0.22), rel(wl, 1.15, H - 5.65, -0.45, 0, 0, -2), props(C.curtain, FABRIC))
	else
		local mir = wallCF("left", 6.0)
		local my = 6.6
		put("MirrorFrame", Vector3.new(2.1, 2.9, 0.12), rel(mir, 0, my, -0.12), props(Color3.fromRGB(112, 92, 56), METAL))
		put("Mirror", Vector3.new(1.7, 2.5, 0.05), rel(mir, 0, my, -0.2), props(Color3.fromRGB(58, 62, 60), Enum.Material.Glass, false, { Reflectance = 0.12 }))
		local ix, iy = 0.25, my + 0.35 -- point d'impact
		ball("MirrorImpact", 0.22, rel(mir, ix, iy, -0.2), props(Color3.fromRGB(40, 42, 44)))
		for k = 0, 4 do
			local phi = math.rad(({ 17, 84, 150, 218, 300 })[k + 1])
			local dx, dy = -math.sin(phi), math.cos(phi)
			-- longueur bornée par le bord du miroir
			local tx = if dx > 0.01 then (0.83 - ix) / dx elseif dx < -0.01 then (-0.83 - ix) / dx else math.huge
			local ty = if dy > 0.01 then (my + 1.23 - iy) / dy elseif dy < -0.01 then (my - 1.23 - iy) / dy else math.huge
			local len = math.min(tx, ty) * (if k % 3 == 0 then 1 else 0.6 + 0.1 * k % 0.4)
			put("MirrorCrack", Vector3.new(0.035, len, 0.02), rel(mir, ix + dx * len / 2, iy + dy * len / 2, -0.235, 0, 0, ({ 17, 84, 150, 218, 300 })[k + 1]), props(Color3.fromRGB(150, 156, 152)))
		end
		-- éclat tombé : un morceau manquant, le mur sombre derrière
		put("MirrorHole", Vector3.new(0.5, 0.35, 0.02), rel(mir, ix + 0.18, iy - 0.3, -0.23, 0, 0, 30), props(Color3.fromRGB(34, 30, 28)))
		put("MirrorShard", Vector3.new(0.4, 0.02, 0.3), cfAt(c0 + 1.2, 0.14, 6.2, 25), props(Color3.fromRGB(190, 200, 205), Enum.Material.Glass, false, { Reflectance = 0.5 }))
	end
	-- Toile marine de travers au-dessus du fauteuil (phare au couchant)
	local fr = wallCF("right", 3.0)
	put("Frame", Vector3.new(2.7, 2.1, 0.14), rel(fr, 0, 7.4, -0.13, 0, 0, 7), props(Color3.fromRGB(96, 76, 48), WOOD))
	do
		local canvas = put("Painting", Vector3.new(2.2, 1.6, 0.05), rel(fr, 0, 7.4, -0.22, 0, 0, 7), props(Color3.fromRGB(90, 110, 150)))
		local gui = surface(canvas, Enum.NormalId.Front)
		gui.PixelsPerStud = 60
		local sky = rect(gui, 0, 0, 1, 0.6, Color3.new(1, 1, 1))
		gradient(sky, 90, ColorSequence.new(Color3.fromRGB(86, 104, 150), Color3.fromRGB(244, 176, 112)))
		local sun = rect(gui, 0.58, 0.36, 0.16, 0.22, Color3.fromRGB(255, 228, 160))
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = sun
		local sea = rect(gui, 0, 0.58, 1, 0.42, Color3.new(1, 1, 1))
		gradient(sea, 90, ColorSequence.new(Color3.fromRGB(46, 78, 108), Color3.fromRGB(18, 32, 50)))
		for k = 0, 3 do
			rect(gui, 0.5 + k * 0.03, 0.62 + k * 0.07, 0.22 - k * 0.04, 0.015, Color3.fromRGB(252, 206, 140), 0.2)
		end
		local rock = rect(gui, 0.04, 0.66, 0.32, 0.16, Color3.fromRGB(38, 32, 28))
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.4, 0)
		rc.Parent = rock
		rect(gui, 0.16, 0.3, 0.07, 0.38, Color3.fromRGB(236, 230, 220))
		rect(gui, 0.16, 0.4, 0.07, 0.05, Color3.fromRGB(180, 40, 40))
		rect(gui, 0.16, 0.53, 0.07, 0.05, Color3.fromRGB(180, 40, 40))
		rect(gui, 0.15, 0.26, 0.09, 0.05, Color3.fromRGB(255, 222, 120))
		rect(gui, 0, 0, 1, 1, Color3.fromRGB(70, 56, 30), 0.5) -- vernis jauni, encrassé
	end
	-- Photo sépia de l'inauguration de l'hôtel, au-dessus du lit
	local pt = wallCF("back", sb)
	put("Frame", Vector3.new(2.4, 1.8, 0.14), rel(pt, 0, 8.6, -0.13), props(Color3.fromRGB(96, 76, 48), WOOD))
	do
		local photo = put("Photo", Vector3.new(2.0, 1.4, 0.05), rel(pt, 0, 8.6, -0.22), props(Color3.fromRGB(232, 224, 204)))
		local gui = surface(photo, Enum.NormalId.Front)
		gui.PixelsPerStud = 60
		local img = rect(gui, 0.06, 0.08, 0.88, 0.72, Color3.new(1, 1, 1))
		gradient(img, 90, ColorSequence.new(Color3.fromRGB(214, 192, 150), Color3.fromRGB(170, 140, 100)))
		rect(img, 0.16, 0.24, 0.68, 0.08, Color3.fromRGB(84, 64, 44)) -- corniche
		rect(img, 0.2, 0.32, 0.6, 0.6, Color3.fromRGB(124, 98, 68)) -- façade
		for i = 0, 4 do
			for j = 0, 2 do
				rect(img, 0.24 + i * 0.11, 0.37 + j * 0.15, 0.06, 0.09, Color3.fromRGB(196, 176, 136))
			end
		end
		rect(img, 0.44, 0.8, 0.12, 0.12, Color3.fromRGB(60, 44, 30)) -- porte
		local sign = Instance.new("TextLabel")
		sign.BackgroundTransparency = 1
		sign.Position = UDim2.fromScale(0.16, 0.1)
		sign.Size = UDim2.fromScale(0.68, 0.13)
		sign.Text = "GRAND HÔTEL"
		sign.TextScaled = true
		sign.Font = Enum.Font.Garamond
		sign.TextColor3 = Color3.fromRGB(70, 52, 34)
		sign.Parent = img
		local caption = Instance.new("TextLabel")
		caption.BackgroundTransparency = 1
		caption.Position = UDim2.fromScale(0.06, 0.82)
		caption.Size = UDim2.fromScale(0.88, 0.14)
		caption.Text = "Inauguration · 1931"
		caption.TextScaled = true
		caption.Font = Enum.Font.IndieFlower
		caption.TextColor3 = Color3.fromRGB(60, 50, 70)
		caption.Parent = gui
	end
	-- Bougies sur une soucoupe : petite lumière près du lit
	local cv = if side then 12.2 else 12.4
	local cs = if side then -1.3 else 2.6
	local canDir = if side then 1 else -1 -- la conserve ouverte, du côté libre
	cyl("Saucer", 0.45, 0.08, cfAt(cs, 0.16, cv), props(Color3.fromRGB(220, 214, 200)))
	cyl("Candle", 0.12, 0.75, cfAt(cs - 0.1, 0.57, cv), props(Color3.fromRGB(236, 228, 206)))
	local flame = ball("CandleFlame", 0.14, cfAt(cs - 0.1, 1.02, cv), props(Color3.fromRGB(255, 190, 90), Enum.Material.Neon))
	local candle = Instance.new("PointLight")
	candle.Name = "CandleLight"
	candle.Color = Color3.fromRGB(255, 160, 80)
	candle.Brightness = 0.55
	candle.Range = 7
	candle.Shadows = false
	candle.Parent = flame
	cyl("OpenCan", 0.3, 0.6, cfAt(cs + 0.85 * canDir, 0.42, cv - 0.4), props(Color3.fromRGB(176, 64, 52), METAL))
	-- Chaussures et conserves écrasées près du bureau
	if side then
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(3.0, 0.35, 12.2, 15), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(3.55, 0.35, 12.3, -8), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
	else
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(c1 - 1.4, 0.35, 7.1, 15), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
		put("Shoe", Vector3.new(0.5, 0.45, 1.1), cfAt(c1 - 0.9, 0.35, 7.5, -8), props(Color3.fromRGB(40, 30, 26), Enum.Material.Leather))
	end

	---------------------------------------------------------------------------
	-- 8) La laisse de crue : algues pendues sous la ligne, brindilles et feuilles
	--    déposées sur son rebord, tout autour de la pièce
	---------------------------------------------------------------------------
	local function skip(wall: string, a: number): boolean
		if wall == "front" and math.abs(a) < 3.4 then
			return true
		end
		for _, wo in winOpens do
			if wo.wall == wall and a > wo.a - 1.8 and a < wo.b + 1.8 then
				return true
			end
		end
		return false
	end
	local spans = { front = { c0 + 0.6, c1 - 0.6 }, back = { c0 + 0.6, c1 - 0.6 }, left = { v0 + 0.6, v1 - 0.6 }, right = { v0 + 0.6, v1 - 0.6 } }
	for _, wall in { "front", "back", "left", "right" } do
		local sp = spans[wall]
		local a = sp[1] + rng:NextNumber(0, 0.8)
		local kind = 0
		while a < sp[2] do
			if not skip(wall, a) then
				local w = wallCF(wall, a)
				kind = (kind % 2) + 1
				if kind == 1 then
					local l = rng:NextNumber(0.35, 0.9)
					put("FloodWeed", Vector3.new(0.08, l, 0.03), rel(w, 0, FLOOD - l / 2 + 0.05, -0.18, 0, 0, rng:NextNumber(-12, 12)), props(Color3.fromRGB(44, 60, 36)))
				elseif kind == 2 then
					put("FloodTwig", Vector3.new(rng:NextNumber(0.6, 1.3), 0.07, 0.07), rel(w, 0, FLOOD + 0.1 + 0.035, -0.12, 0, 0, rng:NextNumber(-5, 5)), props(Color3.fromRGB(96, 74, 50), WOOD))
				else
					put("FloodLeaf", Vector3.new(0.3, 0.03, 0.08), rel(w, 0, FLOOD + 0.1 + 0.015, -0.13, rng:NextNumber(-25, 25)), props(Color3.fromRGB(104, 84, 40)))
					put("FloodMud", Vector3.new(0.45, 0.1, 0.06), rel(w, 0.3, FLOOD + 0.1 + 0.05, -0.12), props(Color3.fromRGB(62, 50, 34)))
				end
			end
			a += rng:NextNumber(3.4, 4.8)
		end
	end

	---------------------------------------------------------------------------
	-- Butin : plus de points dans les culs-de-sac éloignés du chemin principal
	---------------------------------------------------------------------------
	local spots = {
		rel(desk, 1.9, 4.1, -1.2).Position, -- sur le bureau, à côté de la lanterne
		cfAt(sb, 2.4, 8.3).Position, -- au pied du lit, sur les lattes, entre le pied de lit et la valise
		rel(ward, 0.2, 0.9, -3.7).Position, -- devant l'armoire
		rel(win, if side then 2.6 else -2.6, 0.95, -3.4).Position, -- près de la fenêtre, du côté opposé au lit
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
