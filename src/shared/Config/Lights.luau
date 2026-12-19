--!strict
-- Règle d'éclairage de l'hôtel : un type de luminaire = une teinte, une intensité, une
-- portée et un aspect, à tous les étages. L'ambiance propre à chaque étage vient de
-- l'étalonnage (Config/Floors, grade) et du clair de lune, pas de la couleur des lampes.
--
--   secours     bloc de secours sur batterie : lueur froide, faible, toujours allumée
--   applique    applique murale ou lampe de chevet : chaude, douce
--   plafonnier  plafonnier de pièce ou de salle : blanc chaud
--   lustre      lustre de salle d'apparat : blanc doré, large, avec ombres
--
-- brightness et range sont en unités de Geo.light (qui tamise déjà de 45 %).
-- glow : couleur de la pièce visible (diffuseur, abat-jour, cristaux), jamais saturée,
-- pour ne pas faire de tache floue avec la lueur de l'écran (BloomEffect).

export type LightType = {
	color: Color3,
	brightness: number,
	range: number,
	shadows: boolean,
	flicker: number, -- probabilité de clignoter
	glow: Color3,
	material: Enum.Material,
	transparency: number,
}

local Lights = {}

Lights.Types = {
	secours = {
		color = Color3.fromRGB(176, 200, 240),
		brightness = 0.45,
		range = 13,
		shadows = true,
		flicker = 0.15,
		glow = Color3.fromRGB(196, 208, 226),
		material = Enum.Material.Glass,
		transparency = 0.2,
	},
	applique = {
		color = Color3.fromRGB(255, 194, 138),
		brightness = 0.6,
		range = 15,
		shadows = true,
		flicker = 0.25,
		glow = Color3.fromRGB(226, 196, 156),
		material = Enum.Material.Glass,
		transparency = 0.25,
	},
	plafonnier = {
		color = Color3.fromRGB(255, 222, 182),
		brightness = 0.75,
		range = 18,
		shadows = false,
		flicker = 0.15,
		glow = Color3.fromRGB(232, 218, 196),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
	},
	lustre = {
		color = Color3.fromRGB(255, 214, 160),
		brightness = 1.4,
		range = 30,
		shadows = true,
		flicker = 0.1,
		glow = Color3.fromRGB(240, 228, 206),
		material = Enum.Material.Glass,
		transparency = 0.15,
	},
} :: { [string]: LightType }

-- Lueur de l'écran (BloomEffect) : discrète, seuls les vrais points lumineux débordent.
Lights.Bloom = { Intensity = 0.4, Size = 10, Threshold = 1.05 }

function Lights.get(kind: string): LightType
	return Lights.Types[kind] or Lights.Types.plafonnier
end

return Lights
