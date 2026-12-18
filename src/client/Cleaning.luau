--!strict
-- Nettoyage au port, le moment de récompense. Les trouvailles arrivent couvertes de vase :
-- on voit leur rareté, pas leur variante. On les frotte une par une (3 touches), un court
-- suspense, puis la variante apparaît (effet fort pour le doré et l'arc-en-ciel),
-- « NOUVEAU ! » pour une première trouvaille. Pour chacune : Vendre, Exposer ou Réserve.
-- À la fin : les crédits qui défilent et l'expérience gagnée pendant la partie.
-- S'ouvre seul au retour au port, ou depuis le bac de nettoyage et le bouton du HUD.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local Collection = require(Config:WaitForChild("Collection"))
local Places = require(Config:WaitForChild("Places"))
local Net = require(Shared:WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local Cleaning = {}

local player = Players.LocalPlayer
local action = Net.get(Net.Names.CollAction)
local results: { [string]: any } = {}
local decided: { [string]: boolean } = {}
local isOpen = false
local openScreen: ((() -> ())?) -> () = function() end

local function coll(): any
	local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("CollJson") or "{}")
	return if ok and type(data) == "table" then data else {}
end

function Cleaning.isOpen(): boolean
	return isOpen
end

-- Rayons qui tournent derrière l'objet (doré, arc-en-ciel)
local function rays(parent: Instance, colors: { Color3 }): Frame
	local holder = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(236, 236), BackgroundTransparency = 1, ZIndex = 55 }, parent)
	for k = 0, 11 do
		Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(13, 236),
			Rotation = k * 15,
			BackgroundColor3 = colors[k % #colors + 1],
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 55,
		}, holder)
	end
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not holder.Parent then
			conn:Disconnect()
			return
		end
		holder.Rotation += dt * 30
	end)
	return holder
end

local RAINBOW = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 190, 60), Color3.fromRGB(250, 250, 90), Color3.fromRGB(90, 230, 120), Color3.fromRGB(80, 180, 255), Color3.fromRGB(170, 100, 255) }

local function rateText(n: number): string
	return (string.format("%.2f", n):gsub("%.", ","):gsub(",00$", ""))
end

