--!strict
-- Stands du marché du port : chaque joueur reçoit le sien à l'arrivée (attribut joueur
-- Display, attribut OwnerId sur le stand). On y voit les objets qu'il expose (modèles 3D,
-- doré ou arc-en-ciel), son nom, son titre et son revenu par minute, sa caisse.
--   Caisse : le propriétaire la vide en la touchant.     👍 : un par visiteur et par stand.
--   Le stand le plus aimé du serveur brille. Pas d'échange, pas de vol.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local Progression = require(Config:WaitForChild("Progression"))
local CollectionCfg = require(Config:WaitForChild("Collection"))
local ItemStyle = require(Shared:WaitForChild("ItemStyle"))
local Net = require(Shared:WaitForChild("Net"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Collection = require(script.Parent:WaitForChild("Collection"))

local Displays = {}

type Stand = {
	index: number,
	model: Model,
	slots: { [number]: BasePart },
	till: BasePart?,
	owner: Player?,
	likes: { [number]: boolean }, -- UserId des visiteurs qui ont aimé
	shown: Folder?,
	units: { Model }, -- meubles Display1..5 (4 emplacements chacun)
	hidden: Folder, -- meubles pas encore débloqués, hors du monde
	decorOwner: Player?, -- propriétaire et niveau du décor posé (animation de construction)
	decorTier: number?,
	decorLoaded: boolean?, -- décor posé profil chargé : une hausse ensuite est un achat
	board: BasePart?, -- panneau d'amélioration devant la propriété
}

local stands: { Stand } = {}
local rainbowModels: { Model } = {}
local notify = Net.get(Net.Names.Notify)
local collEvent = Net.get(Net.Names.CollEvent)

local SLOT_FREE = Color3.fromRGB(120, 30, 40)
local SLOT_LOCKED = Color3.fromRGB(46, 44, 48)
local SIGN_WOOD = Color3.fromRGB(70, 48, 30)
local SIGN_GOLD = Color3.fromRGB(226, 178, 68)

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

local function standOf(player: Player): Stand?
	for _, s in stands do
		if s.owner == player then
			return s
		end
	end
	return nil
end

local function likeCount(s: Stand): number
	local n = 0
	for _ in s.likes do
		n += 1
	end
	return n
end

local function signParts(s: Stand): (TextLabel?, TextLabel?, TextLabel?, TextLabel?, BasePart?)
	local anchor = s.model:FindFirstChild("SignAnchor")
	local sign = anchor and anchor:FindFirstChild("Sign")
	local board = s.model:FindFirstChild("SignBoard") :: BasePart?
	local boardText = board and board:FindFirstChild("BoardGui") and (board :: any).BoardGui:FindFirstChild("Text")
	return sign and sign:FindFirstChild("Title") :: TextLabel?, sign and sign:FindFirstChild("Info") :: TextLabel?, sign and sign:FindFirstChild("Rate") :: TextLabel?, boardText, board
end

-- Panneau des travaux (sprint 03A.1) : niveau de la propriété et prochaine construction,
-- lisible par tous ; seul le propriétaire peut l'utiliser (invite → fenêtre d'amélioration).
local function boardGui(board: BasePart): (TextLabel, TextLabel, TextLabel)
	local gui = board:FindFirstChild("UpgradeGui") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "UpgradeGui"
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 60
		g.LightInfluence = 0.3
		g.MaxDistance = 60
		local function line(name: string, y: number, h: number, color: Color3)
			local t = Instance.new("TextLabel")
			t.Name = name
			t.BackgroundTransparency = 1
			t.Position = UDim2.fromScale(0.05, y)
			t.Size = UDim2.fromScale(0.9, h)
			t.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
			t.TextScaled = true
			t.TextColor3 = color
			t.Text = ""
			t.Parent = g
		end
		line("Head", 0.06, 0.3, Color3.fromRGB(255, 226, 120))
		line("Level", 0.38, 0.24, Color3.fromRGB(255, 244, 220))
		line("Next", 0.66, 0.26, Color3.fromRGB(150, 255, 200))
		g.Parent = board
		gui = g
	end
	local g = gui :: SurfaceGui
	return g:FindFirstChild("Head") :: TextLabel, g:FindFirstChild("Level") :: TextLabel, g:FindFirstChild("Next") :: TextLabel
end

local function refreshBoard(s: Stand)
	local board = s.board
	if not board or board.Name == "SignBoard" then
		return
	end
	local head, level, nextLine = boardGui(board)
	local owner = s.owner
	if not owner then
		head.Text = "🔨 TRAVAUX"
		level.Text = `Propriété n° {s.index} · libre`
		nextLine.Text = ""
		return
	end
	local lvl = Collection.level(owner)
	local def = CollectionCfg.property(lvl)
	local nextDef = CollectionCfg.Property[lvl + 1]
	head.Text = if nextDef then "🔨 AMÉLIORER" else "★ PROPRIÉTÉ COMPLÈTE"
	level.Text = `{string.rep("★", lvl)} {def.name} · {def.slots} places`
	if nextDef then
		local score = (owner:GetAttribute("StandScore") :: number?) or 0
		nextLine.Text = if score >= nextDef.prestige then `→ {nextDef.name} : prête !` else `→ {nextDef.name} · prestige {score}/{nextDef.prestige}`
		nextLine.TextColor3 = if score >= nextDef.prestige then Color3.fromRGB(150, 255, 200) else Color3.fromRGB(255, 214, 120)
	else
		nextLine.Text = "Musée des trésors"
		nextLine.TextColor3 = Color3.fromRGB(255, 214, 120)
	end
end

-- Enseigne, panneau, caisse
local function refreshSign(s: Stand)
	local title, info, rate, boardText, board = signParts(s)
	local owner = s.owner
	if owner then
		local lv = (owner:GetAttribute("AccountLevel") :: number?) or 1
		local special = owner:GetAttribute("SpecialTitle") :: string?
		local likes = likeCount(s)
		if title then
			title.Text = string.upper(owner.DisplayName)
		end
		if info then
			local c = Profile.coll(owner)
			local total = if c then c.likes or 0 else likes
			info.Text = `{Progression.title(lv)} · niv. {lv}` .. (if special then `  ·  ★ {special}` else "") .. (if total > 0 then `   👍 {total}` else "")
		end
		if rate then
			local r = (owner:GetAttribute("StandRate") :: number?) or 0
			local shown = if r >= 10 then tostring(math.floor(r + 0.5)) else tostring(r)
			local tierIdx = Collection.level(owner)
			local tierName = string.rep("★", tierIdx) .. " " .. CollectionCfg.property(tierIdx).name
			rate.Text = (if r > 0 then `+{shown} cr/min` else "Pas encore d'objet exposé") .. `  ·  {tierName}`
		end
		if boardText then
			boardText.Text = `N° {s.index} · {string.upper(owner.DisplayName)}`
		end
		if board then
			board.Color = if special then SIGN_GOLD else SIGN_WOOD
			board.Material = if special then Enum.Material.Foil else Enum.Material.Wood
		end
	else
		if title then
			title.Text = `STAND N° {s.index}`
		end
		if info then
			info.Text = "Libre"
		end
		if rate then
			rate.Text = ""
		end
		if boardText then
			boardText.Text = `N° {s.index} · LIBRE`
		end
		if board then
			board.Color = SIGN_WOOD
			board.Material = Enum.Material.Wood
		end
	end
	local signGui = s.model:FindFirstChild("SignAnchor") and (s.model :: any).SignAnchor:FindFirstChild("Sign")
	if signGui then
		signGui.Enabled = owner ~= nil -- stands libres : pas d'enseigne flottante
	end
	local till = s.till
	local gui = till and till:FindFirstChild("TillGui")
	local amount = gui and gui:FindFirstChild("Amount") :: TextLabel?
	if amount then
		amount.Text = if owner then `💰 {(owner:GetAttribute("Till") :: number?) or 0} cr` else "💰 —"
	end
	if gui then
		(gui :: BillboardGui).Enabled = owner ~= nil
	end
	local collect = till and till:FindFirstChild("CollectPrompt") :: ProximityPrompt?
	if collect and owner then
		collect.ObjectText = `Caisse : {(owner:GetAttribute("Till") :: number?) or 0} cr`
	end
	refreshBoard(s)
end

-- Le stand le plus aimé du serveur brille (au moins un 👍)
local function refreshGlow()
	local best: Stand? = nil
	local bestN = 0
	for _, s in stands do
		local n = if s.owner then likeCount(s) else 0
		if n > bestN then
			best, bestN = s, n
		end
	end
	for _, s in stands do
		local on = s == best
		local glow = s.model:FindFirstChild("LikedGlow")
		if on and not glow then
			local anchor = s.model:FindFirstChild("SignAnchor") :: BasePart?
			if anchor then
				local folder = Instance.new("Folder")
				folder.Name = "LikedGlow"
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 214, 120)
				light.Brightness = 2.2
				light.Range = 18
				light.Parent = anchor
				light:SetAttribute("LikedGlow", true)
				local sparkle = Instance.new("ParticleEmitter")
				sparkle.Rate = 10
				sparkle.Lifetime = NumberRange.new(1, 2)
				sparkle.Speed = NumberRange.new(0.5, 1.5)
				sparkle.SpreadAngle = Vector2.new(180, 180)
				sparkle.Size = NumberSequence.new(0.3, 0)
				sparkle.LightEmission = 1
				sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120))
				sparkle.Parent = anchor
				sparkle:SetAttribute("LikedGlow", true)
				folder.Parent = s.model
			end
		elseif not on and glow then
			glow:Destroy()
			local anchor = s.model:FindFirstChild("SignAnchor")
			for _, d in if anchor then anchor:GetChildren() else {} do
				if d:GetAttribute("LikedGlow") then
					d:Destroy()
				end
			end
		end
		for _, name in { "ShelfGlow1", "ShelfGlow2" } do
			local g = s.model:FindFirstChild(name) :: BasePart?
			if g then
				g.Color = if on then Color3.fromRGB(255, 220, 110) else Color3.fromRGB(255, 196, 130)
				g.Transparency = if on then 0.1 else 0.45
			end
		end
	end
