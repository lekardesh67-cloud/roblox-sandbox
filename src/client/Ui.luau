--!strict
-- Outils d'interface partagés par les écrans de collection (nettoyage, catalogue, stand) :
-- mêmes couleurs, polices et boutons que le HUD, vignettes 3D des objets (vase, variantes,
-- silhouette), mise à l'échelle sur une base 860 px de haut.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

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
