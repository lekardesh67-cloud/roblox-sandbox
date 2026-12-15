--!strict
-- Bruit : chaque action audible émet un « signal » (position, portée, auteur).
-- Le monstre s'abonne ; les joueurs voient leur propre niveau de bruit (attribut Noise).
-- Aucun autre module n'est requis ici, pour éviter les dépendances circulaires.

local Noise = {}

export type Signal = { position: Vector3, range: number, source: Player?, kind: string }

local listeners: { (Signal) -> () } = {}

function Noise.subscribe(fn: (Signal) -> ())
	table.insert(listeners, fn)
end

function Noise.emit(position: Vector3, range: number, source: Player?, kind: string?)
	if range <= 0 then
		return
	end
	local signal = { position = position, range = range, source = source, kind = kind or "misc" }
	for _, fn in listeners do
		task.spawn(fn, signal)
	end
	if source then
		-- Pic affiché dans l'interface (0 à 1), la décroissance est faite par Survival.
		local level = math.clamp(range / 50, 0, 1)
		if level > ((source:GetAttribute("NoisePeak") :: number?) or 0) then
			source:SetAttribute("NoisePeak", level)
		end
	end
end

return Noise
