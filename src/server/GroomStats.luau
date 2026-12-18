--!strict
-- Mesures du Groom par joueur et par partie (sprint 04, lot G).
-- Quatre niveaux de perception, du plus large au plus strict :
--   présent           : le Groom est au même étage (serveur) ;
--   visible en théorie: aucun mur entre lui et le joueur (serveur, ligne de vue) ;
--   à l'écran         : dans le champ de la caméra, sans obstacle (client) ;
--   remarqué          : resté visible et passé près du centre de l'écran (client).
-- Plus : première apparition remarquée, vues distinctes, manifestations sonores, plus long
-- silence, poursuites (étage, durée, issue), captures et quasi-captures.
-- Bilan à la fin de la partie : télémétrie (Groom_Bilan, Groom_Premiere_Vue) et, dans Studio,
-- une ligne [Groom] dans la sortie.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tuning = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tuning"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

local G = Tuning.Groom
local SOUND_GAP = 8 -- secondes entre deux manifestations sonores comptées

local GroomStats = {}

type Chase = { floor: number, duration: number, outcome: string }
export type Stats = {
	startedAt: number,
	firstNoticed: number?, -- secondes depuis le début de la montée des eaux
	firstScreen: number?,
	introTries: number,
	introSeen: boolean,
	sightings: number, -- vues distinctes remarquées
	screens: number, -- entrées à l'écran
	sounds: number, -- manifestations sonores distinctes
	presentTime: number,
	potentialTime: number,
	screenTime: number,
	lastManifest: number,
	longestQuiet: number,
	lastNoticed: number,
	lastSound: number,
	chases: { Chase },
	captures: number,
	nearCaptures: number,
	scenes: { [string]: number },
	skips: number,
	done: boolean,
}

local stats: { [Player]: Stats } = {}
local runStart = 0

local function new(now: number): Stats
	return {
		startedAt = now,
		introTries = 0,
		introSeen = false,
		sightings = 0,
		screens = 0,
		sounds = 0,
		presentTime = 0,
		potentialTime = 0,
		screenTime = 0,
		lastManifest = now,
		longestQuiet = 0,
		lastNoticed = -math.huge,
		lastSound = -math.huge,
		chases = {},
		captures = 0,
		nearCaptures = 0,
		scenes = {},
		skips = 0,
		done = false,
	}
end

local function get(player: Player): Stats?
	local s = stats[player]
	if not s and runStart > 0 and player:GetAttribute("Status") == "active" then
		s = new(os.clock())
		stats[player] = s
	end
	return s
end

local function manifest(s: Stats)
	local now = os.clock()
	s.longestQuiet = math.max(s.longestQuiet, now - s.lastManifest)
	s.lastManifest = now
end

