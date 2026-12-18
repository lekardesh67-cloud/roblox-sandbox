--!strict
-- Audit de l'hôtel construit (sprint 03B, lot E). Outil Studio, jamais appelé en partie.
--
-- HotelLayout.validate contrôle les plans (graphe, portes, objectifs). Ici on construit
-- vraiment l'hôtel, graine par graine, et on mesure ce que le joueur rencontrera :
--   · temps de construction, pièces, lumières, points de butin par étage ;
--   · points de butin posés (0,6 à 1,2 au-dessus d'une surface) et jamais enfouis ;
--   · butin dans le grand espace de chaque étage, comptoir de la réception ;
--   · bureau secret : bibliothèque présente si et seulement si le plan l'a tiré ;
--   · verrière : depuis la salle de bal, on voit le ciel à travers la dalle du toit ;
--   · chemins (PathfindingService) : arrivée → escalier à chaque étage, toit → hélistation
--     et radio.
--
-- Utilisation (mode Édition, barre de commande ou MCP), dans une copie des modules :
--   local A = require(<dossier>.HotelAudit)
--   print(select(2, A.run(1, 50)))
-- La construction remplace workspace.Hotel : ne pas enregistrer la place ensuite.

local PathfindingService = game:GetService("PathfindingService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local B = require(Config:WaitForChild("Building"))
local HotelBuilder = require(script.Parent:WaitForChild("HotelBuilder"))
local HotelLayout = require(script.Parent:WaitForChild("HotelLayout"))

local HotelAudit = {}

local CELL = 16
local FH = B.FloorHeight

local function floorY(i: number): number
	return B.Origin.Y + (i - 1) * FH
end

local function filters(hotel: Instance): (RaycastParams, OverlapParams)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { hotel }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { hotel }
	return rp, op
end

-- Point où un joueur tient debout dans un module (sol libre sur 2,4 × 4,6 × 2,4)
local function standPoint(m: any, y: number, rp: RaycastParams, op: OverlapParams): Vector3?
	local O = B.Origin
	for cx = m.x0, m.x0 + m.w - 1 do
		for cz = m.z0, m.z0 + m.h - 1 do
			for _, o in { { 8, 8 }, { 5, 8 }, { 11, 8 }, { 8, 5 }, { 8, 11 }, { 4, 4 }, { 12, 12 }, { 4, 12 }, { 12, 4 } } do
				local x, z = O.X + cx * CELL + o[1], O.Z + cz * CELL + o[2]
				local hit = workspace:Raycast(Vector3.new(x, y + 6, z), Vector3.new(0, -7, 0), rp)
				if hit and hit.Position.Y <= y + 0.3 then
					local blocked = false
					for _, q in workspace:GetPartBoundsInBox(CFrame.new(x, y + 3, z), Vector3.new(2.4, 4.6, 2.4), op) do
						if q.CanCollide then
							blocked = true
							break
						end
					end
					if not blocked then
						return Vector3.new(x, hit.Position.Y + 0.5, z)
					end
				end
			end
		end
	end
	return nil
end

local function pathLength(a: Vector3, b: Vector3): number?
	local path = PathfindingService:CreatePath({ AgentRadius = 1.5, AgentHeight = 6, AgentCanJump = true })
	local ok = pcall(function()
		path:ComputeAsync(a, b)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local len, wp = 0, path:GetWaypoints()
	for k = 2, #wp do
		len += (wp[k].Position - wp[k - 1].Position).Magnitude
	end
	return len
end

-- Audit d'une graine : mesures et anomalies
function HotelAudit.seed(seed: number, withPaths: boolean?): { [string]: any }
	local t0 = os.clock()
	HotelBuilder.build(seed)
	local r: { [string]: any } = { seed = seed, time = os.clock() - t0, issues = {} }
	local hotel = workspace:FindFirstChild("Hotel") :: Instance
	local plan = HotelBuilder.currentPlan() :: any
	local rp, op = filters(hotel)
	local function issue(msg: string)
		table.insert(r.issues, msg)
	end

	local parts, lights = 0, 0
	local secretDoors = 0
	for _, d in hotel:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d.Name == "ShortcutDoor" and d:GetAttribute("Secret") then
				secretDoors += 1
			end
			-- Le décor visible compte comme support (un plateau, une nappe) : on le rend
			-- interrogeable le temps de l'audit. Débris flottants (ils dérivent) et eau : jamais support.
			local visible = d.Transparency < 0.95 and string.sub(d.Name, 1, 8) ~= "Floating" and not string.find(d.Name, "Water", 1, true)
			d.CanQuery = visible
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	r.parts, r.lights = parts, lights

	-- Points de butin
	local perFloor: { [number]: number } = {}
	local center: { [number]: number } = {}
	local reception = 0
	for _, s in CollectionService:GetTagged("LootSpawn") do
		if not s:IsDescendantOf(hotel) or not s:IsA("BasePart") then
			continue
		end
		local f = s:GetAttribute("Floor") :: number
		perFloor[f] = (perFloor[f] or 0) + 1
		local kind = s:GetAttribute("RoomKind")
		if kind == "Center" or kind == "Hall" then
			center[f] = (center[f] or 0) + 1
		elseif kind == "Reception" then
			reception += 1
		end
		local p = s.Position
		local hit = workspace:Raycast(p + Vector3.new(0, 0.3, 0), Vector3.new(0, -3, 0), rp)
		local gap = if hit then p.Y - hit.Position.Y else math.huge
		if gap < 0.55 or gap > 1.25 then
			issue(string.format("butin F%d (%.0f,%.0f) : %.2f au-dessus de %s", f, p.X, p.Z, gap, if hit then hit.Instance.Name else "rien"))
		end
		for _, q in workspace:GetPartBoundsInRadius(p, 0.3, op) do
			if q.Transparency < 0.3 then
				issue(string.format("butin F%d (%.0f,%.0f) enfoui dans %s", f, p.X, p.Z, q.Name))
				break
			end
		end
	end
	r.spots, r.center = perFloor, center
	if reception ~= 1 then
		issue(`{reception} point(s) de butin sur la réception au lieu d'un`)
	end
	for i = 1, #plan.floors - 1 do
		if not center[i] then
			issue(`étage {i} : aucun butin dans le grand espace`)
		end
	end

	-- Bureau secret
	local rare = false
	for _, f in plan.floors do
		for _, m in f.modules do
			if (m :: any).rare then
				rare = true
			end
		end
	end
	r.secret = rare
	if (secretDoors == 1) ~= rare or secretDoors > 1 then
		issue(`bureau secret : plan {rare}, {secretDoors} bibliothèque(s)`)
	end

	-- Verrière : depuis la piste de danse, le premier obstacle au-dessus est le toit vitré
	local sk = HotelLayout.SKYLIGHT
	local n = #plan.floors
	local skyFrom = Vector3.new(B.Origin.X + (sk[1] + sk[3]) / 2, floorY(n - 1) + 2, B.Origin.Z + (sk[2] + sk[4]) / 2)
	local up = workspace:Raycast(skyFrom, Vector3.new(0, 2 * FH, 0), rp)
	if up and up.Instance.Name ~= "LanternRoof" then
		issue(`verrière : vue bouchée par {up.Instance.Name}`)
	end

	-- Chemins : de l'arrivée (premier module du chemin principal) au module qui précède
	-- l'escalier ; au toit, vers l'hélistation et la radio
	if withPaths then
		r.paths = {}
		for i, f in plan.floors do
			local y = floorY(i)
			if f.roof then
				local a = f.modules[f.arrival]
				local exitP = standPoint({ x0 = a.x0, z0 = a.z0 + a.h, w = a.w, h = 1 }, y, rp, op)
				local heli = Vector3.new(B.Origin.X + B.Helipad.x, y + 0.5, B.Origin.Z + B.Helipad.z)
				local radio = Vector3.new(B.Origin.X + B.Radio.x - 3, y + 0.5, B.Origin.Z + B.Radio.z - 4)
				local lh = exitP and pathLength(exitP, heli)
				local lr = exitP and pathLength(exitP, radio)
				if not lh then
					issue("toit : hélistation inaccessible")
				end
				if not lr then
					issue("toit : radio inaccessible")
				end
				r.paths.roof = { heli = lh, radio = lr }
				continue
			end
			local mp = f.mainPath
			local from = f.modules[mp[math.min(2, #mp)]]
			local to = f.modules[mp[math.max(1, #mp - 1)]]
			local a = from and standPoint(from, y, rp, op)
			local b = to and standPoint(to, y, rp, op)
			local len = a and b and pathLength(a, b)
			if not len then
				issue(`étage {i} : pas de chemin de l'arrivée à l'escalier`)
			end
			r.paths[i] = len
			task.wait()
		end
	end
	return r
end

-- Audit de `count` graines à partir de `first` : rapport texte
function HotelAudit.run(first: number, count: number, withPaths: boolean?): (boolean, string, { any })
	local results = {}
	local bad = 0
	local tMin, tMax, tSum = math.huge, 0, 0
	local pMin, pMax, pSum = math.huge, 0, 0
	local lSum, secret = 0, 0
	local spotMin: { [number]: number } = {}
	local spotMax: { [number]: number } = {}
	local pathMax: { [any]: number } = {}
	local samples = {}
	for s = first, first + count - 1 do
		local ok, r = pcall(HotelAudit.seed, s, withPaths)
		if not ok then
			bad += 1
			table.insert(samples, `graine {s} : erreur {r}`)
			task.wait()
			continue
		end
		table.insert(results, r)
		tMin, tMax, tSum = math.min(tMin, r.time), math.max(tMax, r.time), tSum + r.time
		pMin, pMax, pSum = math.min(pMin, r.parts), math.max(pMax, r.parts), pSum + r.parts
		lSum += r.lights
		if r.secret then
			secret += 1
		end
		for f, c in r.spots do
			spotMin[f] = math.min(spotMin[f] or math.huge, c)
			spotMax[f] = math.max(spotMax[f] or 0, c)
		end
		for k, v in r.paths or {} do
			if type(v) == "number" then
				pathMax[k] = math.max(pathMax[k] or 0, v)
			end
		end
		if #r.issues > 0 then
			bad += 1
			if #samples < 12 then
				table.insert(samples, `graine {s} : {table.concat(r.issues, " ; ", 1, math.min(#r.issues, 4))}`)
			end
		end
		task.wait()
	end
	local n = math.max(1, #results)
	local out = {
		`{count} hôtels construits (graines {first} à {first + count - 1}) · {count - bad} sans anomalie`,
		string.format("  construction %.2f–%.2f s (moyenne %.2f) · pièces %d–%d (moyenne %d) · %d lumières en moyenne", tMin, tMax, tSum / n, pMin, pMax, pSum // n, lSum // n),
		`  bureau secret dans {secret} hôtels ({math.floor(secret * 100 / n + 0.5)} %)`,
	}
	local spots = {}
	for f = 1, 6 do
		if spotMin[f] then
			table.insert(spots, `{f}e {spotMin[f]}–{spotMax[f]}`)
		end
	end
	table.insert(out, `  points de butin par étage : {table.concat(spots, ", ")}`)
	if withPaths then
		local paths = {}
		for f = 1, 5 do
			if pathMax[f] then
				table.insert(paths, string.format("%de ≤ %.0f", f, pathMax[f]))
			end
		end
		table.insert(out, `  chemins arrivée → escalier (studs) : {table.concat(paths, ", ")}`)
	end
	for _, s in samples do
		table.insert(out, "  ! " .. s)
	end
	return bad == 0, table.concat(out, "\n"), results
end

return HotelAudit
