--!strict
-- Butin vivant côté joueur (prototypes du sprint 02) : petit panneau à droite quand le sac
-- contient le poisson chantant ou la cuvette en or. Gros boutons (mobile) et touches PC :
--   V = « Chut ! » (poisson), X = lâcher l'objet vivant à ses pieds.
-- Le serveur décide de tout (server/LivingLoot.luau) ; ici on affiche et on envoie l'intention.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg = require(Shared:WaitForChild("Config"):WaitForChild("LivingLoot"))
local Net = require(Shared:WaitForChild("Net"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local LivingHud = {}

local player = Players.LocalPlayer

function LivingHud.start()
	local act = Net.get(Net.Names.LivingAct)
	local gui, canvas = Kit.screen("LivingHud", 12)
	local panel = Instance.new("Frame")
	panel.Name = "Living"
	-- PC : à droite ; tactile : en haut à gauche, loin du joystick, du sprint et de la lampe
	local touchLayout = Kit.touch()
	panel.AnchorPoint = if touchLayout then Vector2.new(0, 0) else Vector2.new(1, 0.5)
	panel.Position = if touchLayout then UDim2.fromOffset(96, 142) else UDim2.new(1, -16, 0.58, 0)
	panel.Size = UDim2.fromOffset(300, 150)
	panel.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
	panel.BackgroundTransparency = 0.1
	panel.Visible = false
	panel.Parent = canvas
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = Kit.ORANGE
	stroke.Thickness = 3
	stroke.Parent = panel
	local title = Kit.label(panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 26), TextSize = 22, Text = "" })
	local info = Kit.label(panel, { Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 40), TextSize = 16, TextWrapped = true, TextColor3 = Kit.SOFT, Text = "" })
	local touch = Kit.touch()
	local shushBtn = Kit.button(panel, "", Kit.ORANGE, { Name = "Shush", Position = UDim2.fromOffset(10, 84), Size = UDim2.fromOffset(160, 54) })
	local dropBtn = Kit.button(panel, if touch then "LÂCHER" else "LÂCHER (X)", Kit.DEEP, { Name = "Drop", Position = UDim2.new(1, -124, 0, 84), Size = UDim2.fromOffset(114, 54) })
	;(dropBtn :: any).Label.TextSize = 18

	local carrying: string? = nil -- id de l'objet vivant porté (poisson prioritaire)
	local warnUntil = 0

	local function bag(): { any }
		local raw = player:GetAttribute("BagJson") :: string?
		if not raw or raw == "" then
			return {}
		end
		local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
		return if ok and type(list) == "table" then list else {}
	end

	local function refresh()
		local fish, toilet = false, false
		if player:GetAttribute("Status") == "active" then
			for _, it in bag() do
				if it.id == Cfg.Fish.Id and Cfg.Enabled.singing_fish then
					fish = true
				elseif it.id == Cfg.Toilet.Id and Cfg.Enabled.golden_toilet then
					toilet = true
				end
			end
		end
		carrying = if fish then Cfg.Fish.Id elseif toilet then Cfg.Toilet.Id else nil
		panel.Visible = carrying ~= nil
		if fish then
			local left = (player:GetAttribute("FishShush") :: number?) or Cfg.Fish.ShushUses
			local calm = ((player:GetAttribute("FishCalm") :: number?) or 0) - Workspace:GetServerTimeNow()
			title.Text = "🐠 POISSON CHANTANT"
			if os.clock() < warnUntil then
				info.Text = "<b>Il va chanter !</b> Le Groom va l'entendre."
				info.RichText = true
				info.TextColor3 = Kit.GOLD
			elseif calm > 0 then
				info.Text = `Calmé encore {math.ceil(calm)} s.`
				info.TextColor3 = Kit.SOFT
			else
				info.Text = "Il chante parfois : le Groom l'entend."
				info.TextColor3 = Kit.SOFT
			end
			shushBtn.Visible = true
			Kit.setButton(shushBtn, (if touch then "🤫 CHUT" else "🤫 CHUT (V)") .. ` ×{left}`, Kit.ORANGE, left > 0)
			;(shushBtn :: any).Label.TextSize = 18
		elseif toilet then
			title.Text = "🚽 CUVETTE EN OR"
			local helped = player:GetAttribute("ToiletHelped") == true
			local solo = #Players:GetPlayers() <= 1
			info.Text = if helped then "🤝 Un coéquipier t'aide : tu avances presque normalement." elseif solo then "Très lourde : tu avances lentement. Lâche-la pour fuir." else "Très lourde : un coéquipier à côté de toi aide à la porter."
			info.TextColor3 = if helped then Color3.fromRGB(140, 230, 150) else Kit.SOFT
			shushBtn.Visible = false
		end
	end

	local function shush()
		if carrying == Cfg.Fish.Id then
			act:FireServer({ op = "shush" })
		end
	end
	local function drop()
		if carrying then
			act:FireServer({ op = "drop", id = carrying })
		end
	end
	shushBtn.Activated:Connect(shush)
	dropBtn.Activated:Connect(drop)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not carrying then
			return
		end
		if input.KeyCode == Enum.KeyCode.V then
			shush()
		elseif input.KeyCode == Enum.KeyCode.X then
			drop()
		end
	end)

	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" or data.type ~= "living" then
			return
		end
		if data.kind == "fishWarn" then
			warnUntil = os.clock() + (data.seconds or 4)
			Audio.play("DuckSqueak", 0.4, 1.6)
			-- Le panneau pulse : il reste le temps de réagir
			task.spawn(function()
				for _ = 1, 6 do
					stroke.Color = Kit.RED
					task.wait(0.25)
					stroke.Color = Kit.ORANGE
					task.wait(0.25)
				end
			end)
			local s = panel:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			s.Parent = panel
			s.Scale = 1.15
			TweenService:Create(s, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		elseif data.kind == "fishShush" then
			warnUntil = 0
			Audio.play("UIClick", 1, 0.7)
		elseif data.kind == "fishSang" then
			warnUntil = 0
		end
		refresh()
	end)
	for _, attr in { "BagJson", "Status", "FishShush", "FishCalm", "ToiletHelped" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	task.spawn(function()
		while gui.Parent do
			if panel.Visible then
				refresh()
			end
			task.wait(0.5)
		end
	end)
	refresh()
end

return LivingHud
