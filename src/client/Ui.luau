--!strict
-- Outils d'interface partagés par les écrans de collection (nettoyage, catalogue, stand) :
-- mêmes couleurs, polices et boutons que le HUD, vignettes 3D des objets (vase, variantes,
-- silhouette), mise à l'échelle sur une base 860 px de haut.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local ItemStyle = require(Shared:WaitForChild("ItemStyle"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local Ui = {}

Ui.PANEL = Color3.fromRGB(12, 13, 18)
Ui.CARD = Color3.fromRGB(24, 26, 34)
Ui.LINE = Color3.fromRGB(70, 74, 88)
Ui.TEXT = Color3.fromRGB(236, 237, 242)
Ui.DIM = Color3.fromRGB(150, 156, 172)
Ui.ACCENT = Color3.fromRGB(255, 196, 90)
Ui.GOOD = Color3.fromRGB(110, 220, 140)
Ui.DANGER = Color3.fromRGB(235, 72, 60)
Ui.BLUE = Color3.fromRGB(70, 130, 220)
Ui.GREY = Color3.fromRGB(55, 58, 70)

---------------------------------------------------------------------------
-- Fenêtres à clics (port seulement) : tant qu'une fenêtre est ouverte, la souris est libre
-- (bouton Modal, solution native : elle libère la souris même à la première personne), la
-- caméra ne tourne plus et le personnage ne bouge plus. Appeler Ui.window(racine) à
-- l'ouverture : la fenêtre compte jusqu'à ce que sa racine soit détruite ou retirée.
-- En expédition, aucune fenêtre ne bloque le joueur : n'y ouvrir que des bandeaux.
---------------------------------------------------------------------------
local openWindows = 0
local lockGui: ScreenGui? = nil
local modalButton: TextButton? = nil
local cameraWasType: Enum.CameraType? = nil

