--!strict
-- Ce que le joueur voit vraiment du Groom (sprint 04, lots D et G), mesuré côté client et
-- signalé au serveur (remote GroomSight) :
--   « screen »  : il vient d'entrer à l'écran sans obstacle (tête ou buste visible) ;
--   « noticed » : il est resté visible SeenTime secondes et est passé près du centre de l'écran
--                 (le joueur l'a remarqué, pas seulement « il était dans le champ ») ;
--   « lost »    : il n'est plus visible depuis une seconde (avec le temps passé à l'écran) ;
--   « look »    : direction du regard (1 fois par seconde), pour placer les apparitions.
-- Le serveur distingue en plus « présent » (même étage) et « visible en théorie » (ligne de vue).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Tuning = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Tuning"))

local G = Tuning.Groom
local player = Players.LocalPlayer

local GroomSight = {}

local remote: RemoteEvent? = nil
task.spawn(function()
	remote = Net.get(Net.Names.GroomSight)
end)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local nextAt = 0
local nextLook = 0
local onScreen = false
local visibleFor = 0 -- secondes visibles dans la vue en cours
local centered = false
local noticed = false
local hiddenFor = 0
local screenTime = 0

local function send(kind: string, data: { [string]: any }?)
	local r = remote
	if r and player:GetAttribute("Status") == "active" then
		local msg = data or {}
		msg.kind = kind
		r:FireServer(msg)
	end
end

-- Un point est-il visible depuis la caméra (à l'écran, sans mur devant) ?
local function pointVisible(cam: Camera, p: Vector3, body: Instance): (boolean, number)
	local vp, inFront = cam:WorldToViewportPoint(p)
	if not inFront then
		return false, 1
	end
	local size = cam.ViewportSize
	if vp.X < 0 or vp.X > size.X or vp.Y < 0 or vp.Y > size.Y then
		return false, 1
	end
	local origin = cam.CFrame.Position
	local delta = p - origin
	if delta.Magnitude > G.SeenMaxDistance then
		return false, 1
	end
	local ignore: { Instance } = { body }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(origin, delta, params)
	if hit and (hit.Position - p).Magnitude > 1 then
		-- Vitres, rideaux fins et particules ne cachent pas
		local inst = hit.Instance
		if not (inst:IsA("BasePart") and inst.Transparency > 0.6) then
			return false, 1
		end
	end
	-- Distance au centre de l'écran, en fraction de la demi-largeur
	local cx = math.abs(vp.X - size.X / 2) / (size.X / 2)
	local cy = math.abs(vp.Y - size.Y / 2) / (size.Y / 2)
	return true, math.max(cx, cy * 0.8)
end

function GroomSight.update(dt: number, head: Vector3?, chest: Vector3?, body: Instance?)
	local now = os.clock()
	local cam = workspace.CurrentCamera
	if now >= nextLook then
		nextLook = now + 1
		send("look", { look = cam.CFrame.LookVector })
	end
	if now < nextAt then
		return
	end
	local step = 0.25
	nextAt = now + step
	local visible, center = false, 1
	if head and chest and body then
		local v1, c1 = pointVisible(cam, head, body)
		local v2, c2 = pointVisible(cam, chest, body)
		visible = v1 or v2
		center = math.min(if v1 then c1 else 1, if v2 then c2 else 1)
	end
	if visible then
		hiddenFor = 0
		visibleFor += step
		screenTime += step
		if center < G.SeenCenter then
			centered = true
		end
		if not onScreen then
			onScreen = true
			send("screen", { center = center })
		end
		if not noticed and visibleFor >= G.SeenTime and centered then
			noticed = true
			send("noticed", { after = visibleFor })
		end
	elseif onScreen then
		hiddenFor += step
		if hiddenFor >= 1 then
			send("lost", { seconds = screenTime, noticed = noticed })
			onScreen = false
			visibleFor = 0
			centered = false
			noticed = false
			screenTime = 0
		end
	end
end

return GroomSight
