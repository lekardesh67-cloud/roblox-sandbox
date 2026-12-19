--!strict
-- Outils de test du port pour Cyrille (sprint 03A.1), remplaçant le prototype HubLootTest de
-- Codex. STUDIO UNIQUEMENT : hors Studio, init() ne fait rien (pas de zone, pas de remote).
--
-- Zone de test (workspace.DevTestZone) : trois trouvailles posées au sol, à ramasser avec
-- l'invite habituelle, puis à porter au bac de nettoyage comme au retour d'une expédition.
-- Menu F6 (client DevMenu) : objets, crédits, prestige, niveau de propriété, stand rempli,
-- remise à zéro.
--
-- Sécurité des données : la première action de test passe le profil du joueur en « profil
-- de test » (Profile.enterSandbox) : une dernière vraie sauvegarde est faite, puis plus rien
-- n'est écrit. Les tests modifient une copie en mémoire, perdue en quittant. Aucune
-- dépendance aux messages d'erreur du DataStore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local DevConfig = require(Config:WaitForChild("DevTools"))
local ItemStyle = require(Shared:WaitForChild("ItemStyle"))
local Net = require(Shared:WaitForChild("Net"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Collection = require(script.Parent:WaitForChild("Collection"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))

local DevTools = {}

local rng = Random.new()
local zone: Model? = nil
local ground = 0
local SPOTS = { Vector3.new(-5, 0, 0), Vector3.new(0, 0, 0), Vector3.new(5, 0, 0), Vector3.new(0, 0, 5) }
local STRIPE_A = Color3.fromRGB(255, 196, 61)
local STRIPE_B = Color3.fromRGB(46, 38, 34)

local function allowed(): boolean
	return RunService:IsStudio() and DevConfig.Enabled
end

local function say(player: Player, text: string, kind: string?)
	Net.get(Net.Names.Notify):FireClient(player, { text = text, kind = kind or "info" })
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- Hauteur du sol sous un point (le port peut changer de version)
local function groundAt(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	params.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -200, 0), params)
	return if hit then hit.Position.Y else 6.5
end

---------------------------------------------------------------------------
-- Zone de test
---------------------------------------------------------------------------

local function buildZone(): Model
	local c = DevConfig.ZoneCenter
	ground = groundAt(c.X, c.Z)
	local m = Instance.new("Model")
	m.Name = "DevTestZone"
	local base = CFrame.new(c.X, ground, c.Z)
	-- Dalle rayée façon chantier : bien visible, impossible à confondre avec le décor
	local pad = part(m, "Pad", Vector3.new(16, 0.2, 13), base * CFrame.new(0, 0.1, 0), Color3.fromRGB(64, 58, 54), Enum.Material.Concrete)
	pad.CanCollide = false
	for i = -3, 3 do
		local stripe = part(m, "Stripe", Vector3.new(1, 0.05, 13.4), base * CFrame.new(i * 2.3, 0.22, 0) * CFrame.Angles(0, math.rad(25), 0), if i % 2 == 0 then STRIPE_A else STRIPE_B)
		stripe.CanCollide = false
		stripe.CanQuery = false
	end
	-- Panneau
	local post = part(m, "SignPost", Vector3.new(0.4, 5, 0.4), base * CFrame.new(-7, 2.5, -5.6), Color3.fromRGB(112, 74, 46), Enum.Material.Wood)
	local board = part(m, "SignBoard", Vector3.new(6, 2.2, 0.3), base * CFrame.new(-7, 5.4, -5.6), STRIPE_A, Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	t.TextScaled = true
	t.TextColor3 = STRIPE_B
	t.Text = "🧪 ZONE DE TEST\nStudio · menu F6"
	t.Parent = gui
	gui.Parent = board
	local front = gui:Clone()
	front.Face = Enum.NormalId.Front
	front.Parent = board
	local _ = post
	-- Réapparition par l'invite du panneau aussi (sans passer par le menu)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Remettre les objets"
	prompt.ObjectText = "Zone de test"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	prompt.Triggered:Connect(function(player)
		DevTools.respawn()
		say(player, "🧪 Objets de test remis en place.", "info")
	end)
	m.Parent = workspace
	return m
end

-- Une trouvaille au sol (sale, comme sortie de l'hôtel) avec l'invite habituelle « Ramasser »
local function spawnItem(slot: number, item: { id: string, v: string, b: number, name: string })
	local z = zone
	if not z then
		return
	end
	local old = z:FindFirstChild(`Item{slot}`)
	if old then
		old:Destroy()
	end
	local def = Items.get(item.id)
	if not def then
		return
	end
	local style = (Items.Rarities :: any)[def.rarity] or Items.Rarities.Common
	local m = ItemModels.build(item.id, style.color)
	m.Name = `Item{slot}`
	ItemStyle.fit(m, 2.2)
	ItemStyle.mud(m, slot)
	local c = DevConfig.ZoneCenter
	local pos = Vector3.new(c.X, ground, c.Z) + SPOTS[slot]
	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + (pos + Vector3.new(0, size.Y / 2 + 0.25, 0) - cf.Position))
	local ring = part(m, "Ring", Vector3.new(0.1, 3.2, 3.2), CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2), style.color, Enum.Material.Neon)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.45
	ring.CanCollide = false
	ring.CanQuery = false
	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(150, 30)
	label.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	label.MaxDistance = 45
	label.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 0.25
	text.BackgroundColor3 = Color3.fromRGB(12, 30, 39)
	text.TextColor3 = style.color
	text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	text.TextSize = 17
	text.Text = `{item.name} · {style.label}`
	text.Parent = label
	label.Parent = ring
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ramasser"
	prompt.ObjectText = item.name
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = ring
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken or not allowed() or player:GetAttribute("Status") == "active" then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - pos).Magnitude > 12 then
			return
		end
		taken = true
		Profile.enterSandbox(player)
		Collection.debugAdd(player, { { id = item.id, v = item.v, b = item.b } })
		Net.get(Net.Names.Sfx):FireClient(player, "Pickup")
		local n = (player:GetAttribute("PendingCount") :: number?) or 0
		say(player, `🧪 {item.name} ramassé · {n} à nettoyer au bac`, "good")
		m:Destroy()
	end)
	m.Parent = z
