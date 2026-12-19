# Grand Hôtel Marée · procédures de génération et de test (sprint 03B)

Ces procédures servent à tout agent qui modifie l'hôtel (plans, intérieurs, mobilier).
Elles se lancent dans Roblox Studio, place de développement, avec Rojo connecté
(`rojo serve default.project.json`, extension Rojo de Studio sur le port 34872).

## 1. Piège du mode Édition : le cache de `require`

En mode Édition, Studio garde le résultat du premier `require` d'un ModuleScript jusqu'à
la fermeture de la place. Après une synchronisation Rojo, un `require` direct rend donc
**l'ancienne version** (constaté le 18/12 : la config `Floors` d'avant le lot B).
La partie (Play) n'est pas concernée : elle repart d'un état neuf.

Avant chaque série de tests en Édition, on travaille sur une **copie fraîche** des modules
serveur et de la config. Coller ceci dans la barre de commande (ou via le MCP) :

```lua
_G.setup03 = function()
	local SSS = game.ServerScriptService
	local old = SSS:FindFirstChild("_Tmp03B")
	if old then old:Destroy() end
	local tmp = Instance.new("Folder")
	tmp.Name = "_Tmp03B"
	for _, c in SSS.Server:GetChildren() do
		if c:IsA("ModuleScript") then c:Clone().Parent = tmp end
	end
	local cfg = game.ReplicatedStorage.Shared.Config:Clone()
	cfg.Name = "Config"
	cfg.Parent = tmp
	for _, m in tmp:GetChildren() do
		if m:IsA("ModuleScript") then
			local s = m.Source:gsub('ReplicatedStorage:WaitForChild%("Shared"%):WaitForChild%("Config"%)', 'script.Parent:WaitForChild("Config")')
			s = s:gsub('Shared:WaitForChild%("Config"%)', 'script.Parent:WaitForChild("Config")')
			m.Source = s
		end
	end
	tmp.Parent = SSS
	return tmp
end
local tmp = _G.setup03()
```

À refaire après chaque modification synchronisée. À la fin : `ServerScriptService._Tmp03B`
se supprime, et **on n'enregistre pas la place** avec un `workspace.Hotel` construit en test.

## 2. Validation des plans (outil, sans construire)

```lua
local HL = require(tmp.HotelLayout)
print(select(2, HL.validate(require(tmp.Config.Floors), 1, 150)))
```

Contrôle chaque graine (`HotelLayout.check`) : pile d'escaliers, grille complète, liaisons
cohérentes, tout accessible depuis l'arrivée, escalier accessible depuis partout, balcon
de secours, aucune porte de pièce sur un passage obligé, jamais de porte simple entre deux
circulations ni de pièce sans porte, pas de couloir en cul-de-sac, profondeur ≤ 4,
mezzanine au-dessus du hall, une chambre barricadée, ancres d'objectifs (réception du
Grand Hall pour la clé, tableau électrique dans une pièce pour le fusible, suite / coffres
/ grand espace sous le toit pour la batterie), pièce rare à une seule entrée dérobée,
verrière au-dessus de la salle de bal et loin de l'escalier, de l'hélistation et de la radio.
Puis **reproductibilité** : chaque graine est tirée deux fois et doit redonner le même plan.

Le rapport donne, par étage, les fourchettes (pièces, impasses, portes communicantes,
portes de service, boucles, profondeur, chemin principal) et la variabilité (bureau
secret, emplacements de la chambre barricadée, couples étage-pièce).

## 3. Audit de l'hôtel construit

```lua
local A = require(tmp.HotelAudit)
print(select(2, A.run(1, 50, true)))   -- ~3,5 min ; puis A.run(51, 50, true)
```

Construit chaque graine et mesure ce que le joueur rencontrera : temps de construction,
pièces, lumières, points de butin par étage ; chaque point posé 0,55 à 1,25 au-dessus
d'une surface visible (le décor compte, pas l'eau ni les débris flottants) et jamais
enfoui dans une pièce visible ; butin dans le grand espace de chaque étage et sur la
réception ; bibliothèque du bureau secret présente si et seulement si le plan l'a tiré ;
ciel visible depuis la salle de bal ; avec `true`, chemins PathfindingService de l'arrivée
à l'escalier à chaque étage, et du toit vers l'hélistation et la radio.

Pour inspecter une graine : `require(tmp.HotelBuilder).build(4242)` puis
`print(workspace.Hotel.PlanText.Value)` (plan en texte, StringValue).

## 4. Marche réelle (Play)

1. Lancer la partie (Play). Le menu principal fige le personnage : appeler
   `game.ServerStorage.DebugHook:Invoke("start")` côté **serveur** pour lancer une manche.
2. Le personnage appartient au client : les déplacements se font côté **client**
   (`Humanoid:MoveTo` le long d'un `PathfindingService:CreatePath({ AgentRadius = 1.5,
   AgentHeight = 6, AgentCanJump = true })`). On mesure studs et secondes.
3. Les objets d'objectif sont dans `workspace.RunObjectives` ; on les prend avec
   `ProximityPrompt:InputHoldBegin()` / `InputHoldEnd()` côté client, à portée.
4. Une téléportation n'est permise que pour rejoindre un étage (diagnostic) ; elle est
   notée comme telle dans le rapport. Tout trajet mesuré est une vraie marche.
5. `DebugHook:Invoke("state")` donne l'état (objectifs, toit, eau, joueurs).
6. Ne pas reconstruire l'hôtel pendant une manche (la manche se désynchronise).

## 5. Captures

`screen_capture` rend l'interface mais la scène 3D sort blanche quand la fenêtre de
Studio est réduite ou masquée. Pour des captures, demander à Cyrille d'afficher Studio ;
ne jamais ramener la fenêtre au premier plan soi-même.

## 6. Repères de mesure

| Mesure | Référence 03B (lots D et E) |
|---|---|
| Plans | 150 graines valides, reproductibles, ~7 ms par plan (double tirage compris) |
| Construction | 3,0 à 3,8 s, ~11 900 pièces, ~100 lumières |
| Points de butin | 1er 47–58, 2e 48–54, 3e 39–48, 4e 47–58, 5e 59–67 |
| Chemins arrivée → escalier | 1er ≤ 42, 2e ≤ 55, 3e ≤ 110, 4e ≤ 118, 5e ≤ 112 studs |
| Bureau secret | ~1 graine sur 3 |
