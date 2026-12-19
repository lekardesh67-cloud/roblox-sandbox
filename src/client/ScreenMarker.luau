--!strict
-- Repère à l'écran pour un point du monde (marqueurs à travers les murs, pings) : dessiné
-- en interface 2D, il reste lisible sur téléphone et se colle au bord de l'écran, avec une
-- flèche, quand la cible est hors champ ou derrière la caméra.

local Players = game:GetService("Players")

local ScreenMarker = {}

local player = Players.LocalPlayer
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
local MARGIN = 56
local TOP_BAND = 118 -- bas du bandeau d'objectif et de la pastille, en pixels d'écran

local gui: ScreenGui? = nil
local function layer(): ScreenGui
	if not gui then
		local g = Instance.new("ScreenGui")
		g.Name = "WorldMarkers"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = -1 -- sous le HUD et les panneaux
		g.Parent = player:WaitForChild("PlayerGui")
		gui = g
	end
	return gui :: ScreenGui
end

export type Marker = {
	frame: Frame,
	title: TextLabel,
	sub: TextLabel,
	arrow: TextLabel,
	place: (Marker, Vector3, string?) -> (),
	hide: (Marker) -> (),
	destroy: (Marker) -> (),
	setAlpha: (Marker, number) -> (),
}

function ScreenMarker.new(color: Color3, title: string, titleSize: number?): Marker
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Size = UDim2.fromOffset(200, 78)
	f.BackgroundTransparency = 1
	f.Visible = false
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(0.5, 0, 1, -10)
	dot.Size = UDim2.fromOffset(18, 18)
	dot.Rotation = 45
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	dot.Parent = f
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Transparency = 0.3
	st.Parent = dot
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(0, 0)
	t.Size = UDim2.new(1, 0, 0, 30)
	t.Text = title
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.15
	t.TextSize = titleSize or 26
	t.FontFace = HEAVY
	t.Parent = f
	local s = Instance.new("TextLabel")
	s.BackgroundTransparency = 1
	s.Position = UDim2.fromOffset(0, 30)
	s.Size = UDim2.new(1, 0, 0, 20)
	s.Text = ""
	s.TextColor3 = Color3.fromRGB(235, 235, 235)
	s.TextStrokeTransparency = 0.3
	s.TextSize = 17
	s.FontFace = BOLD
	s.Parent = f
	local a = Instance.new("TextLabel")
	a.Name = "Arrow"
	a.AnchorPoint = Vector2.new(0.5, 0.5)
	a.Position = UDim2.new(0.5, 0, 1, -10)
	a.Size = UDim2.fromOffset(40, 40)
	a.BackgroundTransparency = 1
	a.Text = "▲"
	a.TextColor3 = color
	a.TextStrokeTransparency = 0.2
	a.TextSize = 30
	a.FontFace = HEAVY
	a.Visible = false
	a.Parent = f
	f.Parent = layer()

	local m = {} :: any
	m.frame, m.title, m.sub, m.arrow = f, t, s, a
	function m.place(self: Marker, world: Vector3, subText: string?)
		local cam = workspace.CurrentCamera
		local vp = cam.ViewportSize
		local p, onScreen = cam:WorldToViewportPoint(world)
		local x, y = p.X, p.Y
		local inside = onScreen and x > MARGIN and x < vp.X - MARGIN and y > MARGIN + 40 and y < vp.Y - MARGIN
		if not inside then
			-- Hors champ : direction projetée sur l'écran, collée au bord
			local rel = cam.CFrame:PointToObjectSpace(world)
			local dx, dy = rel.X, -rel.Y
			if rel.Z > 0 then
				dx, dy = -dx, -dy -- derrière la caméra
			end
			if math.abs(dx) < 1e-3 and math.abs(dy) < 1e-3 then
				dy = 1
			end
			local cx, cy = vp.X / 2, vp.Y / 2
			local hx, hy = cx - MARGIN, cy - MARGIN - 20
			local k = math.min(hx / math.max(math.abs(dx), 1e-3), hy / math.max(math.abs(dy), 1e-3))
			if rel.Z < 0 and onScreen then
				k = math.min(k, 1) -- simplement trop près du bord
			end
			x, y = cx + dx * k, cy + dy * k + 20
			self.arrow.Rotation = math.deg(math.atan2(dx, -dy))
		end
		self.arrow.Visible = not inside
		local dot = self.frame:FindFirstChild("Dot") :: Frame
		dot.Visible = inside
		self.sub.Text = subText or ""
		-- Le texte reste entier à l'écran : le cadre est ramené vers l'intérieur, la flèche (ou
		-- le losange) garde le point exact collé au bord.
		local half = math.max(self.title.TextBounds.X, self.sub.TextBounds.X) / 2 + 8
		local fx = if vp.X > half * 2 then math.clamp(x, half, vp.X - half) else x
		-- Près du haut de l'écran, le texte passe sous le losange pour ne pas toucher le bandeau
		-- d'objectif (pixels d'écran : ce calque ignore la barre du haut)
		if y - 68 < TOP_BAND then
			self.arrow.Position = UDim2.new(0.5, x - fx, 0, 10)
			dot.Position = UDim2.new(0.5, x - fx, 0, 10)
			self.title.Position = UDim2.fromOffset(0, 24)
			self.sub.Position = UDim2.fromOffset(0, 54)
			self.frame.Position = UDim2.fromOffset(fx, y + 68)
		else
			self.arrow.Position = UDim2.new(0.5, x - fx, 1, -10)
			dot.Position = UDim2.new(0.5, x - fx, 1, -10)
			self.title.Position = UDim2.fromOffset(0, 0)
			self.sub.Position = UDim2.fromOffset(0, 30)
			self.frame.Position = UDim2.fromOffset(fx, y + 10)
		end
		self.frame.Visible = true
	end
	function m.hide(self: Marker)
		self.frame.Visible = false
	end
	function m.destroy(self: Marker)
		self.frame:Destroy()
	end
	function m.setAlpha(self: Marker, alpha: number)
		self.title.TextTransparency = 1 - alpha
		self.sub.TextTransparency = 1 - alpha
		self.arrow.TextTransparency = 1 - alpha
		local dot = self.frame:FindFirstChild("Dot") :: Frame
		dot.BackgroundTransparency = 1 - alpha
	end
	return m :: Marker
end

return ScreenMarker