end

function DevTools.respawn()
	for i, item in DevConfig.Items do
		spawnItem(i, item)
	end
end

local function spawnRarity(rarity: string): string?
	local pool = {}
	for _, def in Items.List do
		if def.rarity == rarity then
			table.insert(pool, def)
		end
	end
	if #pool == 0 then
		return nil
	end
	local def = pool[rng:NextInteger(1, #pool)]
	spawnItem(4, { id = def.id, v = "normal", b = def.maxValue, name = def.name })
	return def.name
end

---------------------------------------------------------------------------
-- Commandes du menu (client DevMenu). Toutes vérifiées ici, valeurs en liste blanche.
---------------------------------------------------------------------------

local function contains(list: { number }, v: any): boolean
	for _, x in list do
		if x == v then
			return true
		end
	end
	return false
end

local function run(player: Player, cmd: any, arg: any)
	if not allowed() or typeof(cmd) ~= "string" or not Profile.isLoaded(player) then
		return
	end
	if player:GetAttribute("Status") == "active" then
		say(player, "🧪 Outils de test : au port seulement.", "bad")
		return
	end
	Profile.enterSandbox(player)
	if cmd == "respawn" then
		DevTools.respawn()
		say(player, "🧪 Les trois trouvailles sont revenues dans la zone de test.", "info")
	elseif cmd == "rare" or cmd == "mythic" then
		local name = spawnRarity(if cmd == "rare" then "Rare" else "Mythic")
		if name then
			say(player, `🧪 {name} posé dans la zone de test.`, "good")
		end
	elseif cmd == "credits" and contains(DevConfig.Credits, arg) then
		player:SetAttribute("Credits", ((player:GetAttribute("Credits") :: number?) or 0) + arg)
		say(player, `🧪 +{arg} crédits de test`, "good")
	elseif cmd == "prestige" and contains(DevConfig.Prestige, arg) then
		Collection.debugPrestige(player, arg)
		say(player, `🧪 +{arg} prestige de test`, "good")
	elseif cmd == "level" and typeof(arg) == "number" and arg >= 1 and arg <= 5 and arg == arg // 1 then
		Collection.debugSetLevel(player, arg)
		say(player, `🧪 Propriété au niveau {arg}`, "info")
	elseif cmd == "fill" then
		local n = Collection.debugFill(player)
		say(player, if n > 0 then `🧪 {n} objets exposés : ton stand est plein.` else "🧪 Ton stand est déjà plein.", "info")
	elseif cmd == "reset" then
		Profile.resetSandbox(player)
		Collection.debugRefresh(player)
		DevTools.respawn()
		say(player, "🧪 Profil de test remis à zéro (nouveau joueur). Ta vraie sauvegarde n'a pas bougé.", "info")
	end
end

function DevTools.init()
	if not allowed() then
		return
	end
	zone = buildZone()
	-- Les modèles d'objets se construisent en arrière-plan au démarrage : on attend un peu
	task.delay(3, DevTools.respawn)
	local folder = Instance.new("Folder")
	folder.Name = "DevTools"
	local remote = Instance.new("RemoteEvent")
	remote.Name = "DevAction"
	remote.Parent = folder
	folder.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(run)
end

return DevTools
