--!strict
-- Présentoirs du port : chaque joueur reçoit le sien à l'arrivée, avec son nom sur la plaque.
-- Pour l'instant la vitrine reste vide ; les objets rares y seront exposés avec les raretés.
-- Attribut joueur : Display (numéro du présentoir).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Displays = {}

type Slot = { index: number, anchor: BasePart, label: TextLabel?, owner: Player? }

local slots: { Slot } = {}

local function setLabel(slot: Slot)
	if not slot.label then
		return
	end
	if slot.owner then
		slot.label.Text = `N° {slot.index}\n{string.upper(slot.owner.DisplayName)}`
		slot.label.TextColor3 = Color3.fromRGB(60, 36, 12)
	else
		slot.label.Text = `N° {slot.index}\nLIBRE`
		slot.label.TextColor3 = Color3.fromRGB(120, 100, 70)
	end
end

local function assign(player: Player)
	for _, slot in slots do
		if slot.owner == player then
			return
		end
	end
	for _, slot in slots do
		if not slot.owner then
			slot.owner = player
			slot.anchor:SetAttribute("OwnerId", player.UserId)
			player:SetAttribute("Display", slot.index)
			setLabel(slot)
			return
		end
	end
end

local function release(player: Player)
	for _, slot in slots do
		if slot.owner == player then
			slot.owner = nil
			slot.anchor:SetAttribute("OwnerId", nil)
			setLabel(slot)
		end
	end
end

-- Présentoir d'un joueur (pour y poser plus tard ses objets rares)
function Displays.slotOf(player: Player): BasePart?
	for _, slot in slots do
		if slot.owner == player then
			return slot.anchor
		end
	end
	return nil
end

function Displays.init(port: Model)
	for _, anchor in CollectionService:GetTagged("DisplaySlot") do
		if anchor:IsA("BasePart") and anchor:IsDescendantOf(port) then
			local model = anchor.Parent
			local plate = model and model:FindFirstChild("NamePlate")
			local gui = plate and plate:FindFirstChildOfClass("SurfaceGui")
			table.insert(slots, {
				index = anchor:GetAttribute("Index") :: number,
				anchor = anchor,
				label = gui and gui:FindFirstChildOfClass("TextLabel") or nil,
				owner = nil,
			})
		end
	end
	table.sort(slots, function(a, b)
		return a.index < b.index
	end)
	for _, slot in slots do
		setLabel(slot)
	end
	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

return Displays
