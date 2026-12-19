--!strict
-- Vue du joueur (sprint 05) : première personne imposée en expédition, troisième personne
-- partout ailleurs (port, bateau de récup, mort, réapparition, bilan).
-- Mode natif de Roblox (Player.CameraMode = LockFirstPerson) : la caméra et ses commandes
-- (souris, tactile, manette) restent celles de Roblox, sans caméra maison qui pourrait trembler.
-- Le curseur est caché en première personne (réticule du module Interact à la place), et rendu
-- dès qu'une fenêtre à clics s'ouvre (Ui.window libère déjà la souris par un bouton Modal).

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ViewMode = {}

local player = Players.LocalPlayer

-- Zooms du port (inchangés depuis le sprint 03A : pas de première personne au port)
local PORT_MIN, PORT_MAX = 6, 22
local FIRST_PERSON = 0.5

local function inRun(): boolean
	return player:GetAttribute("Status") == "active"
end

-- Vrai si la vue est à la première personne en ce moment
function ViewMode.firstPerson(): boolean
	return player.CameraMode == Enum.CameraMode.LockFirstPerson
end

local applied: boolean? = nil
local function apply()
	local fp = inRun()
	if fp ~= applied then
		applied = fp
		if fp then
			player.CameraMinZoomDistance = FIRST_PERSON
			player.CameraMaxZoomDistance = FIRST_PERSON
			player.CameraMode = Enum.CameraMode.LockFirstPerson
		else
			-- Ordre voulu : d'abord le mode, puis le zoom maximal, puis le minimal (jamais un
			-- minimum plus grand que le maximum, même un instant)
			player.CameraMode = Enum.CameraMode.Classic
			player.CameraMaxZoomDistance = PORT_MAX
			player.CameraMinZoomDistance = PORT_MIN
		end
	end
	-- Curseur : caché en première personne, sauf fenêtre ouverte (ou menu d'accueil)
	local window = player:GetAttribute("WindowOpen") or player:GetAttribute("MenuLift") or player:GetAttribute("SummaryOpen")
	UserInputService.MouseIconEnabled = not (fp and not window)
end

function ViewMode.start()
	for _, attr in { "Status", "WindowOpen", "MenuLift", "SummaryOpen" } do
		player:GetAttributeChangedSignal(attr):Connect(apply)
	end
	-- Réapparition : le mode suit le joueur, mais on le réaffirme (mort à l'hôtel = 3e personne)
	player.CharacterAdded:Connect(function()
		applied = nil
		task.defer(apply)
	end)
	apply()
end

return ViewMode
