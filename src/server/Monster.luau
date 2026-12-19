--!strict
-- « Le Groom » : le monstre de l'hôtel. Aveugle, il chasse au bruit.
--   Dormant -> Wander (errance) -> Investigate (va vers un bruit) -> Search (fouille)
--                                -> Chase (poursuite d'un joueur) -> Grab (attaque)
--   Repelled : bloqué par une fusée rouge.
--   Mise en scène (GroomDirector) : Stare (immobile, il fixe un joueur), Listen (immobile, dos
--   tourné, il écoute), Pass (marche calme vers un point). Guard : après une capture, il garde
--   l'objet tombé quelques secondes puis s'en va (Tuning.Groom).
--   Sniff : quasi-capture, il a perdu un joueur caché tout près ; il renifle et hésite.
-- Il ne chasse personne sous l'étage Tuning.Monster.ChaseFromFloor.
-- Le serveur ne déplace qu'une pièce invisible (workspace.Monster) ; chaque client
-- construit et anime le corps localement (fluide et léger pour le réseau).
-- Attributs de la pièce : State, Speed, Target (UserId poursuivi), Watch (UserId regardé),
-- Ring et RingKind (sonnette : compteur et « single » ou « double »).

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

-- Sprint 04 : mise en scène et capture
local G = Tuning.Groom
type Directed = {
	untilT: number?, -- fin de l'immobilité (Stare, Listen) ou délai maximal (Pass)
	watch: Player?, -- joueur regardé
	faceAway: boolean?, -- il tourne le dos au joueur
	speed: number?,
	after: (() -> ())?, -- suite de la mise en scène
	fail: (() -> ())?,
	to: Vector3?, -- destination d'une marche (Pass)
	relays: number?, -- étapes intermédiaires déjà suivies (long trajet découpé)
}
local directed: Directed? = nil
local harmless = false -- mise en scène du 1er étage : ni poursuite ni capture
local awake = false -- la chasse a commencé (sinon, après une mise en scène, il replonge)
local guard: { pos: Vector3, untilT: number }? = nil
local guardPending: Vector3? = nil
local immuneUntil: { [Player]: number } = {} -- victime qui s'enfuit : il la laisse tranquille
local regrabAt: { [Player]: number } = {} -- pas de nouvelle capture du même joueur avant
local fled: { [Player]: boolean } = {} -- la victime s'est éloignée de l'objet gardé (revenir = risque)
local chaseStarted = 0
local chaseMinDist = math.huge
export type Hooks = {
	chaseStart: ((Player) -> ())?,
	chaseEnd: ((Player, number, number, boolean) -> ())?, -- joueur, durée, distance mini, capturé
	grab: ((Player) -> ())?,
	sniff: ((Player) -> ())?,
	ring: ((Vector3, string) -> ())?,
}
local hooks: Hooks = {}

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
	if hooks.ring then
		hooks.ring(feet(), kind)
	end
end

-- Intensité de l'étage (Tuning.Groom.Floors) ; au-delà du dernier étage décrit, le dernier.
local function floorDef(floor: number): any
	return G.Floors[floor] or G.Floors[#G.Floors]
end

local function myFloor(): number
	return layout.floorAt(feet().Y + 0.5)
end

local function setWatch(player: Player?)
	root:SetAttribute("Watch", if player then player.UserId else 0)
end

-- Joueur protégé : victime qui s'enfuit (sauf si elle revient vers l'objet gardé).
local function nearGuard(pos: Vector3): boolean
	return guard ~= nil and (pos - guard.pos).Magnitude < G.GuardRadius
end

local function protected(player: Player, pos: Vector3): boolean
	if nearGuard(pos) and fled[player] ~= false then
		return false -- revenu chercher l'objet pendant la garde
	end
	return (immuneUntil[player] or 0) > os.clock()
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

-- Joueurs en expédition, vivants, dans l'hôtel (tous étages).
local function activePlayers(): { { player: Player, root: BasePart } }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Status") == "active" then
			local r = playerRoot(player)
			if r and insideHotel(r.Position) then
				table.insert(list, { player = player, root = r })
			end
		end
	end
	return list
end

-- Joueurs chassables : en expédition, vivants, dans l'hôtel, à un étage où il chasse.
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

-- Points au sol dégagés de l'étage, pour apparaître, se montrer ou errer : emplacements de
-- butin posés au sol, plus une grille sur le plan de l'étage (centre et coins de chaque case
-- de 16 studs), gardée seulement si le Groom y tient debout. Calculé une fois par hôtel.
local spotCache: { [number]: { Vector3 } } = {}
local spotCachePlan: any = nil
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Include
downParams.IgnoreWater = true
local OFFSETS = { Vector2.zero, Vector2.new(4.5, 4.5), Vector2.new(-4.5, 4.5), Vector2.new(4.5, -4.5), Vector2.new(-4.5, -4.5) }

