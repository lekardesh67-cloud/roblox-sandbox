--!strict
-- Corps animé du Groom (sprint 04, lot B). Clone le modèle articulé ReplicatedStorage.StudioAssets.Groom
-- (16 os ancrés, pièces soudées) et calcule chaque image la position des os :
--   - jambes et bras en cinématique inverse à deux segments (pieds posés, pas de glisse) ;
--   - marche boiteuse calée sur la distance parcourue (rythme irrégulier, pied droit qui traîne) ;
--   - tête qui précède le corps dans les virages, tics brusques, tête penchée pour écouter ;
--   - postures par état : attente mains jointes sur la sonnette, inspection, reniflement,
--     poursuite bras tendus, saisie, rejet (se protège de la lumière), garde, mise en scène ;
--   - retour au calme : il rajuste son calot puis tire sur sa veste ;
--   - il se baisse sous les portes (9 studs) grâce à un rayon vers le haut.
-- Aucune dépendance au réseau : update() reçoit l'état, ce qui permet de tester les poses en mode Édition.

local GroomRig = {}
GroomRig.__index = GroomRig

export type Input = {
	cf: CFrame, -- pieds au sol, regard vers -Z (repère de la pièce serveur abaissée)
	state: string,
	speed: number,
	now: number,
	lookAt: Vector3?, -- point à regarder (joueur poursuivi ou observé)
	ring: boolean?, -- il agite la sonnette (front montant)
	noDuck: boolean?,
}

local TAU = math.pi * 2

-- Poses : cibles des paramètres lissés, par état.
-- lean : buste penché (rad) ; drop : bassin abaissé (studs) ; hp/hr : tangage/roulis de tête ;
-- clasp/reach/grab/shield : poids des cibles de mains ; breath : amplitude de la respiration ;
-- still : immobilité (supprime balancements et tics doux) ; sweep : la tête balaie.
type Pose = { [string]: number }
local BASE: Pose = { lean = 0.07, drop = 0, hp = 0.12, hr = 0.08, clasp = 1, reach = 0, grab = 0, shield = 0, breath = 1, still = 0, sweep = 0, bell = 0 }
local POSES: { [string]: Pose } = {
	Idle = {},
	Walk = { lean = 0.12, hp = 0.1, hr = 0.05 },
	Investigate = { lean = 0.22, hp = 0.22, hr = 0.02 },
	Inspect = { lean = 0.3, drop = 0.35, hp = 0.3, hr = 0.15, clasp = 0.8, sweep = 1 },
	Listen = { lean = 0.08, hp = 0.02, hr = 0.46, breath = 0.15, still = 1 },
	Stare = { lean = 0.03, hp = 0.04, hr = 0.42, breath = 0.1, still = 1 },
	Sniff = { lean = 0.45, drop = 0.55, hp = 0.42, hr = 0.12, clasp = 0.35, reach = 0.3, breath = 0.6, sweep = 0.6 },
	Chase = { lean = 0.4, drop = 0.15, hp = -0.12, hr = 0, clasp = 0, reach = 1, breath = 0.3 },
	Grab = { lean = 0.3, drop = 0.3, hp = 0.05, hr = 0, clasp = 0, reach = 0, grab = 1, breath = 0.2 },
	Repelled = { lean = -0.22, drop = 0.2, hp = -0.25, hr = -0.2, clasp = 0, shield = 1, breath = 0.4 },
	Guard = { lean = 0.06, hp = 0.18, hr = 0.22, breath = 0.3, still = 0.6, sweep = 0.5 },
}
-- Vitesse de lissage de chaque paramètre (par seconde) ; la tête se penche lentement en observation.
local RATES: { [string]: number } = { lean = 4, drop = 4, hp = 5, hr = 3, clasp = 5, reach = 6, grab = 8, shield = 8, breath = 2, still = 3, sweep = 2, bell = 6 }

local function stateToPose(state: string, speed: number): string
	if state == "Wander" or state == "Cameo" or state == "Pass" then
		return if speed > 0.6 then "Walk" else "Idle"
	elseif state == "Investigate" then
		return if speed > 0.6 then "Investigate" else "Inspect"
	elseif state == "Search" then
		return "Inspect"
	elseif POSES[state] then
		return state
	end
	return "Idle"
end

local function approach(cur: number, target: number, rate: number, dt: number): number
	return cur + (target - cur) * (1 - math.exp(-rate * dt))
