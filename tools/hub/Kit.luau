--!strict
-- Petites briques de construction pour les outils du hub (exécutés dans Studio, en Edit).

local Kit = {}

export type Props = { [string]: any }

local DEFAULTS: Props = {
	Anchored = true,
	CanTouch = false,
	TopSurface = Enum.SurfaceType.Smooth,
	BottomSurface = Enum.SurfaceType.Smooth,
	Material = Enum.Material.SmoothPlastic,
}

local function apply(p: Instance, props: Props?)
	for k, v in DEFAULTS do
		(p :: any)[k] = v
	end
	if props then
		for k, v in props do
			if k ~= "Tags" and k ~= "Attrs" then
				(p :: any)[k] = v
			end
		end
		if props.Tags then
			for _, t in props.Tags do
				p:AddTag(t)
			end
		end
		if props.Attrs then
			for k, v in props.Attrs do
				p:SetAttribute(k, v)
			end
		end
	end
end

function Kit.part(parent: Instance, name: string, size: Vector3, cf: CFrame, props: Props?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	apply(p, props)
	-- Petites pièces : pas d'ombre (performances mobiles)
	if size.X * size.Y * size.Z < 2 and not (props and props.CastShadow ~= nil) then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

-- Boîte entre deux coins (min, max)
function Kit.box(parent: Instance, name: string, a: Vector3, b: Vector3, props: Props?): Part
	local lo = a:Min(b)
	local hi = a:Max(b)
	return Kit.part(parent, name, hi - lo, CFrame.new((lo + hi) / 2), props)
end

-- Dalle posée sur un rectangle { x0, z0, x1, z1 }, dessus à topY
function Kit.slab(parent: Instance, name: string, r: { number }, topY: number, thick: number, props: Props?): Part
	return Kit.box(parent, name, Vector3.new(r[1], topY - thick, r[2]), Vector3.new(r[3], topY, r[4]), props)
end

function Kit.wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, props: Props?): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	apply(p, props)
	p.Parent = parent
	return p
end

function Kit.cyl(parent: Instance, name: string, length: number, diameter: number, cf: CFrame, props: Props?): Part
	-- Cylindre dont l'axe suit le X local de cf
	local p = Kit.part(parent, name, Vector3.new(length, diameter, diameter), cf, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Cylindre vertical (poteau, colonne, pot)
function Kit.post(parent: Instance, name: string, base: Vector3, height: number, diameter: number, props: Props?): Part
	return Kit.cyl(parent, name, height, diameter, CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), props)
end

function Kit.ball(parent: Instance, name: string, pos: Vector3, d: number, props: Props?): Part
	local p = Kit.part(parent, name, Vector3.new(d, d, d), CFrame.new(pos), props)
	p.Shape = Enum.PartType.Ball
	return p
end

-- Pièce entre deux points (corde, poutre)
function Kit.beam(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, h: number, props: Props?): Part
	local len = (b - a).Magnitude
	return Kit.part(parent, name, Vector3.new(w, h, len), CFrame.lookAt((a + b) / 2, b), props)
end

function Kit.model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	if parent then
		m.Parent = parent
	end
	return m
end

function Kit.folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
Kit.Font = FONT

-- Texte peint sur une face (enseigne). face par défaut : Front (le -Z local de la pièce).
function Kit.text(part: BasePart, text: string, color: Color3, opts: Props?): SurfaceGui
	local o = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = o.Name or "Label"
	gui.Face = o.Face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.PixelsPerStud or 40
	gui.LightInfluence = o.LightInfluence or 0.4
	gui.MaxDistance = o.MaxDistance or 250
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = o.Font or FONT
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = gui
	if o.Stroke then
		local s = Instance.new("UIStroke")
		s.Color = o.Stroke
		s.Thickness = o.StrokeThickness or 3
		s.Parent = label
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = label
	gui.Parent = part
	return gui
end

-- Étiquette flottante (repères du plan en volumes)
function Kit.tag(part: BasePart, text: string, color: Color3?): BillboardGui
	local b = Instance.new("BillboardGui")
	b.Name = "ZoneLabel"
	b.Size = UDim2.fromOffset(220, 40)
	b.StudsOffset = Vector3.new(0, 4, 0)
	b.AlwaysOnTop = true
	b.MaxDistance = 600
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.FontFace = FONT
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = l
	l.Parent = b
	b.Parent = part
	return b
end

-- Repère invisible (spawn, caméra, ancre)
function Kit.marker(parent: Instance, name: string, cf: CFrame, props: Props?): Part
	local p = Kit.part(parent, name, Vector3.new(1, 1, 1), cf, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	if props then
		apply(p, props)
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
	end
	return p
end

-- Rend la main à Studio dans les longues boucles
local budget = 0
function Kit.yield(n: number?)
	budget += n or 1
	if budget >= 250 then
		budget = 0
		task.wait()
	end
end

return Kit
