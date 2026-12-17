-- Construit le kit d'interface dans Studio (ReplicatedStorage.UiKit_Build), à exporter ensuite
-- en assets/replicated/UiKit.rbxm. Exécuté une fois dans Studio (mode édition) ; le résultat
-- se retouche ensuite dans l'éditeur d'interface de Studio, puis se réexporte.
local RS = game:GetService("ReplicatedStorage")
local old = RS:FindFirstChild("UiKit_Build")
if old then old:Destroy() end

local IMG = {
	panel = "rbxassetid://105088657091471",
	button = "rbxassetid://73434333826320",
	frame = "rbxassetid://86170293422419",
	tile = "rbxassetid://107355237473114",
	pill = "rbxassetid://138363022002960",
}
local LAGOON = Color3.fromRGB(38, 150, 196)
local DEEP = Color3.fromRGB(22, 96, 138)
local ORANGE = Color3.fromRGB(255, 124, 30)
local WOOD = Color3.fromRGB(228, 186, 130)
local INK = Color3.fromRGB(16, 38, 58)
local FONT = Font.fromEnum(Enum.Font.FredokaOne)

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do i[k] = v end
	if parent then i.Parent = parent end
	return i
end
local function label(parent, props)
	local l = new("TextLabel", { BackgroundTransparency = 1, FontFace = FONT, TextColor3 = Color3.new(1, 1, 1), TextSize = 20, TextStrokeTransparency = 1 }, parent)
	new("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Transparency = 0.1 }, l)
	for k, v in props do l[k] = v end
	return l
end
local function slice(parent, name, image, rect, scale, color, props)
	local i = new("ImageLabel", { Name = name, BackgroundTransparency = 1, Image = image, ScaleType = Enum.ScaleType.Slice, SliceCenter = rect, SliceScale = scale, ImageColor3 = color, Size = UDim2.fromScale(1, 1) }, parent)
	for k, v in props or {} do i[k] = v end
	return i
end
local PANEL_RECT, BUTTON_RECT = Rect.new(40, 40, 88, 88), Rect.new(32, 30, 64, 62)
local FRAME_RECT, TILE_RECT, PILL_RECT = Rect.new(44, 44, 84, 84), Rect.new(30, 30, 66, 64), Rect.new(31, 31, 33, 33)

local kit = new("Folder", { Name = "UiKit_Build" })
kit:SetAttribute("Lagoon", LAGOON); kit:SetAttribute("Deep", DEEP); kit:SetAttribute("Orange", ORANGE)
kit:SetAttribute("Wood", WOOD); kit:SetAttribute("Ink", INK)

-- Bouton d'action : bloc orange en relief, texte blanc cerné
local function button(parent, name, text, color, size)
	local b = new("ImageButton", { Name = name, BackgroundTransparency = 1, Image = IMG.button, ScaleType = Enum.ScaleType.Slice, SliceCenter = BUTTON_RECT, SliceScale = 0.5, ImageColor3 = color, Size = size, AutoButtonColor = true }, parent)
	label(b, { Name = "Label", Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 2), Text = text, TextScaled = true, TextWrapped = true })
	new("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 10 }, b.Label)
	return b
end
button(kit, "Button", "BOUTON", ORANGE, UDim2.fromOffset(220, 64))

-- Panneau : fond lagon en relief et cadre en bois clair
local panel = new("Frame", { Name = "Panel", BackgroundTransparency = 1, Size = UDim2.fromOffset(500, 400) }, kit)
slice(panel, "Back", IMG.panel, PANEL_RECT, 0.55, LAGOON, { ZIndex = 1 })
slice(panel, "Wood", IMG.frame, FRAME_RECT, 0.45, WOOD, { ZIndex = 2 })

-- Pastille (cadenas, fermer, compteurs)
local pill = new("ImageButton", { Name = "Pill", BackgroundTransparency = 1, Image = IMG.pill, ScaleType = Enum.ScaleType.Slice, SliceCenter = PILL_RECT, SliceScale = 0.8, ImageColor3 = ORANGE, Size = UDim2.fromOffset(56, 56) }, kit)
label(pill, { Name = "Label", Size = UDim2.new(1, 0, 1, -6), Text = "X", TextScaled = true })
new("UITextSizeConstraint", { MaxTextSize = 30 }, pill.Label)

-- Carte d'objet (catalogue, réserve, stand) : cadre de la couleur de la rareté, objet en 3D
local card = new("ImageButton", { Name = "ItemCard", BackgroundTransparency = 1, Image = IMG.tile, ScaleType = Enum.ScaleType.Slice, SliceCenter = TILE_RECT, SliceScale = 0.55, ImageColor3 = Color3.fromRGB(190, 190, 196), Size = UDim2.fromOffset(150, 178), AutoButtonColor = false }, kit)
new("Frame", { Name = "View", BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 10), Size = UDim2.new(1, -24, 1, -78) }, card)
label(card, { Name = "Title", Position = UDim2.new(0, 10, 1, -68), Size = UDim2.new(1, -20, 0, 30), Text = "Nom de l'objet", TextScaled = true, TextWrapped = true })
new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 9 }, card.Title)
label(card, { Name = "Value", Position = UDim2.new(0, 10, 1, -38), Size = UDim2.new(1, -20, 0, 24), Text = "+1.2 / min", TextScaled = true, TextColor3 = Color3.fromRGB(255, 226, 120) })
new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 9 }, card.Value)
local lock = slice(card, "Lock", IMG.pill, PILL_RECT, 0.5, ORANGE, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(34, 34), ZIndex = 3, Visible = false })
label(lock, { Name = "Icon", Size = UDim2.fromScale(1, 1), Text = "🔒", TextSize = 18, ZIndex = 4 })
local badge = slice(card, "Badge", IMG.pill, PILL_RECT, 0.4, ORANGE, { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(64, 24), ZIndex = 3, Visible = false })
label(badge, { Name = "Label", Size = UDim2.new(1, -8, 1, -4), Position = UDim2.fromOffset(4, 0), Text = "STAND", TextScaled = true, ZIndex = 4 })
-- Anneau de sélection : cadre arrondi à part (un UICorner sur l'image 9-slice en abîme les coins)
local ring = new("Frame", { Name = "SelectRing", BackgroundTransparency = 1, Position = UDim2.fromOffset(-3, -3), Size = UDim2.new(1, 6, 1, 6), Visible = false, ZIndex = 9 }, card)
new("UICorner", { CornerRadius = UDim.new(0, 18) }, ring)
new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4 }, ring)

