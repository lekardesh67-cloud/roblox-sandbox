--!strict
-- Pièces scellées et coffres (pied-de-biche, partie 3).
-- À chaque expédition : quelques culs-de-sac (une seule porte) sont fermés par une porte en
-- tôle soudée, et des coffres sont posés (un par pièce scellée, quelques autres dans des
-- culs-de-sac ouverts). Forcer l'un ou l'autre demande le pied-de-biche et fait du bruit.
-- Modèles construits dans Studio : ServerStorage.StudioAssets.SealedDoor / Chest
-- (assets/server/*.rbxm). Valeurs : Config.Tools.Sealed / Chests / Crowbar.
-- Tag posé : LootChest (attr Opened) sur chaque coffre, lu par le détecteur côté client.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local Floors = require(Config:WaitForChild("Floors"))
local ToolsConfig = require(Config:WaitForChild("Tools"))
local Net = require(Shared:WaitForChild("Net"))
local FloorPlan = require(script.Parent:WaitForChild("FloorPlan"))
local HotelBuilder = require(script.Parent:WaitForChild("HotelBuilder"))
local Loot = require(script.Parent:WaitForChild("Loot"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Vaults = {}

local CELL = FloorPlan.CELL
local O = B.Origin
local rng = Random.new()
local folder: Folder? = nil
local sealedSlots: { BasePart } = {}
local notify = Net.get(Net.Names.Notify)

-- Ce qui ne doit jamais se retrouver derrière une porte scellée
local KEEP_OPEN_TAGS = { "MidExit", "Radio", "Helipad", "FirstItem", "HotelStart", "StairGate" }

local function key(x: number, z: number): number
	return x * 16 + z
end

local function say(player: Player, text: string, kind: string?)
	notify:FireClient(player, { text = text, kind = kind or "info" })
end

local function hasCrowbar(player: Player): boolean
	return Profile.level(player, "crowbar") > 0 and player:GetAttribute("Status") == "active"
end

local function assets(): Instance
	return ServerStorage:WaitForChild("StudioAssets")
end

local function cellsOf(pf: FloorPlan.Floor, m: FloorPlan.Module): { { number } }
	local out = {}
	for cx = m.x0, m.x0 + m.w - 1 do
		for cz = m.z0, m.z0 + m.h - 1 do
			if pf.grid[key(cx, cz)] == m.id then
				table.insert(out, { cx, cz })
			end
		end
	end
	return out
end

local function inCells(pos: Vector3, cells: { { number } }, y0: number): boolean
	if pos.Y < y0 - 1 or pos.Y > y0 + B.FloorHeight - 1 then
		return false
	end
	local cx = math.floor((pos.X - O.X) / CELL)
	local cz = math.floor((pos.Z - O.Z) / CELL)
	for _, c in cells do
		if c[1] == cx and c[2] == cz then
			return true
		end
	end
	return false
end

-- Liaisons d'un module
local function linksOf(pf: FloorPlan.Floor, id: number): { number }
	local out = {}
	for index, l in pf.links do
		if l.a == id or l.b == id then
			table.insert(out, index)
		end
	end
	return out
end

local function roomName(floor: number, m: FloorPlan.Module): string
	return `F{floor}M{m.id}`
end

---------------------------------------------------------------------------
-- Ouverture au pied-de-biche (porte et coffre partagent le même prompt)
---------------------------------------------------------------------------

local function crowbarPrompt(parent: BasePart, action: string, object: string, onOpen: (Player) -> ())
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = ToolsConfig.Crowbar.HoldTime
	prompt.MaxActivationDistance = ToolsConfig.Crowbar.PromptDistance
	prompt.RequiresLineOfSight = false
	-- Le client remplace localement le texte si le joueur n'a pas de pied-de-biche
	prompt:SetAttribute("NeedsTool", "crowbar")
	prompt.Parent = parent
	local lastPry: { [Player]: number } = {}
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if hasCrowbar(player) and os.clock() - (lastPry[player] or 0) > 1.5 then
			lastPry[player] = os.clock()
			Sfx.at("CrowbarPry", parent.Position, nil, player)
		end
	end)
	prompt.Triggered:Connect(function(player)
		if not prompt.Parent or not prompt.Enabled then
			return
		end
		if not hasCrowbar(player) then
			say(player, "Il te faut un pied-de-biche (Comptoir de Récup, niveau 6).", "info")
			return
		end
		prompt.Enabled = false
		Sfx.at("LockBreak", parent.Position, nil, player)
		onOpen(player)
	end)
	return prompt
end

---------------------------------------------------------------------------
-- Porte scellée
---------------------------------------------------------------------------

local function sealDoor(slot: BasePart, inward: Vector3)
	local model = (assets():WaitForChild("SealedDoor") :: Model):Clone()
	local height = (slot:GetAttribute("Height") :: number?) or B.DoorHeight
	local base = slot.Position - Vector3.new(0, height / 2, 0)
	-- -Z du modèle vers l'intérieur de la pièce : la porte tombe dans la pièce
	local pivot = CFrame.lookAt(base, base + inward)
	model:PivotTo(pivot)
	local plate = model:WaitForChild("Plate") :: BasePart
	crowbarPrompt(plate, "Forcer", "Porte scellée", function(player)
		-- La plaque bascule à plat dans la pièce puis disparaît
		local hinge = pivot * CFrame.new(0, 0, -0.35)
		local rel = hinge:Inverse() * pivot
		local t = Instance.new("NumberValue")
		t.Changed:Connect(function(v)
			model:PivotTo(hinge * CFrame.Angles(-v * math.pi / 2, 0, 0) * rel)
		end)
		local tween = TweenService:Create(t, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 })
		tween:Play()
		tween.Completed:Wait()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
			end
		end
		task.wait(2.5)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
			elseif d:IsA("SurfaceGui") then
				d.Enabled = false
			end
		end
		task.wait(1)
		model:Destroy()
		t:Destroy()
		say(player, "Pièce scellée ouverte !", "good")
	end)
	model.Parent = folder
end

---------------------------------------------------------------------------
-- Coffre
---------------------------------------------------------------------------

local function chestLoot(floor: number, front: CFrame)
	local C = ToolsConfig.Chests
	local maxRank = if floor >= C.MythicFromFloor then nil else C.MaxRankBelow
	for k = 1, C.Items do
		local side = (k - (C.Items + 1) / 2) * 2.2
		local pos = (front * CFrame.new(side, 0, -2.6)).Position + Vector3.new(0, 0.8, 0)
		Loot.spawnAt(Loot.rollBest(floor, C.Rolls, C.RankBonus, maxRank), pos)
	end
end

local function placeChest(floor: number, cf: CFrame)
	local model = (assets():WaitForChild("Chest") :: Model):Clone()
	-- Le pivot du modèle Studio est au centre de la caisse : on pose le dessous des pieds au sol
	local ground = cf
	model:PivotTo(CFrame.new())
	local box, size = model:GetBoundingBox()
	model:PivotTo(cf * CFrame.new(0, -(box.Position.Y - size.Y / 2), 0))
	model:SetAttribute("Floor", floor)
	model:SetAttribute("Opened", false)
	model:AddTag("LootChest")
	local body = model:WaitForChild("BodyWood") :: BasePart
	local lid = model:WaitForChild("Lid") :: Model
	local hingePart = model:WaitForChild("Hinge") :: BasePart
	-- Prompt sur la serrure (pièce simple, à l'avant) plutôt que sur l'union du coffre
	crowbarPrompt(model:WaitForChild("Lock") :: BasePart, "Forcer", "Coffre", function(_player)
		model:SetAttribute("Opened", true)
		Sfx.at("ChestOpen", body.Position)
		local hinge = hingePart.CFrame
		local rel = hinge:Inverse() * lid:GetPivot()
		local t = Instance.new("NumberValue")
		t.Changed:Connect(function(v)
			-- le couvercle pivote vers l'arrière autour de la charnière
			lid:PivotTo(hinge * CFrame.Angles(v * math.rad(105), 0, 0) * rel)
		end)
		TweenService:Create(t, TweenInfo.new(0.7, Enum.EasingStyle.Back), { Value = 1 }):Play()
		-- devant le coffre : +Z du modèle (côté serrure)
		local front = ground * CFrame.Angles(0, math.pi, 0)
		chestLoot(floor, front)
	end)
	model.Parent = folder
	return model
end

-- Les points de butin sous le coffre ne servent pas (Objectives.clear remet Reserved à zéro)
local function reserveNear(pos: Vector3)
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		if spot:IsA("BasePart") and (spot.Position - pos).Magnitude < 3.5 then
			spot:SetAttribute("Reserved", true)
		end
	end
end

-- Cherche une place libre contre un mur de la pièce, loin de la porte.
local function chestSpot(cells: { { number } }, y: number, avoid: { Vector3 }): CFrame?
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder :: Instance, workspace:FindFirstChild("RunLoot") or folder :: Instance }
	local inRoom: { [number]: boolean } = {}
	for _, c in cells do
		inRoom[key(c[1], c[2])] = true
	end
	local cands = {}
	for _, c in cells do
		local center = Vector3.new(O.X + (c[1] + 0.5) * CELL, y, O.Z + (c[2] + 0.5) * CELL)
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			if not inRoom[key(c[1] + d[1], c[2] + d[2])] then
				local side = Vector3.new(d[1], 0, d[2])
				local across = Vector3.new(-d[2], 0, d[1])
				for _, off in { 0, -4, 4, -2, 2 } do
					table.insert(cands, { pos = center + side * (CELL / 2 - 2.2) + across * off, side = side })
				end
			end
		end
	end
	for i = #cands, 2, -1 do
		local j = rng:NextInteger(1, i)
		cands[i], cands[j] = cands[j], cands[i]
	end
	-- Repli (petite pièce encombrée) : au milieu de la pièce, la serrure tournée vers la porte
	local door = avoid[1]
	for _, c in cells do
		local center = Vector3.new(O.X + (c[1] + 0.5) * CELL, y, O.Z + (c[2] + 0.5) * CELL)
		for _, off in { { 0, 0 }, { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 }, { 3, 3 }, { -3, -3 }, { 3, -3 }, { -3, 3 } } do
			local pos = center + Vector3.new(off[1], 0, off[2])
			local away = if door then (pos - door) * Vector3.new(1, 0, 1) else Vector3.zAxis
			local side = if math.abs(away.X) > math.abs(away.Z) then Vector3.new(math.sign(away.X), 0, 0) else Vector3.new(0, 0, math.sign(away.Z))
			table.insert(cands, { pos = pos, side = side })
		end
	end
	for _, c in cands do
		local far = true
		for _, a in avoid do
			if (Vector3.new(a.X, y, a.Z) - c.pos).Magnitude < 6 then
				far = false
			end
		end
		if not far then
			continue
		end
		-- dos au mur : -Z vers le mur, la serrure (+Z) regarde la pièce
		local cf = CFrame.lookAt(c.pos, c.pos + c.side)
		local hits = workspace:GetPartBoundsInBox(cf * CFrame.new(0, 1.9, 0), Vector3.new(4.5, 3.4, 2.5), params)
		local blocked = false
		for _, p in hits do
			if p.CanCollide or (p.Transparency < 0.9 and p.Name ~= "Carpet" and p.Name ~= "Floor") then
				blocked = true
				break
			end
		end
		if blocked then
			continue
		end
		-- sol sous le coffre
		local ray = workspace:Raycast(c.pos + Vector3.new(0, 3, 0), Vector3.new(0, -5, 0))
		if ray then
			return CFrame.lookAt(ray.Position, ray.Position + c.side)
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Tirage d'une expédition
---------------------------------------------------------------------------

function Vaults.clear()
	if folder then
		folder:ClearAllChildren()
	end
	for _, slot in sealedSlots do
		slot:SetAttribute("Sealed", nil)
	end
	table.clear(sealedSlots)
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		if spot:GetAttribute("Sealed") then
			spot:SetAttribute("Sealed", nil)
		end
	end
end

-- Choisit les pièces scellées (à appeler après Objectives.setup, avant Loot.populate).
-- Renvoie l'ensemble des pièces (attribut Room des LootSpawn) pour Loot.populate.
function Vaults.setup(): { [string]: boolean }
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RunVaults"
		f.Parent = workspace
		folder = f
	end
	Vaults.clear()
	local sealed: { [string]: boolean } = {}
	local plan = HotelBuilder.currentPlan()
	if not plan then
		return sealed
	end
	local layout = HotelBuilder.getLayout()

	-- Emplacements de porte et points de butin, par étage
	local slotByLink: { [number]: { [number]: BasePart } } = {}
	for _, slot in CollectionService:GetTagged("DoorSlot") do
		local f = slot:GetAttribute("Floor") :: number
		slotByLink[f] = slotByLink[f] or {}
		slotByLink[f][slot:GetAttribute("Link") :: number] = slot :: BasePart
	end
	local spotsByRoom: { [string]: { BasePart } } = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		local room = spot:GetAttribute("Room") :: string?
		if room then
			spotsByRoom[room] = spotsByRoom[room] or {}
			table.insert(spotsByRoom[room], spot :: BasePart)
		end
	end
	local keepOpen: { Vector3 } = {}
	for _, tag in KEEP_OPEN_TAGS do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsA("BasePart") then
				table.insert(keepOpen, inst.Position)
			end
		end
	end
	local objectives = workspace:FindFirstChild("RunObjectives")
	if objectives then
		for _, d in objectives:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(keepOpen, d.Position)
			end
		end
	end

	for floor, pf in plan.floors do
		if pf.roof or not Floors[floor] then
			continue
		end
		local y = layout.floorY(floor)
		local sealedHere = ToolsConfig.Sealed.PerFloor[floor] or 0
		local chestsHere = ToolsConfig.Chests.ExtraPerFloor[floor] or 0
		local cands, openDeadEnds = {}, {}
		for _, m in pf.modules do
			if m.kind ~= "Room" then
				continue
			end
			local links = linksOf(pf, m.id)
			local cells = cellsOf(pf, m)
			local name = roomName(floor, m)
			local slot = #links == 1 and pf.links[links[1]].kind == "door" and (slotByLink[floor] or {})[links[1]]
			local free = true
			for _, spot in spotsByRoom[name] or {} do
				if spot:GetAttribute("Reserved") then
					free = false
				end
			end
			for _, p in keepOpen do
				if inCells(p, cells, y) then
					free = false
				end
			end
			if slot and free and not slot:GetAttribute("Sealed") then
				table.insert(cands, { m = m, slot = slot, cells = cells, name = name })
			elseif m.deadEnd then
				table.insert(openDeadEnds, { m = m, cells = cells, name = name })
			end
		end
		for i = #cands, 2, -1 do
			local j = rng:NextInteger(1, i)
			cands[i], cands[j] = cands[j], cands[i]
		end
		for k, c in cands do
			if k > sealedHere then
				-- les candidats non scellés peuvent recevoir un coffre ouvert
				table.insert(openDeadEnds, c)
				continue
			end
			local slot = c.slot :: BasePart
			-- vers l'intérieur : du seuil vers le centre de la cellule de la pièce la plus proche
			local best, bestD = nil, math.huge
			for _, cell in c.cells do
				local center = Vector3.new(O.X + (cell[1] + 0.5) * CELL, slot.Position.Y, O.Z + (cell[2] + 0.5) * CELL)
				local d = (center - slot.Position).Magnitude
				if d < bestD then
					best, bestD = center, d
				end
			end
			local inward = ((best :: Vector3) - slot.Position) * Vector3.new(1, 0, 1)
			local axis = slot:GetAttribute("Axis")
			-- la porte reste dans le plan du mur : on ne garde que la composante perpendiculaire
			inward = if axis == "X" then Vector3.new(0, 0, math.sign(inward.Z)) else Vector3.new(math.sign(inward.X), 0, 0)
			slot:SetAttribute("Sealed", true)
			table.insert(sealedSlots, slot)
			sealed[c.name] = true
			for _, spot in spotsByRoom[c.name] or {} do
				spot:SetAttribute("Sealed", true)
			end
			sealDoor(slot, inward)
			local spot = chestSpot(c.cells, y, { slot.Position })
			if spot then
				placeChest(floor, spot)
				reserveNear(spot.Position)
			else
				warn(`[Vaults] Pas de place pour le coffre de la pièce scellée {c.name}`)
			end
		end
		-- Coffres hors pièces scellées : culs-de-sac ouverts, les plus profonds d'abord
		local score: { [any]: number } = {}
		for _, c in openDeadEnds do
			score[c] = (c.m.depth or 0) + rng:NextNumber() * 2
		end
		table.sort(openDeadEnds, function(a, b)
			return score[a] > score[b]
		end)
		local placed = 0
		for _, c in openDeadEnds do
			if placed >= chestsHere then
				break
			end
			local avoid = {}
			for _, index in linksOf(pf, c.m.id) do
				local s = (slotByLink[floor] or {})[index]
				if s then
					table.insert(avoid, s.Position)
				end
			end
			local spot = chestSpot(c.cells, y, avoid)
			if spot then
				placeChest(floor, spot)
				reserveNear(spot.Position)
				placed += 1
			end
		end
	end
	return sealed
end

return Vaults
