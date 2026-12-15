-- Point d'entrée client géré par Rojo (StarterPlayerScripts.Client).
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local Audio = require(script:WaitForChild("Audio"))
local Controls = require(script:WaitForChild("Controls"))
local Flashlight = require(script:WaitForChild("Flashlight"))
local Ambience = require(script:WaitForChild("Ambience"))
local Hud = require(script:WaitForChild("Hud"))
local Monster = require(script:WaitForChild("Monster"))
local Survival = require(script:WaitForChild("Survival"))
local SurvivalHud = require(script:WaitForChild("SurvivalHud"))
local MainMenu = require(script:WaitForChild("MainMenu"))

Audio.start()
Controls.start()
Flashlight.start()
Hud.start()
Ambience.start()
Survival.start()
Monster.start()
SurvivalHud.start()
-- En dernier : le menu masque les interfaces créées ci-dessus
task.spawn(MainMenu.start)
