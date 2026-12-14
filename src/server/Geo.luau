--!strict
-- Primitives de construction partagées par HotelBuilder et Decor.

local Geo = {}

export type Rect = { number } -- { x0, z0, x1, z1 }
export type Frame = {
	W: number,
	D: number,
	toWorld: (u: number, v: number, y: number) -> Vector3,
	dirIn: Vector3, -- direction de l'entrée vers le fond (v croissant)
}

function Geo.part(parent: Instance?, name: string, size: Vector3, cframe: CFrame, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Pavé aligné aux axes défini par deux coins quelconques.
function Geo.box(parent: Instance?, name: string, a: Vector3, b: Vector3, props: { [string]: any }?): Part?
	local min = a:Min(b)
	local max = a:Max(b)
	local size = max - min
	if size.X <= 0.02 or size.Y <= 0.02 or size.Z <= 0.02 then
		return nil
	end
	return Geo.part(parent, name, size, CFrame.new((min + max) / 2), props)
end

function Geo.cylinder(parent: Instance?, name: string, center: Vector3, radius: number, height: number, props: { [string]: any }?): Part
	local p = Geo.part(parent, name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Geo.ball(parent: Instance?, name: string, center: Vector3, diameter: number, props: { [string]: any }?): Part
	local p = Geo.part(parent, name, Vector3.one * diameter, CFrame.new(center), props)
	p.Shape = Enum.PartType.Ball
	return p
end

function Geo.marker(parent: Instance?, name: string, tag: string, position: Vector3, attrs: { [string]: any }?): Part
	local p = Geo.part(parent, name, Vector3.one, CFrame.new(position), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	p:AddTag(tag)
	if attrs then
		for k, v in attrs do
			p:SetAttribute(k, v)
		end
	end
	return p
end

-- Repère local d'une pièce : u le long du mur d'entrée, v de l'entrée (0) vers le fond (D).
function Geo.frame(rect: Rect, facing: string, origin: Vector3): Frame
	local x0, z0, x1, z1 = rect[1] + origin.X, rect[2] + origin.Z, rect[3] + origin.X, rect[4] + origin.Z
	if facing == "N" then
		return {
			W = x1 - x0,
			D = z1 - z0,
			toWorld = function(u, v, y)
				return Vector3.new(x0 + u, y, z1 - v)
			end,
			dirIn = Vector3.new(0, 0, -1),
		}
	elseif facing == "S" then
		return {
			W = x1 - x0,
			D = z1 - z0,
			toWorld = function(u, v, y)
				return Vector3.new(x1 - u, y, z0 + v)
			end,
			dirIn = Vector3.new(0, 0, 1),
		}
	elseif facing == "E" then
		return {
			W = z1 - z0,
			D = x1 - x0,
			toWorld = function(u, v, y)
				return Vector3.new(x1 - v, y, z0 + u)
			end,
			dirIn = Vector3.new(-1, 0, 0),
		}
	else
		return {
			W = z1 - z0,
			D = x1 - x0,
			toWorld = function(u, v, y)
				return Vector3.new(x0 + v, y, z1 - u)
			end,
			dirIn = Vector3.new(1, 0, 0),
		}
	end
end

function Geo.lbox(parent: Instance?, f: Frame, name: string, u0: number, v0: number, y0: number, u1: number, v1: number, y1: number, props: { [string]: any }?): Part?
	return Geo.box(parent, name, f.toWorld(u0, v0, y0), f.toWorld(u1, v1, y1), props)
end

-- Remplit `full` en excluant les rectangles `holes` (découpage en grille + fusion par ligne).
function Geo.fillRect(full: Rect, holes: { Rect }, emit: (x0: number, z0: number, x1: number, z1: number) -> ())
	local xs, zs = { full[1], full[3] }, { full[2], full[4] }
	for _, h in holes do
		for _, x in { h[1], h[3] } do
			if x > full[1] and x < full[3] then
				table.insert(xs, x)
			end
		end
		for _, z in { h[2], h[4] } do
			if z > full[2] and z < full[4] then
				table.insert(zs, z)
			end
		end
	end
	table.sort(xs)
	table.sort(zs)
	local function inHole(x: number, z: number): boolean
		for _, h in holes do
			if x > h[1] and x < h[3] and z > h[2] and z < h[4] then
				return true
			end
		end
		return false
	end
	for j = 1, #zs - 1 do
		local za, zb = zs[j], zs[j + 1]
		if zb - za > 0.01 then
			local runStart: number? = nil
			for i = 1, #xs - 1 do
				local xa, xb = xs[i], xs[i + 1]
				local filled = xb - xa > 0.01 and not inHole((xa + xb) / 2, (za + zb) / 2)
				if filled and not runStart then
					runStart = xa
				elseif not filled and runStart then
					emit(runStart, za, xa, zb)
					runStart = nil
				end
			end
			if runStart then
				emit(runStart, za, xs[#xs], zb)
			end
		end
	end
end

export type Opening = { a: number, b: number, bottom: number, top: number }

-- Mur le long d'une ligne (axis "X" : ligne z = fixed, de from à to en X ; axis "Z" : ligne x = fixed).
-- Les ouvertures sont exprimées dans la même coordonnée que from/to, et en hauteur absolue.
function Geo.wall(parent: Instance?, axis: string, fixed: number, from: number, to: number, y0: number, y1: number, thickness: number, openings: { Opening }, props: { [string]: any }, lowerProps: { [string]: any }?, lowerHeight: number?)
	table.sort(openings, function(p, q)
		return p.a < q.a
	end)
	local function piece(a: number, b: number, ya: number, yb: number)
		if b - a < 0.05 or yb - ya < 0.05 then
			return
		end
		local function emit(yA: number, yB: number, pr: { [string]: any })
			if axis == "X" then
				Geo.box(parent, "Wall", Vector3.new(a, yA, fixed - thickness / 2), Vector3.new(b, yB, fixed + thickness / 2), pr)
			else
				Geo.box(parent, "Wall", Vector3.new(fixed - thickness / 2, yA, a), Vector3.new(fixed + thickness / 2, yB, b), pr)
			end
		end
		if lowerProps and lowerHeight and ya < y0 + lowerHeight then
			local split = math.min(yb, y0 + lowerHeight)
			emit(ya, split, lowerProps)
			if yb > split then
				emit(split, yb, props)
			end
		else
			emit(ya, yb, props)
		end
	end
	local cursor = from
	for _, o in openings do
		local a, b = math.max(o.a, from), math.min(o.b, to)
		if b > a then
			piece(cursor, a, y0, y1)
			piece(a, b, y0, o.bottom)
			piece(a, b, o.top, y1)
			cursor = b
		end
	end
	piece(cursor, to, y0, y1)
end

-- Panneau avec texte lumineux (SurfaceGui sur la face avant, orientée vers `facingDir`).
function Geo.plate(parent: Instance?, name: string, position: Vector3, facingDir: Vector3, size: Vector2, text: string, textColor: Color3, bg: Color3?): Part
	local cf = if math.abs(facingDir.Unit.Y) > 0.99
		then CFrame.new(position) * CFrame.Angles(math.rad(if facingDir.Y > 0 then 90 else -90), 0, 0)
		else CFrame.lookAt(position, position + facingDir)
	local p = Geo.part(parent, name, Vector3.new(size.X, size.Y, 0.2), cf, {
		Color = bg or Color3.fromRGB(20, 22, 26),
		CanCollide = false,
		CanQuery = false,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = textColor
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	gui.Parent = p
	return p
end

function Geo.light(parent: Instance, color: Color3, brightness: number, range: number, shadows: boolean?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness * 0.55 -- intérieurs tamisés : ambiance inquiétante
	l.Range = range
	l.Shadows = shadows == true
	l.Parent = parent
	return l
end

return Geo
