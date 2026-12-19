-- Point d'entrée client géré par Rojo (StarterPlayerScripts.Client), commun aux deux lieux.
-- Ne pas modifier ce script dans Studio : Rojo l'écraserait à la prochaine synchro.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Places"))

local Audio = require(script:WaitForChild("Audio"))
local Controls = require(script:WaitForChild("Controls"))
local Flashlight = require(script:WaitForChild("Flashlight"))
local Ambience = require(script:WaitForChild("Ambience"))
local Hud = require(script:WaitForChild("Hud"))
local Monster = require(script:WaitForChild("Monster"))
local Survival = require(script:WaitForChild("Survival"))
local SurvivalHud = require(script:WaitForChild("SurvivalHud"))
local ShuttleHud = require(script:WaitForChild("ShuttleHud"))
local MainMenu = require(script:WaitForChild("MainMenu"))
local Waypoints = require(script:WaitForChild("Waypoints"))
local Pings = require(script:WaitForChild("Pings"))
local Cleaning = require(script:WaitForChild("Cleaning"))
local Catalog = require(script:WaitForChild("Catalog"))
local ToolsClient = require(script:WaitForChild("Tools"))
local PortMood = require(script:WaitForChild("PortMood"))
local PortGuide = require(script:WaitForChild("PortGuide"))

local role = Places.role()

Audio.start()
Controls.start()
require(script:WaitForChild("ViewMode")).start() -- 1re personne en expédition, 3e au port (sprint 05)
Flashlight.start()
Hud.start()
Ambience.start()
Survival.start()
Monster.start()
SurvivalHud.start()
Waypoints.start()
Pings.start()
Cleaning.start()
Catalog.start()
ToolsClient.start()
require(script:WaitForChild("Coach")).start()
require(script:WaitForChild("Interact")).start() -- réticule, cible, bouton contextuel (sprint 05)
require(script:WaitForChild("Narration")).start() -- transition, radio, rappel de la cloche (sprint 05)
if role ~= "lobby" then
	task.spawn(require(script:WaitForChild("LivingHud")).start) -- butin vivant (expédition seulement)
	task.spawn(require(script:WaitForChild("Team")).start) -- équipe : états, étages, repères
end
if role ~= "game" then
	ShuttleHud.start()
	PortMood.start()
	PortGuide.start()
	require(script:WaitForChild("Property")).start() -- fenêtre d'amélioration, construction animée
	task.spawn(require(script:WaitForChild("DevMenu")).start) -- outils de test : Studio uniquement
	-- En dernier : le menu masque les interfaces créées ci-dessus. Dans le lieu « partie »,
	-- le joueur vient du port : pas de menu d'accueil, la partie commence directement.
	task.spawn(MainMenu.start)
end
