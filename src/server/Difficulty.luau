--!strict
-- Difficulté de la partie selon la taille du groupe (Tuning.Party) : vitesse et ouïe
-- du Groom, vitesse de l'eau. Fixée une fois au départ de l'expédition.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tuning = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tuning"))

type Level = { MonsterSpeed: number, Hearing: number, SecondsPerFloor: number }

local Difficulty = {}

local current: Level = Tuning.Party[3]

function Difficulty.set(partySize: number)
	local n = math.clamp(math.floor(partySize), 1, #Tuning.Party)
	current = Tuning.Party[n]
	ReplicatedStorage:SetAttribute("PartySize", n)
end

function Difficulty.monsterSpeed(): number
	return current.MonsterSpeed
end

function Difficulty.hearing(): number
	return current.Hearing
end

function Difficulty.secondsPerFloor(): number
	return current.SecondsPerFloor
end

return Difficulty
