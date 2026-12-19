--!strict
-- Kit d'interface « simulateur » (direction validée par Cyrille) : formes épaisses et
-- arrondies en relief, police Fredoka One, palette lagon (fonds), bouée (actions) et bois
-- clair (cadres). Les modèles sont construits dans Studio et exportés en
-- assets/replicated/UiKit.rbxm (ReplicatedStorage.StudioAssets.UiKit) : ce module ne fait
-- que les cloner et les remplir. Couleurs de la palette : attributs du dossier UiKit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Audio = require(script.Parent:WaitForChild("Audio"))

local Kit = {}

local folder: Folder = ReplicatedStorage:WaitForChild("StudioAssets"):WaitForChild("UiKit") :: Folder

Kit.FONT = Font.fromEnum(Enum.Font.FredokaOne)
Kit.LAGOON = folder:GetAttribute("Lagoon") :: Color3
Kit.DEEP = folder:GetAttribute("Deep") :: Color3
Kit.ORANGE = folder:GetAttribute("Orange") :: Color3
Kit.WOOD = folder:GetAttribute("Wood") :: Color3
Kit.INK = folder:GetAttribute("Ink") :: Color3
Kit.GREEN = Color3.fromRGB(64, 182, 92)
Kit.RED = Color3.fromRGB(232, 70, 60)
Kit.GREY = Color3.fromRGB(120, 130, 142)
Kit.GOLD = Color3.fromRGB(255, 226, 120)
Kit.SOFT = Color3.fromRGB(215, 234, 246)

function Kit.clone(name: string): any
	local t = folder:WaitForChild(name)
	return t:Clone()
end

-- Écran tactile : interface plus grosse (base 560 px de haut au lieu de 860) pour des
-- boutons faciles à toucher.
-- Studio seulement : l'attribut DevTouch du joueur simule un écran tactile (tests du sprint 05,
-- quand l'émulateur d'appareil n'est pas disponible). Sans effet en production.
local studio = game:GetService("RunService"):IsStudio()
function Kit.touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
		or (studio and Players.LocalPlayer:GetAttribute("DevTouch") == true)
end

-- ScreenGui avec un cadre à l'échelle de l'écran
function Kit.screen(name: string, order: number): (ScreenGui, Frame, UIScale)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local function rescale()
		local vy = gui.AbsoluteSize.Y
		if vy <= 0 then
			vy = workspace.CurrentCamera.ViewportSize.Y
		end
		scale.Scale = if Kit.touch() then math.clamp(vy / 520, 0.6, 1.3) else math.clamp(vy / 860, 0.6, 1.3)
		canvas.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	-- Simulation tactile de Studio (DevTouch) : même échelle que sur un vrai téléphone
	Players.LocalPlayer:GetAttributeChangedSignal("DevTouch"):Connect(rescale)
	rescale()
	return gui, canvas, scale
end

-- Bouton d'action (bloc en relief) ; couleur orange par défaut
function Kit.button(parent: Instance, text: string, color: Color3?, props: { [string]: any }?): ImageButton
	local b = Kit.clone("Button")
	b.ImageColor3 = color or Kit.ORANGE
	b.Label.Text = text
	for k, v in props or {} do
		(b :: any)[k] = v
	end
	b.Label.ZIndex = b.ZIndex + 1
	b.Parent = parent
	b.Activated:Connect(function()
		Audio.play("UIClick")
	end)
	return b
end

-- Change la couleur d'un bouton du kit et le rend inactif (gris) si besoin
function Kit.setButton(b: ImageButton, text: string?, color: Color3?, enabled: boolean?)
	if text then
		(b :: any).Label.Text = text
	end
	local on = enabled ~= false
	b.ImageColor3 = if on then (color or b.ImageColor3) else Kit.GREY
	b.AutoButtonColor = on
	b.Active = on
	b:SetAttribute("Disabled", not on)
end

-- Fond de panneau lagon avec cadre en bois, glissé derrière le contenu d'un cadre
function Kit.panel(frame: GuiObject, color: Color3?)
	local p = Kit.clone("Panel")
	p.Name = "KitPanel"
	p.Size = UDim2.fromScale(1, 1)
	p.ZIndex = frame.ZIndex
	p.Back.ZIndex = frame.ZIndex
	p.Back.ImageColor3 = color or Kit.LAGOON
	p.Wood.ZIndex = frame.ZIndex
	p.Parent = frame
	if frame:IsA("Frame") then
		frame.BackgroundTransparency = 1
	end
	local stroke = frame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = false
	end
	return p
end

-- Texte du kit : Fredoka One blanc cerné d'encre
function Kit.label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = Kit.FONT
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextSize = 20
	local s = Instance.new("UIStroke")
	s.Color = Kit.INK
	s.Thickness = 2
	s.Transparency = 0.1
	s.Parent = l
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

return Kit
