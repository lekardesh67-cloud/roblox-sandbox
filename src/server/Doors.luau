--!strict
-- Portes condamnées : à chaque expédition, quelques portes principales sont barricadées
-- au hasard (Floors[i].lockedDoors) parmi les emplacements du plan généré. Toute pièce
-- reste accessible par un autre chemin (vérifié sur le graphe du plan, raccourci à sens
-- unique compris), mais le détour coûte du temps.
-- Les planches peuvent être arrachées (maintien long) : raccourci contre temps.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Floors = require(Config:WaitForChild("Floors"))
local Geo = require(script.Parent:WaitForChild("Geo"))
local FloorPlan = require(script.Parent:WaitForChild("FloorPlan"))
local HotelBuilder = require(script.Parent:WaitForChild("HotelBuilder"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Doors = {}

local BREAK_TIME = 3.5
local rng = Random.new()
local folder: Folder? = nil

-- Un jeu de portes condamnées est acceptable si, sans elles, toute la carte reste
-- accessible depuis l'arrivée et l'escalier suivant accessible depuis partout
-- (le raccourci à sens unique compte dans son seul sens).
local function lockOk(pf: FloorPlan.Floor, locked: { [FloorPlan.Link]: boolean }): boolean
	local seen = FloorPlan.reach(pf, pf.arrival, locked)
	for id in pf.modules do
		if not seen[id] then
			return false
		end
	end
	local target = pf.stair or pf.terrace
	if target then
		for id in pf.modules do
			if id ~= target and not FloorPlan.reach(pf, id, locked)[target] then
				return false
			end
		end
	end
	return true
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
	local plan = HotelBuilder.currentPlan()
	local slotsByFloor: { [number]: { BasePart } } = {}
	for _, slot in CollectionService:GetTagged("DoorSlot") do
		if slot:GetAttribute("Lockable") and not slot:GetAttribute("Sealed") then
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
		local pf = plan and plan.floors[floor]
		if not pf then
			continue
		end
		-- Tirage glouton : chaque porte n'est gardée que si tout reste accessible.
		for i = #slots, 2, -1 do
			local j = rng:NextInteger(1, i)
			slots[i], slots[j] = slots[j], slots[i]
		end
		local locked: { [FloorPlan.Link]: boolean } = {}
		local count = 0
		for _, slot in slots do
			if count >= def.lockedDoors then
				break
			end
			local link = pf.links[slot:GetAttribute("Link") :: number]
			if link and not locked[link] then
				locked[link] = true
				if lockOk(pf, locked) then
					count += 1
					barricade(slot, onBroken)
				else
					locked[link] = nil
				end
			end
		end
	end
end

return Doors
