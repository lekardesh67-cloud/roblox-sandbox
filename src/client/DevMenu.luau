--!strict
-- Menu des outils de test (sprint 03A.1), STUDIO UNIQUEMENT : touche F6 ou petit bouton
-- « 🧪 TEST » en haut à gauche. N'existe que si le serveur a créé ReplicatedStorage.DevTools
-- (DevTools.luau, lui-même limité à Studio). Chaque commande est revérifiée par le serveur.
-- Pastille « PROFIL DE TEST » dès que le profil est passé en mémoire seule.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local DevConfig = require(Config:WaitForChild("DevTools"))
local Collection = require(Config:WaitForChild("Collection"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local DevMenu = {}

local player = Players.LocalPlayer

function DevMenu.start()
	if not RunService:IsStudio() or not DevConfig.Enabled then
		return
	end
	local folder = ReplicatedStorage:WaitForChild("DevTools", 30)
	local remote = folder and folder:WaitForChild("DevAction", 5) :: RemoteEvent?
	if not remote then
		return
	end
	local gui, canvas, scale = Kit.screen("DevMenu", 30)
	local toggle = Kit.button(canvas, "🧪 TEST · F6", Color3.fromRGB(255, 196, 61), { Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(150, 44) })
	toggle.Label.TextColor3 = Color3.fromRGB(46, 38, 34)
	local badge = Kit.label(canvas, { Position = UDim2.fromOffset(176, 12), Size = UDim2.fromOffset(330, 36), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 214, 90), Text = "PROFIL DE TEST · rien n'est sauvegardé", Visible = false })

	local panel: Frame? = nil
	local function close()
		if panel then
			panel:Destroy()
			panel = nil
		end
	end
	local function send(cmd: string, arg: any?)
		(remote :: RemoteEvent):FireServer(cmd, arg)
	end
	local function open()
		if panel or player:GetAttribute("Status") == "active" then
			return
		end
		local o = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 10 }, canvas)
		Ui.window(o)
		TweenService:Create(o, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 }):Play()
		panel = o
		local p = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(720, 560), ZIndex = 11 }, o)
		Kit.panel(p, Color3.fromRGB(70, 64, 58))
		Ui.fit(p, scale.Scale)
		Kit.label(p, { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 36), TextSize = 30, Text = "🧪 OUTILS DE TEST · STUDIO", ZIndex = 12, TextColor3 = Color3.fromRGB(255, 214, 90) })
		local status = Kit.label(p, { Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 22), TextSize = 16, ZIndex = 12, TextColor3 = Kit.SOFT })
		local y = 86
		local function row(title: string, buttons: { { any } })
			Kit.label(p, { Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(140, 50), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Text = title, ZIndex = 12 })
			local line = Ui.new("Frame", { Position = UDim2.fromOffset(170, y), Size = UDim2.new(1, -194, 0, 50), BackgroundTransparency = 1, ZIndex = 12 }, p)
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, line)
			local width = math.floor((520 - 8 * (#buttons - 1)) / #buttons)
			for i, b in buttons do
				local btn = Kit.button(line, b[1], b[3] or Kit.ORANGE, { Size = UDim2.fromOffset(width, 48), LayoutOrder = i, ZIndex = 13 })
				btn.Activated:Connect(b[2])
			end
			y += 62
		end
		row("Objets", {
			{ "Les 3 objets", function() send("respawn") end, Kit.GREEN },
			{ "Objet rare", function() send("rare") end, Color3.fromRGB(70, 150, 255) },
			{ "Objet mythique", function() send("mythic") end, Color3.fromRGB(235, 80, 120) },
		})
		local creditButtons = {}
		for _, n in DevConfig.Credits do
			table.insert(creditButtons, { `+{Ui.fmt(n)} cr`, function() send("credits", n) end, Kit.GOLD })
		end
		row("Crédits", creditButtons)
		local prestigeButtons = {}
		for _, n in DevConfig.Prestige do
			table.insert(prestigeButtons, { `+{n} prestige`, function() send("prestige", n) end, Color3.fromRGB(150, 110, 230) })
		end
		row("Prestige", prestigeButtons)
		local levelButtons = {}
		for i = 1, #Collection.Property do
			table.insert(levelButtons, { `Niv. {i}`, function() send("level", i) end, Kit.LAGOON })
		end
		row("Propriété", levelButtons)
		row("Stand", {
			{ "Remplir mon stand", function() send("fill") end, Kit.ORANGE },
			{ "Profil à zéro", function() send("reset") end, Kit.RED },
		})
		Kit.label(p, { Position = UDim2.fromOffset(24, y + 2), Size = UDim2.new(1, -48, 0, 44), TextSize = 15, TextWrapped = true, ZIndex = 12, TextColor3 = Kit.SOFT, Text = "Dès la première action, ton profil devient un profil de test en mémoire : ta vraie sauvegarde ne bouge plus. Ces outils n'existent pas hors de Studio." })
		Kit.button(p, "FERMER", Kit.DEEP, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(200, 52), ZIndex = 12 }).Activated:Connect(close)
		local function refresh()
			local lvl = (player:GetAttribute("PropertyLevel") :: number?) or 1
			status.Text = `Crédits {Ui.fmt((player:GetAttribute("Credits") :: number?) or 0)}  ·  Prestige {(player:GetAttribute("StandScore") :: number?) or 0}  ·  Propriété niv. {lvl} ({Collection.property(lvl).slots} places)  ·  À nettoyer {(player:GetAttribute("PendingCount") :: number?) or 0}`
		end
		local conn = player.AttributeChanged:Connect(refresh)
		o.Destroying:Connect(function()
			conn:Disconnect()
		end)
		refresh()
	end
	local function flip()
		if panel then
			close()
		else
			open()
		end
	end
	toggle.Activated:Connect(flip)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == DevConfig.Key and not processed then
			flip()
		end
	end)
	local function refreshVisible()
		local inRun = player:GetAttribute("Status") == "active"
		toggle.Visible = not inRun and not player:GetAttribute("MenuLift")
		badge.Visible = toggle.Visible and player:GetAttribute("TestProfile") == true
		if inRun then
			close()
		end
	end
	for _, attr in { "Status", "MenuLift", "TestProfile" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshVisible)
	end
	refreshVisible()
	local _ = gui
end

return DevMenu
