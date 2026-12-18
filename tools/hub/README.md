# Outils de construction du hub (sprint 03A)

Modules Luau exécutés **dans Studio** (Edit) pour construire le port « Village tropical de
Récup & Fils ». Ils ne sont pas dans le jeu : `default.project.json` les synchronise dans
`ServerStorage.HubTools` de la place de test uniquement.

| Module | Rôle |
|---|---|
| `Layout` | Le plan en données : zones, 20 parcelles, quais, repères (PORT_VERSION 6). |
| `Kit` | Petites fonctions de construction (pièces, textes, repères). |
| `Blockout` | Construit `Workspace.Lobby` en volumes (lot 1). |
| `Property` | Socle commun d'une propriété : 20 emplacements en 5 meubles, comptoir, caisse, lutrin, atelier réservé. |
| `Tiers` | Calques cumulatifs des paliers 2 à 5 (`Workspace.StandTiers`). |

Le résultat est retouché dans Studio si besoin, puis exporté en `.rbxm` dans `assets/server/`
(`StandTiers.rbxm`, `HubMeshes.rbxm`, `Port.rbxm`) : **c'est le fichier exporté qui fait foi**.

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

## Export en .rbxm sans fenêtre

Même méthode que le README principal : `SerializationService:SerializeInstancesAsync({ objet })`,
encodé en base64 avec `EncodingService`, puis décodé dans le fichier `.rbxm`.

## Test visuel des propriétés (Play, Studio seulement)

Commande DebugHook `showcase` : `hook:Invoke("showcase", joueur, palier, nombre, index?)`
habille les propriétés libres au palier voulu avec `nombre` objets (toutes, ou seulement `index`).