-- Case d'objet en partie (sac) et case de la ceinture : même famille, plus sombre
local slot = new("ImageLabel", { Name = "BagSlot", BackgroundTransparency = 1, Image = IMG.tile, ScaleType = Enum.ScaleType.Slice, SliceCenter = TILE_RECT, SliceScale = 0.45, ImageColor3 = Color3.fromRGB(120, 124, 134), ImageTransparency = 0.12, Size = UDim2.fromOffset(68, 68) }, kit)
new("Frame", { Name = "View", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 1, -18) }, slot)
label(slot, { Name = "Value", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -8, 0, 17), Text = "", TextScaled = true, TextColor3 = Color3.fromRGB(255, 226, 120), ZIndex = 3 })
new("UITextSizeConstraint", { MaxTextSize = 15 }, slot.Value)
label(slot, { Name = "Key", Position = UDim2.fromOffset(7, 4), Size = UDim2.fromOffset(18, 16), Text = "", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(210, 214, 224), ZIndex = 3 })

---------------------------------------------------------------------------
-- Fenêtre du port : Collection, Réserve, Stand
---------------------------------------------------------------------------
local win = new("Frame", { Name = "PortWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -24, 1, -20), BackgroundTransparency = 1 }, kit)
new("UISizeConstraint", { MaxSize = Vector2.new(1100, 760) }, win)
slice(win, "Back", IMG.panel, PANEL_RECT, 0.6, LAGOON, { ZIndex = 1 })
slice(win, "Wood", IMG.frame, FRAME_RECT, 0.5, WOOD, { ZIndex = 5 })
label(win, { Name = "Title", Position = UDim2.fromOffset(34, 22), Size = UDim2.new(0.5, 0, 0, 44), Text = "MA COLLECTION", TextSize = 38, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
local close = pill:Clone(); close.Name = "Close"; close.AnchorPoint = Vector2.new(1, 0); close.Position = UDim2.new(1, -22, 0, 18); close.Size = UDim2.fromOffset(60, 60); close.ImageColor3 = Color3.fromRGB(232, 70, 60); close.ZIndex = 7; close.Label.ZIndex = 8; close.Parent = win

local tabs = new("Frame", { Name = "Tabs", Position = UDim2.fromOffset(30, 76), Size = UDim2.new(1, -60, 0, 62), BackgroundTransparency = 1, ZIndex = 6 }, win)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, tabs)
for i, t in { { "Collection", "📖 COLLECTION" }, { "Reserve", "📦 RÉSERVE" }, { "Stand", "🏪 STAND" } } do
	local b = button(tabs, t[1], t[2], if i == 1 then ORANGE else DEEP, UDim2.fromOffset(210, 60))
	b.LayoutOrder = i
	b.ZIndex = 6
	b.Label.ZIndex = 7
	b.Label.UITextSizeConstraint.MaxTextSize = 22 -- même taille de texte sur les trois onglets
end

local body = new("Frame", { Name = "Body", Position = UDim2.fromOffset(30, 146), Size = UDim2.new(1, -60, 1, -250), BackgroundTransparency = 1, ZIndex = 6 }, win)
local gridBack = slice(body, "GridBack", IMG.panel, PANEL_RECT, 0.4, DEEP, { Size = UDim2.new(1, -330, 1, 0), ZIndex = 6 })
local grid = new("ScrollingFrame", { Name = "Grid", Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = WOOD, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 7 }, gridBack)
new("UIGridLayout", { CellSize = UDim2.fromOffset(150, 178), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }, grid)

-- Détail : l'objet en 3D prend la place libre, le reste est calé en bas (s'adapte au téléphone)
local detail = slice(body, "Detail", IMG.panel, PANEL_RECT, 0.4, DEEP, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 316, 1, 0), ZIndex = 6 })
local stage = slice(detail, "Stage", IMG.tile, TILE_RECT, 0.55, Color3.fromRGB(190, 190, 196), { Position = UDim2.fromOffset(16, 14), Size = UDim2.new(1, -32, 1, -344), ZIndex = 7 })
new("Frame", { Name = "View", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 1, -26), ZIndex = 8 }, stage)
label(detail, { Name = "ItemName", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -280), Size = UDim2.new(1, -32, 0, 46), Text = "Choisis un objet", TextScaled = true, TextWrapped = true, ZIndex = 7 })
new("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 12 }, detail.ItemName)
local rar = slice(detail, "Rarity", IMG.pill, PILL_RECT, 0.4, Color3.fromRGB(190, 190, 196), { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -246), Size = UDim2.fromOffset(170, 30), ZIndex = 7 })
label(rar, { Name = "Label", Size = UDim2.new(1, -10, 1, -4), Position = UDim2.fromOffset(5, 0), Text = "COMMUN", TextScaled = true, ZIndex = 8 })
label(detail, { Name = "Info", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -186), Size = UDim2.new(1, -32, 0, 56), Text = "Variante : Normale\nValeur : 0 cr", TextSize = 18, TextWrapped = true, TextColor3 = Color3.fromRGB(220, 236, 246), ZIndex = 7 })
label(detail, { Name = "Rate", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -152), Size = UDim2.new(1, -32, 0, 30), Text = "+0 / min au stand", TextScaled = true, TextColor3 = Color3.fromRGB(255, 226, 120), ZIndex = 7 })
new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 10 }, detail.Rate)
local actions = new("Frame", { Name = "Actions", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -28, 0, 132), BackgroundTransparency = 1, ZIndex = 7 }, detail)
local expose = button(actions, "Expose", "EXPOSER", ORANGE, UDim2.new(1, -70, 0, 60)); expose.ZIndex = 7; expose.Label.ZIndex = 8
local lockBtn = pill:Clone(); lockBtn.Name = "Lock"; lockBtn.AnchorPoint = Vector2.new(1, 0); lockBtn.Position = UDim2.fromScale(1, 0); lockBtn.Size = UDim2.fromOffset(60, 60); lockBtn.ImageColor3 = DEEP; lockBtn.Label.Text = "🔓"; lockBtn.ZIndex = 7; lockBtn.Label.ZIndex = 8; lockBtn.Parent = actions
local sell = button(actions, "Sell", "VENDRE", Color3.fromRGB(64, 182, 92), UDim2.new(1, 0, 0, 60)); sell.Position = UDim2.fromOffset(0, 70); sell.ZIndex = 7; sell.Label.ZIndex = 8

