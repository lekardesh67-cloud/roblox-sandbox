--!strict
-- Voyages entre les deux lieux (TeleportService), commun au port et à la partie.
--   Port -> partie : serveur réservé (ReserveServer) et données du groupe (liste des joueurs).
--   Partie -> port : retour au port public, butin déjà crédité et sauvegardé.
-- Chaque départ sauvegarde d'abord les profils : le lieu d'arrivée relit le même DataStore.
-- Dans Studio la téléportation ne marche pas : voir Places.canTeleport() et le mode « dev ».

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Places"))
local Profile = require(script.Parent:WaitForChild("Profile"))

export type GroupData = { group: { number }, size: number, boat: number?, runId: string? }

local Travel = {}

local MAX_RETRIES = 2
local retries: { [Player]: number } = {}
local onFailure: ((Player, string) -> ())? = nil

local function flushAll(players: { Player })
	local pending = #players
	for _, player in players do
		task.spawn(function()
			Profile.flush(player)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 8
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- Envoie le groupe dans un nouveau serveur réservé de la place « partie ».
function Travel.toGame(players: { Player }, boat: number?): (boolean, string?)
	if not Places.canTeleport() then
		return false, "téléportation indisponible ici"
	end
	local ids = {}
	for _, player in players do
		table.insert(ids, player.UserId)
	end
	flushAll(players)
	local ok, code = pcall(function()
		return (TeleportService:ReserveServer(Places.GamePlaceId))
	end)
	if not ok or typeof(code) ~= "string" then
		return false, tostring(code)
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	local data: GroupData = { group = ids, size = #ids, boat = boat, runId = HttpService:GenerateGUID(false) }
	options:SetTeleportData(data)
	local sent, err = pcall(function()
		TeleportService:TeleportAsync(Places.GamePlaceId, players, options)
	end)
	if not sent then
		return false, tostring(err)
	end
	return true, nil
end

-- Ramène des joueurs au port (serveur public, Roblox choisit lequel).
function Travel.toLobby(players: { Player }): (boolean, string?)
	if not Places.canTeleport() then
		return false, "téléportation indisponible ici"
	end
	flushAll(players)
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ from = "game" })
	local sent, err = pcall(function()
		TeleportService:TeleportAsync(Places.LobbyPlaceId, players, options)
	end)
	if not sent then
		return false, tostring(err)
	end
	return true, nil
end

-- Vrai si le joueur arrive au port en revenant d'une partie (données de téléportation)
function Travel.fromGame(player: Player): boolean
	local ok, join = pcall(function()
		return player:GetJoinData()
	end)
	local data = if ok and typeof(join) == "table" then (join :: any).TeleportData else nil
	return typeof(data) == "table" and data.from == "game"
end

-- Données du groupe reçues à l'arrivée dans la partie (nil en test Studio ou en arrivée directe).
function Travel.groupData(player: Player): GroupData?
	local ok, join = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or typeof(join) ~= "table" then
		return nil
	end
	local data = (join :: any).TeleportData
	if typeof(data) ~= "table" or typeof(data.group) ~= "table" then
		return nil
	end
	local ids = {}
	for _, id in data.group do
		if typeof(id) == "number" then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		return nil
	end
	return {
		group = ids,
		size = math.clamp(if typeof(data.size) == "number" then data.size else #ids, 1, 4),
		boat = if typeof(data.boat) == "number" then data.boat else nil,
		runId = if typeof(data.runId) == "string" then data.runId else nil,
	}
end

-- Nouvel essai automatique quand Roblox refuse une téléportation (serveur plein, réseau…).
function Travel.init(failure: ((Player, string) -> ())?)
	onFailure = failure
	TeleportService.TeleportInitFailed:Connect(function(player, result, message, placeId, options)
		local n = (retries[player] or 0) + 1
		retries[player] = n
		if n <= MAX_RETRIES and result ~= Enum.TeleportResult.Unauthorized then
			task.delay(2 * n, function()
				if player.Parent then
					pcall(function()
						TeleportService:TeleportAsync(placeId, { player }, options)
					end)
				end
			end)
		else
			retries[player] = nil
			if onFailure then
				onFailure(player, `{result.Name} : {message}`)
			end
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		retries[player] = nil
	end)
end

return Travel
