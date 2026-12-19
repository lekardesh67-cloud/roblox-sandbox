--!strict
-- Repères du port, sur ce client seulement :
--   « TON STAND » au-dessus du stand du joueur (et un contour doré), visible de la place ;
--   le parcours à l'arrivée et au retour d'expédition, dans l'ordre du chemin naturel :
--   bac de nettoyage (s'il y a des objets à nettoyer), puis ton stand, puis la boutique.
-- Un seul repère à la fois ; chaque étape se valide en s'approchant (le bac : une fois vide).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ScreenMarker = require(script.Parent:WaitForChild("ScreenMarker"))

local PortGuide = {}

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 214, 90)
local REACHED = 11 -- studs : étape validée
local ROUTE_TIMEOUT = 240 -- secondes : le parcours s'efface s'il est ignoré
local STUD_M = 0.28
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local function inRun(): boolean
	return player:GetAttribute("Status") == "active"
end

local function tagged(tag: string): Instance?
	local lobby = workspace:FindFirstChild("Lobby")
	for _, inst in CollectionService:GetTagged(tag) do
		if lobby and inst:IsDescendantOf(lobby) then
			return inst
		end
	end
	return nil
end

local function ownStand(): Model?
	local idx = player:GetAttribute("Display")
	if not idx then
		return nil
	end
	for _, m in CollectionService:GetTagged("Stand") do
		if m:IsA("Model") and m:GetAttribute("Index") == idx and m:IsDescendantOf(workspace) then
			return m
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- « TON STAND »
---------------------------------------------------------------------------
local tagGui: BillboardGui? = nil
local outline: Highlight? = nil

local function markStand()
	if tagGui then
		tagGui:Destroy()
		tagGui = nil
	end
	if outline then
		outline:Destroy()
		outline = nil
	end
	local stand = ownStand()
	if not stand then
		return
	end
	local anchor = stand:FindFirstChild("SignBoard", true) or stand.PrimaryPart or stand:FindFirstChildWhichIsA("BasePart", true)
	if not anchor or not anchor:IsA("BasePart") then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Name = "YourStandTag"
	g.Adornee = anchor
	g.Size = UDim2.fromOffset(240, 64)
	g.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	g.MaxDistance = 400
	g.LightInfluence = 0
	g.ResetOnSpawn = false
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "⬇ TON STAND ⬇"
	t.TextScaled = true
	t.FontFace = HEAVY
	t.TextColor3 = GOLD
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Color3.fromRGB(70, 35, 10)
	t.Parent = g
	g.Parent = player:WaitForChild("PlayerGui")
	tagGui = g

	local h = Instance.new("Highlight")
	h.Name = "YourStandOutline"
	h.Adornee = stand
	h.FillTransparency = 1
	h.OutlineColor = GOLD
	h.OutlineTransparency = 0.25
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = player:WaitForChild("PlayerGui")
	outline = h

	-- Petit rebond, pour qu'on le repère d'un coup d'œil
	task.spawn(function()
		while tagGui == g do
			g.StudsOffsetWorldSpace = Vector3.new(0, 5.5 + math.sin(os.clock() * 2.4) * 0.5, 0)
			RunService.Heartbeat:Wait()
		end
	end)
end

---------------------------------------------------------------------------
-- Parcours : bac → stand → boutique
---------------------------------------------------------------------------
type Step = { title: string, color: Color3, target: () -> Vector3?, skip: () -> boolean, done: (Vector3, Vector3) -> boolean }

local function near(target: Vector3, pos: Vector3): boolean
	return (Vector3.new(target.X, pos.Y, target.Z) - pos).Magnitude < REACHED
end

