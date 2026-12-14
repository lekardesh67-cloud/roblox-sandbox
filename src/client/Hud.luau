--!strict
-- Interface joueur du lot 1 : état de l'expédition, sac, oxygène, messages,
-- choix de remplacement quand le sac est plein, bilan de fin.
-- Tout est construit en code (tailles relatives) pour rester lisible sur mobile.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Floors = require(Config:WaitForChild("Floors"))
local Items = require(Config:WaitForChild("Items"))
local Tuning = require(Config:WaitForChild("Tuning"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Net = require(Shared:WaitForChild("Net"))

local player = Players.LocalPlayer

local Hud = {}

local DARK = Color3.fromRGB(18, 20, 28)
local TEXT = Color3.fromRGB(240, 240, 245)
local KIND_COLORS = {
	info = Color3.fromRGB(70, 90, 130),
	good = Color3.fromRGB(40, 140, 80),
	warn = Color3.fromRGB(190, 120, 30),
	bad = Color3.fromRGB(170, 50, 50),
}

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

local function round(inst: Instance, px: number?)
	new("UICorner", { CornerRadius = UDim.new(0, px or 10) }, inst)
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = TEXT,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for k, v in props do
		(l :: any)[k] = v
	end
	new("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 10 }, l)
	return l
end

function Hud.start()
	local gui = new("ScreenGui", { Name = "ExpeditionHud", ResetOnSpawn = false, IgnoreGuiInset = false }, player:WaitForChild("PlayerGui"))

	-- Panneau d'état (haut gauche).
	local panel = new("Frame", {
		Position = UDim2.new(0, 12, 0, 12),
		Size = UDim2.new(0.22, 0, 0.2, 0),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
	}, gui)
	new("UISizeConstraint", { MinSize = Vector2.new(190, 120), MaxSize = Vector2.new(320, 190) }, panel)
	round(panel)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, panel)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	local floorLabel = label(panel, { Size = UDim2.new(1, 0, 0.24, 0), LayoutOrder = 1 })
	local bagLabel = label(panel, { Size = UDim2.new(1, 0, 0.24, 0), LayoutOrder = 2 })
	local riskLabel = label(panel, { Size = UDim2.new(1, 0, 0.24, 0), LayoutOrder = 3, TextColor3 = Color3.fromRGB(255, 200, 110) })
	local bankLabel = label(panel, { Size = UDim2.new(1, 0, 0.24, 0), LayoutOrder = 4, TextColor3 = Color3.fromRGB(150, 230, 160) })

	-- Bandeau de phase (haut centre).
	local banner = label(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.new(0.42, 0, 0.065, 0),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	round(banner)

	-- Objectif de l'étage (sous le bandeau).
	local objective = label(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.065, 18),
		Size = UDim2.new(0.42, 0, 0.045, 0),
		BackgroundColor3 = Color3.fromRGB(60, 45, 15),
		BackgroundTransparency = 0.15,
		TextColor3 = Color3.fromRGB(255, 215, 120),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	round(objective, 8)
	new("UIStroke", { Color = Color3.fromRGB(255, 190, 70), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, objective)

	-- Oxygène (bas centre).
	local oxyFrame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.88, 0),
		Size = UDim2.new(0.3, 0, 0.035, 0),
		BackgroundColor3 = DARK,
		Visible = false,
	}, gui)
	round(oxyFrame, 8)
	local oxyFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(80, 180, 255) }, oxyFrame)
	round(oxyFill, 8)
	local oxyText = label(oxyFrame, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Text = "Oxygène" })

	-- Messages.
	local toastList = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.1, 0),
		Size = UDim2.new(0.42, 0, 0.3, 0),
		BackgroundTransparency = 1,
	}, gui)
	new("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center }, toastList)

	local function toast(text: string, kind: string)
		local t = label(toastList, {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundColor3 = KIND_COLORS[kind] or KIND_COLORS.info,
			BackgroundTransparency = 0.1,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = text,
		})
		round(t, 8)
		task.delay(3.5, function()
			t:Destroy()
		end)
	end

	-- Fenêtre modale générique.
	local function modal(title: string, lines: { string }, buttons: { { text: string, color: Color3?, onClick: () -> () } })
		local overlay = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 10 }, gui)
		local box = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.42, 0.6),
			BackgroundColor3 = DARK,
			ZIndex = 11,
		}, overlay)
		new("UISizeConstraint", { MinSize = Vector2.new(280, 240), MaxSize = Vector2.new(520, 520) }, box)
		round(box, 14)
		new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12) }, box)
		new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, box)
		local n = 0
		local function nextOrder()
			n += 1
			return n
		end
		label(box, { Size = UDim2.new(1, 0, 0, 40), Text = title, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 12, LayoutOrder = nextOrder() })
		for _, line in lines do
			label(box, { Size = UDim2.new(1, 0, 0, 28), Text = line, Font = Enum.Font.Gotham, ZIndex = 12, LayoutOrder = nextOrder() })
		end
		for _, b in buttons do
			local btn = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 40),
				BackgroundColor3 = b.color or Color3.fromRGB(60, 120, 200),
				TextColor3 = TEXT,
				Font = Enum.Font.GothamBold,
				TextScaled = true,
				Text = b.text,
				ZIndex = 12,
				LayoutOrder = nextOrder(),
			}, box)
			new("UITextSizeConstraint", { MaxTextSize = 22 }, btn)
			round(btn, 8)
			btn.Activated:Connect(function()
				overlay:Destroy()
				b.onClick()
			end)
		end
		return overlay
	end

	-- Mise à jour continue.
	local function bag(): { any }
		local ok, data = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("BagJson") or "[]")
		return if ok and type(data) == "table" then data else {}
	end

	local function fmtTime(endsAt: number): string
		return tostring(math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow())))
	end

	RunService.RenderStepped:Connect(function()
		local status = player:GetAttribute("Status")
		local floor = player:GetAttribute("Floor") or 1
		local floorCount = #Floors
		local inRun = status == "active"

		floorLabel.Text = if inRun then `Étage {floor}/{floorCount} · {Floors[floor].name}` else `Record : étage {player:GetAttribute("BestFloor") or 1}`
		bagLabel.Text = `Sac {#bag()}/{player:GetAttribute("BagCapacity") or Tuning.Bag.BaseCapacity}`
		riskLabel.Text = `À risque : {player:GetAttribute("BagValue") or 0} cr`
		bankLabel.Text = `Banque : {player:GetAttribute("Credits") or 0} cr`
		riskLabel.Visible = inRun

		local phase = ReplicatedStorage:GetAttribute("Phase")
		local endsAt = ReplicatedStorage:GetAttribute("PhaseEndsAt") or 0
		local roof = ReplicatedStorage:GetAttribute("RoofState")
		local roofEnds = ReplicatedStorage:GetAttribute("RoofEndsAt") or 0
		local text
		local objText = if inRun then ReplicatedStorage:GetAttribute(`Objective_{floor}`) else nil
		objective.Visible = objText ~= nil
		if objText then
			objective.Text = `🎯 {objText}`
		end

		if phase == "Lobby" then
			text = "Camp de Récup · Navette verte = expédition · Comptoir = boutique"
		elseif phase == "Countdown" then
			text = `Départ dans {fmtTime(endsAt)}`
		elseif phase == "Ending" then
			text = "Fin de l'expédition…"
		elseif not inRun then
			text = "Expédition en cours · attends la prochaine"
		elseif roof == "Calling" then
			text = `Hélicoptère dans {fmtTime(roofEnds)} s`
		elseif roof == "Open" then
			text = `EMBARQUEMENT ! {fmtTime(roofEnds)} s`
		elseif phase == "Prep" then
			text = `L'eau monte dans {fmtTime(endsAt)} s`
		else
			local wy = ReplicatedStorage:GetAttribute("WaterY") or 0
			local base = ReplicatedStorage:GetAttribute("FloorBaseY") or 0
			local h = ReplicatedStorage:GetAttribute("FloorHeight") or 12
			local waterFloor = math.max(1, math.floor((wy - base) / h) + 1)
			text = `L'eau monte ! Elle atteint l'étage {math.min(waterFloor, floorCount)}`
		end
		banner.Text = text

		local oxy = player:GetAttribute("Oxygen") or 0
		local oxyMax = player:GetAttribute("OxygenMax") or Tuning.Oxygen.Base
		oxyFrame.Visible = inRun and oxy < oxyMax - 0.05
		oxyFill.Size = UDim2.fromScale(math.clamp(oxy / oxyMax, 0, 1), 1)
		local danger = oxy <= Tuning.Oxygen.WarningAt
		oxyFill.BackgroundColor3 = if danger then Color3.fromRGB(230, 70, 60) else Color3.fromRGB(80, 180, 255)
		oxyText.Text = if danger then `REMONTE ! {string.format("%.1f", oxy)} s d'air` else `Oxygène {string.format("%.1f", oxy)} s`
	end)

	-- Événements serveur.
	Net.get(Net.Names.Notify).OnClientEvent:Connect(function(msg)
		toast(msg.text, msg.kind)
	end)

	local replaceRemote = Net.get(Net.Names.ReplaceChoice)
	Net.get(Net.Names.ChooseReplace).OnClientEvent:Connect(function(data)
		local buttons = {}
		for i, it in data.bag do
			local rarity = Items.Rarities[it.rarity]
			table.insert(buttons, {
				text = `Lâcher {it.name} ({it.value} cr)`,
				color = if rarity then rarity.color:Lerp(Color3.new(0, 0, 0), 0.45) else nil,
				onClick = function()
					replaceRemote:FireServer(i)
				end,
			})
		end
		table.insert(buttons, {
			text = "Annuler",
			color = Color3.fromRGB(80, 80, 90),
			onClick = function()
				replaceRemote:FireServer(nil)
			end,
		})
		modal("Sac plein", { `Prendre {data.item.name} ({data.item.value} cr) ?`, "L'objet lâché reste au sol." }, buttons)
	end)

	-- Boutique : Comptoir de Récup (reste ouverte pendant les achats).
	local buyRemote = Net.get(Net.Names.BuyUpgrade)
	local shopOverlay: Frame? = nil
	local function openShop()
		if shopOverlay then
			return
		end
		local overlay = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 20 }, gui)
		shopOverlay = overlay
		local box = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.5, 0.8),
			BackgroundColor3 = Color3.fromRGB(38, 28, 20),
			ZIndex = 21,
		}, overlay)
		new("UISizeConstraint", { MinSize = Vector2.new(300, 300), MaxSize = Vector2.new(620, 640) }, box)
		round(box, 14)
		new("UIStroke", { Color = Color3.fromRGB(215, 110, 40), Thickness = 3 }, box)
		new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, box)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, box)
		label(box, { Size = UDim2.new(1, 0, 0, 36), Text = "COMPTOIR DE RÉCUP", TextColor3 = Color3.fromRGB(255, 200, 80), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 22, LayoutOrder = 1 })
		local wallet = label(box, { Size = UDim2.new(1, 0, 0, 24), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 22, LayoutOrder = 2 })
		local list = new("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, -120),
			BackgroundTransparency = 1,
			ScrollBarThickness = 6,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ZIndex = 22,
			LayoutOrder = 3,
		}, box)
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		local refreshers: { () -> () } = {}
		for idx, def in Upgrades.List do
			local row = new("Frame", { Size = UDim2.new(1, -8, 0, 64), BackgroundColor3 = Color3.fromRGB(60, 45, 32), ZIndex = 23, LayoutOrder = idx }, list)
			round(row, 10)
			local title = label(row, { Position = UDim2.new(0, 10, 0, 4), Size = UDim2.new(0.62, -10, 0, 26), ZIndex = 24 })
			local desc = label(row, { Position = UDim2.new(0, 10, 0, 32), Size = UDim2.new(0.62, -10, 0, 24), Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(220, 210, 195), ZIndex = 24 })
			local btn = new("TextButton", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.new(0.36, 0, 0, 44),
				TextColor3 = TEXT,
				Font = Enum.Font.GothamBold,
				TextScaled = true,
				ZIndex = 24,
			}, row)
			new("UITextSizeConstraint", { MaxTextSize = 20 }, btn)
			round(btn, 8)
			local function refresh()
				local lvl = player:GetAttribute(`Upg_{def.id}`) or 0
				local maxLvl = #def.costs
				title.Text = if def.comingSoon then def.name else `{def.name} · niv. {lvl}/{maxLvl}`
				desc.Text = if def.comingSoon or def.effect == 0
					then def.description
					else `{def.description} (+{def.effect} {def.unit})`
				local cost = def.costs[lvl + 1]
				local credits = player:GetAttribute("Credits") or 0
				if def.comingSoon then
					btn.Text = "Bientôt"
					btn.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
				elseif not cost then
					btn.Text = "MAX"
					btn.BackgroundColor3 = Color3.fromRGB(150, 120, 40)
				else
					btn.Text = `Acheter · {cost} cr`
					btn.BackgroundColor3 = if credits >= cost then Color3.fromRGB(40, 150, 80) else Color3.fromRGB(110, 60, 50)
				end
			end
			btn.Activated:Connect(function()
				buyRemote:FireServer(def.id)
			end)
			table.insert(refreshers, refresh)
		end
		local close = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundColor3 = Color3.fromRGB(80, 80, 90),
			TextColor3 = TEXT,
			Font = Enum.Font.GothamBold,
			TextScaled = true,
			Text = "Fermer",
			ZIndex = 22,
			LayoutOrder = 4,
		}, box)
		new("UITextSizeConstraint", { MaxTextSize = 22 }, close)
		round(close, 8)
		local conn = player.AttributeChanged:Connect(function()
			wallet.Text = `Banque : {player:GetAttribute("Credits") or 0} cr · Record : étage {player:GetAttribute("BestFloor") or 1}`
			for _, r in refreshers do
				r()
			end
		end)
		wallet.Text = `Banque : {player:GetAttribute("Credits") or 0} cr · Record : étage {player:GetAttribute("BestFloor") or 1}`
		for _, r in refreshers do
			r()
		end
		close.Activated:Connect(function()
			conn:Disconnect()
			overlay:Destroy()
			shopOverlay = nil
		end)
	end
	Net.get(Net.Names.OpenShop).OnClientEvent:Connect(openShop)

	local TITLES = {
		extracted = "Extrait !",
		drowned = "Noyé…",
		dead = "Tu n'as pas survécu",
		late = "L'hélicoptère est parti sans toi",
	}
	Net.get(Net.Names.Summary).OnClientEvent:Connect(function(s)
		local lines = {}
		if s.result == "extracted" then
			table.insert(lines, `Sortie : {s.where}`)
			table.insert(lines, `Crédits gagnés : +{s.gained}`)
		else
			table.insert(lines, `Butin perdu : {s.lost} cr`)
		end
		table.insert(lines, `Étage atteint : {s.maxFloor} · Record : {s.bestFloor}`)
		table.insert(lines, `Banque : {s.credits} cr`)
		modal(TITLES[s.result] or "Fin", lines, { { text = "Continuer", onClick = function() end } })
	end)
end

return Hud
