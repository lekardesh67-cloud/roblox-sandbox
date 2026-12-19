--!strict
-- Lot 1 : le village en volumes simples, pour tester l'implantation, la circulation et les
-- lignes de vue avant tout décor. Construit Workspace.Lobby (Kind = Port, Version = L.Version),
-- que src/lobby/Port.luau réutilise tel quel en Play.
-- Dans Studio : require(game.ServerStorage.HubTools.Blockout).build()

local Kit = require(script.Parent.Kit)
local L = require(script.Parent.Layout)

local Blockout = {}

local C = L.C
local D = L.Deck

local function zone(parent: Instance, name: string, r: { number }, color: Color3, label: string?, mat: Enum.Material?)
	local p = Kit.slab(parent, name, r, D + 0.05, 0.1, { Color = color, Material = mat or Enum.Material.SmoothPlastic, CanCollide = false })
	if label then
		Kit.tag(p, label)
	end
	return p
end

function Blockout.build(): Model
	local old = workspace:FindFirstChild("Lobby")
	if old then
		old:Destroy()
	end
	local port = Kit.model(nil, "Lobby")
	port:SetAttribute("Kind", "Port")
	port:SetAttribute("Version", L.Version)
	port:SetAttribute("Blockout", true)
	port.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local ground = Kit.folder(port, "Ground")
	-- Terre ferme et plages
	Kit.slab(ground, "Land", L.Land, D, D, { Color = C.Sand, Material = Enum.Material.Sand })
	local b, l = L.Beach, L.Land
	local slope = function(name: string, size: Vector3, cf: CFrame)
		Kit.wedge(ground, name, size, cf, { Color = C.Sand, Material = Enum.Material.Sand })
	end
	-- Sud, Ouest, Est : la plage descend du quai jusque sous l'eau
	slope("BeachS", Vector3.new(l[3] - l[1], D - 0.5, l[2] - b[2]), CFrame.new((l[1] + l[3]) / 2, (D + 0.5) / 2, (l[2] + b[2]) / 2))
	slope("BeachW", Vector3.new(l[4] - b[2], D - 0.5, l[1] - b[1]), CFrame.new((l[1] + b[1]) / 2, (D + 0.5) / 2, (b[2] + l[4]) / 2) * CFrame.Angles(0, math.rad(90), 0)) -- W
	slope("BeachE", Vector3.new(l[4] - b[2], D - 0.5, b[3] - l[3]), CFrame.new((l[3] + b[3]) / 2, (D + 0.5) / 2, (b[2] + l[4]) / 2) * CFrame.Angles(0, math.rad(-90), 0))
	-- Haut-fond de sable autour de l'île : l'eau y paraît turquoise
	Kit.slab(ground, "Shoal", { b[1] - 70, b[2] - 70, b[3] + 70, l[4] - 10 }, 1, 1, { Color = C.Sand, Material = Enum.Material.Sand, CanCollide = false })

	-- Zones de circulation
	local zones = Kit.folder(port, "Zones")
	zone(zones, "Quay", L.Quay, C.Wood, "QUAI", Enum.Material.WoodPlanks)
	zone(zones, "Pier", L.Pier, C.Wood, "PONTON", Enum.Material.WoodPlanks)
	Kit.slab(zones, "PierDeck", L.Pier, D, D - 1, { Color = C.Wood, Material = Enum.Material.WoodPlanks })
	zone(zones, "PromenadeN", { L.Promenade[1], L.Plaza[4], L.Promenade[2], L.Quay[2] }, C.Cream, "PROMENADE 24")
	zone(zones, "PromenadeS", { L.Promenade[1], L.Terrace[4], L.Promenade[2], L.Plaza[2] }, C.Cream)
	zone(zones, "Plaza", L.Plaza, Color3.fromRGB(250, 246, 236), "PLACE 40×40")
	Kit.cyl(zones, "Compass", 0.12, 22, CFrame.new((L.Plaza[1] + L.Plaza[3]) / 2, D + 0.1, (L.Plaza[2] + L.Plaza[4]) / 2) * CFrame.Angles(0, 0, math.rad(90)), { Color = C.Lagoon, CanCollide = false })
	zone(zones, "WestAlley", L.WestAlley, Color3.fromRGB(236, 214, 170), "RUE DES COQUILLAGES 12")
	zone(zones, "EastAlley", L.EastAlley, Color3.fromRGB(236, 214, 170), "RUE DES PERLES 12")
	zone(zones, "SouthWalk", L.SouthWalk, Color3.fromRGB(236, 214, 170), "ALLÉE SUD 12")
	zone(zones, "WestWalk", L.WestWalk, C.Wood, "ALLÉE OUEST", Enum.Material.WoodPlanks)
	zone(zones, "EastWalk", L.EastWalk, C.Wood, "ALLÉE EST", Enum.Material.WoodPlanks)

	-- Terrasse d'arrivée, surélevée, marches côté Nord
	local t = L.Terrace
	Kit.slab(zones, "Terrace", { t[1], t[2], t[3], t[4] - 4 }, D + L.TerraceRise, L.TerraceRise, { Color = C.Cream })
	for k = 1, 4 do
		local z0 = t[4] - 4 + (k - 1)
		Kit.slab(zones, "Step", { L.Promenade[1], z0, L.Promenade[2], z0 + 1 }, D + L.TerraceRise * (5 - k) / 5, L.TerraceRise, { Color = C.Cream })
	end

	-- Services
	local services = Kit.folder(port, "Services")
	local function hall(name: string, r: { number }, color: Color3, label: string, tag: string)
		local p = Kit.box(services, name, Vector3.new(r[1], D, r[2]), Vector3.new(r[3], D + 10, r[4]), { Color = color, Transparency = 0.55, CanCollide = false })
		Kit.tag(p, label)
		local anchor = Kit.part(services, name .. "Counter", Vector3.new(4, 3, 2), CFrame.new((r[1] + r[3]) / 2, D + 1.5, r[2] + 2), { Color = color, Tags = { tag } })
		return p, anchor
	end
	hall("Cleaning", L.Cleaning, C.Lagoon, "NETTOYAGE", "CleaningStation")
	hall("Shop", L.Shop, C.Buoy, "COMPTOIR DE RÉCUP", "ShopCounter")
	-- Arche RÉCUP & FILS à l'entrée du ponton
	for _, x in { 54, 74 } do
		Kit.box(services, "ArchPillar", Vector3.new(x - 1.5, D, -132), Vector3.new(x + 1.5, D + 18, -129), { Color = C.Ocean })
	end
	local lintel = Kit.box(services, "ArchLintel", Vector3.new(52.5, D + 18, -132), Vector3.new(75.5, D + 22, -129), { Color = C.Ocean })
	Kit.tag(lintel, "ARCHE")
	-- Phare (repère au bout du quai Est)
	local lh = Kit.post(services, "Lighthouse", Vector3.new(168, D, -140), 26, 7, { Color = C.Cream })
	Kit.tag(lh, "PHARE")

	-- Propriétés : volumes de 16 × 24 et rue côté façade
	local market = Kit.folder(port, "Market")
	local quarterColor = { ["Coquillages Nord"] = C.Coral, ["Coquillages Sud"] = C.Buoy, ["Perles Nord"] = C.Lagoon, ["Perles Sud"] = C.Green }
	for _, plot in L.plots() do
		local m = Kit.model(market, `Stand{plot.index}`)
		m:AddTag("Stand")
		m:SetAttribute("Index", plot.index)
		local col = quarterColor[plot.quarter]
		Kit.part(m, "Plot", Vector3.new(15.6, 0.3, 23.6), plot.cf * CFrame.new(0, 0.15, 0), { Color = col, Material = Enum.Material.WoodPlanks })
		Kit.part(m, "Volume", Vector3.new(15.6, 9, 23.6), plot.cf * CFrame.new(0, 4.8, 0), { Color = col, Transparency = 0.7, CanCollide = false })
		local front = Kit.part(m, "Front", Vector3.new(15.6, 0.4, 0.6), plot.cf * CFrame.new(0, 0.5, -11.7), { Color = Color3.new(1, 1, 1), CanCollide = false })
		Kit.tag(front, `{plot.index}`)
		-- Volume de l'atelier réservé au fond (6 studs)
		Kit.part(m, "Workshop", Vector3.new(15.6, 7, 6), plot.cf * CFrame.new(0, 3.8, 8.8), { Color = Color3.fromRGB(120, 90, 60), Transparency = 0.3 })
		Kit.yield(5)
	end

	-- Repères
	local markers = Kit.folder(port, "Markers")
	Kit.marker(markers, "LobbySpawn", CFrame.lookAt(L.Spawn + Vector3.new(0, 3, 0), L.Spawn + Vector3.new(0, 3, 10)), { Tags = { "LobbySpawn" } })
	Kit.marker(markers, "ReturnSpawn", CFrame.lookAt(L.Return + Vector3.new(0, 3, 0), L.ReturnLook + Vector3.new(0, 3, 0)), { Tags = { "ReturnSpawn" } })
	local mc = L.MenuCamera
	Kit.marker(markers, "MenuCamera", CFrame.lookAt(mc.from, mc.lookAt), { Tags = { "MenuCamera" }, Attrs = { LookAt = mc.lookAt } })
	for _, berth in L.berths() do
		Kit.marker(markers, `Berth{berth.index}`, berth.cf, { Tags = { "ShuttleBerth" }, Attrs = { Index = berth.index, Dock = berth.dock } })
	end

	port.Parent = workspace
	return port
end

return Blockout
