--!strict
-- Interactions en expédition (sprint 05) : petit réticule, cible surlignée, un seul affichage
-- de l'action possible.
-- Les invites restent les ProximityPrompt natives : touche E (manette X), maintien et
-- validations du serveur inchangés. Dans l'hôtel, on remplace seulement leur dessin (style
-- Custom, local à ce joueur) par :
--   PC et manette : libellé sous le réticule « [E] Ramasser », objet en dessous, barre de maintien ;
--   tactile       : bouton rond FIXE au pouce droit, au-dessus du saut (module Thumb), icône,
--                   action au-dessus, remplissage pendant le maintien.
-- Rien ne s'affiche sans cible. Au port, les invites natives de Roblox restent telles quelles.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Deco = require(script.Parent:WaitForChild("Deco"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Thumb = require(script.Parent:WaitForChild("Thumb"))
local ViewMode = require(script.Parent:WaitForChild("ViewMode"))

local Interact = {}

local player = Players.LocalPlayer
local new = Deco.new

local function inRun(): boolean
	return player:GetAttribute("Status") == "active"
end

-- Icône de l'action, d'après le texte de l'invite (premier mot-clé trouvé)
local ICONS = {
	{ "clé", "🔑" }, { "fusible", "⚡" }, { "tableau", "⚡" }, { "batterie", "🔋" }, { "radio", "📻" },
	{ "appeler", "📻" }, { "extraire", "🚤" }, { "sortie", "🚤" }, { "embarquer", "🚤" },
	{ "badge", "🤝" }, { "relever", "🤝" }, { "aider", "🤝" }, { "soigner", "🩹" }, { "bandage", "🩹" },
	{ "forcer", "🔨" }, { "fouiller", "🔍" }, { "porte", "🚪" }, { "ouvrir", "🚪" }, { "pousser", "🚪" },
	{ "ramasser", "💎" }, { "prendre", "✋" },
}
local function iconFor(prompt: ProximityPrompt): string
	local t = string.lower(prompt.ActionText .. " " .. prompt.ObjectText)
	for _, pair in ICONS do
		if string.find(t, pair[1], 1, true) then
			return pair[2]
		end
	end
	return "✋"
end

local function keyName(prompt: ProximityPrompt): string
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		return (string.gsub(prompt.GamepadKeyCode.Name, "^Button", ""))
	end
	return prompt.KeyboardKeyCode.Name
end

-- Ce qu'on surligne : l'objet entier s'il est petit (porte, coffre), sinon la pièce de l'invite
local function adorneeFor(prompt: ProximityPrompt): Instance?
	local p = prompt.Parent
	if p and p:IsA("Attachment") then
		p = p.Parent
	end
	if not p or not p:IsA("BasePart") and not p:IsA("Model") then
		return nil
	end
	local m = p:FindFirstAncestorOfClass("Model")
	if m and m.Parent ~= workspace and not m:FindFirstChildOfClass("Humanoid") then
		local ok, size = pcall(function()
			return m:GetExtentsSize()
		end)
		if ok and size.Magnitude < 14 then
			return m
		end
	end
	return p
end