end

local function angleDiff(a: number, b: number): number
	return (a - b + math.pi) % TAU - math.pi
end

local function smoothstep(t: number): number
	return t * t * (3 - 2 * t)
end

-- Cinématique inverse à deux segments. Renvoie les repères monde du segment haut, du segment bas
-- et le point atteint. pole : direction du coude ou du genou. side : axe de référence (évite les torsions).
local function solve2(s: Vector3, target: Vector3, a: number, b: number, pole: Vector3, side: Vector3): (CFrame, CFrame, Vector3)
	local delta = target - s
	local dist = delta.Magnitude
	local dir = if dist > 1e-4 then delta / dist else Vector3.new(0, -1, 0)
	local d = math.clamp(dist, math.abs(a - b) + 0.05, a + b - 0.002)
	local n = pole - dir * pole:Dot(dir)
	if n.Magnitude < 1e-3 then
		n = side:Cross(dir)
	end
	n = n.Unit
	local cosA = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local sinA = math.sqrt(1 - cosA * cosA)
	local elbow = s + dir * (a * cosA) + n * (a * sinA)
	local hand = s + dir * d
	local h = dir:Cross(n).Unit
	if h:Dot(side) < 0 then
		h = -h
	end
	local yU = (s - elbow).Unit
	local yL = (elbow - hand).Unit
	local upper = CFrame.fromMatrix(s, h, yU, h:Cross(yU))
	local lower = CFrame.fromMatrix(elbow, h, yL, h:Cross(yL))
	return upper, lower, hand
end

local function rotOnly(cf: CFrame): CFrame
	return cf - cf.Position
end

---------------------------------------------------------------------------

