--!strict
-- Cœurs d'étage : la grande pièce centrale qui donne son identité à chaque étage fermé.
--   spa      (3e)  : bassins éclairés, transats, bar à jus, sauna
--   ruins    (4e)  : plafond effondré, gravats, éclairage de secours rouge
--   ballroom (5e)  : salle de bal, scène, piano, tables rondes, lustre
-- Les allées en croix (de porte à porte) restent toujours dégagées ; le décor occupe les quarts.

local Geo = require(script.Parent:WaitForChild("Geo"))
local Decor = require(script.Parent:WaitForChild("Decor"))

local CenterRooms = {}

type Theme = { wall: Color3, wainscot: Color3, floor: Color3, carpet: Color3, light: Color3, lightBrightness: number }
export type Style = { upper: { [string]: any }, lower: { [string]: any }, trim: Color3, sign: string, signColor: Color3 }

local GOLD = Color3.fromRGB(190, 150, 70)
local WHITE = Color3.fromRGB(236, 234, 228)

function CenterRooms.style(center: string, theme: Theme): Style
	if center == "spa" then
		return {
			upper = { Color = Color3.fromRGB(120, 165, 168), Material = Enum.Material.Marble },
			lower = { Color = Color3.fromRGB(35, 95, 100), Material = Enum.Material.Marble },
			trim = Color3.fromRGB(230, 230, 225),
			sign = "SPA · PISCINE",
			signColor = Color3.fromRGB(120, 255, 240),
		}
	elseif center == "ruins" then
		return {
			upper = { Color = Color3.fromRGB(95, 88, 85), Material = Enum.Material.Concrete },
			lower = { Color = Color3.fromRGB(70, 60, 58), Material = Enum.Material.Concrete },
			trim = Color3.fromRGB(60, 50, 45),
			sign = "DANGER · ZONE EFFONDRÉE",
			signColor = Color3.fromRGB(255, 70, 60),
		}
	else
		return {
			upper = { Color = Color3.fromRGB(110, 40, 60), Material = Enum.Material.Fabric },
			lower = { Color = Color3.fromRGB(60, 30, 25), Material = Enum.Material.Wood },
			trim = GOLD,
			sign = "SALLE DE BAL",
			signColor = Color3.fromRGB(255, 215, 130),
		}
	end
end

-- Quarts de la pièce (hors allées en croix), en coordonnées monde.
local function quadrants(a: { number }): { { number } }
	local cx, cz = (a[1] + a[3]) / 2, (a[2] + a[4]) / 2
	local lane = 5
	return {
		{ a[1] + 1, a[2] + 1, cx - lane, cz - lane }, -- SO
		{ cx + lane, a[2] + 1, a[3] - 1, cz - lane }, -- SE
		{ a[1] + 1, cz + lane, cx - lane, a[4] - 1 }, -- NO
		{ cx + lane, cz + lane, a[3] - 1, a[4] - 1 }, -- NE
	}
end

local function ceilingLight(parent: Instance, pos: Vector3, color: Color3, brightness: number, range: number, flicker: boolean?): BasePart
	local p = Geo.cylinder(parent, "CenterLight", pos, 1.2, 0.3, { Color = color, Material = Enum.Material.Neon, CanCollide = false })
	Geo.light(p, color, brightness, range)
	if flicker then
		p:AddTag("Flicker")
	end
	return p
end

---------------------------------------------------------------------------
-- Spa
---------------------------------------------------------------------------

