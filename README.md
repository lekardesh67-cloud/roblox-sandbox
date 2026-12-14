# Roblox Sandbox

Projet bac à sable du studio : le code Luau vit dans Git et est synchronisé vers Roblox Studio par **Rojo**. Le reste du jeu (carte, modèles, interfaces) est construit directement dans Studio, à la main ou via le **MCP Roblox Studio**.

## Outils

| Outil | Version | Rôle |
|---|---|---|
| Rokit | 1.2.0 | Gestionnaire d'outils (installe la bonne version de Rojo par projet) |
| Rojo (CLI) | 7.7.1 | Synchronise `src/` vers Studio (épinglé dans `rokit.toml`) |
| Plugin Rojo (Studio) | 7.7.1 | Doit avoir la même version que la CLI |
| MCP Roblox Studio | — | Permet à l'IA de lire et modifier la place ouverte dans Studio |
| Git + GitHub | — | Versionnement du code (`lekardesh67-cloud/roblox-sandbox`) |

Rokit est installé dans `%USERPROFILE%\.rokit\bin`, qui doit être dans le PATH utilisateur (type `REG_EXPAND_SZ`). Après une modification du PATH, rouvrir le terminal, voire se déconnecter de Windows.

## Installation sur une nouvelle machine

```powershell
rokit install        # installe Rojo 7.7.1 d'après rokit.toml
rojo --version       # doit afficher Rojo 7.7.1
```

Puis installer le plugin Rojo 7.7.1 dans Studio (`rojo plugin install`).

## Structure

```
default.project.json   # carte fichiers -> instances Roblox
rokit.toml             # versions des outils
src/
  server/  -> ServerScriptService.Server            (Script, init.server.luau)
  client/  -> StarterPlayer.StarterPlayerScripts.Client (LocalScript, init.client.luau)
  shared/  -> ReplicatedStorage.Shared              (Folder de ModuleScripts)
```