end

-- Meubles d'exposition (Display1..5, 4 emplacements chacun) : un meuble n'apparaît que
-- lorsqu'au moins un de ses emplacements est débloqué. Les autres attendent hors du monde.
local function refreshUnits(s: Stand, slots: number)
	for k, unit in s.units do
		local needed = slots > (k - 1) * 4 or k == 1
		unit.Parent = if needed then s.model else s.hidden
	end
end

-- Objets exposés : un modèle par emplacement occupé, à la bonne variante
local function refreshItems(s: Stand, demo: { entries: { any }, slots: number }?)
	if s.shown then
		s.shown:Destroy()
		s.shown = nil
	end
	local owner = s.owner
	local c = owner and Profile.coll(owner)
	local slots = if demo then demo.slots elseif owner then Collection.slots(owner) else 0
	refreshUnits(s, if demo or owner then slots else 4)
	for slot, pad in s.slots do
		pad.Color = if slot <= slots then SLOT_FREE else SLOT_LOCKED
		pad.Transparency = if slot <= slots then 0 else 0.4
	end
	local entries = if demo then demo.entries elseif owner and c then c.stand else nil
	if not entries then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Shown"
	for _, e in entries do
		local pad = e.s and s.slots[e.s]
		local def = Items.get(e.id)
		if pad and def and (e.s :: number) <= slots then
			local style = (Items.Rarities :: any)[def.rarity] or Items.Rarities.Common
			local m = ItemModels.build(e.id, style.color)
			m.Name = e.id
			ItemStyle.variant(m, e.v)
			ItemStyle.fit(m, (pad:GetAttribute("Fit") :: number?) or 1.15)
			-- Objets exposés : pas d'ombre portée (invisible à cette taille, et la moitié du coût
			-- de rendu quand 20 propriétés exposent 20 objets)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false
				end
			end
			m:PivotTo(CFrame.new(pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)) * pad.CFrame.Rotation)
			-- Liseré de rareté sous l'objet
			local strip = Instance.new("Part")
			strip.Name = "RarityStrip"
			strip.Anchored = true
			strip.CanCollide = false
			strip.CanQuery = false
			strip.CanTouch = false
			strip.CastShadow = false
			strip.Material = Enum.Material.Neon
			strip.Color = style.color
			strip.Size = Vector3.new(0.9, 0.03, 0.06)
			strip.CFrame = pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + 0.01, -0.4)
			strip.Parent = m
			if e.v ~= "normal" then
				local sparkle = Instance.new("ParticleEmitter")
				sparkle.Rate = if e.v == "rainbow" then 10 else 5
				sparkle.Lifetime = NumberRange.new(0.6, 1.2)
				sparkle.Speed = NumberRange.new(0.3, 1)
				sparkle.SpreadAngle = Vector2.new(180, 180)
				sparkle.Size = NumberSequence.new(0.15, 0)
				sparkle.LightEmission = 1
				sparkle.Color = if e.v == "gold" then ColorSequence.new(Color3.fromRGB(255, 220, 100)) else ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 160)), ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 100, 255)) })
				sparkle.Parent = strip
			end
			if e.v == "rainbow" then
				table.insert(rainbowModels, m)
			end
			m.Parent = folder
		end
	end
	folder.Parent = s.model
	s.shown = folder
