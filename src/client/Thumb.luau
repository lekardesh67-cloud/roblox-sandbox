--!strict
-- Grappe du pouce droit sur écran tactile (sprint 05) : emplacements FIXES autour du bouton de
-- saut natif de Roblox, pour que le bouton contextuel, le sprint et la lampe ne se chevauchent
-- jamais et ne recouvrent pas le saut.
--   context : juste au-dessus du saut (action principale, le plus gros)
--   sprint  : à gauche du saut
--   lamp    : en diagonale, en haut à gauche du saut
-- Les positions se calculent en pixels d'écran puis se convertissent dans le cadre (et l'échelle)
-- de l'interface qui porte le bouton.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Thumb = {}

local player = Players.LocalPlayer

export type Slot = "context" | "sprint" | "lamp"

-- Décalage du centre de chaque emplacement par rapport au centre du saut, en tailles de saut
local OFFSETS: { [Slot]: Vector2 } = {
	context = Vector2.new(-0.02, -1.32),
	sprint = Vector2.new(-1.32, 0.12),
	lamp = Vector2.new(-1.18, -1.12),
}
-- Taille de chaque bouton, en tailles de saut (avec un minimum en pixels pour le doigt)
local SIZES: { [Slot]: { k: number, min: number } } = {
	context = { k = 1.12, min = 78 },
	sprint = { k = 0.78, min = 58 },
	lamp = { k = 0.7, min = 54 },
}

-- Centre et taille du bouton de saut, en pixels d'écran (repère AbsolutePosition).
function Thumb.jump(): (Vector2, number)
	local gui = player:FindFirstChild("PlayerGui")
	local touch = gui and gui:FindFirstChild("TouchGui")
	local jump = touch and touch:FindFirstChild("JumpButton", true)
	if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 and jump.Visible then
		return jump.AbsolutePosition + jump.AbsoluteSize / 2, jump.AbsoluteSize.X
	end
	-- Pas encore de bouton de saut (Studio, chargement) : mêmes cotes que le module tactile
	-- de Roblox (petit écran : 70 px à 95/90 du coin ; sinon 120 px à 170/210).
	local vp = workspace.CurrentCamera.ViewportSize
	local inset = GuiService:GetGuiInset()
	local small = math.min(vp.X, vp.Y) <= 500
	local size = if small then 70 else 120
	local h = vp.Y - inset.Y
	local x = vp.X - (if small then 95 else 170) + size / 2
	local y = h - (if small then 90 else 210) + size / 2
	return Vector2.new(x, y), size
end

-- Centre (pixels d'écran) et taille (pixels) d'un emplacement
function Thumb.slot(slot: Slot): (Vector2, number)
	local center, size = Thumb.jump()
	local o = OFFSETS[slot]
	local s = SIZES[slot]
	-- Écart compté sur la taille du saut, mais jamais moins que ce qu'il faut pour ne pas
	-- toucher le saut avec un bouton plus gros que lui
	local unit = math.max(size, s.min)
	return center + o * unit, math.max(size * s.k, s.min)
end

-- Place un bouton (AnchorPoint au centre) dans son cadre mis à l'échelle
function Thumb.place(button: GuiObject, slot: Slot, canvas: GuiObject, scale: number)
	local center, size = Thumb.slot(slot)
	local origin = canvas.AbsolutePosition
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromOffset((center.X - origin.X) / scale, (center.Y - origin.Y) / scale)
	button.Size = UDim2.fromOffset(size / scale, size / scale)
end

-- Suit un bouton : replacé quand l'écran change (rotation, clavier, saut qui apparaît)
function Thumb.follow(button: GuiObject, slot: Slot, canvas: GuiObject, getScale: () -> number)
	local last = 0
	button:GetPropertyChangedSignal("Visible"):Connect(function()
		if button.Visible then
			last = os.clock()
			Thumb.place(button, slot, canvas, getScale())
		end
	end)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < 0.5 or not button.Visible then
			return
		end
		last = now
		Thumb.place(button, slot, canvas, getScale())
	end)
end

return Thumb
