--!strict
-- Raccourci à sens unique : une porte de service qui ne s'ouvre que depuis un côté
-- (barre anti-panique). Une fois ouverte elle reste ouverte pour la partie et relie
-- les deux zones dans les deux sens. Elle claque fort : le Groom l'entend.
-- Côté fermé, l'invite dit simplement qu'elle est bloquée de ce côté.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Tuning = require(Config:WaitForChild("Tuning"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Noise = require(script.Parent:WaitForChild("Noise"))

local Shortcuts = {}

local SLAM_RANGE = 60
local say: ((Player?, string, string?) -> ())? = nil

local function sideOf(door: BasePart, pos: Vector3): number
	local openDir = Vector3.new(door:GetAttribute("OpenX") :: number, 0, door:GetAttribute("OpenZ") :: number)
	return (pos - door.Position):Dot(openDir)
end

local function open(door: BasePart, player: Player)
	if door:GetAttribute("Opened") then
		return
	end
	door:SetAttribute("Opened", true)
	local prompt = door:FindFirstChild("ShortcutPrompt")
	if prompt then
		prompt:Destroy()
	end
	-- Pivot autour des gonds, vers le côté fermé (on pousse la barre)
	local hinge = Vector3.new(door:GetAttribute("HingeX") :: number, door.Position.Y, door:GetAttribute("HingeZ") :: number)
	local openDir = Vector3.new(door:GetAttribute("OpenX") :: number, 0, door:GetAttribute("OpenZ") :: number)
	local pivot = CFrame.new(hinge)
	-- le battant et ses accessoires (barre, plaques) sont ancrés : on les fait tous pivoter
	local parts: { { part: BasePart, rel: CFrame } } = { { part = door, rel = pivot:ToObjectSpace(door.CFrame) } }
	for _, d in door:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, { part = d, rel = pivot:ToObjectSpace(d.CFrame) })
		end
	end
	-- sens de rotation : le battant doit partir à l'opposé du joueur qui pousse
	local angle = math.rad(95)
	local test = (pivot * CFrame.Angles(0, angle, 0) * parts[1].rel).Position
	if (test - door.Position):Dot(openDir) > 0 then
		angle = -angle
	end
	door.CanCollide = false
	local value = Instance.new("NumberValue")
	value.Value = 0
	value.Changed:Connect(function(t)
		local turn = pivot * CFrame.Angles(0, angle * t, 0)
		for _, p in parts do
			p.part.CFrame = turn * p.rel
		end
	end)
	local tween = TweenService:Create(value, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 })
	tween.Completed:Connect(function()
		value:Destroy()
	end)
	tween:Play()
	Sfx.at("DoorSlam", door.Position, 1)
	-- DoorSlam n'est pas dans Tuning.Noise.Sfx : le bruit est émis ici, explicitement.
	if not (Tuning.Noise.Sfx :: any).DoorSlam then
		Noise.emit(door.Position, SLAM_RANGE, player, "DoorSlam")
	end
	if say then
		say(nil, if door:GetAttribute("Secret") then `{player.DisplayName} a découvert un passage secret !` else `{player.DisplayName} a ouvert un raccourci`, "info")
	end
end

local function attach(inst: Instance)
	if not inst:IsA("BasePart") or inst:FindFirstChild("ShortcutPrompt") then
		return
	end
	local door = inst :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShortcutPrompt"
	local secret = door:GetAttribute("Secret") == true
	prompt.ActionText = if secret then "Pousser la bibliothèque" else "Pousser la barre"
	prompt.ObjectText = if secret then "Bibliothèque" else "Porte de service"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	prompt.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or door:GetAttribute("Opened") then
			return
		end
		if sideOf(door, root.Position) > 0 then
			open(door, player)
		else
			Sfx.at("Creak", door.Position, 0.5)
			if say then
				say(player, "Bloquée de ce côté : elle s'ouvre de l'autre côté", "info")
			end
		end
	end)
end

function Shortcuts.init(sayFn: (Player?, string, string?) -> ())
	say = sayFn
	for _, d in CollectionService:GetTagged("OneWayDoor") do
		attach(d)
	end
	CollectionService:GetInstanceAddedSignal("OneWayDoor"):Connect(attach)
end

return Shortcuts
