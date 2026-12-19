--!strict
-- Vie du port, sans aucun risque : la cloche qu'on sonne, le plongeoir, le point photo avec
-- l'hôtel en fond, et le classement du port sur le tableau au bout de la place.
-- Les objets viennent du modèle Studio (Port.rbxm) et sont repérés par leurs tags :
--   PortBell (axe de la cloche), DiveZone (eau sous le plongeoir), DiveReturn (retour sur
--   le ponton), PhotoSpot (attribut CameraFrom), Leaderboard (panneau, Rows/Row1..8).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local PortLife = {}

local BELL_COOLDOWN = 2.5
local LEADER_REFRESH = 5

local sfx = Net.get(Net.Names.Sfx)
local notify = Net.get(Net.Names.Notify)
local portEvent = Net.get(Net.Names.PortEvent)

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

local function tagged(port: Model, tag: string): BasePart?
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(port) then
			return inst
		end
	end
	return nil
end

local function makePrompt(parent: BasePart, action: string, object: string, distance: number, handler: (Player) -> ()): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "PortPrompt"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.Triggered:Connect(handler)
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------
-- Cloche : elle se balance et sonne pour tout le port
---------------------------------------------------------------------------
local function setupBell(port: Model)
	local hinge = tagged(port, "PortBell")
	local bell = hinge and hinge.Parent and hinge.Parent:FindFirstChild("Bell")
	if not hinge or not bell or not bell:IsA("Model") then
		return
	end
	local rest = bell:GetPivot()
	local rel = hinge.CFrame:ToObjectSpace(rest)
	local angle = Instance.new("NumberValue")
	angle.Changed:Connect(function(a)
		bell:PivotTo(hinge.CFrame * CFrame.Angles(math.rad(a), 0, 0) * rel)
	end)
	local last = 0
	local ringer = bell:FindFirstChildWhichIsA("BasePart") or hinge
	makePrompt(ringer :: BasePart, "Sonner la cloche", "Cloche du port", 9, function(player)
		local now = os.clock()
		if now - last < BELL_COOLDOWN then
			return
		end
		last = now
		sfx:FireAllClients("PortBell", hinge.Position)
		local swing = TweenService:Create(angle, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 3, true), { Value = 24 })
		swing:Play()
		swing.Completed:Once(function()
			angle.Value = 0
		end)
		player:SetAttribute("BellRings", ((player:GetAttribute("BellRings") :: number?) or 0) + 1)
	end)
end

---------------------------------------------------------------------------
-- Plongeoir : on saute, ça éclabousse, on remonte sur le ponton
---------------------------------------------------------------------------
local diveZone: BasePart? = nil
local diveReturn: BasePart? = nil
local diving: { [Player]: boolean } = {}

local function insideZone(p: Vector3): boolean
	local z = diveZone
	if not z then
		return false
	end
	local rel = z.CFrame:PointToObjectSpace(p)
	local h = z.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y + 1 and math.abs(rel.Z) <= h.Z
end

-- Appelé par le filet de sécurité du port quand un joueur passe sous l'eau.
-- Renvoie vrai si c'était un plongeon (géré ici), faux sinon.
function PortLife.onFellInWater(player: Player, root: BasePart): boolean
	if not insideZone(root.Position) then
		return false
	end
	if diving[player] then
		return true
	end
	diving[player] = true
	local at = Vector3.new(root.Position.X, (diveZone :: BasePart).Position.Y + (diveZone :: BasePart).Size.Y / 2 - 1.5, root.Position.Z)
	sfx:FireAllClients("Splash", at)
	portEvent:FireAllClients({ type = "splash", position = at })
	local count = ((player:GetAttribute("Dives") :: number?) or 0) + 1
	player:SetAttribute("Dives", count)
	task.delay(1.1, function()
		local char = player.Character
		local back = diveReturn
		if char and back then
			char:PivotTo(CFrame.lookAt(back.Position, back.Position + Vector3.new(0, 0, 1)))
		end
		diving[player] = nil
		say(player, if count == 1 then "Plouf ! L'eau est bonne, côté port." else `Plouf ! Plongeon n° {count}.`, "good")
	end)
	return true
end

---------------------------------------------------------------------------
-- Point photo : la caméra du joueur se place face à lui, l'hôtel en fond
---------------------------------------------------------------------------
local function setupPhoto(port: Model)
	local spot = tagged(port, "PhotoSpot")
	if not spot then
		return
	end
	local from = spot:GetAttribute("CameraFrom") :: Vector3?
	makePrompt(spot, "Prendre une photo", "Souvenir de l'hôtel", 7, function(player)
		portEvent:FireClient(player, { type = "photo", stand = spot.Position, from = from })
	end)
end

---------------------------------------------------------------------------
-- Classement du port : niveau, puis record d'étage
---------------------------------------------------------------------------
local function setupLeaderboard(port: Model)
	local panel = tagged(port, "Leaderboard")
	local gui = panel and panel:FindFirstChild("BoardGui")
	local rows = gui and gui:FindFirstChild("Rows")
	if not rows then
		return
	end
	local function refresh()
		local list = Players:GetPlayers()
		table.sort(list, function(a, b)
			local la = (a:GetAttribute("AccountLevel") :: number?) or 1
			local lb = (b:GetAttribute("AccountLevel") :: number?) or 1
			if la ~= lb then
				return la > lb
			end
			local fa = (a:GetAttribute("BestFloor") :: number?) or 1
			local fb = (b:GetAttribute("BestFloor") :: number?) or 1
			if fa ~= fb then
				return fa > fb
			end
			return a.UserId < b.UserId
		end)
		local medals = { "🥇", "🥈", "🥉" }
		for i = 1, 8 do
			local row = rows:FindFirstChild(`Row{i}`) :: TextLabel?
			if row then
				local p = list[i]
				if p then
					local lvl = (p:GetAttribute("AccountLevel") :: number?) or 1
					local best = (p:GetAttribute("BestFloor") :: number?) or 1
					row.Text = `{medals[i] or (tostring(i) .. ".")}  {p.DisplayName}  ·  niv. {lvl}  ·  étage {best}`
				else
					row.Text = if i == 1 then "Personne encore… rapporte du butin !" else ""
				end
			end
		end
	end
	refresh()
	task.spawn(function()
		while true do
			task.wait(LEADER_REFRESH)
			refresh()
		end
	end)
end

function PortLife.init(port: Model)
	diveZone = tagged(port, "DiveZone")
	diveReturn = tagged(port, "DiveReturn")
	setupBell(port)
	setupPhoto(port)
	setupLeaderboard(port)
	Players.PlayerRemoving:Connect(function(player)
		diving[player] = nil
	end)
	-- On flotte à la surface : le plongeon se repère dès qu'on touche l'eau sous le plongeoir
	if diveZone then
		task.spawn(function()
			while true do
				task.wait(0.15)
				for _, player in Players:GetPlayers() do
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root and not diving[player] and player:GetAttribute("Status") ~= "active" then
						PortLife.onFellInWater(player, root)
					end
				end
			end
		end)
	end
end

return PortLife
