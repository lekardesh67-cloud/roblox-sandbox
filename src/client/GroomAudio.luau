--!strict
-- Identité sonore du Groom (sprint 04, lot C), côté client.
--   - Sonnette de réception : sa signature. Un coup quand il se manifeste, deux coups rapides
--     quand il repère quelqu'un. Jamais plus d'un coup toutes les 5 s (sauf détection).
--   - Pas mouillés calés sur l'animation (pied posé), plus lourds en poursuite, rythme boiteux.
--   - Souffle continu, inspiration noyée quand il renifle ou écoute, tissu mouillé quand il
--     se rajuste ou se remet en marche.
--   - Nappe de tension pour le joueur poursuivi.
-- Tous les sons du Groom sont étouffés par les murs et les étages (Audio.occlusion).

local Audio = require(script.Parent:WaitForChild("Audio"))

local GroomAudio = {}

local lastStep = 0
local lastBell = -math.huge
local lastInhale = -math.huge
local lastCloth = -math.huge
local lastState = "Idle"
local stillSince = os.clock()
local chaseLoop: Audio.Loop? = nil
local chaseLevel = 0
local occFreq = 22000
local occGain = 1
local occAt = 0

local CALM = { Wander = true, Pass = true, Cameo = true, Guard = true, Stare = true, Listen = true }

-- Un pas : appelé par le corps animé au moment où le talon se pose.
function GroomAudio.step(_side: string, pos: Vector3, strength: number, state: string)
	local now = os.clock()
	if now - lastStep < 0.14 then
		return
	end
	lastStep = now
	local heavy = state == "Chase" or strength > 0.95
	Audio.playAt(if heavy then "GroomStepHeavy" else "GroomStep", pos, 0.5 + 0.5 * math.min(strength, 1), true)
end

-- Sonnette : double = détection (deux coups rapides).
function GroomAudio.bell(pos: Vector3, double: boolean)
	local now = os.clock()
	if not double and now - lastBell < 5 then
		return
	end
	lastBell = now
	Audio.playAt("GroomBell", pos, 1, true)
	if double then
		task.delay(0.24, function()
			Audio.playAt("GroomBell", pos, 0.85, true)
		end)
	end
end

local function cloth(pos: Vector3, volume: number)
	local now = os.clock()
	if now - lastCloth < 3 then
		return
	end
	lastCloth = now
	Audio.playAt("GroomCloth", pos, volume, true)
end

export type Context = {
	state: string,
	speed: number,
	headPos: Vector3,
	breath: Audio.Loop?,
	targetedMe: boolean,
}

function GroomAudio.update(dt: number, ctx: Context)
	local now = os.clock()
	local state = ctx.state

	-- Changements d'état : inspiration, tissu
	if state ~= lastState then
		if (state == "Sniff" or state == "Listen" or state == "Search" or state == "Investigate") and now - lastInhale > 4 then
			lastInhale = now
			Audio.playAt("GroomInhale", ctx.headPos, 1, true)
		end
		if (lastState == "Chase" or lastState == "Grab" or lastState == "Repelled") and CALM[state] then
			task.delay(0.3, function()
				cloth(ctx.headPos - Vector3.new(0, 3, 0), 1)
			end)
		end
		lastState = state
	end
	-- Il se remet en marche après une longue immobilité : froissement de l'uniforme mouillé
	if ctx.speed < 0.5 then
		if now - stillSince > 60 then
			stillSince = now - 60
		end
	else
		if now - stillSince > 4 then
			cloth(ctx.headPos - Vector3.new(0, 3, 0), 0.6)
		end
		stillSince = now
	end

	-- Souffle : étouffé derrière les murs (mesuré 4 fois par seconde, lissé)
	if now >= occAt then
		occAt = now + 0.25
		occFreq, occGain = Audio.occlusion(ctx.headPos)
	end
	local breath = ctx.breath
	if breath and breath.filter then
		local f = breath.filter.Frequency
		breath.filter.Frequency = math.exp(math.log(f) + (math.log(occFreq) - math.log(f)) * math.min(1, dt * 5))
	end

	-- Nappe de tension : seulement pour le joueur poursuivi
	local want = if ctx.targetedMe and (state == "Chase" or state == "Grab") then 1 else 0
	chaseLevel += (want - chaseLevel) * math.min(1, dt * (if want > chaseLevel then 1.6 else 0.5))
	if chaseLevel > 0.01 and not chaseLoop then
		chaseLoop = Audio.loop("GroomChase")
	end
	if chaseLoop then
		chaseLoop.setVolume(chaseLevel)
		if chaseLevel <= 0.01 and want == 0 then
			chaseLoop.stop()
			chaseLoop = nil
		end
	end
end

-- Gain d'étouffement courant (pour régler le souffle depuis Monster)
function GroomAudio.occlusionGain(): number
	return occGain
end

function GroomAudio.reset()
	if chaseLoop then
		chaseLoop.stop()
		chaseLoop = nil
	end
	chaseLevel = 0
	lastState = "Idle"
end

return GroomAudio
