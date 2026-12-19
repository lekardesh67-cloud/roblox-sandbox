--!strict
-- Commandes du jeu via l'Input Action System (clavier, manette et tactile avec un seul code).
-- Les actions sont créées à l'exécution dans ReplicatedStorage.Inputs (copie locale du client).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = {}

local context: InputContext
local actions: { [string]: InputAction } = {}

local DEFS: { [string]: { keys: { Enum.KeyCode }, label: string } } = {
	Flashlight = { keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonY }, label = "Lampe" },
	Sprint = { keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 }, label = "Sprint" },
	Lure = { keys = { Enum.KeyCode.G, Enum.KeyCode.DPadLeft }, label = "Canard" },
	Flare = { keys = { Enum.KeyCode.R, Enum.KeyCode.DPadUp }, label = "Fusée" },
	Bandage = { keys = { Enum.KeyCode.H, Enum.KeyCode.DPadRight }, label = "Bandage" },
	Ping = { keys = { Enum.KeyCode.Q, Enum.KeyCode.DPadDown }, label = "Signaler" },
}

function Controls.start()
	local folder = Instance.new("Folder")
	folder.Name = "Inputs"
	context = Instance.new("InputContext")
	context.Name = "PlayContext"
	context.Priority = 2000
	context.Parent = folder
	for name, def in DEFS do
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, key in def.keys do
			local binding = Instance.new("InputBinding")
			binding.Name = key.Name
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Parent = context
		actions[name] = action
	end
	folder.Parent = ReplicatedStorage
end

function Controls.action(name: string): InputAction
	return actions[name]
end

-- Ajoute un bouton tactile comme déclencheur d'une action.
function Controls.bindButton(name: string, button: GuiButton)
	local action = actions[name]
	if not action then
		return
	end
	local binding = Instance.new("InputBinding")
	binding.Name = "Touch"
	binding.UIButton = button
	binding.Parent = action
end

return Controls
