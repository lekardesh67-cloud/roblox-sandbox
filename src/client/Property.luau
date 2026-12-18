--!strict
-- Propriété du joueur (sprint 03A.1) : fenêtre « Améliorer ma propriété » ouverte par le
-- panneau des travaux devant la propriété (invite réservée au propriétaire), aperçu du
-- niveau suivant, et construction animée visible de tout le port.
-- Le serveur vérifie tout (Collection.upgradeProperty) : la fenêtre ne fait qu'afficher.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Collection = require(Config:WaitForChild("Collection"))
local Net = require(Shared:WaitForChild("Net"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local Property = {}

local player = Players.LocalPlayer
local action = Net.get(Net.Names.CollAction)
local PREVIEW_SECONDS = 10
local BUILD_RANGE = 220 -- studs : au-delà, la construction apparaît sans animation

local function level(): number
	return math.clamp((player:GetAttribute("PropertyLevel") :: number?) or 1, 1, #Collection.Property)
end

local function standModel(index: number?): Model?
	if not index then
		return nil
	end
	local lobby = workspace:FindFirstChild("Lobby")
	for _, m in CollectionService:GetTagged("Stand") do
		if m:IsA("Model") and m:GetAttribute("Index") == index and lobby and m:IsDescendantOf(lobby) then
			return m
		end
	end
	return nil
end

local function fmt(n: number): string
	return Ui.fmt(n)
end

---------------------------------------------------------------------------
-- Aperçu : le calque du niveau suivant, en hologramme sur la propriété, quelques secondes
---------------------------------------------------------------------------
local ghost: Model? = nil

local function clearPreview()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
end

local function preview(nextLevel: number): boolean
	clearPreview()
	local stand = standModel(player:GetAttribute("Display") :: number?)
	local origin = stand and stand:FindFirstChild("TierOrigin") :: BasePart?
	local source = ReplicatedStorage:FindFirstChild("StandTierPreview")
	local template = source and source:FindFirstChild(`Tier{nextLevel}`)
	if not origin or not template or not template:IsA("Model") or not template:FindFirstChild("Origin") then
		return false
	end
	local m = template:Clone()
	m.PrimaryPart = m:FindFirstChild("Origin") :: BasePart
	m:PivotTo(origin.CFrame)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Material = Enum.Material.ForceField
			d.Color = Color3.fromRGB(110, 230, 255)
			d.Transparency = if d.Transparency >= 0.99 then 1 else 0.05
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Decal") then
			d:Destroy()
		end
	end
	m.Name = "PropertyPreview"
	m.Parent = workspace
	ghost = m
	task.delay(PREVIEW_SECONDS, function()
		if ghost == m then
			clearPreview()
		end
	end)
	return true
end

---------------------------------------------------------------------------
-- Fenêtre d'amélioration
---------------------------------------------------------------------------
local isOpen = false

local function open()
	if isOpen or player:GetAttribute("Status") == "active" then
		return
	end
	isOpen = true
	clearPreview()
	local gui, canvas, scale = Kit.screen("PropertyUpgrade", 24)
	local o = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 1 }, canvas)
	Ui.window(o)
	TweenService:Create(o, TweenInfo.new(0.25), { BackgroundTransparency = 0.45 }):Play()
	local wide = Kit.touch()
	local p = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(if wide then 860 else 720, if wide then 440 else 460), ZIndex = 2 }, o)
	Kit.panel(p)
	Ui.fit(p, scale.Scale)
	Kit.label(p, { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 40), TextSize = 32, Text = "🔨 AMÉLIORER MA PROPRIÉTÉ", ZIndex = 3 })
	local route = Kit.label(p, { Position = UDim2.fromOffset(24, 66), Size = UDim2.new(1, -48, 0, 34), TextSize = 26, TextColor3 = Kit.GOLD, ZIndex = 3 })
	local slots = Kit.label(p, { Position = UDim2.fromOffset(24, 104), Size = UDim2.new(1, -48, 0, 28), TextSize = 22, ZIndex = 3 })
	local perk = Kit.label(p, { Position = UDim2.fromOffset(24, 134), Size = UDim2.new(1, -48, 0, 24), TextSize = 18, TextColor3 = Kit.SOFT, ZIndex = 3 })
	local box = Ui.new("Frame", { Position = UDim2.fromOffset(40, 170), Size = UDim2.new(1, -80, 0, if wide then 118 else 130), BackgroundColor3 = Kit.DEEP, ZIndex = 3 }, p)
	Ui.corner(box, 16)
	Ui.new("UIStroke", { Color = Kit.INK, Thickness = 2, Transparency = 0.3 }, box)
	local prestigeLine = Kit.label(box, { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 30), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local creditLine = Kit.label(box, { Position = UDim2.fromOffset(20, 46), Size = UDim2.new(1, -40, 0, 30), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local missing = Kit.label(box, { Position = UDim2.fromOffset(20, 82), Size = UDim2.new(1, -40, 0, if wide then 28 else 40), TextSize = 18, TextWrapped = true, TextColor3 = Color3.fromRGB(255, 190, 150), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4 })
	local buttons = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.new(1, -48, 0, 62), BackgroundTransparency = 1, ZIndex = 3 }, p)
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, buttons)
	local previewBtn = Kit.button(buttons, "👁 APERÇU", Kit.LAGOON, { Size = UDim2.fromOffset(160, 58), LayoutOrder = 1, ZIndex = 4 })
	local buildBtn = Kit.button(buttons, "", Kit.GREEN, { Size = UDim2.fromOffset(320, 58), LayoutOrder = 2, ZIndex = 4 })
	-- « CONSTRUIRE · 25 000 cr » : sur un petit écran, le texte rétrécit davantage au lieu d'être coupé
	do
		local limit = (buildBtn :: any).Label:FindFirstChildWhichIsA("UITextSizeConstraint") :: UITextSizeConstraint?
		if limit then
			limit.MinTextSize = 6
		end
	end
	local closeBtn = Kit.button(buttons, "FERMER", Kit.DEEP, { Size = UDim2.fromOffset(140, 58), LayoutOrder = 3, ZIndex = 4 })

	local sent = false
	local function refresh()
		local lvl = level()
		local def = Collection.property(lvl)
		local nextDef = Collection.Property[lvl + 1]
		local score = (player:GetAttribute("StandScore") :: number?) or 0
		local credits = (player:GetAttribute("Credits") :: number?) or 0
		if not nextDef then
			route.Text = `{string.rep("★", lvl)} {def.name}`
			slots.Text = `{def.slots} emplacements : niveau maximum`
			perk.Text = "Ta propriété est complète. Remplis-la de trésors !"
			prestigeLine.Text = `✔ Prestige : {score}`
			prestigeLine.TextColor3 = Color3.fromRGB(150, 255, 200)
			creditLine.Text = `Crédits : {fmt(credits)}`
			creditLine.TextColor3 = Color3.new(1, 1, 1)
			missing.Text = ""
			previewBtn.Visible = false
			Kit.setButton(buildBtn, "✔ MAXIMUM", Color3.fromRGB(200, 150, 40), false)
			return
		end
		route.Text = `{def.name}  →  {nextDef.name}`
		slots.Text = `{def.slots} → {nextDef.slots} emplacements`
		perk.Text = nextDef.perk
		local prestigeOk = score >= nextDef.prestige
		local creditOk = credits >= nextDef.cost
		prestigeLine.Text = `{if prestigeOk then "✔" else "✖"} Prestige : {score}/{nextDef.prestige}`
		prestigeLine.TextColor3 = if prestigeOk then Color3.fromRGB(150, 255, 200) else Color3.fromRGB(255, 150, 140)
		creditLine.Text = `{if creditOk then "✔" else "✖"} Crédits : {fmt(credits)}/{fmt(nextDef.cost)}`
		creditLine.TextColor3 = if creditOk then Color3.fromRGB(150, 255, 200) else Color3.fromRGB(255, 150, 140)
		local lacks = {}
		if not prestigeOk then
			table.insert(lacks, `{nextDef.prestige - score} de prestige (découvertes, variantes, séries)`)
		end
		if not creditOk then
			table.insert(lacks, `{fmt(nextDef.cost - credits)} crédits`)
		end
		missing.Text = if #lacks > 0 then `Il te manque {table.concat(lacks, " et ")}.` else "Tout est prêt : lance les travaux !"
		missing.TextColor3 = if #lacks > 0 then Color3.fromRGB(255, 190, 150) else Color3.fromRGB(150, 255, 200)
		previewBtn.Visible = true
		local ready = prestigeOk and creditOk and not sent
		Kit.setButton(buildBtn, if sent then "TRAVAUX…" else `🔨 CONSTRUIRE · {fmt(nextDef.cost)} cr`, Kit.GREEN, ready)
	end

	local conns = {}
	local function close()
		for _, c in conns do
			c:Disconnect()
		end
		gui:Destroy()
		isOpen = false
	end
	table.insert(conns, player.AttributeChanged:Connect(refresh))
	table.insert(conns, Net.get(Net.Names.CollEvent).OnClientEvent:Connect(function(data)
		if typeof(data) == "table" and data.type == "upgraded" then
			sent = false
			if data.ok then
				close()
			else
				refresh()
			end
		end
	end))
	table.insert(conns, player:GetAttributeChangedSignal("Status"):Connect(function()
		if player:GetAttribute("Status") == "active" then
			close()
		end
	end))
	buildBtn.Activated:Connect(function()
		if buildBtn:GetAttribute("Disabled") or sent then
			return
		end
		sent = true
		refresh()
		action:FireServer({ op = "upgrade", level = level() + 1 })
		-- Sans réponse (réseau), le bouton revient
		task.delay(4, function()
			if sent and gui.Parent then
				sent = false
				refresh()
			end
		end)
	end)
	previewBtn.Activated:Connect(function()
		local nextLevel = level() + 1
		close()
		if preview(nextLevel) then
			local toast = (require(script.Parent:WaitForChild("Hud")) :: any).toast
			if toast then
				toast(`👁 Aperçu : {Collection.property(nextLevel).name} (en bleu, {PREVIEW_SECONDS} s)`, "info")
			end
		end
	end)
	closeBtn.Activated:Connect(close)
	refresh()
