--!strict
-- Catalogue et stand, au port.
--   Catalogue : les 5 séries de 4 objets et les objets secrets ; trouvés (avec leurs
--   variantes trouvées), les autres en silhouette « ??? » ; avancement et bonus de série.
--   Mon stand : objets exposés et réserve, pour exposer, ranger ou vendre (vente en deux
--   touches pour éviter les erreurs).
-- Boutons du HUD au port : 📖 Catalogue, 🧽 Nettoyer (quand des trouvailles attendent).
-- Invites des stands : le propriétaire voit « Récupérer la caisse » et « Gérer mon stand »,
-- les visiteurs voient « 👍 J'aime ce stand ».

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local Collection = require(Config:WaitForChild("Collection"))
local Places = require(Config:WaitForChild("Places"))
local Net = require(Shared:WaitForChild("Net"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Cleaning = require(script.Parent:WaitForChild("Cleaning"))

local Catalog = {}

local player = Players.LocalPlayer
local action = Net.get(Net.Names.CollAction)
local isOpen = false

local function coll(): any
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("CollJson") or "{}")
	return if ok and type(data) == "table" then data else {}
end

local function valueOf(e: any): number
	return math.floor((e.b or 0) * Collection.variant(e.v or "normal").value + 0.5)
end

local VARIANT_COLORS = { normal = Color3.fromRGB(200, 200, 206), gold = Color3.fromRGB(255, 205, 70), rainbow = Color3.fromRGB(255, 120, 200) }
local LETTERS = { { "n", "normal" }, { "g", "gold" }, { "r", "rainbow" } }

-- Carte d'un objet du catalogue
local function itemCard(parent: Instance, def: Items.ItemDef, found: string?, order: number, secret: boolean)
	local style = (Items.Rarities :: any)[def.rarity]
	local known = found ~= nil and found ~= ""
	local card = Ui.new("Frame", { Size = UDim2.fromOffset(150, 178), BackgroundColor3 = Ui.CARD, LayoutOrder = order, ZIndex = 33 }, parent)
	Ui.corner(card, 10)
	Ui.stroke(card, if known then style.color else Ui.LINE, if known then 2 else 1, if known then 0 else 0.5)
	local view = Ui.new("Frame", { Position = UDim2.fromOffset(15, 8), Size = UDim2.fromOffset(120, 100), BackgroundTransparency = 1, ZIndex = 34 }, card)
	if known or not secret then
		local best = if known and string.find(found :: string, "r") then "rainbow" elseif known and string.find(found :: string, "g") then "gold" else "normal"
		Ui.viewport(view, def.id, { silhouette = not known, variant = best })
	else
		Ui.text(view, { Size = UDim2.fromScale(1, 1), Text = "?", FontFace = Ui.HEAVY, TextSize = 64, TextColor3 = Color3.fromRGB(60, 62, 72), ZIndex = 35 })
	end
	Ui.text(card, { Position = UDim2.fromOffset(6, 110), Size = UDim2.new(1, -12, 0, 34), TextWrapped = true, FontFace = Ui.BOLD, TextSize = 13, Text = if known then def.name else "???", TextColor3 = if known then Ui.TEXT else Ui.DIM, ZIndex = 34 })
	Ui.text(card, { Position = UDim2.fromOffset(0, 142), Size = UDim2.new(1, 0, 0, 14), TextSize = 12, FontFace = Ui.BOLD, Text = if known or not secret then style.label else "Objet secret", TextColor3 = if known then style.color else Ui.DIM, ZIndex = 34 })
	-- Variantes trouvées : trois pastilles
	for k, pair in LETTERS do
		local has = known and string.find(found :: string, pair[1], 1, true) ~= nil
		local dot = Ui.new("Frame", { Position = UDim2.new(0.5, -33 + (k - 1) * 24, 0, 160), Size = UDim2.fromOffset(18, 10), BackgroundColor3 = VARIANT_COLORS[pair[2]], BackgroundTransparency = if has then 0 else 0.85, ZIndex = 34 }, card)
		Ui.corner(dot, 5)
	end
end

local function catalogTab(page: ScrollingFrame)
	local data = coll()
	local catalog = data.catalog or {}
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local foundCount = 0
	for _, def in Items.List do
		if catalog[def.id] and catalog[def.id] ~= "" then
			foundCount += 1
		end
	end
	Ui.text(page, { Size = UDim2.new(1, 0, 0, 24), FontFace = Ui.BOLD, TextSize = 16, TextColor3 = Ui.DIM, Text = `{foundCount} / {#Items.List} objets trouvés · une trouvaille reste au catalogue même vendue`, LayoutOrder = nextOrder(), ZIndex = 33 })
	local function section(title: string, count: number, totalN: number, bonusText: string?, done: boolean)
		local head = Ui.new("Frame", { Size = UDim2.new(1, -10, 0, 40), BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 33 }, page)
		Ui.text(head, { Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Ui.HEAVY, TextSize = 20, Text = `{title}   {count}/{totalN}`, TextColor3 = if done then Ui.GOOD else Ui.ACCENT, ZIndex = 34 })
		if bonusText then
			Ui.text(head, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = true, TextSize = 14, FontFace = Ui.BOLD, Text = if done then `✓ BONUS ACTIF : {bonusText}` else `Bonus : {bonusText}`, TextColor3 = if done then Ui.GOOD else Ui.DIM, ZIndex = 34 })
		end
		local row = Ui.new("Frame", { Size = UDim2.new(1, -10, 0, 182), BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 33 }, page)
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, row)
		return row
	end
	for _, s in Items.Series do
		local list = Items.inSeries(s.id)
		local n = 0
		for _, def in list do
			if catalog[def.id] and catalog[def.id] ~= "" then
				n += 1
			end
		end
		local bonus = (Collection.SeriesBonus :: any)[s.id]
		local row = section(`{s.icon}  {s.name}`, n, #list, bonus and bonus.text, n == #list)
		for k, def in list do
			itemCard(row, def, catalog[def.id], k, false)
		end
	end
	local secrets = {}
	for _, def in Items.List do
		if not def.series then
			table.insert(secrets, def)
		end
	end
	local n = 0
	for _, def in secrets do
		if catalog[def.id] and catalog[def.id] ~= "" then
			n += 1
		end
	end
	local row = section("🤫  Objets secrets", n, #secrets, nil, n == #secrets)
	for k, def in secrets do
		itemCard(row, def, catalog[def.id], k, true)
	end
end

-- Carte d'un objet possédé, avec deux actions
local function ownedCard(parent: Instance, e: any, order: number, actions: { { string } }, where: string, index: number)
	local def = Items.get(e.id)
	if not def then
		return
	end
	local style = (Items.Rarities :: any)[def.rarity]
	local card = Ui.new("Frame", { Size = UDim2.fromOffset(150, 196), BackgroundColor3 = Ui.CARD, LayoutOrder = order, ZIndex = 33 }, parent)
	Ui.corner(card, 10)
	Ui.stroke(card, if e.v == "gold" then VARIANT_COLORS.gold elseif e.v == "rainbow" then VARIANT_COLORS.rainbow else style.color, 2, 0)
	local view = Ui.new("Frame", { Position = UDim2.fromOffset(20, 6), Size = UDim2.fromOffset(110, 80), BackgroundTransparency = 1, ZIndex = 34 }, card)
	Ui.viewport(view, e.id, { variant = e.v })
	local variantLabel = if e.v ~= "normal" then ` · {Collection.variant(e.v).label}` else ""
	Ui.text(card, { Position = UDim2.fromOffset(6, 86), Size = UDim2.new(1, -12, 0, 30), TextWrapped = true, FontFace = Ui.BOLD, TextSize = 12, Text = def.name, ZIndex = 34 })
	Ui.text(card, { Position = UDim2.fromOffset(0, 116), Size = UDim2.new(1, 0, 0, 14), TextSize = 12, FontFace = Ui.BOLD, TextColor3 = style.color, Text = style.label .. variantLabel, ZIndex = 34 })
	local rate = ((Collection.Income :: any)[def.rarity] or 0) * Collection.variant(e.v).income * Collection.IncomeScale
	Ui.text(card, { Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 14), TextSize = 12, TextColor3 = Ui.DIM, Text = `{Ui.fmt(valueOf(e))} cr · +{math.floor(rate * 100 + 0.5) / 100} cr/min exposé`, ZIndex = 34 })
	for k, a in actions do
		local op, label = a[1], a[2]
		local color = if op == "sell" then Color3.fromRGB(40, 150, 80) elseif op == "stand" then Ui.BLUE else Color3.fromRGB(110, 84, 50)
		local b = Ui.button(card, label, color, { Position = UDim2.new(if k == 1 then 0 else 0.5, 6, 0, 152), Size = UDim2.new(0.5, -9, 0, 36), TextSize = 13, ZIndex = 35 })
		local armed = false
		b.Activated:Connect(function()
			if op == "sell" and not armed then
				armed = true
				b.Text = `Sûr ?\n+{Ui.fmt(valueOf(e))} cr`
				b.BackgroundColor3 = Color3.fromRGB(190, 120, 30)
				task.delay(2.5, function()
					if b.Parent then
						armed = false
						b.Text = label
						b.BackgroundColor3 = color
					end
				end)
				return
			end
			action:FireServer({ op = op, where = where, index = index })
		end)
	end
end

local function standTab(page: ScrollingFrame)
	local data = coll()
	local slots = (player:GetAttribute("StandSlots") :: number?) or Collection.StandBase
	local stand = data.stand or {}
	local reserve = data.reserve or {}
	local rate = (player:GetAttribute("StandRate") :: number?) or 0
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	Ui.text(page, { Size = UDim2.new(1, 0, 0, 24), FontFace = Ui.BOLD, TextSize = 16, TextColor3 = Ui.GOOD, Text = `Stand N° {player:GetAttribute("Display") or "?"}  ·  +{rate} cr/min  ·  Caisse : {player:GetAttribute("Till") or 0} cr (touche la caisse du stand pour la vider)`, LayoutOrder = nextOrder(), ZIndex = 33 })
	local function grid(title: string): Frame
		Ui.text(page, { Size = UDim2.new(1, -10, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Ui.HEAVY, TextSize = 20, TextColor3 = Ui.ACCENT, Text = title, LayoutOrder = nextOrder(), ZIndex = 33 })
		local g = Ui.new("Frame", { Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 33 }, page)
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(150, 196), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }, g)
		return g
	end
	local g1 = grid(`EXPOSÉS  {#stand}/{slots}`)
	table.sort(stand, function(a, b)
		return (a.s or 0) < (b.s or 0)
	end)
	for k, e in stand do
		ownedCard(g1, e, k, { { "reserve", "Ranger" }, { "sell", "Vendre" } }, "stand", e.s or 0)
	end
	for k = #stand + 1, slots do
		local empty = Ui.new("Frame", { BackgroundColor3 = Ui.CARD, BackgroundTransparency = 0.5, LayoutOrder = 100 + k, ZIndex = 33 }, g1)
		Ui.corner(empty, 10)
		Ui.stroke(empty, Ui.LINE, 1, 0.5)
		Ui.text(empty, { Size = UDim2.fromScale(1, 1), TextWrapped = true, TextSize = 14, TextColor3 = Ui.DIM, Text = "Emplacement libre\nExpose un objet de ta réserve", ZIndex = 34 })
	end
	if slots < 20 then
		local more = Ui.new("Frame", { BackgroundColor3 = Ui.CARD, BackgroundTransparency = 0.6, LayoutOrder = 999, ZIndex = 33 }, g1)
		Ui.corner(more, 10)
		Ui.text(more, { Size = UDim2.fromScale(1, 1), TextWrapped = true, TextSize = 14, TextColor3 = Ui.ACCENT, Text = "🔒\nPlus d'emplacements :\nComptoir de Récup", ZIndex = 34 })
	end
	local g2 = grid(`RÉSERVE  {#reserve}/{Collection.ReserveSize}`)
	for k, e in reserve do
		ownedCard(g2, e, k, { { "stand", "Exposer" }, { "sell", "Vendre" } }, "reserve", k)
	end
	if #reserve == 0 then
		Ui.text(g2, { TextSize = 14, TextColor3 = Ui.DIM, Text = "Réserve vide", ZIndex = 34 })
	end
