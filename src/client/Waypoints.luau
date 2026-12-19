--!strict
-- Marqueurs à travers les murs (même modèle que le repère de la clé) :
--   « ESCALIER ↑ » dès que le verrou de l'étage est résolu, ou tout de suite si l'eau
--                  atteint l'étage du joueur ;
--   « SORTIE »     zone de secours du 3e étage, quand on y est ;
--   « HÉLICO »     une fois la radio appelée.
-- Ils disparaissent quand la cible est visible ou toute proche. Deux au plus à l'écran,
-- texte gros et court, lisible sur téléphone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ScreenMarker = require(script.Parent:WaitForChild("ScreenMarker"))

local Waypoints = {}

local player = Players.LocalPlayer
local MAX_SHOWN = 2
local NEAR = 14 -- studs : cible toute proche
local SEEN = 45 -- studs : cible visible d'ici, inutile de la signaler
local STUD_M = 0.28

local function floorOf(y: number): number
	local base = (ReplicatedStorage:GetAttribute("FloorBaseY") :: number?) or 4
	local h = (ReplicatedStorage:GetAttribute("FloorHeight") :: number?) or 14
	return math.floor((y + 0.5 - base) / h) + 1
end

function Waypoints.start()
	local markers = {
		loot = ScreenMarker.new(Color3.fromRGB(255, 215, 90), "TRÉSOR", 18),
		heli = ScreenMarker.new(Color3.fromRGB(255, 220, 90), "HÉLICO"),
		exit = ScreenMarker.new(Color3.fromRGB(110, 255, 160), "SORTIE"),
		stair = ScreenMarker.new(Color3.fromRGB(120, 235, 255), "ESCALIER ↑"),
		zone = ScreenMarker.new(Color3.fromRGB(217, 170, 82), "CLÉ", 18),
	}
	local ORDER = { "heli", "exit", "stair", "zone", "loot" } -- priorité quand il faut choisir
	local AIR_ORDER = { "stair", "heli", "exit", "zone", "loot" } -- sous l'eau : l'air d'abord
	-- Repère de zone (sprint 05) : l'objet d'objectif de l'étage (clé, fusible, batterie) est
	-- signalé par sa ZONE (nom de la pièce, point arrondi à une case de 16 studs), pas par sa
	-- position exacte : on sait où chercher, il faut encore fouiller. Première partie : dès la
	-- première trouvaille (ou tout de suite s'il n'y a pas de trésor à ramasser) ; ensuite,
	-- après le même délai qu'avant le sprint 05 (HELP_AFTER).
	local HELP_AFTER = 45
	local ZONE_NEAR = 12
	local OBJECT_LABEL = { Objective_key = "CLÉ", Objective_fuse = "FUSIBLE", Objective_battery = "BATTERIE" }
	local floorSince = os.clock()
	player:GetAttributeChangedSignal("Floor"):Connect(function()
		floorSince = os.clock()
	end)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true

	local nextCheck = 0
	local placed: { [string]: { pos: Vector3, text: string } } = {}
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		-- position à chaque image (suit la caméra), décision toutes les 0,25 s
		local onScreen: { Frame } = {}
		for _, key in ORDER do
			local m = markers[key]
			local pl = placed[key]
			if pl then
				m:place(pl.pos, pl.text)
				-- Deux repères au même endroit de l'écran : le second passe en dessous
				local f = (m :: any).frame :: Frame
				for _, other in onScreen do
					local d = f.Position - other.Position
					if math.abs(d.X.Offset) < 190 and math.abs(d.Y.Offset) < 80 then
						f.Position = other.Position + UDim2.fromOffset(0, 84)
					end
				end
				table.insert(onScreen, f)
			else
				m:hide()
			end
		end
		if now < nextCheck then
			return
		end
		nextCheck = now + 0.25
		local inRun = player:GetAttribute("Status") == "active"
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not inRun or not root then
			for _, m in markers do
				m:hide()
				placed = {}
			end
			return
		end
		local floor = (player:GetAttribute("Floor") :: number?) or floorOf(root.Position.Y - 3)
		-- Tête sous l'eau : l'escalier (seule sortie vers l'air) reste toujours signalé,
		-- même tout près ou en vue, car on ne voit presque rien sous l'eau.
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local submerged = head ~= nil and head.Position.Y < ((ReplicatedStorage:GetAttribute("WaterY") :: number?) or -math.huge)

		-- Cibles voulues
		local targets: { [string]: Vector3? } = {}
		local firstRun = player:GetAttribute("Runs") == 0
		local introLoot = false
		if floor == 1 and firstRun and player:GetAttribute("BagValue") == 0
			and not ReplicatedStorage:GetAttribute("StairOpen_1") then
			local first = CollectionService:GetTagged("IntroTreasure")[1]
			if first and first:IsA("BasePart") and first:IsDescendantOf(workspace) then
				targets.loot = first.Position
				introLoot = true
			end
		end
		local zoneText: string? = nil
		if not introLoot and not ReplicatedStorage:GetAttribute(`StairOpen_{floor}`)
			and (firstRun or os.clock() - floorSince > HELP_AFTER) then
			for _, item in CollectionService:GetTagged("ObjectiveItem") do
				if item:IsA("BasePart") and item:GetAttribute("Floor") == floor and item:IsDescendantOf(workspace) then
					local p = item.Position
					targets.zone = Vector3.new((math.floor(p.X / 16) + 0.5) * 16, p.Y + 3, (math.floor(p.Z / 16) + 0.5) * 16)
					local zone = item:GetAttribute("Zone") :: string?
					zoneText = `{OBJECT_LABEL[item.Name] or "OBJECTIF"}{if zone then " · " .. zone else ""}`
					break
				end
			end
		end
		if zoneText then
			markers.zone.title.Text = zoneText
		end
		local roof = ReplicatedStorage:GetAttribute("RoofState")
		if roof == "Calling" or roof == "Open" then
			local pad = CollectionService:GetTagged("Helipad")[1] :: BasePart?
			if pad then
				targets.heli = pad.Position + Vector3.new(0, 4, 0)
			end
		end
		local unlocked = not player:GetAttribute("RoofOnly")
		if floor == 3 then
			for _, exit in CollectionService:GetTagged("MidExit") do
				local prompt = exit:FindFirstChild("GamePrompt")
				if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled ~= unlocked then
					prompt.Enabled = unlocked
				end
			end
		end
		if floor == 3 and unlocked then
			local best: Vector3? = nil
			for _, ex in CollectionService:GetTagged("MidExit") do
				if ex:IsA("BasePart") and ex:GetAttribute("Floor") == 3 then
					if not best or (ex.Position - root.Position).Magnitude < ((best :: Vector3) - root.Position).Magnitude then
						best = ex.Position
					end
				end
			end
			if best then
				targets.exit = best + Vector3.new(0, 3, 0)
			end
		end
		local stairPos = ReplicatedStorage:GetAttribute(`StairPos_{floor}`) :: Vector3?
		if stairPos then
			local base = (ReplicatedStorage:GetAttribute("FloorBaseY") :: number?) or 4
			local h = (ReplicatedStorage:GetAttribute("FloorHeight") :: number?) or 14
			local waterY = (ReplicatedStorage:GetAttribute("WaterY") :: number?) or -math.huge
			-- au rez-de-chaussée l'eau est là dès le départ : seule la serrure compte
			local flooded = floor >= 2 and waterY > base + (floor - 1) * h + 0.3
			-- clé ramassée (ouvre l'escalier), verrou résolu, fusible trouvé, ou eau à l'étage
			if ReplicatedStorage:GetAttribute(`StairOpen_{floor}`) or ReplicatedStorage:GetAttribute(`StairHint_{floor}`) or flooded or submerged then
				targets.stair = stairPos
			end
		end

		-- Masqués si la cible est toute proche ou visible ; deux au plus
		local cam = workspace.CurrentCamera
		params.FilterDescendantsInstances = { char, cam }
		local shown = 0
		for _, key in (if submerged then AIR_ORDER else ORDER) do
			local m = markers[key]
			local pos = targets[key]
			local show = false
			if pos and shown < MAX_SHOWN then
				local d = (pos - root.Position).Magnitude
				local air = submerged and key == "stair"
				show = d > (if key == "loot" then 7 elseif air then 4 elseif key == "zone" then ZONE_NEAR else NEAR)
				if show and key ~= "loot" and key ~= "zone" and not air and d < SEEN then
					local from = cam.CFrame.Position
					local hit = workspace:Raycast(from, pos - from, params)
					if not hit or (hit.Position - pos).Magnitude < 3 then
						show = false -- en vue directe
					end
				end
				if show then
					local meters = if key == "zone"
						then `≈ {math.max(5, math.floor(d * STUD_M / 5 + 0.5) * 5)} m` -- zone : distance arrondie
						else `{math.floor(d * STUD_M + 0.5)} m`
					placed[key] = { pos = pos, text = `{if air then "AIR · " else ""}{meters}` }
					shown += 1
				end
			end
			if not show then
				placed[key] = nil
			end
		end
	end)
end

return Waypoints
