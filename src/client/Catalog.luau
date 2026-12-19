--!strict
-- Collection, réserve et stand, au port : une seule fenêtre à onglets (modèle PortWindow du
-- kit d'interface construit dans Studio, assets/replicated/UiKit.rbxm).
--   Collection : les 5 séries de 4 objets et les objets secrets ; trouvés en couleur de leur
--   rareté, les autres en silhouette « ??? ».
--   Réserve et Stand : les objets possédés ; panneau de détail à droite (nom, rareté,
--   variante, revenu par minute) avec Exposer ou Ranger, Vendre (en deux touches) et un
--   cadenas qui protège l'objet de toute vente, y compris la vente auto des doublons.
--   « Exposer le meilleur » remplit le stand avec les objets qui rapportent le plus.
--   Pied de fenêtre : revenu du stand par minute et caisse.
-- Gros boutons du HUD au port, à gauche : Collection, Stand, Boutique, Nettoyer.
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
local Kit = require(script.Parent:WaitForChild("Kit"))
local Cleaning = require(script.Parent:WaitForChild("Cleaning"))
local Hud = require(script.Parent:WaitForChild("Hud"))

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

local function rateOf(id: string, v: string?): number
	local def = Items.get(id)
	if not def then
		return 0
	end
	return ((Collection.Income :: any)[def.rarity] or 0) * Collection.variant(v or "normal").income * Collection.IncomeScale
end

-- 1.5 -> « 1,5 » ; 3.0 -> « 3 »
local function num(n: number): string
	local r = math.floor(n * 100 + 0.5) / 100
	if r == math.floor(r) then
		return Ui.fmt(r)
	end
	return (string.gsub(string.format("%.2f", r), "%.", ","))
end

local VARIANT_COLORS = { gold = Color3.fromRGB(255, 205, 70), rainbow = Color3.fromRGB(255, 120, 200) }
local VARIANT_BADGE = { gold = "DORÉE", rainbow = "ARC-EN-CIEL" }
local UNKNOWN_TILE = Color3.fromRGB(78, 88, 104)

type Selection = { where: string, id: string, v: string?, b: number?, key: any }

local function open(tab: string)
	if isOpen then
		return
	end
	isOpen = true
	Ui.waitTemplates(5)
	local gui, canvas, scale = Kit.screen("Catalog", 25)
	local dim = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 0 }, gui)
	canvas.ZIndex = 1
	Ui.window(gui) -- souris libre, caméra et personnage figés tant que la fenêtre est ouverte
	TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 0.4 }):Play()

	local win = Kit.clone("PortWindow")
	win.Parent = canvas
	local pop = Ui.new("UIScale", { Scale = 0.85 }, win)
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local body = win.Body
	local grid: ScrollingFrame = body.GridBack.Grid
	local detail = body.Detail
	local actions = detail.Actions
	local footer = win.Footer

	-- Petit écran (téléphone en paysage) : titre masqué, onglets en haut, détail resserré
	local function layout()
		local h = gui.AbsoluteSize.Y / scale.Scale
		local compact = Kit.touch() or h < 700
		win.Title.Visible = not compact
		win.Tabs.Position = UDim2.fromOffset(30, if compact then 18 else 76)
		body.Position = UDim2.fromOffset(30, if compact then 86 else 146)
		body.Size = UDim2.new(1, -60, 1, if compact then -190 else -250)
		-- Détail resserré : boutons moins hauts, textes rapprochés, l'objet en 3D garde ~85 px
		detail.Info.Visible = not compact
		actions.Size = UDim2.new(1, -28, 0, if compact then 108 else 132)
		actions.Position = UDim2.new(0.5, 0, 1, if compact then -10 else -14)
		actions.Expose.Size = UDim2.new(1, if compact then -58 else -70, 0, if compact then 50 else 60)
		actions.Lock.Size = UDim2.fromOffset(if compact then 50 else 60, if compact then 50 else 60)
		actions.Sell.Size = UDim2.new(1, 0, 0, if compact then 50 else 60)
		actions.Sell.Position = UDim2.fromOffset(0, if compact then 58 else 70)
		detail.Rate.Position = UDim2.new(0, 16, 1, if compact then -122 else -152)
		detail.Rate.Size = UDim2.new(1, -32, 0, if compact then 24 else 30)
		detail.Rarity.Position = UDim2.new(0.5, 0, 1, if compact then -150 else -246)
		detail.Rarity.Size = UDim2.fromOffset(170, if compact then 26 else 30)
		detail.ItemName.Position = UDim2.new(0, 16, 1, if compact then -178 else -280)
		detail.ItemName.Size = UDim2.new(1, -32, 0, if compact then 30 else 46)
		detail.Stage.Size = UDim2.new(1, -32, 1, if compact then -226 else -344)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

	-- Texte affiché quand rien n'est sélectionné, à la place des actions
	local hint = Kit.label(detail, {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -32, 0, 132),
		TextWrapped = true,
		TextScaled = true,
		TextColor3 = Kit.SOFT,
		ZIndex = 7,
		Text = "",
	})
	Ui.new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 10 }, hint)

	local current = tab
	local selection: Selection? = nil
	local armed = false
	local cards: { [any]: any } = {}

	local function clearGrid()
		for _, ch in grid:GetChildren() do
			if not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then
				ch:Destroy()
			end
		end
		table.clear(cards)
	end

	-- Carte d'objet : couleur de la rareté, objet en 3D, revenu par minute
	local function card(order: number, id: string?, opts: { known: boolean, variant: string?, locked: boolean?, title: string?, value: string?, secret: boolean? }): any
		local c = Kit.clone("ItemCard")
		c.LayoutOrder = order
		c.Parent = grid
		local def = id and Items.get(id)
		local style = def and (Items.Rarities :: any)[def.rarity]
		c.ImageColor3 = if opts.known and style then style.color else UNKNOWN_TILE
		if def and (opts.known or not opts.secret) then
			Ui.viewport(c.View, def.id, { silhouette = not opts.known, variant = opts.variant })
		elseif def then
			Kit.label(c.View, { Size = UDim2.fromScale(1, 1), Text = "?", TextSize = 64, TextColor3 = Color3.fromRGB(40, 46, 58) })
		end
		c.Title.Text = opts.title or (if opts.known and def then def.name else "???")
		c.Value.Text = opts.value or ""
		c.Lock.Visible = opts.locked == true
		local badge = opts.variant and VARIANT_BADGE[opts.variant]
		c.Badge.Visible = badge ~= nil
		if badge then
			c.Badge.Label.Text = badge
			c.Badge.ImageColor3 = VARIANT_COLORS[opts.variant :: string]
			c.Badge.Size = UDim2.fromOffset(if opts.variant == "rainbow" then 104 else 70, 24)
		end
		return c
	end

	local render: () -> ()

	local function send(op: string, where: string?, index: any?)
		action:FireServer({ op = op, where = where, index = index })
	end

	-- Panneau de détail
	local function showDetail()
		local view = detail.Stage.View
		for _, ch in view:GetChildren() do
			ch:Destroy()
		end
		armed = false
		for _, c in cards do
			c.SelectRing.Visible = false
		end
		local sel = selection
		if not sel then
			detail.Stage.ImageColor3 = UNKNOWN_TILE
			detail.ItemName.Text = if current == "catalog" then "Choisis un objet" else "Choisis un objet à gérer"
			detail.Rarity.Visible = false
			detail.Info.Text = ""
			detail.Rate.Text = ""
			actions.Visible = false
			hint.Visible = true
			hint.Text = if current == "catalog" then "Chaque trouvaille reste dans ta collection, même vendue. Complète une série pour gagner son bonus !"
				elseif current == "reserve" then "Touche un objet pour l'exposer, le vendre ou le protéger avec le cadenas."
				else "Les objets exposés rapportent des crédits chaque minute, même quand tu es en expédition."
			return
		end
		local c = cards[sel.key]
		if c then
			c.SelectRing.Visible = true
		end
		local def = Items.get(sel.id)
		if not def then
			return
		end
		local style = (Items.Rarities :: any)[def.rarity]
		local data = coll()
		local known = sel.where ~= "catalog" or ((data.catalog or {})[def.id] or "") ~= ""
		detail.Stage.ImageColor3 = if known then style.color else UNKNOWN_TILE
		if known or def.series then
			Ui.viewport(view, def.id, { variant = sel.v, silhouette = not known, spin = known })
		end
		detail.ItemName.Text = if known then def.name else "???"
		detail.Rarity.Visible = true
		detail.Rarity.ImageColor3 = style.color
		detail.Rarity.Label.Text = Ui.upper(style.label)
		local variant = Collection.variant(sel.v or "normal")
		detail.Rate.Text = `+{num(rateOf(def.id, sel.v))} / min au stand`
		if sel.where == "catalog" then
			actions.Visible = false
			hint.Visible = true
			local found = (data.catalog or {})[def.id] or ""
			local series = nil
			for _, s in Items.Series do
				if s.id == def.series then
					series = s
				end
			end
			local marks = {}
			for _, pair in { { "n", "Normale" }, { "g", "Dorée" }, { "r", "Arc-en-ciel" } } do
				table.insert(marks, (if string.find(found, pair[1], 1, true) then "✔ " else "✖ ") .. pair[2])
			end
			detail.Info.Text = if known then table.concat(marks, "   ") else "Pas encore trouvé"
			if series then
				local bonus = (Collection.SeriesBonus :: any)[series.id]
				local n = 0
				for _, d in Items.inSeries(series.id) do
					if ((data.catalog or {})[d.id] or "") ~= "" then
						n += 1
					end
				end
				hint.Text = `{series.icon} {series.name} : {n}/4\nBonus : {bonus and bonus.text or "?"}`
			else
				hint.Text = "🤫 Objet secret : il se cache quelque part dans l'hôtel."
			end
			return
		end
		-- Objet possédé : actions
		actions.Visible = true
		hint.Visible = false
		local list = if sel.where == "stand" then data.stand or {} else data.reserve or {}
		local entry = nil
		for i, e in list do
			if (sel.where == "stand" and e.s == sel.key[2]) or (sel.where == "reserve" and i == sel.key[2]) then
				entry = e
			end
		end
		if not entry then
			return
		end
		detail.Info.Text = `Variante : {variant.label}\nValeur : {Ui.fmt(valueOf(entry))} cr`
		local locked = entry.l == true
		local slots = (player:GetAttribute("StandSlots") :: number?) or Collection.StandBase
		local standFull = #(data.stand or {}) >= slots
		local reserveFull = #(data.reserve or {}) >= Collection.ReserveSize
		if sel.where == "reserve" then
			Kit.setButton(actions.Expose, if standFull then "STAND PLEIN" else "EXPOSER", Kit.ORANGE, not standFull)
		else
			Kit.setButton(actions.Expose, if reserveFull then "RÉSERVE PLEINE" else "RANGER", Color3.fromRGB(150, 110, 70), not reserveFull)
		end
		Kit.setButton(actions.Sell, if locked then "🔒 PROTÉGÉ" else `VENDRE  +{Ui.fmt(valueOf(entry))} cr`, Kit.GREEN, not locked)
		actions.Lock.ImageColor3 = if locked then Kit.ORANGE else Kit.DEEP
		actions.Lock.Label.Text = if locked then "🔒" else "🔓"
	end

	local function select(where: string, key: any, id: string, v: string?, b: number?)
		selection = { where = where, key = key, id = id, v = v, b = b }
		showDetail()
	end

	-- Onglets
	local function collectionTab(data: any)
		local catalog = data.catalog or {}
		local order = 0
		local found = 0
		local lists = {}
		for _, s in Items.Series do
			table.insert(lists, Items.inSeries(s.id))
		end
		local secrets = {}
		for _, def in Items.List do
			if not def.series then
				table.insert(secrets, def)
			end
		end
		table.insert(lists, secrets)
		for _, list in lists do
			for _, def in list do
				order += 1
				local known = (catalog[def.id] or "") ~= ""
				if known then
					found += 1
				end
				local best = if known and string.find(catalog[def.id], "r") then "rainbow" elseif known and string.find(catalog[def.id], "g") then "gold" else nil
				local key = { "catalog", def.id }
				local c = card(order, def.id, { known = known, variant = best, secret = def.series == nil, value = if known then `+{num(rateOf(def.id, best))} / min` else "???" })
				cards[key] = c
				c.Activated:Connect(function()
					select("catalog", key, def.id, best, nil)
				end)
			end
		end
		win.Title.Text = `MA COLLECTION · {found}/{#Items.List}`
	end

	local function ownedTab(data: any, where: string)
		local list = if where == "stand" then table.clone(data.stand or {}) else data.reserve or {}
		if where == "stand" then
			table.sort(list, function(a, b)
				return (a.s or 0) < (b.s or 0)
			end)
		end
		for i, e in list do
			local key = { where, if where == "stand" then e.s else i }
			local c = card(i, e.id, { known = true, variant = if e.v ~= "normal" then e.v else nil, locked = e.l == true, value = `+{num(rateOf(e.id, e.v))} / min` })
			cards[key] = c
			c.Activated:Connect(function()
				select(where, key, e.id, e.v, e.b)
			end)
		end
		local slots = (player:GetAttribute("StandSlots") :: number?) or Collection.StandBase
		if where == "stand" then
			for k = #list + 1, slots do
				local c = card(100 + k, nil, { known = false, title = "Libre", value = "Expose un objet" })
				c.ImageTransparency = 0.35
			end
			if slots < 20 then
				local c = card(999, nil, { known = false, title = "🔒 Plus de places", value = "panneau des travaux" })
				c.ImageTransparency = 0.5
			end
			win.Title.Text = `MON STAND · {#list}/{slots}`
		else
			if #list == 0 then
				card(1, nil, { known = false, title = "Réserve vide", value = "Garde tes trouvailles ici" }).ImageTransparency = 0.4
			end
			win.Title.Text = `MA RÉSERVE · {#list}/{Collection.ReserveSize}`
		end
	end

	-- Pied de fenêtre seul : la caisse change toutes les quelques secondes, sans reconstruire la
	-- grille (sinon une carte touchée peut disparaître entre l'appui et le relâchement)
	local function refreshFooter()
		local rate = (player:GetAttribute("StandRate") :: number?) or 0
		footer.IncomeBack.Income.Text = `Revenu du stand : {num(rate)} cr / min`
		footer.IncomeBack.Till.Text = `Caisse : {Ui.fmt((player:GetAttribute("Till") :: number?) or 0)} cr · touche la caisse de ton stand pour la vider`
	end

	local TAB_OF = { catalog = "Collection", reserve = "Reserve", stand = "Stand" }

	function render()
		local data = coll()
		clearGrid()
		for name, buttonName in TAB_OF do
			win.Tabs[buttonName].ImageColor3 = if name == current then Kit.ORANGE else Kit.DEEP
		end
		if current == "catalog" then
			collectionTab(data)
		else
			ownedTab(data, current)
		end
		-- Garde la sélection si l'objet est toujours là, au même endroit
		local sel = selection
		if sel then
			local still = nil
			for key in cards do
				if key[1] == sel.where and key[2] == sel.key[2] then
					still = key
				end
			end
			if still and sel.where == current then
				sel.key = still
			else
				selection = nil
			end
		end
		showDetail()
		refreshFooter()
		local owned = #(data.stand or {}) + #(data.reserve or {})
		Kit.setButton(footer.Best, nil, Kit.ORANGE, owned > 0)
	end

	for name, buttonName in TAB_OF do
		local b = win.Tabs[buttonName]
		b.Activated:Connect(function()
			if current ~= name then
				current = name
				selection = nil
				grid.CanvasPosition = Vector2.zero
				render()
			end
		end)
	end

	actions.Expose.Activated:Connect(function()
		local sel = selection
		if sel and not actions.Expose:GetAttribute("Disabled") then
			send(if sel.where == "reserve" then "stand" else "reserve", sel.where, sel.key[2])
			selection = nil
		end
	end)
	actions.Sell.Activated:Connect(function()
		local sel = selection
		if not sel or actions.Sell:GetAttribute("Disabled") then
			return
		end
		if not armed then
			armed = true
			Kit.setButton(actions.Sell, "SÛR ? TOUCHE ENCORE", Color3.fromRGB(230, 150, 40), true)
			task.delay(2.5, function()
				if armed and selection == sel then
					showDetail()
				end
			end)
			return
		end
		send("sell", sel.where, sel.key[2])
		selection = nil
	end)
	actions.Lock.Activated:Connect(function()
		local sel = selection
		if sel then
			send("lock", sel.where, sel.key[2])
		end
	end)
	footer.Best.Activated:Connect(function()
		if not footer.Best:GetAttribute("Disabled") then
			send("best")
			selection = nil
		end
	end)

	render()
	local conns = {}
	for _, attr in { "CollJson", "StandSlots" } do
		table.insert(conns, player:GetAttributeChangedSignal(attr):Connect(render))
	end
	for _, attr in { "StandRate", "Till" } do
		table.insert(conns, player:GetAttributeChangedSignal(attr):Connect(refreshFooter))
	end
	local function close()
		for _, c in conns do
			c:Disconnect()
		end
		gui:Destroy()
		isOpen = false
	end
	win.Close.Activated:Connect(close)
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
		-- Ouverture demandée par le serveur : comptoir du stand ou lutrin des collections
		if typeof(data) == "table" and data.type == "open" and (data.screen == "stand" or data.screen == "catalog") then
			open(data.screen)
		end
	end)
	-- Gros boutons du port, à gauche (codes Roblox familiers)
	local gui, canvas = Kit.screen("CollectionHud", 5)
	local column = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -20), Size = UDim2.fromOffset(196, 290), BackgroundTransparency = 1 }, canvas)
	Ui.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }, column)
	local function hudButton(order: number, text: string, color: Color3, onClick: () -> ()): ImageButton
		local b = Kit.button(column, text, color, { Size = UDim2.fromOffset(196, 62), LayoutOrder = order })
		b.Activated:Connect(onClick)
		return b
	end
	local bookBtn = hudButton(1, "📖 COLLECTION", Kit.ORANGE, function()
		open("catalog")
	end)
	local standBtn = hudButton(2, "🏪 STAND", Kit.ORANGE, function()
		open("stand")
	end)
	local shopBtn = hudButton(3, "🛒 BOUTIQUE", Kit.ORANGE, function()
		local openShop = (Hud :: any).openShop
		if openShop then
			openShop()
		end
	end)
	-- Objets en attente : ce bouton ne nettoie plus à distance, il montre le chemin du bac
	-- (sprint 03A.1). Le nettoyage s'ouvre seulement à l'invite du bac.
	local cleanBtn = hudButton(4, "", Color3.fromRGB(40, 150, 210), function()
		local PortGuide = require(script.Parent:WaitForChild("PortGuide")) :: any
		PortGuide.locate("clean")
	end)
	local pulse = Ui.new("UIScale", {}, cleanBtn)
	local function refresh()
		-- Toujours là au port, même sans expédition ni objet. Masqués seulement en expédition,
		-- à bord d'une navette, au menu, sur le bilan de partie et quand une fenêtre est ouverte
		-- (boutique, collection, nettoyage…) : pas de clic par-dessus.
		local n = (player:GetAttribute("PendingCount") :: number?) or 0
		local atPort = player:GetAttribute("Status") ~= "active"
			and player:GetAttribute("WindowOpen") ~= true
			and not player:GetAttribute("CleaningOpen")
			and not player:GetAttribute("MenuLift")
			and not player:GetAttribute("SummaryOpen")
			and not player:GetAttribute("Boat")
			and not player:GetAttribute("Party")
		column.Visible = atPort
		bookBtn.Visible = atPort
		standBtn.Visible = atPort
		shopBtn.Visible = atPort
		cleanBtn.Visible = atPort and n > 0
		cleanBtn.Label.Text = `📍 BAC ({n})`
	end
	for _, attr in { "Status", "PendingCount", "WindowOpen", "CleaningOpen", "MenuLift", "SummaryOpen", "Boat", "Party" } do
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
