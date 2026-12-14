-- Point d'entrée serveur géré par Rojo (ServerScriptService.Server).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Hello = require(Shared:WaitForChild("Hello"))

Hello("serveur")
