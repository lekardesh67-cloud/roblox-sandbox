--!strict
-- Habillage d'un modèle d'objet, commun au serveur (hôtel, stands) et au client (vignettes) :
--   mud     : couvert de vase (dans l'hôtel et avant le nettoyage)
--   variant : doré ou arc-en-ciel (révélé au nettoyage)
--   rainbow : couleur arc-en-ciel animée (appelée à chaque image ou à intervalle)
--   fit     : met le modèle à une taille donnée, posé sur son pivot

local ItemStyle = {}

local MUD = Color3.fromRGB(78, 58, 38)
local GOLD = Color3.fromRGB(255, 200, 64)

local function parts(model: Instance): { BasePart }
	local list = {}
	if model:IsA("BasePart") then
		table.insert(list, model)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function dropTexture(p: BasePart)
	if p:IsA("MeshPart") then
		pcall(function()
			(p :: MeshPart).TextureID = ""
		end)
	end
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		sa:Destroy()
	end
end

-- Vase : teinte brune sur tout le modèle et paquets de boue sur le dessus.
function ItemStyle.mud(model: Model, seed: number?)
	local rng = Random.new(seed or 7)
	for _, p in parts(model) do
		if p:IsA("MeshPart") and (p :: MeshPart).TextureID ~= "" then
			-- La texture ignore la teinte : une pellicule de boue un peu plus grande l'enrobe
			local film = p:Clone()
			for _, c in film:GetChildren() do
				c:Destroy()
			end
			film.Name = "Mud"
			pcall(function()
				(film :: MeshPart).TextureID = ""
			end)
			film.Size = p.Size * 1.07
			film.CFrame = p.CFrame
			film.Material = Enum.Material.Mud
			film.Color = MUD
			film.Transparency = 0.05
			film.Reflectance = 0
			film.Anchored = p.Anchored
			film.CanCollide = false
			film.CanQuery = false
			film.CanTouch = false
			film.Parent = p.Parent
			if not p.Anchored then
				local w = Instance.new("WeldConstraint")
				w.Part0 = p
				w.Part1 = film
				w.Parent = film
			end
		elseif p:IsA("MeshPart") then
			p.Color = p.Color:Lerp(MUD, 0.62)
		else
			p.Color = p.Color:Lerp(MUD, 0.62)
			if p.Material == Enum.Material.Neon then
				p.Material = Enum.Material.SmoothPlastic
			end
			p.Reflectance = 0
		end
	end
	-- Paquets de boue collés sur le dessus des plus grosses pièces
	local _, size = model:GetBoundingBox()
	local big = {}
	for _, p in parts(model) do
		if p.Size.Magnitude >= 0.5 then
			table.insert(big, p)
		end
	end
	table.sort(big, function(a, b)
		return a.Size.X * a.Size.Z > b.Size.X * b.Size.Z
	end)
	local reach = math.max(size.X, size.Z)
	for i = 1, math.min(5, #big * 2) do
		local host = big[((i - 1) % math.min(#big, 3)) + 1]
		local hs = host.Size
		local s = math.clamp(math.min(hs.X, hs.Z) * rng:NextNumber(0.35, 0.6), reach * 0.12, reach * 0.3)
		local blob = Instance.new("Part")
		blob.Name = "Mud"
		blob.Anchored = true
		blob.CanCollide = false
		blob.CanQuery = false
		blob.CanTouch = false
		blob.CastShadow = false
		blob.Material = Enum.Material.Mud
		blob.Color = MUD:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25))
		blob.Size = Vector3.new(s, s * 0.35, s * rng:NextNumber(0.7, 1.1))
		-- Point du dessus de la pièce hôte, dans son repère, puis légèrement enfoncé
		local lx = (rng:NextNumber() - 0.5) * hs.X * 0.6
		local lz = (rng:NextNumber() - 0.5) * hs.Z * 0.6
		local world = host.CFrame * CFrame.new(lx, hs.Y / 2, lz)
		blob.CFrame = CFrame.new(world.Position - Vector3.new(0, s * 0.08, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = blob
		blob.Parent = model
	end
	model:SetAttribute("Muddy", true)
end

-- Retire la vase (nettoyage)
function ItemStyle.unmud(model: Model)
	for _, d in model:GetDescendants() do
		if d.Name == "Mud" and d:IsA("BasePart") then
			d:Destroy()
		end
	end
	model:SetAttribute("Muddy", nil)
end

function ItemStyle.variant(model: Model, variant: string?)
	if variant == "gold" then
		for _, p in parts(model) do
			dropTexture(p)
			p.Color = GOLD:Lerp(Color3.new(1, 1, 1), if p.Material == Enum.Material.Neon then 0.3 else 0)
			p.Material = Enum.Material.Foil
			p.Reflectance = 0.15
		end
	elseif variant == "rainbow" then
		for _, p in parts(model) do
			dropTexture(p)
			p.Material = Enum.Material.SmoothPlastic
			p.Reflectance = 0.1
		end
		model:SetAttribute("Rainbow", true)
		ItemStyle.rainbow(model, 0)
	end
end

-- Couleur arc-en-ciel : chaque pièce a sa teinte, qui tourne avec t (secondes)
function ItemStyle.rainbow(model: Model, t: number)
	for i, p in parts(model) do
		p.Color = Color3.fromHSV((t * 0.25 + i * 0.07) % 1, 0.75, 1)
	end
end

-- Taille : la plus grande dimension devient `size`, posée sur le pivot.
function ItemStyle.fit(model: Model, size: number)
	local _, extent = model:GetBoundingBox()
	local biggest = math.max(extent.X, extent.Y, extent.Z)
	if biggest > 0 then
		model:ScaleTo(model:GetScale() * size / biggest)
	end
end

return ItemStyle
