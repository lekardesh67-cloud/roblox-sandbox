--!strict
-- Modèles 3D simples du butin, construits en pièces (pas d'asset externe).
-- Chaque modèle est centré sur l'origine, environ 1,5 à 2,5 studs, posé sur y = 0.
-- Ajouter un objet : ajouter une fonction dans Builders avec le même id que Config.Items.

local ItemModels = {}

local GOLD = Color3.fromRGB(255, 200, 70)
local BLACK = Color3.fromRGB(25, 25, 30)

type Add = (name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?) -> BasePart

local Builders: { [string]: (add: Add) -> () } = {
	phone = function(add)
		add("Body", Vector3.new(0.9, 1.7, 0.14), CFrame.new(0, 0.9, 0), BLACK)
		add("Screen", Vector3.new(0.78, 1.5, 0.04), CFrame.new(0, 0.9, -0.08), Color3.fromRGB(90, 200, 255), Enum.Material.Neon)
		add("Crack", Vector3.new(0.9, 0.05, 0.05), CFrame.new(0, 1.1, -0.11) * CFrame.Angles(0, 0, 0.6), Color3.fromRGB(240, 240, 255))
	end,
	duck = function(add)
		add("Body", Vector3.new(1.4, 1.1, 1.8), CFrame.new(0, 0.55, 0), Color3.fromRGB(255, 220, 40), nil, Enum.PartType.Ball)
		add("Head", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 1.35, -0.55), Color3.fromRGB(255, 220, 40), nil, Enum.PartType.Ball)
		add("Beak", Vector3.new(0.4, 0.2, 0.5), CFrame.new(0, 1.3, -1.05), Color3.fromRGB(255, 130, 30))
		add("Eye", Vector3.new(0.15, 0.15, 0.15), CFrame.new(0.25, 1.5, -0.95), BLACK, nil, Enum.PartType.Ball)
		add("Eye", Vector3.new(0.15, 0.15, 0.15), CFrame.new(-0.25, 1.5, -0.95), BLACK, nil, Enum.PartType.Ball)
	end,
	snow_globe = function(add)
		local wood = Color3.fromRGB(70, 42, 28)
		add("Base", Vector3.new(0.45, 1.3, 1.3), CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, math.rad(90)), wood, Enum.Material.Wood, Enum.PartType.Cylinder)
		add("Plaque", Vector3.new(0.5, 0.18, 0.05), CFrame.new(0, 0.24, -0.64), GOLD, Enum.Material.Metal)
		add("Hotel", Vector3.new(0.5, 0.6, 0.35), CFrame.new(0, 0.75, 0), Color3.fromRGB(170, 40, 45))
		add("Roof", Vector3.new(0.6, 0.08, 0.45), CFrame.new(0, 1.08, 0), Color3.fromRGB(230, 230, 235))
		add("Snow", Vector3.new(0.12, 1.05, 1.05), CFrame.new(0, 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 248, 255), Enum.Material.Snow, Enum.PartType.Cylinder)
		local glass = add("Glass", Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 1.05, 0), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, Enum.PartType.Ball)
		glass.Transparency = 0.55
	end,
	energy_can = function(add)
		add("Can", Vector3.new(1.6, 0.8, 0.8), CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, Enum.PartType.Cylinder)
		add("Band", Vector3.new(0.5, 0.82, 0.82), CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 255, 60), Enum.Material.Neon, Enum.PartType.Cylinder)
		add("Lid", Vector3.new(0.05, 0.7, 0.7), CFrame.new(0, 1.62, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, Enum.PartType.Cylinder)
	end,
	selfie_stick = function(add)
		add("Stick", Vector3.new(0.12, 2.6, 0.12), CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, 0.25), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		add("Phone", Vector3.new(0.5, 0.9, 0.08), CFrame.new(-0.32, 2.6, 0) * CFrame.Angles(0, 0, 0.25), Color3.fromRGB(240, 120, 180))
		add("Grip", Vector3.new(0.25, 0.6, 0.25), CFrame.new(0.28, 0.3, 0) * CFrame.Angles(0, 0, 0.25), BLACK)
	end,
	whoopee = function(add)
		add("Cushion", Vector3.new(1.8, 0.5, 1.6), CFrame.new(0, 0.3, 0), Color3.fromRGB(255, 110, 150), nil, Enum.PartType.Ball)
		add("Nozzle", Vector3.new(0.4, 0.25, 0.5), CFrame.new(0, 0.25, -0.95), Color3.fromRGB(230, 90, 130))
	end,
	watch = function(add)
		add("Band", Vector3.new(0.5, 2, 0.12), CFrame.new(0, 1, 0.1), BLACK, Enum.Material.Leather)
		add("Case", Vector3.new(0.2, 0.9, 0.9), CFrame.new(0, 1, -0.05) * CFrame.Angles(0, math.rad(90), 0), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		add("Face", Vector3.new(0.05, 0.7, 0.7), CFrame.new(0, 1, -0.16) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end,
	rgb_headset = function(add)
		add("Arc", Vector3.new(1.8, 0.2, 0.35), CFrame.new(0, 2, 0), BLACK)
		add("ArcL", Vector3.new(0.2, 0.9, 0.35), CFrame.new(-0.9, 1.55, 0), BLACK)
		add("ArcR", Vector3.new(0.2, 0.9, 0.35), CFrame.new(0.9, 1.55, 0), BLACK)
		add("CupL", Vector3.new(0.35, 0.9, 0.9), CFrame.new(-0.95, 0.8, 0), Color3.fromRGB(255, 40, 200), Enum.Material.Neon, Enum.PartType.Cylinder)
		add("CupR", Vector3.new(0.35, 0.9, 0.9), CFrame.new(0.95, 0.8, 0), Color3.fromRGB(40, 220, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
	end,
	viral_plush = function(add)
		local fur = Color3.fromRGB(180, 140, 230)
		add("Body", Vector3.new(1.4, 1.3, 1.1), CFrame.new(0, 0.65, 0), fur, Enum.Material.Fabric, Enum.PartType.Ball)
		add("Head", Vector3.new(1.3, 1.2, 1.1), CFrame.new(0, 1.65, 0), fur, Enum.Material.Fabric, Enum.PartType.Ball)
		add("EarL", Vector3.new(0.4, 0.7, 0.3), CFrame.new(-0.4, 2.35, 0) * CFrame.Angles(0, 0, 0.3), fur, Enum.Material.Fabric, Enum.PartType.Ball)
		add("EarR", Vector3.new(0.4, 0.7, 0.3), CFrame.new(0.4, 2.35, 0) * CFrame.Angles(0, 0, -0.3), fur, Enum.Material.Fabric, Enum.PartType.Ball)
		add("Eye", Vector3.new(0.22, 0.3, 0.1), CFrame.new(-0.25, 1.7, -0.52), BLACK, nil, Enum.PartType.Ball)
		add("Eye", Vector3.new(0.22, 0.3, 0.1), CFrame.new(0.25, 1.7, -0.52), BLACK, nil, Enum.PartType.Ball)
		add("Smile", Vector3.new(0.5, 0.08, 0.05), CFrame.new(0, 1.42, -0.55), Color3.fromRGB(255, 80, 120))
	end,
	jewel = function(add)
		add("Gem", Vector3.new(1, 1, 1), CFrame.new(0, 1.1, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color3.fromRGB(120, 200, 255), Enum.Material.Glass)
		add("Core", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 1.1, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color3.fromRGB(150, 220, 255), Enum.Material.Neon)
		add("Chain", Vector3.new(1.6, 0.08, 0.08), CFrame.new(0, 1.95, 0), GOLD, Enum.Material.Metal)
	end,
	golden_toilet = function(add)
		add("Base", Vector3.new(1.2, 0.8, 0.9), CFrame.new(0, 0.4, 0.1), GOLD, Enum.Material.Metal)
		add("Bowl", Vector3.new(0.6, 1.6, 1.6), CFrame.new(0, 1, -0.1) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		add("Tank", Vector3.new(1.4, 1.2, 0.5), CFrame.new(0, 1.6, 0.8), GOLD, Enum.Material.Metal)
		add("Seat", Vector3.new(0.12, 1.5, 1.5), CFrame.new(0, 1.35, -0.1) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 230, 150), Enum.Material.Metal, Enum.PartType.Cylinder)
	end,
	diamond_shades = function(add)
		add("LensL", Vector3.new(0.12, 0.6, 0.6), CFrame.new(-0.45, 1, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(160, 230, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
		add("LensR", Vector3.new(0.12, 0.6, 0.6), CFrame.new(0.45, 1, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(160, 230, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
		add("Bridge", Vector3.new(0.35, 0.08, 0.08), CFrame.new(0, 1.15, 0), Color3.fromRGB(230, 230, 240), Enum.Material.Metal)
		add("ArmL", Vector3.new(0.06, 0.06, 1), CFrame.new(-0.78, 1.1, 0.5), Color3.fromRGB(230, 230, 240), Enum.Material.Metal)
		add("ArmR", Vector3.new(0.06, 0.06, 1), CFrame.new(0.78, 1.1, 0.5), Color3.fromRGB(230, 230, 240), Enum.Material.Metal)
	end,
	relic = function(add)
		add("Pedestal", Vector3.new(0.5, 1.4, 1.4), CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(80, 60, 50), Enum.Material.Marble, Enum.PartType.Cylinder)
		add("Body", Vector3.new(0.9, 1.4, 0.7), CFrame.new(0, 1.2, 0), GOLD, Enum.Material.Metal)
		add("Head", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 2.3, 0), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
		add("EyeL", Vector3.new(0.18, 0.18, 0.1), CFrame.new(-0.2, 2.35, -0.43), Color3.fromRGB(255, 60, 60), Enum.Material.Neon, Enum.PartType.Ball)
		add("EyeR", Vector3.new(0.18, 0.18, 0.1), CFrame.new(0.2, 2.35, -0.43), Color3.fromRGB(255, 60, 60), Enum.Material.Neon, Enum.PartType.Ball)
	end,
	singing_fish = function(add)
		add("Plaque", Vector3.new(2.4, 1.6, 0.2), CFrame.new(0, 1.2, 0.2), Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
		add("Fish", Vector3.new(1.9, 0.8, 0.4), CFrame.new(0, 1.2, -0.05), GOLD, Enum.Material.Metal, Enum.PartType.Ball)
		add("Tail", Vector3.new(0.5, 0.7, 0.15), CFrame.new(1.05, 1.2, -0.05) * CFrame.Angles(0, 0, math.rad(45)), GOLD, Enum.Material.Metal)
		add("Mouth", Vector3.new(0.2, 0.2, 0.1), CFrame.new(-0.85, 1.15, -0.2), BLACK, nil, Enum.PartType.Ball)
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
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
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
		builder(add)
	else
		add("Box", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 0.6, 0), rarityColor, Enum.Material.Neon)
	end
	model.WorldPivot = CFrame.new()
	return model
end

return ItemModels
