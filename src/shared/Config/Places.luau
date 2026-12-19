--!strict
-- Les deux lieux du jeu et le rôle de la place en cours.
--   lobby : le port Récup & Fils, partagé (environ 20 joueurs) ; les navettes y forment les groupes
--   game  : une partie dans un serveur réservé (1 à 4 joueurs), qui ne contient que l'hôtel
--   dev   : place de test Studio qui réunit les deux ; la téléportation ne marchant pas dans
--           Studio, les navettes y lancent la partie sur place
-- Le rôle vient du module Shared.PlaceRole, posé par chaque projet Rojo (dossier src/places).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type Role = "lobby" | "game" | "dev"

local Places = {
	-- À renseigner quand Cyrille aura créé les deux places dans l'expérience (pas avant).
	LobbyPlaceId = 0,
	GamePlaceId = 0,
	LobbyMaxPlayers = 20,
}

local cached: Role? = nil

function Places.role(): Role
	if cached then
		return cached
	end
	local role: Role = "dev"
	local mod = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("PlaceRole")
	if mod and mod:IsA("ModuleScript") then
		local value = (require :: any)(mod)
		if value == "lobby" or value == "game" or value == "dev" then
			role = value
		end
	end
	cached = role
	return role
end

-- Vraie téléportation possible : hors Studio, et une fois les deux places créées.
function Places.canTeleport(): boolean
	return not RunService:IsStudio() and Places.LobbyPlaceId ~= 0 and Places.GamePlaceId ~= 0
end

return Places
