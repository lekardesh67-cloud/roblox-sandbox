--!strict
-- Interface du lot 2 : endurance (sous le sac), ceinture d'objets de survie (à droite du sac),
-- jauge de bruit et blessures (à gauche), alertes du monstre (centre).
-- Même palette et même échelle que Hud.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Consumables = require(Config:WaitForChild("Consumables"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Net = require(Shared:WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Ambience = require(script.Parent:WaitForChild("Ambience"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local ToolsClient = require(script.Parent:WaitForChild("Tools"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Deco = require(script.Parent:WaitForChild("Deco"))
local Thumb = require(script.Parent:WaitForChild("Thumb"))

local SurvivalHud = {}

local player = Players.LocalPlayer

local PANEL = Color3.fromRGB(12, 13, 18)
local LINE = Color3.fromRGB(70, 74, 88)
local TEXT = Color3.fromRGB(236, 237, 242)
local DIM = Color3.fromRGB(150, 156, 172)
local ACCENT = Color3.fromRGB(255, 196, 90)
local DANGER = Color3.fromRGB(235, 72, 60)
local GOOD = Color3.fromRGB(110, 220, 140)

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local MEDIUM = Font.new(FAMILY, Enum.FontWeight.Medium)
local BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
local HEAVY = Font.new(FAMILY, Enum.FontWeight.Heavy)

local SLOT, GAP = 68, 8 -- mêmes cases que le sac
local BELT = 64

local KEYS = {
	lure_duck = { key = "G", pad = "◀" },
	flare = { key = "R", pad = "▲" },
	bandage = { key = "H", pad = "▶" },
	air_can = { key = "AUTO", pad = "AUTO" },
}

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(inst: Instance, px: number)
	new("UICorner", { CornerRadius = UDim.new(0, px) }, inst)
end

local function stroke(inst: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local t = new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = MEDIUM,
		TextColor3 = TEXT,
		TextSize = 14,
		TextStrokeTransparency = 0.75,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end

function SurvivalHud.start()
	local gui = new("ScreenGui", { Name = "SurvivalHud", ResetOnSpawn = false, DisplayOrder = 1 }, player:WaitForChild("PlayerGui"))
	local canvas = new("Frame", { Name = "Canvas", BackgroundTransparency = 1 }, gui)
	local scale = new("UIScale", {}, canvas)
	local function rescale()
		-- Écran tactile : base 600 px, comme le sac (Hud)
		scale.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / (if Kit.touch() then 600 else 860), 0.6, 1.3)
		-- la barre d'objets native (outils d'expédition) occupe le bas : on lui laisse la place
		canvas.Size = UDim2.new(1 / scale.Scale, 0, 1 / scale.Scale, -ToolsClient.inset() / scale.Scale)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	ToolsClient.InsetChanged:Connect(rescale)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rescale)
	player:GetAttributeChangedSignal("DevTouch"):Connect(rescale) -- Studio : tactile simulé
	rescale()

	---------------------------------------------------------------------------
	-- Endurance : fine barre juste sous le sac
	---------------------------------------------------------------------------
	local stamina = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(280, 5),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.35,
		Visible = false,
	}, canvas)
	corner(stamina, 3)
	local staminaFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = TEXT, BorderSizePixel = 0 }, stamina)
	corner(staminaFill, 3)

	---------------------------------------------------------------------------
	-- Ceinture d'objets de survie (à droite du sac)
	---------------------------------------------------------------------------
	local belt = new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(4 * BELT + 3 * 6, BELT),
		BackgroundTransparency = 1,
		Visible = false,
	}, canvas)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }, belt)
	type BeltSlot = { frame: TextButton, count: TextLabel, key: TextLabel, tile: ImageLabel, icon: TextLabel, pop: UIScale, last: number }
	local beltSlots: { [string]: BeltSlot } = {}
	for i, def in Consumables.List do
		local size = if def.action then BELT else BELT - 12
		local f = new("TextButton", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
		}, belt)
		-- Même case que le sac (kit « simulateur »), cadre à la couleur de l'objet, assombri
		local tile = Kit.clone("BagSlot")
		tile.Size = UDim2.fromScale(1, 1)
		tile.ImageColor3 = def.color:Lerp(Color3.new(0, 0, 0), 0.35)
		tile.Value:Destroy()
		tile.Key:Destroy()
		tile.View:Destroy()
		tile.Parent = f
		local pop = new("UIScale", {}, f)
		local icon = label(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(1, 1), Text = def.icon, TextSize = math.floor(size * 0.6), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 1, ZIndex = 2 })
		local count = Kit.label(f, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -3), Size = UDim2.fromOffset(30, 18), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 17, TextColor3 = Kit.GOLD, ZIndex = 3 })
		local key = Kit.label(f, { Position = UDim2.fromOffset(7, 4), Size = UDim2.fromOffset(40, 14), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(210, 214, 224), ZIndex = 3 })
		if def.action then
			Controls.bindButton(def.action, f)
		end
		beltSlots[def.id] = { frame = f, count = count, key = key, tile = tile, icon = icon, pop = pop, last = 0 }
	end
	local function refreshBelt()
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		local touch = Kit.touch()
		for id, s in beltSlots do
			local n = (player:GetAttribute(`Item_{id}`) :: number?) or 0
			s.count.Text = if n > 0 then `x{n}` else ""
			local k = KEYS[id]
			s.key.Text = if touch then (if k.key == "AUTO" then "AUTO" else "") elseif pad then k.pad else k.key
			s.icon.TextTransparency = if n > 0 then 0 else 0.7
			s.tile.ImageTransparency = if n > 0 then 0.08 else 0.55
			if n > s.last then
				s.pop.Scale = 1.3
				TweenService:Create(s.pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
			s.last = n
		end
	end
	for _, def in Consumables.List do
		player:GetAttributeChangedSignal(`Item_{def.id}`):Connect(refreshBelt)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshBelt)
	refreshBelt()

	-- Bouton tactile de sprint
	local sprintButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -104, 1, -150),
		Size = UDim2.fromOffset(70, 70),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.25,
		Text = "SPRINT",
		TextColor3 = TEXT,
		FontFace = BOLD,
		TextSize = 13,
		Visible = false,
	}, canvas)
	corner(sprintButton, 35)
	stroke(sprintButton, Deco.GOLD, 1.5, 0.35)
	sprintButton:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	sprintButton.FontFace = Deco.TITLE
	Controls.bindButton("Sprint", sprintButton)
	-- Emplacement fixe de la grappe du pouce droit (sprint 05) : à gauche du saut
	Thumb.follow(sprintButton, "sprint", canvas, function()
		return scale.Scale
	end)

	---------------------------------------------------------------------------
	-- Bruit et blessures (à gauche du sac)
	---------------------------------------------------------------------------
	local left = new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(150, BELT),
		BackgroundTransparency = 1,
		Visible = false,
	}, canvas)
	local noiseBox = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(BELT, BELT), BackgroundColor3 = PANEL, BackgroundTransparency = 0.25 }, left)
	corner(noiseBox, 10)
	local noiseStroke = stroke(noiseBox, LINE, 1.5, 0.35)
	local bars = {}
	for i = 1, 5 do
		local h = 6 + i * 5
		local b = new("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(8 + (i - 1) * 8, 38),
			Size = UDim2.fromOffset(5, h),
			BackgroundColor3 = LINE,
			BorderSizePixel = 0,
		}, noiseBox)
		corner(b, 2)
		table.insert(bars, b)
	end
	label(noiseBox, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(BELT, 12), Text = "BRUIT", TextSize = 10, FontFace = BOLD, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Center })
	local wound = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -BELT - 6, 1, 0), Size = UDim2.fromOffset(86, BELT), BackgroundColor3 = Color3.fromRGB(60, 10, 10), BackgroundTransparency = 0.2, Visible = false }, left)
	corner(wound, 10)
	local woundStroke = stroke(wound, DANGER, 1.5, 0.1)
	label(wound, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 18), Text = "BLESSÉ", FontFace = HEAVY, TextSize = 15, TextColor3 = DANGER, TextXAlignment = Enum.TextXAlignment.Center })
	local woundHint = label(wound, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 16), Text = "H : bandage", TextSize = 12, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Center })

	-- Bords rouges quand on est blessé
	local woundEdges = {}
	for _, e in { { 0, Vector2.new(0, 0), UDim2.new(1, 0, 0.18, 0), 90 }, { 1, Vector2.new(0, 1), UDim2.new(1, 0, 0.18, 0), -90 }, { 2, Vector2.new(0, 0), UDim2.new(0.12, 0, 1, 0), 0 }, { 3, Vector2.new(1, 0), UDim2.new(0.12, 0, 1, 0), 180 } } do
		local pos = if e[1] == 1 then UDim2.fromScale(0, 1) elseif e[1] == 3 then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 0)
		local f = new("Frame", { AnchorPoint = e[2], Position = pos, Size = e[3], BackgroundColor3 = Color3.fromRGB(120, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0 }, gui)
		new("UIGradient", { Rotation = e[4], Transparency = NumberSequence.new(0, 1) }, f)
		table.insert(woundEdges, f)
	end

	---------------------------------------------------------------------------
	-- Alertes du monstre (centre) et flash d'attaque
	---------------------------------------------------------------------------
	local alert = label(canvas, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18 - SLOT - 76),
		Size = UDim2.fromOffset(600, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = HEAVY,
		TextSize = 24,
		TextColor3 = DANGER,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	local alertToken = 0
	local function showAlert(msg: string, color: Color3, duration: number, size: number?)
		alertToken += 1
		local my = alertToken
		alert.Text = msg
		alert.TextColor3 = color
		alert.TextSize = size or 24
		alert.TextTransparency = 0
		alert.TextStrokeTransparency = 0.5
		task.delay(duration, function()
			if alertToken == my then
				TweenService:Create(alert, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	end

	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(150, 0, 0), BackgroundTransparency = 1, ZIndex = 20 }, gui)
	local omen = label(canvas, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.32),
		Size = UDim2.fromOffset(800, 40),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = HEAVY,
		TextSize = 30,
		TextColor3 = Color3.fromRGB(200, 215, 210),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	local omenSub = label(canvas, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.32, 32),
		Size = UDim2.fromOffset(800, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 17,
		TextColor3 = DIM,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	local function showOmen(title: string, sub: string)
		omen.Text = title
		omenSub.Text = sub
		for _, l in { omen, omenSub } do
			l.TextTransparency = 1
			TweenService:Create(l, TweenInfo.new(1.2), { TextTransparency = 0, TextStrokeTransparency = 0.6 }):Play()
		end
		task.delay(4.5, function()
			for _, l in { omen, omenSub } do
				TweenService:Create(l, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	end

	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		if data.type == "heard" then
			showAlert("IL T'A ENTENDU", DANGER, 1.4, 20)
		elseif data.type == "chased" then
			showAlert("IL ARRIVE ! COURS ET CACHE-TOI", DANGER, 2.5, 26)
			Ambience.shake(0.35, 0.5)
		elseif data.type == "grabbed" then
			flash.BackgroundTransparency = 0.15
			TweenService:Create(flash, TweenInfo.new(1.4), { BackgroundTransparency = 1 }):Play()
			Ambience.shake(1.4, 0.9)
			local cam = workspace.CurrentCamera
			cam.FieldOfView = 50
			local msg = if data.taken then `{data.taken} t'a échappé !` else "Il t'a attrapé !"
			local after = if data.lethalNext then "FUIS ! Blessé, la prochaine fois c'est fini" else "FUIS !"
			showAlert(`{msg}  {after}`, DANGER, 3.5, 22)
			if data.taken then
				-- l'objet est au sol, le Groom le garde un moment : on peut revenir le chercher
				task.delay(4.2, function()
					showAlert("Il garde ton objet… Reviens quand il sera parti.", TEXT, 3.2, 18)
				end)
			end
		elseif data.type == "healed" then
			showAlert("Blessure soignée", GOOD, 1.6, 20)
		elseif data.type == "consumable" then
			local k = KEYS[data.id]
			local keyText = if k and k.key ~= "AUTO" then `  [{k.key}]` else ""
			local def = Consumables.get(data.id)
			local icon = if def then `{def.icon} ` else ""
			showAlert(`+ {icon}{data.name}{keyText}`, ACCENT, 2.2, 20)
			Audio.play("Pickup")
			if data.hint then
				task.delay(0.6, function()
					showAlert(data.hint, TEXT, 2.4, 17)
				end)
			end
		elseif data.type == "monster" then
			showOmen("Quelque chose remonte des eaux…", "Il est aveugle. Ne fais pas de bruit.")
		elseif data.type == "cameo" then
			-- envoyé seulement quand le joueur l'a vraiment remarqué (GroomSight)
			task.delay(1.4, function()
				showOmen("Quelque chose te fixait au bout du couloir…", "Le Groom. Plus haut, il te chassera.")
			end)
		elseif data.type == "sniff" then
			showAlert("IL RENIFLE… NE BOUGE PLUS", DANGER, 2.5, 22)
		end
	end)

	---------------------------------------------------------------------------
	-- Mise à jour continue
	---------------------------------------------------------------------------
	RunService.RenderStepped:Connect(function()
		local inRun = player:GetAttribute("Status") == "active"
		local cap = (player:GetAttribute("BagCapacity") :: number?) or Tuning.Bag.BaseCapacity
		local barWidth = cap * SLOT + (cap - 1) * GAP
		belt.Visible = inRun
		left.Visible = inRun
		belt.Position = UDim2.new(0.5, barWidth / 2 + 14, 1, -18)
		left.Position = UDim2.new(0.5, -barWidth / 2 - 14, 1, -18)
		sprintButton.Visible = inRun and Kit.touch()

		-- Endurance
		local st = (player:GetAttribute("Stamina") :: number?) or 1
		stamina.Visible = inRun and st < 0.995
		stamina.Size = UDim2.fromOffset(barWidth, 5)
		staminaFill.Size = UDim2.fromScale(math.clamp(st, 0, 1), 1)
		local exhausted = st < Tuning.Sprint.ExhaustedUntil and player:GetAttribute("Sprinting") ~= true
		staminaFill.BackgroundColor3 = if st < 0.25 or exhausted then DANGER elseif player:GetAttribute("Sprinting") then ACCENT else TEXT

		-- Bruit
		local noise = (player:GetAttribute("Noise") :: number?) or 0
		local lit = math.ceil(noise * 5 - 0.01)
		local col = if noise > 0.7 then DANGER elseif noise > 0.35 then ACCENT else GOOD
		for i, b in bars do
			b.BackgroundColor3 = if i <= lit then col else LINE
		end
		noiseStroke.Color = if noise > 0.7 then DANGER else LINE

		-- Blessures
		local wounds = (player:GetAttribute("Wounds") :: number?) or 0
		wound.Visible = inRun and wounds > 0
		local pulse = (math.sin(os.clock() * 4) + 1) / 2
		woundStroke.Transparency = 0.1 + pulse * 0.5
		local touch = Kit.touch()
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		woundHint.Text = if touch then "touche le bandage" elseif pad then "▶ : bandage" else "H : bandage"
		local edge = if inRun and wounds > 0 then 0.45 + pulse * 0.2 else 1
		for _, f in woundEdges do
			f.BackgroundTransparency = edge
		end
	end)
end

return SurvivalHud
