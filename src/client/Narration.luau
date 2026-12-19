--!strict
-- Récit de l'entrée dans l'hôtel (sprint 05), sans aucune attente ajoutée : le joueur bouge dès
-- qu'il arrive, les textes passent par-dessus.
--   1. Transition (fondu de la navette, ShuttleHud) : « Le palace a fermé ses portes. Personne
--      n'a prévenu le personnel. »
--   2. Arrivée : radio de Récup & Fils, sous-titrée (bulle du guide, mode radio) :
--      « Ramène les trésors au port pour les vendre ou les exposer. L'eau monte, grimpe ! »
--   3. Objectif du haut et repères selon l'état réel (Hud, Waypoints) : premier trésor, puis la
--      clé, puis l'escalier ; si le trésor du hall n'est plus là, on passe directement à la clé.
--   4. Première apparition du Groom (sprint 04, serveur) ; si elle est ratée, la radio rappelle
--      la cloche (le metteur en scène réessaie, comme avant).
-- Aux parties suivantes : transition et radio raccourcies, pas de rappel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Places = require(Shared:WaitForChild("Config"):WaitForChild("Places"))
local Deco = require(script.Parent:WaitForChild("Deco"))

local Narration = {}

local player = Players.LocalPlayer

Narration.TRANSITION_TITLE = "Le palace a fermé ses portes."
Narration.TRANSITION_SUB = "Personne n'a prévenu le personnel."
local RADIO_TITLE = "📻  RADIO · RÉCUP & FILS"
local RADIO_FIRST = "« Ramène les trésors au port pour les <b>vendre</b> ou les <b>exposer</b>. L'eau monte, grimpe ! »"
local RADIO_SHORT = "« L'eau monte, grimpe ! »"
local RADIO_BELL = "« Tu as entendu cette cloche ? Il reste quelqu'un dans l'hôtel… Ouvre l'œil. »"

function Narration.firstRun(): boolean
	return ((player:GetAttribute("Runs") :: number?) or 0) == 0
end

local runCount = 0 -- entrées dans l'hôtel pendant cette session (clés uniques des répliques)

local function coach(): any
	return require(script.Parent:WaitForChild("Coach")) :: any
end

local function radio(key: string, text: string, seconds: number, urgent: boolean?)
	local show = coach().show
	if show then
		show({ key = `{key}_{runCount}`, title = RADIO_TITLE, text = text, seconds = seconds, color = Deco.LAGOON, radio = true }, urgent)
	end
end

function Narration.start()
	local wasActive = player:GetAttribute("Status") == "active"
	local bellReminded = false
	player:GetAttributeChangedSignal("Status"):Connect(function()
		local active = player:GetAttribute("Status") == "active"
		if active and not wasActive then
			runCount += 1
			bellReminded = false
			local my = runCount
			local first = Narration.firstRun()
			-- La transition reste lisible ~2,5 s sur la scène (ShuttleHud) : la radio vient après
			task.delay(if first then 2.8 else 1.4, function()
				if runCount == my and player:GetAttribute("Status") == "active" then
					radio("radio_arrival", if first then RADIO_FIRST else RADIO_SHORT, if first then 7 else 3.5, true)
				end
			end)
		end
		wasActive = active
	end)

	Net.get(Net.Names.Event).OnClientEvent:Connect(function(data)
		if typeof(data) ~= "table" or player:GetAttribute("Status") ~= "active" then
			return
		end
		if data.type == "groomMissed" and not bellReminded and Narration.firstRun() then
			bellReminded = true
			radio("radio_bell", RADIO_BELL, 6, true)
		end
	end)

	-- Lieu « partie » (vrai jeu, après téléportation) : pas de fondu de navette ici. Le texte de
	-- transition s'affiche pendant l'attente du groupe, sans rien bloquer.
	if Places.role() == "game" and not wasActive and Narration.firstRun() then
		local gui = Deco.new("ScreenGui", { Name = "ArrivalCaption", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 11 }, player:WaitForChild("PlayerGui"))
		Deco.text(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.new(0.9, 0, 0, 44), FontFace = Deco.TITLE, TextScaled = true, TextColor3 = Deco.GOLD, Text = Deco.upper(Narration.TRANSITION_TITLE) })
		Deco.text(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.42, 40), Size = UDim2.new(0.9, 0, 0, 26), TextScaled = true, Text = Narration.TRANSITION_SUB })
		task.spawn(function()
			local t0 = os.clock()
			while player:GetAttribute("Status") ~= "active" and os.clock() - t0 < 30 do
				task.wait(0.2)
			end
			task.wait(2.5)
			gui:Destroy()
		end)
	end
end

return Narration
