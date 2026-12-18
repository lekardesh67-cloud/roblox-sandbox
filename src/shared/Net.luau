--!strict
-- Noms des remotes partagés entre serveur et client. Le serveur les crée au démarrage
-- dans ReplicatedStorage.Remotes (dossier d'exécution, hors zone Rojo).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.Names = {
	Notify = "Notify", -- serveur -> client : message court { text, kind }
	Summary = "Summary", -- serveur -> client : bilan de fin d'expédition
	ChooseReplace = "ChooseReplace", -- serveur -> client : sac plein, choisir l'objet à remplacer
	ReplaceChoice = "ReplaceChoice", -- client -> serveur : index choisi (ou nil pour annuler)
	OpenShop = "OpenShop", -- serveur -> client : ouvrir le Comptoir de Récup
	BuyUpgrade = "BuyUpgrade", -- client -> serveur : id de l'amélioration à acheter
	Sfx = "Sfx", -- serveur -> clients : son d'événement (clé Config.Sounds, position?, volume?)
	Event = "Event", -- serveur -> client : événement de jeu pour l'interface { type, ... }
	Flashlight = "Flashlight", -- client -> serveur : lampe allumée ou éteinte (visible des autres)
	Sprint = "Sprint", -- client -> serveur : sprint voulu (bool)
	UseItem = "UseItem", -- client -> serveur : objet de survie (id, direction du regard)
	LeaveBoat = "LeaveBoat", -- client -> serveur : descendre de la navette (retour sur le quai)
	SetOption = "SetOption", -- client -> serveur : option du joueur (nom, valeur), sauvegardée au profil
	Ping = "Ping", -- client -> serveur : signalement { kind, position } ; serveur -> clients : ping à afficher
	CollAction = "CollAction", -- client -> serveur : action de collection { op, ... } (nettoyer, vendre, exposer...)
	CollEvent = "CollEvent", -- serveur -> client : résultat d'un nettoyage, ouverture d'un écran { type, ... }
	UseTool = "UseTool", -- client -> serveur : outil d'expédition utilisé (id, direction du regard)
	PortEvent = "PortEvent", -- serveur -> client : petits moments du port (photo, plongeon)
	LivingAct = "LivingAct", -- client -> serveur : butin vivant { op = "shush" | "drop", id }
	GroomSight = "GroomSight", -- client -> serveur : ce que le joueur voit du Groom (« screen », « noticed », « lost », « look »)
}

function Net.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if RunService:IsServer() then
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
		end
		local remote = (folder :: Folder):FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		return remote :: RemoteEvent
	end
	folder = ReplicatedStorage:WaitForChild("Remotes")
	return (folder :: Folder):WaitForChild(name) :: RemoteEvent
end

return Net