local function pool(parent: Instance, r: { number }, y: number): { Vector3 }
	local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
	local rim = { Color = WHITE, Material = Enum.Material.Marble }
	local h = 1.1
	Geo.box(parent, "PoolBottom", Vector3.new(x0, y, z0), Vector3.new(x1, y + 0.1, z1), { Color = Color3.fromRGB(40, 150, 170), Material = Enum.Material.Marble })
	Geo.box(parent, "PoolRim", Vector3.new(x0 - 0.8, y, z0 - 0.8), Vector3.new(x1 + 0.8, y + h, z0), rim)
	Geo.box(parent, "PoolRim", Vector3.new(x0 - 0.8, y, z1), Vector3.new(x1 + 0.8, y + h, z1 + 0.8), rim)
	Geo.box(parent, "PoolRim", Vector3.new(x0 - 0.8, y, z0), Vector3.new(x0, y + h, z1), rim)
	Geo.box(parent, "PoolRim", Vector3.new(x1, y, z0), Vector3.new(x1 + 0.8, y + h, z1), rim)
	Geo.box(parent, "PoolWater", Vector3.new(x0, y + 0.1, z0), Vector3.new(x1, y + h - 0.2, z1), {
		Color = Color3.fromRGB(60, 200, 220),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		CanCollide = false,
		CastShadow = false,
	})
	local glow = Geo.box(parent, "PoolGlow", Vector3.new((x0 + x1) / 2 - 1, y + 0.1, (z0 + z1) / 2 - 1), Vector3.new((x0 + x1) / 2 + 1, y + 0.2, (z0 + z1) / 2 + 1), {
		Color = Color3.fromRGB(90, 255, 240),
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		CanCollide = false,
	}) :: Part
	Geo.light(glow, Color3.fromRGB(90, 230, 255), 2.4, 18)
	-- Échelle chromée
	Geo.box(parent, "Ladder", Vector3.new(x1 - 2, y, z0 + 0.2), Vector3.new(x1 - 1.8, y + 2.6, z0 + 0.4), { Color = Color3.fromRGB(210, 210, 215), Material = Enum.Material.Metal })
	Geo.box(parent, "Ladder", Vector3.new(x1 - 3.2, y, z0 + 0.2), Vector3.new(x1 - 3, y + 2.6, z0 + 0.4), { Color = Color3.fromRGB(210, 210, 215), Material = Enum.Material.Metal })
	return {
		Vector3.new(x0 + 2, y + 1.1, (z0 + z1) / 2), -- au fond du bassin
		Vector3.new(x1 + 0.4, y + h + 0.8, z1 + 0.4), -- sur le rebord
	}
end

local function lounger(parent: Instance, pos: Vector3, facing: number)
	local cf = CFrame.new(pos) * CFrame.Angles(0, facing, 0)
	Geo.part(parent, "LoungerFrame", Vector3.new(2.4, 0.3, 6), cf * CFrame.new(0, 0.9, 0), { Color = WHITE })
	Geo.part(parent, "LoungerBack", Vector3.new(2.4, 0.3, 2.6), cf * CFrame.new(0, 1.6, 2.6) * CFrame.Angles(math.rad(-40), 0, 0), { Color = WHITE })
	Geo.part(parent, "Towel", Vector3.new(2, 0.1, 4), cf * CFrame.new(0, 1.1, -0.5), { Color = Color3.fromRGB(60, 160, 170), Material = Enum.Material.Fabric })
	for _, dz in { -2.6, 2.4 } do
		Geo.part(parent, "LoungerLeg", Vector3.new(2.2, 0.8, 0.3), cf * CFrame.new(0, 0.4, dz), { Color = Color3.fromRGB(180, 180, 185), Material = Enum.Material.Metal })
	end
end

