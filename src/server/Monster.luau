--!strict
-- « Le Groom » : le monstre de l'hôtel. Aveugle, il chasse au bruit.
--   Dormant -> Wander (errance) -> Investigate (va vers un bruit) -> Search (fouille)
--                                -> Chase (poursuite d'un joueur) -> Grab (attaque)
--   Repelled : bloqué par une fusée rouge.
--   Cameo : apparition mise en scène à l'étage 1 (il traverse un couloir au loin, puis disparaît).
--   Sniff : quasi-capture, il a perdu un joueur caché tout près ; il renifle et hésite.
-- Il ne chasse personne sous l'étage Tuning.Monster.ChaseFromFloor.
-- Le serveur ne déplace qu'une pièce invisible (workspace.Monster) ; chaque client
-- construit et anime le corps localement (fluide et léger pour le réseau).
-- Attributs de la pièce : State, Speed, Target (UserId poursuivi).

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tuning = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tuning"))
local Difficulty = require(script.Parent:WaitForChild("Difficulty"))
local Noise = require(script.Parent:WaitForChild("Noise"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Survival = require(script.Parent:WaitForChild("Survival"))
local HotelBuilder = require(script.Parent:WaitForChild("HotelBuilder"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local remote = Net.get(Net.Names.Sfx) -- son sans bruit pour le monstre

local T = Tuning.Monster
local HEIGHT = 8 -- la pièce fait 8 studs, les pieds sont 4 studs sous son centre

type Layout = {
	floorCount: number,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	floorY: (number) -> number,
	floorAt: (number) -> number,
}

local Monster = {}

local layout: Layout
local onGrab: (Player) -> ()
local root: Part
local rng = Random.new()

local state = "Dormant"
local stateSince = 0
local waypoints: { PathWaypoint } = {}
local wpIndex = 1
local pathToken = 0
local computing = false
local goal: Vector3? = nil
local lastPathAt = 0
local pathFailures = 0
local chaseTarget: Player? = nil
local lastSignal = 0
local lastKnown: Vector3? = nil
local investigatePriority = 0
local grabReadyAt = 0
local yaw = 0
local speedNow = 0
local stuckCheckAt = 0
local stuckFrom = Vector3.zero
local waterFloor = 1
local heardNotice: { [Player]: number } = {}
local localPicks = 0 -- après un chemin impossible, errer quelque temps sur son propre étage
local calmUntil = 0 -- après une attaque, il s'éloigne sans chasser

---------------------------------------------------------------------------
-- Utilitaires
---------------------------------------------------------------------------

local function feet(): Vector3
	return root.Position - Vector3.new(0, HEIGHT / 2, 0)
end

local function setState(s: string)
	if state ~= s then
		state = s
		stateSince = os.clock()
		root:SetAttribute("State", s)
	end
end

-- Sonnette de réception (signature du Groom) : les clients la jouent depuis sa main, avec le
-- geste, étouffée par les murs. « double » = il vient de repérer quelqu'un.
local function ring(kind: string)
	root:SetAttribute("RingKind", kind)
	root:SetAttribute("Ring", ((root:GetAttribute("Ring") :: number?) or 0) + 1)
end

local function playerRoot(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function insideHotel(p: Vector3): boolean
	return p.X > layout.minX - 6 and p.X < layout.maxX + 6 and p.Z > layout.minZ - 6 and p.Z < layout.maxZ + 6
end

-- Joueurs chassables : en expédition, vivants, dans l'hôtel.
local function prey(): { { player: Player, root: BasePart } }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Status") == "active" and ((player:GetAttribute("Floor") :: number?) or 1) >= T.ChaseFromFloor then
			local r = playerRoot(player)
			if r and insideHotel(r.Position) then
				table.insert(list, { player = player, root = r })
			end
		end
	end
	return list
end

local function nearFlare(pos: Vector3): boolean
	for _, f in Survival.flares() do
		if (f.position - pos).Magnitude < f.radius then
			return true
		end
	end
	return false
end

local function spotsOnFloor(floor: number): { BasePart }
	local out = {}
	for _, spot in CollectionService:GetTagged("LootSpawn") do
		if spot:GetAttribute("Floor") == floor and spot:IsA("BasePart") and not spot:GetAttribute("Sealed") then
			table.insert(out, spot)
		end
	end
	return out
end

local function groundOf(spot: BasePart): Vector3
	return spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
end

local function placeAt(pos: Vector3)
	root.CFrame = CFrame.new(pos + Vector3.new(0, HEIGHT / 2, 0)) * CFrame.Angles(0, yaw, 0)
	waypoints = {}
	wpIndex = 1
	goal = nil
	stuckFrom = pos
	stuckCheckAt = os.clock() + 2
end

-- Point de l'étage loin de tous les joueurs (pour apparaître ou refaire surface sans être vu).
local function hiddenSpot(floor: number): Vector3?
	local spots = spotsOnFloor(floor)
	local players = prey()
	local best, bestDist = nil, -1
	for _ = 1, math.min(#spots, 25) do
		local spot = spots[rng:NextInteger(1, #spots)]
		local p = groundOf(spot)
		local nearest = math.huge
		for _, pr in players do
			nearest = math.min(nearest, (pr.root.Position - p).Magnitude)
		end
		if nearest >= T.SafeSpawnDistance then
			return p
		end
		if nearest > bestDist then
			best, bestDist = p, nearest
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Déplacement
---------------------------------------------------------------------------

local path = PathfindingService:CreatePath({
	AgentRadius = 1.5, -- 2 ne passe pas les virages des couloirs de 7,4 studs (voxels de 4)
	AgentHeight = 7,
	AgentCanJump = false,
	AgentCanClimb = false,
	WaypointSpacing = 4,
})

local function resurface(floor: number)
	local p = hiddenSpot(floor)
	if p then
		placeAt(p)
		Sfx.at("MonsterGrowl", p, 0.7)
	end
	pathFailures = 0
end

-- Relais pour une cible lointaine : le pathfinding de Roblox échoue souvent sur les longs
-- trajets dans un étage dense, alors que chaque passage entre deux modules voisins se
-- calcule sans peine. On suit donc le graphe du plan (FloorPlan) et on vise le passage
-- vers le module suivant, 4 studs au-delà ; arrivé là, on recalcule vers la vraie cible.
local CELL = 16
local function relayPoint(from: Vector3, target: Vector3): Vector3?
	local plan = HotelBuilder.currentPlan()
	if not plan then
		return nil
	end
	local floor = layout.floorAt(from.Y + 0.5)
	if layout.floorAt(target.Y + 0.5) ~= floor then
		return nil
	end
	local pf = plan.floors[floor]
	if not pf or pf.roof then
		return nil
	end
	local function moduleAt(p: Vector3): number?
		local cx = math.floor((p.X - layout.minX) / CELL)
		local cz = math.floor((p.Z - layout.minZ) / CELL)
		return pf.grid[cx * 16 + cz]
	end
	local startM, goalM = moduleAt(from), moduleAt(target)
	if not startM or not goalM or startM == goalM then
		return nil
	end
	-- Parcours en largeur sur les modules (le raccourci fermé n'est pas un passage)
	local via: { [number]: any } = { [startM] = false }
	local queue = { startM }
	local head = 1
	while queue[head] and via[goalM] == nil do
		local cur = queue[head]
		head += 1
		for _, l in pf.links do
			local other = if l.a == cur then l.b elseif l.b == cur then l.a else nil
			if other and via[other] == nil and l.kind ~= "shortcut" then
				via[other] = l
				table.insert(queue, other)
			end
		end
	end
	if via[goalM] == nil then
		return nil
	end
	local m, first = goalM, nil
	while via[m] do
		first = via[m]
		m = if first.a == m then first.b else first.a
	end
	if not first then
		return nil
	end
	local y = layout.floorY(floor) + 1
	local portal: Vector3
	if first.door then
		portal = Vector3.new(layout.minX + first.door.x, y, layout.minZ + first.door.z)
	elseif first.ca and first.cb then
		portal = Vector3.new(layout.minX + (first.ca[1] + first.cb[1]) / 2 * CELL + CELL / 2, y, layout.minZ + (first.ca[2] + first.cb[2]) / 2 * CELL + CELL / 2)
	else
		return nil
	end
	local push = Vector3.new(portal.X - from.X, 0, portal.Z - from.Z)
	if push.Magnitude < 0.1 then
		return portal
	end
	return portal + push.Unit * 4
end

local function moveTo(target: Vector3, force: boolean?)
	if computing and not force then
		return
	end
	if not force and goal and (goal - target).Magnitude < 3 and #waypoints > 0 and wpIndex <= #waypoints then
		return
	end
	computing = true
	pathToken += 1
	lastPathAt = os.clock()
	local my = pathToken
	local from = feet() + Vector3.new(0, 0.5, 0)
	task.spawn(function()
		local ok = pcall(function()
			path:ComputeAsync(from, target)
		end)
		if not (ok and path.Status == Enum.PathStatus.Success) and my == pathToken then
			local relay = relayPoint(from, target)
			if relay then
				ok = pcall(function()
					path:ComputeAsync(from, relay)
				end)
			end
		end
		if my ~= pathToken or state == "Dormant" then
			return -- remplacé par un calcul plus récent
		end
		computing = false
		lastPathAt = os.clock()
		if ok and path.Status == Enum.PathStatus.Success then
			waypoints = path:GetWaypoints()
			wpIndex = math.min(2, #waypoints)
			goal = target
			pathFailures = 0
		else
			waypoints = {}
			goal = nil
			pathFailures += 1
			if state == "Cameo" then
				root:SetAttribute("CameoEnd", "path")
				setState("Dormant") -- apparition ratée : il replonge sans bruit
				root.Parent = nil
			elseif state == "Wander" then
				localPicks = 3
				if pathFailures >= 8 then
					resurface(layout.floorAt(feet().Y + 0.5)) -- vraiment coincé
				end
			elseif pathFailures >= 3 then
				-- Bruit inaccessible (verrou, porte condamnée) : il plonge et refait surface à cet étage.
				resurface(layout.floorAt(target.Y + 0.5))
			end
		end
	end)
end

local function arrived(): boolean
	return not computing and (#waypoints == 0 or wpIndex > #waypoints)
end

local function stepMovement(dt: number, speed: number)
	speedNow += (speed - speedNow) * math.min(1, dt * 4)
	local wp = waypoints[wpIndex]
	if not wp then
		speedNow = 0
		root:SetAttribute("Speed", 0)
		return
	end
	local here = feet()
	local delta = wp.Position - here
	local dist = delta.Magnitude
	if dist < 1.2 then
		wpIndex += 1
		return
	end
	local stepLen = math.min(dist, speedNow * dt)
	local nextPos = here + delta.Unit * stepLen
	if nearFlare(nextPos) then
		setState("Repelled")
		waypoints = {}
		Sfx.at("MonsterGrowl", here, 0.8)
		return
	end
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude > 0.1 then
		local want = math.atan2(-flat.X, -flat.Z)
		local diff = (want - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += diff * math.min(1, dt * 7)
	end
	root.CFrame = CFrame.new(nextPos + Vector3.new(0, HEIGHT / 2, 0)) * CFrame.Angles(0, yaw, 0)
	root:SetAttribute("Speed", math.floor(speedNow * 10) / 10)

	-- Coincé ? On recalcule.
	if os.clock() > stuckCheckAt then
		if (nextPos - stuckFrom).Magnitude < 1 and speed > 0 then
			waypoints = {}
			goal = nil
		end
		stuckFrom = nextPos
		stuckCheckAt = os.clock() + 2
	end
end

---------------------------------------------------------------------------
-- Décisions
---------------------------------------------------------------------------

local function wanderTarget(): Vector3?
	local players = prey()
	local floor
	if localPicks > 0 then
		localPicks -= 1
		floor = layout.floorAt(feet().Y + 0.5)
	elseif #players > 0 and rng:NextNumber() < 0.6 then
		-- Il « sent » où sont les vivants : il erre à leur étage.
		local pr = players[rng:NextInteger(1, #players)]
		floor = layout.floorAt(pr.root.Position.Y - 2)
	else
		local lo = math.max(1, waterFloor)
		local hi = math.max(lo, math.min(waterFloor + 1, layout.floorCount - 1))
		floor = rng:NextInteger(lo, hi)
	end
	floor = math.clamp(floor, T.ChaseFromFloor, layout.floorCount - 1)
	local spots = spotsOnFloor(floor)
	if #spots == 0 then
		return nil
	end
	return groundOf(spots[rng:NextInteger(1, #spots)])
end

-- Arrivé sur un canard leurre : il l'écrase (dernier couinement).
local function smashDuck(here: Vector3)
	local f = workspace:FindFirstChild("RunSurvival")
	if not f then
		return
	end
	for _, d in f:GetChildren() do
		if d.Name == "Thrown_lure_duck" and d:IsA("BasePart") and (d.Position - here).Magnitude < 8 then
			local pos = d.Position
			d:Destroy()
			Sfx.at("MonsterGrowl", here + Vector3.new(0, 5, 0))
			remote:FireAllClients("DuckSqueak", pos, 1.2)
		end
	end
end

local function startInvestigate(pos: Vector3, priority: number)
	if state == "Chase" or state == "Grab" then
		return
	end
	if state == "Investigate" and priority < investigatePriority * 0.7 and os.clock() - stateSince < 3 then
		return
	end
	investigatePriority = priority
	setState("Investigate")
	lastKnown = pos
	moveTo(pos, true)
end

local function startChase(player: Player)
	if os.clock() < grabReadyAt - 3 then
		return -- vient d'attaquer : il s'éloigne
	end
	local fresh = state ~= "Chase" or chaseTarget ~= player
	chaseTarget = player
	lastSignal = os.clock()
	root:SetAttribute("Target", player.UserId)
	if fresh then
		setState("Chase")
		ring("double")
		Sfx.event(player, { type = "chased" })
	end
end

local function noticeHeard(player: Player)
	local now = os.clock()
	if now - (heardNotice[player] or 0) > 2.5 then
		heardNotice[player] = now
		Sfx.event(player, { type = "heard" })
	end
end

local function hear(sig: Noise.Signal)
	if state == "Dormant" or state == "Grab" or state == "Cameo" or not root.Parent then
		return
	end
	local here = feet()
	local d = (sig.position - here).Magnitude
	local floorGap = math.abs(layout.floorAt(sig.position.Y + 0.5) - layout.floorAt(here.Y + 0.5))
	local eff = sig.range * Difficulty.hearing() - d - floorGap * Tuning.Noise.FloorPenalty
	if eff <= 0 then
		return
	end
	local source = sig.source
	if sig.kind == "DuckSqueak" then
		if state ~= "Chase" or eff > 45 then
			if state == "Chase" then
				chaseTarget = nil
				root:SetAttribute("Target", 0)
				setState("Investigate")
			end
			startInvestigate(sig.position, 1000)
		end
	elseif source and (os.clock() < calmUntil or ((source:GetAttribute("Floor") :: number?) or 1) < T.ChaseFromFloor) then
		return
	elseif source and source:GetAttribute("Status") == "active" then
		if state == "Chase" and chaseTarget == source then
			lastSignal = os.clock()
			lastKnown = sig.position
			return
		end
		noticeHeard(source)
		if state ~= "Chase" and (eff > 16 or (d < 16 and floorGap == 0)) then
			startChase(source)
		else
			startInvestigate(sig.position, eff)
		end
	else
		startInvestigate(sig.position, eff)
	end
end

local function grab(player: Player)
	setState("Grab")
	grabReadyAt = os.clock() + T.GrabCooldown
	waypoints = {}
	local r = playerRoot(player)
	if r then
		local flat = Vector3.new(r.Position.X - root.Position.X, 0, r.Position.Z - root.Position.Z)
		if flat.Magnitude > 0.1 then
			yaw = math.atan2(-flat.X, -flat.Z)
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		end
	end
	Sfx.at("MonsterScreech", feet() + Vector3.new(0, 6, 0))
	task.spawn(onGrab, player)
	task.delay(T.GrabHold + 0.2, function()
		if state == "Grab" then
			chaseTarget = nil
			root:SetAttribute("Target", 0)
			setState("Wander")
			calmUntil = os.clock() + T.CalmAfterGrab
			-- Retraite : le point de son étage le plus éloigné de sa victime
			local from = if r then r.Position else feet()
			local t, bestD = nil, -1
			local spots = spotsOnFloor(layout.floorAt(feet().Y + 0.5))
			for _ = 1, math.min(12, #spots) do
				local g = groundOf(spots[rng:NextInteger(1, #spots)])
				local d = (g - from).Magnitude
				if d > bestD then
					t, bestD = g, d
				end
			end
			if t then
				moveTo(t, true)
			end
		end
	end)
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

function Monster.init(l: Layout, grabHandler: (Player) -> ())
	layout = l
	onGrab = grabHandler
	root = Instance.new("Part")
	root.Name = "Monster"
	root.Size = Vector3.new(3, HEIGHT, 2)
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root:SetAttribute("State", "Dormant")
	Noise.subscribe(hear)
	Players.PlayerRemoving:Connect(function(player)
		heardNotice[player] = nil
		if chaseTarget == player then
			chaseTarget = nil
		end
	end)
end

function Monster.reset()
	pathToken += 1
	computing = false
	chaseTarget = nil
	waypoints = {}
	goal = nil
	pathFailures = 0
	setState("Dormant")
	root:SetAttribute("Target", 0)
	root.Parent = nil
end

-- Apparition mise en scène à l'étage 1 : il traverse un couloir au loin, devant le joueur
-- si possible, sans chasser, puis replonge. De quoi faire peur sans danger.
function Monster.cameo(player: Player)
	if state ~= "Dormant" then
		return
	end
	local pr = playerRoot(player)
	if not pr then
		return
	end
	local head = pr.Position + Vector3.new(0, 1.5, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local corridor = {}
	for _, spot in spotsOnFloor(1) do
		if spot:GetAttribute("RoomKind") == "Corridor" then
			table.insert(corridor, groundOf(spot))
		end
	end
	local function visible(p: Vector3): boolean
		local eye = p + Vector3.new(0, 5, 0)
		local hit = workspace:Raycast(head, eye - head, params)
		return hit == nil or (hit.Position - eye).Magnitude < 2
	end
	local vis = {}
	for i, p in corridor do
		vis[i] = visible(p)
	end
	local start, finish = nil, nil
	local bestScore = -math.huge
	for i, a in corridor do
		local d = (a - pr.Position).Magnitude
		if d >= 26 and d <= 70 then
			for j, b in corridor do
				local ab = (b - a).Magnitude
				-- au loin : tout le segment reste à distance du joueur
				local ap, abv = pr.Position - a, b - a
				local t = math.clamp(ap:Dot(abv) / math.max(abv:Dot(abv), 1e-3), 0, 1)
				local closest = ((a + abv * t) - pr.Position).Magnitude
				if ab >= 30 and ab <= 64 and closest >= 24 then
					local score = (if vis[i] then 2 else 0) + (if vis[j] then 2 else 0) - math.abs(d - 40) / 20
					if score > bestScore then
						start, finish, bestScore = a, b, score
					end
				end
			end
		end
	end
	if not start or not finish then
		return
	end
	yaw = rng:NextNumber() * math.pi * 2
	root.Parent = workspace
	placeAt(start)
	setState("Cameo")
	ring("single")
	Sfx.event(player, { type = "cameo" })
	moveTo(finish, true)
end

function Monster.wake(currentWaterFloor: number)
	if state == "Cameo" then
		setState("Dormant")
		root.Parent = nil
	end
	if state ~= "Dormant" then
		return
	end
	waterFloor = currentWaterFloor
	local players = prey()
	local floor = math.clamp(currentWaterFloor, T.ChaseFromFloor, layout.floorCount - 1)
	if #players > 0 then
		-- Il remonte de l'eau à l'étage le plus bas occupé par un joueur
		local lowest = math.huge
		for _, pr in players do
			lowest = math.min(lowest, layout.floorAt(pr.root.Position.Y - 2))
		end
		floor = math.clamp(math.max(floor, lowest), T.ChaseFromFloor, layout.floorCount - 1)
	end
	local p = hiddenSpot(floor)
	if not p then
		return
	end
	yaw = rng:NextNumber() * math.pi * 2
	root.Parent = workspace
	placeAt(p)
	setState("Wander")
	grabReadyAt = 0
	Sfx.at("MonsterGrowl", p)
	Sfx.event(nil, { type = "monster", floor = floor })
end

function Monster.step(dt: number, currentWaterFloor: number)
	if state == "Dormant" or not root.Parent then
		return
	end
	waterFloor = currentWaterFloor
	local now = os.clock()
	local here = feet()
	local players = prey()

	-- Apparition de l'étage 1 : il traverse, ignore tout, puis replonge.
	if state == "Cameo" then
		stepMovement(dt, T.WanderSpeed * 1.1) -- pas lent et lourd : on a le temps de le voir
		if (arrived() and now - lastPathAt > 0.4) or now - stateSince > 14 then
			root:SetAttribute("CameoEnd", string.format("%.1f s", now - stateSince))
			setState("Dormant")
			root.Parent = nil
		end
		return
	end

	-- Sens « vibrations » : un joueur tout proche est repéré même s'il ne fait pas de bruit.
	if state ~= "Grab" and state ~= "Repelled" and now >= calmUntil then
		for _, pr in players do
			local p = pr.root.Position - Vector3.new(0, 3, 0)
			local dy = math.abs(p.Y - here.Y)
			local flat = Vector3.new(p.X - here.X, 0, p.Z - here.Z).Magnitude
			if dy < 6 then
				local moving = pr.root.AssemblyLinearVelocity.Magnitude > 2
				local radius = if state == "Chase" and chaseTarget == pr.player
					then T.SenseChase
					elseif moving then T.SenseMoving
					else T.SenseStill
				if flat < radius and not nearFlare(p) then
					startChase(pr.player)
				end
				if flat < T.GrabRange and dy < 5 and now >= grabReadyAt and state == "Chase" and chaseTarget == pr.player then
					grab(pr.player)
					return
				end
			end
		end
	end

	-- Machine à états
	if state == "Wander" then
		if arrived() and now - lastPathAt > 1 then
			local t = wanderTarget()
			if t then
				moveTo(t, true)
			end
		end
		stepMovement(dt, T.WanderSpeed * Difficulty.monsterSpeed())
	elseif state == "Investigate" then
		if arrived() and now - lastPathAt > 0.3 then
			if lastKnown and (here - lastKnown).Magnitude < 6 or now - stateSince > 20 then
				setState("Search")
				smashDuck(here)
			elseif lastKnown then
				moveTo(lastKnown)
			end
		end
		stepMovement(dt, T.InvestigateSpeed * Difficulty.monsterSpeed())
	elseif state == "Search" then
		speedNow = 0
		root:SetAttribute("Speed", 0)
		yaw += math.sin(now * 1.7) * dt * 1.2
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		if now - stateSince > T.SearchTime then
			investigatePriority = 0
			setState("Wander")
		end
	elseif state == "Chase" then
		local target = chaseTarget
		local r = target and playerRoot(target)
		local safeBelow = target ~= nil and ((target:GetAttribute("Floor") :: number?) or 1) < T.ChaseFromFloor
		if not target or not r or target:GetAttribute("Status") ~= "active" or safeBelow or now - lastSignal > T.LoseAfter then
			chaseTarget = nil
			root:SetAttribute("Target", 0)
			investigatePriority = 0
			if target and r and target:GetAttribute("Status") == "active" and (r.Position - root.Position).Magnitude < T.SniffRadius then
				-- Quasi-capture : le joueur s'est caché tout près. Il renifle et hésite.
				setState("Sniff")
				waypoints = {}
				goal = nil
				Sfx.event(target, { type = "sniff" })
			else
				setState("Investigate")
				if lastKnown then
					moveTo(lastKnown, true)
				end
			end
		else
			local p = r.Position - Vector3.new(0, 3, 0)
			lastKnown = p
			-- Joueur protégé par une fusée : il avance jusqu'au bord de la lumière (stepMovement l'arrête)
			if not computing and now - lastPathAt > 0.5 and (not goal or (goal - p).Magnitude > 3 or arrived()) then
				moveTo(p, true)
			end
			stepMovement(dt, T.ChaseSpeed * Difficulty.monsterSpeed())
		end
	elseif state == "Sniff" then
		-- Immobile, la tête qui balaie lentement ; puis il repart ailleurs
		speedNow = 0
		root:SetAttribute("Speed", 0)
		yaw += math.sin(now * 2.3) * dt * 1.6
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		if now - stateSince > T.SniffTime then
			setState("Wander")
			local t = wanderTarget()
			if t then
				moveTo(t, true)
			end
		end
	elseif state == "Repelled" then
		speedNow = 0
		root:SetAttribute("Speed", 0)
		if now - stateSince > 2.5 then
			chaseTarget = nil
			root:SetAttribute("Target", 0)
			setState("Wander")
			local t = wanderTarget()
			if t then
				moveTo(t, true)
			end
		end
	end

	-- Trop loin derrière l'eau (sous deux étages d'eau) : il refait surface plus haut.
	if layout.floorAt(here.Y + 0.5) < waterFloor - 1 and state ~= "Chase" then
		resurface(math.clamp(waterFloor, 1, layout.floorCount - 1))
	end
end

function Monster.debugState(): { [string]: any }
	return {
		state = state,
		position = if root and root.Parent then feet() else nil,
		target = if chaseTarget then chaseTarget.Name else nil,
		waypoints = #waypoints,
		wp = wpIndex,
		failures = pathFailures,
	}
end

function Monster.debugTeleport(pos: Vector3)
	if root.Parent then
		placeAt(pos)
	end
end

return Monster