local STEPS: { Step } = {
	{
		title = "🧽 BAC DE NETTOYAGE",
		color = Color3.fromRGB(120, 220, 255),
		target = function()
			local p = tagged("CleaningStation")
			return if p and p:IsA("BasePart") then p.Position + Vector3.new(0, 3, 0) else nil
		end,
		skip = function()
			return ((player:GetAttribute("PendingCount") :: number?) or 0) == 0
		end,
		done = function()
			return ((player:GetAttribute("PendingCount") :: number?) or 0) == 0
		end,
	},
	{
		title = "⭐ TON STAND",
		color = GOLD,
		target = function()
			local s = ownStand()
			return if s then s:GetPivot().Position + Vector3.new(0, 6, 0) else nil
		end,
		skip = function()
			return ownStand() == nil
		end,
		done = near,
	},
	{
		title = "🛒 BOUTIQUE",
		color = Color3.fromRGB(255, 140, 120),
		target = function()
			local p = tagged("ShopCounter")
			return if p and p:IsA("BasePart") then p.Position + Vector3.new(0, 4, 0) else nil
		end,
		skip = function()
			return false
		end,
		done = near,
	},
}

local step = 0 -- 0 = pas de parcours en cours
local started = 0
local markers: { ScreenMarker.Marker } = {}

local function startRoute()
	step = 1
	started = os.clock()
end

local function toast(text: string)
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if Hud.toast then
		Hud.toast(text, "info")
	end
end

local function pendingCount(): number
	return (player:GetAttribute("PendingCount") :: number?) or 0
end

-- Bouton « 📍 BAC » de la colonne du port : relance le repère vers le bac (sprint 03A.1)
function PortGuide.locate(what: string)
	if what == "clean" and pendingCount() > 0 then
		startRoute()
		toast(`🧽 {pendingCount()} trouvaille{if pendingCount() > 1 then "s" else ""} à nettoyer : suis le repère bleu jusqu'au bac !`)
	end
end

-- Près de sa propriété ou de la zone de test, le joueur gère ses affaires : le grand repère
-- « EMBARQUE » s'efface pour ne rien masquer (sprint 03A.1).
local BUSY_RADIUS = 30
local function busyNear(pos: Vector3): boolean
	local idx = player:GetAttribute("Display")
	if idx then
		for _, m in CollectionService:GetTagged("Stand") do
			if m:IsA("Model") and m:GetAttribute("Index") == idx and m:IsDescendantOf(workspace) then
				if (m:GetPivot().Position - pos).Magnitude < BUSY_RADIUS then
					return true
				end
				break
			end
		end
	end
	local zone = workspace:FindFirstChild("DevTestZone")
	local pad = zone and zone:FindFirstChild("Pad")
	return pad ~= nil and pad:IsA("BasePart") and (pad.Position - pos).Magnitude < BUSY_RADIUS
end

local function nearestDock(pos: Vector3): Vector3?
	local lobby = workspace:FindFirstChild("Lobby")
	local docks = lobby and lobby:FindFirstChild("Shuttles", true)
	local best: Vector3? = nil
	local distance = math.huge
	if docks then
		for _, post in docks:GetChildren() do
			if post.Name ~= "BoardPost" or not post:IsA("BasePart") then continue end
			local prompt = post:FindFirstChildOfClass("ProximityPrompt")
			local d = (post.Position - pos).Magnitude
			if prompt and prompt.Enabled and d < distance then
				distance, best = d, post.Position
			end
		end
	end
	return best
end

