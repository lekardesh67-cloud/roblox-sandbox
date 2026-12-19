--!strict
-- Metteur en scène du Groom (sprint 04). Un seul Groom physique, partagé par tous les joueurs :
-- le directeur décide où et quand il se manifeste. Il ne le déplace jamais sous les yeux d'un
-- joueur (sauf la première apparition, cachée par une coupure de courant).
--
-- Lot D, première apparition (étage 1, sans danger) :
--   coupure de courant, il est là au bout du regard du joueur, immobile, et le fixe ; un coup de
--   sonnette. Le client dit s'il l'a vraiment remarqué (GroomSight « noticed »). Remarqué : il le
--   fixe encore un peu, puis s'éloigne et disparaît hors de vue. Raté : il s'en va et on
--   réessaie (Tuning.Groom.IntroTriesF1 fois), puis version douce (sans coupure) au 2e étage.
--
-- Lot E, présence dynamique :
--   pour chaque joueur, on suit la dernière fois qu'il l'a vu (client), entendu (pas, souffle,
--   sonnette) ou fui. Chaque étage tolère un silence maximal (Tuning.Groom.Floors). Le joueur le
--   plus en retard reçoit une apparition (il entre dans son champ de vision, s'arrête, le fixe ou
--   lui tourne le dos, repart) ou une présence sonore (il approche derrière les murs, écoute,
--   sonne). Le Groom n'est déplacé que hors de la vue de tous, à plus de 25 studs de chacun, et
--   jamais quand il est au contact de quelqu'un. Un vrai bruit passe toujours avant la scène.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tuning = require(Shared:WaitForChild("Config"):WaitForChild("Tuning"))
local Net = require(Shared:WaitForChild("Net"))
local Monster = require(script.Parent:WaitForChild("Monster"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local G = Tuning.Groom
local T = Tuning.Monster

local Director = {}

type PState = {
	look: Vector3?, -- direction du regard (client)
	introDone: boolean,
	introTries: number,
	introNextAt: number,
	softPending: boolean, -- première apparition ratée au 1er : version douce au 2e
	onScreen: boolean,
	msgAt: number,
	msgCount: number,
	-- Présence (lot E) : dernières manifestations, silence maximal toléré à cet étage
	joinedAt: number,
	lastSeen: number,
	lastHeard: number,
	lastChase: number,
	hearing: boolean, -- il l'entend en ce moment (pas, souffle)
	quietMax: number,
	quietFloor: number,
	softFails: number,
}

type Scene = {
	kind: string, -- « intro » ou « sight »
	player: Player,
	phase: string, -- « approach », « show », « leave », « gone »
	startedAt: number,
	noticed: boolean,
	goneAt: number?,
}

-- Écouteurs (statistiques, lot G) : (signal, joueur, valeur?)
export type Listener = (string, Player, any?) -> ()

local states: { [Player]: PState } = {}
local scene: Scene? = nil
local running = false
local introAt = math.huge
local nextActionAt = math.huge
local tickAt = 0
local rng = Random.new()
local listeners: { Listener } = {}
local enabled = true -- désactivable pour mesurer le Groom « nu » (comparaison, DebugHook director)

local function emit(signal: string, player: Player, value: any?)
	for _, fn in listeners do
		task.spawn(fn, signal, player, value)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function floorOf(player: Player): number
	return (player:GetAttribute("Floor") :: number?) or 1
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 then
		return nil
	end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function active(player: Player): boolean
	return player:GetAttribute("Status") == "active" and rootOf(player) ~= nil
end

local function newState(): PState
	local now = os.clock()
	return {
		introDone = false,
		introTries = 0,
		introNextAt = 0,
		softPending = false,
		onScreen = false,
		msgAt = 0,
		msgCount = 0,
		joinedAt = now,
		lastSeen = 0,
		lastHeard = 0,
		lastChase = 0,
		hearing = false,
		quietMax = 60,
		quietFloor = 0,
		softFails = 0,
	}
end

-- Silence maximal toléré pour ce joueur à son étage (tiré dans la plage de l'étage).
local function rollQuiet(s: PState, floor: number)
	local def = G.Floors[floor]
	s.quietFloor = floor
	s.quietMax = if def then rng:NextNumber(def.quiet[1], def.quiet[2]) else math.huge
end

local function manifested(s: PState, kind: string)
	local now = os.clock()
	if kind == "seen" then
		s.lastSeen = now
	elseif kind == "heard" then
		s.lastHeard = now
	else
		s.lastChase = now
	end
	rollQuiet(s, s.quietFloor)
end

local function lastManifest(s: PState): number
	return math.max(s.lastSeen, s.lastHeard, s.lastChase, s.joinedAt)
end

local function lookOf(player: Player, s: PState): Vector3
	local r = rootOf(player)
	local look = s.look or (if r then r.CFrame.LookVector else Vector3.new(0, 0, -1))
	local f = flat(look)
	return if f.Magnitude > 0.05 then f.Unit else Vector3.new(0, 0, -1)
end

local function yawFacing(from: Vector3, to: Vector3): number
	local d = flat(to - from)
	return math.atan2(-d.X, -d.Z)
end

local function farFromAll(p: Vector3, minDist: number): boolean
	for _, pl in Players:GetPlayers() do
		local r = rootOf(pl)
		if r and pl:GetAttribute("Status") == "active" and (r.Position - p).Magnitude < minDist then
			return false
		end
	end
	return true
end

-- Point au sol devant le joueur, à la bonne distance, qu'il voit sans obstacle.
local function viewSpot(player: Player, s: PState, floor: number, range: { number }, ideal: number, minDot: number?): Vector3?
	local r = rootOf(player)
	if not r then
		return nil
	end
	local look = lookOf(player, s)
	local best, bestScore = nil, -math.huge
	for _, g in Monster.groundSpots(floor) do
		local d = flat(g - r.Position)
		local dist = d.Magnitude
		if dist >= range[1] and dist <= range[2] and math.abs(g.Y - (r.Position.Y - 3)) < 6 then
			local dot = d.Unit:Dot(look)
			if dot > (minDot or 0.3) then
				local score = dot * 2 - math.abs(dist - ideal) / 15
				if score > bestScore and Monster.seenBy(player, g) then
					best, bestScore = g, score
				end
			end
		end
	end
	return best
end

-- Coupure de courant chez le joueur et chez ceux qui verraient le point.
local function blackout(player: Player, at: Vector3)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Status") == "active" and (p == player or Monster.seenBy(p, at)) then
			Sfx.event(p, { type = "groomBlackout", duration = 0.55 })
		end
	end
end

---------------------------------------------------------------------------
-- Scènes
---------------------------------------------------------------------------

local function endScene(sc: Scene)
	if scene ~= sc then
		return
	end
	scene = nil
	if sc.kind == "intro" then
		Monster.setHarmless(false)
	end
	if Monster.isActive() and Monster.isDirected() then
		if not Monster.isAwake() and Monster.seenByAnyone() then
			-- Encore visible après le délai : il disparaît dans une coupure
			local f = Monster.feetPosition()
			if f then
				blackout(sc.player, f)
			end
		end
		Monster.vanish()
		Monster.release()
	elseif not Monster.isAwake() and Monster.isActive() and Monster.isCalm() then
		Monster.vanish()
	end
	nextActionAt = os.clock() + rng:NextNumber(G.ActionGap[1], G.ActionGap[2])
	emit("sceneEnd", sc.player, sc.kind)
end

-- Fin de la scène : il attend immobile (dos tourné) d'être hors de vue avant de disparaître.
local function gone(sc: Scene)
	if scene ~= sc then
		return
	end
	sc.phase = "gone"
	sc.goneAt = os.clock()
	if Monster.isAwake() then
		endScene(sc)
		return
	end
	Monster.hold("Listen", 8, {})
end

local function leave(sc: Scene, success: boolean)
	if scene ~= sc or (sc.phase ~= "show" and sc.phase ~= "approach") then
		return
	end
	sc.phase = "leave"
	local s = states[sc.player]
	if sc.kind == "intro" and not success and s and not s.introDone then
		s.introTries += 1
		emit("introMissed", sc.player, s.introTries)
		if s.introTries >= G.IntroTriesF1 then
			s.introDone = true -- plus de tentative au 1er étage
			s.softPending = true
		else
			s.introNextAt = os.clock() + G.IntroRetry[math.min(s.introTries, #G.IntroRetry)]
		end
	end
	local floor = Monster.floor() or 1
	-- Point caché où s'éloigner ; certains sont dans des zones fermées : on en essaie plusieurs.
	local tries = 0
	local function go()
		tries += 1
		local exit = if tries <= 5 then Monster.hiddenSpot(floor, 18, 70) else nil
		if not exit or scene ~= sc then
			gone(sc)
			return
		end
		Monster.pass(exit, {
			speed = T.WanderSpeed * 0.85,
			timeout = 16,
			after = function()
				gone(sc)
			end,
			fail = go,
		})
	end
	go()
end

local function show(sc: Scene, duration: number, faceAway: boolean)
	if scene ~= sc then
		return
	end
	sc.phase = "show"
	Monster.hold(if faceAway then "Listen" else "Stare", duration, {
		watch = sc.player,
		faceAway = faceAway,
		after = function()
			leave(sc, sc.noticed)
		end,
	})
end

local function onNoticed(player: Player)
	local s = states[player]
	if s then
		manifested(s, "seen")
	end
	local sc = scene
	if not sc then
		return
	end
	if sc.kind == "intro" and s and not s.introDone then
		-- tout joueur du 1er étage qui l'a vu pendant l'apparition a eu son introduction
		s.introDone = true
		Sfx.event(player, { type = "cameo" })
		emit("introSeen", player, os.clock() - sc.startedAt)
	end
	if s and s.softPending then
		s.softPending = false
		emit("introSeen", player, os.clock() - sc.startedAt)
	end
	if sc.player == player and not sc.noticed then
		sc.noticed = true
		if sc.phase == "show" then
			-- remarqué : il le fixe encore un peu, puis s'en va
			Monster.hold("Stare", G.IntroStare, {
				watch = player,
				after = function()
					leave(sc, true)
				end,
			})
		end
	end
end

-- Première apparition : coupure, il est là, il fixe le joueur (étage 1, sans danger).
local function startIntro(player: Player, s: PState): boolean
	if Monster.isActive() and Monster.seenByAnyone() then
		return false
	end
	local v = viewSpot(player, s, 1, G.IntroDistance, 26) or viewSpot(player, s, 1, { 11, G.IntroDistance[2] }, 18, 0.55)
	local r = rootOf(player)
	if not v or not r then
		s.introNextAt = os.clock() + 3 -- personne en vue : on réessaie bientôt
		return false
	end
	local sc: Scene = { kind = "intro", player = player, phase = "approach", startedAt = os.clock(), noticed = false }
	scene = sc
	Monster.setHarmless(true)
	blackout(player, v)
	emit("introStart", player, s.introTries + 1)
	task.delay(0.22, function()
		if scene ~= sc then
			return
		end
		local pr = rootOf(player)
		Monster.placeAt(v, yawFacing(v, if pr then pr.Position else r.Position))
		show(sc, G.IntroNoticeWait, false)
		task.delay(1.2, function()
			if scene == sc and sc.phase == "show" then
				Monster.ring("single")
			end
		end)
	end)
	return true
end

-- Apparition sans coupure : il sort d'un endroit caché, entre dans le champ de vision du joueur,
-- s'arrête (le fixe ou lui tourne le dos), puis repart se cacher.
local function startSight(player: Player, s: PState, kind: string): (boolean, string?)
	if Monster.isActive() and Monster.seenByAnyone() then
		return false, "Groom visible" -- on ne le fait pas disparaître sous les yeux de quelqu'un
	end
	local floor = floorOf(player)
	-- Devant lui au loin, sinon plus près, sinon sur le côté (il le découvrira en se retournant)
	local v = viewSpot(player, s, floor, { 20, 45 }, 30)
		or viewSpot(player, s, floor, { 12, 24 }, 18, 0.2)
		or viewSpot(player, s, floor, { 12, 40 }, 20, -0.3)
	if not v then
		return false, "aucun point en vue"
	end
	local spots = Monster.groundSpots(floor)
	local entry: Vector3? = nil
	local start = rng:NextInteger(1, math.max(1, #spots))
	for i = 0, #spots - 1 do
		local g = spots[(start + i - 1) % #spots + 1]
		local dv = (g - v).Magnitude
		if dv >= 6 and dv <= 24 and math.abs(g.Y - v.Y) < 3 and farFromAll(g, G.RepositionMin - 1) and not Monster.seenByAnyone(g) then
			entry = g
			break
		end
	end
	if not entry then
		return false, "aucune entrée cachée"
	end
	local sc: Scene = { kind = kind, player = player, phase = "approach", startedAt = os.clock(), noticed = false }
	scene = sc
	emit("sightStart", player, kind)
	Monster.placeAt(entry, yawFacing(entry, v))
	local faceAway = kind ~= "soft" and rng:NextNumber() < 0.35
	Monster.pass(v, {
		speed = T.WanderSpeed * 0.9,
		timeout = 12,
		after = function()
			show(sc, if faceAway then 3.2 else 2.6, faceAway)
		end,
		fail = function()
			-- entrée sans chemin : il disparaît sans s'être montré (il n'a pas encore été vu)
			if scene == sc then
				scene = nil
				Monster.vanish()
				Monster.release()
				nextActionAt = os.clock() + 3
			end
		end,
	})
	return true
end

-- Présence sonore : il arrive d'un endroit caché et s'approche du joueur sans se montrer
-- (on entend ses pas mouillés), s'arrête derrière le mur, écoute, sonne parfois, puis repart.
local function startSound(player: Player, s: PState): (boolean, string?)
	if Monster.isActive() and Monster.seenByAnyone() then
		return false, "Groom visible"
	end
	local r = rootOf(player)
	if not r then
		return false, "joueur absent"
	end
	local floor = floorOf(player)
	local from = Monster.hiddenSpot(floor, G.RepositionMin, G.RepositionMax)
	if not from or not farFromAll(from, G.RepositionMin - 1) then
		return false, "aucune cachette"
	end
	-- Arrivée : 13 à 24 studs du joueur, de préférence hors de sa vue, pas trop loin du départ
	local target, best = nil, math.huge
	for _, g in Monster.groundSpots(floor) do
		local d = (g - r.Position).Magnitude
		if d >= 13 and d <= 24 and math.abs(g.Y - (r.Position.Y - 3)) < 6 then
			local score = (g - from).Magnitude + rng:NextNumber(0, 8)
			if score < best then
				if Monster.seenBy(player, g) then
					score += 25
				end
				if score < best then
					target, best = g, score
				end
			end
		end
	end
	if not target then
		return false, "aucun point d'approche"
	end
	local sc: Scene = { kind = "sound", player = player, phase = "approach", startedAt = os.clock(), noticed = false }
	scene = sc
	emit("soundStart", player)
	Monster.placeAt(from, yawFacing(from, target))
	Monster.pass(target, {
		speed = T.WanderSpeed * 0.8,
		timeout = 18,
		after = function()
			if scene ~= sc then
				return
			end
			sc.phase = "show"
			Monster.hold("Listen", rng:NextNumber(3, 4.5), {
				watch = player,
				after = function()
					leave(sc, true)
				end,
			})
			if rng:NextNumber() < 0.5 then
				task.delay(1.2, function()
					if scene == sc and sc.phase == "show" then
						Monster.ring("single")
					end
				end)
			end
		end,
		fail = function()
			if scene == sc then
				scene = nil
				Monster.vanish()
				Monster.release()
				nextActionAt = os.clock() + 3
			end
		end,
	})
	return true
end

-- Ce que chaque joueur perçoit du Groom, mesuré côté serveur à chaque tick :
-- présent (même étage), visible en théorie (ligne de vue), entendu (pas ou souffle).
local function senseTick(now: number)
	local feet = Monster.feetPosition()
	local moving = Monster.getState() ~= "Stare" and Monster.getState() ~= "Listen" and Monster.getState() ~= "Guard"
	for p, s in states do
		local r = rootOf(p)
		if not r or p:GetAttribute("Status") ~= "active" then
			s.hearing = false
			continue
		end
		local f = floorOf(p)
		if f ~= s.quietFloor then
			rollQuiet(s, f)
		end
		local present = feet ~= nil and math.abs((feet :: Vector3).Y - (r.Position.Y - 3)) < 8
		local dist = if feet then (r.Position - feet).Magnitude else math.huge
		if present then
			emit("present", p, G.DirectorTick)
			if Monster.seenBy(p, feet :: Vector3) then
				emit("potential", p, G.DirectorTick)
			end
		end
		local hearing = present and (dist <= 18 or (moving and dist <= G.SoundHeard))
		if hearing then
			manifested(s, "heard")
			if not s.hearing then
				emit("heard", p, "pas")
			end
		end
		s.hearing = hearing
	end
end

-- Le Groom est-il au contact d'un joueur (on ne l'enlève pas à quelqu'un qui le sent tout près) ?
local function inContact(): boolean
	local feet = Monster.feetPosition()
	if not feet then
		return false
	end
	for p in states do
		local r = rootOf(p)
		if r and p:GetAttribute("Status") == "active" and (r.Position - feet).Magnitude < 22 then
			return true
		end
	end
	return false
end

-- Lot E : le joueur resté le plus longtemps sans manifestation (par rapport à ce que son étage
-- tolère) reçoit une apparition ou une présence sonore. Un seul Groom : chacun son tour.
local function presence(now: number)
	if now < nextActionAt or not Monster.isCalm() then
		return
	end
	local best, bestRatio = nil, 1
	for p, s in states do
		local f = floorOf(p)
		if G.Floors[f] and active(p) and s.introDone and not s.softPending then
			local ratio = (now - lastManifest(s)) / s.quietMax
			if ratio >= bestRatio then
				best, bestRatio = p, ratio
			end
		end
	end
	if not best then
		return
	end
	if Monster.isActive() and inContact() then
		nextActionAt = now + 4
		return
	end
	local s = states[best]
	local def = G.Floors[floorOf(best)]
	local ok, why = false, nil
	if rng:NextNumber() < def.sight then
		ok, why = startSight(best, s, "sight")
	end
	if not ok then
		ok, why = startSound(best, s)
	end
	if not ok then
		nextActionAt = now + 5
		emit("directorSkip", best, why)
	end
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

function Director.init()
	Net.get(Net.Names.GroomSight).OnServerEvent:Connect(function(player: Player, data: any)
		if type(data) ~= "table" then
			return
		end
		local s = states[player]
		if not s then
			return
		end
		local now = os.clock()
		if now - s.msgAt > 1 then
			s.msgAt = now
			s.msgCount = 0
		end
		s.msgCount += 1
		if s.msgCount > 8 then
			return -- limite de débit
		end
		local kind = data.kind
		if kind == "look" then
			if typeof(data.look) == "Vector3" then
				s.look = data.look
			end
			return
		end
		-- Vérification grossière : le Groom est dans l'hôtel, pas trop loin du joueur
		local f = Monster.feetPosition()
		local r = rootOf(player)
		if not f or not r or (r.Position - f).Magnitude > G.SeenMaxDistance + 15 then
			if kind == "lost" then
				s.onScreen = false
				emit("lost", player, tonumber(data.seconds))
			end
			return
		end
		if kind == "screen" then
			s.onScreen = true
			emit("screen", player)
		elseif kind == "noticed" then
			emit("noticed", player)
			onNoticed(player)
		elseif kind == "lost" then
			s.onScreen = false
			emit("lost", player, tonumber(data.seconds))
		end
	end)
	-- Signaux du Groom (poursuites, captures, sonnette) : manifestations et statistiques
	Monster.setHooks({
		chaseStart = function(player: Player)
			local s = states[player]
			if s then
				manifested(s, "chase")
			end
			emit("chaseStart", player, floorOf(player))
		end,
		chaseEnd = function(player: Player, duration: number, minDist: number, caught: boolean)
			local s = states[player]
			if s then
				manifested(s, "chase")
			end
			emit("chaseEnd", player, { duration = duration, minDist = minDist, caught = caught, floor = floorOf(player) })
		end,
		grab = function(player: Player)
			emit("grab", player, floorOf(player))
		end,
		sniff = function(player: Player)
			emit("sniff", player, floorOf(player))
		end,
		ring = function(pos: Vector3, kind: string)
			for p, s in states do
				local r = rootOf(p)
				if r and p:GetAttribute("Status") == "active" and math.abs(r.Position.Y - 3 - pos.Y) < 20 and (r.Position - pos).Magnitude <= G.BellHeard then
					manifested(s, "heard")
					emit("heard", p, "sonnette")
				end
			end
		end,
	})
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		local sc = scene
		if sc and sc.player == player then
			endScene(sc)
		end
	end)
end

function Director.listen(fn: Listener)
	table.insert(listeners, fn)
end

function Director.setEnabled(on: boolean)
	enabled = on
	if not on and scene then
		endScene(scene :: Scene)
	end
end

-- Montée des eaux : la partie commence.
function Director.begin()
	running = true
	scene = nil
	table.clear(states)
	local now = os.clock()
	introAt = now + G.IntroDelay
	nextActionAt = now + G.IntroDelay + 25
end

function Director.stop()
	running = false
	scene = nil
	table.clear(states)
	Monster.setHarmless(false)
	introAt = math.huge
end

function Director.state(player: Player): PState?
	return states[player]
end

function Director.step(_dt: number)
	if not running then
		return
	end
	local now = os.clock()
	if now < tickAt then
		return
	end
	tickAt = now + G.DirectorTick
	for _, p in Players:GetPlayers() do
		if not states[p] and p:GetAttribute("Status") == "active" then
			states[p] = newState()
		end
	end
	senseTick(now)
	if not enabled then
		return
	end

	-- Scène en cours : la surveiller
	local sc = scene
	if sc then
		local st = Monster.getState()
		if not Monster.isActive() then
			scene = nil
			Monster.setHarmless(false)
		elseif not Monster.isDirected() and (st == "Chase" or st == "Grab" or st == "Investigate" or st == "Search") then
			endScene(sc) -- un vrai bruit, ou un joueur trop proche, a pris le dessus
		elseif sc.phase == "gone" then
			if not Monster.seenByAnyone() or now - (sc.goneAt or now) > 6 then
				endScene(sc)
			end
		elseif now - sc.startedAt > 40 then
			endScene(sc) -- garde-fou
		end
		return
	end

	-- Première apparition : étage 1, Groom libre et hors de vue de tous
	if now >= introAt and Monster.isCalm() then
		for p, s in states do
			if not s.introDone and active(p) and floorOf(p) == 1 and now >= s.introNextAt then
				if startIntro(p, s) then
					return
				end
			end
		end
	end

	-- Version douce au 2e étage pour qui l'a raté au 1er (ou monté trop vite pour le voir)
	if Monster.isCalm() then
		for p, s in states do
			local f = floorOf(p)
			if active(p) and f >= 2 and f <= 5 and (s.softPending or not s.introDone) then
				s.introDone = true
				s.softPending = true
				if startSight(p, s, "soft") then
					return
				end
				-- pas de point de vue ici : au bout de 15 s, la présence ordinaire prend le relais
				s.softFails += 1
				if s.softFails > 30 then
					s.softPending = false
				end
			end
		end
	end

	presence(now)
end

-- Débogage : rejouer la première apparition pour ce joueur
function Director.debugIntro(player: Player)
	local s = states[player] or newState()
	states[player] = s
	s.introDone = false
	s.introNextAt = 0
	running = true
	introAt = 0
	if scene then
		endScene(scene :: Scene)
	end
	return startIntro(player, s)
end

function Director.debugSight(player: Player)
	local s = states[player] or newState()
	states[player] = s
	running = true
	if scene then
		endScene(scene :: Scene)
	end
	return startSight(player, s, "sight")
end

-- Débogage : ce joueur est « en retard » de manifestation, le directeur agit au prochain tick
function Director.debugOverdue(player: Player)
	local s = states[player]
	if not s then
		return false
	end
	s.introDone = true
	s.softPending = false
	s.joinedAt, s.lastSeen, s.lastHeard, s.lastChase = 0, 0, 0, 0
	nextActionAt = 0
	return true
end

function Director.debugSound(player: Player)
	local s = states[player] or newState()
	states[player] = s
	running = true
	if scene then
		endScene(scene :: Scene)
	end
	return startSound(player, s)
end

function Director.debugState(): { [string]: any }
	local out: { [string]: any } = { running = running, scene = nil, players = {} }
	local sc = scene
	if sc then
		out.scene = { kind = sc.kind, player = sc.player.Name, phase = sc.phase, noticed = sc.noticed, age = os.clock() - sc.startedAt }
	end
	for p, s in states do
		out.players[p.Name] = {
			introDone = s.introDone,
			tries = s.introTries,
			soft = s.softPending,
			onScreen = s.onScreen,
			quiet = math.floor(os.clock() - lastManifest(s)),
			quietMax = math.floor(s.quietMax),
		}
	end
	return out
end

return Director
