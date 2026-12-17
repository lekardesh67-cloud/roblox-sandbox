--!strict
-- Mesure de la courbe de difficulté (objectif de Cyrille, 18/12) : sur les 3 premières
-- parties d'un joueur, au moins 80 % sortent avec du butin et moins de 20 % meurent.
-- Chaque fin de partie d'un débutant envoie des événements personnalisés
-- (Creator Dashboard, Analytics, Custom). Le rapport se lit en divisant
-- « Debut_Sortie_Butin » et « Debut_Mort » par « Debut_Partie ».

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local Tuning = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tuning"))

local Telemetry = {}

local DEATHS = { dead = true, caught = true, drowned = true }

local function log(player: Player, name: string, fields: { [string]: string })
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, name, 1, fields)
	end)
	if not ok and not RunService:IsStudio() then
		warn("[Telemetry]", name, err)
	end
end

-- runIndex : numéro de la partie qui se termine (1 = toute première).
function Telemetry.runEnded(player: Player, runIndex: number, result: string, gained: number, maxFloor: number)
	if runIndex > Tuning.Ease.NoviceRuns then
		return
	end
	local fields = {
		[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = `partie {runIndex}`,
		[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = result,
		[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = `étage {maxFloor}`,
	}
	log(player, "Debut_Partie", fields)
	if result == "extracted" and gained > 0 then
		log(player, "Debut_Sortie_Butin", fields)
	end
	if DEATHS[result] then
		log(player, "Debut_Mort", fields)
	end
	if RunService:IsStudio() then
		print(`[Telemetry] partie {runIndex} de {player.Name} : {result}, {gained} cr, étage {maxFloor}`)
	end
end

return Telemetry
