--!strict
-- Le guide discret (sprint 02, première expérience) : une seule information importante à la
-- fois, au bon moment, sans fenêtre bloquante. Une bulle courte au-dessus du sac, qui
-- disparaît seule. Les aides de découverte ne concernent que les premières parties
-- (Tuning.Coach.NoviceRuns) ; le choix du 3e étage et le point de non-retour sont rappelés à
-- chaque partie, car c'est le grand moment de cupidité du jeu.
--
-- Au port, une pastille « Prochain objectif » montre toujours une amélioration désirable
-- et ce qu'il manque pour l'obtenir.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Tuning = require(Config:WaitForChild("Tuning"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local PropertyCfg = require(Config:WaitForChild("Collection"))
local Progression = require(Config:WaitForChild("Progression"))
local Net = require(Shared:WaitForChild("Net"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Deco = require(script.Parent:WaitForChild("Deco"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local Coach = {}

local player = Players.LocalPlayer
local C = Tuning.Coach

-- radio : réplique de la radio de Récup & Fils (sprint 05) : texte qui s'écrit, grésillement
type Hint = { key: string, title: string?, text: string, seconds: number?, color: Color3?, radio: boolean? }

local function runs(): number
	return (player:GetAttribute("Runs") :: number?) or 0
end

local function novice(): boolean
	return runs() < C.NoviceRuns
end

local function inRun(): boolean
	return player:GetAttribute("Status") == "active"
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

function Coach.start()
	local _, canvas = Kit.screen("Coach", 12)

	-- Bulle : bandeau encre au filet doré, style Art déco de l'hôtel (sprint 05) ; la couleur
	-- du filet et du titre dit le ton (or : info, rouge : danger, lagon : radio)
	local bubble = Instance.new("Frame")
	bubble.Name = "Bubble"
	bubble.AnchorPoint = Vector2.new(0.5, 1)
	bubble.Position = UDim2.new(0.5, 0, 1, -196)
	bubble.Size = UDim2.fromOffset(560, 0)
	bubble.AutomaticSize = Enum.AutomaticSize.Y
	bubble.BackgroundColor3 = Deco.INK
	bubble.BackgroundTransparency = 0.18
	bubble.Visible = false
	bubble.Parent = canvas
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = bubble
	local stroke = Instance.new("UIStroke")
	stroke.Color = Deco.GOLD
	stroke.Thickness = 1.5
	stroke.Parent = bubble
	-- Losanges aux deux bords (hors de la liste : ils sont dans la bulle, le texte dans « Content »)
	local gems = { Deco.diamond(bubble, 9, { Position = UDim2.fromScale(0, 0.5) }), Deco.diamond(bubble, 9, { Position = UDim2.fromScale(1, 0.5) }) }
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.new(1, 0, 0, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y
	content.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 20)
	pad.PaddingRight = UDim.new(0, 20)
	pad.Parent = content
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = content
	local title = Deco.text(content, { Name = "Title", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 26), FontFace = Deco.TITLE, TextSize = 22, TextColor3 = Deco.GOLD, Text = "" })
	local body = Deco.text(content, {
		Name = "Body",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextSize = 21,
		TextWrapped = true,
		RichText = true,
		Text = "",
	})
	local pop = Instance.new("UIScale")
	pop.Parent = bubble

	local queue: { Hint } = {}
	local shown: { [string]: boolean } = {} -- aides déjà montrées pendant cette session
	local current: Hint? = nil
	local token = 0

	local function display(h: Hint)
		current = h
		token += 1
		local my = token
		local color = h.color or Deco.GOLD
		title.Text = h.title or ""
		title.Visible = h.title ~= nil
		title.TextColor3 = color
		stroke.Color = color
		for _, g in gems do
			g.BackgroundColor3 = color
		end
		body.Text = h.text
		body.MaxVisibleGraphemes = -1
		bubble.Visible = true
		pop.Scale = 0.85
		TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if h.radio then
			-- Réplique de radio : grésillement, puis le texte s'écrit (sous-titre de la voix)
			Audio.play("RadioStatic", 0.35)
			task.spawn(function()
				local total = utf8.len(h.text) or #h.text
				local shownCount = 0
				while token == my and shownCount < total do
					shownCount = math.min(total, shownCount + 2)
					body.MaxVisibleGraphemes = shownCount
					task.wait(0.03)
				end
				if token == my then
					body.MaxVisibleGraphemes = -1
				end
			end)
		else
			Audio.play("UIClick", 0.4)
		end
		task.delay(h.seconds or C.HintSeconds, function()
			if token ~= my then
				return
			end
			bubble.Visible = false
			current = nil
			local nextHint = table.remove(queue, 1)
			if nextHint then
				task.wait(0.4)
				display(nextHint)
			end
		end)
	end

	-- Montre une aide (une seule fois par session pour une même clé). urgent : passe devant.
	local function show(h: Hint, urgent: boolean?)
		if shown[h.key] then
			return
		end
		shown[h.key] = true
		if current and not urgent then
			if #queue < 2 then
				table.insert(queue, h)
			end
			return
		end
		display(h)
	end
	Coach.show = show

	local function hide()
		token += 1
		bubble.Visible = false
		current = nil
		table.clear(queue)
	end

	local function sprintHint(): string
		return if Kit.touch() then "le bouton SPRINT" else "Maj"
	end

	-- Clés « par partie » : remises à zéro à chaque entrée dans l'hôtel
	local runKeys = { "floor3", "noReturn", "committed", "radio" }
	local wasActive = false
	player:GetAttributeChangedSignal("Status"):Connect(function()
		local active = inRun()
		if active and not wasActive then
			for _, k in runKeys do
				shown[k] = nil
			end
		elseif not active and wasActive then
			hide()
		end
		wasActive = active
	end)

	-- Événements de la partie
	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" or not inRun() then
			return
		end
		if data.type == "pickup" and novice() then
			task.wait(0.6) -- laisse la carte de ramassage s'afficher d'abord
			local v = (player:GetAttribute("BagValue") :: number?) or data.value or 0
			show({ key = "bag", title = "TON SAC", text = `Il vaut <b>{fmt(v)} cr</b>. Ramène-le <b>vivant</b> au bateau pour le garder !` })
		elseif data.type == "rising" and novice() then
			show({ key = "water", title = "L'EAU MONTE", text = "Aux étages 1 et 2, elle te ralentit.\nPlus haut, <b>elle noie</b> : garde un œil sur ton air.", color = Color3.fromRGB(110, 200, 255) }, true)
		-- (Première apparition « cameo » : déjà annoncée par le présage de SurvivalHud, sans doublon)
		elseif (data.type == "monster" or data.type == "chased") and novice() then
			show({ key = "groom", title = "LE GROOM !", text = `Éloigne-toi sans bruit, ou fonce avec <b>{sprintHint()}</b>.\nIl entend tes pas dans l'eau.`, color = Kit.RED }, true)
		elseif data.type == "grabbed" and novice() then
			show({ key = "grabbed", title = "BLESSÉ", text = "Il t'a lâché, mais garde un trésor.\nSoigne-toi : <b>plus haut, une 2e prise peut être fatale</b>.", color = Kit.RED }, true)
		elseif data.type == "consumable" and novice() then
			show({ key = "belt", title = "CEINTURE DE SURVIE", text = "Les objets de survie vont dans ta ceinture, pas dans ton sac." })
		end
	end)

	-- Choix du 3e étage, point de non-retour et engagement : à chaque partie
	player:GetAttributeChangedSignal("Floor"):Connect(function()
		if not inRun() or player:GetAttribute("Floor") ~= 3 or player:GetAttribute("RoofOnly") then
			return
		end
		local v = (player:GetAttribute("BagValue") :: number?) or 0
		local text = if v > 0
			then `Sors ici : tu gardes <b>{fmt(v)} cr</b>.\nAu-dessus : des trésors bien plus rares… mais <b>plus aucune sortie avant le toit</b>.`
			else "Ton sac est vide : monte chercher mieux…\nmais au-dessus, <b>plus aucune sortie avant le toit</b>."
		show({ key = "floor3", title = "🚤  SORTIE DE SECOURS", text = text, seconds = C.ChoiceSeconds, color = Color3.fromRGB(110, 255, 160) }, true)
	end)
	player:GetAttributeChangedSignal("RoofOnly"):Connect(function()
		if inRun() and player:GetAttribute("RoofOnly") then
			show({ key = "committed", title = "ENGAGÉ !", text = "Seule sortie maintenant : <b>l'hélico du toit</b>.\nTrouve la batterie, appelle avec la radio.", color = Kit.GOLD }, true)
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("RoofState"):Connect(function()
		if inRun() and ReplicatedStorage:GetAttribute("RoofState") == "Calling" then
			show({ key = "radio", title = "HÉLICO EN ROUTE", text = "Rejoins le <b>H</b> sur le toit et reste dessus.\nIl ne t'attendra pas.", color = Kit.GOLD }, true)
		end
	end)

	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextCheck then
			return
		end
		nextCheck = now + 0.3
		if not inRun() or player:GetAttribute("Floor") ~= 3 or player:GetAttribute("RoofOnly") or shown.noReturn then
			return
		end
		local stair = ReplicatedStorage:GetAttribute("StairPos_3") :: Vector3?
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if stair and root and ReplicatedStorage:GetAttribute("StairOpen_3") and (stair - root.Position).Magnitude < C.NoReturnDistance then
			local v = (player:GetAttribute("BagValue") :: number?) or 0
			show({ key = "noReturn", title = "⚠  POINT DE NON-RETOUR", text = `Au 4e, la sortie du 3e se ferme.\nTu risques tes <b>{fmt(v)} cr</b> pour le toit.`, seconds = C.ChoiceSeconds, color = Kit.RED }, true)
		end
	end)

	-----------------------------------------------------------------------------
	-- Port : prochain objectif désirable (amélioration la plus proche)
	-----------------------------------------------------------------------------
	local goal = Instance.new("Frame")
	goal.Name = "NextGoal"
	goal.AnchorPoint = Vector2.new(1, 0)
	goal.Position = UDim2.new(1, -18, 0, 66)
	goal.Size = UDim2.fromOffset(330, 74)
	goal.BackgroundColor3 = Kit.DEEP
	goal.Visible = false
	goal.Parent = canvas
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(0, 16)
	gc.Parent = goal
	local gs = Instance.new("UIStroke")
	gs.Color = Kit.WOOD
	gs.Thickness = 3
	gs.Parent = goal
	local goalKicker = Kit.label(goal, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 18), TextSize = 15, TextColor3 = Kit.GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "PROCHAIN OBJECTIF" })
	local goalName = Kit.label(goal, { Position = UDim2.fromOffset(14, 24), Size = UDim2.new(1, -28, 0, 24), TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "" })
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromOffset(14, 52)
	bar.Size = UDim2.new(1, -28, 0, 12)
	bar.BackgroundColor3 = Kit.INK
	bar.Parent = goal
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 6)
	bc.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Kit.ORANGE
	fill.Parent = bar
	local fc = bc:Clone()
	fc.Parent = fill
	local barText = Kit.label(bar, { Size = UDim2.fromScale(1, 1), TextSize = 12, Text = "", ZIndex = 3 })

	-- Choix : l'amélioration achetable au niveau actuel la moins chère ; sinon la prochaine
	-- débloquée par le niveau (barre d'XP).
	local function pick(): (string?, number, number, string)
		local level = (player:GetAttribute("AccountLevel") :: number?) or 1
		local credits = (player:GetAttribute("Credits") :: number?) or 0
		local bestCost, bestName, bestId = math.huge, nil, nil
		local lockName, lockLevel = nil, math.huge
		for _, def in Upgrades.List do
			if def.comingSoon then
				continue
			end
			local lvl = (player:GetAttribute(`Upg_{def.id}`) :: number?) or 0
			local cost = def.costs[lvl + 1]
			if not cost then
				continue
			end
			local need = Upgrades.unlockLevel(def, lvl + 1)
			local label = if def.tool or #def.costs == 1 then def.name else `{def.name} niv. {lvl + 1}`
			if need <= level then
				if cost < bestCost then
					bestCost, bestName, bestId = cost, label, def.id
				end
			elseif need < lockLevel then
				lockName, lockLevel = label, need
			end
		end
		-- Propriété (sprint 03A.1) : le niveau suivant compte dès que le prestige le débloque
		local where = "Disponible au Comptoir !"
		local nextDef = PropertyCfg.Property[((player:GetAttribute("PropertyLevel") :: number?) or 1) + 1]
		if nextDef and ((player:GetAttribute("StandScore") :: number?) or 0) >= nextDef.prestige and nextDef.cost < bestCost then
			bestCost, bestName, bestId, where = nextDef.cost, `Propriété : {nextDef.name}`, "property", "Au panneau des travaux !"
		end
		if bestName and bestId then
			return bestName, math.min(credits, bestCost), bestCost, if credits >= bestCost then where else `{fmt(credits)} / {fmt(bestCost)} cr`
		end
		if lockName then
			local _, into, need = Progression.level((player:GetAttribute("Xp") :: number?) or 0)
			return `Niveau {lockLevel} : {lockName}`, into, need, `XP {fmt(into)} / {fmt(need)}`
		end
		return nil, 0, 1, ""
	end

	local function refreshGoal()
		local visible = not inRun()
			and runs() >= 1
			and not player:GetAttribute("WindowOpen")
			and not player:GetAttribute("CleaningOpen")
			and not player:GetAttribute("Party")
			and not player:GetAttribute("Boat")
			and not player:GetAttribute("MenuLift")
		local name, have, need, caption
		if visible then
			local r = table.pack(pick())
			name, have, need, caption = r[1], r[2], r[3], r[4]
		end
		goal.Visible = visible and name ~= nil
		if goal.Visible then
			goalName.Text = name
			fill.Size = UDim2.fromScale(math.clamp(have / math.max(1, need), 0, 1), 1)
			fill.BackgroundColor3 = if have >= need then Kit.GREEN else Kit.ORANGE
			barText.Text = caption
			goalKicker.Text = if have >= need then "OBJECTIF ATTEINT" else "PROCHAIN OBJECTIF"
		end
	end
	for _, attr in { "Credits", "AccountLevel", "Xp", "Runs", "Status", "WindowOpen", "CleaningOpen", "Party", "Boat", "MenuLift", "PropertyLevel", "StandScore" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshGoal)
	end
	for _, def in Upgrades.List do
		player:GetAttributeChangedSignal(`Upg_{def.id}`):Connect(refreshGoal)
	end
	refreshGoal()
end

return Coach
