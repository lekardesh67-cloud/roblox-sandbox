--!strict
-- Outils d'expédition (partie 3), côté serveur.
-- Les outils achetés au Comptoir (Config.Upgrades, tool = true) sont de vrais Tool Roblox
-- donnés dans le Backpack à l'entrée dans l'hôtel (barre d'objets native : touches 1, 2, 3,
-- toucher sur mobile) et retirés au retour. Modèles construits dans Studio :
-- ReplicatedStorage.StudioAssets.Tools (assets/replicated/Tools/*.rbxm).
--   Bâtons lumineux : lancés (remote UseTool), lumière visible de tous, stock par partie.
--   Détecteur : tout est côté client (client/Tools).
--   Pied-de-biche : pièces scellées et coffres (server/Vaults).
--   Lampe améliorée : passive (Gear et client/Flashlight).
--   Corde : prompt « Descendre » sur les trémies (tag ShaftHole posé par HotelModules).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local ToolsConfig = require(Config:WaitForChild("Tools"))
local Net = require(Shared:WaitForChild("Net"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Tools = {}

local G = ToolsConfig.GlowStick
local rng = Random.new()
local folder: Folder? = nil
local notify = Net.get(Net.Names.Notify)
local lastThrow: { [Player]: number } = {}
local thrown: { [Player]: { BasePart } } = {}
local descending: { [Player]: boolean } = {}

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

local function templates(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("StudioAssets")
	return assets and assets:FindFirstChild("Tools")
end

local function owns(player: Player, upgrade: string): boolean
	return Profile.level(player, upgrade) > 0
end

function Tools.owns(player: Player, upgrade: string): boolean
	return owns(player, upgrade)
end

local function runFolder(): Folder
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RunTools"
		f.Parent = workspace
		folder = f
	end
	return folder :: Folder
end

local function glowName(n: number): string
	return `{G.PerRun > 1 and "Bâtons lumineux" or "Bâton lumineux"} ×{n}`
end

-- Tous les Tool d'expédition du joueur (sac et main)
local function toolsOf(player: Player): { Tool }
	local out = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("ExpeditionTool") then
					table.insert(out, t)
				end
			end
		end
	end
	return out
end

local function strip(player: Player)
	for _, t in toolsOf(player) do
		t:Destroy()
	end
end

-- Donne les outils possédés (sans doublon). fresh : nouveau départ, le stock est remis.
local function give(player: Player, fresh: boolean)
	local src = templates()
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not src or not backpack then
		return
	end
	if fresh then
		player:SetAttribute("GlowSticks", G.PerRun)
	end
	local have: { [string]: boolean } = {}
	for _, t in toolsOf(player) do
		have[t:GetAttribute("ExpeditionTool") :: string] = true
	end
	for _, entry in ToolsConfig.Order do
		if have[entry.upgrade] or not owns(player, entry.upgrade) then
			continue
		end
		if entry.upgrade == "glowsticks" and ((player:GetAttribute("GlowSticks") :: number?) or 0) <= 0 then
			continue
		end
		local template = src:FindFirstChild(entry.model)
		if not template then
			continue
		end
		local tool = template:Clone() :: Tool
		tool.Name = if entry.upgrade == "glowsticks" then glowName(player:GetAttribute("GlowSticks") :: number) else entry.name
		tool.CanBeDropped = false
		tool:SetAttribute("ExpeditionTool", entry.upgrade)
		tool.Parent = backpack
	end
end

---------------------------------------------------------------------------
-- Bâtons lumineux
---------------------------------------------------------------------------

local function throwGlow(player: Player, direction: Vector3)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local held = char and char:FindFirstChildOfClass("Tool")
	if not head or not root or not held or held:GetAttribute("ExpeditionTool") ~= "glowsticks" then
		return
	end
	local left = (player:GetAttribute("GlowSticks") :: number?) or 0
	if left <= 0 or os.clock() - (lastThrow[player] or 0) < G.Cooldown then
		return
	end
	lastThrow[player] = os.clock()
	left -= 1
	player:SetAttribute("GlowSticks", left)

	local dir = Vector3.new(direction.X, math.clamp(direction.Y, -0.5, 0.85), direction.Z)
	if dir.Magnitude < 0.1 then
		dir = root.CFrame.LookVector
	end
	dir = dir.Unit
	local handle = (held:FindFirstChild("Handle") :: BasePart):Clone()
	handle.Name = "ThrownGlowStick"
	for _, d in handle:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.Massless = true
		end
	end
	handle.Anchored = false
	handle.CanCollide = true
	handle.Massless = false
	handle.CanQuery = false
	handle.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.6, 0.2, 1, 1)
	handle.CFrame = CFrame.new(head.Position + dir * 2) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local light = handle:FindFirstChild("Glow") :: PointLight?
	if light then
		light.Range = G.LightRange
		light.Brightness = G.LightBrightness
		light.Color = G.Color
		light.Shadows = true
	end
	handle.Color = G.StickColor
	handle.Parent = runFolder()
	handle:SetNetworkOwner(nil)
	handle.AssemblyLinearVelocity = dir * G.ThrowSpeed + Vector3.new(0, G.ThrowLift, 0) + root.AssemblyLinearVelocity * 0.5
	handle.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(-4, 4), rng:NextNumber(-10, 10))
	Sfx.at("GlowSnap", head.Position)

	-- Limite de lumières par joueur : le plus ancien s'éteint
	local list = thrown[player] or {}
	thrown[player] = list
	table.insert(list, handle)
	while #list > G.MaxPerPlayer do
		local old = table.remove(list, 1)
		if old then
			old:Destroy()
		end
	end
	task.delay(G.Lifetime - G.FadeTime, function()
		if handle.Parent and light then
			TweenService:Create(light, TweenInfo.new(G.FadeTime), { Brightness = 0 }):Play()
			TweenService:Create(handle, TweenInfo.new(G.FadeTime), { Color = Color3.fromRGB(40, 70, 45) }):Play()
		end
		task.wait(G.FadeTime)
		local i = table.find(list, handle)
		if i then
			table.remove(list, i)
		end
		if handle.Parent then
			handle:Destroy()
		end
	end)

	if left <= 0 then
		held:Destroy()
	else
		held.Name = glowName(left)
	end
end

---------------------------------------------------------------------------
-- Corde : descendre par la trémie
---------------------------------------------------------------------------

local function descend(player: Player, hole: BasePart)
	if descending[player] or player:GetAttribute("Status") ~= "active" then
		return
	end
	if not owns(player, "rope") then
		say(player, "Il te faut une corde (Comptoir de Récup, niveau 10).", "info")
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	-- Sol de l'étage du dessous, sous le trou
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char :: Instance, hole, runFolder() }
	local bottom = hole.Position.Y - hole.Size.Y / 2
	local ray = workspace:Raycast(Vector3.new(hole.Position.X, bottom - 1.5, hole.Position.Z), Vector3.new(0, -30, 0), params)
	if not ray then
		return
	end
	descending[player] = true
	local top = Vector3.new(hole.Position.X, bottom + 3, hole.Position.Z)
	local landing = ray.Position + Vector3.new(0, 3, 0)
	-- Corde visible de tous, accrochée au garde-corps
	local rope = Instance.new("Part")
	rope.Name = "HangingRope"
	rope.Shape = Enum.PartType.Cylinder
	rope.Material = Enum.Material.Fabric
	rope.Color = Color3.fromRGB(150, 120, 80)
	local length = (bottom + 4) - ray.Position.Y
	rope.Size = Vector3.new(length, 0.25, 0.25)
	rope.CFrame = CFrame.new(Vector3.new(hole.Position.X + 0.6, (bottom + 4 + ray.Position.Y) / 2, hole.Position.Z)) * CFrame.Angles(0, 0, math.rad(90))
	rope.Anchored = true
	rope.CanCollide = false
	rope.CanQuery = false
	rope.CanTouch = false
	rope.Parent = runFolder()
	Sfx.at("RopeSlide", top)

	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = Vector3.zAxis
	end
	root.Anchored = true
	root.CFrame = CFrame.lookAt(top, top + look.Unit)
	local tween = TweenService:Create(root, TweenInfo.new(ToolsConfig.Rope.DescendTime, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(landing, landing + look.Unit) })
	tween:Play()
	tween.Completed:Wait()
	if root.Parent then
		root.Anchored = false
	end
	descending[player] = nil
	task.delay(6, function()
		rope:Destroy()
	end)
end

local function bindHole(hole: Instance)
	if not hole:IsA("BasePart") or hole:FindFirstChild("RopePrompt") then
		return
	end
	local at = Instance.new("Attachment")
	at.Name = "RopePrompt"
	at.Position = Vector3.new(0, -hole.Size.Y / 2 + 2.5, 0)
	at.Parent = hole
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Descendre à la corde"
	prompt.ObjectText = "Trémie"
	prompt.HoldDuration = ToolsConfig.Rope.HoldTime
	prompt.MaxActivationDistance = ToolsConfig.Rope.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("NeedsTool", "rope")
	prompt.Parent = at
	prompt.Triggered:Connect(function(player)
		descend(player, hole)
	end)
end

---------------------------------------------------------------------------

function Tools.clear()
	if folder then
		folder:ClearAllChildren()
	end
	table.clear(thrown)
end

function Tools.init()
	local remote = Net.get(Net.Names.UseTool)
	remote.OnServerEvent:Connect(function(player: Player, id: any, dir: any)
		if player:GetAttribute("Status") ~= "active" then
			return
		end
		if id == "glowsticks" and typeof(dir) == "Vector3" and dir.Magnitude < 2 then
			throwGlow(player, dir)
		end
	end)

	local function onPlayer(player: Player)
		local wasActive = false
		local function sync()
			local active = player:GetAttribute("Status") == "active"
			if active then
				give(player, not wasActive)
			else
				strip(player)
			end
			wasActive = active
		end
		player:GetAttributeChangedSignal("Status"):Connect(sync)
		player.CharacterAdded:Connect(function()
			-- le Backpack est vidé à la réapparition : on rend les outils (sans remettre le stock)
			task.defer(function()
				if player:GetAttribute("Status") == "active" then
					give(player, false)
				end
			end)
		end)
		-- un achat au Comptoir pendant la partie (lieu de test) : l'outil arrive tout de suite
		for _, entry in ToolsConfig.Order do
			player:GetAttributeChangedSignal(`Upg_{entry.upgrade}`):Connect(function()
				if player:GetAttribute("Status") == "active" then
					give(player, false)
				end
			end)
		end
		sync()
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastThrow[player] = nil
		descending[player] = nil
		local list = thrown[player]
		thrown[player] = nil
		for _, p in list or {} do
			p:Destroy()
		end
	end)

	CollectionService:GetInstanceAddedSignal("ShaftHole"):Connect(bindHole)
	for _, hole in CollectionService:GetTagged("ShaftHole") do
		bindHole(hole)
	end
end

return Tools
