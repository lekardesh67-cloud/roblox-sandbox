--!strict
-- Pings coop : un joueur signale un objet (« Ici ! »), le Groom (« Le Groom ! ») ou un
-- endroit (« Par là »). Le serveur valide (joueur en partie, cadence, distance) et fixe
-- lui-même le libellé de l'objet : aucun texte venu d'un client n'est rediffusé.
-- Le ping ne fait aucun bruit pour le Groom : utilisable en solo sans gêne.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local Pings = {}

local COOLDOWN = 1.2
local MAX_RANGE = 220
local last: { [Player]: number } = {}

local function itemNear(pos: Vector3): (string?, Vector3?)
	local best, bestD, bestPos = nil, 6, nil
	for _, tag in { "Loot", "ObjectiveItem" } do
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") and p.Parent then
				local d = (p.Position - pos).Magnitude
				if d < bestD then
					local name = (p:GetAttribute("ItemName") :: string?)
					if not name then
						local id = p:GetAttribute("ConsumableId")
						name = if id then "Objet de survie" elseif tag == "ObjectiveItem" then "Objectif" else "Objet"
					end
					best, bestD, bestPos = name, d, p.Position
				end
			end
		end
	end
	return best, bestPos
end

function Pings.init()
	local remote = Net.get(Net.Names.Ping)
	remote.OnServerEvent:Connect(function(player, kind, position)
		if player:GetAttribute("Status") ~= "active" then
			return
		end
		if typeof(kind) ~= "string" or typeof(position) ~= "Vector3" or position.Magnitude ~= position.Magnitude then
			return
		end
		if kind ~= "item" and kind ~= "groom" and kind ~= "place" and kind ~= "exit" then
			return
		end
		local now = os.clock()
		if now - (last[player] or 0) < COOLDOWN then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - position).Magnitude > MAX_RANGE then
			return
		end
		last[player] = now
		local data: { [string]: any } = { kind = kind, position = position, from = player.DisplayName, userId = player.UserId }
		if kind == "item" then
			local name, at = itemNear(position)
			if not name then
				data.kind = "place"
			else
				data.label = name
				data.position = at
			end
		elseif kind == "groom" then
			local m = workspace:FindFirstChild("Monster") :: BasePart?
			if not m or (m.Position - position).Magnitude > 20 then
				data.kind = "place"
			end
		end
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("Status") == "active" then
				remote:FireClient(p, data)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return Pings
