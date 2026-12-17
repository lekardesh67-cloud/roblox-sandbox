--!strict
-- Ambiance du port (le refuge) : coucher de soleil orange et rose, l'hôtel en contre-jour.
-- Appliquée par le client tant qu'il n'est pas en expédition (client/PortMood et Ambience) ;
-- dans l'hôtel, c'est la nuit d'orage de World.setupLighting qui revient.
-- Le soleil est placé derrière l'hôtel (latitude haute, fin de journée) : vu du port, la façade
-- est dans l'ombre et se découpe en silhouette sur le ciel.

local PortMood = {
	Fade = 2.5, -- secondes de transition entre le port et l'hôtel
	MenuLift = 0.25, -- exposition ajoutée pendant le menu d'accueil (la nuit d'orage, elle, prend +1.3)

	Lighting = {
		ClockTime = 17.55,
		GeographicLatitude = 85,
		Brightness = 2.3,
		Ambient = Color3.fromRGB(70, 56, 66),
		OutdoorAmbient = Color3.fromRGB(84, 64, 86),
		ColorShift_Top = Color3.fromRGB(255, 170, 120),
		ExposureCompensation = -0.05,
		EnvironmentDiffuseScale = 0.4,
	},
	Atmosphere = {
		Density = 0.3,
		Offset = 0.3,
		Color = Color3.fromRGB(255, 150, 130),
		Decay = Color3.fromRGB(255, 96, 160),
		Glare = 2.4,
		Haze = 2.2,
	},
	Clouds = {
		Cover = 0.5,
		Density = 0.5,
		Color = Color3.fromRGB(255, 150, 190),
	},
	Grade = { -- ColorCorrectionEffect « Grade » de World
		TintColor = Color3.fromRGB(255, 232, 238),
		Saturation = 0.14,
		Contrast = 0.1,
	},
	Sky = { MoonAngularSize = 0, SunAngularSize = 16, StarCount = 0 },
	Effects = { -- effets posés par World (rayons du soleil, halo) : plus doux au port, sinon le dallage crème éblouit
		Rays = { Intensity = 0.12 },
		Glow = { Intensity = 0.3 },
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
