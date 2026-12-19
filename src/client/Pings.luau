--!strict
-- Pings coop (touche Q, croix bas à la manette, gros bouton sur téléphone) : on vise le
-- centre de l'écran. Objet visé -> « ICI ! », Groom en vue -> « LE GROOM ! », sinon
-- « PAR LÀ », une sortie (escalier ouvert, sortie de secours, hélipad) -> « SORTIE ! ».
-- Visible de tous les coéquipiers quelques secondes, à travers les murs.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local ScreenMarker = require(script.Parent:WaitForChild("ScreenMarker"))

local Pings = {}

local player = Players.LocalPlayer
local DURATION = 5
local MAX_LIVE = 4
local RANGE = 150
local STYLE = {
	item = { color = Color3.fromRGB(255, 214, 80), text = "ICI !" },
	groom = { color = Color3.fromRGB(255, 70, 60), text = "LE GROOM !" },
	place = { color = Color3.fromRGB(205, 165, 255), text = "PAR LÀ" },
	exit = { color = Color3.fromRGB(90, 230, 130), text = "SORTIE !" },
}
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

type Live = { marker: ScreenMarker.Marker, pos: Vector3, follow: BasePart?, offset: Vector3, ends: number, sub: string }

local live: { Live } = {}

local function aim(): (string, Vector3)
	local cam = workspace.CurrentCamera
	local vp = cam.ViewportSize
	local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, cam }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * RANGE, params)
	local hitDist = if hit then hit.Distance else RANGE
	local dir = ray.Direction.Unit

	local function inSight(p: Vector3, maxDeg: number): (boolean, number)
		local to = p - ray.Origin
		local d = to.Magnitude
		if d < 0.5 or d > RANGE then
			return false, d
		end
		local ang = math.deg(math.acos(math.clamp(to.Unit:Dot(dir), -1, 1)))
		return ang < maxDeg and d <= hitDist + 4, d
	end

	-- Le Groom en vue (cible prioritaire)
	local m = workspace:FindFirstChild("Monster") :: BasePart?
	if m then
		local ok = inSight(m.Position, 9)
		if ok then
			return "groom", m.Position
		end
	end
	-- Un objet visé (butin, objet de survie, objectif)
	local best, bestAng = nil, math.huge
	for _, tag in { "Loot", "ObjectiveItem" } do
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") then
				local ok, d = inSight(p.Position, 7)
				if ok and d < 60 then
					local ang = math.acos(math.clamp((p.Position - ray.Origin).Unit:Dot(dir), -1, 1))
					if ang < bestAng then
						best, bestAng = p, ang
					end
				end
			end
		end
	end
	if best then
		return "item", (best :: BasePart).Position
	end
	-- Une sortie visée : escalier ouvert, sortie de secours, hélipad
	for _, tag in { "MidExit", "Helipad" } do
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") and inSight(p.Position, 10) then
				return "exit", p.Position
			end
		end
	end
	local floorCount = (ReplicatedStorage:GetAttribute("FloorCount") :: number?) or 5
	for n = 1, floorCount do
		local stair = ReplicatedStorage:GetAttribute(`StairPos_{n}`) :: Vector3?
		if stair and ReplicatedStorage:GetAttribute(`StairOpen_{n}`) and inSight(stair, 10) then
			return "exit", stair
		end
	end
	return "place", if hit then hit.Position else ray.Origin + dir * 40
end

local function show(data: any)
	local style = STYLE[data.kind] or STYLE.place
	while #live >= MAX_LIVE do
		local old = table.remove(live, 1) :: Live
		old.marker:destroy()
	end
	local marker = ScreenMarker.new(style.color, style.text, 26)
	local follow = if data.kind == "groom" then workspace:FindFirstChild("Monster") :: BasePart? else nil
	local sub = if data.label then `{data.label} · {data.from}` else data.from
	table.insert(live, { marker = marker, pos = data.position, follow = follow, offset = Vector3.new(0, 3, 0), ends = os.clock() + DURATION, sub = sub })
	Audio.play("UIClick", 1.2, if data.kind == "groom" then 0.7 else 1.3)
end

function Pings.start()
	local remote = Net.get(Net.Names.Ping)
	remote.OnClientEvent:Connect(function(data)
		if typeof(data) == "table" and typeof(data.position) == "Vector3" then
			show(data)
		end
	end)

	local lastSent = 0
	local function send()
		if player:GetAttribute("Status") ~= "active" or os.clock() - lastSent < 1.2 then
			return
		end
		lastSent = os.clock()
		local kind, pos = aim()
		remote:FireServer(kind, pos)
	end
	Controls.action("Ping").Pressed:Connect(send)

	-- Gros bouton tactile
	local gui = Instance.new("ScreenGui")
	gui.Name = "PingButton"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -60, 1, -236)
	b.Size = UDim2.fromOffset(78, 78)
	b.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
	b.BackgroundTransparency = 0.2
	b.Text = "PING"
	b.TextColor3 = Color3.fromRGB(110, 220, 255)
	b.FontFace = HEAVY
	b.TextSize = 17
	b.Visible = false
	b.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 39)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(110, 220, 255)
	s.Thickness = 1.5
	s.Transparency = 0.3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	Controls.bindButton("Ping", b)

	RunService.RenderStepped:Connect(function()
		b.Visible = player:GetAttribute("Status") == "active" and UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local now = os.clock()
		for i = #live, 1, -1 do
			local l = live[i]
			if now > l.ends then
				l.marker:destroy()
				table.remove(live, i)
			else
				if l.follow and l.follow.Parent then
					l.pos = l.follow.Position + l.offset
				end
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local dist = if root then `  ·  {math.floor((l.pos - root.Position).Magnitude * 0.28 + 0.5)} m` else ""
				l.marker:place(l.pos, l.sub .. dist)
				l.marker:setAlpha(math.clamp((l.ends - now) / 0.6, 0, 1))
			end
		end
	end)
end

return Pings
