--!nocheck
-- Construction du modèle du Groom (sprint 04, lot A) : à lancer dans Studio, mode Édition.
-- Crée ReplicatedStorage.Groom_Build (modèle articulé, low poly à facettes), à exporter ensuite
-- en assets/replicated/Groom.rbxm avec tools/groom/ExportGroom.luau.
--
-- Repère : pieds au sol en y = 0, regard vers -Z, droite du personnage vers +X.
-- Chaque segment est un Model contenant une pièce « Bone » ancrée (l'articulation) et des pièces
-- soudées à elle. Le client déplace seulement les os (15 écritures par image) : les pièces suivent.
-- Attribut « Parent » de chaque segment : le segment dont il dépend dans la chaîne.

local B = {}

local JACKET = Color3.fromRGB(116, 22, 32)
local JACKET_DARK = Color3.fromRGB(84, 14, 22)
local JACKET_LIGHT = Color3.fromRGB(146, 34, 44)
local GOLD = Color3.fromRGB(212, 166, 74)
local TROUSERS = Color3.fromRGB(26, 24, 30)
local TROUSERS_WET = Color3.fromRGB(16, 22, 22)
local SHOES = Color3.fromRGB(12, 12, 14)
local GLOVES = Color3.fromRGB(226, 220, 204)
local SKIN = Color3.fromRGB(190, 178, 160)
local SKIN_SHADE = Color3.fromRGB(150, 142, 128)
local HAIR = Color3.fromRGB(16, 15, 19)
local SOCKET = Color3.fromRGB(7, 5, 8)
local MOUTH = Color3.fromRGB(26, 8, 12)
local TEETH = Color3.fromRGB(236, 230, 210)
local PUPIL = Color3.fromRGB(255, 228, 160)
local WEED = Color3.fromRGB(34, 52, 30)
local WOOD = Color3.fromRGB(34, 22, 16)

-- Articulations (position du point de rotation, repère du modèle) et parenté.
local JOINTS = {
	{ "Pelvis", Vector3.new(0, 5.0, 0), nil },
	{ "Chest", Vector3.new(0, 5.3, 0), "Pelvis" },
	{ "Neck", Vector3.new(0, 7.08, 0.02), "Chest" },
	{ "Head", Vector3.new(0, 7.84, -0.02), "Neck" },
	{ "UpperArm_R", Vector3.new(0.98, 6.86, 0), "Chest" },
	{ "LowerArm_R", Vector3.new(1.0, 5.3, 0), "UpperArm_R" },
	{ "Hand_R", Vector3.new(1.0, 3.88, 0), "LowerArm_R" },
	{ "UpperArm_L", Vector3.new(-0.98, 6.86, 0), "Chest" },
	{ "LowerArm_L", Vector3.new(-1.0, 5.3, 0), "UpperArm_L" },
	{ "Hand_L", Vector3.new(-1.0, 3.88, 0), "LowerArm_L" },
	{ "Thigh_R", Vector3.new(0.32, 4.95, 0), "Pelvis" },
	{ "Shin_R", Vector3.new(0.32, 2.68, 0), "Thigh_R" },
	{ "Foot_R", Vector3.new(0.32, 0.4, 0), "Shin_R" },
	{ "Thigh_L", Vector3.new(-0.32, 4.95, 0), "Pelvis" },
	{ "Shin_L", Vector3.new(-0.32, 2.68, 0), "Thigh_L" },
	{ "Foot_L", Vector3.new(-0.32, 0.4, 0), "Shin_L" },
}

local segments = {}
local current

local function base(p, name, color, material)
	p.Name = name
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = current
	return p
end

local function box(name, size, cf, color, material)
	local p = base(Instance.new("Part"), name, color, material)
	p.Size = size
	p.CFrame = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	return p
end

local function ball(name, d, pos, color, material)
	local p = base(Instance.new("Part"), name, color, material)
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(d, d, d)
	p.CFrame = CFrame.new(pos)
	return p
end

-- Cylindre vertical (l'axe des cylindres Roblox est X : on le couche sur Y).
local function cyl(name, height, diameter, cf, color, material)
	local p = base(Instance.new("Part"), name, color, material)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	p.CFrame = (if typeof(cf) == "Vector3" then CFrame.new(cf) else cf) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

local function wedge(name, size, cf, color, material)
	local p = base(Instance.new("WedgePart"), name, color, material)
	p.Size = size
	p.CFrame = cf
	return p
end

-- Triangle plein (deux coins de prisme) entre trois points, épaisseur vers l'arrière de la face.
local function tri(name, a, b, c, color, thickness, material)
	thickness = thickness or 0.04
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local w1 = wedge(name, Vector3.new(thickness, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back), color, material)
	local w2 = wedge(name, Vector3.new(thickness, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back), color, material)
	return w1, w2
end

-- Quadrilatère plan (a, b, c, d dans l'ordre) en deux triangles.
local function quad(name, a, b, c, d, color, thickness, material)
	tri(name, a, b, c, color, thickness, material)
	tri(name, a, c, d, color, thickness, material)
end

local function segment(name)
	current = segments[name]
end

---------------------------------------------------------------------------
-- Jambes et chaussures
---------------------------------------------------------------------------
local function legs()
	for _, s in { { "R", 1 }, { "L", -1 } } do
		local side, sx = s[1], s[2]
		local x = 0.32 * sx
		segment("Thigh_" .. side)
		box("Thigh", Vector3.new(0.56, 2.32, 0.58), Vector3.new(x, 3.8, 0), TROUSERS)
		box("ThighFront", Vector3.new(0.42, 2.2, 0.04), Vector3.new(x, 3.82, -0.28), Color3.fromRGB(34, 32, 40))
		segment("Shin_" .. side)
		box("Shin", Vector3.new(0.5, 1.7, 0.52), Vector3.new(x, 1.88, 0), TROUSERS)
		box("ShinWet", Vector3.new(0.53, 0.72, 0.55), Vector3.new(x, 0.74, 0), TROUSERS_WET)
		box("Crease", Vector3.new(0.04, 2.2, 0.03), Vector3.new(x, 1.6, -0.25), Color3.fromRGB(40, 38, 46))
		segment("Foot_" .. side)
		local shine = Enum.Material.SmoothPlastic
		box("Shoe", Vector3.new(0.46, 0.3, 0.82), Vector3.new(x, 0.15, -0.12), SHOES, shine).Reflectance = 0
		local toe = wedge("ShoeToe", Vector3.new(0.44, 0.28, 0.42), CFrame.new(x, 0.14, -0.74), SHOES, shine)
		toe.Reflectance = 0
		box("Heel", Vector3.new(0.44, 0.12, 0.26), Vector3.new(x, 0.06, 0.2), Color3.fromRGB(30, 22, 18))
		box("Ankle", Vector3.new(0.4, 0.26, 0.42), Vector3.new(x, 0.42, 0.02), TROUSERS_WET)
	end
end

---------------------------------------------------------------------------
-- Bassin et veste
---------------------------------------------------------------------------
local function body()
	segment("Pelvis")
	box("Hips", Vector3.new(1.06, 0.62, 0.62), Vector3.new(0, 5.0, 0), TROUSERS)
	box("JacketHem", Vector3.new(1.24, 0.5, 0.8), Vector3.new(0, 5.1, 0), JACKET, Enum.Material.Fabric)
	box("HemPiping", Vector3.new(1.26, 0.06, 0.82), Vector3.new(0, 4.86, 0), GOLD)

	segment("Chest")
	local fab = Enum.Material.Fabric
	box("Waist", Vector3.new(1.16, 0.55, 0.76), Vector3.new(0, 5.6, 0), JACKET, fab)
	box("Ribs", Vector3.new(1.36, 0.82, 0.8), Vector3.new(0, 6.28, 0), JACKET, fab)
	box("UpperChest", Vector3.new(1.56, 0.42, 0.82), Vector3.new(0, 6.86, 0), JACKET, fab)
	-- Dos : couture centrale, martingale et deux boutons dorés
	box("BackSeam", Vector3.new(0.04, 1.9, 0.03), Vector3.new(0, 6.25, 0.415), JACKET_DARK)
	box("BackBelt", Vector3.new(0.7, 0.12, 0.04), Vector3.new(0, 5.55, 0.395), JACKET_DARK, fab)
	for _, sx in { 1, -1 } do
		ball("BackButton", 0.09, Vector3.new(0.28 * sx, 5.55, 0.42), GOLD, Enum.Material.Metal)
	end
	-- Épaules carrées et rembourrées, facette claire sur le dessus
	for _, sx in { 1, -1 } do
		box("ShoulderPad", Vector3.new(0.46, 0.34, 0.84), Vector3.new(0.89 * sx, 6.9, 0), JACKET, fab)
		local inner, outer = 0.4 * sx, 1.11 * sx
		quad("ShoulderTop", Vector3.new(inner, 7.12, -0.42), Vector3.new(outer, 7.08, -0.42), Vector3.new(outer, 7.08, 0.42), Vector3.new(inner, 7.12, 0.42), JACKET_LIGHT, 0.05, fab)
		box("ShoulderEdge", Vector3.new(0.05, 0.36, 0.86), Vector3.new(1.12 * sx, 6.9, 0), JACKET_DARK, fab)
	end
	box("TopFacet", Vector3.new(0.8, 0.05, 0.84), Vector3.new(0, 7.08, 0), JACKET_LIGHT, fab)
	-- Pan croisé : liseré doré vertical puis oblique vers le col
	box("Piping", Vector3.new(0.05, 1.5, 0.03), Vector3.new(-0.12, 5.88, -0.415), GOLD)
	local p0, p1 = Vector3.new(-0.12, 6.62, -0.43), Vector3.new(-0.3, 7.04, -0.43)
	local mid, dir = (p0 + p1) / 2, (p1 - p0)
	box("PipingDiag", Vector3.new(0.05, dir.Magnitude, 0.03), CFrame.lookAt(mid, mid + Vector3.new(0, 0, -1), dir.Unit) * CFrame.Angles(0, 0, 0), GOLD)
	-- Double rangée de boutons dorés
	for row = 0, 3 do
		for _, bx in { -0.36, 0.2 } do
			ball("Button", 0.15, Vector3.new(bx, 6.55 - row * 0.38, -0.42), GOLD, Enum.Material.Metal)
		end
	end
	-- Écusson coquille Saint-Jacques et petite clochette (côté gauche du personnage)
	local cx, cy, cz = -0.5, 6.72, -0.43
	for k = -2, 2 do
		local a = k * 0.32
		box("ShellRib", Vector3.new(0.055, 0.3, 0.035), CFrame.new(cx, cy, cz) * CFrame.Angles(0, 0, a) * CFrame.new(0, 0.13, 0), GOLD, Enum.Material.Metal)
	end
	box("ShellBase", Vector3.new(0.14, 0.06, 0.04), Vector3.new(cx, cy - 0.04, cz - 0.01), GOLD, Enum.Material.Metal)
	box("BadgeLink", Vector3.new(0.03, 0.1, 0.03), Vector3.new(cx, cy - 0.12, cz - 0.01), GOLD, Enum.Material.Metal)
	ball("BadgeBell", 0.13, Vector3.new(cx, cy - 0.22, cz - 0.02), GOLD, Enum.Material.Metal)
	-- Col officier montant, bordé d'or
	box("Collar", Vector3.new(0.58, 0.34, 0.54), Vector3.new(0, 7.24, 0.02), JACKET, fab)
	box("CollarTrim", Vector3.new(0.6, 0.05, 0.03), Vector3.new(0, 7.39, -0.26), GOLD)
	for _, sx in { 1, -1 } do
		box("CollarTrim", Vector3.new(0.03, 0.05, 0.54), Vector3.new(0.295 * sx, 7.39, 0.02), GOLD)
	end
	box("CollarSlit", Vector3.new(0.05, 0.32, 0.03), Vector3.new(0, 7.24, -0.255), SOCKET)
	for _, sx in { 1, -1 } do
		ball("CollarButton", 0.09, Vector3.new(0.15 * sx, 7.22, -0.26), GOLD, Enum.Material.Metal)
	end
	-- Algue accrochée à l'épaule droite (créature noyée, sans excès)
	local w0 = Vector3.new(0.9, 7.12, -0.2)
	for k = 1, 3 do
		local p = w0 + Vector3.new(0.12 + k * 0.03, -0.24 * k, -0.18 + (k % 2) * 0.06)
		box("Seaweed", Vector3.new(0.07, 0.3, 0.02), CFrame.new(p) * CFrame.Angles(0.1, 0, 0.25 * (if k % 2 == 0 then 1 else -1)), WEED, Enum.Material.SmoothPlastic)
	end
end

---------------------------------------------------------------------------
-- Bras, gants et sonnette
---------------------------------------------------------------------------
local function arms()
	local fab = Enum.Material.Fabric
	for _, s in { { "R", 1 }, { "L", -1 } } do
		local side, sx = s[1], s[2]
		local x = 1.0 * sx
		segment("UpperArm_" .. side)
		box("Sleeve", Vector3.new(0.36, 1.6, 0.4), Vector3.new(x, 6.1, 0), JACKET, fab)
		segment("LowerArm_" .. side)
		box("Forearm", Vector3.new(0.32, 1.12, 0.36), Vector3.new(x, 4.76, 0), JACKET, fab)
		box("Cuff", Vector3.new(0.36, 0.3, 0.4), Vector3.new(x, 4.08, 0), JACKET, fab)
		box("CuffStripe", Vector3.new(0.38, 0.045, 0.42), Vector3.new(x, 4.16, 0), GOLD)
		box("CuffStripe", Vector3.new(0.38, 0.045, 0.42), Vector3.new(x, 4.04, 0), GOLD)
		segment("Hand_" .. side)
		box("Palm", Vector3.new(0.2, 0.3, 0.3), Vector3.new(x, 3.72, -0.01), GLOVES)
		box("Knuckles", Vector3.new(0.21, 0.08, 0.31), Vector3.new(x, 3.57, -0.01), GLOVES)
		box("Fingers", Vector3.new(0.18, 0.24, 0.28), CFrame.new(x, 3.45, -0.06) * CFrame.Angles(-0.45, 0, 0), GLOVES)
		box("Thumb", Vector3.new(0.09, 0.2, 0.1), CFrame.new(x - 0.08 * sx, 3.62, -0.17) * CFrame.Angles(0.5, 0, -0.3 * sx), GLOVES)
	end
	-- Sonnette à main (dans la main droite, la gauche vient la tenir en posture d'attente)
	segment("Hand_R")
	local hx = 1.0
	cyl("BellHandle", 0.34, 0.09, Vector3.new(hx, 3.28, -0.02), WOOD)
	cyl("BellCollar", 0.06, 0.14, Vector3.new(hx, 3.1, -0.02), GOLD, Enum.Material.Metal)
	cyl("BellCup", 0.2, 0.26, Vector3.new(hx, 2.98, -0.02), GOLD, Enum.Material.Metal)
	cyl("BellLip", 0.06, 0.36, Vector3.new(hx, 2.86, -0.02), GOLD, Enum.Material.Metal)
	ball("BellClapper", 0.08, Vector3.new(hx, 2.8, -0.02), Color3.fromRGB(120, 90, 50), Enum.Material.Metal)
end

---------------------------------------------------------------------------
-- Tête : visage long à facettes, menton pointu, nez long, orbites noires, grand sourire
-- Coordonnées locales à l'articulation de la tête (y = 7.58 dans le modèle).
---------------------------------------------------------------------------
local function head()
	segment("Head")
	local H = Vector3.new(0, 7.84, -0.02)
	local function at(x, y, z)
		return H + Vector3.new(x, y, z)
	end
	box("Neck", Vector3.new(0.27, 0.85, 0.27), at(0, -0.3, 0.08), SKIN_SHADE)
	-- Crâne
	box("Cranium", Vector3.new(0.84, 0.72, 0.9), at(0, 0.96, 0.02), SKIN)
	-- Pommettes : bloc sous les orbites, puis mâchoire en V jusqu'au menton pointu
	box("Cheeks", Vector3.new(0.8, 0.26, 0.76), at(0, 0.48, -0.03), SKIN)
	local top, tip = 0.35, -0.16
	local zf, zb = -0.41, 0.3
	for _, sx in { 1, -1 } do
		-- face avant (triangle), face arrière, flanc oblique
		tri("Jaw", at(0, top, zf), at(0.4 * sx, top, zf), at(0, tip, zf - 0.06), SKIN, 0.03)
		tri("JawSide", at(0.4 * sx, top, zf), at(0.4 * sx, top, zb), at(0, tip, zf - 0.06), SKIN_SHADE, 0.03)
		tri("JawSide", at(0.4 * sx, top, zb), at(0, tip + 0.1, zb - 0.12), at(0, tip, zf - 0.06), SKIN_SHADE, 0.03)
	end
	box("JawFill", Vector3.new(0.46, 0.34, 0.55), at(0, 0.2, -0.04), SKIN)
	-- Nez long et pointu
	wedge("Nose", Vector3.new(0.13, 0.46, 0.28), CFrame.new(at(0, 0.73, -0.585)), SKIN)
	-- Oreilles
	for _, sx in { 1, -1 } do
		box("Ear", Vector3.new(0.07, 0.24, 0.16), at(0.44 * sx, 0.74, 0.08), SKIN_SHADE)
	end
	-- Orbites : grands creux noirs anguleux, pupilles lumineuses minuscules
	for _, sx in { 1, -1 } do
		local ex = 0.2 * sx
		quad("Socket", at(ex - 0.15 * sx, 0.9, -0.47), at(ex + 0.16 * sx, 0.98, -0.47), at(ex + 0.13 * sx, 0.75, -0.47), at(ex - 0.1 * sx, 0.73, -0.47), SOCKET, 0.03)
		box("SocketDepth", Vector3.new(0.22, 0.14, 0.05), at(ex, 0.85, -0.45), SOCKET)
		local pupil = ball("Pupil", 0.075, at(ex + 0.02 * sx, 0.84, -0.49), PUPIL, Enum.Material.Neon)
		pupil.CastShadow = false
	end
	-- Sourire : bande sombre en arc d'une joue à l'autre, dents du haut et du bas
	local N = 9
	local function arc(t)
		return Vector3.new(0.35 * t, 0.26 + 0.2 * t * t, 0)
	end
	for i = 0, N - 1 do
		local t0, t1 = -1 + 2 * i / N, -1 + 2 * (i + 1) / N
		local a, b = arc(t0), arc(t1)
		local mid, d = (a + b) / 2, b - a
		local len = d.Magnitude
		local roll = math.atan2(d.Y, d.X)
		local edge = math.abs((t0 + t1) / 2)
		local hgt = 0.15 - 0.07 * edge
		local cf = CFrame.new(at(mid.X, mid.Y, -0.44)) * CFrame.Angles(0, 0, roll)
		box("Mouth", Vector3.new(len + 0.02, hgt, 0.03), cf, MOUTH)
		if edge < 0.9 then
			box("ToothTop", Vector3.new(len - 0.008, hgt * 0.38, 0.03), cf * CFrame.new(0, hgt * 0.22, -0.012), TEETH)
			box("ToothLow", Vector3.new(len - 0.01, hgt * 0.3, 0.03), cf * CFrame.new(0, -hgt * 0.26, -0.012), TEETH)
		end
	end
	-- Cheveux noirs en mèches anguleuses
	box("HairCap", Vector3.new(0.88, 0.14, 0.94), at(0, 1.36, 0.03), HAIR)
	box("HairBack", Vector3.new(0.92, 0.62, 0.1), at(0, 1.02, 0.5), HAIR)
	tri("HairNape", at(-0.45, 0.72, 0.52), at(0.45, 0.72, 0.52), at(0.05, 0.38, 0.42), HAIR, 0.06)
	box("HairNapeFill", Vector3.new(0.86, 0.2, 0.1), at(0, 0.66, 0.47), HAIR)
	for _, sx in { 1, -1 } do
		box("HairSide", Vector3.new(0.08, 0.42, 0.72), at(0.46 * sx, 1.1, 0.1), HAIR)
		tri("Sideburn", at(0.46 * sx, 0.92, -0.2), at(0.46 * sx, 0.92, 0.18), at(0.47 * sx, 0.66, 0.02), HAIR, 0.06)
	end
	-- Frange : pointes qui tombent sur le front et ombrent les yeux
	local bangs = { { -0.38, 0.92 }, { -0.24, 0.86 }, { -0.08, 0.95 }, { 0.07, 0.88 }, { 0.21, 0.93 }, { 0.34, 0.87 }, { 0.44, 1.0 } }
	for i, b in bangs do
		local x0 = b[1]
		tri("Bang", at(x0 - 0.1, 1.32, -0.5), at(x0 + 0.1, 1.32, -0.5), at(x0 + (if i % 2 == 0 then 0.05 else -0.04), b[2], -0.52), HAIR, 0.05)
	end
	-- Mèches rebelles sur les côtés et derrière
	for _, sp in { { 0.5, 1.15, 0.2, 0.68, 1.3 }, { -0.5, 1.12, 0.25, -0.7, 1.22 }, { 0.3, 1.3, 0.5, 0.42, 1.42 }, { -0.25, 1.28, 0.52, -0.4, 1.4 } } do
		tri("HairSpike", at(sp[1], sp[2], sp[3] - 0.14), at(sp[1], sp[2] + 0.06, sp[3] + 0.14), at(sp[4], sp[5], sp[3]), HAIR, 0.05)
	end
	-- Calot (pillbox) bordeaux à deux galons dorés, incliné sur le côté
	local hat = CFrame.new(at(-0.06, 1.55, 0.02)) * CFrame.Angles(0.06, 0, 0.22)
	cyl("HatBody", 0.32, 0.76, hat, JACKET, Enum.Material.Fabric)
	cyl("HatTop", 0.05, 0.8, hat * CFrame.new(0, 0.17, 0), JACKET_LIGHT, Enum.Material.Fabric)
	cyl("HatBand", 0.045, 0.78, hat * CFrame.new(0, -0.12, 0), GOLD)
	cyl("HatBand", 0.045, 0.79, hat * CFrame.new(0, 0.1, 0), GOLD)
	-- Lueur des yeux (très faible, éclaire le haut du visage dans le noir)
end

---------------------------------------------------------------------------
-- Assemblage
---------------------------------------------------------------------------
function B.build(): Model
	local model = Instance.new("Model")
	model.Name = "Groom"
	for _, j in JOINTS do
		local seg = Instance.new("Model")
		seg.Name = j[1]
		if j[3] then
			seg:SetAttribute("Parent", j[3])
		end
		local bone = Instance.new("Part")
		bone.Name = "Bone"
		bone.Size = Vector3.new(0.2, 0.2, 0.2)
		bone.Transparency = 1
		bone.Anchored = true
		bone.CanCollide = false
		bone.CanQuery = false
		bone.CanTouch = false
		bone.CFrame = CFrame.new(j[2])
		bone.Parent = seg
		seg.Parent = model
		segments[j[1]] = seg
	end
	legs()
	body()
	arms()
	head()
	-- Lumière des yeux, gouttes d'eau : portées par les os
	local eyes = Instance.new("PointLight")
	eyes.Name = "EyeGlow"
	eyes.Color = Color3.fromRGB(255, 214, 150)
	eyes.Range = 3.2
	eyes.Brightness = 0.9
	eyes.Shadows = false
	local glowAnchor = Instance.new("Attachment")
	glowAnchor.Name = "EyeGlowAt"
	glowAnchor.Position = Vector3.new(0, 0.85, -0.7)
	glowAnchor.Parent = segments.Head.Bone
	eyes.Parent = glowAnchor
	for _, name in { "Pelvis", "Hand_R", "Hand_L", "Chest" } do
		local at = Instance.new("Attachment")
		at.Name = "DripAt"
		at.Parent = segments[name].Bone
		if name == "Pelvis" then
			at.Position = Vector3.new(0, -0.15, 0)
		elseif name == "Chest" then
			at.Position = Vector3.new(0.9, 1.6, 0)
		else
			at.Position = Vector3.new(0, -0.3, 0)
		end
		-- Eau qui goutte de l'uniforme et des gants
		local drip = Instance.new("ParticleEmitter")
		drip.Name = "Drip"
		drip.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		drip.Color = ColorSequence.new(Color3.fromRGB(150, 190, 200))
		drip.LightEmission = 0.2
		drip.Transparency = NumberSequence.new(0.35)
		drip.Size = NumberSequence.new(0.07)
		drip.Rate = if name == "Pelvis" then 9 else 4
		drip.Lifetime = NumberRange.new(0.45, 0.8)
		drip.Speed = NumberRange.new(0, 0.4)
		drip.Acceleration = Vector3.new(0, -45, 0)
		drip.SpreadAngle = Vector2.new(25, 25)
		drip.Parent = at
	end
	-- Soudures : chaque pièce suit l'os de son segment
	local count = 0
	for _, seg in model:GetChildren() do
		local bone = seg:FindFirstChild("Bone")
		for _, p in seg:GetChildren() do
			if p:IsA("BasePart") and p ~= bone then
				local w = Instance.new("WeldConstraint")
				w.Part0 = bone
				w.Part1 = p
				w.Parent = p
				p.Anchored = false
				count += 1
			end
		end
		seg.WorldPivot = bone.CFrame
	end
	model.WorldPivot = CFrame.new()
	model:SetAttribute("Parts", count)
	model:SetAttribute("Height", 9.5)
	return model
end

return B