-- Personnage figé en ancrant sa racine (comme le menu d'accueil) : l'expérience n'a pas de
-- PlayerModule classique, et toucher WalkSpeed entrerait en conflit avec le sprint.
local anchoredRoot: BasePart? = nil
local touchControlsWere: boolean? = nil

local function setLocked(locked: boolean)
	local player = Players.LocalPlayer
	if not lockGui then
		local g = Instance.new("ScreenGui")
		g.Name = "WindowLock"
		g.ResetOnSpawn = false
		g.DisplayOrder = -10
		local b = Instance.new("TextButton")
		b.Name = "ModalUnlock"
		b.Modal = true
		b.Text = ""
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromOffset(1, 1)
		b.Position = UDim2.fromOffset(-10, -10)
		b.Visible = false
		b.Parent = g
		g.Parent = player:WaitForChild("PlayerGui")
		lockGui, modalButton = g, b
	end
	(modalButton :: TextButton).Visible = locked
	local camera = workspace.CurrentCamera
	if locked then
		cameraWasType = camera.CameraType
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable -- garde le cadrage, ne tourne plus
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not root.Anchored then
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
			anchoredRoot = root
		end
		-- Mobile : le joystick et le bouton de saut s'effacent le temps de la fenêtre
		touchControlsWere = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
	else
		if cameraWasType and camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = cameraWasType
			-- Le personnage a pu réapparaître ailleurs pendant la fenêtre (bilan de fin) :
			-- lui réassigner la caméra la recale sur lui
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				camera.CameraSubject = nil
				camera.CameraSubject = hum
			end
		end
		cameraWasType = nil
		if anchoredRoot then
			anchoredRoot.Anchored = false
			anchoredRoot = nil
		end
		if touchControlsWere ~= nil then
			GuiService.TouchControlsEnabled = touchControlsWere
			touchControlsWere = nil
		end
	end
	player:SetAttribute("WindowOpen", if locked then true else nil)
end

function Ui.window(root: Instance)
	local counted = true
	openWindows += 1
	if openWindows == 1 then
		setLocked(true)
	end
	local function release()
		if not counted then
			return
		end
		counted = false
		openWindows = math.max(0, openWindows - 1)
		if openWindows == 0 then
			setLocked(false)
		end
	end
	root.Destroying:Connect(release)
	root.AncestryChanged:Connect(function()
		if not root:IsDescendantOf(game) then
			release()
		end
	end)
end

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
Ui.MEDIUM = Font.new(FAMILY, Enum.FontWeight.Medium)
Ui.BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
Ui.HEAVY = Font.new(FAMILY, Enum.FontWeight.Heavy)

function Ui.new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Ui.corner(inst: Instance, px: number)
	Ui.new("UICorner", { CornerRadius = UDim.new(0, px) }, inst)
end

function Ui.stroke(inst: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	return Ui.new("UIStroke", { Color = color, Thickness = thickness, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
end

function Ui.text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Ui.new("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = Ui.TEXT,
		FontFace = Ui.MEDIUM,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.75,
		TextStrokeColor3 = Color3.new(0, 0, 0),
	})
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

function Ui.button(parent: Instance, label: string, color: Color3, props: { [string]: any }?): TextButton
	local b = Ui.new("TextButton", { BackgroundColor3 = color, TextColor3 = Ui.TEXT, FontFace = Ui.BOLD, TextSize = 18, Text = label, AutoButtonColor = true })
	for k, v in props or {} do
		(b :: any)[k] = v
	end
	Ui.corner(b, 8)
	b.Parent = parent
	b.Activated:Connect(function()
		Audio.play("UIClick")
	end)
	return b
end

-- Panneau de fenêtre (taille en pixels) toujours entier à l'écran : sur un téléphone en
-- paysage, l'échelle minimale de l'écran ne suffit pas, on réduit alors le panneau seul.
-- baseScale : échelle voulue quand la place ne manque pas (1 par défaut).
function Ui.fit(panel: GuiObject, baseScale: number?)
	local s: UIScale = panel:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", {}, panel)
	local margin = 16
	local function update()
		local gui = panel:FindFirstAncestorOfClass("ScreenGui")
		if not gui then
			return
		end
		-- Échelles des parents (cadre de l'écran) multipliées
		local parentScale = 1
		local a = panel.Parent
		while a and a ~= gui do
			local us = a:FindFirstChildOfClass("UIScale")
			if us then
				parentScale *= us.Scale
			end
			a = a.Parent
		end
		local w = panel.Size.X.Offset * parentScale
		local h = panel.Size.Y.Offset * parentScale
		local avail = gui.AbsoluteSize
		local k = baseScale or 1
		if w > 0 then
			k = math.min(k, (avail.X - margin * 2) / w)
		end
		if h > 0 then
			k = math.min(k, (avail.Y - margin * 2) / h)
		end
		s.Scale = math.max(k, 0.3)
	end
	local function later()
		task.defer(update)
	end
	panel:GetPropertyChangedSignal("Size"):Connect(later)
	panel.AncestryChanged:Connect(later)
	local conn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(later)
	panel.Destroying:Connect(function()
		conn:Disconnect()
	end)
	update()
	later()
end

-- ScreenGui avec un cadre à l'échelle de l'écran (base 860 px de haut, comme le HUD)
function Ui.screen(name: string, order: number): (ScreenGui, Frame, UIScale)
	local player = Players.LocalPlayer
	local gui = Ui.new("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = order, IgnoreGuiInset = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local canvas = Ui.new("Frame", { Name = "Canvas", BackgroundTransparency = 1 }, gui)
	local scale = Ui.new("UIScale", {}, canvas)
	local function rescale()
		local vy = workspace.CurrentCamera.ViewportSize.Y
		scale.Scale = math.clamp(vy / 860, 0.6, 1.3)
		canvas.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
	return gui, canvas, scale
end

function Ui.rarity(id: string): any
	local def = Items.get(id)
	return (Items.Rarities :: any)[def and def.rarity or "Common"] or Items.Rarities.Common
end

-- Vignettes arc-en-ciel animées tant qu'elles existent
local animated: { Model } = {}
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i = #animated, 1, -1 do
		local m = animated[i]
		if m.Parent and m.Parent.Parent then
			ItemStyle.rainbow(m, t)
		else
			table.remove(animated, i)
		end
	end
end)

export type ViewOpts = { variant: string?, mud: boolean?, silhouette: boolean?, spin: boolean?, angle: number? }

-- Vignette 3D d'un objet. Renvoie le cadre et le modèle (nil si les modèles ne sont pas
-- encore publiés : l'émoji de l'objet s'affiche à la place).
function Ui.viewport(parent: Instance, id: string, opts: ViewOpts?): (ViewportFrame, Model?)
	local o: ViewOpts = opts or {}
	local vp = Ui.new("ViewportFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(175, 175, 185),
		LightColor = Color3.fromRGB(255, 245, 230),
		LightDirection = Vector3.new(-0.6, -1, -0.8),
		ImageColor3 = if o.silhouette then Color3.new(0, 0, 0) else Color3.new(1, 1, 1),
	}, parent)
	local templates = ReplicatedStorage:FindFirstChild("ItemTemplates")
	local template = templates and templates:FindFirstChild(id)
	if not (template and template:IsA("Model")) then
		local def = Items.get(id)
		Ui.text(parent, { Size = UDim2.fromScale(1, 1), Text = if o.silhouette then "?" else (def and def.icon or "?"), TextScaled = true, FontFace = Ui.HEAVY, TextColor3 = if o.silhouette then Color3.fromRGB(10, 10, 12) else Ui.TEXT })
		return vp, nil
	end
	local m = (template :: Model):Clone()
	m:PivotTo(CFrame.new())
	if o.mud then
		ItemStyle.mud(m, #id * 31)
	else
		ItemStyle.variant(m, o.variant)
		if o.variant == "rainbow" then
			table.insert(animated, m)
		end
	end
	m:PivotTo(CFrame.Angles(0, math.rad(o.angle or -30), 0))
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local cam = Ui.new("Camera", { FieldOfView = 30 }, vp)
	local dist = math.max(size.X, size.Y, size.Z) * 2.2
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0.45, -1).Unit * dist, cf.Position)
	vp.CurrentCamera = cam
	if o.spin then
		local base = math.rad(o.angle or -30)
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not vp.Parent then
				conn:Disconnect()
				return
			end
			m:PivotTo(CFrame.Angles(0, base + os.clock() * 0.8, 0))
		end)
	end
	return vp, m
end

-- Attend que le serveur ait publié les modèles des objets (au plus timeout secondes)
function Ui.waitTemplates(timeout: number)
	local t0 = os.clock()
	while os.clock() - t0 < timeout do
		local f = ReplicatedStorage:FindFirstChild("ItemTemplates")
		if f and f:FindFirstChild(Items.List[#Items.List].id) then
			return
		end
		task.wait(0.25)
	end
end

-- Nombre lisible : 100000 -> « 100 000 »
function Ui.fmt(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

-- Majuscules avec accents
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["â"] = "Â", ["î"] = "Î", ["ô"] = "Ô", ["ù"] = "Ù", ["û"] = "Û", ["ç"] = "Ç", ["œ"] = "Œ" }
function Ui.upper(s: string): string
	local out = string.upper(s)
	for lower, up in ACCENTS do
		out = string.gsub(out, lower, up)
	end
	return out
end

return Ui