local foot = new("Frame", { Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 30, 1, -22), Size = UDim2.new(1, -60, 0, 74), BackgroundTransparency = 1, ZIndex = 6 }, win)
local incomeBack = slice(foot, "IncomeBack", IMG.panel, PANEL_RECT, 0.4, DEEP, { Size = UDim2.new(1, -330, 1, 0), ZIndex = 6 })
label(incomeBack, { Name = "Income", Position = UDim2.fromOffset(18, 4), Size = UDim2.new(1, -36, 0, 40), Text = "Revenu du stand : 0 / min", TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 226, 120), ZIndex = 7 })
new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 12 }, incomeBack.Income)
label(incomeBack, { Name = "Till", Position = UDim2.fromOffset(18, 44), Size = UDim2.new(1, -36, 0, 22), Text = "Caisse : 0 cr · touche la caisse de ton stand pour la vider", TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(205, 228, 240), ZIndex = 7 })
new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 9 }, incomeBack.Till)
local best = button(foot, "Best", "⭐ EXPOSER LE MEILLEUR", ORANGE, UDim2.new(0, 316, 1, 0)); best.AnchorPoint = Vector2.new(1, 0); best.Position = UDim2.fromScale(1, 0); best.ZIndex = 6; best.Label.ZIndex = 7

-- Bouton du HUD au port (gros boutons à gauche)
local hudBtn = button(kit, "HudButton", "📖 COLLECTION", ORANGE, UDim2.fromOffset(200, 64))

kit.Parent = RS
local n = 0
for _ in kit:GetDescendants() do n += 1 end
return n