end

local function open(tab: string)
	if isOpen then
		return
	end
	isOpen = true
	Ui.waitTemplates(5)
	local gui, canvas = Ui.screen("Catalog", 25)
	local o = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 30 }, gui)
	Ui.window(gui) -- souris libre, caméra et personnage figés tant que la fenêtre est ouverte
	TweenService:Create(o, TweenInfo.new(0.25), { BackgroundTransparency = 0.35 }):Play()
	canvas.Parent = o
	local p = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -60, 1, -50), BackgroundColor3 = Ui.PANEL, BackgroundTransparency = 0.04, ZIndex = 31 }, canvas)
	Ui.new("UISizeConstraint", { MaxSize = Vector2.new(900, 760) }, p)
	Ui.corner(p, 14)
	Ui.stroke(p, Ui.LINE, 1, 0.1)
	local tabs = Ui.new("Frame", { Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 44), BackgroundTransparency = 1, ZIndex = 32 }, p)
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }, tabs)
	local page = Ui.new("ScrollingFrame", {
		Position = UDim2.fromOffset(20, 68),
		Size = UDim2.new(1, -40, 1, -138),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Ui.LINE,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 32,
	}, p)
	local current = tab
	local buttons: { [string]: TextButton } = {}
	local function render()
		for _, ch in page:GetChildren() do
			if not ch:IsA("UIListLayout") then
				ch:Destroy()
			end
		end
		if not page:FindFirstChildOfClass("UIListLayout") then
			Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)
		end
		for name, b in buttons do
			b.BackgroundColor3 = if name == current then Color3.fromRGB(200, 150, 60) else Ui.GREY
		end
		if current == "catalog" then
			catalogTab(page)
		else
			standTab(page)
		end
	end
	for _, t in { { "catalog", "📖  CATALOGUE" }, { "stand", "🏪  MON STAND" } } do
		local b = Ui.button(tabs, t[2], Ui.GREY, { Size = UDim2.fromOffset(200, 44), FontFace = Ui.HEAVY, TextSize = 17, ZIndex = 33 })
		buttons[t[1]] = b
		b.Activated:Connect(function()
			current = t[1]
			render()
		end)
	end
	render()
	local conn = player:GetAttributeChangedSignal("CollJson"):Connect(function()
		if current == "stand" then
			render()
		end
	end)
	Ui.button(p, "Fermer", Ui.GREY, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(200, 44), ZIndex = 33 }).Activated:Connect(function()
		conn:Disconnect()
		gui:Destroy()
		isOpen = false
	end)
