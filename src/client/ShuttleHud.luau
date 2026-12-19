--!strict
-- Navettes du port, côté joueur : bouton « Descendre » quand on est à bord, et fondu au
-- noir au départ (« En route vers l'hôtel »), jusqu'à la téléportation ou l'entrée dans l'hôtel.
-- Le compte à rebours lui-même est affiché par le Hud (pastille du haut).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Deco = require(script.Parent:WaitForChild("Deco"))
local Narration = require(script.Parent:WaitForChild("Narration"))

local ShuttleHud = {}

local player = Players.LocalPlayer

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
local HEAVY = Font.new(FAMILY, Enum.FontWeight.Heavy)

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	inst.Parent = parent
	return inst
end

function ShuttleHud.start()
	local gui = new("ScreenGui", { Name = "ShuttleHud", ResetOnSpawn = false, DisplayOrder = 12, IgnoreGuiInset = true }, player:WaitForChild("PlayerGui"))

	-- « Descendre » à côté de la pastille du compte à rebours
	local leave = new("TextButton", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0.5, 160, 0, 11), -- à droite de la pastille du compte à rebours
		Size = UDim2.fromOffset(140, 38),
		BackgroundColor3 = Color3.fromRGB(55, 58, 70),
		BackgroundTransparency = 0.15,
		TextColor3 = Color3.fromRGB(236, 237, 242),
		FontFace = BOLD,
		TextSize = 17,
		Text = "Descendre",
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, leave)
	new("UIStroke", { Color = Color3.fromRGB(70, 74, 88), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, leave)
	local leaveRemote = Net.get(Net.Names.LeaveBoat)
	leave.Activated:Connect(function()
		Audio.play("UIClick")
		leaveRemote:FireServer()
	end)

	-- Fondu de départ
	local fade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 50 }, gui)
	-- Textes ombrés d'encre : ils restent lisibles quand le noir se lève sur l'hôtel
	local title = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.new(0.92, 0, 0, 46),
		BackgroundTransparency = 1,
		TextColor3 = Deco.GOLD,
		FontFace = Deco.TITLE,
		TextScaled = true,
		Text = "EN ROUTE VERS L'HÔTEL…",
		TextTransparency = 1,
		TextStrokeColor3 = Deco.INK,
		TextStrokeTransparency = 1,
		ZIndex = 51,
	}, fade)
	new("UITextSizeConstraint", { MaxTextSize = 40 }, title)
	local sub = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.new(0.92, 0, 0, 28),
		BackgroundTransparency = 1,
		TextColor3 = Deco.IVORY,
		FontFace = Deco.BODY,
		TextScaled = true,
		Text = "",
		TextTransparency = 1,
		TextStrokeColor3 = Deco.INK,
		TextStrokeTransparency = 1,
		ZIndex = 51,
	}, fade)
	new("UITextSizeConstraint", { MaxTextSize = 22 }, sub)
	local first = false -- première entrée : phrase d'ambiance (sprint 05)
	local fadeToken = 0
	local function showFade(on: boolean)
		fadeToken += 1
		local info = TweenInfo.new(if on then 0.8 else 0.6)
		if on then
			fade.Visible = true
		end
		TweenService:Create(fade, info, { BackgroundTransparency = if on then 0 else 1 }):Play()
		TweenService:Create(title, info, { TextTransparency = if on then 0 else 1, TextStrokeTransparency = if on then 0.35 else 1 }):Play()
		TweenService:Create(sub, info, { TextTransparency = if on then 0 else 1, TextStrokeTransparency = if on then 0.35 else 1 }):Play()
		if not on then
			local token = fadeToken
			task.delay(0.65, function()
				if token == fadeToken then
					fade.Visible = false
				end
			end)
		end
	end

	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" then
			return
		end
		if data.type == "boatDepart" then
			-- Première entrée (sprint 05) : la phrase d'ambiance, dans le temps du fondu (rien
			-- n'est ajouté à l'attente). Ensuite, la version courte habituelle.
			first = Narration.firstRun()
			if first then
				title.Text = Deco.upper(Narration.TRANSITION_TITLE)
				sub.Text = Narration.TRANSITION_SUB
			else
				title.Text = "EN ROUTE VERS L'HÔTEL…"
				sub.Text = if data.size == 1 then "Seul contre l'hôtel. Bon courage." else `Équipe de {data.size} · navette {data.boat}`
			end
			showFade(true)
			-- Sécurité : si rien ne se passe (téléportation lente ou refusée), on rend la vue
			local token = fadeToken
			task.delay(20, function()
				if token == fadeToken then
					showFade(false)
				end
			end)
		elseif data.type == "boatCancel" then
			showFade(false)
		end
	end)
	-- Place de test : la partie démarre sur le même serveur, on lève le rideau dans l'hôtel.
	-- Première entrée : le noir se lève mais la phrase reste ~2,5 s sur la scène (le joueur
	-- bouge déjà), puis s'efface.
	player:GetAttributeChangedSignal("Status"):Connect(function()
		if player:GetAttribute("Status") == "active" and fade.Visible then
			if first then
				fadeToken += 1
				local token = fadeToken
				task.delay(0.4, function()
					TweenService:Create(fade, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
				end)
				task.delay(2.9, function()
					if token == fadeToken then
						showFade(false)
					end
				end)
			else
				task.delay(0.4, showFade, false)
			end
		end
	end)

	local function refresh()
		leave.Visible = player:GetAttribute("Boat") ~= nil and player:GetAttribute("Status") ~= "active"
	end
	player:GetAttributeChangedSignal("Boat"):Connect(refresh)
	player:GetAttributeChangedSignal("Status"):Connect(refresh)
	refresh()
end

return ShuttleHud
