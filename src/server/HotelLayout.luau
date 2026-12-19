--!strict
-- Plans écrits du Grand Hôtel Marée (sprint 03B). Logique pure : aucune Instance.
--
-- 70 % d'architecture écrite, 30 % de variation. Chaque étage est dessiné ci-dessous en
-- ASCII, vue de dessus, façade d'entrée (Sud, z = 0) EN HAUT, une case = 16 studs.
-- Les dessins sont les mêmes que dans docs/sprint03b/ARCHITECTURE.md.
--
--   Case : code de 1 à 3 caractères = module (deux cases voisines du même code, séparées
--          par un espace, forment un seul module).
--   Bord vertical (1 caractère) / horizontal (3 caractères) :
--     |  ---  mur              (espace)  même module
--     o   o   ouvert sans mur   .    .   passage de couloir (largeur de la bande)
--     w   w   arche             d   -d-  porte simple (6 studs)
--     D  -D-  porte double (12) ?   -?-  porte communicante, tirée par la graine
--     > < -v- -^-  porte de service à sens unique, tirée (s'ouvre depuis la case d'où
--                  part la flèche : > depuis l'Ouest, < depuis l'Est, v depuis le Sud
--                  (case du haut du dessin), ^ depuis le Nord)
--
-- La graine ne change que : l'attribution des pièces « tirées », les portes ?, au plus une
-- porte de service par étage, la pièce rare, la chambre barricadée. Les espaces, les
-- circulations, les repères, les escaliers et les sorties sont fixes.
--
-- HotelLayout.generate émet le même contrat Plan que FloorPlan (modules, liaisons, grille,
-- arrivée, escalier, repère, terrasse, raccourci, chemin principal) : HotelBuilder, Doors,
-- Monster, Vaults et Objectives s'en servent sans changement de contrat.

local FloorPlan = require(script.Parent:WaitForChild("FloorPlan"))

local HotelLayout = {}

local COLS, ROWS, CELL = FloorPlan.COLS, FloorPlan.ROWS, FloorPlan.CELL
local DIR = FloorPlan.DIR
local OPP = FloorPlan.OPP

HotelLayout.VERSION = "03B"
HotelLayout.ROOM_DOOR = 6
HotelLayout.DOUBLE_DOOR = 12
-- Verrière de la salle de bal : trémie dans la dalle du toit (x0, z0, x1, z1 en studs)
HotelLayout.SKYLIGHT = { 52, 62, 76, 82 }

local function key(x: number, z: number): number
	return x * 16 + z
end
local function unkey(k: number): (number, number)
	return k // 16, k % 16
end

---------------------------------------------------------------------------
-- Répertoires de pièces « tirées »
---------------------------------------------------------------------------

local POOLS: { [string]: { { string } } } = {
	-- { libellé, style }
	lobby = {
		{ "Boutique", "boutique" },
		{ "Salle des coffres", "safeDeposit" },
		{ "Vestiaire", "cloakroom" },
		{ "Salon de coiffure", "barber" },
		{ "Conciergerie", "office" },
		{ "Standard téléphonique", "switchboard" },
		{ "Bureau de change", "office" },
		{ "Fumoir", "smoking" },
	},
	spa = {
		{ "Salle de massage", "massage" },
		{ "Salon de beauté", "beauty" },
		{ "Infirmerie", "infirmary" },
	},
}

---------------------------------------------------------------------------
-- Plans
---------------------------------------------------------------------------

type Spec = {
	kind: string,
	label: string?,
	style: string?,
	pool: string?,
	band: number?,
	facing: string?,
	numbered: boolean?,
	rare: { chance: number, label: string, style: string, secretFrom: string }?,
}

type Template = {
	name: string,
	plan: { string },
	legend: { [string]: Spec },
	arrival: string,
	stair: string?,
	landmark: string,
	center: string,
	terrace: string?,
	voids: { { number } }?,
	marks: { [string]: { [string]: number } }?,
}

local function R(label: string, style: string, extra: { [string]: any }?): Spec
	local s: any = { kind = "Room", label = label, style = style }
	for k, v in extra or {} do
		s[k] = v
	end
	return s
end

local CHAMBRE: Spec = { kind = "Room", label = "Chambre", style = "bedroom", numbered = true }
local LOBBY: Spec = { kind = "Room", pool = "lobby" }
local SPA: Spec = { kind = "Room", pool = "spa" }
local CORR: Spec = { kind = "Corridor", band = 10 }
local GALLERY: Spec = { kind = "Gallery", label = "Galerie" }

