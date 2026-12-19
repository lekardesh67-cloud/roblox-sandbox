--!strict
-- Façade du Grand Hôtel Marée vue depuis le port (lieu lobby) : une coque légère posée à
-- l'emplacement exact du vrai hôtel, avec ses fenêtres qui grésillent, son enseigne et son toit.
-- On n'y entre pas : l'hôtel jouable n'existe que dans le lieu « partie ».
-- La face Nord, invisible depuis le port, reste nue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Geo = require(script.Parent:WaitForChild("Geo"))

local HotelFacade = {}

local FACADE = Color3.fromRGB(226, 212, 186)
local FACADE_DARK = Color3.fromRGB(120, 92, 70)
local BAND = Color3.fromRGB(245, 238, 225)
local DARK_GLASS = Color3.fromRGB(16, 22, 28)
local WARM = Color3.fromRGB(255, 186, 110)
local COLD = Color3.fromRGB(150, 196, 255)

function HotelFacade.build(): Model
	local existing = workspace:FindFirstChild("HotelFacade")
	if existing and existing:IsA("Model") then
		return existing
	end
	local m = Instance.new("Model")
	m.Name = "HotelFacade"
	local O = B.Origin
	local SX, SZ, FH = B.Size.X, B.Size.Z, B.FloorHeight
	local floors = 5 -- niveaux habités ; le 6e est le toit
	local roofY = O.Y + floors * FH
	local x0, x1, z0, z1 = O.X, O.X + SX, O.Z, O.Z + SZ
	local rng = Random.new(1931)

	-- Socle, corps du bâtiment et rez-de-chaussée plus sombre
	Geo.box(m, "Plinth", Vector3.new(x0 - 2, O.Y - 8, z0 - 2), Vector3.new(x1 + 2, O.Y - 1.6, z1 + 2), { Color = Color3.fromRGB(110, 100, 90), Material = Enum.Material.Slate })
	Geo.box(m, "Body", Vector3.new(x0, O.Y - 1, z0), Vector3.new(x1, roofY, z1), { Color = FACADE, Material = Enum.Material.Concrete })
	Geo.box(m, "GroundBand", Vector3.new(x0 - 0.05, O.Y - 1, z0 - 0.05), Vector3.new(x1 + 0.05, O.Y + FH - 1, z1 + 0.05), { Color = FACADE_DARK, Material = Enum.Material.Concrete })
	for k = 1, 3 do
		Geo.box(m, "EntranceStep", Vector3.new(O.X + SX / 2 - 7, O.Y - 1.3 - k, z0 - 2 - k * 2), Vector3.new(O.X + SX / 2 + 7, O.Y - 0.3 - k, z0 - 2), { Color = Color3.fromRGB(230, 226, 216), Material = Enum.Material.Marble })
	end

	-- Fenêtres : Sud, Est et Ouest (les faces visibles depuis le port)
	local sides = {
		{ name = "S", from = x0, to = x1, fixed = z0, axis = "X", out = -1 },
		{ name = "E", from = z0, to = z1, fixed = x1, axis = "Z", out = 1 },
		{ name = "W", from = z0, to = z1, fixed = x0, axis = "Z", out = -1 },
	}
	for i = 1, floors do
		local y = O.Y + (i - 1) * FH
		for _, s in sides do
			local n = math.floor((s.to - s.from) / 9)
			local step = (s.to - s.from) / n
			for k = 1, n do
				local c = s.from + (k - 0.5) * step
				local entrance = i == 1 and s.name == "S" and math.abs(c - (O.X + SX / 2)) < 6
				local balcony = i == 3 and s.name == "S" and c > O.X + 86 and c < O.X + 102
				if entrance or balcony then
					continue
				end
				local lit = rng:NextNumber() < 0.14
				local color = if lit then (if rng:NextNumber() < 0.65 then WARM else COLD) else DARK_GLASS
				local depth = s.fixed + s.out * 0.1
				local a = if s.axis == "X" then Vector3.new(c - 2, y + 2.5, depth - 0.1) else Vector3.new(depth - 0.1, y + 2.5, c - 2)
				local b = if s.axis == "X" then Vector3.new(c + 2, y + 9, depth + 0.1) else Vector3.new(depth + 0.1, y + 9, c + 2)
				local win = Geo.box(m, "Window", a, b, {
					Color = color,
					Material = if lit then Enum.Material.Neon else Enum.Material.Glass,
					Reflectance = if lit then 0 else 0.25,
					CastShadow = false,
				})
				if win and lit and rng:NextNumber() < 0.45 then
					win:AddTag("Flicker")
					win:SetAttribute("FarFlicker", true) -- grésille même vu de loin, depuis le quai
				end
				-- Appui de fenêtre
				local sd = s.fixed + s.out * 0.5
				local sa = if s.axis == "X" then Vector3.new(c - 2.3, y + 2.2, sd - 0.4) else Vector3.new(sd - 0.4, y + 2.2, c - 2.3)
				local sb = if s.axis == "X" then Vector3.new(c + 2.3, y + 2.5, sd + 0.4) else Vector3.new(sd + 0.4, y + 2.5, c + 2.3)
				Geo.box(m, "Sill", sa, sb, { Color = BAND, Material = Enum.Material.Concrete })
			end
		end
		-- Corniche en haut de chaque niveau
		local cy = y + FH - 1
		Geo.box(m, "Cornice", Vector3.new(x0 - 1.4, cy - 0.7, z0 - 1.4), Vector3.new(x1 + 1.4, cy, z1 + 1.4), { Color = BAND, Material = Enum.Material.Concrete })
	end

	-- Hall d'entrée : grande baie à peine éclairée (secours)
	local cx = O.X + SX / 2
	local hall = Geo.box(m, "EntranceGlass", Vector3.new(cx - 5, O.Y, z0 - 0.2), Vector3.new(cx + 5, O.Y + 10, z0), { Color = Color3.fromRGB(70, 110, 120), Material = Enum.Material.Neon, Transparency = 0.35, CastShadow = false })
	if hall then
		Geo.light(hall, Color3.fromRGB(110, 200, 190), 1.6, 16)
		hall:AddTag("Flicker")
		hall:SetAttribute("FarFlicker", true)
	end
	Geo.box(m, "Canopy", Vector3.new(cx - 8, O.Y + 10.5, z0 - 6), Vector3.new(cx + 8, O.Y + 11.2, z0), { Color = Color3.fromRGB(60, 30, 28), Material = Enum.Material.Fabric })

	-- Balcon de la sortie de secours (3e)
	local by = O.Y + 2 * FH
	Geo.box(m, "Balcony", Vector3.new(O.X + 86, by - 1, z0 - 10), Vector3.new(O.X + 102, by, z0), { Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
	Geo.box(m, "BalconyRail", Vector3.new(O.X + 86, by, z0 - 10), Vector3.new(O.X + 102, by + 3, z0 - 9.7), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal })
	Geo.box(m, "BalconyDoor", Vector3.new(O.X + 91, by, z0 - 0.2), Vector3.new(O.X + 97, by + 9, z0), { Color = DARK_GLASS, Material = Enum.Material.Glass, Reflectance = 0.25 })
	local exitSign = Geo.box(m, "ExitLight", Vector3.new(O.X + 93, by + 9.4, z0 - 0.3), Vector3.new(O.X + 95, by + 10.2, z0), { Color = Color3.fromRGB(90, 255, 140), Material = Enum.Material.Neon, CastShadow = false })
	if exitSign then
		exitSign:AddTag("Flicker")
		exitSign:SetAttribute("FarFlicker", true)
	end

	-- Toit : parapet, réservoirs, antenne radio et balise de l'hélistation
	local parapet = { Color = FACADE, Material = Enum.Material.Concrete }
	local top = roofY + B.RoofParapet
	Geo.box(m, "Parapet", Vector3.new(x0, roofY, z0), Vector3.new(x1, top, z0 + 1), parapet)
	Geo.box(m, "Parapet", Vector3.new(x0, roofY, z1 - 1), Vector3.new(x1, top, z1), parapet)
	Geo.box(m, "Parapet", Vector3.new(x0, roofY, z0), Vector3.new(x0 + 1, top, z1), parapet)
	Geo.box(m, "Parapet", Vector3.new(x1 - 1, roofY, z0), Vector3.new(x1, top, z1), parapet)
	for k, pos in { Vector3.new(14, 0, 20), Vector3.new(100, 0, 30), Vector3.new(60, 0, 70) } do
		if k % 2 == 1 then
			Geo.cylinder(m, "WaterTank", Vector3.new(O.X + pos.X, roofY + 3.5, O.Z + pos.Z), 3, 7, { Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.CorrodedMetal })
		else
			Geo.box(m, "ACUnit", Vector3.new(O.X + pos.X - 3, roofY, O.Z + pos.Z - 2), Vector3.new(O.X + pos.X + 3, roofY + 3.5, O.Z + pos.Z + 2), { Color = Color3.fromRGB(190, 190, 195), Material = Enum.Material.DiamondPlate })
		end
	end
	local rd = B.Radio
	Geo.box(m, "RadioMast", Vector3.new(O.X + rd.x - 0.3, roofY, O.Z + rd.z - 0.3), Vector3.new(O.X + rd.x + 0.3, roofY + 16, O.Z + rd.z + 0.3), { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
	local beacon = Geo.ball(m, "Beacon", Vector3.new(O.X + rd.x, roofY + 16.4, O.Z + rd.z), 0.9, { Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon })
	beacon:AddTag("Flicker")
	beacon:SetAttribute("FarFlicker", true)

	-- Enseigne rouge sur le toit, tournée vers le port
	local signPos = Vector3.new(cx, top + 4, z0 - 0.2)
	Geo.box(m, "SignFrame", signPos - Vector3.new(22, 3.2, 0.6), signPos + Vector3.new(22, 3.2, 0.1), { Color = Color3.fromRGB(30, 25, 25), Material = Enum.Material.Metal })
	for _, dx in { -16, 0, 16 } do
		Geo.box(m, "SignStrut", Vector3.new(cx + dx - 0.3, roofY, z0 + 0.2), Vector3.new(cx + dx + 0.3, signPos.Y - 3.2, z0 + 0.8), { Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal })
	end
	Geo.plate(m, "HotelSign", signPos - Vector3.new(0, 0, 0.75), Vector3.new(0, 0, -1), Vector2.new(42, 5), B.HotelName, Color3.fromRGB(255, 90, 80), Color3.fromRGB(30, 25, 25))
	local glow = Geo.box(m, "SignGlow", signPos - Vector3.new(1, 1, 3), signPos + Vector3.new(1, 1, -2), { Transparency = 1, CanCollide = false })
	if glow then
		Geo.light(glow, Color3.fromRGB(255, 90, 80), 3, 30)
		glow:AddTag("Flicker")
		glow:SetAttribute("FarFlicker", true)
	end

	m.Parent = workspace
	return m
end

return HotelFacade
