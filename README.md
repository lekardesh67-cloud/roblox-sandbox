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

## Jeu : Escape With the Loot (prototype, lot 1 « Ascension » étendu)

Cahier des charges : GD-001 V1.1, avec deux ajouts validés par Cyrille le 2026-12-15 : les verrous d'étage et la boutique/sauvegarde (avancée du lot 3).

Le « Grand Hôtel Marée » a 6 niveaux et se remplit d'eau. On fouille, on remplit son sac, puis on s'extrait :
- soit au 3e, par la sortie de secours du balcon ;
- soit sur le toit : batterie, puis radio, puis hélicoptère.

Le hub est le camp de « Récup & Fils », installé sur le toit d'une tour engloutie.

À l'arrivée, un menu d'accueil présente le jeu : choix de la carte (seul le Grand Hôtel Marée est jouable, une 2e carte est annoncée « bientôt ») et bouton « Commencer ». Au camp, un encart « Ton but » résume la partie en trois étapes.

### Level design

- **Plan** : un couloir en anneau, des suites d'angle à deux entrées et des chambres communicantes. Des portes sont condamnées au hasard à chaque partie ; on peut les forcer en maintenant 3,5 s.
- **Cœur d'étage** (zone centrale) : chaque étage a le sien.
  - 1er : hall de réception, en double hauteur avec mezzanine au 2e.
  - 3e : spa.
  - 4e : zone effondrée.
  - 5e : salle de bal.
- **Verrous d'étage** : tirés à chaque partie parmi `Floors[i].locks`.
  - Clé de l'étage cachée dans une pièce. L'objectif indique le type de pièce, et un repère « CLÉ » se voit à travers les murs de près, puis de partout sur l'étage après 40 s de recherche.
  - Coupure de courant : trouver un fusible et le remettre dans le tableau électrique. Même aide que pour la clé.
  - Escalier effondré : trouver l'autre escalier.
- **Toit** : la radio a besoin d'une batterie, cachée au 4e ou au 5e.
- **Butin noyé** : l'eau est trouble mais laisse passer la lueur de rareté des objets submergés. On sait qu'il y a quelque chose à repêcher, au risque de manquer d'air.

### Modifier le jeu sans toucher au code

| Fichier | Contenu |
|---|---|
| `src/shared/Config/Tuning.luau` | Réglages : eau (20 s de préparation, 110 s par étage), oxygène, sac, sorties, garantie de butin, engagement après l'étage 4, distance minimale des objectifs aux escaliers |
| `src/shared/Config/Floors.luau` | Un bloc par niveau : nom, escaliers, cœur d'étage, verrous possibles, portes condamnées, thème de couleurs, étalonnage, butin. Le dernier bloc est le toit |
| `src/shared/Config/Items.luau` | Catalogue du butin (les modèles 3D sont dans `src/server/ItemModels.luau`) |
| `src/shared/Config/Upgrades.luau` | Améliorations de la boutique : effets et coûts par niveau |
| `src/shared/Config/Building.luau` | Plan de l'hôtel en données : pièces, portes, atrium, balcon, hub |

### Architecture

- `src/server/Expedition.luau` : machine à états (Lobby → Countdown → Prep → Rising → Ending). Gère l'eau, l'oxygène, le sac, les sorties et le bilan. Toute la logique des crédits est côté serveur.
- `src/server/Objectives.luau` : verrous d'étage, grilles d'escalier, clés, fusibles et batterie. L'objectif de chaque étage est publié dans l'attribut `Objective_<n>`.
- `src/server/Doors.luau` : portes condamnées. Un parcours de graphe garantit que chaque pièce reste accessible.
- `src/server/Loot.luau` et `ItemModels.luau` : tirage et rendu du butin, avec une garantie de 150 cr par joueur.
- `src/server/Profile.luau` : sauvegarde DataStore des crédits, du record et des améliorations. Le jeu bascule en mémoire si les DataStores sont inaccessibles (place non publiée).
- Génération du décor :
  - `HotelBuilder.luau` : structure de l'hôtel ;
  - `Decor.luau` : mobilier ;
  - `CenterRooms.luau` : cœurs d'étage ;
  - `Hub.luau` : camp ;
  - `World.luau` : orage, ville engloutie, eau ;
  - `Geo.luau` : primitives communes.
- Les systèmes retrouvent les points clés par **tags** : `HotelStart`, `LootSpawn`, `FirstItem`, `MidExit`, `Radio`, `Helipad`, `DoorSlot`, `StairGate`, `FloorLight`, `LobbySpawn`, `LobbyStart`, `ShopCounter`.
- `src/client/MainMenu.luau` : menu d'accueil. `src/client/Hud.luau` : interface (étage, objectif, repères d'objectif, sac, oxygène, boutique, bilan). `src/client/Ambience.luau` : pluie, éclairs, lumières qui grésillent, vue sous l'eau, étalonnage par étage.

⚠️ Si `Workspace.Hotel` ou `Workspace.Lobby` existe déjà dans la place, il est réutilisé tel quel. Après une modification de la configuration, supprime `Hotel`, `Lobby`, `SunkenCity` et `FloodWater` dans Studio pour que le générateur les reconstruise.

### Tester dans Studio

Lance Play, puis monte sur le ponton vert « Navette » du camp et maintiens E. La boutique est au Comptoir de Récup.

En Studio uniquement, `ServerStorage.DebugHook` (BindableFunction) accepte ces commandes :
- `state`
- `start`
- `midExit`
- `radio`
- `solveAll` : ouvre tous les verrous et donne la batterie ;
- `skipWater` : avance l'eau de N secondes ;
- `wakeMonster` : réveille le Groom tout de suite ;
- `monsterTo` : place le Groom à une position (Vector3) ;
- `noise` : fait un bruit de N studs de portée aux pieds du joueur.

L'éclairage utilise `Lighting.LightingStyle = Realistic` (remplaçant de l'ancien `Technology = Future`), réglé par `World.setupLighting` et enregistré dans la place.

### Commandes (lot 2 « Survie »)

| Action | Clavier | Manette |
|---|---|---|
| Lampe torche | F | Y |
| Sprint (bruyant, endurance limitée) | Maj | L3 |
| Canard leurre : couine et attire le monstre | G | ◀ |
| Fusée rouge : le monstre n'approche pas | R | ▲ |
| Bandage : soigne une blessure | H | ▶ |
| Mini bouteille d'air | automatique | automatique |

Sur mobile, des boutons tactiles apparaissent.

**Le Groom.** Il est aveugle et chasse au bruit. Il se réveille 25 s après le début de la montée des eaux.
- Marcher fait peu de bruit, patauger plus, sprinter beaucoup.
- Immobile et silencieux, on peut le laisser passer tout près.
- Une première attaque blesse et fait lâcher l'objet le plus précieux du sac, qu'on peut ramasser à nouveau.
- Une seconde attaque sans bandage fait perdre tout le butin.

Réglages : `Tuning.Sprint`, `Tuning.Noise`, `Tuning.Monster`, `Tuning.Survival` et `Config/Consumables.luau`.

Hors périmètre pour l'instant :
- lot 4 : coopération avancée.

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
