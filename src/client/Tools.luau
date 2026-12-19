--!strict
-- Outils d'expédition (partie 3), côté client.
--   Bâtons lumineux : clic ou toucher avec l'outil en main -> lancer vers le regard.
--   Détecteur : en main, bipe de plus en plus vite près des objets rares et des coffres
--     fermés (Config.Tools.Detector), avec une petite jauge au-dessus de la barre d'objets.
--   Prompts « NeedsTool » (pied-de-biche, corde) : sans l'outil, le texte dit lequel il faut.
--   La barre d'objets native occupe le bas de l'écran : Tools.inset() donne la hauteur à
--   laisser libre aux interfaces (Hud, SurvivalHud) quand le joueur a des outils.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Items = require(Config:WaitForChild("Items"))
local ToolsConfig = require(Config:WaitForChild("Tools"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Net = require(Shared:WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local Tools = {}

local player = Players.LocalPlayer
local HOTBAR_INSET = 76 -- pixels d'écran occupés par la barre d'objets native

local insetChanged = Instance.new("BindableEvent")
Tools.InsetChanged = insetChanged.Event
local inset = 0

function Tools.inset(): number
	return inset
end

local function hasExpeditionTool(): boolean
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") then
					return true
				end
			end
		end
	end
	return false
end

local function refreshInset()
	local v = if hasExpeditionTool() then HOTBAR_INSET else 0
	if v ~= inset then
		inset = v
		insetChanged:Fire(v)
	end
end

---------------------------------------------------------------------------
-- Détecteur
---------------------------------------------------------------------------

local detectorGui: ScreenGui? = nil
local bars: { Frame } = {}
local detectorLabel: TextLabel? = nil

local function buildDetectorGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DetectorHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Enabled = false
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(1, 1)
	box.Position = UDim2.new(1, -24, 1, -HOTBAR_INSET - 240)
	box.Size = UDim2.fromOffset(150, 34)
	box.BackgroundColor3 = Color3.fromRGB(14, 18, 16)
	box.BackgroundTransparency = 0.2
	box.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = box
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(80, 200, 110)
	s.Transparency = 0.4
	s.Parent = box
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(10, 0)
	label.Size = UDim2.new(0, 60, 1, 0)
	label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	label.TextSize = 12
	label.TextColor3 = Color3.fromRGB(120, 230, 140)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = "SIGNAL"
	label.Parent = box
	detectorLabel = label
	for i = 1, 6 do
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0, 1)
		b.Position = UDim2.new(0, 66 + (i - 1) * 12, 1, -7)
		b.Size = UDim2.fromOffset(8, 6 + i * 3)
		b.BorderSizePixel = 0
		b.BackgroundColor3 = Color3.fromRGB(40, 60, 46)
		b.Parent = box
		table.insert(bars, b)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	detectorGui = gui
end

-- Distance à la cible détectable la plus proche (objet Rare et plus, coffre fermé)
local function nearestTarget(from: Vector3): number?
	local best: number? = nil
	local loot = workspace:FindFirstChild("RunLoot")
	if loot then
		for _, part in loot:GetChildren() do
			local r = part:GetAttribute("Rarity") :: string?
			if r and Items.rank(r) >= ToolsConfig.Detector.MinRank and part:IsA("BasePart") then
				local d = (part.Position - from).Magnitude
				if not best or d < best then
					best = d
				end
			end
		end
	end
	for _, chest in CollectionService:GetTagged("LootChest") do
		if chest:IsA("Model") and not chest:GetAttribute("Opened") then
			local d = (chest:GetPivot().Position - from).Magnitude
			if not best or d < best then
				best = d
			end
		end
	end
	return best
end

local function runDetector(tool: Tool)
	local D = ToolsConfig.Detector
	if not detectorGui then
		buildDetectorGui()
	end
	local gui = detectorGui :: ScreenGui
	gui.Enabled = true
	local handle = tool:FindFirstChild("Handle") :: BasePart?
	local led: PointLight? = nil
	if handle then
		local l = Instance.new("PointLight")
		l.Name = "DetectorLed"
		l.Color = Color3.fromRGB(90, 255, 120)
		l.Range = 5
		l.Brightness = 0
		l.Shadows = false
		l.Parent = handle
		led = l
	end
	local nextBeep = os.clock() + 0.3
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if tool.Parent ~= player.Character then
			conn:Disconnect()
			gui.Enabled = false
			if led then
				led:Destroy()
			end
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local d = nearestTarget(root.Position)
		local k = if d and d < D.Range then 1 - d / D.Range else 0 -- 0 loin, 1 au contact
		for i, b in bars do
			b.BackgroundColor3 = if k > 0 and k >= (i - 1) / #bars then Color3.fromRGB(90, 255, 120) else Color3.fromRGB(40, 60, 46)
		end
		if detectorLabel then
			detectorLabel.Text = if k > 0 then "SIGNAL" else "· · ·"
		end
		if led then
			led.Brightness = math.max(0, led.Brightness - 0.25)
		end
		local now = os.clock()
		if now >= nextBeep then
			if k > 0 then
				local interval = D.FarInterval + (D.NearInterval - D.FarInterval) * k ^ 0.8
				nextBeep = now + interval
				Audio.play("DetectorBeep", 0.6 + 0.6 * k, D.FarPitch + (D.NearPitch - D.FarPitch) * k)
				if led then
					led.Brightness = 3
				end
			else
				nextBeep = now + D.IdleInterval
				Audio.play("DetectorBeep", 0.25, 0.6)
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Outils en main
---------------------------------------------------------------------------

local useRemote = Net.get(Net.Names.UseTool)

local function onEquipped(tool: Tool)
	local id = tool:GetAttribute("ExpeditionTool")
	if id == "detector" then
		runDetector(tool)
	end
end

local function watchTool(tool: Instance)
	if not tool:IsA("Tool") or tool:GetAttribute("WatchedByClient") then
		return
	end
	tool:SetAttribute("WatchedByClient", true)
	tool.Equipped:Connect(function()
		onEquipped(tool)
	end)
	tool.Activated:Connect(function()
		if tool:GetAttribute("ExpeditionTool") == "glowsticks" then
			local cam = workspace.CurrentCamera
			useRemote:FireServer("glowsticks", if cam then cam.CFrame.LookVector else Vector3.zAxis)
		end
	end)
	if tool.Parent == player.Character then
		onEquipped(tool)
	end
end

local function watchContainer(container: Instance)
	for _, t in container:GetChildren() do
		watchTool(t)
	end
	container.ChildAdded:Connect(function(t)
		watchTool(t)
		refreshInset()
	end)
	container.ChildRemoved:Connect(function()
		task.defer(refreshInset)
	end)
	refreshInset()
end

---------------------------------------------------------------------------
-- Prompts qui demandent un outil
---------------------------------------------------------------------------

local function unlockText(upgrade: string): string
	local def = Upgrades.get(upgrade)
	if not def then
		return "Outil requis"
	end
	return `{def.name} requis · Comptoir, niv. {Upgrades.unlockLevel(def, 1)}`
end

local function adaptPrompt(prompt: ProximityPrompt)
	local need = prompt:GetAttribute("NeedsTool") :: string?
	if not need then
		return
	end
	if prompt:GetAttribute("BaseAction") == nil then
		prompt:SetAttribute("BaseAction", prompt.ActionText)
		prompt:SetAttribute("BaseHold", prompt.HoldDuration)
	end
	local owned = ((player:GetAttribute(`Upg_{need}`) :: number?) or 0) > 0
	-- Changements locaux : seul ce joueur les voit. Sans l'outil, pas de long maintien inutile.
	prompt.ActionText = if owned then prompt:GetAttribute("BaseAction") :: string else unlockText(need)
	prompt.HoldDuration = if owned then prompt:GetAttribute("BaseHold") :: number else 0
end

function Tools.start()
	-- Prompts affichés en ce moment : à réadapter si l'outil est acheté pendant qu'on le regarde
	local shown: { [ProximityPrompt]: true } = {}
	ProximityPromptService.PromptShown:Connect(function(prompt)
		shown[prompt] = true
		adaptPrompt(prompt)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt] = nil
	end)
	player.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 4) == "Upg_" then
			for prompt in shown do
				adaptPrompt(prompt)
			end
		end
	end)
	local function onCharacter(char: Model)
		watchContainer(char)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
	task.spawn(function()
		local backpack = player:WaitForChild("Backpack")
		watchContainer(backpack)
		-- le Backpack est recréé à chaque réapparition
		player.ChildAdded:Connect(function(c)
			if c:IsA("Backpack") then
				watchContainer(c)
			end
		end)
	end)
end

return Tools