local TEMPLATES: { [number]: Template } = {
	-- Étage 1 · Grand Hall ----------------------------------------------------
	{
		name = "Grand Hall",
		center = "hall",
		plan = {
			"+---+---+---+---+---+---+---+---+",
			"|r1 dc1 DH   H   H   H  Dc2 dr5 |",
			"+-?-+   +   +   +   +   +   +-?-+",
			"|r2 dc1 |H   H   H   H  |c2 dr6 |",
			"+-?-+   +   + o + o +   +   +-?-+",
			"|r3 dc1 |H  oST  ST oH  |c2 dr7 |",
			"+-?-+   +   +   +   +   +   +-?-+",
			"|r4 dc1 |H  oST  ST oH  |c2 dBO |",
			"+-?-+-d-+ w +---+---+ w +-d-+-?-+",
			"|BA  BA DG   G   G   G  DSA  SA |",
			"+   +   +-d-+ w + w +-d-+   +   +",
			"|BA  BA |DI |LF  LF |BG |SA  SA |",
			"+---+---+---+---+---+---+---+---+",
		},
		legend = {
			H = { kind = "Landmark", label = "Grand Hall", style = "grandHall" },
			ST = { kind = "Stair", style = "grandStair", facing = "S" },
			G = { kind = "Gallery", label = "Galerie nord" },
			c1 = CORR,
			c2 = CORR,
			r1 = LOBBY,
			r2 = LOBBY,
			r3 = LOBBY,
			r4 = LOBBY,
			r5 = LOBBY,
			r6 = LOBBY,
			r7 = LOBBY,
			BO = R("Bureau de la réception", "office"),
			BA = R("Bar américain", "bar"),
			SA = R("Jardin d'hiver", "winterGarden"),
			DI = R("Bureau du directeur", "director"),
			LF = R("Ascenseurs", "lifts"),
			BG = R("Bagagerie", "luggage"),
		},
		arrival = "H",
		stair = "ST",
		landmark = "H",
		marks = {
			-- porte d'entrée (façade Sud) et premier pas dans le hall
			Entrance = { x = 64, z = 0 },
		},
	},
	-- Étage 2 · Mezzanine et chambres ------------------------------------------
	{
		name = "Mezzanine",
		center = "mezzanine",
		plan = {
			"+---+---+---+---+---+---+---+---+",
			"|r1 dc1 DM   M   M   M  Dc2 dr6 |",
			"+-?-+   +   +   +   +   +   +-?-+",
			"|r2 dc1 |M   M   M   M  |c2 dr7 |",
			"+-?-+   +   + o + o +   +   +-?-+",
			"|r3 dc1 |M  oAR  AR oM  |c2 dr8 |",
			"+-?-+   +   +   +   +   +   +-?-+",
			"|r4 dc1 |M  oAR  AR oM  |c2 dr9 |",
			"+-?-+   + o + o + o + o +   +-?-+",
			"|r5 dc1 .G   G   G   G  .c2 dra |",
			"+-?-+-d-+-d-+-d-+-d-+ o +---+---+",
			"|SU  SU |LI |rb |OF >P5 oS2  S2 |",
			"+---+---+---+---+---+---+---+---+",
		},
		legend = {
			M = { kind = "Landmark", label = "Mezzanine", style = "mezzanine" },
			AR = { kind = "Arrival" },
			G = { kind = "Gallery", label = "Galerie nord" },
			c1 = CORR,
			c2 = CORR,
			r1 = CHAMBRE,
			r2 = CHAMBRE,
			r3 = CHAMBRE,
			r4 = CHAMBRE,
			r5 = CHAMBRE,
			r6 = CHAMBRE,
			r7 = CHAMBRE,
			r8 = CHAMBRE,
			r9 = CHAMBRE,
			ra = CHAMBRE,
			rb = CHAMBRE,
			SU = R("Suite familiale", "familySuite", { numbered = true }),
			LI = R("Lingerie", "linen"),
			OF = R("Office d'étage", "housekeeping"),
			P5 = { kind = "Palier" },
			S2 = { kind = "Stair", facing = "W" },
		},
		arrival = "AR",
		stair = "S2",
		landmark = "M",
		-- vide de la nef au-dessus du hall (la passerelle Sud longe la façade)
		voids = { { 48, 8, 80, 32 } },
		marks = {
			GroomCameo = { x = 64, z = 69, lookX = 0, lookZ = -1 },
		},
	},
	-- Étage 3 · Piscine et spa ---------------------------------------------------
	{
		name = "Piscine",
		center = "pool",
		plan = {
			"+---+---+---+---+---+---+---+---+",
			"|V1 dc1 |PO  PO  PO |TE ?BT  BT |",
			"+-?-+   +   +   +   +-d-+   +   +",
			"|V2 dc1 |PO  PO  PO  PO DBT  BT |",
			"+-?-+   +   +   +   +   +-d-+---+",
			"|HM dc1 DPO  PO  PO  PO Dc2 dM1 |",
			"+-?-+   +   +   +   +   +   +-?-+",
			"|SA dc1 |PO  PO  PO  PO |c2 dM2 |",
			"+-?-+ . +---+ w + w +---+ . +---+",
			"|TC dG   G   G   G   G   G  dLI |",
			"+---+---+ w +-d-+---+ o +---+---+",
			"|S3  S3 oVI |MC  MC |P  oAR  AR |",
			"+---+---+---+---+---+---+---+---+",
		},
		legend = {
			PO = { kind = "Landmark", label = "Piscine", style = "pool" },
			TE = { kind = "Terrace", label = "Terrasse", style = "terrace" },
			BT = R("Bar tropical", "tropicalBar"),
			V1 = R("Vestiaires dames", "lockers"),
			V2 = R("Vestiaires messieurs", "lockers"),
			HM = R("Hammam", "hammam"),
			SA = R("Sauna", "sauna"),
			M1 = SPA,
			M2 = SPA,
			LI = R("Réserve de serviettes", "linen"),
			TC = R("Local technique", "technical"),
			MC = R("Machinerie de la piscine", "machinery"),
			G = { kind = "Gallery", label = "Galerie du spa" },
			c1 = CORR,
			c2 = CORR,
			VI = { kind = "Palier", label = "Accès VIP", style = "vip" },
			S3 = { kind = "Stair", facing = "E" },
			P = { kind = "Palier" },
			AR = { kind = "Arrival" },
		},
		arrival = "AR",
		stair = "S3",
		landmark = "PO",
		terrace = "TE",
		marks = {
			-- tableau électrique : mur Nord du local technique, face au Sud
			FuseBox = { x = 8, z = 79.1, lookX = 0, lookZ = -1 },
			-- futur incident : la remise sous tension fait céder une canalisation
			FloodIncident = { x = 64, z = 88 },
		},
	},
	-- Étage 4 · Restaurant et cuisines ---------------------------------------------
	{
		name = "Restaurant",
		center = "restaurant",
		plan = {
			"+---+---+---+---+---+---+---+---+",
			"|SP dRS  RS  RS  RS  RS |OF |S4 |",
			"+   +   +   +   +   +   +   +   +",
			"|SP |RS  RS  RS  RS  RS dOF |S4 |",
			"+-?-+-D-+---+-d-+-d-+---+-d-+ o +",
			"|BA dc1 dCU  CU  CU  CU dc2 .P4 |",
			"+-?-+   +   +   +   +   +   +---+",
			"|VE dc1 |CU  CU  CU  CU |c2 dPL |",
			"+-?-+ . +-d-+---+---+-d-+ . +---+",
			"|CA dG   G   G   G   G   G  dCF |",
			"+---+---+ o +-d-+-d-+-d-+---+   +",
			"|AR  AR oP  |EP |RE |EC  EC >CF |",
			"+---+---+---+---+---+---+---+---+",
		},
		legend = {
			RS = { kind = "Landmark", label = "Restaurant", style = "restaurant" },
			CU = R("Cuisines", "kitchen"),
			OF = R("Office", "pantry"),
			SP = R("Salon privé", "privateDining"),
			BA = R("Fumoir", "smoking"),
			VE = R("Vestiaire du personnel", "lockers"),
			CA = R("Cave à vins", "wineCellar"),
			EP = R("Épicerie fine", "grocery"),
			RE = R("Réserve sèche", "storage"),
			EC = R("Économat", "storage"),
			CF = R("Chambre froide", "coldRoom"),
			PL = R("Plonge", "dishwash"),
			G = { kind = "Gallery", label = "Galerie de service" },
			c1 = CORR,
			c2 = CORR,
			P = { kind = "Palier" },
			P4 = { kind = "Palier" },
			S4 = { kind = "Stair", facing = "N" },
			AR = { kind = "Arrival" },
		},
		arrival = "AR",
		stair = "S4",
		landmark = "RS",
	},
	-- Étage 5 · Suites présidentielles -----------------------------------------------
	{
		name = "Suites",
		center = "ballroom",
		plan = {
			"+---+---+---+---+---+---+---+---+",
			"|S5 |SA  SA ?GA  GA ?SB  SB |AR |",
			"+   +   +   +   +   +   +   +   +",
			"|S5 |SA  SA |GA  GA |SB  SB |AR |",
			"+ o +---+-d-+ w + w +-d-+---+ o +",
			"|P5 oG   G   G   G   G   G  oP  |",
			"+---+-d-+---+-D-+-D-+---+-d-+---+",
			"|SC  SC ?BR  BR  BR  BR |BU  BU |",
			"+   +   +   +   +   +   +-d-+---+",
			"|SC  SC |BR  BR  BR  BR ?SD  SD |",
			"+-d-+-d-+   +   +   +   +   +   +",
			"|CO |AN ?BR  BR  BR  BR |SD  SD |",
			"+---+---+---+---+---+---+---+---+",
		},
		legend = {
			BR = { kind = "Landmark", label = "Salle de bal", style = "ballroom" },
			SA = R("Suite présidentielle", "suite", { numbered = true }),
			SB = R("Suite impériale", "suite", { numbered = true }),
			SC = R("Suite royale", "suite", { numbered = true }),
			SD = R("Suite des ambassadeurs", "suite", { numbered = true }),
			GA = R("Galerie d'art", "artGallery"),
			BU = R("Bureau du propriétaire", "study"),
			AN = R("Cabinet des antiquités", "antiques"),
			CO = R("Salle des coffres", "vault", {
				rare = { chance = 0.35, label = "Bureau secret", style = "secretOffice", secretFrom = "SC" },
			}),
			G = { kind = "Gallery", label = "Grande galerie" },
			P5 = { kind = "Palier" },
			P = { kind = "Palier" },
			S5 = { kind = "Stair", facing = "N" },
			AR = { kind = "Arrival" },
		},
		arrival = "AR",
		stair = "S5",
		landmark = "BR",
	},
}
HotelLayout.TEMPLATES = TEMPLATES