local function groundSpots(floor: number): { Vector3 }
	local plan = HotelBuilder.currentPlan()
	if plan ~= spotCachePlan then
		spotCachePlan = plan
		table.clear(spotCache)
	end
	local cached = spotCache[floor]
	if cached then
		return cached
	end
	local out = {}
	local base = layout.floorY(floor)
	for _, s in spotsOnFloor(floor) do
		local g = groundOf(s)
		if math.abs(g.Y - base) < 1.5 then
			table.insert(out, g)
		end
	end
	local hotel = workspace:FindFirstChild("Hotel")
	local pf = plan and plan.floors[floor]
	if hotel and pf and pf.grid and not pf.roof then
		overlap.FilterDescendantsInstances = { hotel }
		downParams.FilterDescendantsInstances = { hotel }
		for key in pf.grid do
			local cx, cz = key // 16, key % 16
			for _, o in OFFSETS do
				local x = layout.minX + cx * 16 + 8 + o.X
				local z = layout.minZ + cz * 16 + 8 + o.Y
				local hit = workspace:Raycast(Vector3.new(x, base + 3, z), Vector3.new(0, -5, 0), downParams)
				if hit and math.abs(hit.Position.Y - base) < 1.2 then
					local p = hit.Position
					local blocked = false
					for _, part in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 4.4, 0)), Vector3.new(3.6, 7.6, 3.6), overlap) do
						if part.CanCollide then
							blocked = true
							break
						end
					end
					if not blocked then
						table.insert(out, p)
					end
				end
			end
		end
	end
	spotCache[floor] = out
	return out
end

local function placeAt(pos: Vector3)
	root.CFrame = CFrame.new(pos + Vector3.new(0, HEIGHT / 2, 0)) * CFrame.Angles(0, yaw, 0)
	waypoints = {}
	wpIndex = 1
	goal = nil
	stuckFrom = pos
	stuckCheckAt = os.clock() + 2
end

-- Ligne de vue serveur : un joueur de l'hôtel (vivant, à moins de 150 studs) voit-il ce point
-- (pieds au sol, on teste la tête et le buste du Groom) ? Seuls les murs de l'hôtel cachent.
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Include
losParams.IgnoreWater = true
local function seenFrom(head: Vector3, feetPos: Vector3): boolean
	for _, h in { 8.6, 5.5 } do
		local target = feetPos + Vector3.new(0, h, 0)
		local delta = target - head
		if delta.Magnitude < 150 then
			local hit = workspace:Raycast(head, delta, losParams)
			if not hit or (hit.Position - target).Magnitude < 1.2 then
				return true
			end
		end
	end
	return false
end

local function refreshLos()
	local hotel = workspace:FindFirstChild("Hotel")
	losParams.FilterDescendantsInstances = if hotel then { hotel } else {}
end

local function seenByAnyone(feetPos: Vector3): boolean
	refreshLos()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Status") == "active" then
			local char = player.Character
			local head = char and char:FindFirstChild("Head") :: BasePart?
			if head and seenFrom(head.Position, feetPos) then
				return true
			end
		end
	end
	return false
end