end

-- Décor du palier (cumulatif) : calques construits dans Studio (assets/server/StandTiers.rbxm,
-- Tier2..Tier5), posés sur le repère TierOrigin de la propriété et recolorés à son accent.
-- Sans calques (ancien port), le stand garde son décor de base.
local CREAM = Color3.fromRGB(255, 244, 220)
local tierTemplates: Folder? = nil

-- Un calque n'est utilisable que s'il a son repère Origin. La synchronisation Rojo (rojo
-- serve) perd les références comme PrimaryPart : on ne s'y fie jamais, on remet Origin en
-- PrimaryPart à chaque pose (sprint 03A.1, décalages de 4,5 à 10,8 studs sinon).
local function validLayer(t: Instance?): boolean
	if not t or not t:IsA("Model") then
		return false
	end
	local origin = t:FindFirstChild("Origin")
	return origin ~= nil and origin:IsA("BasePart")
end

local function templates(): Folder?
	if not tierTemplates then
		local assets = ServerStorage:FindFirstChild("StudioAssets")
		tierTemplates = assets and assets:FindFirstChild("StandTiers") :: Folder?
		if tierTemplates then
			for n = 2, #CollectionCfg.Property do
				if not validLayer(tierTemplates:FindFirstChild(`Tier{n}`)) then
					warn(`[Displays] Calque Tier{n} absent ou sans pièce Origin : ce niveau n'aura pas de décor.`)
				end
			end
			-- Copie pour l'aperçu des clients (panneau d'amélioration), une seule fois
			if not ReplicatedStorage:FindFirstChild("StandTierPreview") then
				local copy = tierTemplates:Clone()
				copy.Name = "StandTierPreview"
				copy.Parent = ReplicatedStorage
			end
		end
	end
	return tierTemplates
