# Outils de construction du hub (sprint 03A)

Modules Luau exécutés **dans Studio** (Edit) pour construire le port « Village tropical de
Récup & Fils ». Ils ne sont pas dans le jeu : `default.project.json` les synchronise dans
`ServerStorage.HubTools` de la place de test uniquement.

| Module | Rôle |
|---|---|
| `Layout` | Le plan en données : zones, 20 parcelles, quais, repères (`L.Version` = 8, égal à `PORT_VERSION`). |
| `Kit` | Petites fonctions de construction (pièces, textes, repères). |
| `Blockout` | Construit `Workspace.Lobby` en volumes (lot 1). |
| `Property` | Socle commun d'une propriété : 20 emplacements en 5 meubles, comptoir, caisse, lutrin, atelier réservé. |
| `Tiers` | Calques cumulatifs des paliers 2 à 5 (`Workspace.StandTiers`). |
| `Village` | Construit le village final (`Workspace.Lobby`, lot 3) : sols et pavés, place à rose des vents, laverie, comptoir, quai, ponton et arche, vie du port, couronne et brume du palace, nature, marché des 20 propriétés, repères, puis budget d'ombres (lot 5). Reprend des pièces de l'ancien port dans `StudioAssets.PortParts`. |

Le résultat est retouché dans Studio si besoin, puis exporté en `.rbxm` dans `assets/server/`
(`StandTiers.rbxm`, `HubMeshes.rbxm`, `PortParts.rbxm`, `Port.rbxm`) : **c'est le fichier exporté qui fait foi**.

## Piège : le cache de `require` dans Studio

Studio garde en cache un module déjà chargé, même quand Rojo met sa source à jour. Pour
reconstruire après une modification, charger une copie fraîche :

```lua
local tools = game.ServerStorage.HubTools
local copy = tools.Tiers:Clone()
copy.Name = "TiersFresh"
copy.Parent = tools
local folder = require(copy).build()
copy:Destroy()
```

`Village` charge ses voisins (`Kit`, `Layout`, `Property`) : copier tout le dossier.

```lua
local ss = game.ServerStorage
local fresh = ss.HubTools:Clone()
fresh.Name = "HubToolsFresh"
fresh.Parent = ss
require(fresh.Village).build() -- remplace Workspace.Lobby
fresh:Destroy()
```


## Piège : Rojo perd les références (`PrimaryPart`) des `.rbxm` (sprint 03A.1)

`rojo serve` ne recopie pas les propriétés de type référence d'un `.rbxm` : dans
`ServerStorage.StudioAssets`, **aucun** modèle n'a de `PrimaryPart` (vérifié sur 420 modèles),
alors que l'export lui-même les garde (aller-retour `Serialize`/`Deserialize` vérifié). Un modèle
sans `PrimaryPart` pivote sur le centre de sa boîte, d'où le décalage de 4,5 à 10,8 studs des
calques de paliers. Règles :
- Fixer le pivot avec `WorldPivot` (une valeur, que Rojo garde) au moment de construire :
  `Tiers.build` le pose sur la pièce `Origin` de chaque calque.
- Côté jeu, ne jamais compter sur `PrimaryPart` d'un modèle venu de `StudioAssets` :
  `Displays` le remet (`PrimaryPart = Origin`) avant `PivotTo`, et refuse un calque sans `Origin`.

## Export en .rbxm sans fenêtre

Même méthode que le README principal : `SerializationService:SerializeInstancesAsync({ objet })`,
encodé en base64 avec `EncodingService`, puis décodé dans le fichier `.rbxm`.
Le port fait environ 170 000 caractères en base64 : trop pour une seule réponse du MCP. Le
garder dans `_G`, le renvoyer en trois morceaux de 60 000, les recoller avant de décoder, puis
vider `_G`. Avant l'export, renommer la copie `Port` ; après, supprimer le `Lobby` de la
place pour que `Port.build` clone bien le nouveau fichier en Play.

## Test visuel des propriétés (Play, Studio seulement)

Commande DebugHook `showcase` : `hook:Invoke("showcase", joueur, palier, nombre, index?)`
habille les propriétés libres au palier voulu avec `nombre` objets (toutes, ou seulement `index`).
