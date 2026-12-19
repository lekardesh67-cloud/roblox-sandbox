--!strict
-- Primitives de construction partagées par HotelBuilder et Decor.

local Lights = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Lights"))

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

-- Luminaire selon la règle de Config/Lights : habille la pièce visible (diffuseur, abat-jour)
-- et y place la lumière. flicker : nil = tirage selon le type, true/false = imposé.
function Geo.fixture(part: BasePart, kind: string, rng: Random?, flicker: boolean?): PointLight
	local t = Lights.get(kind)
	part.Color = t.glow
	part.Material = t.material
	part.Transparency = t.transparency
	part:SetAttribute("LightKind", kind)
	local l = Geo.light(part, t.color, t.brightness, t.range, t.shadows)
	local f = if flicker ~= nil then flicker else (rng or Random.new()):NextNumber() < t.flicker
	if f then
		part:AddTag("Flicker")
	end
	return l
end



---------------------------------------------------------------------------
-- Anti z-fighting
---------------------------------------------------------------------------
-- Deux faces coplanaires, orientées pareil et qui se recouvrent, clignotent à l'écran.
-- Pour chaque paire VISIBLE (le point juste devant la face n'est pas enfoui dans une
-- autre pièce), la plus petite pièce est avancée de Z_OFFSET sur cette face.
-- Le modèle doit être dans Workspace (requêtes spatiales).

local Z_EPS = 0.03
local Z_OFFSET = 0.05
local AXES = { "X", "Y", "Z" }

local function aligned(cf: CFrame): boolean
	for _, v in { cf.RightVector, cf.UpVector, cf.LookVector } do
		if math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) < 0.999 then
			return false
		end
	end
	return true
end

type Entry = { p: BasePart, min: Vector3, max: Vector3, vol: number }

local function solid(p: BasePart): boolean
	return p.Transparency < 0.5 and not (p:IsA("Part") and p.Shape ~= Enum.PartType.Block)
end

local function collect(root: Instance): { Entry }
	local list = {}
	local function consider(d: Instance)
		if d:IsA("BasePart") and d.Transparency < 0.98 and not d:IsA("MeshPart") and not (d:IsA("Part") and d.Shape ~= Enum.PartType.Block) then
			local cf = d.CFrame
			if aligned(cf) then
				local half = cf:VectorToWorldSpace(d.Size / 2)
				half = Vector3.new(math.abs(half.X), math.abs(half.Y), math.abs(half.Z))
				table.insert(list, { p = d, min = cf.Position - half, max = cf.Position + half, vol = d.Size.X * d.Size.Y * d.Size.Z })
			end
		end
	end
	consider(root)
	for _, d in root:GetDescendants() do
		consider(d)
	end
	return list
end

local probeParams = OverlapParams.new()
probeParams.RespectCanCollide = false

-- Un point est-il enfoui dans une pièce opaque autre que a et b ?
local function buried(point: Vector3, a: BasePart, b: BasePart): boolean
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(point), Vector3.new(0.01, 0.01, 0.01), probeParams) do
		if p ~= a and p ~= b and solid(p) and aligned(p.CFrame) then
			return true
		end
	end
	return false
end

local function vec(ax: string, v: number, o1: string, v1: number, o2: string, v2: number): Vector3
	local t = { X = 0, Y = 0, Z = 0 }
	t[ax] = v
	t[o1] = v1
	t[o2] = v2
	return Vector3.new(t.X, t.Y, t.Z)
end

