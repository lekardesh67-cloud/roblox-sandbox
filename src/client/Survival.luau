--!strict
-- Commandes de survie côté client : sprint (Maj / L3), objets de survie (G, R, H ou la croix
-- de la manette), effet de vitesse sur la caméra. Le serveur valide tout.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Consumables = require(Shared:WaitForChild("Config"):WaitForChild("Consumables"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Controls = require(script.Parent:WaitForChild("Controls"))

local Survival = {}

local player = Players.LocalPlayer

function Survival.start()
	local sprintRemote = Net.get(Net.Names.Sprint)
	local useRemote = Net.get(Net.Names.UseItem)

	local wanted = false
	local function setSprint(v: boolean)
		if v ~= wanted then
			wanted = v
			sprintRemote:FireServer(v)
		end
	end
	local sprint = Controls.action("Sprint")
	sprint.Pressed:Connect(function()
		setSprint(true)
	end)
	sprint.Released:Connect(function()
		setSprint(false)
	end)

	for _, def in Consumables.List do
		local actionName = def.action
		if actionName then
			Controls.action(actionName).Pressed:Connect(function()
				if player:GetAttribute("Status") ~= "active" then
					return
				end
				if ((player:GetAttribute(`Item_{def.id}`) :: number?) or 0) <= 0 then
					Audio.play("UIClick", 0.6, 0.6)
					return
				end
				local cam = workspace.CurrentCamera
				useRemote:FireServer(def.id, cam.CFrame.LookVector)
			end)
		end
	end

	-- Caméra : légère ouverture du champ de vision en sprint, souffle court quand on s'épuise
	local baseFov = 70
	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local sprinting = player:GetAttribute("Sprinting") == true
		local target = if sprinting then baseFov + 9 else baseFov
		cam.FieldOfView += (target - cam.FieldOfView) * math.min(1, dt * 6)
	end)

	-- Relâcher le sprint si on meurt ou si la partie se termine
	player:GetAttributeChangedSignal("Status"):Connect(function()
		if player:GetAttribute("Status") ~= "active" then
			setSprint(false)
		end
	end)
end

return Survival