end

function Property.open()
	open()
end

---------------------------------------------------------------------------
-- Construction animée : les pièces du nouveau niveau apparaissent de bas en haut, dans un
-- nuage de poussière et d'étincelles, au son des marteaux. Pour tout le port.
---------------------------------------------------------------------------
local function burst(at: Vector3)
	local a = Instance.new("Part")
	a.Name = "BuildFx"
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(12, 1, 14)
	a.CFrame = CFrame.new(at)
	a.Parent = workspace
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(245, 222, 179))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(1.2, 2)
	dust.Speed = NumberRange.new(4, 9)
	dust.SpreadAngle = Vector2.new(70, 70)
	dust.Rate = 0
	dust.Parent = a
	local spark = Instance.new("ParticleEmitter")
	spark.Color = ColorSequence.new(Color3.fromRGB(255, 226, 120))
	spark.LightEmission = 1
	spark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	spark.Lifetime = NumberRange.new(0.8, 1.5)
	spark.Speed = NumberRange.new(10, 20)
	spark.SpreadAngle = Vector2.new(60, 60)
	spark.Acceleration = Vector3.new(0, -25, 0)
	spark.Rate = 0
	spark.Parent = a
	dust:Emit(30)
	spark:Emit(50)
	task.delay(1.6, function()
		dust:Emit(20)
		spark:Emit(70)
	end)
	task.delay(5, function()
		a:Destroy()
	end)