---------------------------------------------------------------------------
-- Lecture d'un plan ASCII
---------------------------------------------------------------------------

type Edge = { ka: number, kb: number, kind: string, from: number? }
type Parsed = { tags: { [number]: string }, edges: { Edge } }

local VCHAR: { [string]: string } = {
	["|"] = "wall",
	[" "] = "same",
	o = "merge",
	["."] = "open",
	w = "wide",
	d = "door",
	D = "double",
	["?"] = "optional",
	[">"] = "oneway",
	["<"] = "oneway",
}
local HCHAR: { [string]: string } = {
	["---"] = "wall",
	["   "] = "same",
	[" o "] = "merge",
	[" . "] = "open",
	[" w "] = "wide",
	["-d-"] = "door",
	["-D-"] = "double",
	["-?-"] = "optional",
	["-v-"] = "oneway",
	["-^-"] = "oneway",
}

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function parse(t: Template, floorIndex: number): Parsed
	local lines = t.plan
	assert(#lines == 2 * ROWS + 1, `étage {floorIndex} : {#lines} lignes au lieu de {2 * ROWS + 1}`)
	local tags: { [number]: string } = {}
	local edges: { Edge } = {}
	for z = 0, ROWS - 1 do
		local row = lines[2 * z + 2]
		assert(#row == 4 * COLS + 1, `étage {floorIndex}, rangée {z} : {#row} caractères`)
		for x = 0, COLS - 1 do
			local cell = trim(string.sub(row, 2 + 4 * x, 4 + 4 * x))
			assert(cell ~= "", `étage {floorIndex} : case ({x},{z}) vide`)
			tags[key(x, z)] = cell
		end
		for x = 0, COLS - 2 do
			local ch = string.sub(row, 5 + 4 * x, 5 + 4 * x)
			local kind = VCHAR[ch]
			assert(kind, `étage {floorIndex} : bord inconnu « {ch} » en ({x},{z})`)
			local e: Edge = { ka = key(x, z), kb = key(x + 1, z), kind = kind }
			if ch == ">" then
				e.from = e.ka
			elseif ch == "<" then
				e.from = e.kb
			end
			table.insert(edges, e)
		end
	end
	for z = 0, ROWS - 2 do
		local sep = lines[2 * z + 3]
		assert(#sep == 4 * COLS + 1, `étage {floorIndex}, séparateur {z} : {#sep} caractères`)
		for x = 0, COLS - 1 do
			local s = string.sub(sep, 2 + 4 * x, 4 + 4 * x)
			local kind = HCHAR[s]
			assert(kind, `étage {floorIndex} : bord inconnu « {s} » sous ({x},{z})`)
			local e: Edge = { ka = key(x, z), kb = key(x, z + 1), kind = kind }
			if s == "-v-" then
				e.from = e.ka
			elseif s == "-^-" then
				e.from = e.kb
			end
			table.insert(edges, e)
		end
	end
	return { tags = tags, edges = edges }
end
HotelLayout.parse = parse

---------------------------------------------------------------------------
-- Construction d'un étage
---------------------------------------------------------------------------

local function sideBetween(a: number, b: number): string
	local ax, az = unkey(a)
	local bx, bz = unkey(b)
	for s, d in DIR do
		if ax + d[1] == bx and az + d[2] == bz then
			return s
		end
	end
	error("cases non voisines")
end

local function doorGeom(ka: number, kb: number, width: number): { x: number, z: number, axis: string, width: number }
	local ax, az = unkey(ka)
	local bx, bz = unkey(kb)
	if ax ~= bx then
		return { x = math.max(ax, bx) * CELL, z = az * CELL + CELL / 2, axis = "Z", width = width }
	end
	return { x = ax * CELL + CELL / 2, z = math.max(az, bz) * CELL, axis = "X", width = width }
end

local LINK_OF: { [string]: string } = {
	merge = "merge",
	open = "open",
	wide = "wide",
	door = "door",
	double = "double",
	optional = "door",
	oneway = "shortcut",
}

local function newFloor(i: number, def: any, t: Template?): FloorPlan.Floor
	return {
		index = i,
		name = def.name,
		roof = def.rooms == false,
		center = if t then t.center else def.center,
		modules = {},
		links = {},
		grid = {},
		arrival = 0,
		mainPath = {},
	} :: any
end

-- Graphe non orienté des modules (le raccourci compte dans les deux sens si `open`)
local function graph(f: FloorPlan.Floor, openShortcut: boolean): { [number]: { number } }
	local adj: { [number]: { number } } = {}
	for _, l in f.links do
		local both = l.kind ~= "shortcut" or openShortcut
		adj[l.a] = adj[l.a] or {}
		adj[l.b] = adj[l.b] or {}
		if both or l.oneWay == l.a then
			table.insert(adj[l.a], l.b)
		end
		if both or l.oneWay == l.b then
			table.insert(adj[l.b], l.a)
		end
	end
	return adj
end

local function bfs(adj: { [number]: { number } }, from: { number }): ({ [number]: number }, { [number]: number })
	local dist, prev = {}, {}
	local q = {}
	for _, s in from do
		dist[s] = 0
		table.insert(q, s)
	end
	local h = 1
	while q[h] do
		local cur = q[h]
		h += 1
		for _, n in adj[cur] or {} do
			if dist[n] == nil then
				dist[n] = dist[cur] + 1
				prev[n] = cur
				table.insert(q, n)
			end
		end
	end
	return dist, prev
end

type Ctx = { rng: Random, defs: { any }, floors: { FloorPlan.Floor }, barricaded: boolean }

local function shuffle<T>(rng: Random, list: { T })
	for k = #list, 2, -1 do
		local j = rng:NextInteger(1, k)
		list[k], list[j] = list[j], list[k]
	end
end

local function buildFloor(i: number, ctx: Ctx): FloorPlan.Floor
	local def = ctx.defs[i]
	local t = TEMPLATES[i]
	local rng = ctx.rng
	if not t then
		-- Toit : seule l'arrivée de l'escalier du dessous
		local f = newFloor(i, def, nil)
		local below = ctx.floors[i - 1]
		local s = below.modules[below.stair :: number]
		local a: any = { id = 1, kind = "Arrival", x0 = s.x0, z0 = s.z0, w = s.w, h = s.h, facing = s.facing, exit = s.facing, zone = "A", main = true, depth = 0 }
		if s.style == "grandStair" then
			a.exit = OPP[s.facing :: string]
		end
		table.insert(f.modules, a)
		for x = a.x0, a.x0 + a.w - 1 do
			for z = a.z0, a.z0 + a.h - 1 do
				f.grid[key(x, z)] = 1
			end
		end
		f.arrival = 1
		f.mainPath = { 1 }
		local roof = f :: any
		roof.skylight = HotelLayout.SKYLIGHT
		return f
	end
	local p = parse(t, i)
	local f = newFloor(i, def, t)
	local fa = f :: any
	fa.layout = HotelLayout.VERSION
	fa.voids = t.voids
	fa.marks = t.marks

	-- Modules : regroupement des cases par code
	local byTag: { [string]: { number } } = {}
	local order: { string } = {}
	for z = 0, ROWS - 1 do
		for x = 0, COLS - 1 do
			local tag = p.tags[key(x, z)]
			if not byTag[tag] then
				byTag[tag] = {}
				table.insert(order, tag)
			end
			table.insert(byTag[tag], key(x, z))
		end
	end
	local idOf: { [string]: number } = {}
	for _, tag in order do
		local spec = t.legend[tag]
		assert(spec, `étage {i} : code « {tag} » absent de la légende`)
		local cells = byTag[tag]
		local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
		local list = {}
		for _, k in cells do
			local x, z = unkey(k)
			x0, z0, x1, z1 = math.min(x0, x), math.min(z0, z), math.max(x1, x), math.max(z1, z)
			table.insert(list, { x, z })
		end
		local m: any = {
			id = #f.modules + 1,
			tag = tag,
			kind = spec.kind,
			label = spec.label,
			style = spec.style,
			band = spec.band,
			facing = spec.facing,
			x0 = x0,
			z0 = z0,
			w = x1 - x0 + 1,
			h = z1 - z0 + 1,
			zone = "A",
			main = false,
			depth = 0,
		}
		if #list ~= m.w * m.h then
			m.cells = list -- forme non rectangulaire (hall en U, piscine en L…)
		elseif spec.kind == "Landmark" then
			m.cells = list
		end
		table.insert(f.modules, m)
		idOf[tag] = m.id
		for _, k in cells do
			f.grid[k] = m.id
		end
	end

	-- Arrivée : même emprise que l'escalier du dessous
	if t.arrival and i > 1 then
		local below = ctx.floors[i - 1]
		local s = below.modules[below.stair :: number]
		local a = f.modules[idOf[t.arrival]] :: any
		assert(a.kind == "Arrival", `étage {i} : l'arrivée doit être un module Arrival`)
		assert(s.x0 == a.x0 and s.z0 == a.z0 and s.w == a.w and s.h == a.h, `étage {i} : l'arrivée ne correspond pas à l'escalier de l'étage {i - 1}`)
		a.facing = s.facing
		a.style = if s.style == "grandStair" then "grandArrival" else nil
		a.exit = if s.style == "grandStair" then OPP[s.facing :: string] else s.facing
	end

	-- Variation 1 : pièces tirées dans le répertoire de l'étage
	local poolLeft: { [string]: { { string } } } = {}
	for _, tag in order do
		local spec = t.legend[tag]
		local m = f.modules[idOf[tag]] :: any
		if spec.pool then
			local left = poolLeft[spec.pool]
			if not left then
				left = table.clone(POOLS[spec.pool])
				shuffle(rng, left)
				poolLeft[spec.pool] = left
			end
			local pick = table.remove(left, 1) or { "Réserve", "storage" }
			m.label = pick[1]
			m.style = pick[2]
		end
	end
	-- Variation 2 : pièce rare
	local rareSecret: { [number]: number } = {} -- module rare -> module d'où s'ouvre le passage dérobé
	for _, tag in order do
		local spec = t.legend[tag]
		if spec.rare and rng:NextNumber() < spec.rare.chance then
			local m = f.modules[idOf[tag]] :: any
			m.label = spec.rare.label
			m.style = spec.rare.style
			m.rare = true
			rareSecret[m.id] = idOf[spec.rare.secretFrom]
		end
	end

	-- Liaisons
	local optional: { Edge } = {}
	local oneways: { Edge } = {}
	for _, e in p.edges do
		local ta, tb = p.tags[e.ka], p.tags[e.kb]
		if e.kind == "same" then
			assert(ta == tb, `étage {i} : « {ta} » et « {tb} » séparés par un espace`)
			continue
		end
		assert(ta ~= tb, `étage {i} : bord intérieur au module « {ta} »`)
		if e.kind == "wall" then
			continue
		elseif e.kind == "optional" then
			table.insert(optional, e)
			continue
		elseif e.kind == "oneway" then
			table.insert(oneways, e)
			continue
		end
		local a, b = idOf[ta], idOf[tb]
		local l: any = {
			a = a,
			b = b,
			ca = { unkey(e.ka) },
			cb = { unkey(e.kb) },
			side = sideBetween(e.ka, e.kb),
			kind = LINK_OF[e.kind],
		}
		if e.kind == "double" then
			l.door = doorGeom(e.ka, e.kb, HotelLayout.DOUBLE_DOOR)
		end
		-- passage dérobé de la pièce rare
		local rareId = if rareSecret[a] == b then a elseif rareSecret[b] == a then b else nil
		if rareId and l.kind == "door" then
			l.kind = "shortcut"
			l.oneWay = rareSecret[rareId]
			l.secret = true
		end
		table.insert(f.links, l)
	end
	-- Variation 3 : portes communicantes (environ une sur deux)
	shuffle(rng, optional)
	for k, e in optional do
		if rng:NextNumber() < 0.5 then
			table.insert(f.links, {
				a = f.grid[e.ka],
				b = f.grid[e.kb],
				ca = { unkey(e.ka) },
				cb = { unkey(e.kb) },
				side = sideBetween(e.ka, e.kb),
				kind = "door",
				connecting = true,
			} :: any)
		end
		local _ = k
	end
	-- Variation 4 : au plus une porte de service à sens unique
	if #oneways > 0 and rng:NextNumber() < 0.65 then
		local e = oneways[rng:NextInteger(1, #oneways)]
		local l: any = {
			a = f.grid[e.ka],
			b = f.grid[e.kb],
			ca = { unkey(e.ka) },
			cb = { unkey(e.kb) },
			side = sideBetween(e.ka, e.kb),
			kind = "shortcut",
			oneWay = f.grid[e.from :: number],
		}
		table.insert(f.links, l)
		f.shortcut = l
	end
	if not f.shortcut then
		for _, l in f.links do
			if l.kind == "shortcut" then
				f.shortcut = l
				break
			end
		end
	end

	-- Points clés
	f.arrival = idOf[t.arrival]
	f.stair = if t.stair then idOf[t.stair] else nil
	f.landmark = idOf[t.landmark]
	f.terrace = if t.terrace then idOf[t.terrace] else nil

	-- Chemin principal : plus court chemin arrivée → escalier (portes de service fermées)
	local adj = graph(f, false)
	local target = f.stair or f.terrace
	if target then
		local _, prev = bfs(adj, { f.arrival })
		local path = { target }
		while prev[path[1]] do
			table.insert(path, 1, prev[path[1]])
		end
		if path[1] == f.arrival then
			f.mainPath = path
		end
	end
	local onMain: { [number]: boolean } = {}
	for _, id in f.mainPath do
		onMain[id] = true
		f.modules[id].main = true
	end
	-- Profondeur : distance (en modules) au chemin principal
	local depth = bfs(graph(f, true), f.mainPath)
	local degree: { [number]: number } = {}
	for _, l in f.links do
		degree[l.a] = (degree[l.a] or 0) + 1
		degree[l.b] = (degree[l.b] or 0) + 1
	end
	local number = 0
	for _, m in f.modules do
		local mm = m :: any
		m.depth = depth[m.id] or 0
		m.deadEnd = (m.kind == "Room" or m.kind == "Terrace") and (degree[m.id] or 0) <= 1
		local spec = t.legend[mm.tag]
		if spec and spec.numbered then
			number += 1
			m.number = i * 100 + number
		end
		-- côté de la porte principale (pièces) et fenêtre (façade)
		if m.kind == "Room" or m.kind == "Terrace" then
			for _, l in f.links do
				if (l.a == m.id or l.b == m.id) and (l.kind == "door" or l.kind == "double" or l.kind == "shortcut") and not (l :: any).connecting then
					local mine = if l.a == m.id then l.ca else l.cb
					local other = if l.a == m.id then l.cb else l.ca
					m.facing = sideBetween(key((mine :: any)[1], (mine :: any)[2]), key((other :: any)[1], (other :: any)[2]))
					break
				end
			end
			local sides = FloorPlan.facadeSides(m.x0, m.z0)
			if #sides > 0 then
				m.window = sides[1]
			end
		end
	end
	return f
end

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------

-- Tire un bâtiment complet. defs = Config.Floors. Déterministe pour une graine donnée.
function HotelLayout.generate(seed: number, defs: { any }): FloorPlan.Plan
	local rng = Random.new(seed * 7 + 104729)
	local ctx: Ctx = { rng = rng, defs = defs, floors = {}, barricaded = false }
	for i = 1, #defs do
		ctx.floors[i] = buildFloor(i, ctx)
	end
	-- Variation 5 : une chambre barricadée par partie (chambre simple à une seule porte)
	local cands = {}
	for _, f in ctx.floors do
		local degree: { [number]: number } = {}
		for _, l in f.links do
			degree[l.a] = (degree[l.a] or 0) + 1
			degree[l.b] = (degree[l.b] or 0) + 1
		end
		for _, m in f.modules do
			if m.kind == "Room" and (m :: any).style == "bedroom" and m.w == 1 and m.h == 1 and degree[m.id] == 1 then
				table.insert(cands, m)
			end
		end
	end
	if #cands > 0 then
		local m = cands[rng:NextInteger(1, #cands)]
		m.kind = "Barricaded"
		m.label = "Chambre barricadée"
	end
	return { seed = seed, attempts = 1, floors = ctx.floors, layout = HotelLayout.VERSION } :: any
end

-- Vérifie un plan. Renvoie ok, erreurs, statistiques par étage.
function HotelLayout.check(plan: FloorPlan.Plan, defs: { any }): (boolean, { string }, { any })
	local errors: { string } = {}
	local stats = {}
	local function err(i: number, msg: string)
		table.insert(errors, `étage {i} : {msg}`)
	end
	local barricaded = 0
	for i, f in plan.floors do
		local st = { modules = #f.modules, rooms = 0, deadEnds = 0, maxDepth = 0, mainLength = 0, loops = 0, connecting = 0, shortcuts = 0, lockable = 0, rare = 0 }
		stats[i] = st
		-- Pile d'escaliers
		local below = plan.floors[i - 1]
		if below then
			local s = below.modules[below.stair :: number]
			local a = f.modules[f.arrival] :: any
			if not s or s.x0 ~= a.x0 or s.z0 ~= a.z0 or s.w ~= a.w or s.h ~= a.h then
				err(i, "l'arrivée ne correspond pas à l'escalier du dessous")
			end
		end
		if f.roof then
			continue
		end
		-- Grille complète et liaisons cohérentes
		for x = 0, COLS - 1 do
			for z = 0, ROWS - 1 do
				if not f.grid[key(x, z)] then
					err(i, `case ({x},{z}) vide`)
				end
			end
		end
		for _, l in f.links do
			if f.grid[key((l.ca :: any)[1], (l.ca :: any)[2])] ~= l.a or f.grid[key((l.cb :: any)[1], (l.cb :: any)[2])] ~= l.b then
				err(i, "liaison incohérente avec la grille")
			end
			if l.kind == "shortcut" then
				st.shortcuts += 1
			end
			if (l :: any).connecting then
				st.connecting += 1
			end
		end
		-- Accessibilité : tout depuis l'arrivée (portes de service fermées)
		local seen = FloorPlan.reach(f, f.arrival)
		for _, m in f.modules do
			if not seen[m.id] then
				err(i, `{m.label or m.kind} ({m.x0},{m.z0}) inaccessible depuis l'arrivée`)
			end
		end
		-- Depuis partout, on rejoint l'escalier (une porte de service s'ouvre en la poussant)
		local target = f.stair or f.terrace
		if not target then
			err(i, "pas d'escalier")
		else
			for _, m in f.modules do
				if not FloorPlan.reach(f, m.id, nil, nil, true)[target] then
					err(i, `depuis {m.label or m.kind} ({m.x0},{m.z0}), l'escalier est inaccessible`)
					break
				end
			end
		end
		if f.terrace and not seen[f.terrace] then
			err(i, "sortie intermédiaire inaccessible")
		end
		-- Aucune porte de pièce sur un passage obligé : même toutes fermées, l'escalier reste
		-- accessible (les portes condamnables ne sont que des portes de pièce)
		local roomDoors: { [any]: boolean } = {}
		for _, l in f.links do
			if l.kind == "door" or l.kind == "shortcut" then
				roomDoors[l] = true
				st.lockable += 1
			end
		end
		if target and not FloorPlan.reach(f, f.arrival, roomDoors)[target] then
			err(i, "une porte de pièce est un passage obligé vers l'escalier")
		end
		-- Cohérence des portes : jamais de porte simple entre deux circulations
		for _, l in f.links do
			local a, b = f.modules[l.a], f.modules[l.b]
			local ca, cb = FloorPlan.CORRIDOR_LIKE[a.kind] or a.kind == "Gallery", FloorPlan.CORRIDOR_LIKE[b.kind] or b.kind == "Gallery"
			if l.kind == "door" and ca and cb then
				err(i, `porte simple entre deux circulations ({a.x0},{a.z0})`)
			end
			if (l.kind == "merge" or l.kind == "open") and (a.kind == "Room" or b.kind == "Room") then
				err(i, `pièce ouverte sans porte ({a.x0},{a.z0})`)
			end
		end
		-- Pièces : au moins une porte, statistiques
		local degree: { [number]: number } = {}
		for _, l in f.links do
			degree[l.a] = (degree[l.a] or 0) + 1
			degree[l.b] = (degree[l.b] or 0) + 1
		end
		for _, m in f.modules do
			if m.kind == "Room" or m.kind == "Barricaded" or m.kind == "Terrace" then
				st.rooms += 1
				if (degree[m.id] or 0) == 0 then
					err(i, `{m.label} sans porte`)
				end
				if (degree[m.id] or 0) <= 1 then
					st.deadEnds += 1
				end
			elseif (FloorPlan.CORRIDOR_LIKE[m.kind] or m.kind == "Gallery") and (degree[m.id] or 0) <= 1 and m.id ~= f.arrival then
				err(i, `couloir en cul-de-sac ({m.x0},{m.z0})`)
			end
			if m.kind == "Barricaded" then
				barricaded += 1
			end
			st.maxDepth = math.max(st.maxDepth, m.depth)
		end
		if st.maxDepth > 4 then
			err(i, `chemin latéral trop profond ({st.maxDepth})`)
		end
		-- Boucles du graphe : liaisons en plus d'un arbre couvrant (indicateur de circulation)
		st.loops = #f.links - (#f.modules - 1)
		-- Longueur du chemin principal (studs, de centre à centre)
		local prevC: Vector3? = nil
		for _, id in f.mainPath do
			local m = f.modules[id]
			local c = Vector3.new((m.x0 + m.w / 2) * CELL, 0, (m.z0 + m.h / 2) * CELL)
			if prevC then
				st.mainLength += math.floor((c - prevC).Magnitude + 0.5)
			end
			prevC = c
		end
		if #f.mainPath < 2 then
			err(i, "pas de chemin principal")
		end
		-- Hall et mezzanine superposés
		if f.center == "mezzanine" then
			local h = plan.floors[1]
			local hall = h.modules[h.landmark :: number]
			local mz = f.modules[f.landmark :: number]
			local set: { [number]: boolean } = {}
			for _, c in hall.cells or {} do
				set[key(c[1], c[2])] = true
			end
			for _, c in mz.cells or {} do
				if not set[key(c[1], c[2])] then
					err(i, "la mezzanine dépasse du hall")
				end
			end
			local stair = h.modules[h.stair :: number]
			local ar = f.modules[f.arrival]
			if stair.x0 ~= ar.x0 or stair.z0 ~= ar.z0 then
				err(i, "l'escalier d'honneur n'arrive pas sur la mezzanine")
			end
		end
		-- Objectifs écrits
		local def = defs[i]
		if def.exit == "mid" and not f.terrace then
			err(i, "pas de balcon de secours")
		end
		-- Ancres des objectifs : la clé attend sur la réception du Grand Hall, le fusible
		-- se remet dans le tableau du local technique (pièce de l'étage)
		local fx = f :: any
		for _, lock in def.locks or {} do
			if lock == "key" then
				local lm = f.landmark and f.modules[f.landmark] :: any
				if not lm or lm.style ~= "grandHall" then
					err(i, "clé : pas de Grand Hall (réception) sur l'étage")
				end
			elseif lock == "fuse" then
				local fb = fx.marks and fx.marks.FuseBox
				local id = fb and f.grid[key(math.floor(fb.x / CELL), math.floor(fb.z / CELL))]
				if not id or f.modules[id].kind ~= "Room" then
					err(i, "fusible : le tableau électrique n'est pas dans une pièce")
				end
			end
		end
		-- Pièce rare (bureau secret) : une seule entrée, le passage dérobé depuis sa pièce
		-- d'origine ; il ne s'ouvre que de ce côté
		for _, m in f.modules do
			local mm = m :: any
			if mm.rare then
				st.rare += 1
				local entries, secret = 0, 0
				for _, l in f.links do
					if l.a == m.id or l.b == m.id then
						entries += 1
						if (l :: any).secret and l.kind == "shortcut" and l.oneWay ~= m.id then
							secret += 1
						end
					end
				end
				if entries ~= 1 or secret ~= 1 then
					err(i, `pièce rare {m.label} : {entries} entrée(s), {secret} passage(s) dérobé(s)`)
				end
			end
		end
	end
	-- Batterie de la radio : l'étage sous le toit offre une suite, des coffres ou un grand espace
	local last = plan.floors[#plan.floors - 1]
	if last and not last.roof then
		local ok = false
		for _, m in last.modules do
			local mm = m :: any
			if m.kind == "Landmark" or mm.style == "suite" or mm.style == "vault" then
				ok = true
				break
			end
		end
		if not ok then
			table.insert(errors, "batterie : aucune suite, coffre ou grand espace sous le toit")
		end
	end
	if barricaded ~= 1 then
		table.insert(errors, `{barricaded} chambre(s) barricadée(s) au lieu d'une`)
	end
	-- Toit : l'arrivée ne doit pas tomber sur l'hélistation ni la radio
	local roof = plan.floors[#plan.floors]
	if roof and roof.roof then
		local a = roof.modules[roof.arrival]
		local busy = { { 1, 4 }, { 2, 4 }, { 1, 5 }, { 2, 5 }, { 6, 5 }, { 7, 5 } }
		for _, c in busy do
			if c[1] >= a.x0 and c[1] < a.x0 + a.w and c[2] >= a.z0 and c[2] < a.z0 + a.h then
				table.insert(errors, "toit : l'escalier débouche sur l'hélistation ou la radio")
			end
		end
		-- Verrière : entièrement au-dessus de la salle de bal, loin de l'escalier, de
		-- l'hélistation et de la radio
		local sk = (roof :: any).skylight
		local below = plan.floors[#plan.floors - 1]
		if sk and below then
			local lm = below.landmark and below.modules[below.landmark] :: any
			local cells: { [number]: boolean } = {}
			for _, c in (lm and lm.cells) or {} do
				cells[key(c[1], c[2])] = true
			end
			for x = math.floor(sk[1] / CELL), math.ceil(sk[3] / CELL) - 1 do
				for z = math.floor(sk[2] / CELL), math.ceil(sk[4] / CELL) - 1 do
					if not cells[key(x, z)] then
						table.insert(errors, `toit : la verrière déborde de la salle de bal (case {x},{z})`)
					end
					if x >= a.x0 and x < a.x0 + a.w and z >= a.z0 and z < a.z0 + a.h then
						table.insert(errors, "toit : la verrière touche la cage d'escalier")
					end
					for _, c in busy do
						if c[1] == x and c[2] == z then
							table.insert(errors, "toit : la verrière touche l'hélistation ou la radio")
						end
					end
				end
			end
		end
	end
	return #errors == 0, errors, stats
end

-- Plan en texte (pour l'outil de validation et l'attribut PlanText du modèle)
function HotelLayout.toText(plan: FloorPlan.Plan, defs: { any }): string
	local ok, errors, stats = HotelLayout.check(plan, defs)
	local out = {}
	table.insert(out, `PLAN DE L'HÔTEL (sprint 03B, plans écrits) · graine {plan.seed} · vérification : {if ok then "OK" else "ÉCHEC"}`)
	for _, e in errors do
		table.insert(out, `  ! {e}`)
	end
	table.insert(out, "Vue de dessus, façade d'entrée (Sud) en haut. | --- mur · o ouvert · . couloir · w arche · d porte · D porte double · s service")
	for i = #plan.floors, 1, -1 do
		local f = plan.floors[i]
		table.insert(out, "")
		if f.roof then
			local a = f.modules[f.arrival]
			table.insert(out, `ÉTAGE {i} · {f.name} : arrivée de l'escalier en ({a.x0},{a.z0}) {a.w}×{a.h}`)
			continue
		end
		local st = stats[i]
		table.insert(out, `ÉTAGE {i} · {f.name} · {st.rooms} pièces ({st.deadEnds} en impasse) · {st.connecting} portes communicantes · {st.shortcuts} porte(s) de service · {st.loops} boucles · profondeur max {st.maxDepth} · chemin principal {st.mainLength} studs`)
		local edge: { [string]: any } = {}
		for _, l in f.links do
			local a, b = key((l.ca :: any)[1], (l.ca :: any)[2]), key((l.cb :: any)[1], (l.cb :: any)[2])
			edge[`{math.min(a, b)}:{math.max(a, b)}`] = l
		end
		local function edgeOf(a: number, b: number): any
			return edge[`{math.min(a, b)}:{math.max(a, b)}`]
		end
		local function tagAt(x: number, z: number): string
			local m = f.modules[f.grid[key(x, z)]] :: any
			local s = m.tag or "?"
			if m.kind == "Barricaded" then
				s = "XX"
			end
			return string.sub(s .. "   ", 1, 3)
		end
		local V = { merge = "o", open = ".", wide = "w", door = "d", double = "D", shortcut = "s" }
		local H = { merge = " o ", open = " . ", wide = " w ", door = "-d-", double = "-D-", shortcut = "-s-" }
		table.insert(out, "+---+---+---+---+---+---+---+---+")
		for z = 0, ROWS - 1 do
			local line = "|"
			for x = 0, COLS - 1 do
				line ..= tagAt(x, z)
				if x == COLS - 1 then
					line ..= "|"
				else
					local a, b = key(x, z), key(x + 1, z)
					if f.grid[a] == f.grid[b] then
						line ..= " "
					else
						local l = edgeOf(a, b)
						line ..= if l then V[l.kind] or "?" else "|"
					end
				end
			end
			table.insert(out, line)
			local sep = "+"
			for x = 0, COLS - 1 do
				if z == ROWS - 1 then
					sep ..= "---+"
				else
					local a, b = key(x, z), key(x, z + 1)
					if f.grid[a] == f.grid[b] then
						sep ..= "   +"
					else
						local l = edgeOf(a, b)
						sep ..= (if l then H[l.kind] or "-?-" else "---") .. "+"
					end
				end
			end
			table.insert(out, sep)
		end
		local names = {}
		for _, id in f.mainPath do
			local m = f.modules[id] :: any
			table.insert(names, m.label or m.tag or m.kind)
		end
		table.insert(out, "  Chemin principal : " .. table.concat(names, " → "))
		local rooms = {}
		for _, m in f.modules do
			if m.kind == "Room" or m.kind == "Barricaded" or m.kind == "Terrace" then
				table.insert(rooms, `{if m.number then tostring(m.number) .. " " else ""}{m.label}{if (m :: any).rare then " (rare)" else ""}`)
			end
		end
		table.insert(out, "  Pièces : " .. table.concat(rooms, " · "))
	end
	return table.concat(out, "\n")
end

-- Outil de validation : génère `count` graines à partir de `first` et vérifie chacune.
-- Renvoie un résumé lisible (utilisé depuis Studio, voir docs/sprint03b/README.md).
function HotelLayout.validate(defs: { any }, first: number, count: number): (boolean, string)
	local failures = {}
	local t0 = os.clock()
	local agg: { [number]: { [string]: number } } = {}
	local variants: { [string]: boolean } = {}
	local rareCount, detFail = 0, 0
	local barricadedOn: { [number]: number } = {}
	local barricadedAt: { [string]: boolean } = {}
	local roomLabels: { [string]: boolean } = {}
	for s = first, first + count - 1 do
		local okGen, plan = pcall(HotelLayout.generate, s, defs)
		if not okGen then
			table.insert(failures, `graine {s} : {plan}`)
			continue
		end
		local ok, errors, stats = HotelLayout.check(plan, defs)
		if not ok then
			table.insert(failures, `graine {s} : {table.concat(errors, " ; ")}`)
		end
		-- Reproductible : la même graine redonne exactement le même hôtel
		local text = HotelLayout.toText(plan, defs)
		local okAgain, again = pcall(HotelLayout.generate, s, defs)
		if not okAgain or HotelLayout.toText(again, defs) ~= text then
			table.insert(failures, `graine {s} : plan différent au second tirage`)
			detFail += 1
		end
		-- Variabilité : pièce rare, étage de la chambre barricadée, pièces tirées
		for i, f in plan.floors do
			for _, m in f.modules do
				local mm = m :: any
				if mm.rare then
					rareCount += 1
				end
				if m.kind == "Barricaded" then
					barricadedOn[i] = (barricadedOn[i] or 0) + 1
					barricadedAt[`{i}:{m.x0},{m.z0}`] = true
				end
				if m.kind == "Room" and m.label then
					roomLabels[`{i}:{m.label}`] = true
				end
			end
		end
		-- empreinte de variation (pièces + portes) pour compter les partitions différentes
		local sig = {}
		for _, f in plan.floors do
			for _, m in f.modules do
				table.insert(sig, m.label or "")
				table.insert(sig, m.kind)
			end
			table.insert(sig, tostring(#f.links))
		end
		variants[table.concat(sig, ",")] = true
		for i, st in stats do
			agg[i] = agg[i] or {}
			for k, v in st do
				local a = agg[i]
				a[k .. "Min"] = math.min(a[k .. "Min"] or math.huge, v)
				a[k .. "Max"] = math.max(a[k .. "Max"] or -math.huge, v)
			end
		end
	end
	local dt = os.clock() - t0
	local n = 0
	for _ in variants do
		n += 1
	end
	local out = { `{count} graines ({first} à {first + count - 1}) · {count - #failures} valides · {n} bâtiments différents · {string.format("%.1f", dt * 1000 / count)} ms par plan` }
	for i, a in agg do
		if a.roomsMin then
			table.insert(out, `  étage {i} : pièces {a.roomsMin}–{a.roomsMax}, en impasse {a.deadEndsMin}–{a.deadEndsMax}, portes communicantes {a.connectingMin}–{a.connectingMax}, service {a.shortcutsMin}–{a.shortcutsMax}, boucles {a.loopsMin}–{a.loopsMax}, profondeur ≤ {a.maxDepthMax}, chemin {a.mainLengthMin}–{a.mainLengthMax} studs`)
		end
	end
	local spread = {}
	for i = 1, #defs do
		if barricadedOn[i] then
			table.insert(spread, `{i}e : {barricadedOn[i]}`)
		end
	end
	local nLabels = 0
	for _ in roomLabels do
		nLabels += 1
	end
	local nSpots = 0
	for _ in barricadedAt do
		nSpots += 1
	end
	local det = if detFail == 0 then "reproductible (second tirage identique)" else `{detFail} graine(s) NON reproductible(s)`
	table.insert(out, `  {det} · bureau secret {rareCount}/{count} ({math.floor(rareCount * 100 / count + 0.5)} %) · chambre barricadée par étage : {table.concat(spread, ", ")} ({nSpots} emplacements différents) · {nLabels} couples étage-pièce différents`)
	for k = 1, math.min(#failures, 10) do
		table.insert(out, "  ! " .. failures[k])
	end
	return #failures == 0, table.concat(out, "\n")
end

return HotelLayout
