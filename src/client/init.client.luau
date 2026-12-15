-- Point d'entrée client géré par Rojo (StarterPlayerScripts.Client).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local Audio = require(script:WaitForChild("Audio"))
local Controls = require(script:WaitForChild("Controls"))
local Flashlight = require(script:WaitForChild("Flashlight"))
local Ambience = require(script:WaitForChild("Ambience"))
local Hud = require(script:WaitForChild("Hud"))

Audio.start()
Controls.start()
Flashlight.start()
Hud.start()
Ambience.start()
