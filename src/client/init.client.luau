-- Point d'entrée client géré par Rojo (StarterPlayerScripts.Client).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Hello = require(Shared:WaitForChild("Hello"))

Hello("client")
