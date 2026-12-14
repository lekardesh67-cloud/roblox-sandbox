--!strict
-- Génère l'hôtel (blocs simples) et le lobby à partir de Config.Building et Config.Floors.
-- Les autres systèmes ne dépendent pas de la géométrie : ils retrouvent les points clés
-- par tags CollectionService. Un hôtel modélisé à la main dans Studio (Workspace.Hotel)
-- peut donc remplacer celui-ci s'il porte les mêmes tags :
--   HotelStart, LootSpawn (attr Floor, Room), FirstItem, MidExit (attr Floor), Radio, Helipad,
--   LobbySpawn, LobbyStart.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))

local HotelBuilder = {}

local FLOOR_COLORS = {
	Color3.fromRGB(214, 196, 160),
	Color3.fromRGB(176, 196, 214),
	Color3.fromRGB(190, 214, 176),
	Color3.fromRGB(160, 150, 170),
	Color3.fromRGB(214, 176, 190),
	Color3.fromRGB(140, 140, 140),
}

local function block(parent: Instance, name: string, size: Vector3, cframe: CFrame, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Pavé aligné aux axes défini par ses bornes min/max.
local function box(parent: Instance, name: string, min: Vector3, max: Vector3, props: { [string]: any }?): Part?
	local size = max - min
	if size.X <= 0.01 or size.Y <= 0.01 or size.Z <= 0.01 then
		return nil
	end
	return block(parent, name, size, CFrame.new((min + max) / 2), props)
end

local function marker(parent: Instance, name: string, tag: string, position: Vector3, attrs: { [string]: any }?): Part
	local p = block(parent, name, Vector3.new(1, 1, 1), CFrame.new(position), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	p:AddTag(tag)
	if attrs then
		for k, v in attrs do
			p:SetAttribute(k, v)
		end
	end
	return p
end

local function sign(parent: BasePart, text: string, color: Color3?, offsetY: number?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(220, 50)
	gui.StudsOffset = Vector3.new(0, offsetY or 3, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	label.Parent = gui
	gui.Parent = parent
end

-- Géométrie dérivée de la config, partagée avec les autres modules.
function HotelBuilder.getLayout()
	local halfZ = B.CorridorWidth / 2 + B.RoomDepth
	local floorCount = #Floors
	local layout = {
		floorCount = floorCount,
		minX = B.Origin.X - B.StairwellLength,
		maxX = B.Origin.X + B.RoomBlockLength + B.StairwellLength,
		minZ = B.Origin.Z - halfZ,
		maxZ = B.Origin.Z + halfZ,
		halfZ = halfZ,
	}
	function layout.floorY(i: number): number
		return B.Origin.Y + (i - 1) * B.FloorHeight
	end
	function layout.floorAt(y: number): number
		local i = math.floor((y - B.Origin.Y) / B.FloorHeight) + 1
		return math.clamp(i, 1, floorCount)
	end
	-- Côté de la rampe qui monte depuis le niveau i.
	function layout.rampSide(i: number): "East" | "West"
		return if i % 2 == 1 then "East" else "West"
	end
	-- Bornes X de la rampe (et du trou dans la dalle du dessus) pour un côté donné.
	function layout.rampX(side: "East" | "West"): (number, number)
		if side == "East" then
			local x1 = B.Origin.X + B.RoomBlockLength + B.StairwellLength - B.RampMargin
			return x1 - B.RampWidth, x1
		else
			local x0 = B.Origin.X - B.StairwellLength + B.RampMargin
			return x0, x0 + B.RampWidth
		end
	end
	layout.roofY = layout.floorY(floorCount)
	layout.lobbyCenter = B.Origin + B.LobbyOffset + Vector3.new(0, 0, 0)
	return layout
end

local function buildSlab(parent: Instance, layout, i: number, color: Color3)
	local y = layout.floorY(i)
	local t = B.SlabThickness
	local corridorEdge = B.Origin.Z - B.CorridorWidth / 2
	local props = { Color = color, Material = Enum.Material.WoodPlanks }
	if i == 1 then
		box(parent, "Slab", Vector3.new(layout.minX, y - t, layout.minZ), Vector3.new(layout.maxX, y, layout.maxZ), props)
		return
	end
	-- Trou au-dessus de la rampe du niveau inférieur.
	local hx0, hx1 = layout.rampX(layout.rampSide(i - 1))
	box(parent, "Slab", Vector3.new(layout.minX, y - t, corridorEdge), Vector3.new(layout.maxX, y, layout.maxZ), props)
	box(parent, "Slab", Vector3.new(layout.minX, y - t, layout.minZ), Vector3.new(hx0, y, corridorEdge), props)
	box(parent, "Slab", Vector3.new(hx1, y - t, layout.minZ), Vector3.new(layout.maxX, y, corridorEdge), props)
	-- Garde-corps le long du trou (l'arrivée de la rampe côté couloir reste ouverte).
	local railProps = { Color = Color3.fromRGB(60, 50, 40) }
	box(parent, "Rail", Vector3.new(hx0 - 0.4, y, layout.minZ), Vector3.new(hx0, y + B.RailHeight, corridorEdge - 1), railProps)
	box(parent, "Rail", Vector3.new(hx1, y, layout.minZ), Vector3.new(hx1 + 0.4, y + B.RailHeight, corridorEdge - 1), railProps)
end

local function buildRamp(parent: Instance, layout, i: number)
	local side = layout.rampSide(i)
	local x0, x1 = layout.rampX(side)
	local yLow = layout.floorY(i)
	local yHigh = layout.floorY(i + 1)
	local zLow = layout.minZ + 0.5
	local zHigh = B.Origin.Z - B.CorridorWidth / 2
	local low = Vector3.new((x0 + x1) / 2, yLow, zLow)
	local high = Vector3.new((x0 + x1) / 2, yHigh, zHigh)
	local length = (high - low).Magnitude
	local cf = CFrame.lookAt((low + high) / 2, high) * CFrame.new(0, -0.5, 0)
	local ramp = block(parent, "Stairs", Vector3.new(B.RampWidth, 1, length), cf, {
		Color = Color3.fromRGB(110, 80, 60),
		Material = Enum.Material.Wood,
	})
	local nextFloor = Floors[i + 1]
	local text = `↑ Étage {i + 1} · {nextFloor.name}`
	if Floors[i].commitWarning then
		text = `↑ Étage {i + 1} · Prochaine sortie : TOIT`
	end
	local signAnchor = marker(parent, "StairsSign", "StairsSign", Vector3.new((x0 + x1) / 2, yLow + 1, zLow + 3))
	sign(signAnchor, text, if Floors[i].commitWarning then Color3.fromRGB(255, 120, 90) else nil, 4)
	return ramp
end

local function buildRooms(parent: Instance, layout, i: number, color: Color3)
	local y0 = layout.floorY(i)
	local y1 = y0 + B.FloorHeight - B.SlabThickness
	local ox, oz = B.Origin.X, B.Origin.Z
	local L, R = B.RoomBlockLength, B.RoomsPerSide
	local roomW = L / R
	local cz = B.CorridorWidth / 2
	local wallProps = { Color = color }
	local w = 0.5

	for _, sideSign in { 1, -1 } do
		local zWall = oz + sideSign * cz
		-- Mur du couloir avec une porte par chambre.
		local x = ox
		for k = 1, R do
			local doorCenter = ox + (k - 0.5) * roomW
			local d0, d1 = doorCenter - B.DoorWidth / 2, doorCenter + B.DoorWidth / 2
			box(parent, "Wall", Vector3.new(x, y0, zWall - w / 2), Vector3.new(d0, y1, zWall + w / 2), wallProps)
			box(parent, "Lintel", Vector3.new(d0, y0 + 8, zWall - w / 2), Vector3.new(d1, y1, zWall + w / 2), wallProps)
			x = d1
		end
		box(parent, "Wall", Vector3.new(x, y0, zWall - w / 2), Vector3.new(ox + L, y1, zWall + w / 2), wallProps)

		local zIn, zOut = zWall, oz + sideSign * layout.halfZ
		local zMin, zMax = math.min(zIn, zOut), math.max(zIn, zOut)
		-- Cloisons entre chambres + murs séparant les cages d'escalier.
		for k = 0, R do
			local xw = ox + k * roomW
			box(parent, "Wall", Vector3.new(xw - w / 2, y0, zMin), Vector3.new(xw + w / 2, y1, zMax), wallProps)
		end

		for k = 1, R do
			local roomId = `F{i}{if sideSign > 0 then "N" else "S"}{k}`
			local rx0 = ox + (k - 1) * roomW
			local zBack = oz + sideSign * (layout.halfZ - 3)
			-- Mobilier simple (sert de couvert à partir du lot 2).
			box(parent, "Bed", Vector3.new(rx0 + 3, y0, math.min(zBack, zBack - sideSign * 7)), Vector3.new(rx0 + 9, y0 + 2, math.max(zBack, zBack - sideSign * 7)), {
				Color = Color3.fromRGB(235, 235, 245),
			})
			box(parent, "Wardrobe", Vector3.new(rx0 + roomW - 5, y0, math.min(zBack, zBack - sideSign * 3)), Vector3.new(rx0 + roomW - 1.5, y0 + 7, math.max(zBack, zBack - sideSign * 3) + 0.01), {
				Color = Color3.fromRGB(120, 90, 70),
			})
			-- Points d'apparition du butin.
			local spots = {
				Vector3.new(rx0 + 6, y0 + 3, zBack - sideSign * 3.5),
				Vector3.new(rx0 + roomW / 2 + 2, y0 + 1, oz + sideSign * (cz + 4)),
				Vector3.new(rx0 + roomW - 4, y0 + 1, oz + sideSign * (cz + 9)),
			}
			for n, pos in spots do
				marker(parent, `LootSpawn_{roomId}_{n}`, "LootSpawn", pos, { Floor = i, Room = roomId })
			end
		end
	end
end

local function buildRoof(parent: Instance, layout, i: number)
	local y = layout.floorY(i)
	local L = B.RoomBlockLength
	local radio = block(parent, "Radio", Vector3.new(3, 4, 2), CFrame.new(B.Origin.X + L * 0.7, y + 2, B.Origin.Z + 6), {
		Color = Color3.fromRGB(200, 60, 50),
	})
	radio:AddTag("Radio")
	sign(radio, "RADIO · Appeler les secours", Color3.fromRGB(255, 200, 120), 4)

	local pad = block(parent, "Helipad", Vector3.new(0.4, 18, 18), CFrame.new(B.Origin.X + L * 0.2, y + 0.2, B.Origin.Z) * CFrame.Angles(0, 0, math.rad(90)), {
		Shape = Enum.PartType.Cylinder,
		Color = Color3.fromRGB(70, 70, 80),
		CanCollide = false,
	})
	pad:AddTag("Helipad")
	sign(pad, "ZONE D'EMBARQUEMENT", Color3.fromRGB(255, 230, 120), 5)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Right
	light.Range = 30
	light.Angle = 60
	light.Brightness = 0
	light.Parent = pad
end

local function buildMidExit(parent: Instance, layout, i: number)
	local roomW = B.RoomBlockLength / B.RoomsPerSide
	local y = layout.floorY(i)
	local center = Vector3.new(B.Origin.X + roomW * 1.5, y + 0.1, B.Origin.Z + B.CorridorWidth / 2 + B.RoomDepth / 2)
	local pad = block(parent, "MidExit", Vector3.new(8, 0.2, 8), CFrame.new(center), {
		Color = Color3.fromRGB(60, 220, 120),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	pad:AddTag("MidExit")
	pad:SetAttribute("Floor", i)
	sign(pad, "SORTIE DE SECOURS", Color3.fromRGB(120, 255, 160), 5)
end

function HotelBuilder.build(): Model
	local existing = workspace:FindFirstChild("Hotel")
	if existing and existing:IsA("Model") then
		return existing
	end

	local layout = HotelBuilder.getLayout()
	local hotel = Instance.new("Model")
	hotel.Name = "Hotel"

	-- Murs extérieurs, du sol au parapet du toit.
	local top = layout.roofY + B.RoofParapet
	local outer = { Color = Color3.fromRGB(90, 75, 70), Material = Enum.Material.Brick }
	local y0 = B.Origin.Y - B.SlabThickness
	box(hotel, "OuterWall", Vector3.new(layout.minX - 1, y0, layout.minZ - 1), Vector3.new(layout.maxX + 1, top, layout.minZ), outer)
	box(hotel, "OuterWall", Vector3.new(layout.minX - 1, y0, layout.maxZ), Vector3.new(layout.maxX + 1, top, layout.maxZ + 1), outer)
	box(hotel, "OuterWall", Vector3.new(layout.minX - 1, y0, layout.minZ), Vector3.new(layout.minX, top, layout.maxZ), outer)
	box(hotel, "OuterWall", Vector3.new(layout.maxX, y0, layout.minZ), Vector3.new(layout.maxX + 1, top, layout.maxZ), outer)

	for i, def in Floors do
		local level = Instance.new("Folder")
		level.Name = `Level{i}`
		level:SetAttribute("Floor", i)
		level.Parent = hotel
		local color = FLOOR_COLORS[((i - 1) % #FLOOR_COLORS) + 1]

		buildSlab(level, layout, i, color)
		if i < layout.floorCount then
			buildRamp(level, layout, i)
		end
		if def.rooms then
			buildRooms(level, layout, i, color)
		end
		if def.exit == "mid" then
			buildMidExit(level, layout, i)
		elseif def.exit == "roof" then
			buildRoof(level, layout, i)
		end

		-- Panneau d'étage à l'arrivée.
		local arrivalX = if i == 1
			then B.Origin.X - B.StairwellLength / 2
			else (function()
				local a, b = layout.rampX(layout.rampSide(i - 1))
				return (a + b) / 2
			end)()
		local m = marker(level, "FloorSign", "FloorSign", Vector3.new(arrivalX, layout.floorY(i) + 1, B.Origin.Z + 2))
		sign(m, `Étage {i} · {def.name}`, nil, 5)
	end

	-- Départ : cage Ouest du niveau 1 (réception).
	marker(hotel, "HotelStart", "HotelStart", Vector3.new(B.Origin.X - B.StairwellLength / 2, B.Origin.Y + 3, B.Origin.Z))
	-- Premier objet visible depuis le départ.
	marker(hotel, "FirstItem", "FirstItem", Vector3.new(B.Origin.X + 6, B.Origin.Y + 1, B.Origin.Z), { Floor = 1, Room = "F1Hall" })

	hotel.Parent = workspace
	return hotel
end

function HotelBuilder.buildLobby(): Model
	local existing = workspace:FindFirstChild("Lobby")
	if existing and existing:IsA("Model") then
		return existing
	end
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	local c = B.Origin + B.LobbyOffset
	block(lobby, "Floor", B.LobbySize, CFrame.new(c + Vector3.new(0, 0.5, 0)), {
		Color = Color3.fromRGB(60, 70, 90),
		Material = Enum.Material.Marble,
	})
	marker(lobby, "LobbySpawn", "LobbySpawn", c + Vector3.new(0, 4, 8))

	local start = block(lobby, "StartPad", Vector3.new(8, 0.3, 8), CFrame.new(c + Vector3.new(0, 1.1, -8)), {
		Color = Color3.fromRGB(60, 220, 120),
		Material = Enum.Material.Neon,
	})
	start:AddTag("LobbyStart")
	sign(start, "LANCER L'EXPÉDITION", Color3.fromRGB(120, 255, 160), 4)

	local shop = block(lobby, "ShopBoard", Vector3.new(10, 6, 1), CFrame.new(c + Vector3.new(14, 4, 0)) * CFrame.Angles(0, math.rad(-90), 0), {
		Color = Color3.fromRGB(40, 40, 50),
	})
	sign(shop, "BOUTIQUE · arrive au lot 3", Color3.fromRGB(255, 220, 140), 4)

	lobby.Parent = workspace
	return lobby
end

return HotelBuilder
