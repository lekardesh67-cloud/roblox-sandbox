--!strict
-- Sauvetage par badge (coopération, sprint 02) : quand un joueur tombe dans l'hôtel avec
-- un sac non vide et qu'un coéquipier est encore en jeu, son badge d'employé reste sur
-- place. Le coéquipier qui le ramasse et sort vivant rapporte au port les trouvailles du
-- tombé (elles arrivent dans ses objets à nettoyer). Si le porteur tombe à son tour, les
-- badges qu'il portait retombent à ses pieds. Aucun chat vocal requis : tout est affiché.
-- Réglages : Tuning.Coop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tuning = require(Shared:WaitForChild("Config"):WaitForChild("Tuning"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

local Rescue = {}

type Item = { id: string, name: string, rarity: string, value: number, pickupId: number? }
type Badge = { victim: Player, items: { Item }, value: number }
export type Hooks = {
	active: (Player) -> boolean, -- joueur encore en jeu dans l'hôtel
	say: (Player?, string, string?) -> (),
	deliver: (Player, { Item }) -> (), -- trouvailles envoyées au port (objets à nettoyer)
}

local hooks: Hooks? = nil
local carried: { [Player]: { Badge } } = {}
local lying: { Model } = {}

local function valueOf(items: { Item }): number
	local v = 0
	for _, it in items do
		v += it.value
	end
	return v
end

local function publish(player: Player)
	local list = carried[player]
	player:SetAttribute("Badges", if list and #list > 0 then #list else nil)
end

local function spawnBadge(badge: Badge, position: Vector3)
	local h = hooks :: Hooks
	local m = Instance.new("Model")
	m.Name = "Badge_" .. badge.victim.Name
	local card = Instance.new("Part")
	card.Name = "Card"
	card.Anchored = true
	card.CanCollide = false
	card.Size = Vector3.new(1.2, 0.08, 0.8)
	card.Color = Color3.fromRGB(240, 200, 80)
	card.Material = Enum.Material.SmoothPlastic
	card.CFrame = CFrame.new(position + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, math.random() * math.pi, 0)
	card:SetAttribute("RescueBadge", badge.victim.UserId)
	card.Parent = m
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 120)
	light.Range = 10
	light.Brightness = 2
	light.Parent = card
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 54)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Parent = card
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 226, 120)
	label.TextStrokeTransparency = 0.3
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.Text = `🪪 Badge de {badge.victim.DisplayName}\n{#badge.items} trouvaille(s) · {badge.value} cr`
	label.Parent = gui
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Récupérer le badge"
	prompt.ObjectText = `Badge de {badge.victim.DisplayName}`
	prompt.HoldDuration = Tuning.Coop.BadgeHold
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = card
	prompt.Triggered:Connect(function(player)
		if not m.Parent or not h.active(player) or player == badge.victim then
			return
		end
		m:Destroy()
		local list = carried[player] or {}
		carried[player] = list
		table.insert(list, badge)
		publish(player)
		Sfx.to(player, "Pickup")
		h.say(player, `🪪 Tu portes le badge de {badge.victim.DisplayName} : sors vivant pour rapporter ses {#badge.items} trouvaille(s) !`, "good")
		if badge.victim.Parent then
			h.say(badge.victim, `🪪 {player.DisplayName} a ramassé ton badge ! S'il sort, tes trouvailles reviennent au port.`, "good")
		end
		Telemetry.event(player, "Sauvetage_Badge", badge.value, "pris")
	end)
	m.Parent = Workspace
	table.insert(lying, m)
end

-- Un joueur tombe : badge au sol si un coéquipier peut encore le sauver ; ses propres
-- badges portés retombent aussi.
function Rescue.onFall(victim: Player, items: { Item }, position: Vector3?)
	local h = hooks
	if not h or not position then
		carried[victim] = nil
		return
	end
	local carriedBadges = carried[victim]
	carried[victim] = nil
	publish(victim)
	local anyone = false
	for _, p in Players:GetPlayers() do
		if p ~= victim and h.active(p) then
			anyone = true
		end
	end
	if not anyone then
		return
	end
	for _, b in carriedBadges or {} do
		spawnBadge(b, position + Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1))
	end
	if #items > 0 then
		spawnBadge({ victim = victim, items = table.clone(items), value = valueOf(items) }, position)
		h.say(nil, `🪪 Le badge de {victim.DisplayName} est resté dans l'hôtel : ramenez-le !`, "warn")
	end
end

-- Sortie vivante : les badges portés livrent leurs trouvailles au port
function Rescue.onExtract(rescuer: Player)
	local h = hooks
	local list = carried[rescuer]
	carried[rescuer] = nil
	publish(rescuer)
	if not h or not list then
		return
	end
	for _, b in list do
		if b.victim.Parent then
			h.deliver(b.victim, b.items)
			h.say(b.victim, `🪪 {rescuer.DisplayName} a ramené ton badge : tes {#b.items} trouvaille(s) t'attendent au port !`, "good")
			h.say(rescuer, `🪪 Badge de {b.victim.DisplayName} rapporté : merci pour l'équipe !`, "good")
			Telemetry.event(rescuer, "Sauvetage_Badge", b.value, "rapporte")
		end
	end
end

function Rescue.clear()
	for _, m in lying do
		m:Destroy()
	end
	table.clear(lying)
	for p in carried do
		publish(p)
	end
	table.clear(carried)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Badges", nil)
	end
end

function Rescue.init(h: Hooks)
	hooks = h
	Players.PlayerRemoving:Connect(function(player)
		-- Déconnexion : les badges qu'il portait retombent là où il était
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local list = carried[player]
		carried[player] = nil
		if list and root then
			for _, b in list do
				spawnBadge(b, root.Position - Vector3.new(0, 2.5, 0))
			end
		end
	end)
end

return Rescue