-- Point de l'étage loin de tous les joueurs et hors de leur vue (pour apparaître ou refaire
-- surface sans être vu).
local function hiddenSpot(floor: number, minDist: number?, maxDist: number?): Vector3?
	local spots = groundSpots(floor)
	local players = activePlayers()
	local lo = minDist or T.SafeSpawnDistance
	local best, bestScore = nil, -math.huge
	for _ = 1, math.min(#spots, 30) do
		local p = spots[rng:NextInteger(1, #spots)]
		local nearest = math.huge
		for _, pr in players do
			nearest = math.min(nearest, (pr.root.Position - p).Magnitude)
		end
		if not seenByAnyone(p) then
			if nearest >= lo and (not maxDist or nearest <= maxDist) then
				return p
			end
			local score = if maxDist and nearest > maxDist then -nearest else nearest
			if nearest >= 18 and score > bestScore then
				best, bestScore = p, score
			end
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
			stuckFrom = feet()
			stuckCheckAt = os.clock() + 2
		else
			waypoints = {}
			goal = nil
			pathFailures += 1
			if state == "Pass" then
				-- passage mis en scène impossible : la suite décide (repli ou errance)
				local d = directed
				directed = nil
				if d and d.fail then
					d.fail()
				elseif d and d.after then
					d.after()
				else
					setState("Wander")
				end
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
	local spots = groundSpots(floor)
	if #spots == 0 then
		return nil
	end
	return spots[rng:NextInteger(1, #spots)]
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
	if harmless or state == "Guard" then
		return
	end
	investigatePriority = priority
	directed = nil -- un vrai bruit passe avant la mise en scène
	setWatch(nil)
	setState("Investigate")
	lastKnown = pos
	moveTo(pos, true)
end

local function startChase(player: Player)
	if os.clock() < grabReadyAt - 3 or harmless then
		return -- vient d'attaquer (il s'éloigne) ou mise en scène sans danger
	end
	local pf = (player:GetAttribute("Floor") :: number?) or 1
	if not floorDef(pf).chase then
		return
	end
	local fresh = state ~= "Chase" or chaseTarget ~= player
	if fresh and state == "Chase" and chaseTarget and hooks.chaseEnd then
		hooks.chaseEnd(chaseTarget, os.clock() - chaseStarted, chaseMinDist, false)
	end
	chaseTarget = player
	lastSignal = os.clock()
	root:SetAttribute("Target", player.UserId)
	if fresh then
		if guard and fled[player] == true then
			regrabAt[player] = 0 -- revenu chercher l'objet pendant la garde : le risque est réel
		end
		directed = nil
		guard = nil
		setWatch(nil)
		setState("Chase")
		ring("double")
		chaseStarted = os.clock()
		chaseMinDist = math.huge
		Sfx.event(player, { type = "chased" })
		if hooks.chaseStart then
			hooks.chaseStart(player)
		end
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
	if state == "Dormant" or state == "Grab" or state == "Guard" or harmless or not root.Parent then
		return
	end
	local here = feet()
	local d = (sig.position - here).Magnitude
	local sigFloor = layout.floorAt(sig.position.Y + 0.5)
	local floorGap = math.abs(sigFloor - layout.floorAt(here.Y + 0.5))
	local eff = sig.range * Difficulty.hearing() * floorDef(sigFloor).hearing - d - floorGap * Tuning.Noise.FloorPenalty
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
	elseif source and (os.clock() < calmUntil or ((source:GetAttribute("Floor") :: number?) or 1) < T.ChaseFromFloor or protected(source, sig.position)) then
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
	local now = os.clock()
	if hooks.chaseEnd then
		hooks.chaseEnd(player, now - chaseStarted, 0, true)
	end
	if hooks.grab then
		hooks.grab(player)
	end
	setState("Grab")
	grabReadyAt = now + T.GrabCooldown
	-- Pas de boucle de capture : la victime a le temps de fuir, et ne peut pas être reprise tout de suite
	immuneUntil[player] = now + T.GrabHold + G.VictimImmunity
	regrabAt[player] = now + G.RegrabCooldown
	fled[player] = false
	guardPending = nil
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
			if guardPending then
				-- Il garde l'objet tombé quelques secondes, puis s'en va
				guard = { pos = guardPending, untilT = os.clock() + rng:NextNumber(G.GuardTime[1], G.GuardTime[2]) }
				guardPending = nil
				setState("Guard")
				return
			end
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
	directed = nil
	harmless = false
	awake = false
	guard = nil
	guardPending = nil
	table.clear(immuneUntil)
	table.clear(regrabAt)
	table.clear(fled)
	setState("Dormant")
	root:SetAttribute("Target", 0)
	setWatch(nil)
	root.Parent = nil
end

function Monster.setHooks(h: Hooks)
	hooks = h
end

---------------------------------------------------------------------------
-- Mise en scène (utilisée par GroomDirector)
---------------------------------------------------------------------------

function Monster.isActive(): boolean
	return root.Parent ~= nil and state ~= "Dormant"
end

function Monster.isAwake(): boolean
	return awake
end

function Monster.getState(): string
	return state
end

function Monster.isDirected(): boolean
	return directed ~= nil
end

function Monster.feetPosition(): Vector3?
	return if root.Parent then feet() else nil
end

function Monster.floor(): number?
	return if root.Parent then myFloor() else nil
end

-- Libre pour une mise en scène : errance ordinaire (ni poursuite, ni enquête, ni garde).
function Monster.isCalm(): boolean
	return state == "Dormant" or (state == "Wander" and directed == nil and os.clock() >= calmUntil)
end

function Monster.seenByAnyone(feetPos: Vector3?): boolean
	local p = feetPos or (if root.Parent then feet() else nil)
	return p ~= nil and seenByAnyone(p :: Vector3)
end

function Monster.hiddenSpot(floor: number, minDist: number?, maxDist: number?): Vector3?
	return hiddenSpot(floor, minDist, maxDist)
end

-- Ce joueur voit-il ce point (Groom debout, pieds à feetPos) ?
function Monster.seenBy(player: Player, feetPos: Vector3): boolean
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head then
		return false
	end
	refreshLos()
	return seenFrom(head.Position, feetPos)
end

-- Points au sol de l'étage (emplacements de butin) : candidats pour la mise en scène.
function Monster.groundSpots(floor: number): { Vector3 }
	return groundSpots(floor)
end

function Monster.spotsOnFloor(floor: number): { BasePart }
	return spotsOnFloor(floor)
end

function Monster.setHarmless(on: boolean)
	harmless = on
end

function Monster.ring(kind: string)
	if root.Parent then
		ring(kind)
	end
end

-- Apparaît (ou se déplace) instantanément. À n'utiliser que hors de la vue de tous.
function Monster.placeAt(pos: Vector3, faceYaw: number?)
	if faceYaw then
		yaw = faceYaw
	end
	root.Parent = workspace
	placeAt(pos)
	if state == "Dormant" then
		grabReadyAt = 0
		setState("Wander")
	end
end

-- Immobile : il regarde un joueur (ou lui tourne le dos), puis la suite de la scène.
function Monster.hold(kind: "Stare" | "Listen", duration: number, opts: { watch: Player?, faceAway: boolean?, after: (() -> ())? }?)
	local o = opts or {}
	waypoints = {}
	goal = nil
	pathToken += 1
	computing = false
	directed = { untilT = os.clock() + duration, watch = o.watch, faceAway = o.faceAway, after = o.after }
	setWatch(if o.faceAway then nil else o.watch)
	setState(kind)
end

-- Marche calme vers un point (traversée d'un champ de vision, présence qui s'approche).
function Monster.pass(to: Vector3, opts: { speed: number?, timeout: number?, after: (() -> ())?, fail: (() -> ())? }?)
	local o = opts or {}
	directed = { untilT = os.clock() + (o.timeout or 20), speed = o.speed, after = o.after, fail = o.fail, to = to, relays = 0 }
	setWatch(nil)
	setState("Pass")
	-- il était immobile : le détecteur de blocage ne doit pas croire qu'il est coincé
	stuckFrom = feet()
	stuckCheckAt = os.clock() + 2.5
	moveTo(to, true)
end

-- Fin d'une mise en scène : il replonge (avant le réveil) ou retourne errer.
function Monster.release()
	directed = nil
	setWatch(nil)
	if not awake then
		setState("Dormant")
		root.Parent = nil
	elseif state ~= "Chase" and state ~= "Grab" then
		setState("Wander")
	end
end

-- Disparaît sans bruit (hors de la vue de tous) ; réveillé, il reste dans l'hôtel ailleurs.
function Monster.vanish()
	directed = nil
	setWatch(nil)
	waypoints = {}
	goal = nil
	if not awake then
		setState("Dormant")
		root.Parent = nil
	end
end

-- Capture : l'objet du joueur est tombé là ; il le gardera après l'avoir lâché.
function Monster.guardItem(pos: Vector3)
	guardPending = pos
end

function Monster.wake(currentWaterFloor: number)
	awake = true
	if state ~= "Dormant" then
		-- déjà dans l'hôtel (mise en scène) : il y reste
		Sfx.event(nil, { type = "monster", floor = myFloor() })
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

	local fdef = floorDef(layout.floorAt(here.Y + 0.5))
	local speedK = Difficulty.monsterSpeed() * fdef.speed

	-- Sens « vibrations » : un joueur tout proche est repéré même s'il ne fait pas de bruit.
	-- Pas pendant une mise en scène sans danger ; la victime qui s'enfuit est épargnée.
	if state ~= "Grab" and state ~= "Repelled" and now >= calmUntil and not harmless then
		for _, pr in players do
			local p = pr.root.Position - Vector3.new(0, 3, 0)
			local dy = math.abs(p.Y - here.Y)
			-- la victime qui s'est éloignée de l'objet gardé puis revient peut être reprise
			if fled[pr.player] == false and guard and (p - guard.pos).Magnitude > G.GuardRadius + 2 then
				fled[pr.player] = true
			end
			local flat = Vector3.new(p.X - here.X, 0, p.Z - here.Z).Magnitude
			if dy < 6 then
				if state == "Chase" and chaseTarget == pr.player then
					chaseMinDist = math.min(chaseMinDist, flat)
				end
				local moving = pr.root.AssemblyLinearVelocity.Magnitude > 2
				local radius = if state == "Chase" and chaseTarget == pr.player
					then T.SenseChase
					elseif moving then T.SenseMoving
					else T.SenseStill
				-- Garde : revenir près de l'objet tombé, c'est se faire repérer
				if state == "Guard" and guard and (p - guard.pos).Magnitude < G.GuardRadius then
					radius = math.max(radius, G.GuardRadius + 2)
				end
				if flat < radius and not nearFlare(p) and not protected(pr.player, p) then
					startChase(pr.player)
				end
				local mayGrab = now >= (regrabAt[pr.player] or 0) or (nearGuard(p) and fled[pr.player] == true)
				if flat < T.GrabRange and dy < 5 and now >= grabReadyAt and mayGrab
					and state == "Chase" and chaseTarget == pr.player
				then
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
		stepMovement(dt, T.WanderSpeed * speedK)
	elseif state == "Pass" then
		-- Marche mise en scène : lente et calme
		local d = directed
		if d and d.to and arrived() and now - lastPathAt > 0.4 and (here - d.to).Magnitude > 4 and (d.relays or 0) < 6
			and not (d.untilT and now > d.untilT)
		then
			-- arrivé à un relais (long trajet) : on repart vers la vraie destination
			d.relays = (d.relays or 0) + 1
			moveTo(d.to, true)
		elseif (arrived() and now - lastPathAt > 0.4) or (d and d.untilT and now > d.untilT) then
			directed = nil
			if d and d.after then
				d.after()
			else
				setState("Wander")
			end
		else
			stepMovement(dt, (d and d.speed) or T.WanderSpeed * 0.8)
		end
	elseif state == "Stare" or state == "Listen" then
		-- Immobile : il fait face au joueur observé (ou lui tourne le dos), la tête se penche (client)
		speedNow = 0
		root:SetAttribute("Speed", 0)
		local d = directed
		local who = d and d.watch
		local wr = who and playerRoot(who)
		if wr then
			local flat = Vector3.new(wr.Position.X - root.Position.X, 0, wr.Position.Z - root.Position.Z)
			if flat.Magnitude > 0.5 then
				local want = math.atan2(-flat.X, -flat.Z) + (if d and d.faceAway then math.pi else 0)
				local diff = (want - yaw + math.pi) % (2 * math.pi) - math.pi
				yaw += diff * math.min(1, dt * 2.5)
				root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
			end
		end
		if not d or (d.untilT and now >= d.untilT) then
			directed = nil
			setWatch(nil)
			if d and d.after then
				d.after()
			else
				setState("Wander")
			end
		end
	elseif state == "Guard" then
		-- Il garde l'objet tombé : immobile, la tête qui balaie, puis il s'en va
		speedNow = 0
		root:SetAttribute("Speed", 0)
		yaw += math.sin(now * 1.3) * dt * 0.9
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		if not guard or now >= guard.untilT then
			local from = if guard then guard.pos else here
			guard = nil
			setState("Wander")
			calmUntil = now + 3
			local t, bestD = nil, -1
			local spots = spotsOnFloor(layout.floorAt(here.Y + 0.5))
			for _ = 1, math.min(12, #spots) do
				local g = groundOf(spots[rng:NextInteger(1, #spots)])
				local dd = (g - from).Magnitude
				if dd > bestD then
					t, bestD = g, dd
				end
			end
			if t then
				moveTo(t, true)
			end
		end
	elseif state == "Investigate" then
		if arrived() and now - lastPathAt > 0.3 then
			if lastKnown and (here - lastKnown).Magnitude < 6 or now - stateSince > 20 then
				setState("Search")
				smashDuck(here)
			elseif lastKnown then
				moveTo(lastKnown)
			end
		end
		stepMovement(dt, T.InvestigateSpeed * speedK)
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
		local tFloor = if target then ((target:GetAttribute("Floor") :: number?) or 1) else 1
		local safeBelow = target ~= nil and tFloor < T.ChaseFromFloor
		local refuge = target ~= nil and not safeBelow and not floorDef(tFloor).chase -- le toit
		local loseAfter = T.LoseAfter * (floorDef(tFloor).chaseTime or 1)
		if not target or not r or target:GetAttribute("Status") ~= "active" or safeBelow or refuge or now - lastSignal > loseAfter then
			chaseTarget = nil
			root:SetAttribute("Target", 0)
			investigatePriority = 0
			if refuge and target then
				-- réfugié sur le toit : il abandonne et redescend errer
				if hooks.chaseEnd then
					hooks.chaseEnd(target, now - chaseStarted, chaseMinDist, false)
				end
				setState("Wander")
				calmUntil = now + 4
				waypoints = {}
				goal = nil
				return
			end
			local close = target and r and target:GetAttribute("Status") == "active" and (r.Position - root.Position).Magnitude < T.SniffRadius
			if target and hooks.chaseEnd then
				hooks.chaseEnd(target, now - chaseStarted, chaseMinDist, false)
			end
			if close and target then
				-- Quasi-capture : le joueur s'est caché tout près. Il renifle et hésite.
				setState("Sniff")
				waypoints = {}
				goal = nil
				Sfx.event(target, { type = "sniff" })
				if hooks.sniff then
					hooks.sniff(target)
				end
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
			stepMovement(dt, T.ChaseSpeed * speedK)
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

	-- Trop loin derrière l'eau (sous deux étages d'eau) : il refait surface plus haut, sans être vu.
	if layout.floorAt(here.Y + 0.5) < waterFloor - 1 and state ~= "Chase" and directed == nil and not seenByAnyone(here) then
		resurface(math.clamp(waterFloor, T.ChaseFromFloor, layout.floorCount - 1))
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
