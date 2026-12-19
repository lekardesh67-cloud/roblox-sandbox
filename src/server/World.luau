--!strict
-- Ambiance globale : orage au crépuscule et ville engloutie autour de l'hôtel.
-- Les effets locaux (pluie, éclairs, scintillement, vue sous l'eau) sont côté client (Ambience).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Lights = require(Config:WaitForChild("Lights"))
local Geo = require(script.Parent:WaitForChild("Geo"))

local World = {}

local function ensure<T>(parent: Instance, className: string, name: string): T
	local inst = parent:FindFirstChild(name)
	if not inst then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = parent
	end
	return inst :: any
end

function World.setupLighting()
	-- Nuit d'orage : l'extérieur reste lisible (lune, ville), l'intérieur est noir
	-- hors des rares lampes encore alimentées. La lampe torche fait le reste.
	Lighting.ClockTime = 0.4
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 1.2
	Lighting.Ambient = Color3.fromRGB(7, 8, 12)
	Lighting.OutdoorAmbient = Color3.fromRGB(26, 30, 42)
	Lighting.ColorShift_Top = Color3.fromRGB(150, 170, 220)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 0.08
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.1
	-- Ombres nettes pour chaque lumière (lampe torche, fusée, appliques) : c'est le
	-- remplaçant de l'ancien Lighting.Technology = Future. Protégé au cas où un
	-- script de jeu n'aurait pas le droit de l'écrire : la place le garde aussi.
	pcall(function()
		Lighting.LightingStyle = Enum.LightingStyle.Realistic
		Lighting.PrioritizeLightingQuality = true
	end)

	local atmo = ensure(Lighting, "Atmosphere", "StormAtmosphere") :: Atmosphere
	atmo.Density = 0.4
	atmo.Offset = 0.05
	atmo.Color = Color3.fromRGB(44, 50, 64)
	atmo.Decay = Color3.fromRGB(22, 26, 36)
	atmo.Glare = 0
	atmo.Haze = 1.6

	local clouds = ensure(workspace.Terrain, "Clouds", "StormClouds") :: Clouds
	clouds.Cover = 0.88
	clouds.Density = 0.85
	clouds.Color = Color3.fromRGB(58, 62, 76)

	local cc = ensure(Lighting, "ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	cc.Contrast = 0.16
	cc.Saturation = -0.18
	cc.Brightness = 0
	cc.TintColor = Color3.fromRGB(220, 228, 248)

	local bloom = ensure(Lighting, "BloomEffect", "Glow") :: BloomEffect
	local glow = Lights.Bloom -- discrète : pas de tache floue autour des lampes
	bloom.Intensity = glow.Intensity
	bloom.Size = glow.Size
	bloom.Threshold = glow.Threshold

	local rays = ensure(Lighting, "SunRaysEffect", "Rays") :: SunRaysEffect
	rays.Enabled = false
end

-- Silhouettes d'immeubles à moitié engloutis, fenêtres éclairées au hasard.
function World.buildCity()
	local existing = workspace:FindFirstChild("SunkenCity")
	if existing and existing:GetAttribute("Version") == 2 then
		return
	end
	if existing then
		existing:Destroy() -- ancienne ville, qui bouchait la vue du port
	end
	local city = Instance.new("Model")
	city.Name = "SunkenCity"
	city:SetAttribute("Version", 2)
	local rng = Random.new(42)
	local center = B.Origin + Vector3.new(B.Size.X / 2, 0, B.Size.Z / 2)
	local lobby = B.Origin + B.LobbyOffset
	local palette = {
		Color3.fromRGB(120, 115, 110),
		Color3.fromRGB(95, 100, 110),
		Color3.fromRGB(140, 120, 100),
		Color3.fromRGB(80, 85, 90),
		Color3.fromRGB(150, 140, 130),
	}
	local placed = 0
	local tries = 0
	local spots: { Vector3 } = {}
	while placed < 34 and tries < 400 do
		tries += 1
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(115, 330)
		local pos = center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		local flatLobby = Vector3.new(pos.X - lobby.X, 0, pos.Z - lobby.Z)
		if flatLobby.Magnitude < 60 then
			continue
		end
		-- Ni sur le port, ni entre le port et l'hôtel : la vue du quai reste dégagée
		local pr = B.Port.rect
		if pos.X > pr[1] - 40 and pos.X < pr[3] + 40 and pos.Z > pr[2] - 50 and pos.Z < B.Origin.Z - 5 then
			continue
		end
		local ok = true
		for _, s in spots do
			if (s - pos).Magnitude < 42 then
				ok = false
				break
			end
		end
		if not ok then
			continue
		end
		table.insert(spots, pos)
		placed += 1
		local w = rng:NextNumber(22, 40)
		local d = rng:NextNumber(22, 40)
		local h = rng:NextNumber(30, 120) * (if dist > 220 then 1.3 else 1)
		local color = palette[rng:NextInteger(1, #palette)]
		local building = Geo.part(city, "Building", Vector3.new(w, h, d), CFrame.new(pos + Vector3.new(0, h / 2 - 6, 0)), {
			Color = color,
			Material = Enum.Material.Concrete,
			CastShadow = dist < 200,
		})
		-- Toit : château d'eau, antenne ou enseigne morte
		local top = building.CFrame * CFrame.new(0, h / 2, 0)
		local roll = rng:NextNumber()
		if roll < 0.35 then
			Geo.part(city, "Antenna", Vector3.new(0.6, 14, 0.6), top * CFrame.new(rng:NextNumber(-w / 3, w / 3), 7, rng:NextNumber(-d / 3, d / 3)), {
				Color = Color3.fromRGB(60, 60, 65),
				Material = Enum.Material.Metal,
			})
			local blink = Geo.ball(city, "Blink", (top * CFrame.new(0, 14, 0)).Position, 1, { Color = Color3.fromRGB(255, 50, 50), Material = Enum.Material.Neon })
			blink:AddTag("Flicker")
		elseif roll < 0.6 then
			Geo.part(city, "RoofBlock", Vector3.new(w * 0.4, 5, d * 0.4), top * CFrame.new(0, 2.5, 0), { Color = color:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Concrete })
		end
		-- Fenêtres éclairées (quelques-unes seulement : la ville est en panne)
		-- Façade tournée vers l'hôtel
		local toHotel = center - pos
		local normal, half, span
		if math.abs(toHotel.X) > math.abs(toHotel.Z) then
			normal, half, span = Vector3.new(math.sign(toHotel.X), 0, 0), w / 2, d
		else
			normal, half, span = Vector3.new(0, 0, math.sign(toHotel.Z)), d / 2, w
		end
		local face = CFrame.lookAt(building.Position, building.Position + normal)
		local rows = math.floor(h / 9)
		for r = 1, rows do
			for c = -2, 2 do
				if rng:NextNumber() < 0.16 then
					local local_ = CFrame.new(c * (span / 6), -h / 2 + r * 9 - 2, -half - 0.05)
					local lit = rng:NextNumber() < 0.75
					Geo.part(city, "Window", Vector3.new(3, 4, 0.2), face * local_, {
						Color = if lit then Color3.fromRGB(255, 205, 130) else Color3.fromRGB(150, 200, 255),
						Material = Enum.Material.Neon,
						CanCollide = false,
						CastShadow = false,
					})
				end
			end
		end
	end
	-- Épaves flottantes et lampadaires immergés près de l'hôtel
	for k = 1, 14 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(80, 110)
		local pos = center + Vector3.new(math.cos(angle) * dist, B.Origin.Y - 2, math.sin(angle) * dist)
		local rescue = B.Origin + B.RescueBoat
		if Vector3.new(pos.X - rescue.X, 0, pos.Z - rescue.Z).Magnitude < 24 then
			continue -- place du bateau de Récup
		end
		if k % 2 == 0 then
			Geo.part(city, "Lamppost", Vector3.new(0.6, 14, 0.6), CFrame.new(pos + Vector3.new(0, 4, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-15, 15)), 0, math.rad(rng:NextNumber(-15, 15))), {
				Color = Color3.fromRGB(40, 40, 45),
				Material = Enum.Material.Metal,
			})
		else
			Geo.part(city, "CarRoof", Vector3.new(6, 1.6, 11), CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(rng:NextNumber(-6, 6))), {
				Color = ({ Color3.fromRGB(170, 40, 40), Color3.fromRGB(40, 80, 160), Color3.fromRGB(220, 220, 220), Color3.fromRGB(230, 180, 40) })[rng:NextInteger(1, 4)],
				Material = Enum.Material.Metal,
			})
		end
	end
	city.Parent = workspace
end

-- Plan d'eau unique qui couvre toute la ville ; Expedition le fait monter pendant une partie.
function World.buildWater(baseY: number): Part
	local existing = workspace:FindFirstChild("FloodWater")
	local water = if existing and existing:IsA("Part") then existing else Instance.new("Part")
	water.Name = "FloodWater"
	water.Anchored = true
	water.CanCollide = false
	water.CanQuery = false
	water.CanTouch = false
	water.CastShadow = false
	-- Pas de Glass : ce matériau masque tout objet transparent ou lumineux placé dessous
	-- (le butin noyé et sa lueur devenaient invisibles).
	water.Material = Enum.Material.SmoothPlastic
	water.Color = Color3.fromRGB(40, 92, 100)
	-- Assez transparente pour deviner le butin noyé (et sa lueur de rareté) : plonger
	-- le chercher devient un choix risqué plutôt qu'un objet perdu sans le savoir.
	water.Transparency = 0.45
	water.Reflectance = 0.12
	local height = 200
	water.Size = Vector3.new(B.WaterSize.X, height, B.WaterSize.Z)
	local center = B.Origin + Vector3.new(B.Size.X / 2, 0, B.Size.Z / 2)
	water.Position = Vector3.new(center.X, baseY - height / 2, center.Z)
	water.Parent = workspace
	return water
end

function World.setup()
	World.setupLighting()
	World.buildCity()
end

return World
