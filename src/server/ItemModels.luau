--!strict
-- Modèles 3D du butin et des objets d'objectif.
-- Deux sources, dans cet ordre :
--   1. un modèle texturé (Config.ItemMeshes), s'il se charge ;
--   2. sinon un modèle construit en pièces, sans aucun asset à télécharger (Builders).
-- Les modèles en pièces doivent rester beaux seuls : ce sont eux qu'on voit quand les
-- serveurs d'assets de Roblox ne répondent pas.
-- Conventions : centré sur l'origine, posé sur y = 0, avant vers -Z, 1,5 à 2,5 studs.
-- Les objets plats (téléphone, montre, lunettes...) sont couchés au sol, comme on les
-- trouverait vraiment.
-- Ajouter un objet : ajouter une fonction dans Builders avec le même id que Config.Items.

local ItemModels = {}

local GOLD = Color3.fromRGB(226, 178, 68)
local GOLD_LIGHT = Color3.fromRGB(250, 214, 120)
local BLACK = Color3.fromRGB(24, 24, 28)
local WHITE = Color3.fromRGB(245, 245, 242)

local UP = CFrame.Angles(0, 0, math.rad(90)) -- axe X d'un cylindre -> axe Y
local ALONG_X = CFrame.Angles(0, 0, math.rad(90)) -- pour cyl : axe Y local -> X
local ALONG_Z = CFrame.Angles(math.rad(90), 0, 0) -- pour cyl : axe Y local -> Z

export type Kit = {
	-- Pièce simple (bloc, boule, cylindre selon shape)
	add: (name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?) -> BasePart,
	-- Ellipsoïde (bloc + maillage sphère intégré, déformable sur les 3 axes)
	ell: (name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?) -> BasePart,
	-- Cylindre dont l'axe suit le Y local de cf
	cyl: (name: string, length: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?) -> BasePart,
	-- Anneau dans le plan XZ local de cf
	ring: (name: string, radius: number, thickness: number, segments: number, cf: CFrame, color: Color3, material: Enum.Material?) -> (),
	-- Arc dans le plan XY local de cf, de l'angle a0 à a1 (radians, 0 = +X)
	arc: (name: string, radius: number, thickness: number, depth: number, a0: number, a1: number, segments: number, cf: CFrame, color: Color3, material: Enum.Material?) -> (),
}