end

function Catalog.open(tab: string?)
	open(tab or "catalog")
end

-- Invites des stands selon le propriétaire (affichage local)
local function bindStandPrompts()
	local function update(prompt: Instance)
		if not prompt:IsA("ProximityPrompt") then
			return
		end
		local standModel = prompt:FindFirstAncestorOfClass("Model")
		while standModel and not standModel:HasTag("Stand") do
			standModel = standModel:FindFirstAncestorOfClass("Model")
		end
		if not standModel then
			return
		end
		local owner = standModel:GetAttribute("OwnerId")
		local mine = owner == player.UserId
		prompt.Enabled = if prompt:HasTag("OwnerPrompt") then mine else (owner ~= nil and not mine)
	end
	local function watch(prompt: Instance)
		update(prompt)
		local m = prompt:FindFirstAncestorOfClass("Model")
		while m and not m:HasTag("Stand") do
			m = m:FindFirstAncestorOfClass("Model")
		end
		if m then
			m:GetAttributeChangedSignal("OwnerId"):Connect(function()
				update(prompt)
			end)
		end
	end
	for _, tag in { "OwnerPrompt", "VisitorPrompt" } do
		for _, prompt in CollectionService:GetTagged(tag) do
			watch(prompt)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
	end
end

function Catalog.start()
	if Places.role() == "game" then
		return
	end
	bindStandPrompts()
	Net.get(Net.Names.CollEvent).OnClientEvent:Connect(function(data)
		if typeof(data) == "table" and data.type == "open" and data.screen == "stand" then
			open("stand")
		end
	end)
	-- Boutons du HUD, au port seulement
	local gui, canvas = Ui.screen("CollectionHud", 5)
	local bookBtn = Ui.button(canvas, "📖 Catalogue", Color3.fromRGB(30, 32, 40), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 58), Size = UDim2.fromOffset(150, 40), TextSize = 16, BackgroundTransparency = 0.3 })
	bookBtn.Activated:Connect(function()
		open("catalog")
	end)
	local cleanBtn = Ui.button(canvas, "", Color3.fromRGB(40, 120, 180), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 104), Size = UDim2.fromOffset(210, 46), TextSize = 17, FontFace = Ui.HEAVY })
	local pulse = Ui.new("UIScale", {}, cleanBtn)
	cleanBtn.Activated:Connect(function()
		Cleaning.open(nil)
	end)
	local function refresh()
		local atPort = player:GetAttribute("Status") ~= "active"
		local n = (player:GetAttribute("PendingCount") :: number?) or 0
		bookBtn.Visible = atPort
		cleanBtn.Visible = atPort and n > 0
		cleanBtn.Text = `🧽 Nettoyer ({n})`
	end
	for _, attr in { "Status", "PendingCount" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	refresh()
	task.spawn(function()
		while gui.Parent do
			pulse.Scale = 1 + (math.sin(os.clock() * 4) + 1) * 0.03
			task.wait()
		end
	end)
end

return Catalog
