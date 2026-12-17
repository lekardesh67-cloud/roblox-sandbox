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

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local Progression = require(Config:WaitForChild("Progression"))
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
			info.Text = `{Progression.title(lv)} · niv. {lv}` .. (if special then `  ·  ★ {special}` else "") .. (if likes > 0 then `   👍 {likes}` else "")
		end
		if rate then
			local r = (owner:GetAttribute("StandRate") :: number?) or 0
			local shown = if r >= 10 then tostring(math.floor(r + 0.5)) else tostring(r)
			rate.Text = if r > 0 then `+{shown} cr/min` else "Pas encore d'objet exposé"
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

-- Objets exposés : un modèle par emplacement occupé, à la bonne variante
local function refreshItems(s: Stand)
	if s.shown then
		s.shown:Destroy()
		s.shown = nil
	end
	local owner = s.owner
	local c = owner and Profile.coll(owner)
	local slots = if owner then Collection.slots(owner) else 0
	for slot, pad in s.slots do
		pad.Color = if slot <= slots then SLOT_FREE else SLOT_LOCKED
		pad.Transparency = if slot <= slots then 0 else 0.4
	end
	if not owner or not c then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Shown"
	for _, e in c.stand do
		local pad = e.s and s.slots[e.s]
		local def = Items.get(e.id)
		if pad and def and (e.s :: number) <= slots then
			local style = (Items.Rarities :: any)[def.rarity] or Items.Rarities.Common
			local m = ItemModels.build(e.id, style.color)
			m.Name = e.id
			ItemStyle.variant(m, e.v)
			ItemStyle.fit(m, 1.15)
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

local function refresh(s: Stand)
	refreshSign(s)
	refreshItems(s)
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

local function prompt(part: BasePart, name: string, action: string, object: string, tag: string, handler: (Player) -> ())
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
end

function Displays.init(port: Model)
	for _, model in CollectionService:GetTagged("Stand") do
		if model:IsA("Model") and model:IsDescendantOf(port) then
			local s: Stand = { index = model:GetAttribute("Index") :: number, model = model, slots = {}, till = nil, owner = nil, likes = {}, shown = nil }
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
			prompt(s.till, "CollectPrompt", "Récupérer la caisse", "Ton stand", "OwnerPrompt", function(player)
				if s.owner ~= player then
					return
				end
				local amount = Collection.collect(player)
				if amount > 0 then
					say(player, `+{amount} cr récupérés à la caisse de ton stand`, "good")
					Net.get(Net.Names.Sfx):FireClient(player, "Coins")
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
		for _, attr in { "AccountLevel", "Till", "StandRate", "SpecialTitle" } do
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

return Displays
