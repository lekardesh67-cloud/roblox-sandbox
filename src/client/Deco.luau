--!strict
-- Style Art déco du HUD d'expédition (sprint 05) : épuré, lisible sur téléphone.
-- Fonds encre presque opaques, filets dorés fins, losanges aux extrémités, capitales en
-- Josefin Sans (géométrique, inspirée des années 1920). Palette du sprint 03A : or #D9AA52,
-- ivoire #FFF4DC, lagon #32C9C4, corail #F47768.
-- Le port garde le kit « simulateur » (Kit.luau) : ce style ne sert que dans l'hôtel.

local Deco = {}

Deco.GOLD = Color3.fromRGB(217, 170, 82)
Deco.IVORY = Color3.fromRGB(255, 244, 220)
Deco.INK = Color3.fromRGB(10, 12, 20)
Deco.DIM = Color3.fromRGB(176, 166, 140)
Deco.LAGOON = Color3.fromRGB(50, 201, 196)
Deco.CORAL = Color3.fromRGB(244, 119, 104)

local FAMILY = Font.fromEnum(Enum.Font.JosefinSans).Family
Deco.TITLE = Font.new(FAMILY, Enum.FontWeight.Bold)
Deco.BODY = Font.new(FAMILY, Enum.FontWeight.SemiBold)

function Deco.new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

-- Texte ivoire, ombré d'encre (lisible sur l'eau claire comme sur le noir)
function Deco.text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Deco.new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = Deco.BODY,
		TextColor3 = Deco.IVORY,
		TextSize = 18,
		TextStrokeColor3 = Deco.INK,
		TextStrokeTransparency = 0.55,
	})
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- Petit losange doré (ornement)
function Deco.diamond(parent: Instance, size: number, props: { [string]: any }?): Frame
	local d = Deco.new("Frame", {
		Name = "Diamond",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Rotation = 45,
		BackgroundColor3 = Deco.GOLD,
		BorderSizePixel = 0,
	})
	for k, v in props or {} do
		(d :: any)[k] = v
	end
	d.Parent = parent
	return d
end

-- Plaque : fond encre, filet doré, losanges centrés sur les deux bords courts
function Deco.plate(parent: Instance, props: { [string]: any }, ornaments: boolean?): Frame
	local p = Deco.new("Frame", {
		BackgroundColor3 = Deco.INK,
		BackgroundTransparency = 0.28,
		BorderSizePixel = 0,
	})
	for k, v in props do
		(p :: any)[k] = v
	end
	Deco.new("UICorner", { CornerRadius = UDim.new(0, 3) }, p)
	Deco.new("UIStroke", { Color = Deco.GOLD, Thickness = 1, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
	if ornaments ~= false then
		Deco.diamond(p, 7, { Position = UDim2.fromScale(0, 0.5), ZIndex = (props.ZIndex or 1) + 1 })
		Deco.diamond(p, 7, { Position = UDim2.fromScale(1, 0.5), ZIndex = (props.ZIndex or 1) + 1 })
	end
	p.Parent = parent
	return p
end

-- Capitales avec accents (string.upper ignore les lettres accentuées en UTF-8)
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë", ["à"] = "À", ["â"] = "Â", ["î"] = "Î", ["ï"] = "Ï", ["ô"] = "Ô", ["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü", ["ç"] = "Ç" }
function Deco.upper(s: string): string
	local out = string.upper(s)
	for lower, up in ACCENTS do
		out = string.gsub(out, lower, up)
	end
	return out
end

-- « RÉCEPTION » → « Réception » (même souci d'accents pour les minuscules)
function Deco.capitalize(s: string): string
	local out = string.lower(s)
	for lower, up in ACCENTS do
		out = string.gsub(out, up, lower)
	end
	local first = utf8.offset(out, 2) or (#out + 1)
	local head = string.sub(out, 1, first - 1)
	for lower, up in ACCENTS do
		if head == lower then
			head = up
		end
	end
	return string.upper(head) .. string.sub(out, first)
end

return Deco