function GroomRig.new(template: Model, parent: Instance)
	local model = template:Clone()
	model.Name = "GroomBody"
	local bind: { [string]: Vector3 } = {}
	local bones: { [string]: BasePart } = {}
	for _, seg in model:GetChildren() do
		local bone = seg:FindFirstChild("Bone")
		if bone and bone:IsA("BasePart") then
			bones[seg.Name] = bone
			bind[seg.Name] = bone.Position
		end
	end
	local self = setmetatable({}, GroomRig) :: any
	self.model = model
	self.bones = bones
	self.order = {
		"Pelvis", "Chest", "Neck", "Head",
		"UpperArm_R", "LowerArm_R", "Hand_R", "UpperArm_L", "LowerArm_L", "Hand_L",
		"Thigh_R", "Shin_R", "Foot_R", "Thigh_L", "Shin_L", "Foot_L",
	}
	self.parts = {}
	for i, name in self.order do
		self.parts[i] = bones[name]
	end
	self.cframes = table.create(#self.order, CFrame.identity)
	-- Mesures du squelette (repère de liaison)
	self.pelvisY = bind.Pelvis.Y
	self.chestOff = bind.Chest - bind.Pelvis
	self.neckOff = bind.Neck - bind.Chest
	self.headOff = bind.Head - bind.Neck
	self.shoulder = { R = bind.UpperArm_R - bind.Chest, L = bind.UpperArm_L - bind.Chest }
	self.armA = (bind.LowerArm_R - bind.UpperArm_R).Magnitude
	self.armB = (bind.Hand_R - bind.LowerArm_R).Magnitude
	self.hip = { R = bind.Thigh_R - bind.Pelvis, L = bind.Thigh_L - bind.Pelvis }
	self.legA = (bind.Shin_R - bind.Thigh_R).Magnitude
	self.legB = (bind.Foot_R - bind.Shin_R).Magnitude
	self.ankleY = bind.Foot_R.Y
	self.footX = bind.Foot_R.X
	-- État de l'animation
	self.p = table.clone(BASE)
	self.pos = nil :: Vector3?
	self.bodyYaw = 0
	self.headYaw = 0
	self.cycle = 0
	self.amp = 0
	self.stepLen = 3
	self.lastU = { R = 0, L = 0 }
	self.twitch = Vector3.zero
	self.twitchUntil = 0
	self.nextTwitch = 0
	self.lastState = "Idle"
	self.composeUntil = 0
	self.ringUntil = 0
	self.duck = 0
	self.nextDuckRay = 0
	self.duckTarget = 0
	self.onStep = nil :: ((side: string, pos: Vector3, strength: number) -> ())?
	self.rayParams = RaycastParams.new()
	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.rayParams.FilterDescendantsInstances = { model }
	self.rayParams.IgnoreWater = true
	model.Parent = parent
	return self
end

function GroomRig:destroy()
	self.model:Destroy()
end

function GroomRig:headPart(): BasePart
	return self.bones.Head
end

function GroomRig:headPosition(): Vector3
	return self.bones.Head.Position + Vector3.new(0, 0.9, 0)
end

-- Ajoute des personnages et pièces à ignorer pour le rayon « porte basse ».
function GroomRig:setIgnore(list: { Instance })
	local all: { Instance } = { self.model }
	for _, inst in list do
		table.insert(all, inst)
	end
	self.rayParams.FilterDescendantsInstances = all
end

function GroomRig:update(dt: number, input: Input)
	dt = math.clamp(dt, 0, 0.1)
	local now = input.now
	local target = input.cf
	local _, rootYaw, _ = target:ToEulerAnglesYXZ()

	-- Position lissée et distance parcourue (le serveur envoie par à-coups)
	local prev = self.pos
	local pos: Vector3
	if not prev or (prev - target.Position).Magnitude > 20 then
		pos = target.Position
		self.bodyYaw = rootYaw
		self.headYaw = rootYaw
		prev = pos
	else
		pos = prev:Lerp(target.Position, 1 - math.exp(-12 * dt))
	end
	self.pos = pos
	local moved = Vector3.new(pos.X - prev.X, 0, pos.Z - prev.Z).Magnitude

	-- Pose cible
	local poseName = stateToPose(input.state, input.speed)
	if (self.lastState == "Chase" or self.lastState == "Grab" or self.lastState == "Repelled")
		and (poseName == "Idle" or poseName == "Walk")
	then
		self.composeUntil = now + 1.7 -- retour au calme : il se rajuste
	end
	self.lastState = poseName
	if input.ring then
		self.ringUntil = now + 0.9
	end
	local pose = POSES[poseName]
	local p = self.p
	for k, base in BASE do
		local want = pose[k]
		if want == nil then
			want = base
		end
		if k == "bell" then
			want = if now < self.ringUntil then 1 else 0
		end
		local rate = RATES[k] or 4
		if k == "hr" and (poseName == "Stare" or poseName == "Listen") then
			rate = 0.7 -- la tête se penche lentement, comme s'il écoutait le joueur
		end
		p[k] = approach(p[k], want, rate, dt)
	end
	local composing = now < self.composeUntil
	local composeT = if composing then 1 - (self.composeUntil - now) / 1.7 else 1

	-- Corps et tête : le corps suit l'orientation serveur lentement, la tête la précède.
	self.bodyYaw += angleDiff(rootYaw, self.bodyYaw) * (1 - math.exp(-4.5 * dt))
	local headGoal = rootYaw
	local lookPitch = 0
	if input.lookAt then
		local head = pos + Vector3.new(0, 8.6, 0)
		local to = input.lookAt - head
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude > 0.5 then
			headGoal = math.atan2(-flat.X, -flat.Z)
			lookPitch = math.clamp(math.atan2(-to.Y, flat.Magnitude), -0.6, 0.7)
		end
	end
	local rel = math.clamp(angleDiff(headGoal, self.bodyYaw), -1.25, 1.25)
	self.headYaw += angleDiff(self.bodyYaw + rel, self.headYaw) * (1 - math.exp(-10 * dt))
	local headRel = angleDiff(self.headYaw, self.bodyYaw)

	-- Tics : la tête se fige d'un coup dans une autre position (moins en immobilité)
	if now >= self.nextTwitch then
		local calm = 1 - p.still
		local searching = p.sweep > 0.3
		self.nextTwitch = now + (if searching then 0.6 else 2.2) + math.random() * (if searching then 1.2 else 4)
		if math.random() < 0.35 + 0.6 * calm then
			self.twitch = Vector3.new((math.random() - 0.5) * 0.35, (math.random() - 0.5) * (if searching then 1.1 else 0.5), (math.random() - 0.5) * 0.5)
			self.twitchUntil = now + 0.25 + math.random() * 0.9
		end
	end
	local tw = if now < self.twitchUntil then self.twitch else Vector3.zero
	local sweep = math.sin(now * 0.9) * 0.85 * p.sweep

	-- Marche : cycle avancé par la distance (pas de glisse), amplitude selon la vitesse
	local spd = input.speed
	local chaseK = math.clamp((spd - 9) / 9, 0, 1)
	local stepLen = 2.9 + 2.3 * chaseK
	self.stepLen = approach(self.stepLen, stepLen, 3, dt)
	local cycleLen = self.stepLen * 2
	self.cycle = (self.cycle + moved / cycleLen) % 1
	self.amp = approach(self.amp, math.clamp(spd / 5, 0, 1), 5, dt)
	local amp = self.amp
	local f = 0.56 - 0.1 * chaseK -- part d'appui
	local stride = f * cycleLen

	-- Il se baisse sous les portes basses (rayon vers le haut, devant lui)
	if not input.noDuck and now >= self.nextDuckRay then
		self.nextDuckRay = now + 0.1
		local fwd = CFrame.Angles(0, self.bodyYaw, 0).LookVector
		local origin = pos + Vector3.new(0, 6, 0) + fwd * 1.2
		local hit = workspace:Raycast(origin, Vector3.new(0, 4.5, 0), self.rayParams)
		local clearance = if hit then 6 + hit.Distance else 99
		self.duckTarget = math.clamp(10.1 - clearance, 0, 2.2)
	end
	self.duck = approach(self.duck, self.duckTarget, 6, dt)

	-- Pieds : appui linéaire (le pied reste posé), envol en arc ; rythme boiteux
	local feetCF = CFrame.new(pos) * CFrame.Angles(0, self.bodyYaw, 0)
	local footTargets: { [string]: Vector3 } = {}
	local stanceZ = 0
	for _, side in { "R", "L" } do
		local sx = if side == "R" then 1 else -1
		local u = (self.cycle + (if side == "R" then 0 else 0.56)) % 1
		local z, lift = 0, 0
		if u < f then
			z = stride * (u / f - 0.5)
			stanceZ = math.max(stanceZ, math.abs(z))
		else
			local t = (u - f) / (1 - f)
			z = stride * (0.5 - smoothstep(t))
			lift = math.sin(math.pi * t) * (0.55 + 0.5 * chaseK) * (if side == "R" then 0.55 else 1) -- le droit traîne
		end
		-- Pas : au début de l'appui (talon posé)
		local last = self.lastU[side]
		if amp > 0.25 and u < last and self.onStep then
			local footPos = feetCF:PointToWorldSpace(Vector3.new(self.footX * sx, 0, z * amp))
			self.onStep(side, footPos, amp * (0.6 + 0.6 * chaseK))
		end
		self.lastU[side] = u
		footTargets[side] = Vector3.new(self.footX * sx, self.ankleY + lift * amp, z * amp)
	end

	-- Bassin : descend pour que le pied d'appui touche le sol, plus l'accroupi et la porte basse
	local legLen = (self.legA + self.legB) * 0.995
	local hipH = self.pelvisY + self.hip.R.Y - self.ankleY
	local zs = stanceZ * amp
	local reachDrop = hipH - math.sqrt(math.max(0, legLen * legLen - zs * zs))
	reachDrop = math.max(0, reachDrop) + 0.04
	local still = p.still
	local breathe = math.sin(now * TAU / 4.3) * p.breath
	local sway = math.sin(self.cycle * TAU) * 0.07 * amp * (1 - still)
	local pelvisDrop = reachDrop + p.drop + self.duck * 0.45
	local pelvis = feetCF * CFrame.new(sway, self.pelvisY - pelvisDrop, 0) * CFrame.Angles(0, math.sin(self.cycle * TAU) * 0.08 * amp, sway * 0.8)

	-- Buste : penché, respiration, réaction à la sonnette, geste de remise en ordre
	local composeLean = if composing then math.sin(composeT * math.pi) * -0.1 else 0
	local lean = p.lean + self.duck * 0.3 + composeLean + breathe * 0.018
	-- (rotation X négative = vers l'avant pour une chaîne qui monte)
	local chest = pelvis * CFrame.new(self.chestOff) * CFrame.Angles(-lean, headRel * 0.15, 0)

	-- Tête : cou (40 %) puis tête (60 %), regard, tics, tête penchée, baisse sous les portes
	local hp = p.hp + lookPitch * 0.8 + self.duck * 0.15 - (if composing then 0.12 * math.sin(composeT * math.pi) else 0)
	local yawTotal = headRel - headRel * 0.15 + sweep + tw.Y
	local roll = p.hr * (if headRel < -0.2 then -1 else 1) + tw.Z
	local neck = chest * CFrame.new(self.neckOff) * CFrame.fromEulerAnglesYXZ(-(hp * 0.4 + breathe * 0.01), yawTotal * 0.4, roll * 0.3)
	local head = neck * CFrame.new(self.headOff) * CFrame.fromEulerAnglesYXZ(-(hp * 0.6 + tw.X), yawTotal * 0.6, roll * 0.7)

	-- Bras : cibles exprimées dans le repère du buste, mélangées par poids
	local chestRot = rotOnly(chest)
	local wobble = math.sin(now * 9) * 0.12
	local hands: { [string]: Vector3 } = {}
	for _, side in { "R", "L" } do
		local sx = if side == "R" then 1 else -1
		local acc = Vector3.zero
		local w = 0
		local function add(v: Vector3, weight: number)
			if weight > 0.001 then
				acc += v * weight
				w += weight
			end
		end
		-- mains jointes devant lui (sonnette tenue dans la main droite)
		local claspV = Vector3.new(0.1 * sx, -0.72 + breathe * 0.02, -0.88)
		if side == "R" and p.bell > 0.01 then
			-- il lève la sonnette et l'agite
			claspV = claspV:Lerp(Vector3.new(0.35, 0.55 + math.sin(now * 28) * 0.12, -1.0), p.bell)
		end
		add(claspV, p.clasp * (1 - (if composing then math.sin(composeT * math.pi) else 0)))
		add(Vector3.new(0.5 * sx, 1.15 + wobble * sx, -2.35), p.reach)
		add(Vector3.new(0.38 * sx, 0.95, -2.55), p.grab)
		add(Vector3.new(0.22 * sx, 2.55, -0.95), p.shield)
		if composing then
			-- la main droite rajuste le calot, puis les deux tirent la veste vers le bas
			local k = math.sin(composeT * math.pi)
			local v = if side == "R" and composeT < 0.5
				then Vector3.new(0.3, 2.85, -0.25)
				else Vector3.new(0.42 * sx, -0.35 - composeT * 0.3, -0.55)
			add(v, k * 1.5)
		end
		if w < 0.01 then
			add(Vector3.new(1.05 * sx, -1.9, 0.1), 1) -- bras ballants
		end
		hands[side] = acc / w
	end

	-- Écriture des os
	local out = self.cframes
	out[1] = pelvis
	out[2] = chest
	out[3] = neck
	out[4] = head
	local reachRot = math.max(p.reach, p.grab)
	for i, side in { "R", "L" } do
		local sx = if side == "R" then 1 else -1
		local s = chest:PointToWorldSpace(self.shoulder[side])
		local t = chest:PointToWorldSpace(hands[side])
		local pole = chest:VectorToWorldSpace(Vector3.new(0.95 * sx, -0.3, 0.3)) -- coudes vers l'extérieur
		local upper, lower, hand = solve2(s, t, self.armA, self.armB, pole, chest.XVector)
		local handRot = chestRot:Lerp(rotOnly(lower), math.clamp(reachRot, 0, 1))
		local base = 4 + (i - 1) * 3
		out[base + 1] = upper
		out[base + 2] = lower
		out[base + 3] = CFrame.new(hand) * handRot
	end
	local bodyRot = rotOnly(feetCF)
	for i, side in { "R", "L" } do
		local hipW = pelvis:PointToWorldSpace(self.hip[side])
		local footW = feetCF:PointToWorldSpace(footTargets[side])
		local pole = feetCF.LookVector + Vector3.new(0, 0.1, 0)
		local thigh, shin, ankle = solve2(hipW, footW, self.legA, self.legB, pole, feetCF.XVector)
		local u = (self.cycle + (if side == "R" then 0 else 0.56)) % 1
		local toe = if u >= f then -math.sin(math.pi * (u - f) / (1 - f)) * 0.35 * amp else 0
		local base = 10 + (i - 1) * 3
		out[base + 1] = thigh
		out[base + 2] = shin
		out[base + 3] = CFrame.new(ankle) * bodyRot * CFrame.Angles(toe, 0, 0)
	end
	workspace:BulkMoveTo(self.parts, out, Enum.BulkMoveMode.FireCFrameChanged)
end

return GroomRig
