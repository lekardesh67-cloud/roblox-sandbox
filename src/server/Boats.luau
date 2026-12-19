--!strict
-- Bateaux de Récup & Fils, construits en pièces : navettes du port (file d'attente vers
-- l'hôtel) et bateau de Récup qui attend l'équipe devant l'hôtel (lieu partie).
-- Repère local : y = 0 à la ligne de flottaison, proue vers -Z, poupe (embarquement) vers +Z.
-- Pièces nommées utiles : Deck (pont, pivot), Board (zone d'embarquement), StatusSign (navettes).

local Geo = require(script.Parent:WaitForChild("Geo"))

local Boats = {}

export type Options = {
	hull: Color3,
	label: string,
	number: number?, -- numéro peint sur la coque et sur le panneau
	sign: boolean?, -- panneau d'état au-dessus de la poupe (navettes)
}

local W = 9 -- largeur de coque
local HULL_BOTTOM = -1.8
local HULL_TOP = 1.2
local STERN = 9
local BOW = -7 -- début de l'étrave
local BOW_LEN = 5
local DECK_TOP = HULL_TOP + 0.2

local WOOD = Color3.fromRGB(120, 86, 58)
local WHITE = Color3.fromRGB(232, 230, 222)
local DARK = Color3.fromRGB(34, 36, 40)
local STEEL = Color3.fromRGB(120, 124, 130)

function Boats.build(parent: Instance, name: string, cf: CFrame, opts: Options): Model
	local m = Instance.new("Model")
	m.Name = name
	local function p(n: string, size: Vector3, local_: CFrame, props: { [string]: any }?): Part
		return Geo.part(m, n, size, cf * local_, props)
	end
	local hullProps = { Color = opts.hull, Material = Enum.Material.Metal }
	local hullH = HULL_TOP - HULL_BOTTOM
	local hullY = (HULL_TOP + HULL_BOTTOM) / 2

	-- Coque et étrave (deux coins qui se rejoignent dans l'axe)
	p("Hull", Vector3.new(W, hullH, STERN - BOW), CFrame.new(0, hullY, (STERN + BOW) / 2), hullProps)
	local bowZ = BOW - BOW_LEN / 2
	for _, s in { -1, 1 } do
		local wedge = p("Bow", Vector3.new(hullH, W / 2, BOW_LEN), CFrame.new(s * W / 4, hullY, bowZ) * CFrame.Angles(0, 0, math.rad(-90 * s)), hullProps)
		wedge.Shape = Enum.PartType.Wedge
	end
	-- Liseré blanc et ligne de flottaison sombre
	p("Stripe", Vector3.new(W + 0.06, 0.35, STERN - BOW + 0.06), CFrame.new(0, HULL_TOP - 0.45, (STERN + BOW) / 2), { Color = WHITE, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	p("Waterline", Vector3.new(W + 0.06, 0.5, STERN - BOW + 0.06), CFrame.new(0, 0.05, (STERN + BOW) / 2), { Color = DARK, Material = Enum.Material.SmoothPlastic, CanCollide = false })

	-- Pont en lattes
	local deck = p("Deck", Vector3.new(W - 0.6, 0.2, STERN - BOW - 0.4), CFrame.new(0, HULL_TOP + 0.1, (STERN + BOW) / 2), { Color = WOOD, Material = Enum.Material.WoodPlanks })
	m.PrimaryPart = deck

	-- Bastingage : flancs, poupe ouverte au centre pour monter à bord
	local railProps = { Color = WHITE, Material = Enum.Material.Metal }
	for _, s in { -1, 1 } do
		p("Rail", Vector3.new(0.3, 1.2, STERN - BOW), CFrame.new(s * (W / 2 - 0.15), DECK_TOP + 0.6, (STERN + BOW) / 2), railProps)
		p("RailTop", Vector3.new(0.45, 0.15, STERN - BOW), CFrame.new(s * (W / 2 - 0.15), DECK_TOP + 1.27, (STERN + BOW) / 2), { Color = WOOD, Material = Enum.Material.Wood })
		p("SternRail", Vector3.new(2.6, 1.2, 0.3), CFrame.new(s * (W / 2 - 1.3), DECK_TOP + 0.6, STERN - 0.15), railProps)
		-- Pneus d'amarrage
		for k = 0, 2 do
			local tire = p("Fender", Vector3.new(0.5, 1.3, 1.3), CFrame.new(s * (W / 2 + 0.25), 0.6, BOW + 3 + k * 5), { Color = Color3.fromRGB(28, 28, 30), Material = Enum.Material.Rubber, CanCollide = false })
			tire.Shape = Enum.PartType.Cylinder
		end
		-- Bancs des passagers
		p("Bench", Vector3.new(1.4, 0.25, 7), CFrame.new(s * (W / 2 - 1.1), DECK_TOP + 1.1, 3.5), { Color = WOOD, Material = Enum.Material.Wood })
		p("BenchLeg", Vector3.new(1.2, 1, 0.3), CFrame.new(s * (W / 2 - 1.1), DECK_TOP + 0.5, 0.6), { Color = STEEL, Material = Enum.Material.Metal })
		p("BenchLeg", Vector3.new(1.2, 1, 0.3), CFrame.new(s * (W / 2 - 1.1), DECK_TOP + 0.5, 6.4), { Color = STEEL, Material = Enum.Material.Metal })
	end

	-- Cabine de pilotage à l'avant, ouverte vers l'arrière
	local cab0, cab1 = BOW - 0.2, BOW + 5
	local cabW = W - 1.8
	local paint = { Color = WHITE, Material = Enum.Material.SmoothPlastic }
	local glass = { Color = Color3.fromRGB(110, 150, 170), Material = Enum.Material.Glass, Transparency = 0.45, Reflectance = 0.2, CastShadow = false }
	p("CabFront", Vector3.new(cabW, 2, 0.3), CFrame.new(0, DECK_TOP + 1, cab0), paint)
	p("Windshield", Vector3.new(cabW, 1.9, 0.15), CFrame.new(0, DECK_TOP + 2.95, cab0 + 0.2) * CFrame.Angles(math.rad(-12), 0, 0), glass)
	for _, s in { -1, 1 } do
		p("CabSide", Vector3.new(0.3, 2, cab1 - cab0), CFrame.new(s * cabW / 2, DECK_TOP + 1, (cab0 + cab1) / 2), paint)
		p("CabWindow", Vector3.new(0.15, 1.9, cab1 - cab0 - 0.6), CFrame.new(s * cabW / 2, DECK_TOP + 2.95, (cab0 + cab1) / 2), glass)
		p("CabPost", Vector3.new(0.3, 2, 0.3), CFrame.new(s * cabW / 2, DECK_TOP + 2.95, cab1 - 0.15), paint)
		p("CabPost", Vector3.new(0.3, 2, 0.3), CFrame.new(s * cabW / 2, DECK_TOP + 2.95, cab0 + 0.15), paint)
	end
	p("CabRoof", Vector3.new(cabW + 0.6, 0.3, cab1 - cab0 + 0.8), CFrame.new(0, DECK_TOP + 4.05, (cab0 + cab1) / 2), { Color = opts.hull, Material = Enum.Material.Metal })
	p("Console", Vector3.new(2.4, 1.6, 0.8), CFrame.new(0, DECK_TOP + 0.8, cab0 + 0.7), { Color = DARK, Material = Enum.Material.Metal })
	local wheel = p("Wheel", Vector3.new(0.15, 1, 1), CFrame.new(0, DECK_TOP + 1.9, cab0 + 1.15) * CFrame.Angles(0, math.rad(90), math.rad(-25)), { Color = WOOD, Material = Enum.Material.Wood })
	wheel.Shape = Enum.PartType.Cylinder

	-- Fanal sur le toit (seule lumière du bateau)
	local lamp = p("Lantern", Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, DECK_TOP + 4.5, (cab0 + cab1) / 2), { Color = Color3.fromRGB(255, 210, 140), Material = Enum.Material.Neon, CanCollide = false })
	lamp.Shape = Enum.PartType.Ball
	Geo.light(lamp, Color3.fromRGB(255, 200, 130), 2.2, 18)
	p("Mast", Vector3.new(0.15, 2.2, 0.15), CFrame.new(0.9, DECK_TOP + 5.2, (cab0 + cab1) / 2), { Color = STEEL, Material = Enum.Material.Metal, CanCollide = false })
	local beacon = p("MastLight", Vector3.new(0.35, 0.35, 0.35), CFrame.new(0.9, DECK_TOP + 6.35, (cab0 + cab1) / 2), { Color = Color3.fromRGB(255, 70, 60), Material = Enum.Material.Neon, CanCollide = false })
	beacon.Shape = Enum.PartType.Ball

	-- Nom peint sur les deux flancs
	local label = if opts.number then `{opts.label} · {opts.number}` else opts.label
	for _, s in { -1, 1 } do
		local at = (cf * CFrame.new(s * (W / 2 + 0.12), 0.65, 1)).Position
		Geo.plate(m, "HullName", at, cf:VectorToWorldSpace(Vector3.new(s, 0, 0)), Vector2.new(7, 0.9), label, WHITE, opts.hull)
	end

	-- Zone d'embarquement (invisible) : le pont arrière, derrière la cabine
	local board = p("Board", Vector3.new(W - 1, 6, STERN - cab1), CFrame.new(0, DECK_TOP + 3, (cab1 + STERN) / 2), { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	board.CastShadow = false

	-- Panneau d'état au-dessus de la poupe, lisible depuis le quai
	if opts.sign then
		local poleProps = { Color = DARK, Material = Enum.Material.Metal }
		for _, s in { -1, 1 } do
			p("SignPole", Vector3.new(0.25, 4.6, 0.25), CFrame.new(s * 3, DECK_TOP + 2.3, STERN - 0.5), poleProps)
		end
		local signAt = (cf * CFrame.new(0, DECK_TOP + 5.2, STERN - 0.5)).Position
		local sign = Geo.plate(m, "StatusSign", signAt, cf:VectorToWorldSpace(Vector3.new(0, 0, 1)), Vector2.new(6.8, 2), "", Color3.fromRGB(255, 240, 200), Color3.fromRGB(24, 26, 30))
		local back = Geo.part(m, "SignBack", Vector3.new(7, 2.2, 0.15), sign.CFrame * CFrame.new(0, 0, 0.18), poleProps)
		back.CanCollide = false
	end

	m.WorldPivot = cf
	m.Parent = parent
	return m
end

return Boats
