--!strict
-- Équipe pendant l'expédition (coopération, sprint 02) : liste compacte en haut à droite
-- (état, étage, valeur du sac de chaque coéquipier) et repère au-dessus des coéquipiers
-- éloignés, visible à travers les murs. Rien ne dépend du chat vocal.
-- Lit les attributs publics des joueurs : Status, Floor, BagValue, Badges.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent:WaitForChild("Kit"))
local ScreenMarker = require(script.Parent:WaitForChild("ScreenMarker"))

local Team = {}

local player = Players.LocalPlayer
local IN_RUN = { active = true, extracted = true, dead = true, drowned = true, caught = true, late = true }
local MARKER_FROM = 22 -- studs : au-delà, un repère montre le coéquipier

local function stateText(p: Player): (string, Color3)
	local st = p:GetAttribute("Status")
	if st == "active" then
		local badges = (p:GetAttribute("Badges") :: number?) or 0
		return `Ét. {(p:GetAttribute("Floor") :: number?) or 1}  ·  {(p:GetAttribute("BagValue") :: number?) or 0} cr` .. (if badges > 0 then `  ·  🪪{badges}` else ""), Color3.fromRGB(140, 230, 150)
	elseif st == "extracted" then
		return "✅ sorti", Kit.GOLD
	elseif st == "late" then
		return "⌛ hélico raté", Kit.GREY
	end
	return "💀 tombé · son badge ?", Color3.fromRGB(255, 120, 110)
end

function Team.start()
	local gui, canvas = Kit.screen("TeamHud", 6)
	local panel = Instance.new("Frame")
	panel.Name = "Team"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = if Kit.touch() then UDim2.new(1, -16, 0, 4) else UDim2.new(1, -16, 0, 150) -- tactile : au-dessus du bouton PING
	panel.Size = UDim2.fromOffset(270, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
	panel.BackgroundTransparency = 0.25
	panel.Visible = false
	panel.Parent = canvas
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = panel
	Kit.label(panel, { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 22), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Kit.SOFT, Text = "ÉQUIPE" })
	local mine = Kit.label(panel, { LayoutOrder = 999, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Kit.GOLD, Text = "", Visible = false })

	local rows: { [Player]: TextLabel } = {}
	local markers: { [Player]: ScreenMarker.Marker } = {}

	local function teammates(): { Player }
		local out = {}
		for _, p in Players:GetPlayers() do
			if p ~= player and IN_RUN[p:GetAttribute("Status") :: string] then
				table.insert(out, p)
			end
		end
		return out
	end

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		local inRun = player:GetAttribute("Status") == "active"
		local list = if inRun then teammates() else {}
		local keep: { [Player]: boolean } = {}
		acc += dt
		local refresh = acc > 0.3
		if refresh then
			acc = 0
		end
		for i, p in list do
			keep[p] = true
			local row = rows[p]
			if not row then
				row = Kit.label(panel, { Size = UDim2.new(1, 0, 0, 22), TextSize = 16, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "" })
				rows[p] = row
			end
			row.LayoutOrder = i
			if refresh then
				local text, color = stateText(p)
				row.Text = `<b>{p.DisplayName}</b>  {text}`
				row.TextColor3 = color
			end
			-- Repère au-dessus du coéquipier actif éloigné
			local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local active = p:GetAttribute("Status") == "active"
			local m = markers[p]
			if active and head and root and (head.Position - root.Position).Magnitude > MARKER_FROM then
				if not m then
					m = ScreenMarker.new(Color3.fromRGB(120, 220, 255), p.DisplayName, 18)
					markers[p] = m
				end
				local d = math.floor((head.Position - root.Position).Magnitude * 0.28 + 0.5);
				(m :: ScreenMarker.Marker):place(head.Position + Vector3.new(0, 1.5, 0), `Ét. {(p:GetAttribute("Floor") :: number?) or 1} · {d} m`)
				;(m :: ScreenMarker.Marker):setAlpha(0.85)
			elseif m then
				m:hide()
			end
		end
		for p, row in rows do
			if not keep[p] then
				row:Destroy()
				rows[p] = nil
			end
		end
		for p, m in markers do
			if not keep[p] then
				m:destroy()
				markers[p] = nil
			end
		end
		local badges = (player:GetAttribute("Badges") :: number?) or 0
		mine.Visible = inRun and badges > 0
		if mine.Visible then
			mine.Text = `🪪 Tu portes {badges} badge(s) : sors vivant pour les rapporter !`
		end
		panel.Visible = inRun and (#list > 0 or badges > 0)
	end)
	local _ = gui
end

return Team