local function buildSpa(parent: Instance, a: { number }, y: number, height: number, theme: Theme, rng: Random): { Vector3 }
	local fy = y + 0.08
	Geo.box(parent, "SpaFloor", Vector3.new(a[1], y, a[2]), Vector3.new(a[3], fy, a[4]), { Color = Color3.fromRGB(165, 178, 178), Material = Enum.Material.Marble })
	local q = quadrants(a)
	local spots = {}
	-- Deux bassins au nord
	for _, k in { 3, 4 } do
		local r = q[k]
		for _, s in pool(parent, { r[1] + 2, r[2] + 1.5, r[3] - 2, r[4] - 1.5 }, fy) do
			table.insert(spots, s)
		end
	end
	-- Transats au sud-ouest
	local so = q[1]
	for k = 0, 3 do
		lounger(parent, Vector3.new(so[1] + 3 + k * 6, fy, so[2] + 5), 0)
	end
	table.insert(spots, Vector3.new(so[1] + 9, fy + 1.9, so[2] + 4.5))
	-- Bar à jus au sud-est
	local se = q[2]
	Geo.box(parent, "JuiceBar", Vector3.new(se[1] + 4, fy, se[2] + 2), Vector3.new(se[3] - 4, fy + 3.4, se[2] + 4.5), { Color = Color3.fromRGB(240, 240, 235), Material = Enum.Material.Marble })
	Geo.box(parent, "JuiceBarTop", Vector3.new(se[1] + 3.7, fy + 3.4, se[2] + 1.7), Vector3.new(se[3] - 3.7, fy + 3.7, se[2] + 4.8), { Color = Color3.fromRGB(60, 150, 150), Material = Enum.Material.Marble })
	for k = 0, 3 do
		local fruit = ({ Color3.fromRGB(255, 160, 40), Color3.fromRGB(120, 220, 60), Color3.fromRGB(240, 70, 90), Color3.fromRGB(255, 230, 60) })[k + 1]
		Geo.ball(parent, "Fruit", Vector3.new(se[1] + 6 + k * 1.2, fy + 4.1, se[2] + 3), 0.8, { Color = fruit })
	end
	table.insert(spots, Vector3.new(se[3] - 7, fy + 4.5, se[2] + 3.2))
	-- Sauna en bois (on peut entrer : butin à l'intérieur)
	local sx0, sz0, sx1, sz1 = se[3] - 12, se[4] - 9, se[3] - 1, se[4] - 1
	local wood = { Color = Color3.fromRGB(170, 120, 75), Material = Enum.Material.WoodPlanks }
	Geo.box(parent, "SaunaWall", Vector3.new(sx0, fy, sz1 - 0.5), Vector3.new(sx1, fy + 8, sz1), wood)
	Geo.box(parent, "SaunaWall", Vector3.new(sx1 - 0.5, fy, sz0), Vector3.new(sx1, fy + 8, sz1), wood)
	Geo.box(parent, "SaunaWall", Vector3.new(sx0, fy, sz0), Vector3.new(sx0 + 0.5, fy + 8, sz1), wood)
	Geo.box(parent, "SaunaWall", Vector3.new(sx0 + 4.5, fy, sz0), Vector3.new(sx1, fy + 8, sz0 + 0.5), wood)
	Geo.box(parent, "SaunaRoof", Vector3.new(sx0, fy + 8, sz0), Vector3.new(sx1, fy + 8.5, sz1), wood)
	Geo.box(parent, "SaunaBench", Vector3.new(sx0 + 0.5, fy, sz1 - 3), Vector3.new(sx1 - 0.5, fy + 1.6, sz1 - 0.5), wood)
	local stove = Geo.box(parent, "SaunaStove", Vector3.new(sx1 - 2.5, fy, sz0 + 1), Vector3.new(sx1 - 0.6, fy + 1.6, sz0 + 3), { Color = Color3.fromRGB(60, 60, 64), Material = Enum.Material.Slate }) :: Part
	Geo.light(stove, Color3.fromRGB(255, 120, 60), 1.8, 10)
	Geo.plate(parent, "SaunaSign", Vector3.new(sx0 + 7, fy + 6.5, sz0 - 0.1), Vector3.new(0, 0, -1), Vector2.new(4, 1), "SAUNA 90°", Color3.fromRGB(255, 170, 90), Color3.fromRGB(110, 70, 40))
	table.insert(spots, Vector3.new((sx0 + sx1) / 2, fy + 2.4, sz1 - 1.8))
	-- Palmiers en pot aux angles : palmes déployées vers la pièce, jamais dans les murs
	local acx, acz = (a[1] + a[3]) / 2, (a[2] + a[4]) / 2
	for _, p in { Vector3.new(a[1] + 2.5, fy, a[2] + 2.5), Vector3.new(a[3] - 2.5, fy, a[4] - 2.5), Vector3.new(a[1] + 2.5, fy, a[4] - 2.5) } do
		Geo.cylinder(parent, "Pot", p + Vector3.new(0, 1, 0), 1.2, 2, { Color = WHITE, Material = Enum.Material.Marble })
		Geo.cylinder(parent, "Soil", p + Vector3.new(0, 1.98, 0), 1.05, 0.1, { Color = Color3.fromRGB(60, 42, 30), Material = Enum.Material.Ground })
		Geo.box(parent, "Trunk", p + Vector3.new(-0.3, 2, -0.3), p + Vector3.new(0.3, 7, 0.3), { Color = Color3.fromRGB(120, 90, 60), Material = Enum.Material.Wood })
		local top = p + Vector3.new(0, 7.1, 0)
		local toCenter = Vector3.new(acx - p.X, 0, acz - p.Z).Unit
		for k = -2, 2 do
			local dir = CFrame.Angles(0, math.rad(k * 22), 0):VectorToWorldSpace(toCenter)
			local droop = if k == 0 then -12 else -24
			Geo.part(parent, "Frond", Vector3.new(0.7, 0.15, 3.6), CFrame.lookAt(top, top + dir) * CFrame.Angles(math.rad(droop), 0, 0) * CFrame.new(0, 0, -1.7), {
				Color = Color3.fromRGB(50, 130, 65),
				Material = Enum.Material.Grass,
				CanCollide = false,
			})
		end
	end
	-- Lumières turquoise
	for _, x in { a[1] + 12, (a[1] + a[3]) / 2, a[3] - 12 } do
		ceilingLight(parent, Vector3.new(x, y + height - 0.2, (a[2] + a[4]) / 2), Color3.fromRGB(150, 230, 255), 0.8, 20, rng:NextNumber() < 0.3)
	end
	return spots
end

---------------------------------------------------------------------------
-- Ruines
---------------------------------------------------------------------------

local function rubble(parent: Instance, center: Vector3, radius: number, rng: Random)
	for _ = 1, math.floor(radius * 2.2) do
		local off = Vector3.new(rng:NextNumber(-radius, radius), 0, rng:NextNumber(-radius, radius))
		local s = rng:NextNumber(1.2, 3.2)
		local p = Geo.part(parent, "Rubble", Vector3.new(s, s * 0.7, s * 1.1), CFrame.new(center + off + Vector3.new(0, s * 0.25, 0)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)), {
			Color = Color3.fromRGB(130, 125, 120):Lerp(Color3.fromRGB(90, 85, 80), rng:NextNumber()),
			Material = Enum.Material.Slate,
		})
		if rng:NextNumber() < 0.5 then
			p.Shape = Enum.PartType.Ball
		end
	end