end

-- Pose un calque cloné sur le repère de la propriété, Origin sur TierOrigin
local function placeLayer(layer: Model, origin: BasePart)
	layer.PrimaryPart = layer:FindFirstChild("Origin") :: BasePart
	layer:PivotTo(origin.CFrame)
end

local function paint(root: Instance, accent: Color3)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if d:HasTag("Accent") then
				d.Color = accent
			elseif d:HasTag("AccentSoft") then
				d.Color = accent:Lerp(CREAM, 0.6)
			end
			-- Ornements sans ombre portée (coût de rendu) : même seuil que le village (40 studs³)
			if d.Size.X * d.Size.Y * d.Size.Z < 40 then
				d.CastShadow = false
			end
		end
	end
end

local portEvent = Net.get(Net.Names.PortEvent)

local function refreshDecor(s: Stand, forced: number?)
	local old = s.model:FindFirstChild("TierDecor")
	local owner = s.owner
	local tier = forced or (if owner then Collection.level(owner) else 1)
	local oldTier = if old then (old:GetAttribute("Tier") :: number?) or 1 else 1
	if old and oldTier == tier then
		return
	end
	-- Construction en direct : même propriétaire, niveau supérieur (achat au panneau)
	local built = not forced and owner ~= nil and s.decorOwner == owner and s.decorLoaded == true and tier > (s.decorTier or 1)
	s.decorOwner = owner
	s.decorTier = tier
	s.decorLoaded = owner ~= nil and Profile.isLoaded(owner)
	if old then
		old:Destroy()
	end
	-- Enseigne flottante plus haute quand le portique Art déco apparaît (niveau 4 et plus)
	local anchor = s.model:FindFirstChild("SignAnchor")
	local signGui = anchor and anchor:FindFirstChild("Sign") :: BillboardGui?
	if signGui then
		signGui.StudsOffset = if tier >= 4 then Vector3.new(0, 7.2, 0) else Vector3.zero
	end
	local origin = s.model:FindFirstChild("TierOrigin") :: BasePart?
	local source = templates()
	if built then
		-- Annoncé avant la pose : les clients masquent les nouvelles pièces dès leur arrivée
		-- et les font apparaître de bas en haut (PortMood)
		portEvent:FireAllClients({ type = "built", index = s.index, tier = tier, from = oldTier })
	end
	if tier < 2 or not origin or not source then
		return
	end
	local accent = (s.model:GetAttribute("Accent") :: Color3?) or Color3.fromRGB(244, 119, 104)
	local folder = Instance.new("Folder")
	folder.Name = "TierDecor"
	folder:SetAttribute("Tier", tier)
	for n = 2, tier do
		local t = source:FindFirstChild(`Tier{n}`)
		if validLayer(t) then
			local layer = (t :: Model):Clone()
			placeLayer(layer, origin)
			paint(layer, accent)
			layer:SetAttribute("Tier", n)
			layer.Parent = folder
		end
	end
	folder.Parent = s.model
