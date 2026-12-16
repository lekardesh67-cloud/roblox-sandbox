--!strict
-- Chambre barricadée (module étalon) : version provisoire, remplacée par le module final.
local Modules = require(script.Parent:WaitForChild("HotelModules"))

local RoomBarricaded = {}

function RoomBarricaded.build(ctx: Modules.Ctx)
	return Modules.placeholderRoom(ctx)
end

return RoomBarricaded