end

local function animateBuild(data: any)
	local stand = standModel(data.index)
	if not stand then
		return
	end
	local origin = stand:FindFirstChild("TierOrigin") :: BasePart?
	local camera = workspace.CurrentCamera
	if not origin or (camera.CFrame.Position - origin.Position).Magnitude > BUILD_RANGE then
		return
	end
	local from = (data.from :: number?) or 1
	local parts: { BasePart } = {}
	local function grab(layer: Instance)
		if ((layer:GetAttribute("Tier") :: number?) or 0) <= from then
			return
		end
		for _, d in layer:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				d.LocalTransparencyModifier = 1
				table.insert(parts, d)
			end
		end
	end
	local function onDecor(decor: Instance)
		if decor.Name ~= "TierDecor" or decor:GetAttribute("Tier") ~= data.tier then
			return
		end
		for _, layer in decor:GetChildren() do
			grab(layer)
		end
	end
	local conn = stand.ChildAdded:Connect(onDecor)
	local existing = stand:FindFirstChild("TierDecor")
	if existing then
		onDecor(existing)
	end
	-- Le décor arrive juste après l'annonce : on lui laisse un court instant
	local t0 = os.clock()
	while #parts == 0 and os.clock() - t0 < 2 do
		RunService.Heartbeat:Wait()
	end
	conn:Disconnect()
	burst(origin.Position + Vector3.new(0, 1, 0))
	Audio.playAt("CrowbarPry", origin.Position, 0.7)
	task.delay(0.5, function()
		Audio.playAt("PlanksRip", origin.Position, 0.6)
	end)
	table.sort(parts, function(a, b)
		return a.Position.Y < b.Position.Y
	end)
	local duration = 1.8
	local start = os.clock()
	local revealed = 0
	while revealed < #parts do
		local k = math.clamp((os.clock() - start) / duration, 0, 1)
		local target = math.floor(k * #parts + 0.5)
		while revealed < target do
			revealed += 1
			local part = parts[revealed]
			if part.Parent then
				part.LocalTransparencyModifier = 0
			end
		end
		if k >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	for _, part in parts do
		part.LocalTransparencyModifier = 0
	end
	Audio.playAt("Coins", origin.Position, 1)
end

function Property.start()
	Net.get(Net.Names.CollEvent).OnClientEvent:Connect(function(data)
		if typeof(data) == "table" and data.type == "open" and data.screen == "upgrade" then
			open()
		end
	end)
	Net.get(Net.Names.PortEvent).OnClientEvent:Connect(function(data)
		if typeof(data) == "table" and data.type == "built" then
			task.spawn(animateBuild, data)
			if data.index == player:GetAttribute("Display") then
				clearPreview()
			end
		end
	end)
	player:GetAttributeChangedSignal("Status"):Connect(function()
		if player:GetAttribute("Status") == "active" then
			clearPreview()
		end
	end)
end

return Property
