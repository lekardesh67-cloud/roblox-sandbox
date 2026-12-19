--!strict
-- Équipement porté par les personnages. Pour l'instant : la lampe torche.
-- Le client éclaire sa propre vue (lumière locale fluide) ; le serveur pose une
-- lumière sur la tête du personnage pour que les AUTRES joueurs voient le faisceau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local ToolsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tools"))

local BEAM_ANGLE, BEAM_RANGE, BEAM_BRIGHTNESS = 50, 38, 1.6

local Gear = {}

local lastToggle: { [Player]: number } = {}

local function beamOf(char: Model): SpotLight?
	local head = char:FindFirstChild("Head")
	return if head then head:FindFirstChild("FlashlightBeam") :: SpotLight? else nil
end

-- Lampe améliorée (Comptoir, outil « lamp ») : faisceau plus long et plus large
local function tune(beam: SpotLight, player: Player)
	local L = ToolsConfig.Lamp
	local up = ((player:GetAttribute("Upg_lamp") :: number?) or 0) > 0
	beam.Angle = BEAM_ANGLE + (if up then L.AngleAdd else 0)
	beam.Range = math.min(60, BEAM_RANGE * (if up then L.RangeMul else 1))
	beam.Brightness = BEAM_BRIGHTNESS * (if up then L.BrightnessMul else 1)
end

local function equip(char: Model)
	local head = char:WaitForChild("Head", 10) :: BasePart?
	if not head or head:FindFirstChild("FlashlightBeam") then
		return
	end
	local beam = Instance.new("SpotLight")
	beam.Name = "FlashlightBeam"
	beam.Face = Enum.NormalId.Front
	beam.Color = Color3.fromRGB(255, 236, 205)
	beam.Shadows = true
	beam.Enabled = false
	local player = Players:GetPlayerFromCharacter(char)
	if player then
		tune(beam, player)
	end
	beam.Parent = head
end

function Gear.setFlashlight(player: Player, on: boolean)
	local char = player.Character
	local beam = char and beamOf(char)
	if beam then
		beam.Enabled = on
	end
	player:SetAttribute("Flashlight", on)
end

function Gear.init()
	local remote = Net.get(Net.Names.Flashlight)
	remote.OnServerEvent:Connect(function(player: Player, on: any)
		if typeof(on) ~= "boolean" then
			return
		end
		local now = os.clock()
		if now - (lastToggle[player] or 0) < 0.15 then
			return
		end
		lastToggle[player] = now
		Gear.setFlashlight(player, on)
	end)
	local function onPlayer(player: Player)
		player:GetAttributeChangedSignal("Upg_lamp"):Connect(function()
			local beam = player.Character and beamOf(player.Character)
			if beam then
				tune(beam, player)
			end
		end)
		player.CharacterAdded:Connect(function(char)
			equip(char)
			player:SetAttribute("Flashlight", false)
		end)
		if player.Character then
			task.spawn(equip, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		lastToggle[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Gear