local function findVisiblePairs(list: { Entry }, onPair: (small: Entry, axis: string, positive: boolean) -> ())
	local cell = 16
	local grid: { [string]: { number } } = {}
	for i, e in list do
		for gx = math.floor(e.min.X / cell), math.floor(e.max.X / cell) do
			for gy = math.floor(e.min.Y / cell), math.floor(e.max.Y / cell) do
				for gz = math.floor(e.min.Z / cell), math.floor(e.max.Z / cell) do
					local k = `{gx},{gy},{gz}`
					local bucket = grid[k]
					if not bucket then
						bucket = {}
						grid[k] = bucket
					end
					table.insert(bucket, i)
				end
			end
		end
	end
	local seen: { [number]: boolean } = {}
	local t0 = os.clock()
	for _, bucket in grid do
		if os.clock() - t0 > 0.05 then
			task.wait() -- laisse respirer le moteur sur les gros modèles
			t0 = os.clock()
		end
		for a = 1, #bucket do
			for b = a + 1, #bucket do
				local i, j = bucket[a], bucket[b]
				local key = if i < j then i * 1000003 + j else j * 1000003 + i
				if seen[key] then
					continue
				end
				seen[key] = true
				local A, Bv = list[i], list[j]
				local amin, amax, bmin, bmax = A.min :: any, A.max :: any, Bv.min :: any, Bv.max :: any
				for ai, ax in AXES do
					local o1, o2 = AXES[(ai % 3) + 1], AXES[((ai + 1) % 3) + 1]
					local lo1, hi1 = math.max(amin[o1], bmin[o1]), math.min(amax[o1], bmax[o1])
					local lo2, hi2 = math.max(amin[o2], bmin[o2]), math.min(amax[o2], bmax[o2])
					local ov0 = math.min(amax[ax], bmax[ax]) - math.max(amin[ax], bmin[ax])
					if hi1 - lo1 > 0.05 and hi2 - lo2 > 0.05 and ov0 >= -0.001 then
						local small = if A.vol < Bv.vol or (A.vol == Bv.vol and i < j) then A else Bv
						for _, positive in { true, false } do
							local pa = if positive then amax[ax] else amin[ax]
							local pb = if positive then bmax[ax] else bmin[ax]
							if math.abs(pa - pb) < Z_EPS then
								-- Échantillons juste devant la face commune
								local out = pa + (if positive then 0.03 else -0.03)
								local m1, m2 = math.min(0.2, (hi1 - lo1) / 4), math.min(0.2, (hi2 - lo2) / 4)
								local visible = false
								for _, s in { { 0.5, 0.5 }, { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
									local u = lo1 + m1 + (hi1 - lo1 - 2 * m1) * s[1]
									local v = lo2 + m2 + (hi2 - lo2 - 2 * m2) * s[2]
									if not buried(vec(ax, out, o1, u, o2, v), A.p, Bv.p) then
										visible = true
										break
									end
								end
								if visible then
									onPair(small, ax, positive)
								end
							end
						end
					end
				end
			end
		end
	end
end

-- Nombre de paires de faces coplanaires visibles (diagnostic).
function Geo.countZFighting(root: Instance): number
	local n = 0
	findVisiblePairs(collect(root), function()
		n += 1
	end)
	return n
end

local function dezfightPass(root: Instance): number
	local list = collect(root)
	local grow: { [Entry]: { [string]: boolean } } = {}
	local count = 0
	findVisiblePairs(list, function(small, ax, positive)
		local g = grow[small]
		if not g then
			g = {}
			grow[small] = g
		end
		local key = (if positive then "+" else "-") .. ax
		if not g[key] then
			g[key] = true
			count += 1
		end
	end)
	for e, g in grow do
		local dMin = Vector3.new(if g["-X"] then Z_OFFSET else 0, if g["-Y"] then Z_OFFSET else 0, if g["-Z"] then Z_OFFSET else 0)
		local dMax = Vector3.new(if g["+X"] then Z_OFFSET else 0, if g["+Y"] then Z_OFFSET else 0, if g["+Z"] then Z_OFFSET else 0)
		local min, max = e.min - dMin, e.max + dMax
		local rot = e.p.CFrame.Rotation
		local localSize = rot:VectorToObjectSpace(max - min)
		e.p.Size = Vector3.new(math.abs(localSize.X), math.abs(localSize.Y), math.abs(localSize.Z))
		e.p.CFrame = rot + (min + max) / 2
	end
	return count
end

-- Corrige le z-fighting visible d'un modèle (plusieurs passes au besoin).
function Geo.cleanZFighting(root: Instance): number
	local total = 0
	for _ = 1, 3 do
		local n = dezfightPass(root)
		total += n
		if n == 0 then
			break
		end
	end
	return total
end

return Geo
