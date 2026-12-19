--!strict
-- Accueil centré sur l’expédition et le retour au port.
-- interfaces masquées. « Commencer » rend la main au joueur, au camp.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))

local Audio = require(script.Parent:WaitForChild("Audio"))

local MainMenu = {}

local player = Players.LocalPlayer

local PANEL = Color3.fromRGB(12, 13, 18)
local LINE = Color3.fromRGB(70, 74, 88)
local TEXT = Color3.fromRGB(236, 237, 242)
local DIM = Color3.fromRGB(150, 156, 172)
local ACCENT = Color3.fromRGB(255, 196, 90)
local GREEN = Color3.fromRGB(40, 150, 80)

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local MEDIUM = Font.new(FAMILY, Enum.FontWeight.Medium)
local BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
local HEAVY = Font.new(FAMILY, Enum.FontWeight.Heavy)

-- Interfaces de jeu masquées pendant le menu
local HIDDEN_GUIS = { "ExpeditionHud", "SurvivalHud", "CollectionHud" }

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
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = TEXT,
		FontFace = MEDIUM,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.8,
	})
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function setGameGuis(enabled: boolean)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	for _, name in HIDDEN_GUIS do
		local g = pg:FindFirstChild(name)
		if g and g:IsA("ScreenGui") then
			g.Enabled = enabled
		end
	end
end

local function freezeCharacter(frozen: boolean)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = frozen
	end
end

-- Majuscules avec accents (string.upper ignore les lettres accentuées en UTF-8)
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["â"] = "Â", ["î"] = "Î", ["ô"] = "Ô", ["ù"] = "Ù", ["û"] = "Û", ["ç"] = "Ç" }
local function upperName(s: string): string
	local out = string.upper(s)
	for lower, up in ACCENTS do
		out = string.gsub(out, lower, up)
	end
	return out
end


