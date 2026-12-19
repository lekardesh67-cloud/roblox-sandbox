-- Export du kit d'interface (à lancer dans Studio, mode Edit, via la barre de commande ou le MCP).
-- Sérialise ReplicatedStorage.StudioAssets.UiKit (ou UiKit_Build s'il existe) et renvoie le
-- fichier .rbxm encodé en base64 entre les lignes BEGIN et END. Côté dépôt :
--   awk '/^BEGIN/{f=1;next} /^END/{f=0} f' sortie.txt | tr -d '\n\r' | base64 -d > assets/replicated/UiKit.rbxm
-- puis vérifier que le fichier commence par « <roblox! ». Rojo le synchronise ensuite en
-- ReplicatedStorage.StudioAssets.UiKit.
local rs = game:GetService("ReplicatedStorage")
local src = rs:FindFirstChild("UiKit_Build") or rs.StudioAssets.UiKit
local copy = src:Clone()
copy.Name = "UiKit"
local buf = game:GetService("SerializationService"):SerializeInstancesAsync({ copy })
copy:Destroy()
local s = buffer.tostring(buf)
local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local out = {}
local n = #s
for i = 1, n, 3 do
	local a, b, c = string.byte(s, i, i + 2)
	b = b or 0
	c = c or 0
	local v = a * 65536 + b * 256 + c
	local rem = n - i + 1
	local c1 = bit32.extract(v, 18, 6) + 1
	local c2 = bit32.extract(v, 12, 6) + 1
	local c3 = bit32.extract(v, 6, 6) + 1
	local c4 = bit32.extract(v, 0, 6) + 1
	out[#out + 1] = chars:sub(c1, c1) .. chars:sub(c2, c2) .. (if rem >= 2 then chars:sub(c3, c3) else "=") .. (if rem >= 3 then chars:sub(c4, c4) else "=")
	if #out % 2000 == 0 then
		task.wait()
	end
end
local b64 = table.concat(out)
local lines = { "BEGIN " .. n }
for i = 1, #b64, 20000 do
	lines[#lines + 1] = b64:sub(i, i + 19999)
end
lines[#lines + 1] = "END"
-- Remplissage : force l'outil MCP à enregistrer la sortie dans un fichier (pas de copie à la main)
for _ = 1, 60 do
	lines[#lines + 1] = string.rep("#", 1500)
end
return table.concat(lines, "\n")