local function onSignal(signal: string, player: Player, value: any?)
	local s = get(player)
	if not s or s.done then
		return
	end
	local now = os.clock()
	if signal == "present" then
		s.presentTime += value or 0
	elseif signal == "potential" then
		s.potentialTime += value or 0
	elseif signal == "screen" then
		s.screens += 1
		if not s.firstScreen then
			s.firstScreen = now - runStart
		end
	elseif signal == "lost" then
		s.screenTime += tonumber(value) or 0
	elseif signal == "noticed" then
		if not s.firstNoticed then
			s.firstNoticed = now - runStart
			Telemetry.event(player, "Groom_Premiere_Vue", math.floor(s.firstNoticed), `essais={s.introTries}`)
		end
		if now - s.lastNoticed > G.DistinctSighting then
			s.sightings += 1
		end
		s.lastNoticed = now
		manifest(s)
	elseif signal == "heard" then
		if now - s.lastSound > SOUND_GAP then
			s.sounds += 1
		end
		s.lastSound = now
		manifest(s)
	elseif signal == "introStart" then
		s.introTries = math.max(s.introTries, tonumber(value) or 1)
	elseif signal == "introSeen" then
		s.introSeen = true
	elseif signal == "chaseStart" then
		manifest(s)
	elseif signal == "chaseEnd" then
		local v = value :: any
		local outcome = if v.caught then "capture" elseif v.minDist < G.NearCapture then "quasi" else "fuite"
		table.insert(s.chases, { floor = v.floor, duration = math.floor(v.duration * 10) / 10, outcome = outcome })
		if outcome == "quasi" then
			s.nearCaptures += 1
		end
		manifest(s)
	elseif signal == "grab" then
		s.captures += 1
	elseif signal == "sniff" then
		-- il a perdu le joueur caché tout près : compté avec la poursuite (issue « quasi »)
		local last = s.chases[#s.chases]
		if last and last.outcome == "fuite" then
			last.outcome = "quasi"
			s.nearCaptures += 1
		end
	elseif signal == "sightStart" or signal == "soundStart" then
		local k = if signal == "soundStart" then "sound" else tostring(value)
		s.scenes[k] = (s.scenes[k] or 0) + 1
	elseif signal == "directorSkip" then
		s.skips += 1
	end
end

function GroomStats.init(listen: ((string, Player, any?) -> ()) -> ())
	listen(onSignal)
	Players.PlayerRemoving:Connect(function(player)
		stats[player] = nil
	end)
end

-- Début de la montée des eaux : nouvelle partie.
function GroomStats.begin()
	table.clear(stats)
	runStart = os.clock()
end

-- Résumé lisible (et table) des mesures d'un joueur.
function GroomStats.summary(player: Player): ({ [string]: any }?, string?)
	local s = stats[player]
	if not s then
		return nil, nil
	end
	local now = os.clock()
	local quiet = math.max(s.longestQuiet, now - s.lastManifest)
	local chaseText = {}
	for _, c in s.chases do
		table.insert(chaseText, `É{c.floor} {c.duration}s {c.outcome}`)
	end
	local out = {
		duree = math.floor(now - runStart),
		premiereVue = if s.firstNoticed then math.floor(s.firstNoticed * 10) / 10 else nil,
		premierEcran = if s.firstScreen then math.floor(s.firstScreen * 10) / 10 else nil,
		essaisIntro = s.introTries,
		vues = s.sightings,
		entreesEcran = s.screens,
		sons = s.sounds,
		plusLongSilence = math.floor(quiet),
		present = math.floor(s.presentTime),
		visibleTheorie = math.floor(s.potentialTime),
		aEcran = math.floor(s.screenTime * 10) / 10,
		poursuites = chaseText,
		captures = s.captures,
		quasiCaptures = s.nearCaptures,
		scenes = s.scenes,
		scenesImpossibles = s.skips,
	}
	local line = string.format(
		"[Groom] %s · %ds · 1re vue %s (essais %d) · vues %d · sons %d · plus long silence %ds · présent %ds / visible en théorie %ds / à l'écran %.1fs · poursuites %d (%s) · captures %d · quasi %d",
		player.Name,
		out.duree,
		if s.firstNoticed then string.format("%.1fs", s.firstNoticed) else "jamais",
		s.introTries,
		s.sightings,
		s.sounds,
		out.plusLongSilence,
		out.present,
		out.visibleTheorie,
		s.screenTime,
		#s.chases,
		table.concat(chaseText, ", "),
		s.captures,
		s.nearCaptures
	)
	return out, line
end

-- Fin de partie pour ce joueur : télémétrie et ligne de bilan dans Studio.
function GroomStats.finish(player: Player, result: string)
	local s = stats[player]
	if not s or s.done then
		return
	end
	local out, line = GroomStats.summary(player)
	s.done = true
	if not out then
		return
	end
	Telemetry.event(
		player,
		"Groom_Bilan",
		out.vues,
		`sons={out.sons} silenceMax={out.plusLongSilence}s`,
		`poursuites={#s.chases} captures={out.captures} quasi={out.quasiCaptures}`,
		`1reVue={out.premiereVue or "jamais"} issue={result}`
	)
	if RunService:IsStudio() and line then
		print(line)
	end
end

function GroomStats.debugAll(): { [string]: any }
	local out = {}
	for p in stats do
		out[p.Name] = (GroomStats.summary(p))
	end
	return out
end

return GroomStats