end

local function refresh(s: Stand)
	refreshSign(s)
	refreshItems(s)
	refreshDecor(s)
end

local function assign(player: Player)
	if standOf(player) then
		return
	end
	for _, s in stands do
		if not s.owner then
			s.owner = player
			s.likes = {}
			s.model:SetAttribute("OwnerId", player.UserId)
			player:SetAttribute("Display", s.index)
			refresh(s)
			return
		end
	end
end

local function release(player: Player)
	for _, s in stands do
		if s.owner == player then
			s.owner = nil
			s.likes = {}
			s.model:SetAttribute("OwnerId", nil)
			refresh(s)
		end
		s.likes[player.UserId] = nil
	end
	refreshGlow()
end

-- Stand d'un joueur (modèle), pour d'autres modules
function Displays.slotOf(player: Player): Model?
	local s = standOf(player)
	return if s then s.model else nil
end

local function prompt(part: BasePart, name: string, action: string, object: string, tag: string, handler: (Player) -> ()): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Parent = part
	p:AddTag(tag) -- le client n'affiche que les invites qui le concernent (StandPrompts)
	p.Triggered:Connect(handler)
	return p
end

function Displays.init(port: Model)
	-- Meubles pas encore débloqués : rangés ici (serveur seulement), remis en place au besoin
	local hiddenRoot = Instance.new("Folder")
	hiddenRoot.Name = "StandUnitsHidden"
	hiddenRoot.Parent = ServerStorage
	for _, model in CollectionService:GetTagged("Stand") do
		if model:IsA("Model") and model:IsDescendantOf(port) then
			local hidden = Instance.new("Folder")
			hidden.Name = `Stand{model:GetAttribute("Index")}`
			hidden.Parent = hiddenRoot
			local s: Stand = { index = model:GetAttribute("Index") :: number, model = model, slots = {}, till = nil, owner = nil, likes = {}, shown = nil, units = {}, hidden = hidden }
			for k = 1, 5 do
				local unit = model:FindFirstChild(`Display{k}`)
				if unit and unit:IsA("Model") then
					table.insert(s.units, unit)
				end
			end
			for _, pad in model:GetDescendants() do
				if pad:IsA("BasePart") and pad:HasTag("StandSlot") then
					s.slots[pad:GetAttribute("Slot") :: number] = pad
				elseif pad:IsA("BasePart") and pad:HasTag("StandTill") then
					s.till = pad
				end
			end
			table.insert(stands, s)
		end
	end
	table.sort(stands, function(a, b)
		return a.index < b.index
	end)

	for _, s in stands do
		local counter = s.model:FindFirstChild("CounterTop") :: BasePart?
		if s.till then
			local collect = prompt(s.till, "CollectPrompt", "Récupérer la caisse", "Ton stand", "OwnerPrompt", function(player)
				if s.owner ~= player then
					return
				end
				local amount = Collection.collect(player)
				if amount > 0 then
					say(player, `+{amount} cr récupérés à la caisse de ton stand`, "good")
					Net.get(Net.Names.Sfx):FireClient(player, "Coins")
				end
			end)
			-- La caisse est posée sur le comptoir, à côté de « Gérer mon stand » : avec la même
			-- touche, Roblox n'affiche qu'une des deux invites et la caisse restait souvent
			-- cachée (sprint 03A.1). Elle a donc sa touche (R) et s'affiche toujours, un peu
			-- plus haut à l'écran.
			collect.KeyboardKeyCode = Enum.KeyCode.R
			collect.GamepadKeyCode = Enum.KeyCode.ButtonY
			collect.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			collect.UIOffset = Vector2.new(0, -72)
		end
		-- Panneau des travaux (sprint 03A.1) : sans panneau dans l'export, l'enseigne de la
		-- façade porte l'invite (ancien port)
		local board = (s.model:FindFirstChild("UpgradeBoard", true) or s.model:FindFirstChild("SignBoard")) :: BasePart?
		s.board = board
		if board then
			prompt(board, "UpgradePrompt", "Améliorer ma propriété", "Panneau des travaux", "OwnerPrompt", function(player)
				if s.owner == player then
					collEvent:FireClient(player, { type = "open", screen = "upgrade" })
				end
			end)
		end
		-- Lutrin des collections (village v6) : le propriétaire consulte son catalogue sur place
		local book = s.model:FindFirstChild("LecternDesk", true) :: BasePart?
		if book then
			prompt(book, "CatalogPrompt", "Consulter mes collections", "Lutrin", "OwnerPrompt", function(player)
				if s.owner == player then
					collEvent:FireClient(player, { type = "open", screen = "catalog" })
				end
			end)
		end
		if counter then
			prompt(counter, "ManagePrompt", "Gérer mon stand", "Réserve et emplacements", "OwnerPrompt", function(player)
				if s.owner == player then
					collEvent:FireClient(player, { type = "open", screen = "stand" })
				end
			end)
			prompt(counter, "LikePrompt", "👍 J'aime ce stand", "Stand", "VisitorPrompt", function(player)
				local owner = s.owner
				if not owner or owner == player then
					return
				end
				if s.likes[player.UserId] then
					say(player, `Tu as déjà aimé le stand de {owner.DisplayName}.`, "info")
					return
				end
				s.likes[player.UserId] = true
				Collection.addLike(owner)
				say(player, `👍 envoyé à {owner.DisplayName} !`, "good")
				say(owner, `👍 {player.DisplayName} aime ton stand !`, "good")
				refreshSign(s)
				refreshGlow()
			end)
		end
		refresh(s)
	end

	Collection.onChanged(function(player)
		local s = standOf(player)
		if s then
			refresh(s)
		end
	end)
	local function watch(player: Player)
		for _, attr in { "AccountLevel", "Till", "StandRate", "SpecialTitle", "StandTier", "StandScore" } do
			player:GetAttributeChangedSignal(attr):Connect(function()
				local s = standOf(player)
				if s then
					refreshSign(s)
				end
			end)
		end
		assign(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	-- Objets arc-en-ciel : couleur animée (quelques pièces, 10 fois par seconde)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local t = os.clock()
		for i = #rainbowModels, 1, -1 do
			local m = rainbowModels[i]
			if m.Parent then
				ItemStyle.rainbow(m, t)
			else
				table.remove(rainbowModels, i)
			end
		end
	end)
end


-- Studio seulement (DebugHook « showcase ») : habille les stands libres comme une vraie
-- propriété, au palier voulu et avec count objets exposés, pour juger le rendu et mesurer
-- le cas maximal (20 propriétés × 20 objets). index = un seul stand, sinon tous les stands libres.
function Displays.debugShowcase(tier: number, count: number, index: number?)
	local pool = {}
	for _, def in Items.List do
		table.insert(pool, def.id)
	end
	local variants = { "normal", "normal", "normal", "gold", "normal", "rainbow" }
	local n = 0
	for _, s in stands do
		if s.owner or (index and s.index ~= index) then
			continue
		end
		local entries = {}
		for k = 1, math.clamp(count, 0, 20) do
			table.insert(entries, { id = pool[(s.index * 7 + k) % #pool + 1], v = variants[(s.index + k) % #variants + 1], s = k })
		end
		local old = s.model:FindFirstChild("TierDecor")
		if old then
			old:Destroy()
		end
		refreshDecor(s, math.clamp(tier, 1, 5))
		refreshItems(s, { entries = entries, slots = math.clamp(count, 4, 20) })
		n += 1
	end
	return n
end

return Displays