function MainMenu.start()
	local gui = new("ScreenGui", { Name = "MainMenu", ResetOnSpawn = false, DisplayOrder = 20, IgnoreGuiInset = true }, player:WaitForChild("PlayerGui"))
	local root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	-- Voile sombre dégradé (lisibilité du texte sur le survol de l'hôtel)
	local veil = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.15, BorderSizePixel = 0 }, root)
	new("UIGradient", {
		Rotation = 0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.35),
			NumberSequenceKeypoint.new(1, 0.85),
		}),
	}, veil)

	local content = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, root)
	local scale = new("UIScale", {}, content)
	local function rescale()
		local v = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min((v.Y - 56) / 650, v.X / 940), 0.22, 1.3)
		content.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	local col = new("Frame", { Position = UDim2.new(0, 70, 0.55, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(0, 660, 1, 0), BackgroundTransparency = 1 }, content)
	new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }, col)

	label(col, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 28), FontFace = HEAVY, TextSize = 21, TextColor3 = ACCENT, Text = "RÉCUP & FILS    /    1 À 4 JOUEURS" })
	label(col, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 158), FontFace = HEAVY, TextSize = 72, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 0.96, Text = "ESCAPE WITH\nTHE LOOT" })
	label(col, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 32), FontFace = BOLD, TextSize = 24, TextColor3 = Color3.fromRGB(105,235,255), Text = upperName(B.HotelName) })
	label(col, {
		LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 80), TextSize = 24, TextWrapped = true,
		TextColor3 = TEXT, Text = "L’eau monte. Le Groom écoute.\nRapporte les trésors avant de tout perdre.",
	})

	local start = new("TextButton", {
		LayoutOrder = 5,
		Size = UDim2.fromOffset(380, 72),
		BackgroundColor3 = GREEN,
		TextColor3 = TEXT,
		FontFace = HEAVY,
		TextSize = 26,
		Text = "REJOINDRE LE QUAI  →",
		AutoButtonColor = true,
	}, col)
	corner(start, 14)
	stroke(start, Color3.fromRGB(120, 255, 195), 2, 0.3)
	local pulse = new("UIScale", {}, start)
	local keyHint = label(col, { LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 18), TextSize = 14, TextColor3 = DIM, Text = "" })

	-- Plan d'accueil : depuis le fond du port, l'hôtel en face (repère MenuCamera), avec une
	-- lente dérive. À défaut, survol du point d'apparition.
	local camera = workspace.CurrentCamera
	local center = Vector3.new(-165, 103, 52)
	local lobby = workspace:WaitForChild("Lobby", 10)
	local spawnPart = lobby and lobby:FindFirstChild("LobbySpawn", true)
	if spawnPart and spawnPart:IsA("BasePart") then
		center = spawnPart.Position
	end
	local vista = lobby and lobby:FindFirstChild("MenuCamera", true)
	local vistaFrom = if vista and vista:IsA("BasePart") then vista.Position else nil
	local vistaTo = if vista then vista:GetAttribute("LookAt") :: Vector3? else nil
	camera.CameraType = Enum.CameraType.Scriptable
	setGameGuis(false)
	-- Exposition relevée le temps du menu : Ambience s'en charge (attribut local MenuLift)
	player:SetAttribute("MenuLift", true)
	local angle = math.rad(150)
	local open = true
	local begin: () -> ()
	local orbit = RunService.RenderStepped:Connect(function(dt)
		camera = workspace.CurrentCamera
		-- Le module caméra de Roblox repasse en Custom à l'apparition du personnage
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		angle += dt * 0.04
		if vistaFrom and vistaTo then
			local t = os.clock()
			local pos = vistaFrom + Vector3.new(math.sin(t * 0.09) * 7, math.sin(t * 0.13) * 1.2, math.sin(t * 0.05) * 3)
			camera.CFrame = CFrame.lookAt(pos, vistaTo)
		else
			local pos = center + Vector3.new(math.cos(angle) * 30, 13 + math.sin(angle * 2) * 1.5, math.sin(angle) * 30)
			camera.CFrame = CFrame.lookAt(pos, center + Vector3.new(0, 1, 0))
		end
		pulse.Scale = 1 + (math.sin(os.clock() * 3) + 1) * 0.015
		freezeCharacter(true)
		-- Une expédition lancée par un autre joueur ferme le menu
		if player:GetAttribute("Status") == "active" then
			task.defer(begin)
		end
		local input = UserInputService.PreferredInput
		keyHint.Text = if input == Enum.PreferredInput.Gamepad then "Ⓐ  commencer" elseif input == Enum.PreferredInput.Touch then "" else "Entrée  commencer"
	end)

	begin = function()
		if not open then
			return
		end
		camera = workspace.CurrentCamera
		open = false
		Audio.play("UIClick")
		orbit:Disconnect()
		player:SetAttribute("MenuLift", false)
		freezeCharacter(false)
		camera.CameraType = Enum.CameraType.Custom
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			camera.CFrame = CFrame.lookAt(hrp.Position - hrp.CFrame.LookVector * 10 + Vector3.new(0, 4, 0), hrp.Position)
		end
		setGameGuis(true)
		GuiService.SelectedObject = nil
		local info = TweenInfo.new(0.5)
		TweenService:Create(veil, info, { BackgroundTransparency = 1 }):Play()
		for _, d in content:GetDescendants() do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				TweenService:Create(d, info, { TextTransparency = 1, TextStrokeTransparency = 1, BackgroundTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, info, { Transparency = 1 }):Play()
			end
		end
		task.delay(0.55, function()
			gui:Destroy()
		end)
	end
	start.Activated:Connect(begin)
	UserInputService.InputBegan:Connect(function(input, processed)
		if open and not processed and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter or input.KeyCode == Enum.KeyCode.ButtonA) then
			begin()
		end
	end)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = start
	end

	-- Si le personnage réapparaît pendant le menu, il reste figé
	player.CharacterAdded:Connect(function()
		if open then
			task.wait()
			freezeCharacter(true)
		end
	end)
end

return MainMenu
