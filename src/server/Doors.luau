--!strict
-- Portes condamnées : à chaque expédition, quelques portes principales sont barricadées
-- au hasard (Floors[i].lockedDoors). Toute pièce reste accessible par une autre porte
-- (vérifié par un parcours du graphe pièces/portes), mais le détour coûte du temps.
-- Les planches peuvent être arrachées (maintien long) : raccourci contre temps.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Doors = {}

local BREAK_TIME = 3.5
local rng = Random.new()
local folder: Folder? = nil

-- Pièce(s) reliées par une porte : renvoie les ids des deux côtés ("Corridor" pour le couloir).
local function sidesOf(d): { string }
	local out = {}
	for _, room in B.Rooms do
		local r = room.rect
		local onX = d.axis == "X" and d.x > r[1] and d.x < r[3] and (math.abs(d.z - r[2]) < 0.01 or math.abs(d.z - r[4]) < 0.01)
		local onZ = d.axis == "Z" and d.z > r[2] and d.z < r[4] and (math.abs(d.x - r[1]) < 0.01 or math.abs(d.x - r[3]) < 0.01)
		if onX or onZ then
			table.insert(out, room.id)
		end
	end
	if #out == 1 then
		table.insert(out, "Corridor")
	end
	return out
end

local function allReachable(locked: { [any]: boolean }): boolean
	local adj: { [string]: { string } } = {}
	for _, d in B.Doors do
		if not locked[d] then
			local s = sidesOf(d)
			if #s == 2 then
				adj[s[1]] = adj[s[1]] or {}
				adj[s[2]] = adj[s[2]] or {}
				table.insert(adj[s[1]], s[2])
				table.insert(adj[s[2]], s[1])
			end
		end
	end
	local seen = { Corridor = true }
	local queue = { "Corridor" }
	while #queue > 0 do
		local cur = table.remove(queue) :: string
		for _, nxt in adj[cur] or {} do
			if not seen[nxt] then
				seen[nxt] = true
				table.insert(queue, nxt)
			end
		end
	end
	for _, room in B.Rooms do
		if room.kind ~= "Core" and not seen[room.id] then
			return false
		end
	end
	return true
end

local function doorAt(x: number, z: number)
	for _, d in B.Doors do
		if math.abs(d.x + B.Origin.X - x) < 0.01 and math.abs(d.z + B.Origin.Z - z) < 0.01 then
			return d
		end
	end
	return nil
end

local function barricade(slot: BasePart, onBroken: ((Player) -> ())?)
	local axis = slot:GetAttribute("Axis") :: string
	local width = (slot:GetAttribute("Width") :: number) + 0.6
	local height = slot:GetAttribute("Height") :: number
	local base = slot.Position - Vector3.new(0, height / 2, 0)
	local along = if axis == "X" then Vector3.xAxis else Vector3.zAxis
	local across = if axis == "X" then Vector3.zAxis else Vector3.xAxis
	local model = Instance.new("Model")
	model.Name = "Barricade"

	-- Battant fermé + planches clouées en travers des deux faces
	local door = Geo.part(model, "ClosedDoor", Vector3.new(1, 1, 1), CFrame.new(base + Vector3.new(0, height / 2, 0)), {
		Color = Color3.fromRGB(85, 55, 40),
		Material = Enum.Material.Wood,
	})
	door.Size = along * width + across * 0.4 + Vector3.yAxis * height
	for side = -1, 1, 2 do
		for k, h in { 1.6, 4.2, 6.8 } do
			local tilt = math.rad((if k % 2 == 0 then -1 else 1) * rng:NextNumber(8, 16))
			local center = base + Vector3.yAxis * h + across * side * 0.45
			local look = CFrame.lookAt(center, center + across * side)
			Geo.part(model, "Plank", Vector3.new(width + 0.8, 0.7, 0.25), look * CFrame.Angles(0, 0, tilt), {
				Color = Color3.fromRGB(150, 115, 75):Lerp(Color3.fromRGB(90, 70, 50), rng:NextNumber()),
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
			})
		end
	end
	for side = -1, 1, 2 do
		Geo.plate(model, "Sign", base + Vector3.yAxis * 5.4 + across * side * 0.75, across * side, Vector2.new(3.2, 0.9), "CONDAMNÉ", Color3.fromRGB(200, 40, 30), Color3.fromRGB(240, 230, 210))
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Arracher les planches"
	prompt.ObjectText = "Porte condamnée"
	prompt.HoldDuration = BREAK_TIME
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	prompt.Triggered:Connect(function(player)
		if not model.Parent then
			return
		end
		Sfx.at("PlanksRip", door.Position)
		model:Destroy()
		if onBroken then
			onBroken(player)
		end
	end)
	model.Parent = folder
	Geo.cleanZFighting(model)
end

function Doors.clear()
	if folder then
		folder:ClearAllChildren()
	end
end

-- Barricade de nouvelles portes pour une expédition.
function Doors.shuffle(onBroken: ((Player) -> ())?)
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RunDoors"
		f.Parent = workspace
		folder = f
	end
	Doors.clear()
	local slotsByFloor: { [number]: { BasePart } } = {}
	for _, slot in CollectionService:GetTagged("DoorSlot") do
		if slot:GetAttribute("Lockable") then
			local f = slot:GetAttribute("Floor") :: number
			slotsByFloor[f] = slotsByFloor[f] or {}
			table.insert(slotsByFloor[f], slot :: BasePart)
		end
	end
	for floor, def in Floors do
		local slots = slotsByFloor[floor]
		if not slots or def.lockedDoors <= 0 then
			continue
		end
		-- Tirage avec rejet : on garde le premier jeu qui laisse tout accessible.
		for _ = 1, 40 do
			for i = #slots, 2, -1 do
				local j = rng:NextInteger(1, i)
				slots[i], slots[j] = slots[j], slots[i]
			end
			local locked = {}
			local chosen = {}
			for k = 1, math.min(def.lockedDoors, #slots) do
				local d = doorAt(slots[k].Position.X, slots[k].Position.Z)
				if d then
					locked[d] = true
					table.insert(chosen, slots[k])
				end
			end
			if allReachable(locked) then
				for _, slot in chosen do
					barricade(slot, onBroken)
				end
				break
			end
		end
	end
end

return Doors