local function build(onClosed: (() -> ())?)
	local c = coll()
	local queue = {}
	for _, e in c.pending or {} do
		table.insert(queue, e)
	end
	if #queue == 0 or isOpen then
		return
	end
	isOpen = true
	player:SetAttribute("CleaningOpen", true)
	Ui.waitTemplates(10)
	local gui, canvas, scale = Ui.screen("Cleaning", 30)
	local o = Ui.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50 }, gui)
	Ui.window(gui) -- souris libre, caméra et personnage figés tant que la fenêtre est ouverte
	TweenService:Create(o, TweenInfo.new(0.3), { BackgroundTransparency = 0.25 }):Play()
	canvas.Parent = o
	canvas.ZIndex = 51
	local panel = Ui.new("Frame", { Name = "WashPanel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 640), BackgroundColor3 = Ui.PANEL, BackgroundTransparency = 0.05, ZIndex = 52 }, canvas)
	Ui.corner(panel, 16)
	Ui.stroke(panel, Ui.LINE, 1, 0.1)
	Kit.panel(panel) -- style du kit : lagon cerclé de bois
	Ui.fit(panel) -- entier à l'écran, même sur un téléphone en paysage
	local header = Kit.label(panel, { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 34), FontFace = Kit.FONT, TextSize = 32, Text = "", ZIndex = 53 })
	local sub = Kit.label(panel, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 20), TextSize = 15, TextColor3 = Kit.SOFT, Text = "Frotte la vase pour découvrir ta trouvaille", ZIndex = 53 })
	local body = Ui.new("Frame", { Name = "WashBody", Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 1, -76), BackgroundTransparency = 1, ZIndex = 53 }, panel)
	local soldTotal = 0
	local exhibited = 0
	local total = #queue

	local function clear()
		for _, ch in body:GetChildren() do
			ch:Destroy()
		end
	end

	local function close()
		isOpen = false
		player:SetAttribute("CleaningOpen", nil)
		TweenService:Create(o, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		gui:Destroy()
		if onClosed then
			onClosed()
		end
	end

	local function recap()
		clear()
		header.Text = "NETTOYAGE TERMINÉ"
		sub.Text = "Tes trouvailles sont propres"
		local big = Kit.label(body, { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 70), FontFace = Kit.FONT, TextSize = 60, TextColor3 = Kit.GOLD, Text = "+0 cr", ZIndex = 54 })
		local soldLabel = Kit.label(body, { Position = UDim2.fromOffset(0, 134), Size = UDim2.new(1, 0, 0, 22), TextSize = 17, TextColor3 = Kit.SOFT, Text = "gagnés en vendant", ZIndex = 54 })
		local xp = (player:GetAttribute("LastRunXp") :: number?) or 0
		local xpLine = Kit.label(body, { Position = UDim2.fromOffset(0, 190), Size = UDim2.new(1, 0, 0, 34), FontFace = Kit.FONT, TextSize = 28, TextColor3 = Color3.fromRGB(120, 220, 255), Text = "", ZIndex = 54 })
		local bank = Kit.label(body, { Position = UDim2.fromOffset(0, 240), Size = UDim2.new(1, 0, 0, 22), TextSize = 17, Text = "", ZIndex = 54 })
		local done = Kit.button(body, "SUPER !", Kit.GREEN, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(240, 62), ZIndex = 54 })
		done.Activated:Connect(close)
		if exhibited > 0 then
			Kit.label(body, { Position = UDim2.fromOffset(20, 310), Size = UDim2.new(1,-40,0,110), TextWrapped = true, TextSize = 21, TextColor3 = Kit.GOLD, Text = "Ton stand rapporte des crédits !\nRécupère-les dans ta caisse.\nHors ligne, tu gagnes la moitié pendant 3 h.", ZIndex = 54 })
		end
		task.spawn(function()
			for k = 1, 30 do
				if not big.Parent then
					return
				end
				big.Text = `+{Ui.fmt(soldTotal * k / 30)} cr`
				task.wait(0.03)
			end
			if soldTotal > 0 then
				Audio.play("Coins")
			else
				big.Text = "Tout est gardé !"
				soldLabel.Text = "Tes trouvailles sont au stand et en réserve"
				big.TextSize = 40
			end
			task.wait(0.3)
			if xp > 0 then
				xpLine.Text = `+{xp} XP gagnés pendant la partie`
				Audio.play("Pickup", 0.8, 1.3)
			end
			bank.Text = `Banque : {Ui.fmt((player:GetAttribute("Credits") :: number?) or 0)} cr`
		end)
	end

	local showItem: (number) -> ()

	-- Choix après la révélation : Vendre, Exposer ou Réserve
	local function choices(index: number, e: any, value: number, duplicate: boolean, rate: number)
		local row = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -82), Name = "Choices", Size = UDim2.new(1, -40, 0, 72), BackgroundTransparency = 1, ZIndex = 54 }, body)
		local function next()
			if index < #queue then
				showItem(index + 1)
			else
				recap()
			end
		end
		if duplicate then
			soldTotal += value
			Kit.button(row, "SUIVANT", Kit.DEEP, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 280, 1, 0), ZIndex = 55 }).Activated:Connect(next)
			return
		end
		Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10) }, row)
		local data = coll()
		local slots = (player:GetAttribute("StandSlots") :: number?) or Collection.StandBase
		local free = slots - #(data.stand or {})
		local reserveN = #(data.reserve or {})
		local busy = false
		local function pick(choice: string)
			if busy then
				return
			end
			busy = true
			decided[e.u] = nil
			action:FireServer({ op = "decide", u = e.u, choice = choice })
			local t0 = os.clock()
			while not decided[e.u] and os.clock() - t0 < 4 do
				task.wait()
			end
			if not decided[e.u] then
				busy = false -- refusé (stand ou réserve pleins) : le message du serveur s'affiche
				return
			end
			if choice == "sell" then
				soldTotal += value
				Audio.play("Coins", 0.7)
			elseif choice == "stand" then
				exhibited += 1
			end
			next()
		end
		local sell = Kit.button(row, `VENDRE\n+{Ui.fmt(value)} cr maintenant`, Kit.GREEN, { Name = "Sell", LayoutOrder = 1, Size = UDim2.fromOffset(249, 72), ZIndex = 55 })
		sell.Activated:Connect(function()
			pick("sell")
		end)
		local show = Kit.button(row, if free > 0 then `EXPOSER\n+{rateText(rate)} cr/min` else "STAND PLEIN", if free > 0 then Kit.ORANGE else Kit.GREY, { Name = "Exhibit", LayoutOrder = 2, Size = UDim2.fromOffset(249, 72), ZIndex = 55, Active = free > 0, AutoButtonColor = free > 0 })
		show.Activated:Connect(function()
			if free > 0 then
				pick("stand")
			end
		end)
		local full = reserveN >= Collection.ReserveSize
		local keep = Kit.button(body, if full then "RÉSERVE PLEINE" else `Décider plus tard  ·  Réserve {reserveN}/{Collection.ReserveSize}`, if full then Kit.GREY else Kit.DEEP, { Name = "Reserve", AnchorPoint = Vector2.new(0.5,1), Position = UDim2.new(0.5,0,1,-22), Size = UDim2.fromOffset(420, 50), ZIndex = 55, Active = not full, AutoButtonColor = not full })
		keep.Activated:Connect(function()
			if not full then
				pick("reserve")
			end
		end)
	end

	local function reveal(index: number, e: any, card: Frame, view: Frame, info: TextLabel, res: any)
		local def = Items.get(e.id)
		local style = Ui.rarity(e.id)
		local v = res.v or "normal"
		local variant = Collection.variant(v)
		-- Nouveau rendu de l'objet, propre et à sa variante
		for _, ch in view:GetChildren() do
			ch:Destroy()
		end
		if v == "gold" then
			rays(card, { Color3.fromRGB(255, 210, 80), Color3.fromRGB(255, 240, 170) })
		elseif v == "rainbow" then
			rays(card, RAINBOW)
		end
		Ui.viewport(view, e.id, { variant = v, spin = true })
		local pop = view:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", {}, view)
		pop.Scale = 0.6
		TweenService:Create(pop, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local cardStroke = card:FindFirstChildOfClass("UIStroke")
		if v == "gold" then
			card.BackgroundColor3 = Color3.fromRGB(90, 70, 20)
			if cardStroke then
				cardStroke.Color = Color3.fromRGB(255, 214, 90)
				cardStroke.Thickness = 5
			end
			Audio.play("Coins", 1, 1.2)
			task.delay(0.2, function()
				Audio.play("Coins", 1, 1.5)
			end)
		elseif v == "rainbow" then
			card.BackgroundColor3 = Color3.fromRGB(50, 30, 70)
			if cardStroke then
				cardStroke.Thickness = 6
				task.spawn(function()
					while cardStroke.Parent do
						cardStroke.Color = Color3.fromHSV((os.clock() * 0.6) % 1, 0.8, 1)
						task.wait()
					end
				end)
			end
			Audio.play("Stinger", 0.6, 1.4)
			for k = 0, 2 do
				task.delay(k * 0.18, function()
					Audio.play("Coins", 1, 1.2 + k * 0.2)
				end)
			end
		else
			Audio.play("Pickup", 1, 1.1)
		end
		local name = if def then def.name else e.id
		local headline = if v == "gold" then `DORÉE !  ×{variant.value}` elseif v == "rainbow" then `ARC-EN-CIEL !  ×{variant.value}` else "PROPRE !"
		local big = Kit.label(body, { Position = UDim2.fromOffset(0, 300), Size = UDim2.new(1, 0, 0, 40), FontFace = Kit.FONT, TextSize = if v == "normal" then 28 else 36, TextColor3 = if v == "gold" then Color3.fromRGB(255, 214, 90) elseif v == "rainbow" then Color3.fromRGB(255, 255, 255) else Ui.TEXT, Text = headline, ZIndex = 56 })
		if v == "rainbow" then
			task.spawn(function()
				while big.Parent do
					big.TextColor3 = Color3.fromHSV((os.clock() * 0.5) % 1, 0.6, 1)
					task.wait()
				end
			end)
		end
		local bigScale = Ui.new("UIScale", { Scale = 0.3 }, big)
		TweenService:Create(bigScale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		info.Text = `{name}  ·  {style.label}` .. (if v ~= "normal" then `  ·  {variant.label}` else "")
		local lines = {}
		local catalog = coll().catalog or {}
		local rate = if def then ((Collection.Income :: any)[def.rarity] or 0) * variant.income * Collection.IncomeScale else 0
		local seriesText = "Objet secret"
		for _, series in Items.Series do
			local list = Items.inSeries(series.id)
			local count = 0
			for _, entry in list do
				if entry.id == e.id or (catalog[entry.id] or "") ~= "" then count += 1 end
			end
			local bonus = (Collection.SeriesBonus :: any)[series.id]
			if count == #list and bonus and bonus.incomeMult then rate *= bonus.incomeMult end
			if def and series.id == def.series then
				seriesText = `{series.name}   {count}/{#list}`
			end
		end
		sub.Text = seriesText .. "   •   Même vendu, il reste au catalogue"
		sub.TextSize = 17
		if res.duplicate then
			table.insert(lines, `Doublon : déjà dans ta collection, vendu automatiquement +{Ui.fmt(res.value)} cr`)
		end
		if res.protectedDup then
			table.insert(lines, "🔒 Doublon d'un objet sous cadenas : pas de vente automatique, à toi de choisir.")
		end
		if res.seriesDone then
			for _, s in Items.Series do
				if s.id == res.seriesDone then
					local bonus = (Collection.SeriesBonus :: any)[s.id]
					table.insert(lines, `SÉRIE COMPLÈTE : {s.name} !  {bonus and bonus.text or ""}`)
				end
			end
		end
		if #lines == 0 then
			table.insert(lines, if exhibited > 0 then "Vends pour financer ton équipement." else "Sur ton stand, il rapporte et reste à toi.")
		end
		Kit.label(body, { Position = UDim2.fromOffset(20, 350), Size = UDim2.new(1, -40, 0, 54), TextWrapped = true, TextSize = 18, TextColor3 = Kit.GOLD, FontFace = Kit.FONT, Text = table.concat(lines, "\n"), ZIndex = 56 })
		if res.isNew or res.newVariant then
			local badge = Kit.label(card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 22, 0, 48), Size = UDim2.fromOffset(142, 40), Rotation = 12, BackgroundTransparency = 0, BackgroundColor3 = Ui.DANGER, FontFace = Kit.FONT, TextSize = if res.isNew then 24 else 16, Text = if res.isNew then "NOUVEAU !" else "NOUVELLE\nVARIANTE !", ZIndex = 60 })
			Ui.corner(badge, 8)
			local bs = Ui.new("UIScale", { Scale = 0 }, badge)
			task.delay(0.35, function()
				TweenService:Create(bs, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				Audio.play("Pickup", 0.8, 1.6)
			end)

		end
		choices(index, e, res.value, res.duplicate == true, rate)
	end

	showItem = function(index: number)
		clear()
		local e = queue[index]
		header.Text = `NETTOYAGE  ·  {index} / {total}`
		sub.Text = "Glisse sur l’objet ou touche FROTTER"
		local style = Ui.rarity(e.id)
		local card = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(270, 248), BackgroundColor3 = Color3.fromRGB(18, 42, 62), ZIndex = 54, ClipsDescendants = false }, body)
		Ui.corner(card, 22)
		Ui.stroke(card, style.color, 5, 0)
		local rarityTag = Kit.label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(142, 26), BackgroundTransparency = 0, BackgroundColor3 = style.color, FontFace = Kit.FONT, TextSize = 17, Text = Ui.upper(style.label), ZIndex = 58 })
		Ui.corner(rarityTag, 6)
		local view = Ui.new("Frame", { Position = UDim2.fromOffset(20, 40), Size = UDim2.new(1, -40, 1, -60), BackgroundTransparency = 1, ZIndex = 57 }, card)
		local info = Kit.label(body, { Position = UDim2.fromOffset(0, 266), Size = UDim2.new(1, 0, 0, 24), TextSize = 18, FontFace = Kit.FONT, Text = "", ZIndex = 56 })
		if e.c then
			-- Déjà nettoyé (partie précédente interrompue) : directement au choix
			local value = math.floor(e.b * Collection.variant(e.v or "normal").value + 0.5)
			reveal(index, e, card, view, info, { v = e.v, value = value, isNew = false, newVariant = false, duplicate = false })
			return
		end
		info.Text = `??? · {style.label} · couvert de vase`
		local _, model = Ui.viewport(view, e.id, { mud = true, spin = true })
		local scrub = Kit.button(body, "🧽  FROTTER", Kit.ORANGE, { Name = "Scrub", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(280, 64), ZIndex = 55 })
		local progress = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 356), Size = UDim2.fromOffset(280, 12), BackgroundColor3 = Kit.INK, ZIndex = 55 }, body)
		Ui.corner(progress, 6)
		local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 210, 255), ZIndex = 56 }, progress)
		Ui.corner(fill, 6)
		local taps = 0
		local NEED = 3
		results[e.u] = nil
		local function rub()
			if taps >= NEED then
				return
			end
			taps += 1
			if taps == 1 then
				action:FireServer({ op = "clean", u = e.u })
			end
			TweenService:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(taps / NEED, 1) }):Play()
			Audio.play("Pickup", 0.5, 0.6 + taps * 0.15)
			-- La vase part par paquets, la carte tremble
			if model then
				local muds = {}
				for _, d in model:GetDescendants() do
					if d.Name == "Mud" then
						table.insert(muds, d)
					end
				end
				for k = 1, math.ceil(#muds / (NEED - taps + 1)) do
					if muds[k] then
						muds[k]:Destroy()
					end
				end
			end
			card.Rotation = if taps % 2 == 0 then 3 else -3
			TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
			for _ = 1, 6 do
				local drop = Ui.new("Frame", { Position = UDim2.fromScale(math.random(), math.random() * 0.6 + 0.2), Size = UDim2.fromOffset(math.random(8, 18), math.random(8, 18)), BackgroundColor3 = Color3.fromRGB(96, 72, 46), ZIndex = 59 }, card)
				Ui.corner(drop, 9)
				TweenService:Create(drop, TweenInfo.new(0.6), { Position = drop.Position + UDim2.fromOffset(math.random(-60, 60), 120), BackgroundTransparency = 1 }):Play()
				task.delay(0.6, function()
					drop:Destroy()
				end)
			end
			if taps < NEED then
				return
			end
			scrub.Visible = false
			progress.Visible = false
			-- Suspense : la carte gonfle et blanchit, puis la variante apparaît
			task.spawn(function()
				local flash = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 59 }, card)
				Ui.corner(flash, 14)
				local s = Ui.new("UIScale", {}, card)
				TweenService:Create(s, TweenInfo.new(0.7, Enum.EasingStyle.Sine), { Scale = 1.08 }):Play()
				TweenService:Create(flash, TweenInfo.new(0.7), { BackgroundTransparency = 0.1 }):Play()
				sub.Text = "…"
				task.wait(0.75)
				local t0 = os.clock()
				while not results[e.u] and os.clock() - t0 < 5 do
					task.wait()
				end
				local res = results[e.u]
				TweenService:Create(s, TweenInfo.new(0.25), { Scale = 1 }):Play()
				TweenService:Create(flash, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				sub.Text = ""
				if not res then
					sub.Text = "Connexion interrompue. Retourne au bac."
					Kit.button(body, "FERMER", Kit.DEEP, { Position = UDim2.fromOffset(150, 450), Size = UDim2.fromOffset(260, 62), ZIndex = 60 }).Activated:Connect(close)
					return
				end
				reveal(index, e, card, view, info, res)
			end)
		end
		scrub.Activated:Connect(rub)
		local surface = Ui.new("TextButton", { Name = "Rub", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1,1), ZIndex = 60 }, card)
		local previous: Vector3? = nil
		local finger: InputObject? = nil
		surface.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				finger, previous = input, input.Position
			end
		end)
		surface.InputEnded:Connect(function(input: InputObject)
			if input == finger then finger, previous = nil, nil end
		end)
		surface.InputChanged:Connect(function(input: InputObject)
			local last, active = previous, finger
			if not last or not active or taps >= NEED then return end
			if input ~= active and (input.UserInputType ~= Enum.UserInputType.MouseMovement or active.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
			if (input.Position - last).Magnitude >= surface.AbsoluteSize.X * 0.18 then
				previous = input.Position
				rub()
			end
		end)
	end

	showItem(1)
	local _ = scale
end

function Cleaning.open(onClosed: (() -> ())?)
	openScreen(onClosed)
end

function Cleaning.start()
	openScreen = build
	Net.get(Net.Names.CollEvent).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		if data.type == "cleaned" then
			results[data.u] = data
		elseif data.type == "decided" then
			decided[data.u] = true
		elseif data.type == "open" and data.screen == "clean" then
			build(nil)
		end
	end)
	if Places.role() == "game" then
		return
	end
	-- Ouverture automatique au retour au port (fin de partie, ou arrivée du lieu « partie »)
	local function tryAuto()
		task.delay(1.5, function()
			if isOpen or player:GetAttribute("MenuLift") or player:GetAttribute("SummaryOpen") or player:GetAttribute("Status") == "active" then
				return
			end
			if ((player:GetAttribute("PendingCount") :: number?) or 0) > 0 then
				build(nil)
			end
		end)
	end
	player:GetAttributeChangedSignal("Status"):Connect(function()
		if player:GetAttribute("Status") == "lobby" then
			tryAuto()
		end
	end)
	player:GetAttributeChangedSignal("MenuLift"):Connect(function()
		if not player:GetAttribute("MenuLift") then
			tryAuto()
		end
	end)
	player:GetAttributeChangedSignal("SummaryOpen"):Connect(function()
		if not player:GetAttribute("SummaryOpen") then
			tryAuto()
		end
	end)
end

return Cleaning
