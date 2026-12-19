--!strict
-- Interface épurée : rien de permanent au centre de l'écran.
--   Haut gauche : étage et objectif.      Gauche : jauge d'eau verticale (étages, eau, toi).
--   Bas centre : sac en cases (modèle 3D de chaque objet, valeur, rareté).
--   Messages brefs qui s'effacent, cartes de titre (entrée dans l'hôtel, nouvel étage),
--   bandeau « sac plein » non bloquant ; fenêtres à clics (port) : boutique, options, bilan animé.
-- Tailles en pixels sur une base 1080p, mises à l'échelle de l'écran par un UIScale.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))
local Items = require(Config:WaitForChild("Items"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Progression = require(Config:WaitForChild("Progression"))
local Places = require(Config:WaitForChild("Places"))
local Net = require(Shared:WaitForChild("Net"))

local Audio = require(script.Parent:WaitForChild("Audio"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local ToolsClient = require(script.Parent:WaitForChild("Tools"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Deco = require(script.Parent:WaitForChild("Deco"))
local Thumb = require(script.Parent:WaitForChild("Thumb"))
local ViewMode = require(script.Parent:WaitForChild("ViewMode"))

local player = Players.LocalPlayer
local inGamePlace = Places.role() == "game" -- lieu « partie » : pas de port ni de boutique ici

local Hud = {}

local PANEL = Color3.fromRGB(12, 13, 18)
local LINE = Color3.fromRGB(70, 74, 88)
local TEXT = Color3.fromRGB(236, 237, 242)
local DIM = Color3.fromRGB(150, 156, 172)
local ACCENT = Color3.fromRGB(255, 196, 90)
local WATER = Color3.fromRGB(55, 140, 215)
local DANGER = Color3.fromRGB(235, 72, 60)
local GOOD = Color3.fromRGB(110, 220, 140)
local KIND_COLORS = { info = Color3.fromRGB(120, 150, 210), good = GOOD, warn = ACCENT, bad = DANGER }

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local MEDIUM = Font.new(FAMILY, Enum.FontWeight.Medium)
local BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
local HEAVY = Font.new(FAMILY, Enum.FontWeight.Heavy)

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(inst: Instance, px: number)
	new("UICorner", { CornerRadius = UDim.new(0, px) }, inst)
end

local function stroke(inst: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = TEXT,
		FontFace = MEDIUM,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.75,
		TextStrokeColor3 = Color3.new(0, 0, 0),
	})
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function button(parent: Instance, label: string, color: Color3, props: { [string]: any }?): TextButton
	local b = new("TextButton", {
		BackgroundColor3 = color,
		TextColor3 = TEXT,
		FontFace = BOLD,
		TextSize = 18,
		Text = label,
		AutoButtonColor = true,
	})
	for k, v in props or {} do
		(b :: any)[k] = v
	end
	corner(b, 8)
	b.Parent = parent
	b.Activated:Connect(function()
		Audio.play("UIClick")
	end)
	return b
end

local function fade(inst: GuiObject, visible: boolean, duration: number?)
	local info = TweenInfo.new(duration or 0.35)
	for _, d in { inst, table.unpack(inst:GetDescendants()) } do
		local goal: { [string]: number } = {}
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			goal.TextTransparency = if visible then 0 else 1
			goal.TextStrokeTransparency = if visible then 0.75 else 1
		end
		if d:IsA("UIStroke") then
			goal.Transparency = if visible then 0 else 1
		end
		if next(goal) then
			TweenService:Create(d, info, goal):Play()
		end
	end
end

-- Majuscules avec accents (string.upper ignore les lettres accentuées en UTF-8).
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë", ["à"] = "À", ["â"] = "Â", ["î"] = "Î", ["ï"] = "Ï", ["ô"] = "Ô", ["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü", ["ç"] = "Ç" }
local function upper(s: string): string
	local out = string.upper(s)
	for lower, up in ACCENTS do
		out = string.gsub(out, lower, up)
	end
	return out
end

-- Contenu d'un sac : liste { id, name, rarity, value }.
local function bagItems(): { any }
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("BagJson") or "[]")
	return if ok and type(data) == "table" then data else {}
end

-- Vignette 3D d'un objet (modèle de référence publié par le serveur).
local function itemViewport(parent: Instance, id: string): ViewportFrame
	local vp = new("ViewportFrame", {
		Size = UDim2.new(1, -8, 1, -8),
		Position = UDim2.fromOffset(4, 4),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(175, 175, 185),
		LightColor = Color3.fromRGB(255, 245, 230),
		LightDirection = Vector3.new(-0.6, -1, -0.8),
	}, parent)
	local templates = ReplicatedStorage:FindFirstChild("ItemTemplates")
	local template = templates and templates:FindFirstChild(id)
	if template and template:IsA("Model") then
		local m = template:Clone()
		m:PivotTo(CFrame.Angles(0, math.rad(-30), 0))
		m.Parent = vp
		local cf, size = m:GetBoundingBox()
		local cam = new("Camera", { FieldOfView = 30 }, vp)
		local dist = math.max(size.X, size.Y, size.Z) * 2.2
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0.35, -1).Unit * dist, cf.Position)
		vp.CurrentCamera = cam
	end
	return vp
end

function Hud.start()
	local gui = new("ScreenGui", { Name = "ExpeditionHud", ResetOnSpawn = false, IgnoreGuiInset = false }, player:WaitForChild("PlayerGui"))
	-- Cadre « virtuel » : fait 1/échelle de l'écran, puis l'UIScale le ramène à la taille de
	-- l'écran. Les enfants travaillent en pixels d'une base 860 px de haut.
	local canvas = new("Frame", { Name = "Canvas", BackgroundTransparency = 1 }, gui)
	local scale = new("UIScale", {}, canvas)
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		local vy = vp.Y
		-- Écran tactile : base 600 px (au lieu de 860) pour un sac lisible d'un coup d'œil
		local base = if Kit.touch() then 600 else 860
		scale.Scale = math.clamp(math.min(vy / base, vp.X / 1060), 0.32, 1.3)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rescale)
	player:GetAttributeChangedSignal("DevTouch"):Connect(rescale) -- Studio : tactile simulé
	rescale()
	-- La barre d'objets native (outils d'expédition) occupe le bas : on lui laisse la place
	local function resizeCanvas()
		canvas.Size = UDim2.new(1 / scale.Scale, 0, 1 / scale.Scale, -ToolsClient.inset() / scale.Scale)
	end
	scale:GetPropertyChangedSignal("Scale"):Connect(resizeCanvas)
	ToolsClient.InsetChanged:Connect(resizeCanvas)
	resizeCanvas()

	---------------------------------------------------------------------------
	-- Haut gauche : étage et objectif
	---------------------------------------------------------------------------
	local info = new("Frame", { Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(520, 60), BackgroundTransparency = 1 }, canvas)
	local floorTitle = text(info, { Size = UDim2.fromOffset(520, 28), FontFace = HEAVY, TextSize = 26 })
	local objectiveLine = text(info, { Position = UDim2.fromOffset(0, 32), Size = UDim2.fromOffset(620, 22), TextSize = 18, TextColor3 = ACCENT })
	-- Losange d'étage, Art déco (expédition) : remplace le gros titre par un repère discret
	local floorGem = Deco.diamond(info, 9, { Position = UDim2.fromOffset(5, 14), Visible = false })

	-- Objectif bref, en haut au centre (sprint 05) : une seule ligne courte dans une plaque
	-- Art déco ; à l'hôtel comme au port. La largeur suit le texte.
	local goalPlate = Deco.plate(canvas, { Name = "ObjectivePlate", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(300, 34), Visible = false })
	local goalPlateText = Deco.text(goalPlate, { Size = UDim2.fromScale(1, 1), FontFace = Deco.TITLE, TextSize = 19, Text = "" })
	local function setGoal(message: string?)
		goalPlate.Visible = message ~= nil
		if message and goalPlateText.Text ~= message then
			goalPlateText.Text = message
		end
		if message then
			local k = math.max(scale.Scale, 0.01)
			goalPlate.Size = UDim2.fromOffset(math.ceil(goalPlateText.TextBounds.X / k) + 52, 34)
		end
	end
	-- Niveau de récupérateur, au port : titre, niveau et barre d'expérience
	local rankCard = new("Frame", { Position = UDim2.fromOffset(0, 62), Size = UDim2.fromOffset(430, 44), BackgroundColor3 = PANEL, BackgroundTransparency = 0.35, Visible = false }, info)
	corner(rankCard, 10)
	stroke(rankCard, LINE, 1, 0.4)
	local rankTitle = text(rankCard, { Position = UDim2.fromOffset(14, 5), Size = UDim2.fromOffset(300, 18), FontFace = HEAVY, TextSize = 15, TextColor3 = ACCENT })
	local rankXp = text(rankCard, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6), Size = UDim2.fromOffset(140, 16), TextSize = 13, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right })
	local rankTrack = new("Frame", { Position = UDim2.fromOffset(14, 28), Size = UDim2.new(1, -28, 0, 8), BackgroundColor3 = Color3.fromRGB(40, 44, 56) }, rankCard)
	corner(rankTrack, 4)
	local rankFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 220, 255) }, rankTrack)
	corner(rankFill, 4)
	local function refreshRank()
		local level, into, need = Progression.level((player:GetAttribute("Xp") :: number?) or 0)
		local special = player:GetAttribute("SpecialTitle") :: string?
		rankTitle.Text = `{upper(Progression.title(level))}  ·  NIVEAU {level}` .. (if special then `  ·  ★ {upper(special)}` else "")
		rankXp.Text = `{into} / {need} XP`
		rankFill.Size = UDim2.fromScale(math.clamp(into / need, 0, 1), 1)
	end
	player:GetAttributeChangedSignal("Xp"):Connect(refreshRank)
	player:GetAttributeChangedSignal("SpecialTitle"):Connect(refreshRank)
	refreshRank()

	-- But du jeu, affiché au camp : trois étapes courtes
	local goalCard = new("Frame", { AnchorPoint = Vector2.new(1,0), Position = UDim2.new(1,-18,0,66), Size = UDim2.fromOffset(416, 106), BackgroundColor3 = PANEL, BackgroundTransparency = 0.12, Visible = false }, canvas)
	corner(goalCard, 10)
	stroke(goalCard, LINE, 1, 0.4)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingRight = UDim.new(0, 12) }, goalCard)
	local goalTitle = text(goalCard, { Size = UDim2.new(1, 0, 0, 22), FontFace = BOLD, TextSize = 18, TextColor3 = ACCENT, Text = "" })
	local goalBody = text(goalCard, {
		Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 64),
		TextSize = 17, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Text = "",
	})

	---------------------------------------------------------------------------
	-- Haut centre : minuteur ponctuel, aide du camp, messages
	---------------------------------------------------------------------------
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(300, 36),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
		Visible = false,
	}, canvas)
	corner(pill, 18)
	local pillStroke = stroke(pill, LINE, 1, 0.3)
	local pillText = text(pill, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, FontFace = BOLD, TextSize = 18 })
	local hint = text(canvas, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(700, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = DIM,
		TextSize = 15,
		Visible = false,
	})

	local toasts = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 58),
		Size = UDim2.fromOffset(600, 200),
		BackgroundTransparency = 1,
	}, canvas)
	new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, toasts)
	local toastOrder = 0

	local function toast(message: string, kind: string?)
		toastOrder += 1
		local live = {}
		for _, c in toasts:GetChildren() do
			if c:IsA("Frame") then
				table.insert(live, c)
			end
		end
		if #live >= 4 then
			live[1]:Destroy()
		end
		local color = KIND_COLORS[kind or "info"] or KIND_COLORS.info
		local t = new("Frame", {
			Size = UDim2.fromOffset(0, 32),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.25,
			LayoutOrder = toastOrder,
		}, toasts)
		corner(t, 8)
		new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, t)
		local bar = new("Frame", { Size = UDim2.new(0, 3, 1, -12), Position = UDim2.fromOffset(-8, 6), BackgroundColor3 = color, BorderSizePixel = 0 }, t)
		corner(bar, 2)
		local l = text(t, { Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, Text = message, TextSize = 16 })
		l.TextTransparency = 1
		TweenService:Create(l, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
		task.delay(3.2, function()
			if t.Parent then
				TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(bar, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				task.wait(0.45)
				t:Destroy()
			end
		end)
	end
	(Hud :: any).toast = toast -- messages locaux (port : objets à nettoyer, outils de test)

	---------------------------------------------------------------------------
	-- Carte de titre (entrée dans l'hôtel, nouvel étage)
	---------------------------------------------------------------------------
	local card = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.32),
		Size = UDim2.fromOffset(900, 130),
		BackgroundTransparency = 1,
	}, canvas)
	local cardKicker = text(card, { Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, FontFace = BOLD, TextSize = 17, TextColor3 = ACCENT, TextTransparency = 1, TextStrokeTransparency = 1 })
	local cardTitle = text(card, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 56), TextXAlignment = Enum.TextXAlignment.Center, FontFace = HEAVY, TextSize = 50, TextTransparency = 1, TextStrokeTransparency = 1 })
	local cardSub = text(card, { Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, TextColor3 = DIM, TextTransparency = 1, TextStrokeTransparency = 1 })
	local cardToken = 0
	local function titleCard(kicker: string, title: string, sub: string?, hold: number?)
		cardToken += 1
		local my = cardToken
		cardKicker.Text = upper(kicker)
		cardTitle.Text = title
		cardSub.Text = sub or ""
		card.Position = UDim2.fromScale(0.5, 0.34)
		TweenService:Create(card, TweenInfo.new(0.8, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0.5, 0.32) }):Play()
		fade(card, true, 0.5)
		task.delay(hold or 2.6, function()
			if cardToken == my then
				fade(card, false, 0.8)
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Jauge d'eau (gauche)
	---------------------------------------------------------------------------
	local gaugeHeight = 300
	local gauge = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 22, 0.5, 0),
		Size = UDim2.fromOffset(12, gaugeHeight),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.35,
		ClipsDescendants = false,
		Visible = false,
	}, canvas)
	corner(gauge, 6)
	local gaugeStroke = stroke(gauge, LINE, 1, 0.2)
	local waterClip = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true }, gauge)
	corner(waterClip, 6)
	local waterFill = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = WATER, BorderSizePixel = 0 }, waterClip)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(120, 200, 255), Color3.fromRGB(30, 90, 170)) }, waterFill)
	local floorCount = #Floors
	for i = 1, floorCount do
		local y = 1 - (i - 1) / floorCount
		if i > 1 then
			new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, y, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 2 }, gauge)
		end
		text(gauge, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(1, 8, 1 - (i - 0.5) / floorCount, 0),
			Size = UDim2.fromOffset(30, 16),
			Text = if i == floorCount then "T" else tostring(i),
			TextSize = 13,
			FontFace = BOLD,
			TextColor3 = DIM,
		})
	end
	local marker = text(gauge, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -4, 1, 0),
		Size = UDim2.fromOffset(16, 16),
		Text = "▶",
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = TEXT,
	})
	text(gauge, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.fromOffset(40, 14), Text = "EAU", TextSize = 11, FontFace = BOLD, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center })

	---------------------------------------------------------------------------
	-- Sac en cases (bas centre)
	---------------------------------------------------------------------------
	local SLOT = 68
	local GAP = 8
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(SLOT, SLOT),
		BackgroundTransparency = 1,
		Visible = false,
	}, canvas)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, GAP), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, bar)
	-- Sac discret (sprint 05) : cases réduites, vers le bas de l'écran
	local BAG_SCALE = 0.82
	new("UIScale", { Scale = BAG_SCALE }, bar)
	local barInfo = text(canvas, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18 - math.floor(SLOT * BAG_SCALE) - 4),
		Size = UDim2.fromOffset(500, 18),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Deco.BODY,
		TextSize = 14,
		RichText = true,
		Visible = false,
	})

	type Slot = { frame: ImageLabel, stroke: UIStroke, value: TextLabel, pop: UIScale, itemKey: string? }
	local slots: { Slot } = {}

	-- Case du sac : même famille que les cartes du port (kit « simulateur »), cadre à la
	-- couleur de la rareté, mais assombrie pour ne pas éblouir dans le noir de l'hôtel.
	local EMPTY_TINT = Color3.fromRGB(70, 74, 84)
	local function makeSlot(parent: Instance, index: number): Slot
		local f = Kit.clone("BagSlot")
		f.Size = UDim2.fromOffset(SLOT, SLOT)
		f.LayoutOrder = index
		f.ImageColor3 = EMPTY_TINT
		f.ImageTransparency = 0.35
		f.Parent = parent
		-- Anneau de marquage (objet proposé quand le sac est plein) : cadre arrondi à part
		local ring = new("Frame", { Name = "Ring", BackgroundTransparency = 1, Position = UDim2.fromOffset(-2, -2), Size = UDim2.new(1, 4, 1, 4), ZIndex = 4 }, f)
		corner(ring, 14)
		local st = new("UIStroke", { Color = DANGER, Thickness = 3.5, Enabled = false }, ring)
		local pop = new("UIScale", {}, f)
		return { frame = f, stroke = st, value = f.Value, pop = pop, itemKey = nil }
	end

	local function fillSlot(slot: Slot, item: any?)
		local key = if item then `{item.id}:{item.value}` else nil
		if slot.itemKey == key then
			return
		end
		slot.itemKey = key
		local view = slot.frame:FindFirstChild("View") :: Frame
		local old = view:FindFirstChildOfClass("ViewportFrame")
		if old then
			old:Destroy()
		end
		if item then
			local style = Items.Rarities[item.rarity] or Items.Rarities.Common
			local vp = itemViewport(view, item.id)
			vp.Size = UDim2.fromScale(1, 1)
			vp.Position = UDim2.new()
			-- Rendu un peu plus sombre aussi : lisible sans briller dans le noir
			vp.Ambient = Color3.fromRGB(140, 140, 150)
			vp.LightColor = Color3.fromRGB(215, 205, 190)
			slot.value.Text = `{item.value}`
			slot.frame.ImageColor3 = style.color:Lerp(Color3.new(0, 0, 0), 0.3)
			slot.frame.ImageTransparency = 0.08
		else
			slot.value.Text = ""
			slot.frame.ImageColor3 = EMPTY_TINT
			slot.frame.ImageTransparency = 0.35
		end
	end

	local lastCount = 0
	local function refreshBag()
		local items = bagItems()
		local capacity = (player:GetAttribute("BagCapacity") :: number?) or Tuning.Bag.BaseCapacity
		while #slots < capacity do
			table.insert(slots, makeSlot(bar, #slots + 1))
		end
		while #slots > capacity do
			local s = table.remove(slots) :: Slot
			s.frame:Destroy()
		end
		bar.Size = UDim2.fromOffset(capacity * SLOT + (capacity - 1) * GAP, SLOT)
		for i, s in slots do
			fillSlot(s, items[i])
		end
		if #items > lastCount and slots[#items] then
			local s = slots[#items]
			s.pop.Scale = 1.25
			TweenService:Create(s.pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		lastCount = #items
		local value = (player:GetAttribute("BagValue") :: number?) or 0
		local full = #items >= capacity
		barInfo.Text = `<font color="#{(if full then DANGER else Deco.DIM):ToHex()}">SAC {#items}/{capacity}</font>  ·  <font color="#{Deco.GOLD:ToHex()}">{value} cr</font>`
	end
	player:GetAttributeChangedSignal("BagJson"):Connect(refreshBag)
	player:GetAttributeChangedSignal("BagCapacity"):Connect(refreshBag)
	player:GetAttributeChangedSignal("BagValue"):Connect(refreshBag)
	refreshBag()

	-- Carte de ramassage (au-dessus du sac)
	local pickupCard = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18 - SLOT - 40),
		Size = UDim2.fromOffset(500, 46),
		BackgroundTransparency = 1,
	}, canvas)
	local pickupName = text(pickupCard, { Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, FontFace = HEAVY, TextSize = 22, TextTransparency = 1, TextStrokeTransparency = 1 })
	local pickupSub = text(pickupCard, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, TextColor3 = DIM, TextTransparency = 1, TextStrokeTransparency = 1 })
	local pickupToken = 0
	local function showPickup(data: any)
		pickupToken += 1
		local my = pickupToken
		local style = Items.Rarities[data.rarity] or Items.Rarities.Common
		pickupName.Text = `+ {data.name}`
		pickupName.TextColor3 = style.color
		pickupSub.Text = `{data.value} cr · {style.label}`
		fade(pickupCard, true, 0.15)
		Audio.play("Pickup")
		if data.rarity == "Rare" or data.rarity == "Legendary" then
			Audio.play("Coins", 0.8)
		end
		task.delay(2.2, function()
			if pickupToken == my then
				fade(pickupCard, false, 0.6)
			end
		end)
	end

	-- Oxygène (fine barre au-dessus du sac)
	local oxy = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18 - SLOT - 34),
		Size = UDim2.fromOffset(260, 6),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
		Visible = false,
	}, canvas)
	corner(oxy, 3)
	local oxyFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WATER, BorderSizePixel = 0 }, oxy)
	corner(oxyFill, 3)
	local oxyText = text(oxy, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -3), Size = UDim2.fromOffset(260, 16), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, FontFace = BOLD })

	-- Lampe : bouton tactile (bas droite) et rappel clavier
	local lampButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -150),
		Size = UDim2.fromOffset(70, 70),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.25,
		Text = "LAMPE",
		TextColor3 = TEXT,
		FontFace = BOLD,
		TextSize = 13,
		Visible = false,
	}, canvas)
	corner(lampButton, 35)
	stroke(lampButton, Deco.GOLD, 1.5, 0.35)
	lampButton:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	lampButton.FontFace = Deco.TITLE
	Controls.bindButton("Flashlight", lampButton)
	-- Tactile : emplacement fixe de la grappe du pouce droit (sprint 05), sans chevaucher le saut
	Thumb.follow(lampButton, "lamp", canvas, function()
		return scale.Scale
	end)
	local keyHint = text(canvas, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -18),
		Size = UDim2.fromOffset(320, 18),
		TextColor3 = DIM,
		TextSize = 14,
		Text = "F  lampe torche",
		Visible = false,
	})

	---------------------------------------------------------------------------
	-- Fenêtres
	---------------------------------------------------------------------------
	local function overlay(z: number): Frame
		local o = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = z }, gui)
		Ui.window(o) -- fenêtre à clics : souris libre, caméra et personnage figés
		TweenService:Create(o, TweenInfo.new(0.25), { BackgroundTransparency = 0.4 }):Play()
		return o
	end

	local function panel(parent: Instance, width: number, height: number, z: number): Frame
		local p = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.05,
			ZIndex = z,
		}, parent)
		corner(p, 14)
		stroke(p, LINE, 1, 0.1)
		Ui.fit(p, scale.Scale) -- échelle de l'écran, réduite si le panneau ne tient pas (téléphone)
		return p
	end

	-- Sac plein : bandeau NON bloquant au-dessus du sac. On garde mouvements et caméra.
	-- Proposé d'office : l'objet le moins précieux du sac. Touche d'interaction (E, X manette)
	-- ou gros bouton tactile pour accepter ; touches 1 à 4 (ou toucher une case) pour lâcher un
	-- autre objet. Sans réponse au bout de Tuning.Bag.ReplaceTimeout, rien ne change.
	local replaceRemote = Net.get(Net.Names.ReplaceChoice)
	local ContextActionService = game:GetService("ContextActionService")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	local DROP_KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
	local ACCEPT_KEYS = { Enum.KeyCode.E, Enum.KeyCode.ButtonX }
	local bagBanner: Frame? = nil
	local bannerToken = 0
	local function clearSlotMarks()
		for _, s in slots do
			s.stroke.Enabled = false
			for _, d in s.frame:GetChildren() do
				if d.Name == "DropMark" or d.Name == "DropHit" then
					d:Destroy()
				end
			end
		end
	end
	-- silent : un nouveau choix remplace l'ancien, le serveur attend déjà la nouvelle réponse
	local function closeBanner(choice: number?, silent: boolean?)
		if not bagBanner then
			return
		end
		bagBanner:Destroy()
		bagBanner = nil
		bannerToken += 1
		ContextActionService:UnbindAction("FullBagChoice")
		ProximityPromptService.Enabled = true
		clearSlotMarks()
		if not silent then
			replaceRemote:FireServer(choice)
		end
	end
	Net.get(Net.Names.ChooseReplace).OnClientEvent:Connect(function(data)
		closeBanner(nil, true)
		local bag = data.bag
		local count = #bag
		if count == 0 then
			return
		end
		local cheapest = 1
		for i, it in bag do
			if it.value < bag[cheapest].value then
				cheapest = i
			end
		end
		local function colored(it: any): string
			local style = Items.Rarities[it.rarity] or Items.Rarities.Common
			return `<font color="#{style.color:ToHex()}"><b>{it.name}</b></font> ({it.value} cr)`
		end
		local touch = Kit.touch()
		local width = if touch then 700 else 620
		local textWidth = if touch then -214 else -24
		local b = new("Frame", {
			Name = "FullBagBanner",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -18 - SLOT - 48),
			Size = UDim2.fromOffset(width, 66),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.12,
		}, canvas)
		corner(b, 12)
		stroke(b, Color3.fromRGB(235, 150, 60), 1.5, 0.1)
		local question = text(b, {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.new(1, textWidth, 0, 26),
			RichText = true,
			TextSize = 18,
			TextWrapped = true,
			Text = `Sac plein : remplacer {colored(bag[cheapest])} par {colored(data.item)} ?`,
		})
		local hint = text(b, {
			Position = UDim2.fromOffset(14, 36),
			Size = UDim2.new(1, textWidth, 0, 18),
			TextSize = 14,
			TextColor3 = DIM,
			Text = if touch then "Touche une case du sac pour lâcher un autre objet" else `E  remplacer   ·   1 à {math.min(count, #DROP_KEYS)}  lâcher un autre objet`,
		})
		-- Une ligne si la phrase tient, sinon le bandeau grandit d'une ligne (noms longs, téléphone)
		local function fitLines()
			-- TextBounds est en pixels d'écran (échelle comprise) : on compte les lignes
			local k = question.AbsoluteSize.Y / math.max(question.Size.Y.Offset, 1)
			local two = question.TextBounds.Y > question.TextSize * k * 1.5
			b.Size = UDim2.fromOffset(width, if two then 88 else 66)
			question.Size = UDim2.new(1, textWidth, 0, if two then 48 else 26)
			hint.Position = UDim2.fromOffset(14, if two then 60 else 36)
		end
		question:GetPropertyChangedSignal("TextBounds"):Connect(fitLines)
		fitLines()
		local timer = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -4), Size = UDim2.new(1, -20, 0, 3), BackgroundColor3 = Color3.fromRGB(235, 150, 60), BorderSizePixel = 0 }, b)
		corner(timer, 2)
		bagBanner = b
		local my = bannerToken

		-- L'objet proposé est marqué dans le sac ; chaque case peut se toucher
		for i, s in slots do
			if not bag[i] then
				continue
			end
			if i == cheapest then
				s.stroke.Enabled = true
				text(s.frame, { Name = "DropMark", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 2), Size = UDim2.fromOffset(18, 18), TextXAlignment = Enum.TextXAlignment.Center, Text = "X", TextColor3 = DANGER, FontFace = HEAVY, TextSize = 16, ZIndex = 5 })
			end
			if i <= #DROP_KEYS and not touch then
				text(s.frame, { Name = "DropMark", Position = UDim2.fromOffset(5, 3), Size = UDim2.fromOffset(16, 16), Text = tostring(i), TextColor3 = TEXT, FontFace = HEAVY, TextSize = 13, ZIndex = 5 })
			end
			local hit = new("TextButton", { Name = "DropHit", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 6 }, s.frame)
			hit.Activated:Connect(function()
				closeBanner(i)
			end)
		end
		if touch then
			button(b, "✔ REMPLACER", Color3.fromRGB(40, 150, 80), {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, -2),
				Size = UDim2.fromOffset(180, 50),
				TextSize = 19,
				FontFace = HEAVY,
			}).Activated:Connect(function()
				closeBanner(cheapest)
			end)
		end

		-- Touches : la touche d'interaction accepte (les invites sont suspendues le temps du choix)
		ProximityPromptService.Enabled = false
		local keys = table.clone(ACCEPT_KEYS)
		for i = 1, math.min(count, #DROP_KEYS) do
			table.insert(keys, DROP_KEYS[i])
		end
		ContextActionService:BindActionAtPriority("FullBagChoice", function(_, state, input)
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			local idx = table.find(DROP_KEYS, input.KeyCode)
			closeBanner(if idx then idx else cheapest)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 50, table.unpack(keys))

		local timeout = Tuning.Bag.ReplaceTimeout
		TweenService:Create(timer, TweenInfo.new(timeout, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 3) }):Play()
		task.delay(timeout, function()
			if bannerToken == my then
				closeBanner(nil) -- rien ne change, l'objet reste au sol
			end
		end)
	end)
	player:GetAttributeChangedSignal("Status"):Connect(function()
		if player:GetAttribute("Status") ~= "active" then
			closeBanner(nil, true)
		end
	end)

	-- Boutique : Comptoir de Récup
	local buyRemote = Net.get(Net.Names.BuyUpgrade)
	local shopOpen = false
	local function openShop()
		if shopOpen then
			return
		end
		shopOpen = true
		local o = overlay(20)
		-- Style du kit « simulateur » : panneau lagon cerclé de bois, lignes sombres, boutons en relief
		-- Téléphone en paysage : plus large et moins haut, donc moins réduit (texte lisible)
		local wide = Kit.touch()
		local p = panel(o, if wide then 920 else 660, if wide then 480 else 600, 21)
		Kit.panel(p)
		Kit.label(p, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 40), TextSize = 34, Text = "🛒 COMPTOIR DE RÉCUP", ZIndex = 22 })
		local wallet = Kit.label(p, { Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 0, 22), TextSize = 17, TextColor3 = Kit.GOLD, ZIndex = 22 })
		local list = new("ScrollingFrame", {
			Position = UDim2.fromOffset(28, 96),
			Size = UDim2.new(1, -56, 1, -186),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = Kit.WOOD,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ZIndex = 22,
		}, p)
		new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 12) }, list)
		local refreshers: { () -> () } = {}
		for idx, def in Upgrades.List do
			local row = new("Frame", { Size = UDim2.new(1, 0, 0, 78), BackgroundColor3 = Kit.DEEP, ZIndex = 23, LayoutOrder = idx }, list)
			corner(row, 16)
			new("UIStroke", { Color = Kit.INK, Thickness = 2, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
			local title = Kit.label(row, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -210, 0, 28), TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 24 })
			local desc = Kit.label(row, { Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -210, 0, 34), TextSize = if wide then 17 else 15, TextColor3 = Kit.SOFT, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 24 })
			local buy = Kit.button(row, "", Kit.GREEN, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(180, 58),
				ZIndex = 24,
			})
			local function refresh()
				local lvl = (player:GetAttribute(`Upg_{def.id}`) :: number?) or 0
				local maxLvl = #def.costs
				title.Text = if def.comingSoon then def.name elseif def.tool then `{def.name}  ·  outil` else `{def.name}  ·  niv. {lvl}/{maxLvl}`
				desc.Text = if def.comingSoon or def.effect == 0 then def.description elseif def.steps then (if def.steps[lvl + 1] then `{def.description} (→ {def.steps[lvl + 1]} {def.unit})` else def.description) else `{def.description} (+{def.effect} {def.unit})`
				local cost = def.costs[lvl + 1]
				local credits = (player:GetAttribute("Credits") :: number?) or 0
				if def.comingSoon then
					Kit.setButton(buy, "BIENTÔT", nil, false)
				elseif not cost then
					Kit.setButton(buy, if def.tool then "✔ ACQUIS" else "✔ MAX", Color3.fromRGB(200, 150, 40), true)
				elseif ((player:GetAttribute("AccountLevel") :: number?) or 1) < Upgrades.unlockLevel(def, lvl + 1) then
					Kit.setButton(buy, `NIV. {Upgrades.unlockLevel(def, lvl + 1)} REQUIS`, nil, false)
				else
					-- Trop cher : bouton rouge mais actif (le serveur répond par un message clair)
					Kit.setButton(buy, `{Ui.fmt(cost)} cr`, if credits >= cost then Kit.GREEN else Kit.RED, true)
				end
			end
			buy.Activated:Connect(function()
				if not buy:GetAttribute("Disabled") then
					buyRemote:FireServer(def.id)
				end
			end)
			table.insert(refreshers, refresh)
		end
		local function refreshAll()
			local lv = (player:GetAttribute("AccountLevel") :: number?) or 1
			wallet.Text = `{Progression.title(lv)} · niv. {lv}   ·   Banque : {Ui.fmt((player:GetAttribute("Credits") :: number?) or 0)} cr   ·   Record : étage {player:GetAttribute("BestFloor") or 1}`
			for _, r in refreshers do
				r()
			end
		end
		local conn = player.AttributeChanged:Connect(refreshAll)
		refreshAll()
		Kit.button(p, "FERMER", Kit.DEEP, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -22),
			Size = UDim2.fromOffset(220, 58),
			ZIndex = 22,
		}).Activated:Connect(function()
			conn:Disconnect()
			o:Destroy()
			shopOpen = false
		end)
	end
	Net.get(Net.Names.OpenShop).OnClientEvent:Connect(openShop)
	local hudApi: any = Hud
	hudApi.openShop = openShop -- bouton « Boutique » du port (Catalog)

	-- Options : réglage de luminosité (0 = notre ambiance), sauvegardé avec le profil
	local optionRemote = Net.get(Net.Names.SetOption)
	local BRIGHT_LABELS = { [-2] = "Très sombre", [-1] = "Sombre", [0] = "Normale (conseillée)", [1] = "Claire", [2] = "Très claire" }
	local optionsOpen = false
	local function openOptions()
		if optionsOpen then
			return
		end
		optionsOpen = true
		local o = overlay(40)
		local p = panel(o, 420, 230, 41)
		text(p, { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, FontFace = HEAVY, TextSize = 24, Text = "OPTIONS", TextColor3 = ACCENT, ZIndex = 42 })
		text(p, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, FontFace = BOLD, TextSize = 18, Text = "Luminosité", ZIndex = 42 })
		local value = text(p, { Position = UDim2.fromOffset(70, 96), Size = UDim2.new(1, -140, 0, 44), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, ZIndex = 42 })
		local function current(): number
			return math.clamp((player:GetAttribute("OptBrightness") :: number?) or 0, -2, 2)
		end
		local function refresh()
			value.Text = BRIGHT_LABELS[current()] or ""
		end
		local function step(d: number)
			local v = math.clamp(current() + d, -2, 2)
			player:SetAttribute("OptBrightness", v) -- effet immédiat ; le serveur confirme et sauvegarde
			optionRemote:FireServer("brightness", v)
			refresh()
		end
		button(p, "−", Color3.fromRGB(55, 58, 70), { Position = UDim2.fromOffset(20, 96), Size = UDim2.fromOffset(56, 44), TextSize = 28, ZIndex = 42 }).Activated:Connect(function()
			step(-1)
		end)
		button(p, "+", Color3.fromRGB(55, 58, 70), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 96), Size = UDim2.fromOffset(56, 44), TextSize = 28, ZIndex = 42 }).Activated:Connect(function()
			step(1)
		end)
		refresh()
		button(p, "Fermer", Color3.fromRGB(55, 58, 70), {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -16),
			Size = UDim2.fromOffset(200, 40),
			ZIndex = 42,
		}).Activated:Connect(function()
			o:Destroy()
			optionsOpen = false
		end)
	end
	local gear = button(canvas, "Options", Color3.fromRGB(30, 32, 40), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 12),
		Size = UDim2.fromOffset(92, 38),
		TextSize = 15,
		BackgroundTransparency = 0.3,
	})
	gear.Activated:Connect(openOptions)

	-- Bilan de fin : les lignes apparaissent une à une, les crédits défilent.
	local TITLES = {
		extracted = { "EXTRAIT !", GOOD },
		drowned = { "NOYÉ…", DANGER },
		dead = { "TU N'AS PAS SURVÉCU", DANGER },
		late = { "L'HÉLICO EST PARTI SANS TOI", DANGER },
		caught = { "LE GROOM T'A EMPORTÉ", DANGER },
	}
	-- Moment « NIVEAU SUPÉRIEUR ! », par-dessus le bilan : se ferme seul ou au toucher.
	local function levelUpMoment(parent: Instance, xp: any)
		local unlocked = {}
		for _, def in Upgrades.List do
			for i, need in def.unlock or {} do
				if need > xp.levelBefore and need <= xp.level then
					table.insert(unlocked, if #def.costs > 1 then `{def.name} {i}` else def.name)
				end
			end
		end
		local newTitle = Progression.title(xp.level)
		local titleChanged = newTitle ~= Progression.title(xp.levelBefore)
		local m = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 50 }, parent)
		TweenService:Create(m, TweenInfo.new(0.2), { BackgroundTransparency = 0.08 }):Play()
		local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(640, 240), BackgroundTransparency = 1, ZIndex = 51 }, m)
		local pop = new("UIScale", { Scale = 0.2 }, box)
		local function line(y: number, h: number, size: number, color: Color3, str: string, font: Font?)
			return text(box, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, FontFace = font or BOLD, TextSize = size, TextColor3 = color, TextStrokeTransparency = 0.2, Text = str, ZIndex = 52 })
		end
		line(0, 66, 58, ACCENT, "NIVEAU SUPÉRIEUR !", HEAVY)
		line(72, 36, 30, TEXT, `Niveau {xp.level}  ·  {newTitle}`, HEAVY)
		local y = 118
		if titleChanged then
			line(y, 28, 22, GOOD, `Nouveau titre : {newTitle} !`)
			y += 34
		end
		if #unlocked > 0 then
			line(y, 50, 18, Color3.fromRGB(120, 220, 255), `Débloqué au Comptoir : {table.concat(unlocked, "  ·  ")}`)
		end
		TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = scale.Scale }):Play()
		Audio.play("Coins", 1, 1.25)
		task.delay(0.15, function()
			Audio.play("Pickup", 1, 1.4)
		end)
		local closed = false
		local function close()
			if closed then
				return
			end
			closed = true
			TweenService:Create(pop, TweenInfo.new(0.2), { Scale = 0.01 }):Play()
			TweenService:Create(m, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			task.delay(0.3, function()
				m:Destroy()
			end)
		end
		m.Activated:Connect(close)
		task.delay(4.5, close)
	end

	Net.get(Net.Names.Summary).OnClientEvent:Connect(function(s)
		local o = overlay(30)
		local xp = s.xp
		-- Le nettoyage au port attend que ce résumé soit fermé
		player:SetAttribute("SummaryOpen", true)
		o.Destroying:Connect(function()
			player:SetAttribute("SummaryOpen", nil)
		end)
		local p = panel(o, 500, if xp then 500 else 360, 31)
		-- Style du kit : réussite sur fond lagon, échec sur fond lie-de-vin
		local success = s.result == "extracted"
		local roof = success and s.where == "toit"
		Kit.panel(p, if success then nil else Color3.fromRGB(92, 46, 60))
		local t = TITLES[s.result] or { "FIN", TEXT }
		if roof then
			-- Évasion par le toit : l'accomplissement prestigieux, rayons dorés qui tournent
			t = { "ÉVASION PAR LE TOIT !", Kit.GOLD }
			local rays = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(900, 900), BackgroundTransparency = 1, ZIndex = 30 }, o)
			new("UIScale", { Scale = scale.Scale }, rays)
			for k = 0, 11 do
				local r = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(44, 900), Rotation = k * 15, BackgroundColor3 = if k % 2 == 0 then Kit.GOLD else Kit.ORANGE, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 30 }, rays)
				new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, r)
			end
			task.spawn(function()
				while rays.Parent do
					rays.Rotation += 0.25
					task.wait()
				end
			end)
			Audio.play("Coins", 1, 0.8)
		elseif success then
			t = { "SORTI VIVANT !", GOOD }
		end
		Kit.label(p, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 44), TextSize = if roof then 38 else 36, Text = t[1], TextColor3 = t[2], ZIndex = 32 })
		local big = text(p, { Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 0, 50), TextXAlignment = Enum.TextXAlignment.Center, FontFace = Kit.FONT, TextSize = 44, ZIndex = 32 })
		local lines = {}
		if s.result == "extracted" then
			-- Valeur estimée du sac, à ne pas confondre avec l'argent encaissé (après le nettoyage)
			table.insert(lines, if (s.gained or 0) > 0 then `Valeur estimée : {s.gained} cr · encaissée au port` else `Sortie : {s.where}`)
		else
			table.insert(lines, if (s.lost or 0) > 0 then `Perdu dans l'hôtel : {s.lost} cr… pas ton expérience` else "Le sac est resté dans l'hôtel… pas ton expérience")
		end
		table.insert(lines, `Étage atteint : {s.maxFloor}   ·   Record : {s.bestFloor}`)
		if s.result == "extracted" and s.items then
			table.insert(lines, if s.items > 0 then "Nettoie la vase au port : que cachent-ils ?" else "Rien rapporté cette fois")
		else
			table.insert(lines, `Banque : {s.credits} cr`)
		end
		local labels = {}
		for i, line in lines do
			local l = text(p, { Position = UDim2.fromOffset(0, 138 + (i - 1) * 28), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Kit.SOFT, FontFace = Kit.FONT, TextSize = 18, Text = line, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 32 })
			table.insert(labels, l)
		end

		-- Expérience de récupérateur : gagnée même en cas d'échec
		local xpBlock: Frame? = nil
		local xpTitle: TextLabel? = nil
		local xpFill: Frame? = nil
		local xpLevel: TextLabel? = nil
		if xp then
			local blk = new("Frame", { Position = UDim2.fromOffset(30, 228), Size = UDim2.new(1, -60, 0, 170), BackgroundColor3 = Color3.fromRGB(24, 26, 34), BackgroundTransparency = 1, ZIndex = 32 }, p)
			corner(blk, 10)
			xpBlock = blk
			xpTitle = text(blk, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Center, FontFace = HEAVY, TextSize = 24, TextColor3 = Color3.fromRGB(120, 220, 255), Text = "+0 XP", ZIndex = 33 })
			local detail = {}
			for _, l in xp.lines do
				if l[2] > 0 then
					table.insert(detail, `{l[1]} +{l[2]}`)
				end
			end
			text(blk, { Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 0, 54), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextSize = 14, TextColor3 = DIM, Text = table.concat(detail, "   ·   "), ZIndex = 33 })
			local track = new("Frame", { Position = UDim2.fromOffset(20, 104), Size = UDim2.new(1, -40, 0, 14), BackgroundColor3 = Color3.fromRGB(40, 44, 56), ZIndex = 33 }, blk)
			corner(track, 7)
			local before = if xp.levelUp then 0 else math.max(0, xp.into - xp.total)
			local fill = new("Frame", { Size = UDim2.fromScale(math.clamp(before / xp.need, 0, 1), 1), BackgroundColor3 = Color3.fromRGB(120, 220, 255), ZIndex = 34 }, track)
			corner(fill, 7)
			xpFill = fill
			xpLevel = text(blk, { Position = UDim2.fromOffset(0, 126), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center, FontFace = BOLD, TextSize = 17, Text = `{Progression.title(xp.levelBefore)} · niv. {xp.levelBefore}`, ZIndex = 33 })
		end

		local cont = Kit.button(p, "CONTINUER", if success then Kit.ORANGE else Kit.DEEP, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -22),
			Size = UDim2.fromOffset(240, 58),
			ZIndex = 32,
		})
		cont.Activated:Connect(function()
			o:Destroy()
		end)
		task.spawn(function()
			local haul = s.result == "extracted" and s.items ~= nil
			local target = if haul then s.items elseif s.result == "extracted" then s.gained else s.lost
			local sign = if s.result == "extracted" then "+" else "−"
			big.TextColor3 = if s.result == "extracted" then ACCENT else DANGER
			local steps = if target > 0 then (if haul then target else 24) else 0
			for k = 1, steps do
				if not big.Parent then
					return
				end
				big.Text = if haul then `🧽 {math.floor(target * k / steps)} trouvaille(s)` else `{sign}{math.floor(target * k / steps)} cr`
				task.wait(if haul then 0.25 else 0.03)
			end
			if target <= 0 then
				big.Text = if s.result == "extracted" then (if haul then "Sac vide" else "0 cr") else "Sac vide"
				big.TextColor3 = DIM
			end
			if s.result == "extracted" and target > 0 then
				Audio.play("Coins")
			end
			for _, l in labels do
				TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
				task.wait(0.2)
			end
			if xp and xpBlock and xpTitle and xpFill and xpLevel then
				TweenService:Create(xpBlock, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
				for k = 1, 20 do
					if not xpTitle.Parent then
						return
					end
					xpTitle.Text = `+{math.floor(xp.total * k / 20)} XP`
					task.wait(0.03)
				end
				TweenService:Create(xpFill, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(math.clamp(xp.into / xp.need, 0, 1), 1) }):Play()
				task.wait(0.8)
				xpLevel.Text = `{Progression.title(xp.level)} · niv. {xp.level}   ·   {xp.into} / {xp.need} XP`
				if xp.levelUp then
					xpLevel.TextColor3 = ACCENT
					levelUpMoment(o, xp)
				end
			end
		end)
	end)

	---------------------------------------------------------------------------
	-- Événements de jeu
	---------------------------------------------------------------------------
	Net.get(Net.Names.Notify).OnClientEvent:Connect(function(msg)
		toast(msg.text, msg.kind)
	end)

	local gaugeAlertUntil = 0
	local quietUntil = 0
	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		if data.type == "toast" then
			toast(data.text, data.kind)
		elseif data.type == "pickup" then
			showPickup(data)
		elseif data.type == "floor" then
			if os.clock() >= quietUntil and data.floor ~= 3 then
				titleCard(`Étage {data.floor}`, data.name, nil, 1.5)
			end
		elseif data.type == "monster" or data.type == "cameo" or data.type == "grabbed" then
			quietUntil = os.clock() + (if data.type == "cameo" then 6 else 4)
			cardToken += 1
			fade(card, false, 0.1)
		elseif data.type == "water" then
			toast(`L'eau a atteint l'étage {data.floor}`, "bad")
			gaugeAlertUntil = os.clock() + 4
		elseif data.type == "rising" then
			toast("L'eau commence à monter. Grimpe !", "warn")
			gaugeAlertUntil = os.clock() + 4
		elseif data.type == "intro" then
			quietUntil = 0
			if (player:GetAttribute("Runs") or 0) > 0 then
				titleCard("Expédition", B.HotelName, "Monte avant l’eau", 1.6)
			end
			-- Regard tourné vers l'intérieur de l'hôtel (première personne : à hauteur des yeux,
			-- droit devant, sans à-coup de caméra). La direction vient du serveur : en première
			-- personne, le personnage a déjà pivoté vers l'ancien regard de la caméra au port.
			local arrivalLook = if typeof(data.look) == "Vector3" then data.look :: Vector3 else nil
			task.delay(0.15, function()
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local head = char and char:FindFirstChild("Head") :: BasePart?
				if root then
					local cam = workspace.CurrentCamera
					local look = arrivalLook or root.CFrame.LookVector
					if ViewMode.firstPerson() and head then
						cam.CFrame = CFrame.lookAt(head.Position, head.Position + Vector3.new(look.X, 0, look.Z))
					else
						cam.CFrame = CFrame.lookAt(root.Position - look * 10 + Vector3.new(0, 4, 0), root.Position + look * 6)
					end
				end
			end)
		end
	end)

	---------------------------------------------------------------------------
	-- Mise à jour continue
	---------------------------------------------------------------------------
	local function fmtTime(endsAt: number): number
		return math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
	end

	-- Repères des objets d'objectif (clé, fusible, batterie) : seulement ceux de l'étage du
	-- joueur ; visibles à travers les murs de près, puis de partout sur l'étage après un
	-- moment passé à chercher (aide pour ne pas rester bloqué).
	local HELP_AFTER = 45 -- le repère n'apparaît qu'après ~45 s de recherche sur l'étage
	local floorSince = os.clock()
	player:GetAttributeChangedSignal("Floor"):Connect(function()
		floorSince = os.clock()
	end)
	local nextMarkers = 0
	local function updateMarkers(inRun: boolean, floor: number)
		local now = os.clock()
		if now < nextMarkers then
			return
		end
		nextMarkers = now + 0.4
		-- Sprint 05 : l'aide passe par le repère de ZONE (Waypoints), plus par ce repère exact
		-- au-dessus de l'objet, visible à travers les murs. Il reste coupé.
		for _, item in CollectionService:GetTagged("ObjectiveItem") do
			local bb = item:FindFirstChild("Marker") :: BillboardGui?
			if bb and bb.Enabled then
				bb.Enabled = false
			end
		end
		-- Butin noyé : une lueur douce de sa couleur de rareté traverse l'eau trouble,
		-- pour qu'on sache qu'il y a quelque chose à aller chercher (au risque de se noyer).
		local water = workspace:FindFirstChild("FloodWater") :: BasePart?
		local waterTop = if water then water.Position.Y + water.Size.Y / 2 else -math.huge
		for _, loot in CollectionService:GetTagged("Loot") do
			if not loot:IsA("BasePart") then
				continue
			end
			local ring = loot:FindFirstChild("RarityRing") :: BasePart?
			local glow = loot:FindFirstChild("UnderwaterGlow") :: PointLight?
			local under = loot.Position.Y < waterTop - 0.3
			if under and not glow and ring then
				glow = new("PointLight", { Name = "UnderwaterGlow", Color = ring.Color, Range = 9, Brightness = 1.6, Shadows = false }, loot)
				ring:SetAttribute("DryTransparency", ring.Transparency)
				ring.Transparency = 0.05
			elseif not under and glow then
				glow:Destroy()
				if ring then
					ring.Transparency = (ring:GetAttribute("DryTransparency") :: number?) or ring.Transparency
				end
			end
		end
	end

	RunService.RenderStepped:Connect(function()
		local inRun = player:GetAttribute("Status") == "active"
		updateMarkers(inRun, (player:GetAttribute("Floor") :: number?) or 1)
		local floor = (player:GetAttribute("Floor") :: number?) or 1
		local phase = ReplicatedStorage:GetAttribute("Phase")
		local endsAt = (ReplicatedStorage:GetAttribute("PhaseEndsAt") :: number?) or 0
		local roof = ReplicatedStorage:GetAttribute("RoofState")
		local roofEnds = (ReplicatedStorage:GetAttribute("RoofEndsAt") :: number?) or 0

		-- Haut gauche : étage, discret ; haut centre : objectif bref (sprint 05)
		local goalMessage: string? = nil
		floorGem.Visible = inRun
		floorTitle.Position = UDim2.fromOffset(if inRun then 18 else 0, 0)
		floorTitle.FontFace = if inRun then Deco.TITLE else HEAVY
		floorTitle.TextSize = if inRun then 18 else 26
		floorTitle.TextColor3 = if inRun then Deco.IVORY else TEXT
		if inRun then
			local def = Floors[floor]
			floorTitle.Text = `ÉTAGE {floor}  ·  {upper(def and def.name or "")}`
			local obj = ReplicatedStorage:GetAttribute(`Objective_{floor}`) :: string?
			-- Version courte de l'objectif publié par le serveur (le détail reste dans la carte
			-- d'étage et les messages)
			if obj then
				local low = string.lower(obj)
				if ReplicatedStorage:GetAttribute(`StairOpen_{floor}`) and floor < #Floors - 1 then
					obj = `Monte à l'étage {floor + 1}`
				elseif string.find(low, "batterie installée", 1, true) then
					obj = "Appelle les secours à la radio"
				elseif string.find(low, "batterie", 1, true) then
					obj = "Trouve la batterie de la radio"
				elseif string.find(low, "effondré", 1, true) then
					obj = "Trouve l'autre escalier"
				elseif string.find(low, "fusible", 1, true) then
					obj = "Trouve un fusible"
				elseif string.find(low, "clé", 1, true) then
					obj = "Trouve la clé de l'étage"
				end
			end
			local firstRun = player:GetAttribute("Runs") == 0
			local introLoot = CollectionService:GetTagged("IntroTreasure")[1]
			if floor == 1 and firstRun and not ReplicatedStorage:GetAttribute("StairOpen_1") then
				-- Première partie : un pas à la fois, selon l'état réel (trésor du hall encore là ?)
				if player:GetAttribute("BagValue") == 0 and introLoot and introLoot:IsDescendantOf(workspace) then
					obj = "Trouve un premier trésor"
				else
					local zone: string? = nil
					for _, item in CollectionService:GetTagged("ObjectiveItem") do
						if item:GetAttribute("Floor") == 1 and item:IsDescendantOf(workspace) then
							zone = item:GetAttribute("Zone") :: string?
						end
					end
					obj = if zone then `Trouve la clé · {Deco.capitalize(zone)}` else "Trouve la clé de l'étage"
				end
			elseif floor == #Floors and (roof == "Calling" or roof == "Open") then
				local pad = CollectionService:GetTagged("Helipad")[1]
				local root = player.Character and player.Character.PrimaryPart
				local delta = if root and pad and pad:IsA("BasePart") then root.Position - pad.Position else nil
				local ready = delta and Vector3.new(delta.X, 0, delta.Z).Magnitude <= Tuning.Extraction.HelipadRadius
				obj = if ready then "Reste sur le H pour embarquer" else "Rejoins le H sur le toit"
			elseif floor == 3 then
				if player:GetAttribute("RoofOnly") then
					obj = "Sortie fermée · monte vers le toit"
				elseif ReplicatedStorage:GetAttribute("StairOpen_3") then
					obj = "Sors ici, ou monte au 4e (sans retour)"
				else
					local raw = (ReplicatedStorage:GetAttribute("Objective_3") :: string?) or ""
					obj = if raw:find("fusible") then "Sors ici, ou trouve un fusible pour monter" else "Sors ici, ou trouve la clé pour monter"
				end
			end
			goalMessage = obj
			objectiveLine.Text = ""
		else
			floorTitle.Text = if player:GetAttribute("Runs") == 0 and not inGamePlace then "" elseif inGamePlace then "BATEAU DE RÉCUP" else "PORT DE RÉCUP & FILS"
			objectiveLine.Text = if player:GetAttribute("Runs") == 0 and not inGamePlace then "" else `Banque {player:GetAttribute("Credits") or 0} cr   ·   Record étage {player:GetAttribute("BestFloor") or 1}`
			objectiveLine.TextColor3 = DIM
		end
		local firstTrip = not player:GetAttribute("CleaningOpen") and player:GetAttribute("Runs") == 0 and (player:GetAttribute("PendingCount") or 0) == 0
		goalCard.Visible = firstTrip and (workspace.CurrentCamera.ViewportSize.X > 520 or player:GetAttribute("Boat") ~= nil) and not inRun and not inGamePlace and not player:GetAttribute("Party")
		if goalCard.Visible then
			local aboard = player:GetAttribute("Boat") ~= nil
			goalTitle.Text = if aboard then "MISSION  /  GRAND HÔTEL" else "TA MISSION" -- l'étape (navette) est déjà dans le bandeau du haut
			goalBody.Text = if aboard then "Fouille l’hôtel et monte avant l’eau.\nSors au 3e ou risque tout pour le toit."
				else "Rapporte des trésors de l’hôtel.\nLave-les pour les vendre ou les exposer."
		end
		rankCard.Visible = not inRun and not firstTrip
		gear.Visible = not inRun -- en expédition, aucune fenêtre ne bloque le joueur

		-- Au port : l'étape en cours, en une ligne (repères précis du PortGuide)
		if not inRun and not inGamePlace and not player:GetAttribute("Boat") and not player:GetAttribute("WindowOpen")
			and not player:GetAttribute("CleaningOpen") and not player:GetAttribute("MenuLift") and not player:GetAttribute("SummaryOpen")
			and not player:GetAttribute("Party") then
			local pending = (player:GetAttribute("PendingCount") :: number?) or 0
			if pending > 0 then
				goalMessage = `Nettoie {if pending > 1 then `tes {pending} trouvailles` else "ta trouvaille"} au bac`
			elseif player:GetAttribute("Runs") == 0 then
				goalMessage = "Embarque dans une navette pour l'hôtel"
			end
		end
		setGoal(goalMessage)

		-- Minuteur ponctuel
		local pillMessage: string? = nil
		local urgent = false
		local boat = player:GetAttribute("Boat") :: number?
		if boat and not inRun then
			local departAt = (player:GetAttribute("BoatDepartAt") :: number?) or 0
			local count = (player:GetAttribute("BoatCount") :: number?) or 1
			local seats = (player:GetAttribute("BoatSeats") :: number?) or 4
			pillMessage = if departAt > 0 then `Navette {boat} · {count}/{seats} · départ dans {fmtTime(departAt)} s` else `Navette {boat} · {count}/{seats}`
		elseif phase == "Waiting" and not inRun then
			pillMessage = `L'équipe arrive · {ReplicatedStorage:GetAttribute("GroupHere") or 0}/{ReplicatedStorage:GetAttribute("GroupSize") or 1}`
		elseif phase == "Leaving" or (phase == "Ending" and inGamePlace) then
			pillMessage = "Retour au port…"
		elseif phase == "Countdown" then
			pillMessage = `Départ dans {fmtTime(endsAt)} s`
		elseif inRun and roof == "Calling" then
			pillMessage = `Hélicoptère dans {fmtTime(roofEnds)} s`
		elseif inRun and roof == "Open" then
			pillMessage = `EMBARQUEMENT : {fmtTime(roofEnds)} s`
			urgent = true
		elseif inRun and phase == "Prep" then
			local left = fmtTime(endsAt)
			pillMessage = `L'eau monte dans {left} s`
			urgent = left <= 5
		elseif not inRun and (phase == "Prep" or phase == "Rising") then
			pillMessage = if player:GetAttribute("Party") then "Tes coéquipiers sont encore dans l'hôtel" else "Partie en cours à l'hôtel"
		end
		pill.Visible = pillMessage ~= nil
		if pillMessage then
			pillText.Text = pillMessage
			pillText.TextColor3 = if urgent then DANGER else TEXT
			pillStroke.Color = if urgent then DANGER else LINE
		end
		-- Haut centre empilé : objectif, puis minuteur, puis messages
		local top = if goalPlate.Visible then 54 else 12
		pill.Position = UDim2.new(0.5, 0, 0, top)
		pill.Size = UDim2.fromOffset(if inRun then 260 else 300, if inRun then 30 else 36)
		pillText.TextSize = if inRun then 16 else 18
		toasts.Position = UDim2.new(0.5, 0, 0, top + (if pill.Visible then 46 else 4))
		hint.Visible = not goalPlate.Visible and not player:GetAttribute("CleaningOpen") and not firstTrip and not inRun and not inGamePlace and not boat and not player:GetAttribute("Party")
		hint.Text = "Navettes à quai : direction l'hôtel   ·   Comptoir : boutique   ·   Marché : ton stand   ·   Bac : nettoyage"

		-- Jauge d'eau
		gauge.Visible = inRun
		if inRun then
			local wy = (ReplicatedStorage:GetAttribute("WaterY") :: number?) or 0
			local base = (ReplicatedStorage:GetAttribute("FloorBaseY") :: number?) or 0
			local h = (ReplicatedStorage:GetAttribute("FloorHeight") :: number?) or 12
			local total = h * floorCount
			local waterFrac = math.clamp((wy - base) / total, 0, 1)
			waterFill.Size = UDim2.fromScale(1, waterFrac)
			local char = player.Character
			local rootPart = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local py = if rootPart then rootPart.Position.Y - 3 else base
			local playerFrac = math.clamp((py - base) / total, 0, 1)
			marker.Position = UDim2.new(0, -4, 1 - playerFrac, 0)
			local close = (py - wy) < h * 0.6
			local alert = close or os.clock() < gaugeAlertUntil
			local pulse = (math.sin(os.clock() * 8) + 1) / 2
			gaugeStroke.Color = if alert then LINE:Lerp(DANGER, pulse) else LINE
			marker.TextColor3 = if close then DANGER else TEXT
		end

		-- Sac et commandes
		bar.Visible = inRun
		barInfo.Visible = inRun
		local touch = Kit.touch()
		lampButton.Visible = inRun and touch
		keyHint.Visible = inRun and not touch
		keyHint.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "Y  lampe   ·   L3  sprint   ·   ↓  signaler" else "F  lampe   ·   Maj  sprint   ·   Q  signaler"

		-- Oxygène
		local o2 = (player:GetAttribute("Oxygen") :: number?) or 0
		local o2Max = (player:GetAttribute("OxygenMax") :: number?) or Tuning.Oxygen.Base
		oxy.Visible = inRun and o2 < o2Max - 0.05
		oxyFill.Size = UDim2.fromScale(math.clamp(o2 / o2Max, 0, 1), 1)
		local danger = o2 <= Tuning.Oxygen.WarningAt
		oxyFill.BackgroundColor3 = if danger then DANGER else WATER
		oxyText.Text = if danger then `REMONTE !  {string.format("%.1f", o2)} s d'air` else `Air  {string.format("%.1f", o2)} s`
		oxyText.TextColor3 = if danger then DANGER else TEXT
	end)
end

return Hud
