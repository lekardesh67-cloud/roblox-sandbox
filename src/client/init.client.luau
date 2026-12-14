-- Point d'entrée client géré par Rojo (StarterPlayerScripts.Client).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local Ambience = require(script:WaitForChild("Ambience"))
local Hud = require(script:WaitForChild("Hud"))

Hud.start()
Ambience.start()