local Builders: { [string]: (k: Kit) -> () } = {
	phone = function(k)
		-- Couché écran vers le haut, coque métal, écran allumé et étoilé
		local metal = Enum.Material.Metal
		k.add("Frame", Vector3.new(0.98, 0.08, 1.88), CFrame.new(0, 0.04, 0), Color3.fromRGB(150, 152, 162), metal)
		k.add("Body", Vector3.new(0.94, 0.1, 1.84), CFrame.new(0, 0.05, 0), Color3.fromRGB(28, 28, 34))
		k.add("Screen", Vector3.new(0.84, 0.02, 1.62), CFrame.new(0, 0.105, 0.02), Color3.fromRGB(52, 118, 178), Enum.Material.Neon)
		k.add("Notch", Vector3.new(0.24, 0.02, 0.05), CFrame.new(0, 0.12, -0.74), BLACK)
		for i, c in { { 0.85, 0.5, 0.1, -0.2 }, { 0.55, -0.9, -0.12, 0.12 }, { 0.42, 1.4, 0.22, 0.22 }, { 0.35, -0.2, -0.05, -0.55 } } do
			k.add(`Crack{i}`, Vector3.new(0.025, 0.02, c[1]), CFrame.new(c[3], 0.12, c[4]) * CFrame.Angles(0, c[2], 0), WHITE)
		end
		k.add("Volume", Vector3.new(0.03, 0.05, 0.28), CFrame.new(0.5, 0.06, -0.35), Color3.fromRGB(150, 152, 162), metal)
		k.add("Power", Vector3.new(0.03, 0.05, 0.16), CFrame.new(-0.5, 0.06, -0.3), Color3.fromRGB(150, 152, 162), metal)
	end,

	duck = function(k)
		-- Canard en plastique : corps ovale, queue relevée, ailes, bec en deux parties
		local yellow = Color3.fromRGB(255, 212, 45)
		local orange = Color3.fromRGB(255, 132, 30)
		k.ell("Body", Vector3.new(1.3, 0.95, 1.7), CFrame.new(0, 0.48, 0.05), yellow)
		k.ell("Tail", Vector3.new(0.55, 0.5, 0.6), CFrame.new(0, 0.78, 0.78) * CFrame.Angles(math.rad(-35), 0, 0), yellow)
		for _, s in { -1, 1 } do
			k.ell("Wing", Vector3.new(0.22, 0.5, 0.85), CFrame.new(s * 0.6, 0.55, 0.12) * CFrame.Angles(0, 0, math.rad(s * 12)), Color3.fromRGB(246, 198, 36))
		end
		k.ell("Head", Vector3.new(0.85, 0.85, 0.85), CFrame.new(0, 1.2, -0.45), yellow)
		k.ell("BeakTop", Vector3.new(0.48, 0.14, 0.42), CFrame.new(0, 1.12, -0.92), orange)
		k.ell("BeakLow", Vector3.new(0.4, 0.1, 0.32), CFrame.new(0, 1.04, -0.86), Color3.fromRGB(228, 104, 24))
		for _, s in { -1, 1 } do
			k.ell("Eye", Vector3.new(0.16, 0.2, 0.1), CFrame.new(s * 0.22, 1.32, -0.82), BLACK)
			k.ell("Shine", Vector3.new(0.05, 0.05, 0.03), CFrame.new(s * 0.22 + 0.03, 1.36, -0.87), WHITE)
		end
	end,

	snow_globe = function(k)
		-- Socle en bois, plaque dorée, petit hôtel enneigé sous la bulle
		local wood = Color3.fromRGB(72, 42, 26)
		k.cyl("Base", 0.45, 1.3, CFrame.new(0, 0.225, 0), wood, Enum.Material.Wood)
		k.cyl("Rim", 0.06, 1.36, CFrame.new(0, 0.45, 0), GOLD, Enum.Material.Metal)
		k.add("Plaque", Vector3.new(0.52, 0.18, 0.04), CFrame.new(0, 0.22, -0.66), GOLD, Enum.Material.Metal)
		k.cyl("Snow", 0.1, 1.04, CFrame.new(0, 0.52, 0), WHITE, Enum.Material.Snow)
		k.add("Hotel", Vector3.new(0.46, 0.56, 0.32), CFrame.new(0, 0.85, 0.02), Color3.fromRGB(168, 38, 44))
		k.add("Roof", Vector3.new(0.56, 0.07, 0.42), CFrame.new(0, 1.165, 0.02), WHITE, Enum.Material.Snow)
		for i, p in { Vector3.new(-0.12, 0.98, -0.15), Vector3.new(0.12, 0.98, -0.15), Vector3.new(-0.12, 0.78, -0.15), Vector3.new(0.12, 0.78, -0.15) } do
			k.add(`Window{i}`, Vector3.new(0.08, 0.09, 0.02), CFrame.new(p), Color3.fromRGB(255, 205, 110), Enum.Material.Neon)
		end
		k.add("Door", Vector3.new(0.1, 0.16, 0.02), CFrame.new(0, 0.65, -0.15), Color3.fromRGB(60, 30, 20))
		k.ell("Tree", Vector3.new(0.2, 0.42, 0.2), CFrame.new(0.36, 0.78, 0.18), Color3.fromRGB(40, 92, 52))
		k.ell("Tree2", Vector3.new(0.16, 0.32, 0.16), CFrame.new(-0.34, 0.73, 0.22), Color3.fromRGB(34, 80, 46))
		local glass = k.ell("Glass", Vector3.new(1.24, 1.24, 1.24), CFrame.new(0, 1.07, 0), Color3.fromRGB(205, 230, 255))
		glass.Transparency = 0.68
		glass.Reflectance = 0.25
		glass.CastShadow = false
	end,

	energy_can = function(k)
		-- Canette noire, bandeau néon vert, éclair, opercule et languette
		local can = Color3.fromRGB(30, 30, 36)
		local silver = Color3.fromRGB(196, 198, 204)
		local green = Color3.fromRGB(120, 255, 60)
		k.cyl("Bottom", 0.06, 0.62, CFrame.new(0, 0.03, 0), silver, Enum.Material.Metal)
		k.cyl("Can", 1.3, 0.7, CFrame.new(0, 0.71, 0), can, Enum.Material.Metal)
		k.cyl("Neck", 0.08, 0.62, CFrame.new(0, 1.4, 0), silver, Enum.Material.Metal)
		k.cyl("Lid", 0.02, 0.56, CFrame.new(0, 1.445, 0), silver, Enum.Material.Metal)
		k.add("Tab", Vector3.new(0.12, 0.02, 0.22), CFrame.new(0, 1.46, -0.06), silver, Enum.Material.Metal)
		k.cyl("Band", 0.32, 0.72, CFrame.new(0, 0.72, 0), green, Enum.Material.Neon)
		k.add("BoltTop", Vector3.new(0.09, 0.3, 0.03), CFrame.new(0.03, 1.12, -0.355) * CFrame.Angles(0, 0, -0.45), green, Enum.Material.Neon)
		k.add("BoltLow", Vector3.new(0.09, 0.3, 0.03), CFrame.new(-0.03, 0.97, -0.355) * CFrame.Angles(0, 0, -0.45), green, Enum.Material.Neon)
		k.add("BoltMid", Vector3.new(0.16, 0.06, 0.03), CFrame.new(0, 1.045, -0.355), green, Enum.Material.Neon)
	end,

	selfie_stick = function(k)
		-- Couchée au sol : poignée caoutchouc, tube télescopique, pince et téléphone rose
		local tube = Color3.fromRGB(70, 72, 80)
		k.cyl("Grip", 0.5, 0.22, CFrame.new(0.82, 0.11, 0) * ALONG_X, BLACK, Enum.Material.Rubber)
		k.cyl("GripEnd", 0.06, 0.24, CFrame.new(1.08, 0.12, 0) * ALONG_X, Color3.fromRGB(40, 40, 46))
		k.ell("Button", Vector3.new(0.08, 0.05, 0.08), CFrame.new(0.68, 0.225, 0), Color3.fromRGB(220, 50, 50))
		k.cyl("Tube", 1.2, 0.1, CFrame.new(-0.02, 0.1, 0) * ALONG_X, tube, Enum.Material.Metal)
		for i, x in { -0.4, 0.05, 0.42 } do
			k.cyl(`Joint{i}`, 0.06, 0.14, CFrame.new(x, 0.1, 0) * ALONG_X, Color3.fromRGB(110, 112, 120), Enum.Material.Metal)
		end
		k.add("Clamp", Vector3.new(0.22, 0.16, 0.46), CFrame.new(-0.7, 0.08, 0), BLACK)
		k.add("Phone", Vector3.new(0.62, 0.06, 0.36), CFrame.new(-1.08, 0.03, 0), Color3.fromRGB(240, 120, 180))
		k.add("Lens", Vector3.new(0.08, 0.02, 0.08), CFrame.new(-1.28, 0.1, -0.1), BLACK)
	end,

	whoopee = function(k)
		-- Coussin gonflé, reflet sur le dessus, embout et sa lèvre
		local pink = Color3.fromRGB(255, 108, 150)
		k.ell("Cushion", Vector3.new(1.6, 0.34, 1.4), CFrame.new(0, 0.17, 0), pink)
		k.ell("Puff", Vector3.new(1.15, 0.14, 0.95), CFrame.new(0, 0.29, 0.03), Color3.fromRGB(255, 150, 182))
		k.cyl("Nozzle", 0.42, 0.26, CFrame.new(0, 0.14, -0.84) * ALONG_Z, Color3.fromRGB(232, 88, 128))
		k.cyl("Lip", 0.06, 0.32, CFrame.new(0, 0.15, -1.06) * ALONG_Z, Color3.fromRGB(214, 70, 110))
	end,

	watch = function(k)
		-- Couchée : bracelet cuir, boîtier doré, lunette, cadran, aiguilles, verre
		local leather = Color3.fromRGB(46, 30, 24)
		k.add("StrapA", Vector3.new(0.42, 0.07, 0.75), CFrame.new(0, 0.035, -0.7), leather, Enum.Material.Leather)
		k.add("StrapB", Vector3.new(0.42, 0.07, 0.75), CFrame.new(0, 0.035, 0.7), leather, Enum.Material.Leather)
		k.add("BuckleA", Vector3.new(0.5, 0.06, 0.05), CFrame.new(0, 0.05, -1.07), GOLD, Enum.Material.Metal)
		k.add("BuckleB", Vector3.new(0.05, 0.06, 0.22), CFrame.new(-0.23, 0.05, -0.98), GOLD, Enum.Material.Metal)
		k.add("BuckleC", Vector3.new(0.05, 0.06, 0.22), CFrame.new(0.23, 0.05, -0.98), GOLD, Enum.Material.Metal)
		k.cyl("Case", 0.22, 0.84, CFrame.new(0, 0.14, 0), GOLD, Enum.Material.Metal).Reflectance = 0.15
		k.ring("Bezel", 0.385, 0.08, 20, CFrame.new(0, 0.262, 0), GOLD_LIGHT, Enum.Material.Metal)
		k.cyl("Face", 0.02, 0.68, CFrame.new(0, 0.26, 0), Color3.fromRGB(244, 240, 228))
		for i = 0, 3 do
			local a = i * math.pi / 2
			k.add(`Mark{i}`, Vector3.new(0.04, 0.012, 0.09), CFrame.new(math.sin(a) * 0.26, 0.274, math.cos(a) * 0.26) * CFrame.Angles(0, a, 0), GOLD, Enum.Material.Metal)
		end
		k.add("HourHand", Vector3.new(0.04, 0.01, 0.17), CFrame.Angles(0, 1.0, 0) * CFrame.new(0, 0.275, -0.07), BLACK)
		k.add("MinuteHand", Vector3.new(0.03, 0.01, 0.25), CFrame.Angles(0, -0.5, 0) * CFrame.new(0, 0.277, -0.11), BLACK)
		k.cyl("Crown", 0.12, 0.1, CFrame.new(0.47, 0.14, 0) * ALONG_X, GOLD_LIGHT, Enum.Material.Metal)
		local glass = k.cyl("Glass", 0.02, 0.7, CFrame.new(0, 0.285, 0), Color3.fromRGB(220, 235, 255))
		glass.Transparency = 0.8
		glass.Reflectance = 0.35
	end,

	rgb_headset = function(k)
		-- Posé sur ses oreillettes : arceau, coussinets, plaques RGB, micro
		local shell = Color3.fromRGB(30, 30, 36)
		k.arc("Band", 0.86, 0.12, 0.32, math.rad(12), math.rad(168), 8, CFrame.new(0, 0.72, 0), shell)
		k.arc("Pad", 0.78, 0.07, 0.24, math.rad(32), math.rad(148), 6, CFrame.new(0, 0.72, 0), Color3.fromRGB(64, 64, 70), Enum.Material.Fabric)
		for _, side in { { -1, Color3.fromRGB(255, 40, 200) }, { 1, Color3.fromRGB(40, 220, 255) } } do
			local s = side[1] :: number
			k.cyl("Cup", 0.32, 0.9, CFrame.new(s * 0.86, 0.5, 0) * ALONG_X, shell)
			k.ell("Cushion", Vector3.new(0.18, 0.8, 0.8), CFrame.new(s * 0.68, 0.5, 0), Color3.fromRGB(52, 52, 58), Enum.Material.Fabric)
			k.cyl("Glow", 0.04, 0.72, CFrame.new(s * 1.035, 0.5, 0) * ALONG_X, side[2] :: Color3, Enum.Material.Neon)
			k.cyl("Hinge", 0.3, 0.12, CFrame.new(s * 0.86, 0.98, 0), shell, Enum.Material.Metal)
		end
		local boom = CFrame.new(-0.98, 0.36, -0.36) * CFrame.Angles(math.rad(-70), 0, 0)
		k.cyl("MicBoom", 0.72, 0.06, boom, Color3.fromRGB(46, 46, 52))
		k.ell("MicTip", Vector3.new(0.15, 0.15, 0.15), boom * CFrame.new(0, 0.38, 0), BLACK, Enum.Material.Fabric)
		k.ell("MicLed", Vector3.new(0.05, 0.05, 0.05), boom * CFrame.new(0, 0.3, -0.06), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	end,

	viral_plush = function(k)
		-- Peluche assise : ventre clair, oreilles doublées, bras, pieds, joues roses
		local fur = Color3.fromRGB(176, 136, 234)
		local light = Color3.fromRGB(234, 214, 250)
		local pink = Color3.fromRGB(255, 158, 196)
		local fabric = Enum.Material.Fabric
		k.ell("Body", Vector3.new(1.2, 1.1, 1.0), CFrame.new(0, 0.55, 0), fur, fabric)
		k.ell("Belly", Vector3.new(0.72, 0.68, 0.2), CFrame.new(0, 0.52, -0.42), light, fabric)
		for _, s in { -1, 1 } do
			k.ell("Foot", Vector3.new(0.42, 0.28, 0.55), CFrame.new(s * 0.3, 0.14, -0.3), fur, fabric)
			k.ell("Sole", Vector3.new(0.3, 0.2, 0.06), CFrame.new(s * 0.3, 0.15, -0.58), light, fabric)
			k.ell("Arm", Vector3.new(0.34, 0.62, 0.34), CFrame.new(s * 0.6, 0.72, -0.12) * CFrame.Angles(math.rad(-20), 0, math.rad(s * 25)), fur, fabric)
		end
		k.ell("Head", Vector3.new(1.15, 1.0, 1.0), CFrame.new(0, 1.45, 0), fur, fabric)
		for _, s in { -1, 1 } do
			local ear = CFrame.new(s * 0.36, 2.0, 0) * CFrame.Angles(0, 0, math.rad(-s * 18))
			k.ell("Ear", Vector3.new(0.34, 0.64, 0.24), ear, fur, fabric)
			k.ell("EarIn", Vector3.new(0.2, 0.44, 0.06), ear * CFrame.new(0, -0.02, -0.11), pink, fabric)
			k.ell("Eye", Vector3.new(0.2, 0.28, 0.08), CFrame.new(s * 0.24, 1.52, -0.46), BLACK)
			k.ell("Shine", Vector3.new(0.07, 0.07, 0.03), CFrame.new(s * 0.24 + 0.04, 1.58, -0.505), WHITE)
			k.ell("Cheek", Vector3.new(0.18, 0.1, 0.05), CFrame.new(s * 0.36, 1.33, -0.38), pink, fabric)
		end
		k.ell("Mouth", Vector3.new(0.26, 0.1, 0.05), CFrame.new(0, 1.3, -0.49), Color3.fromRGB(120, 40, 80))
	end,

	jewel = function(k)
		-- Coussin de velours, collier en or, pendentif diamant lumineux
		local velvet = Color3.fromRGB(140, 18, 38)
		k.add("Cushion", Vector3.new(1.3, 0.28, 1.0), CFrame.new(0, 0.14, 0), velvet, Enum.Material.Fabric)
		k.ell("Puff", Vector3.new(1.24, 0.16, 0.94), CFrame.new(0, 0.28, 0), Color3.fromRGB(160, 24, 46), Enum.Material.Fabric)
		for _, c in { Vector3.new(-0.65, 0.14, -0.5), Vector3.new(0.65, 0.14, -0.5), Vector3.new(-0.65, 0.14, 0.5), Vector3.new(0.65, 0.14, 0.5) } do
			k.ell("Tassel", Vector3.new(0.14, 0.18, 0.14), CFrame.new(c), GOLD, Enum.Material.Metal)
		end
		k.ring("Chain", 0.4, 0.04, 18, CFrame.new(0, 0.345, 0.05), GOLD, Enum.Material.Metal)
		k.cyl("Setting", 0.06, 0.22, CFrame.new(0, 0.36, -0.35), GOLD_LIGHT, Enum.Material.Metal)
		local cut = CFrame.new(0, 0.72, -0.35) * CFrame.Angles(math.rad(45), 0, math.rad(35.26))
		local gem = k.add("Gem", Vector3.new(0.42, 0.42, 0.42), cut, Color3.fromRGB(130, 205, 255), Enum.Material.Glass)
		gem.Transparency = 0.2
		gem.Reflectance = 0.3
		k.add("Core", Vector3.new(0.22, 0.22, 0.22), cut, Color3.fromRGB(170, 228, 255), Enum.Material.Neon)
	end,

	golden_toilet = function(k)
		-- Cuvette en or : pied, bol ovale, abattant relevé, réservoir et chasse
		local gold = Color3.fromRGB(232, 182, 60)
		local metal = Enum.Material.Metal
		k.ell("Foot", Vector3.new(0.7, 0.7, 0.95), CFrame.new(0, 0.35, 0.05), gold, metal)
		k.add("FootPlate", Vector3.new(0.82, 0.06, 1.05), CFrame.new(0, 0.03, 0.05), GOLD_LIGHT, metal)
		k.ell("Bowl", Vector3.new(1.1, 0.62, 1.35), CFrame.new(0, 0.78, -0.12), gold, metal).Reflectance = 0.18
		k.ell("Water", Vector3.new(0.78, 0.03, 0.98), CFrame.new(0, 1.09, -0.12), Color3.fromRGB(70, 120, 140))
		k.ring("Seat", 0.5, 0.12, 16, CFrame.new(0, 1.12, -0.12), GOLD_LIGHT, metal)
		k.add("Tank", Vector3.new(1.2, 0.9, 0.45), CFrame.new(0, 1.5, 0.74), gold, metal).Reflectance = 0.18
		k.add("TankLid", Vector3.new(1.3, 0.08, 0.52), CFrame.new(0, 1.99, 0.74), GOLD_LIGHT, metal)
		k.add("Lid", Vector3.new(1.08, 1.12, 0.07), CFrame.new(0, 1.62, 0.47) * CFrame.Angles(math.rad(10), 0, 0), GOLD_LIGHT, metal)
		k.cyl("Flush", 0.12, 0.08, CFrame.new(-0.65, 1.82, 0.6) * ALONG_X, GOLD_LIGHT, metal)
		k.add("FlushLever", Vector3.new(0.05, 0.05, 0.28), CFrame.new(-0.71, 1.82, 0.48), GOLD_LIGHT, metal)
	end,

	diamond_shades = function(k)
		-- Lunettes couchées : monture dorée, verres miroir, strass sur le haut
		local lens = Color3.fromRGB(36, 54, 86)
		for _, s in { -1, 1 } do
			k.ell("Rim", Vector3.new(0.7, 0.05, 0.52), CFrame.new(s * 0.38, 0.025, 0), GOLD, Enum.Material.Metal)
			local l = k.ell("Lens", Vector3.new(0.6, 0.03, 0.44), CFrame.new(s * 0.38, 0.055, 0), lens)
			l.Reflectance = 0.45
			for i = -2, 2 do
				k.add("Diamond", Vector3.new(0.08, 0.08, 0.08), CFrame.new(s * 0.38 + i * 0.12, 0.08, -0.21 + math.abs(i) * 0.025) * CFrame.Angles(math.rad(45), math.rad(45), 0), Color3.fromRGB(200, 240, 255), Enum.Material.Neon)
			end
			k.add("Arm", Vector3.new(0.05, 0.04, 1.1), CFrame.new(s * 0.72, 0.04, 0.55), GOLD, Enum.Material.Metal)
			k.add("ArmTip", Vector3.new(0.06, 0.06, 0.22), CFrame.new(s * 0.72, 0.04, 1.14), BLACK)
		end
		k.add("Bridge", Vector3.new(0.18, 0.04, 0.06), CFrame.new(0, 0.05, -0.12), GOLD, Enum.Material.Metal)
	end,

	relic = function(k)
		-- Idole dorée du groom sur un socle de marbre : yeux rouges, casquette, mains jointes
		local gold = Color3.fromRGB(236, 186, 64)
		local metal = Enum.Material.Metal
		k.cyl("Pedestal", 0.42, 1.3, CFrame.new(0, 0.21, 0), Color3.fromRGB(228, 224, 216), Enum.Material.Marble)
		k.cyl("Trim", 0.06, 1.34, CFrame.new(0, 0.42, 0), GOLD, metal)
		k.add("Plaque", Vector3.new(0.5, 0.16, 0.04), CFrame.new(0, 0.22, -0.66), GOLD, metal)
		k.ell("Body", Vector3.new(0.78, 1.15, 0.62), CFrame.new(0, 1.02, 0), gold, metal).Reflectance = 0.2
		for _, s in { -1, 1 } do
			k.ell("Arm", Vector3.new(0.22, 0.62, 0.24), CFrame.new(s * 0.3, 1.08, -0.2) * CFrame.Angles(math.rad(-40), 0, math.rad(s * 30)), gold, metal)
			k.add("Button", Vector3.new(0.06, 0.06, 0.04), CFrame.new(s * 0.09, 1.05, -0.3), Color3.fromRGB(180, 30, 30), Enum.Material.Neon)
		end
		k.ell("Hands", Vector3.new(0.26, 0.2, 0.2), CFrame.new(0, 0.86, -0.36), gold, metal)
		k.ell("Head", Vector3.new(0.66, 0.74, 0.62), CFrame.new(0, 1.86, 0), gold, metal).Reflectance = 0.2
		for _, s in { -1, 1 } do
			k.ell("Eye", Vector3.new(0.12, 0.1, 0.05), CFrame.new(s * 0.14, 1.9, -0.3), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
		end
		k.ell("Grin", Vector3.new(0.3, 0.05, 0.04), CFrame.new(0, 1.7, -0.29), Color3.fromRGB(70, 40, 10))
		k.cyl("Cap", 0.26, 0.48, CFrame.new(0, 2.28, 0), Color3.fromRGB(150, 24, 28), Enum.Material.Fabric)
		k.cyl("CapBand", 0.06, 0.5, CFrame.new(0, 2.2, 0), GOLD, metal)
		k.add("Visor", Vector3.new(0.36, 0.04, 0.18), CFrame.new(0, 2.17, -0.26), Color3.fromRGB(120, 18, 22))
	end,

	singing_fish = function(k)
		-- Trophée couché : plaque en bois, poisson bouche ouverte, bouton rouge
		local wood = Color3.fromRGB(104, 66, 38)
		local scales = Color3.fromRGB(92, 110, 58)
		k.add("Plaque", Vector3.new(2.2, 0.14, 1.4), CFrame.new(0, 0.07, 0), wood, Enum.Material.Wood)
		k.add("Bevel", Vector3.new(2.0, 0.04, 1.2), CFrame.new(0, 0.16, 0), Color3.fromRGB(124, 82, 48), Enum.Material.Wood)
		k.ell("Body", Vector3.new(1.6, 0.42, 0.68), CFrame.new(0.05, 0.36, 0), scales)
		k.ell("Belly", Vector3.new(1.15, 0.3, 0.34), CFrame.new(0, 0.34, 0.18), Color3.fromRGB(214, 202, 150))
		for _, s in { -1, 1 } do
			k.add("Tail", Vector3.new(0.42, 0.1, 0.22), CFrame.new(0.96, 0.33, s * 0.13) * CFrame.Angles(0, math.rad(s * 35), 0), scales)
		end
		k.add("Fin", Vector3.new(0.5, 0.08, 0.2), CFrame.new(0.1, 0.33, -0.38) * CFrame.Angles(0, math.rad(-10), 0), Color3.fromRGB(78, 94, 48))
		k.ell("Mouth", Vector3.new(0.22, 0.3, 0.4), CFrame.new(-0.78, 0.36, 0), Color3.fromRGB(150, 30, 36))
		k.ell("Eye", Vector3.new(0.16, 0.08, 0.16), CFrame.new(-0.5, 0.52, -0.06), WHITE)
		k.ell("Pupil", Vector3.new(0.08, 0.05, 0.08), CFrame.new(-0.51, 0.55, -0.07), BLACK)
		k.cyl("Button", 0.06, 0.18, CFrame.new(0.82, 0.18, -0.5), Color3.fromRGB(220, 36, 36))
	end,

	mini_bottle = function(k)
		-- Mignonnette ambrée : épaules arrondies, bouchon doré, étiquette crème à liseré
		local glass = Color3.fromRGB(176, 96, 34)
		k.cyl("Body", 0.9, 0.56, CFrame.new(0, 0.45, 0), glass, Enum.Material.Glass).Transparency = 0.15
		k.ell("Shoulder", Vector3.new(0.56, 0.36, 0.56), CFrame.new(0, 0.92, 0), glass, Enum.Material.Glass).Transparency = 0.15
		k.cyl("Neck", 0.34, 0.2, CFrame.new(0, 1.2, 0), glass, Enum.Material.Glass).Transparency = 0.15
		k.cyl("Cap", 0.18, 0.24, CFrame.new(0, 1.42, 0), GOLD, Enum.Material.Metal)
		k.cyl("Label", 0.42, 0.575, CFrame.new(0, 0.48, 0), Color3.fromRGB(242, 230, 200), Enum.Material.SmoothPlastic)
		k.cyl("LabelTrim", 0.05, 0.58, CFrame.new(0, 0.7, 0), Color3.fromRGB(150, 26, 34))
		k.add("Crest", Vector3.new(0.16, 0.16, 0.02), CFrame.new(0, 0.5, -0.29), GOLD, Enum.Material.Metal)
	end,

	ice_bucket = function(k)
		-- Seau en argent sur pied, anses, glaçons et goulot vert qui dépasse
		local silver = Color3.fromRGB(206, 210, 218)
		local metal = Enum.Material.Metal
		k.cyl("Foot", 0.12, 0.8, CFrame.new(0, 0.06, 0), silver, metal)
		k.cyl("Stem", 0.18, 0.36, CFrame.new(0, 0.2, 0), silver, metal)
		k.cyl("Bucket", 0.95, 1.2, CFrame.new(0, 0.76, 0), silver, metal).Reflectance = 0.3
		k.cyl("Rim", 0.08, 1.28, CFrame.new(0, 1.24, 0), Color3.fromRGB(230, 232, 238), metal)
		for _, s in { -1, 1 } do
			k.ring("Handle", 0.14, 0.05, 8, CFrame.new(s * 0.68, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), silver, metal)
		end
		for i, p in { Vector3.new(-0.25, 1.24, -0.2), Vector3.new(0.22, 1.26, -0.05), Vector3.new(-0.05, 1.27, 0.25), Vector3.new(0.3, 1.22, 0.28) } do
			local ice = k.add(`Ice{i}`, Vector3.new(0.24, 0.22, 0.24), CFrame.new(p) * CFrame.Angles(0.4 * i, 0.7 * i, 0.2), Color3.fromRGB(210, 236, 255), Enum.Material.Ice)
			ice.Transparency = 0.25
		end
		k.cyl("Bottle", 0.7, 0.22, CFrame.new(-0.18, 1.45, 0.1) * CFrame.Angles(0, 0, math.rad(-14)), Color3.fromRGB(30, 82, 44), Enum.Material.Glass)
		k.cyl("Foil", 0.18, 0.24, CFrame.new(-0.27, 1.82, 0.1) * CFrame.Angles(0, 0, math.rad(-14)), GOLD, Enum.Material.Foil)
	end,

	caviar = function(k)
		-- Boîte ronde ouverte : couvercle bleu nuit posé contre, perles noires brillantes, cuillère nacrée
		local metal = Enum.Material.Metal
		local navy = Color3.fromRGB(26, 44, 96)
		k.cyl("Tin", 0.36, 1.2, CFrame.new(0, 0.18, 0), Color3.fromRGB(196, 198, 206), metal)
		k.cyl("Band", 0.16, 1.22, CFrame.new(0, 0.2, 0), navy, metal)
		k.cyl("Roe", 0.06, 1.08, CFrame.new(0, 0.37, 0), Color3.fromRGB(20, 22, 26), Enum.Material.Glass).Reflectance = 0.4
		for i = 1, 10 do
			local a = i * 2.4
			local r = 0.12 + (i % 4) * 0.1
			k.ell(`Pearl{i}`, Vector3.new(0.09, 0.07, 0.09), CFrame.new(math.cos(a) * r, 0.41, math.sin(a) * r), Color3.fromRGB(34, 36, 42), Enum.Material.Glass).Reflectance = 0.5
		end
		k.cyl("Lid", 0.08, 1.24, CFrame.new(0.62, 0.55, 0.42) * CFrame.Angles(math.rad(70), 0, 0), navy, metal)
		k.add("Fish", Vector3.new(0.42, 0.02, 0.14), CFrame.new(0.62, 0.56, 0.36) * CFrame.Angles(math.rad(-20), 0, 0), GOLD, metal)
		k.add("Spoon", Vector3.new(0.08, 0.04, 0.7), CFrame.new(-0.25, 0.45, -0.25) * CFrame.Angles(0, math.rad(35), math.rad(8)), Color3.fromRGB(246, 238, 222), Enum.Material.SmoothPlastic)
		k.ell("SpoonBowl", Vector3.new(0.16, 0.05, 0.22), CFrame.new(-0.05, 0.47, -0.52), Color3.fromRGB(246, 238, 222))
	end,

	dentures = function(k)
		-- Dentier entrouvert : gencives roses, dents blanches et deux dents en or
		local gum = Color3.fromRGB(226, 104, 120)
		for jaw, y in { 0.2, 0.62 } do
			local tilt = if jaw == 2 then CFrame.Angles(math.rad(-18), 0, 0) else CFrame.new()
			local base = CFrame.new(0, y, 0.1) * tilt
			k.arc("Gum", 0.55, 0.22, 0.32, math.rad(200), math.rad(340), 8, base * CFrame.Angles(math.rad(90), 0, 0), gum)
			for t = 0, 7 do
				local a = math.rad(205 + t * 18.5)
				local cf = base * CFrame.new(math.cos(a) * 0.5, if jaw == 1 then 0.16 else -0.16, math.sin(a) * 0.5)
				local gold = t == 2 or t == 5
				k.add(`Tooth{jaw}{t}`, Vector3.new(0.13, 0.17, 0.12), cf * CFrame.Angles(0, -a, 0), if gold then GOLD_LIGHT else WHITE, if gold then Enum.Material.Metal else Enum.Material.SmoothPlastic)
			end
		end
		k.add("Hinge", Vector3.new(0.08, 0.42, 0.1), CFrame.new(-0.5, 0.41, 0.3), Color3.fromRGB(190, 190, 196), Enum.Material.Metal)
		k.add("Hinge2", Vector3.new(0.08, 0.42, 0.1), CFrame.new(0.5, 0.41, 0.3), Color3.fromRGB(190, 190, 196), Enum.Material.Metal)
	end,

	views_plaque = function(k)
		-- Plaque de récompense « 1M » : cadre doré, bouton lecture, pied chevalet
		local metal = Enum.Material.Metal
		k.add("Frame", Vector3.new(1.5, 1.9, 0.12), CFrame.new(0, 1.08, 0.1) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(40, 32, 28), Enum.Material.Wood)
		k.add("Plate", Vector3.new(1.3, 1.7, 0.06), CFrame.new(0, 1.08, 0.02) * CFrame.Angles(math.rad(-12), 0, 0), GOLD, metal).Reflectance = 0.35
		k.add("Button", Vector3.new(0.86, 0.6, 0.06), CFrame.new(0, 1.22, -0.03) * CFrame.Angles(math.rad(-12), 0, 0), GOLD_LIGHT, metal)
		k.add("Play", Vector3.new(0.12, 0.3, 0.07), CFrame.new(-0.05, 1.22, -0.07) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(150, 100, 30), metal)
		k.add("PlayTip", Vector3.new(0.12, 0.16, 0.07), CFrame.new(0.07, 1.22, -0.07) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(150, 100, 30), metal)
		k.add("Plate1M", Vector3.new(0.6, 0.18, 0.05), CFrame.new(0, 0.58, -0.08) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(30, 30, 34))
		k.add("Easel", Vector3.new(0.12, 1.4, 0.1), CFrame.new(0, 0.66, 0.42) * CFrame.Angles(math.rad(25), 0, 0), Color3.fromRGB(40, 32, 28), Enum.Material.Wood)
	end,

	chandelier_tear = function(k)
		-- Grande pampille de cristal en goutte, accroche dorée, posée sur un coussin velours
		k.add("Cushion", Vector3.new(1.4, 0.24, 1.1), CFrame.new(0, 0.12, 0), Color3.fromRGB(110, 24, 40), Enum.Material.Fabric)
		local drop = k.ell("Drop", Vector3.new(0.72, 1.3, 0.72), CFrame.new(0, 0.95, 0), Color3.fromRGB(214, 236, 255), Enum.Material.Glass)
		drop.Transparency = 0.25
		drop.Reflectance = 0.35
		local tip = k.ell("Tip", Vector3.new(0.36, 0.6, 0.36), CFrame.new(0, 1.62, 0), Color3.fromRGB(214, 236, 255), Enum.Material.Glass)
		tip.Transparency = 0.25
		k.ell("Core", Vector3.new(0.26, 0.5, 0.26), CFrame.new(0, 0.95, 0), Color3.fromRGB(190, 230, 255), Enum.Material.Neon).Transparency = 0.4
		k.cyl("Cap", 0.12, 0.22, CFrame.new(0, 1.94, 0), GOLD, Enum.Material.Metal)
		k.ring("Loop", 0.1, 0.04, 8, CFrame.new(0, 2.06, 0) * CFrame.Angles(math.rad(90), 0, 0), GOLD, Enum.Material.Metal)
	end,

	trident = function(k)
		-- Trident de Neptune couché : hampe dorée, trois pointes, perle bleue et algue
		local metal = Enum.Material.Metal
		k.cyl("Shaft", 2.0, 0.12, CFrame.new(0.2, 0.12, 0) * ALONG_X, GOLD, metal)
		k.add("Crossbar", Vector3.new(0.12, 0.12, 0.72), CFrame.new(-0.84, 0.12, 0), GOLD, metal)
		for i, z in { -0.32, 0, 0.32 } do
			local len = if z == 0 then 0.72 else 0.56
			k.add(`Prong{i}`, Vector3.new(len, 0.1, 0.1), CFrame.new(-0.9 - len / 2, 0.12, z), GOLD_LIGHT, metal)
			k.add(`Barb{i}`, Vector3.new(0.18, 0.08, 0.14), CFrame.new(-0.86 - len, 0.12, z) * CFrame.Angles(0, math.rad(45), 0), GOLD_LIGHT, metal)
		end
		k.ell("Pearl", Vector3.new(0.26, 0.26, 0.26), CFrame.new(-0.72, 0.14, 0), Color3.fromRGB(80, 200, 255), Enum.Material.Neon)
		k.cyl("Grip", 0.4, 0.15, CFrame.new(0.7, 0.12, 0) * ALONG_X, Color3.fromRGB(30, 90, 110), Enum.Material.Fabric)
		k.ell("Weed", Vector3.new(0.5, 0.06, 0.2), CFrame.new(0.2, 0.2, 0.12) * CFrame.Angles(0, 0.5, 0), Color3.fromRGB(40, 110, 60))
	end,

	mermaid_egg = function(k)
		-- Œuf nacré irisé dans un nid de coquillages
		local egg = k.ell("Egg", Vector3.new(0.95, 1.25, 0.95), CFrame.new(0, 0.82, 0), Color3.fromRGB(190, 240, 230), Enum.Material.Glass)
		egg.Reflectance = 0.3
		k.ell("Glow", Vector3.new(0.6, 0.8, 0.6), CFrame.new(0, 0.82, 0), Color3.fromRGB(120, 255, 230), Enum.Material.Neon).Transparency = 0.45
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			k.ell(`Shell{i}`, Vector3.new(0.42, 0.18, 0.34), CFrame.new(math.cos(a) * 0.55, 0.1, math.sin(a) * 0.55) * CFrame.Angles(0, -a, 0), if i % 2 == 0 then Color3.fromRGB(250, 214, 200) else Color3.fromRGB(236, 180, 170))
		end
		k.ell("Pearl", Vector3.new(0.18, 0.18, 0.18), CFrame.new(0.5, 0.26, -0.4), WHITE, Enum.Material.Glass)
	end,

	groom_cap = function(k)
		-- Casquette du Groom : rouge sombre, galon doré, visière vernie, deux yeux qui luisent dessous
		local red = Color3.fromRGB(130, 18, 24)
		k.cyl("Crown", 0.62, 1.2, CFrame.new(0, 0.42, 0.04), red, Enum.Material.Fabric)
		k.cyl("Top", 0.08, 1.26, CFrame.new(0, 0.76, 0.04), Color3.fromRGB(110, 14, 20), Enum.Material.Fabric)
		k.cyl("Band", 0.16, 1.24, CFrame.new(0, 0.22, 0.04), GOLD, Enum.Material.Metal)
		k.add("Badge", Vector3.new(0.3, 0.24, 0.04), CFrame.new(0, 0.48, -0.58), GOLD_LIGHT, Enum.Material.Metal)
		k.add("Visor", Vector3.new(0.96, 0.06, 0.5), CFrame.new(0, 0.14, -0.72) * CFrame.Angles(math.rad(-12), 0, 0), BLACK, Enum.Material.Glass)
		for _, s in { -1, 1 } do
			k.ell("Eye", Vector3.new(0.14, 0.08, 0.06), CFrame.new(s * 0.2, 0.06, -0.62), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
		end
	end,

	key = function(k)
		-- Vieille clé d'hôtel couchée : anneau, tige, panneton et porte-clé losange numéroté
		local metal = Enum.Material.Metal
		k.ring("Bow", 0.3, 0.1, 12, CFrame.new(-0.62, 0.06, 0), GOLD, metal)
		k.cyl("Collar", 0.1, 0.2, CFrame.new(-0.28, 0.07, 0) * ALONG_X, GOLD_LIGHT, metal)
		k.cyl("Shaft", 1.05, 0.12, CFrame.new(0.28, 0.06, 0) * ALONG_X, GOLD, metal)
		k.add("Bit", Vector3.new(0.1, 0.08, 0.26), CFrame.new(0.58, 0.05, 0.14), GOLD, metal)
		k.add("Bit2", Vector3.new(0.1, 0.08, 0.18), CFrame.new(0.74, 0.05, 0.1), GOLD, metal)
		k.ring("JumpRing", 0.1, 0.03, 8, CFrame.new(-0.98, 0.05, 0), GOLD_LIGHT, metal)
		local fob = CFrame.new(-1.3, 0.04, 0.18) * CFrame.Angles(0, math.rad(55), 0)
		k.add("Fob", Vector3.new(0.55, 0.07, 0.55), fob * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(150, 22, 30))
		k.add("FobPlate", Vector3.new(0.26, 0.01, 0.3), fob * CFrame.new(0, 0.04, 0), GOLD_LIGHT, metal)
	end,

	fuse = function(k)
		-- Fusible à cartouche couché : tube de verre, filament lumineux, culots et lames
		local brass = Color3.fromRGB(196, 158, 76)
		local tube = k.cyl("Tube", 1.3, 0.46, CFrame.new(0, 0.25, 0) * ALONG_X, Color3.fromRGB(230, 240, 245))
		tube.Transparency = 0.55
		tube.Reflectance = 0.2
		tube.CastShadow = false
		k.cyl("Filament", 1.2, 0.06, CFrame.new(0, 0.25, 0) * ALONG_X, Color3.fromRGB(90, 210, 255), Enum.Material.Neon)
		k.cyl("Label", 0.3, 0.48, CFrame.new(0.3, 0.25, 0) * ALONG_X, Color3.fromRGB(240, 236, 220))
		for _, s in { -1, 1 } do
			k.cyl("Cap", 0.26, 0.52, CFrame.new(s * 0.72, 0.26, 0) * ALONG_X, brass, Enum.Material.Metal)
			k.add("Blade", Vector3.new(0.32, 0.05, 0.22), CFrame.new(s * 0.98, 0.26, 0), brass, Enum.Material.Metal)
		end
	end,

	battery = function(k)
		-- Pile de lanterne 6 V : boîtier, bandeau vert, signes, bornes à ressort, poignée
		local case = Color3.fromRGB(38, 38, 44)
		local green = Color3.fromRGB(120, 255, 90)
		local metal = Enum.Material.Metal
		k.add("Case", Vector3.new(1.1, 1.0, 0.8), CFrame.new(0, 0.5, 0), case)
		k.add("Top", Vector3.new(1.12, 0.06, 0.82), CFrame.new(0, 1.0, 0), Color3.fromRGB(56, 56, 62))
		k.add("Band", Vector3.new(1.12, 0.34, 0.82), CFrame.new(0, 0.6, 0), green, Enum.Material.Neon)
		k.add("PlusH", Vector3.new(0.22, 0.06, 0.02), CFrame.new(-0.25, 0.3, -0.41), WHITE)
		k.add("PlusV", Vector3.new(0.06, 0.22, 0.02), CFrame.new(-0.25, 0.3, -0.41), WHITE)
		k.add("Minus", Vector3.new(0.22, 0.06, 0.02), CFrame.new(0.25, 0.3, -0.41), WHITE)
		for _, x in { -0.28, 0.28 } do
			for i = 0, 3 do
				k.cyl("Spring", 0.04, 0.2 - i * 0.03, CFrame.new(x, 1.06 + i * 0.07, 0), Color3.fromRGB(200, 200, 206), metal)
			end
		end
		k.arc("Handle", 0.42, 0.06, 0.08, math.rad(10), math.rad(170), 7, CFrame.new(0, 1.0, 0.22), Color3.fromRGB(30, 30, 34), metal)
	end,

	-- Objets de survie (ceinture) ----------------------------------------------

	flare = function(k)
		-- Fusée de détresse couchée : tube rouge, bouchon gratteur, étiquette jaune
		k.cyl("Tube", 1.3, 0.32, CFrame.new(0, 0.16, 0) * ALONG_X, Color3.fromRGB(205, 36, 32))
		k.cyl("Label", 0.42, 0.34, CFrame.new(0.15, 0.17, 0) * ALONG_X, Color3.fromRGB(246, 206, 52))
		for _, x in { -0.08, 0.38 } do
			k.cyl("Stripe", 0.04, 0.36, CFrame.new(x, 0.18, 0) * ALONG_X, BLACK)
		end
		k.cyl("Cap", 0.28, 0.36, CFrame.new(-0.72, 0.18, 0) * ALONG_X, BLACK)
		k.cyl("CapRidge", 0.04, 0.38, CFrame.new(-0.6, 0.19, 0) * ALONG_X, Color3.fromRGB(60, 60, 66))
		k.cyl("Wick", 0.08, 0.12, CFrame.new(0.69, 0.16, 0) * ALONG_X, Color3.fromRGB(150, 150, 150))
	end,

	bandage = function(k)
		-- Trousse de secours : boîte blanche, joint, croix rouge dessus et devant, poignée
		local red = Color3.fromRGB(214, 38, 38)
		local white = Color3.fromRGB(236, 236, 230)
		k.add("Box", Vector3.new(1.3, 0.55, 0.9), CFrame.new(0, 0.275, 0), white)
		k.add("Seal", Vector3.new(1.32, 0.03, 0.92), CFrame.new(0, 0.4, 0), Color3.fromRGB(150, 150, 150))
		k.add("TopCrossA", Vector3.new(0.5, 0.02, 0.15), CFrame.new(0, 0.56, 0), red)
		k.add("TopCrossB", Vector3.new(0.15, 0.02, 0.5), CFrame.new(0, 0.56, 0), red)
		k.add("FrontCrossA", Vector3.new(0.3, 0.09, 0.02), CFrame.new(0, 0.22, -0.455), red)
		k.add("FrontCrossB", Vector3.new(0.09, 0.3, 0.02), CFrame.new(0, 0.22, -0.455), red)
		k.add("Latch", Vector3.new(0.16, 0.1, 0.04), CFrame.new(0.42, 0.42, -0.46), Color3.fromRGB(120, 120, 126), Enum.Material.Metal)
		for _, x in { -0.25, 0.25 } do
			k.add("HandlePost", Vector3.new(0.06, 0.1, 0.08), CFrame.new(x, 0.6, 0.25), Color3.fromRGB(60, 60, 66))
		end
		k.add("Handle", Vector3.new(0.56, 0.06, 0.1), CFrame.new(0, 0.66, 0.25), Color3.fromRGB(60, 60, 66))
	end,

	air_can = function(k)
		-- Petite bouteille d'air : corps bleu, fonds bombés, bande blanche, robinet chromé
		local blue = Color3.fromRGB(48, 138, 204)
		local chrome = Color3.fromRGB(205, 208, 214)
		k.ell("BottomDome", Vector3.new(0.5, 0.12, 0.5), CFrame.new(0, 0.06, 0), blue, Enum.Material.Metal)
		k.cyl("Bottle", 1.1, 0.5, CFrame.new(0, 0.6, 0), blue, Enum.Material.Metal)
		k.cyl("Band", 0.22, 0.52, CFrame.new(0, 0.8, 0), WHITE)
		k.ell("TopDome", Vector3.new(0.5, 0.3, 0.5), CFrame.new(0, 1.15, 0), blue, Enum.Material.Metal)
		k.cyl("Neck", 0.12, 0.18, CFrame.new(0, 1.33, 0), chrome, Enum.Material.Metal)
		k.add("Valve", Vector3.new(0.2, 0.16, 0.2), CFrame.new(0, 1.46, 0), chrome, Enum.Material.Metal)
		k.cyl("Knob", 0.06, 0.2, CFrame.new(0.14, 1.46, 0) * ALONG_X, BLACK)
		k.cyl("Mouthpiece", 0.22, 0.1, CFrame.new(0, 1.44, -0.18) * ALONG_Z, BLACK)
		k.cyl("Gauge", 0.04, 0.16, CFrame.new(0, 1.5, 0.12) * ALONG_Z, WHITE)
	end,
}

-- Modèles texturés (Config.ItemMeshes) : chargés une fois, puis clonés.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemMeshes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ItemMeshes"))

local meshCache: { [string]: MeshPart | false } = {}

local function meshTemplate(id: string): MeshPart?
	local cached = meshCache[id]
	if cached ~= nil then
		return cached or nil
	end
	local def = ItemMeshes[id]
	if not def then
		meshCache[id] = false
		return nil
	end
	local ok, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(`rbxassetid://{def.mesh}`), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if not ok or not part then
		warn(`[ItemModels] modèle {id} indisponible, repli sur les pièces : {part}`)
		meshCache[id] = false
		return nil
	end
	local mp = part :: MeshPart
	mp.TextureID = `rbxassetid://{def.texture}`
	local s = mp.Size
	local k = def.size / math.max(s.X, s.Y, s.Z)
	mp.Size = s * k
	mp.Anchored = true
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.CastShadow = true
	mp.Name = "Mesh"
	meshCache[id] = mp
	return mp
end

-- Précharge tous les modèles (appelé au démarrage du serveur, avant la première partie).
function ItemModels.preload()
	for id in ItemMeshes do
		meshTemplate(id)
	end
end

-- Modèles de référence pour l'interface, un par objet du catalogue, dans
-- ReplicatedStorage.ItemTemplates (cases du sac, nettoyage, catalogue). Une seule fois.
local publishing = false
function ItemModels.publishTemplates()
	if publishing then
		return
	end
	publishing = true
	ItemModels.preload()
	local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Items"))
	-- Le dossier peut déjà exister (objets de survie, module Survival) : on le complète
	local templates = ReplicatedStorage:FindFirstChild("ItemTemplates")
	if not templates then
		templates = Instance.new("Folder")
		templates.Name = "ItemTemplates"
		templates.Parent = ReplicatedStorage
	end
	for _, def in Items.List do
		if not (templates :: Instance):FindFirstChild(def.id) then
			local style = (Items.Rarities :: any)[def.rarity] or Items.Rarities.Common
			local m = ItemModels.build(def.id, style.color)
			m.Name = def.id
			m.Parent = templates
		end
	end
end

-- Vrai si l'objet a un modèle construit en pièces.
function ItemModels.has(id: string): boolean
	return Builders[id] ~= nil
end

-- Construit le modèle d'un objet ; renvoie un Model dont le pivot est à l'origine locale.
function ItemModels.build(id: string, rarityColor: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Visual"
	local function add(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		-- Seules les pièces assez grandes projettent une ombre (lampe torche) : les
		-- détails fins n'en ont pas besoin et coûtent du rendu.
		p.CastShadow = math.max(size.X, size.Y, size.Z) >= 0.5
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	local function ell(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): BasePart
		local p = add(name, size, cf, color, material)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	local function cyl(name: string, length: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?): BasePart
		return add(name, Vector3.new(length, diameter, diameter), cf * UP, color, material, Enum.PartType.Cylinder)
	end
	local function ring(name: string, radius: number, thickness: number, segments: number, cf: CFrame, color: Color3, material: Enum.Material?)
		local chord = 2 * radius * math.sin(math.pi / segments) * 1.08
		for i = 0, segments - 1 do
			local a = i / segments * math.pi * 2
			add(name, Vector3.new(thickness, thickness, chord), cf * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius) * CFrame.Angles(0, -a, 0), color, material)
		end
	end
	local function arc(name: string, radius: number, thickness: number, depth: number, a0: number, a1: number, segments: number, cf: CFrame, color: Color3, material: Enum.Material?)
		local step = (a1 - a0) / segments
		local chord = 2 * radius * math.sin(step / 2) * 1.1
		for i = 0, segments - 1 do
			local a = a0 + (i + 0.5) * step
			add(name, Vector3.new(chord, thickness, depth), cf * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0) * CFrame.Angles(0, 0, a + math.pi / 2), color, material)
		end
	end
	local mesh = meshTemplate(id)
	if mesh then
		local p = mesh:Clone()
		p.CFrame = CFrame.new(0, p.Size.Y / 2, 0)
		p.Parent = model
		model.WorldPivot = CFrame.new()
		return model
	end
	local builder = Builders[id]
	if builder then
		builder({ add = add, ell = ell, cyl = cyl, ring = ring, arc = arc })
	else
		add("Box", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 0.6, 0), rarityColor, Enum.Material.Neon)
	end
	model.WorldPivot = CFrame.new()
	return model
end

return ItemModels
