--!strict
-- Ambiance du port (le refuge) : après-midi tropical lumineux, lagon turquoise, ciel bleu.
-- Appliquée par le client tant qu'il n'est pas en expédition (client/PortMood et Ambience) ;
-- dans l'hôtel, c'est la nuit d'orage de World.setupLighting qui revient.
-- Sprint 03A (village tropical, direction artistique validée) : remplace le coucher de soleil
-- rose. Le soleil vient du Sud-Ouest, dans le dos du joueur qui arrive : le village est
-- éclatant ; le palace, lui, reste dans sa brume violette (HotelMist, au large).

local PortMood = {
	Fade = 2.5, -- secondes de transition entre le port et l'hôtel
	MenuLift = 0.15, -- exposition ajoutée pendant le menu d'accueil (la nuit d'orage, elle, prend +1.3)

	Lighting = {
		ClockTime = 14.6,
		GeographicLatitude = 28,
		Brightness = 3,
		Ambient = Color3.fromRGB(118, 112, 118),
		OutdoorAmbient = Color3.fromRGB(150, 150, 162),
		ColorShift_Top = Color3.fromRGB(255, 238, 210),
		ExposureCompensation = 0.05,
		EnvironmentDiffuseScale = 0.6,
	},
	Atmosphere = {
		Density = 0.26,
		Offset = 0.12,
		Color = Color3.fromRGB(205, 236, 255),
		Decay = Color3.fromRGB(110, 170, 215),
		Glare = 0.35,
		Haze = 1.1,
	},
	Clouds = {
		Cover = 0.42,
		Density = 0.32,
		Color = Color3.fromRGB(255, 255, 255),
	},
	Grade = { -- ColorCorrectionEffect « Grade » de World
		TintColor = Color3.fromRGB(255, 251, 242),
		Saturation = 0.2,
		Contrast = 0.08,
	},
	Sky = { MoonAngularSize = 0, SunAngularSize = 14, StarCount = 0 },
	-- Mer vue du port (FloodWater, teintée sur ce client seulement) : lagon turquoise sur le haut-fond
	Water = { Color = Color3.fromRGB(30, 172, 188), Transparency = 0.32, Reflectance = 0.18 },
	HideCity = true, -- la ville engloutie (décor de l'expédition) ne se voit pas depuis le port
	-- Sprint 03A.1 : hôtel jouable (place de test) et façade (lieu du port) masqués au port ; le
	-- palace lointain du village (Village.luau, DistantPalace) les remplace
	HideAtPort = { "Hotel", "HotelFacade" },
	-- Éclairs dans le nuage d'orage du palace : intervalle (s) et volume du tonnerre
	Lightning = { Every = { 7, 16 }, Volume = 0.35 },
	Effects = { -- effets posés par World (rayons du soleil, halo) : doux, sinon les pavés clairs éblouissent
		Rays = { Intensity = 0.06 },
		Glow = { Intensity = 0.2 },
	},

	-- Sons du port (clés de Config.Sounds) et niveau de chacun
	Loops = { PortMusic = 1, PortGulls = 1, PortWaves = 1 },

	-- Fenêtres de l'hôtel qui clignotent, vues du port
	HotelWindowShare = 0.4, -- part des fenêtres de la façade Sud qui s'allument
	WindowColor = Color3.fromRGB(255, 196, 120),

	-- Phare et ampoules de la boutique
	BeaconTurnSpeed = 0.6, -- radians par seconde
	MarqueeBlink = 0.45, -- secondes entre deux alternances
}

return PortMood
