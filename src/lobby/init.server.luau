-- Point d'entrée serveur du port (lieu lobby, lobby.project.json), géré par Rojo.
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Tous les remotes existent avant que les clients ne les attendent
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
for _, name in Net.Names do
	Net.get(name)
end

require(script:WaitForChild("Lobby")).init({ standalone = true })
