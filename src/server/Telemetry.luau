--!strict
-- Mesures de comportement (sprint 02) : on décide à partir de ce que font les joueurs.
-- Tout part dans le Creator Dashboard (Analytics) :
--   • Entonnoir de découverte (Onboarding funnel) : chaque étape une seule fois par joueur,
--     de l'arrivée au port jusqu'au deuxième départ volontaire. Profile.first garantit
--     qu'une étape n'est jamais comptée deux fois, même sur plusieurs serveurs.
--   • Événements personnalisés (Custom) : fin de partie (résultat, étage, valeur transportée
--     et récupérée), cause des morts, abandons, extractions, durée des sessions, butin vivant.
--   • Objectif des trois premières parties (décision du 18/12) : « Debut_Partie »,
--     « Debut_Sortie_Butin », « Debut_Mort », à diviser entre eux.
-- En Studio, chaque événement est aussi écrit dans la console ([Telemetry]) pour les tests.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Tuning = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tuning"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Telemetry = {}

local DEATHS = { dead = true, caught = true, drowned = true, late = true }
local F1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local F2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local F3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

-- Étapes de l'entonnoir, dans l'ordre du parcours voulu
local FUNNEL = {
	port = { 1, "Arrivée au port" },
	depart = { 2, "Premier départ" },
	treasure = { 3, "Premier trésor" },
	extract = { 4, "Première extraction" },
	clean = { 5, "Premier nettoyage" },
	decide = { 6, "Première vente ou exposition" },
	purchase = { 7, "Premier achat" },
	depart2 = { 8, "Deuxième départ volontaire" },
}

local joinedAt: { [Player]: number } = {}

local function studio(text: string)
	if RunService:IsStudio() then
		print(`[Telemetry] {text}`)
	end
end

local function fields(a: string?, b: string?, c: string?): { [string]: string }
	local t = {}
	if a then t[F1] = a end
	if b then t[F2] = b end
	if c then t[F3] = c end
	return t
end

-- Événement personnalisé (valeur numérique + jusqu'à trois champs texte)
function Telemetry.event(player: Player, name: string, value: number?, a: string?, b: string?, c: string?)
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1, fields(a, b, c))
	end)
	if not ok and not RunService:IsStudio() then
		warn("[Telemetry]", name, err)
	end
	studio(`{player.Name} · {name} = {value or 1}{if a then " · " .. a else ""}{if b then " · " .. b else ""}{if c then " · " .. c else ""}`)
end

-- Étape « première fois » : entonnoir + mémoire dans le profil. Renvoie true la première fois.
function Telemetry.milestone(player: Player, key: string, value: number?): boolean
	local step = FUNNEL[key]
	if not step or not Profile.first(player, `tm_{key}`) then
		return false
	end
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step[1], step[2])
	end)
	if not ok and not RunService:IsStudio() then
		warn("[Telemetry]", key, err)
	end
	studio(`{player.Name} · étape {step[1]} « {step[2]} »{if value then ` ({math.floor(value)} s)` else ""}`)
	if value then
		Telemetry.event(player, `Delai_{key}`, math.floor(value))
	end
	return true
end

-- Secondes depuis l'arrivée du joueur sur ce serveur
function Telemetry.sessionSeconds(player: Player): number
	return os.clock() - (joinedAt[player] or os.clock())
end

-- Départ d'une navette (port ou place de test). Le premier départ mesure le délai depuis
-- l'arrivée ; le deuxième départ, choisi par le joueur, est le signal d'envie de repartir.
function Telemetry.departed(player: Player)
	local runs = (player:GetAttribute("Runs") :: number?) or 0
	if runs == 0 then
		Telemetry.milestone(player, "depart", Telemetry.sessionSeconds(player))
	elseif runs >= 1 then
		Telemetry.milestone(player, "depart2", Telemetry.sessionSeconds(player))
	end
	Telemetry.event(player, "Depart", runs + 1)
end

-- Fin de partie d'un joueur.
--   result : extracted | dead | drowned | caught | late | left
--   carried : valeur du sac au moment de la fin ; gained : valeur ramenée (0 en cas d'échec)
--   where : « étage 3 » ou « toit » pour une extraction
function Telemetry.runEnded(player: Player, runIndex: number, result: string, gained: number, maxFloor: number, carried: number?, where: string?)
	local exit = if result ~= "extracted" then "aucune" elseif where == "toit" then "toit" else "intermediaire"
	local bucket = if runIndex <= Tuning.Ease.NoviceRuns then `partie {runIndex}` else "partie 4+"
	Telemetry.event(player, "Partie_Fin", maxFloor, result, bucket, exit)
	Telemetry.event(player, "Valeur_Transportee", carried or gained, result, bucket)
	Telemetry.event(player, "Valeur_Recuperee", gained, result, bucket)
	if result == "extracted" then
		Telemetry.event(player, if exit == "toit" then "Extraction_Finale" else "Extraction_Intermediaire", gained, bucket)
	elseif result == "left" then
		Telemetry.event(player, "Abandon", maxFloor, bucket)
	elseif DEATHS[result] then
		Telemetry.event(player, "Mort", maxFloor, result, bucket)
	end
	if runIndex <= Tuning.Ease.NoviceRuns then
		local f = fields(`partie {runIndex}`, result, `étage {maxFloor}`)
		local function log(name: string)
			pcall(function()
				AnalyticsService:LogCustomEvent(player, name, 1, f)
			end)
			studio(`{player.Name} · {name} · partie {runIndex} · {result}`)
		end
		log("Debut_Partie")
		if result == "extracted" and gained > 0 then
			log("Debut_Sortie_Butin")
		end
		if DEATHS[result] then
			log("Debut_Mort")
		end
	end
end

local initialized = false
-- role : "dev" (place de test), "lobby" (port) ou "game" (hôtel)
function Telemetry.init(role: string)
	if initialized then
		return
	end
	initialized = true
	local function added(player: Player)
		joinedAt[player] = os.clock()
	end
	if role ~= "game" then
		Profile.onLoaded(function(player)
			Telemetry.milestone(player, "port")
		end)
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local minutes = Telemetry.sessionSeconds(player) / 60
		Telemetry.event(player, "Session_Minutes", math.floor(minutes * 10 + 0.5) / 10, role)
		joinedAt[player] = nil
	end)
end

return Telemetry