Conventions de nommage Rojo : `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript, `init.*.luau` = le dossier devient ce script.

## Jeu : Escape With the Loot (prototype, lot 1 « Ascension »)

Cahier des charges : GD-001 V1.1. Hôtel de 6 niveaux qui se remplit d'eau ; on fouille, on remplit son sac et on s'extrait au 3e (sortie de secours) ou sur le toit (radio + hélicoptère).

### Modifier le jeu sans toucher au code

| Fichier | Contenu |
|---|---|
| `src/shared/Config/Tuning.luau` | Tous les réglages : eau (préparation 20 s, 100 s/étage), oxygène, sac, temps des sorties, garantie de butin, engagement après l'étage 4 |
| `src/shared/Config/Floors.luau` | Un bloc par niveau (nom, sortie, quantité et rareté du butin). Ajouter un étage = ajouter un bloc ; le dernier est le toit |
| `src/shared/Config/Items.luau` | Catalogue du butin (nom, rareté, valeurs, étage minimum, tags). Ajouter un objet = ajouter une ligne |
| `src/shared/Config/Building.luau` | Dimensions du bâtiment généré |

### Architecture

- `src/server/Expedition.luau` : machine à états (Lobby → Countdown → Prep → Rising → Ending), eau, oxygène, sac, sorties, bilan. Toute la logique des crédits est côté serveur.
- `src/server/Loot.luau` : tirage et rendu du butin, avec garantie de 150 cr par joueur avant la 1re sortie.
- `src/server/HotelBuilder.luau` : génère l'hôtel et le lobby en blocs. Les systèmes retrouvent les points clés par **tags** (`HotelStart`, `LootSpawn`, `FirstItem`, `MidExit`, `Radio`, `Helipad`, `LobbySpawn`, `LobbyStart`) : un hôtel modélisé à la main dans `Workspace.Hotel` avec ces tags remplace le générateur.
- `src/client/Hud.luau` : interface (étage, sac, valeur à risque, banque, oxygène, bandeau de phase, sac plein, bilan).
- `src/shared/Net.luau` : noms des RemoteEvents.

⚠️ Si `Workspace.Hotel` ou `Workspace.Lobby` existe déjà dans la place, il est réutilisé tel quel. Après une modification de `Building.luau` ou `Floors.luau`, supprimer ces deux modèles dans Studio pour que le générateur les reconstruise.

### Tester dans Studio

Lancer Play, aller sur le tapis vert du lobby et maintenir E. En Studio uniquement, `ServerStorage.DebugHook` (BindableFunction) accepte : `state`, `start`, `midExit`, `radio`, `skipWater` (avance l'eau de N secondes).

Hors périmètre du lot 1 (lots suivants) : monstre, bruit, sprint, consommables et leurre (lot 2), boutique et sauvegarde (lot 3), coopération avancée (lot 4). Les crédits ne sont pas encore sauvegardés entre deux sessions.

## Travailler au quotidien

1. Dans le dossier du projet : `rojo serve` (port 34872).
2. Dans Studio : plugin Rojo → **Connect**, vérifier la liste des changements, puis **Accept**.
3. Modifier les fichiers dans `src/` : Studio se met à jour automatiquement.
4. Arrêter : **Disconnect** dans Studio, puis Ctrl+C dans le terminal.

## Règles de cohabitation Rojo / Studio / MCP (important)

Rojo ne synchronise que **dans un sens : fichiers → Studio**. Il ne gère que trois zones :

- `ServerScriptService.Server`
- `StarterPlayer.StarterPlayerScripts.Client`
- `ReplicatedStorage.Shared`

Comportement vérifié par test le 14/12/2026 :

| Action | Résultat |
|---|---|
| Objet créé dans Studio/MCP **hors** de ces 3 zones (Workspace, autre dossier de ReplicatedStorage, autre script de ServerScriptService…) | Conservé ✅ |
| Objet créé dans Studio/MCP **dans** une de ces 3 zones | Supprimé à la reconnexion de Rojo ❌ |
| Script géré par Rojo modifié dans Studio/MCP | Écrasé dès que le fichier change ❌ |

Précautions :

1. **Le code des 3 zones se modifie uniquement dans les fichiers `src/`**, jamais dans Studio ni via MCP.
2. **Tout ce qui est construit dans Studio va hors des 3 zones** (ex. `Workspace`, `StarterGui`, `ReplicatedStorage.Assets`, `ServerStorage`).
3. `default.project.json` ne définit **aucune propriété** de service ni d'objet de la carte, et chaque service porte `$ignoreUnknownInstances: true` : Rojo ne touche pas à ce qu'il ne connaît pas. Ne pas ajouter `$properties` sur Workspace, Lighting, etc. sans en mesurer l'effet.
4. **Toujours lire la fenêtre de confirmation Rojo avant « Accept »** : si elle annonce une suppression inattendue, cliquer sur **Abort**.
5. Ne pas activer la synchro bidirectionnelle expérimentale (« Two-Way Sync ») du plugin.
6. Les fichiers de place (`.rbxl`, `.rbxlx`) ne sont pas versionnés : la place est sauvegardée par Studio (fichier local ou cloud). Ne jamais lancer `rojo build -o` vers le fichier de la vraie place.
7. Sauvegarder la place dans Studio avant toute grosse modification de `default.project.json`.
8. **Arrêter `rojo serve` (Disconnect + Ctrl+C) avant tout `git switch`, `git checkout`, `git merge` ou `git pull`.** Si les fichiers du projet disparaissent pendant un changement de branche, Rojo 7.7.1 plante (« cannot destroy the root instance of a WeakDom »). Relancer ensuite `rojo serve` et se reconnecter.

Le MCP Roblox Studio et Rojo passent par des canaux séparés (Rojo : HTTP sur `localhost:34872` ; MCP : son propre connecteur Studio) et fonctionnent en même temps sans conflit.

## Git

- Branche principale : `main`. Travailler sur des branches (`setup/...`, `feature/...`) puis fusionner.
- `.gitignore` exclut les fichiers de place, les verrous Studio et `sourcemap.json`.
- `.gitattributes` force les fins de ligne LF pour `.luau`, `.json`, `.toml`, `.md`.
