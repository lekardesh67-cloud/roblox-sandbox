--!strict
-- Difficulté de la partie selon la taille du groupe (Tuning.Party) : vitesse et ouïe
-- du Groom, vitesse de l'eau. Fixée une fois au départ de l'expédition.
-- S'y ajoute une douceur cachée (Tuning.Ease) pour les premières parties d'un joueur et
-- après une série de morts : jamais affichée.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tuning = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tuning"))

type Level = { MonsterSpeed: number, Hearing: number, SecondsPerFloor: number }

local Difficulty = {}

local current: Level = Tuning.Party[3]
local easeMonster, easeWater = 1, 1

function Difficulty.set(partySize: number, players: { Player }?)
	local n = math.clamp(math.floor(partySize), 1, #Tuning.Party)
	current = Tuning.Party[n]
	ReplicatedStorage:SetAttribute("PartySize", n)
	easeMonster, easeWater = 1, 1
	local E = Tuning.Ease
	for _, p in players or {} do
		local runs = (p:GetAttribute("Runs") :: number?) or 0
		local streak = (p:GetAttribute("DeathStreak") :: number?) or 0
		if runs < E.NoviceRuns then
			easeMonster = math.min(easeMonster, E.NoviceMonster)
			easeWater = math.max(easeWater, E.NoviceWater)
		elseif streak >= E.StreakDeaths then
			easeMonster = math.min(easeMonster, E.StreakMonster)
			easeWater = math.max(easeWater, E.StreakWater)
		end
	end
end

function Difficulty.monsterSpeed(): number
	return current.MonsterSpeed * easeMonster
end

function Difficulty.hearing(): number
	return current.Hearing
end

function Difficulty.secondsPerFloor(): number
	return current.SecondsPerFloor * easeWater
end

function Difficulty.debug(): { [string]: number }
	return { monster = Difficulty.monsterSpeed(), secondsPerFloor = Difficulty.secondsPerFloor(), easeMonster = easeMonster, easeWater = easeWater }
end

return Difficulty