function PortGuide.start()
	local dock = ScreenMarker.new(Color3.fromRGB(105, 235, 255), "EMBARQUE", 18)
	local busy = false
	local nextBusy = 0
	local nextScan = 0
	local destination: Vector3? = nil
	for i, s in STEPS do
		markers[i] = ScreenMarker.new(s.color, s.title, 24)
	end
	player:GetAttributeChangedSignal("Display"):Connect(markStand)
	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby", 30)
		markStand()
		-- Avec le streaming, le stand peut arriver après nous : on réessaie tant qu'il manque
		if lobby then
			lobby.DescendantAdded:Connect(function(d)
				if not tagGui and d.Name == "SignBoard" then
					task.defer(markStand)
				end
			end)
		end
	end)

	-- Parcours à la première arrivée (menu fermé) et à chaque retour d'expédition
	local menuSeen = false
	local lastStatus = player:GetAttribute("Status")
	-- Retour d'expédition avec des objets sales : une annonce courte, une fois le bilan fermé
	-- (la fenêtre de nettoyage ne s'ouvre plus d'elle-même, sprint 03A.1)
	local announce = false
	local function tryAnnounce()
		if not announce or inRun() or player:GetAttribute("SummaryOpen") or player:GetAttribute("MenuLift") then
			return
		end
		announce = false
		local n = pendingCount()
		if n > 0 then
			toast(`🧽 {n} trouvaille{if n > 1 then "s" else ""} à nettoyer ! Suis le repère jusqu'au bac.`)
		end
	end
	player:GetAttributeChangedSignal("Status"):Connect(function()
		local now = player:GetAttribute("Status")
		if lastStatus == "active" and now ~= "active" then
			startRoute()
			announce = true
			task.delay(1.5, tryAnnounce)
		end
		lastStatus = now
	end)
	player:GetAttributeChangedSignal("SummaryOpen"):Connect(function()
		task.delay(0.5, tryAnnounce)
	end)
	-- Le repère du bac donne le nombre d'objets en attente
	local function bacTitle()
		local n = pendingCount()
		markers[1].title.Text = if n > 0 then `🧽 BAC · {n} À NETTOYER` else STEPS[1].title
	end
	player:GetAttributeChangedSignal("PendingCount"):Connect(bacTitle)
	bacTitle()
	-- Arrivée au port avec des objets déjà en attente (lieu « port » après une partie, ou
	-- reconnexion) : même annonce, quand le menu d'accueil est fermé
	task.delay(4, function()
		if pendingCount() > 0 and not inRun() then
			if step == 0 then
				startRoute()
			end
			announce = true
			tryAnnounce()
		end
	end)
	player:GetAttributeChangedSignal("MenuLift"):Connect(function()
		task.delay(0.8, tryAnnounce)
	end)
	player:GetAttributeChangedSignal("MenuLift"):Connect(function()
		if player:GetAttribute("MenuLift") then
			menuSeen = true
		elseif menuSeen and step == 0 and not inRun() then
			startRoute()
		end
	end)

	RunService.RenderStepped:Connect(function()
		for _, m in markers do
			m:hide()
		end
		dock:hide()
		local first = player:GetAttribute("Runs") == 0 and pendingCount() == 0
		local hidden = inRun() or player:GetAttribute("MenuLift") or player:GetAttribute("Boat")
			or player:GetAttribute("Party") or player:GetAttribute("SummaryOpen") or player:GetAttribute("CleaningOpen")
			or player:GetAttribute("WindowOpen")
		local pos = if player.Character then player.Character:GetPivot().Position else nil
		if pos and os.clock() >= nextBusy then
			busy = busyNear(pos)
			nextBusy = os.clock() + 0.3
		end
		-- Devant sa propriété, le grand « TON STAND » cacherait les objets exposés : seul le
		-- contour doré reste (sprint 03A.1)
		if tagGui then tagGui.Enabled = not hidden and not first and not busy end
		if outline then outline.Enabled = not hidden and (not first or busy) end
		if first or hidden then
			if first and not hidden and not busy and pos then
				if os.clock() >= nextScan then
					destination = nearestDock(pos)
					nextScan = os.clock() + 0.3
				end
				if destination and (destination - pos).Magnitude > 8 then
					dock:place(destination + Vector3.new(0, 3, 0), `{math.ceil((destination - pos).Magnitude * STUD_M)} m`)
				end
			end
			return
		end
		if step == 0 then
			return
		end
		if os.clock() - started > ROUTE_TIMEOUT then
			step = 0
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		-- Étapes sautées ou déjà faites
		while step > 0 and step <= #STEPS do
			local s = STEPS[step]
			local target = s.target()
			if s.skip() or not target or s.done(target, root.Position) then
				step += 1
			else
				break
			end
		end
		if step > #STEPS then
			step = 0
			return
		end
		local target = STEPS[step].target() :: Vector3
		if step == 2 and tagGui then
			-- Le panneau « TON STAND » se voit déjà : le repère d'écran ne sert que hors champ
			local _, onScreen = workspace.CurrentCamera:WorldToViewportPoint(target)
			if onScreen then
				return
			end
		end
		local dist = (target - root.Position).Magnitude * STUD_M
		markers[step]:place(target, `{math.floor(dist + 0.5)} m`)
	end)
end

return PortGuide