function Interact.start()
	local gui = new("ScreenGui", { Name = "Interact", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local root = new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local scale = new("UIScale", {}) -- posée sur le cartouche PC plus bas
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(vp.Y / 860, 0.7, 1.3)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	---------------------------------------------------------------------------
	-- Réticule : point ivoire ; anneau doré quand une cible est à portée
	---------------------------------------------------------------------------
	local reticle = new("Frame", { Name = "Reticle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Visible = false }, root)
	local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Deco.IVORY, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, reticle)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	new("UIStroke", { Color = Deco.INK, Thickness = 1, Transparency = 0.5 }, dot)
	local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Visible = false }, reticle)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
	new("UIStroke", { Color = Deco.GOLD, Thickness = 1.6, Transparency = 0.1 }, ring)
	local ringPop = new("UIScale", {}, ring)
	-- Quatre petites encoches (repère Art déco), dans l'anneau
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		Deco.diamond(ring, 4, { Position = UDim2.new(0.5, math.cos(a) * 11, 0.5, math.sin(a) * 11) })
	end

	---------------------------------------------------------------------------
	-- PC et manette : libellé sous le réticule
	---------------------------------------------------------------------------
	-- Cartouche encre léger sous le réticule : lisible sur un mur clair comme dans le noir.
	-- L'échelle s'applique au cartouche seul (autour de son ancre, sous le réticule).
	local label = new("Frame", { Name = "PromptLabel", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 24), Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = Deco.INK, BackgroundTransparency = 0.38, Visible = false }, root)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, label)
	new("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, label)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, label)
	scale.Parent = label
	local row = new("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 }, label)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local keyBox = new("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Deco.INK, BackgroundTransparency = 0.25 }, row)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, keyBox)
	new("UIStroke", { Color = Deco.GOLD, Thickness = 1.4 }, keyBox)
	local keyText = Deco.text(keyBox, { Size = UDim2.fromScale(1, 1), FontFace = Deco.TITLE, TextSize = 16, TextColor3 = Deco.GOLD, Text = "E" })
	local actionText = Deco.text(row, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, FontFace = Deco.TITLE, TextSize = 21, Text = "" })
	local objectText = Deco.text(label, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, TextSize = 15, TextColor3 = Color3.fromRGB(228, 214, 182), Text = "" })
	local barBack = new("Frame", { LayoutOrder = 3, Size = UDim2.fromOffset(150, 3), BackgroundColor3 = Deco.INK, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, label)
	local barFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Deco.GOLD, BorderSizePixel = 0 }, barBack)

	---------------------------------------------------------------------------
	-- Tactile : bouton contextuel fixe au pouce droit
	---------------------------------------------------------------------------
	local button = new("TextButton", { Name = "ContextButton", Text = "", AutoButtonColor = false, BackgroundColor3 = Deco.INK, BackgroundTransparency = 0.18, Visible = false, ZIndex = 5 }, root)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, button)
	new("UIStroke", { Color = Deco.GOLD, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	local inner = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.78), BackgroundTransparency = 1, ZIndex = 6 }, button)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, inner)
	new("UIStroke", { Color = Deco.GOLD, Thickness = 1, Transparency = 0.55 }, inner)
	local fill = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Deco.GOLD, BackgroundTransparency = 0.45, ZIndex = 6 }, button)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	local fillScale = new("UIScale", { Scale = 0 }, fill)
	local icon = Deco.text(button, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), TextScaled = true, Text = "✋", TextStrokeTransparency = 1, ZIndex = 7 })
	local tag = Deco.plate(button, { Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.new(1.5, 0, 0, 24), ZIndex = 7 }, false)
	local tagText = Deco.text(tag, { Size = UDim2.new(1, -8, 1, -4), Position = UDim2.fromOffset(4, 2), FontFace = Deco.TITLE, TextScaled = true, Text = "", ZIndex = 8 })
	new("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 9 }, tagText)
	local press = new("UIScale", {}, button)
	Thumb.follow(button, "context", root, function()
		return 1
	end)

	---------------------------------------------------------------------------
	-- Surbrillance de la cible (un seul Highlight, à travers rien : masqué derrière les murs)
	---------------------------------------------------------------------------
	local highlight = new("Highlight", {
		Name = "InteractTarget",
		FillColor = Deco.GOLD,
		FillTransparency = 0.86,
		OutlineColor = Deco.GOLD,
		OutlineTransparency = 0.15,
		DepthMode = Enum.HighlightDepthMode.Occluded,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	---------------------------------------------------------------------------
	-- Style des invites : dessin natif au port, dessin maison dans l'hôtel
	---------------------------------------------------------------------------
	local styled: { [ProximityPrompt]: Enum.ProximityPromptStyle } = {}
	local customOn = false
	local function custom(prompt: ProximityPrompt)
		if styled[prompt] == nil then
			styled[prompt] = prompt.Style
		end
		prompt.Style = Enum.ProximityPromptStyle.Custom
	end
	local function applyStyle()
		local want = inRun()
		if want == customOn then
			return
		end
		customOn = want
		if want then
			for _, d in workspace:GetDescendants() do
				if d:IsA("ProximityPrompt") then
					custom(d)
				end
			end
		else
			for p, style in styled do
				if p.Parent then
					p.Style = style
				end
			end
			table.clear(styled)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if customOn and d:IsA("ProximityPrompt") then
			custom(d)
		end
	end)
	player:GetAttributeChangedSignal("Status"):Connect(applyStyle)
	applyStyle()

	---------------------------------------------------------------------------
	-- Invites affichées, maintien en cours
	---------------------------------------------------------------------------
	local shownList: { ProximityPrompt } = {}
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if not table.find(shownList, prompt) then
			table.insert(shownList, prompt)
		end
	end)
	local holdPrompt: ProximityPrompt? = nil
	local holdStart = 0
	local touchHold: ProximityPrompt? = nil
	local function endTouchHold()
		if touchHold then
			local p = touchHold
			touchHold = nil
			pcall(function()
				p:InputHoldEnd()
			end)
		end
		TweenService:Create(press, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local i = table.find(shownList, prompt)
		if i then
			table.remove(shownList, i)
		end
		if holdPrompt == prompt then
			holdPrompt = nil
		end
		if touchHold == prompt then
			endTouchHold()
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		holdPrompt = prompt
		holdStart = os.clock()
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		if holdPrompt == prompt then
			holdPrompt = nil
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		holdPrompt = nil
		if inRun() then
			ringPop.Scale = 1.6
			TweenService:Create(ringPop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end)

	local function target(): ProximityPrompt?
		if not ProximityPromptService.Enabled then
			return nil
		end
		for i = #shownList, 1, -1 do
			local p = shownList[i]
			if p.Parent and p.Enabled then
				return p
			end
		end
		return nil
	end

	-- Bouton tactile : appuyer = commencer le maintien ; relâcher = le terminer
	button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local t = target()
		if not t or touchHold then
			return
		end
		touchHold = t
		TweenService:Create(press, TweenInfo.new(0.08), { Scale = 0.92 }):Play()
		t:InputHoldBegin()
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			endTouchHold()
		end
	end)

	---------------------------------------------------------------------------
	-- Mise à jour
	---------------------------------------------------------------------------
	local current: ProximityPrompt? = nil
	RunService.RenderStepped:Connect(function()
		local run = inRun()
		local t = if run then target() else nil
		local touch = Kit.touch()
		reticle.Visible = run and ViewMode.firstPerson() and not player:GetAttribute("WindowOpen")
		if t ~= current then
			if touchHold and touchHold ~= t then
				endTouchHold()
			end
			current = t
			if t then
				ring.Visible = true
				ringPop.Scale = 0.6
				TweenService:Create(ringPop, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				highlight.Adornee = adorneeFor(t)
			else
				ring.Visible = false
				highlight.Adornee = nil
			end
		end
		highlight.Enabled = t ~= nil and highlight.Adornee ~= nil
		label.Visible = t ~= nil and not touch
		button.Visible = t ~= nil and touch
		if not t then
			return
		end
		-- Textes (relus à chaque image : un outil acheté peut changer l'invite)
		local action = t.ActionText
		actionText.Text = action
		objectText.Text = t.ObjectText
		keyText.Text = keyName(t)
		icon.Text = iconFor(t)
		tagText.Text = Deco.upper(action)
		-- Maintien : barre sous le libellé, disque qui se remplit sur le bouton
		local k = 0
		if holdPrompt == t and t.HoldDuration > 0 then
			k = math.clamp((os.clock() - holdStart) / t.HoldDuration, 0, 1)
		end
		barBack.Visible = t.HoldDuration > 0
		barFill.Size = UDim2.fromScale(k, 1)
		fillScale.Scale = k
	end)
end

return Interact