end

local function buildRuins(parent: Instance, a: { number }, y: number, height: number, theme: Theme, rng: Random): { Vector3 }
	local fy = y + 0.08
	Geo.box(parent, "DustFloor", Vector3.new(a[1], y, a[2]), Vector3.new(a[3], fy, a[4]), { Color = Color3.fromRGB(105, 98, 92), Material = Enum.Material.Concrete })
	local q = quadrants(a)
	local spots = {}
	for k, r in q do
		local cx, cz = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		local w, d = r[3] - r[1], r[4] - r[2]
		-- Dalle de plafond tombée en biais : on peut passer dessous d'un côté
		local slabLen = w * 0.7
		local tilt = math.rad(if k % 2 == 0 then 22 else -22)
		Geo.part(parent, "FallenSlab", Vector3.new(slabLen, 1, d * 0.55), CFrame.new(cx, fy + slabLen / 2 * math.sin(math.abs(tilt)) + 0.4, cz) * CFrame.Angles(0, 0, tilt), {
			Color = Color3.fromRGB(125, 120, 114),
			Material = Enum.Material.Concrete,
		})
		-- Fers à béton qui dépassent
		for _ = 1, 4 do
			Geo.part(parent, "Rebar", Vector3.new(0.15, rng:NextNumber(2, 4), 0.15), CFrame.new(cx + rng:NextNumber(-w / 3, w / 3), fy + rng:NextNumber(2, 5), cz + rng:NextNumber(-d / 4, d / 4)) * CFrame.Angles(rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-0.8, 0.8)), {
				Color = Color3.fromRGB(110, 60, 40),
				Material = Enum.Material.CorrodedMetal,
				CanCollide = false,
			})
		end
		rubble(parent, Vector3.new(r[1] + 3, fy, (k <= 2) and r[2] + 3 or r[4] - 3), 2.5, rng)
		-- Meubles renversés
		Geo.part(parent, "OverturnedTable", Vector3.new(5, 0.4, 3), CFrame.new(r[3] - 4, fy + 1.4, cz) * CFrame.Angles(math.rad(70), rng:NextNumber(-0.4, 0.4), 0), {
			Color = Color3.fromRGB(90, 60, 45),
			Material = Enum.Material.Wood,
		})
		table.insert(spots, Vector3.new(r[3] - 2.5, fy + 0.8, (k <= 2) and r[2] + 2 or r[4] - 2))
		table.insert(spots, Vector3.new(cx + (if k % 2 == 0 then -w * 0.28 else w * 0.28), fy + 0.8, cz))
	end
	-- Trou dans le plafond : poutre pendante et câbles électriques
	local cx, cz = (a[1] + a[3]) / 2, (a[2] + a[4]) / 2
	Geo.part(parent, "HangingBeam", Vector3.new(1.2, 1.2, 16), CFrame.new(cx + 10, y + height - 4, cz) * CFrame.Angles(math.rad(25), 0, 0), {
		Color = Color3.fromRGB(80, 70, 65),
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	for k = 0, 2 do
		local spark = Geo.part(parent, "LiveWire", Vector3.new(0.12, 5, 0.12), CFrame.new(cx - 14 + k * 14, y + height - 2.5, cz + 6) * CFrame.Angles(0, 0, math.rad(15)), {
			Color = Color3.fromRGB(255, 200, 80),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local fx = Instance.new("Sparkles")
		fx.SparkleColor = Color3.fromRGB(255, 210, 120)
		fx.Parent = spark
		spark:AddTag("Flicker")
	end
	-- Poussière en suspension
	local dust = Geo.part(parent, "DustEmitter", Vector3.new(a[3] - a[1], 1, a[4] - a[2]), CFrame.new(cx, y + height - 1, cz), { Transparency = 1, CanCollide = false, CanQuery = false })
	local e = Instance.new("ParticleEmitter")
	e.Rate = 25
	e.Lifetime = NumberRange.new(6, 9)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Size = NumberSequence.new(0.25)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(200, 190, 175))
	e.Parent = dust
	-- Éclairage de secours rouge qui clignote
	for _, x in { a[1] + 8, a[3] - 8 } do
		for _, z in { a[2] + 3, a[4] - 3 } do
			local lamp = Geo.box(parent, "EmergencyLight", Vector3.new(x - 0.6, y + height - 2.2, z - 0.3), Vector3.new(x + 0.6, y + height - 1.6, z + 0.3), {
				Color = Color3.fromRGB(255, 40, 30),
				Material = Enum.Material.Neon,
				CanCollide = false,
			}) :: Part
			Geo.light(lamp, Color3.fromRGB(255, 40, 30), 2.2, 20)
			lamp:AddTag("Flicker")
		end
	end
	return spots
end

---------------------------------------------------------------------------
-- Salle de bal
---------------------------------------------------------------------------

local function roundTable(parent: Instance, pos: Vector3, rng: Random)
	Geo.cylinder(parent, "TableCloth", pos + Vector3.new(0, 1.5, 0), 2.6, 3, { Color = WHITE, Material = Enum.Material.Fabric })
	Geo.cylinder(parent, "TableTop", pos + Vector3.new(0, 3.05, 0), 2.7, 0.15, { Color = WHITE, Material = Enum.Material.Fabric })
	local candle = Geo.cylinder(parent, "Candle", pos + Vector3.new(0, 3.6, 0), 0.15, 0.9, { Color = Color3.fromRGB(255, 240, 210), Material = Enum.Material.Neon, CanCollide = false })
	Geo.light(candle, Color3.fromRGB(255, 190, 120), 1.2, 9)
	if rng:NextNumber() < 0.4 then
		candle:AddTag("Flicker")
	end
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local cp = pos + Vector3.new(math.cos(ang) * 3.8, 0, math.sin(ang) * 3.8)
		local cf = CFrame.lookAt(cp, pos) * CFrame.Angles(0, 0, if rng:NextNumber() < 0.15 then math.rad(80) else 0)
		Geo.part(parent, "ChairSeat", Vector3.new(1.6, 0.3, 1.6), cf * CFrame.new(0, 1.6, 0), { Color = GOLD, Material = Enum.Material.Metal })
		Geo.part(parent, "ChairBack", Vector3.new(1.6, 2.2, 0.25), cf * CFrame.new(0, 2.8, 0.7), { Color = Color3.fromRGB(120, 30, 50), Material = Enum.Material.Fabric })
	end
end

local function buildBallroom(parent: Instance, a: { number }, y: number, height: number, theme: Theme, rng: Random): { Vector3 }
	local fy = y + 0.08
	Geo.box(parent, "Parquet", Vector3.new(a[1], y, a[2]), Vector3.new(a[3], fy, a[4]), { Color = Color3.fromRGB(150, 100, 60), Material = Enum.Material.WoodPlanks })
	local cx, cz = (a[1] + a[3]) / 2, (a[2] + a[4]) / 2
	-- Piste de danse en damier au centre
	for i = -3, 2 do
		for j = -2, 1 do
			local dark = (i + j) % 2 == 0
			Geo.box(parent, "DanceTile", Vector3.new(cx + i * 3, fy, cz + j * 3), Vector3.new(cx + i * 3 + 3, fy + 0.04, cz + j * 3 + 3), {
				Color = if dark then Color3.fromRGB(30, 28, 35) else Color3.fromRGB(235, 225, 200),
				Material = Enum.Material.Marble,
			})
		end
	end
	local q = quadrants(a)
	local spots = {}
	-- Scène au nord-est avec rideaux et piano à queue
	local ne = q[4]
	Geo.box(parent, "Stage", Vector3.new(ne[1] + 2, fy, ne[2] + 3), Vector3.new(ne[3], fy + 1.8, ne[4]), { Color = Color3.fromRGB(60, 35, 25), Material = Enum.Material.Wood })
	for k = 0, 1 do
		Geo.box(parent, "StageStep", Vector3.new(ne[1] + 2 + k * 0.01, fy, ne[2] + 1.6 - k * 0), Vector3.new(ne[1] + 8, fy + 0.9, ne[2] + 3), { Color = Color3.fromRGB(60, 35, 25), Material = Enum.Material.Wood })
	end
	Geo.box(parent, "Curtain", Vector3.new(ne[1] + 2, fy + 1.8, ne[4] - 0.8), Vector3.new(ne[3], y + height - 0.5, ne[4]), { Color = Color3.fromRGB(140, 20, 35), Material = Enum.Material.Fabric })
	-- Piano à queue de profil sur la scène, clavier tourné vers le micro (ouest)
	local pianoPos = Vector3.new(ne[3] - 9.5, fy + 1.8, ne[2] + 8.5)
	Decor.grandPiano(parent, CFrame.lookAt(pianoPos, pianoPos + Vector3.new(-1, 0, 0)))
	Geo.box(parent, "Microphone", Vector3.new(ne[1] + 6, fy + 1.8, ne[2] + 6), Vector3.new(ne[1] + 6.2, fy + 6.5, ne[2] + 6.2), { Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal })
	local spotlight = Geo.box(parent, "StageLight", Vector3.new(ne[1] + 8, y + height - 1, ne[2] + 6), Vector3.new(ne[1] + 9, y + height - 0.4, ne[2] + 7), { Color = Color3.fromRGB(255, 220, 170), Material = Enum.Material.Neon, CanCollide = false }) :: Part
	local sl = Instance.new("SpotLight")
	sl.Face = Enum.NormalId.Bottom
	sl.Angle = 50
	sl.Range = 20
	sl.Brightness = 2
	sl.Color = Color3.fromRGB(255, 200, 150)
	sl.Parent = spotlight
	table.insert(spots, Vector3.new(ne[3] - 11.7, fy + 4.4, ne[2] + 8.5)) -- sur le banc du piano
	table.insert(spots, Vector3.new(ne[1] + 5, fy + 2.6, ne[4] - 3))
	-- Tables rondes dans les trois autres quarts
	for _, k in { 1, 2, 3 } do
		local r = q[k]
		local tx = { r[1] + 6, r[3] - 6 }
		local tz = (r[2] + r[4]) / 2
		for _, x in tx do
			roundTable(parent, Vector3.new(x, fy, tz), rng)
		end
		table.insert(spots, Vector3.new(tx[rng:NextInteger(1, 2)] + 0.8, fy + 3.9, tz + 0.6))
	end
	-- Bar à champagne au sud-ouest, contre le mur
	local so = q[1]
	Geo.box(parent, "ChampagneBar", Vector3.new(so[1], fy, so[2]), Vector3.new(so[1] + 12, fy + 3.6, so[2] + 2), { Color = Color3.fromRGB(40, 25, 20), Material = Enum.Material.Wood })
	for k = 0, 4 do
		Geo.cylinder(parent, "Bottle", Vector3.new(so[1] + 2 + k * 2, fy + 4.4, so[2] + 1), 0.3, 1.6, { Color = Color3.fromRGB(30, 80, 40), Material = Enum.Material.Glass })
	end
	table.insert(spots, Vector3.new(so[1] + 11, fy + 4.5, so[2] + 1))
	-- Grand lustre central et appliques dorées
	Decor.chandelier(parent, Vector3.new(cx, y + height - 6.5, cz))
	for _, x in { a[1] + 8, a[3] - 8 } do
		for _, z in { a[2] + 0.8, a[4] - 0.8 } do
			local sconce = Geo.ball(parent, "Sconce", Vector3.new(x, y + 7, z), 0.8, { Color = Color3.fromRGB(255, 220, 160), Material = Enum.Material.Neon, CanCollide = false })
			Geo.light(sconce, Color3.fromRGB(255, 200, 140), 1.4, 14)
		end
	end
	return spots
end

function CenterRooms.build(center: string, parent: Instance, a: { number }, y: number, height: number, theme: Theme, rng: Random): { Vector3 }
	if center == "spa" then
		return buildSpa(parent, a, y, height, theme, rng)
	elseif center == "ruins" then
		return buildRuins(parent, a, y, height, theme, rng)
	elseif center == "ballroom" then
		return buildBallroom(parent, a, y, height, theme, rng)
	end
	return {}
end

return CenterRooms
