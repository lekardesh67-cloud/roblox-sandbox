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

Le jeu a **deux lieux** dans la même expérience, et donc deux projets Rojo, plus une place de test qui les réunit :

| Projet | Lieu | Port `rojo serve` | Serveur | Contenu |
|---|---|---|---|---|
| `lobby.project.json` | Port Récup & Fils (environ 20 joueurs) | 34873 | `src/lobby` + modules communs de `src/server` | Port, navettes, présentoirs, mur des trouvailles, boutique, façade de l'hôtel |
| `game.project.json` | Partie (serveur réservé, 1 à 4 joueurs) | 34874 | `src/server` | Hôtel, expédition, bateau de Récup |
| `default.project.json` | Place de test Studio (`Place1.rbxl`) | 34872 | `src/server` + modules de `src/lobby` | Le port **et** l'hôtel : les navettes lancent la partie sur place, sans téléportation |

```
default.project.json   # place de test Studio (rôle « dev »)
lobby.project.json     # lieu « port »
game.project.json      # lieu « partie »
rokit.toml             # versions des outils
src/
  server/  -> ServerScriptService.Server            (Script, init.server.luau) : partie + modules communs
  lobby/   -> ServerScriptService.Server du port    (Script, init.server.luau)
  client/  -> StarterPlayer.StarterPlayerScripts.Client (LocalScript, commun aux deux lieux)
  shared/  -> ReplicatedStorage.Shared              (Folder de ModuleScripts, commun)
  places/  -> ReplicatedStorage.Shared.PlaceRole    (un fichier par projet : lobby, game, dev)
assets/                # modèles construits dans Studio, exportés en .rbxm (communs aux deux lieux)
  replicated/ -> ReplicatedStorage.StudioAssets     (visibles par les clients : objets, interfaces, vignettes)
  server/     -> ServerStorage.StudioAssets         (serveur seulement : décors, pièces, gabarits)
```

Modules communs aux deux lieux : `Shared` (dont `Config`), `Profile` (même DataStore, lisible des deux côtés), `Travel` (téléportations), `Geo`, `ItemModels`, `Hub` (boutique), `World`, `Gear`, `Boats`.

Conventions de nommage Rojo : `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript, `init.*.luau` = le dossier devient ce script.

## Jeu : Escape With the Loot (prototype, lot 1 « Ascension » étendu)

Cahier des charges : GD-001 V1.1, avec deux ajouts validés par Cyrille le 2026-12-15 : les verrous d'étage et la boutique/sauvegarde (avancée du lot 3).

Le « Grand Hôtel Marée » a 6 niveaux et se remplit d'eau. On fouille, on remplit son sac, puis on s'extrait :
- soit au 3e, par la sortie de secours du balcon ;
- soit sur le toit : batterie, puis radio, puis hélicoptère.

### Les deux lieux (décision du 16/12)

- **Le port Récup & Fils** (lieu partagé, environ 20 joueurs). L'hôtel se dresse en face, de l'autre côté de l'eau, ses fenêtres grésillent ; c'est aussi le plan d'arrivée et la vignette.
  - **Navettes** : 3 bateaux à quai servent de file d'attente. On monte par la passerelle (ou « Embarquer »), 4 places. Le premier passager lance un compte à rebours de 15 s, ramené à 3 s quand le bateau est plein ; des inconnus peuvent compléter le groupe. Bouton « Descendre » pour quitter.
  - **Départ** : `TeleportService:ReserveServer` puis `TeleportAsync` vers la place « partie », avec la liste du groupe dans les données de téléportation. Les profils sont sauvegardés juste avant.
  - **Galerie des présentoirs** : un présentoir par joueur, attribué à l'arrivée, avec son nom. La vitrine est vide pour l'instant.
  - **Mur des trouvailles** : 24 cadres vides. Le contenu viendra avec les raretés.
  - **Comptoir de Récup** (boutique) : déplacé au port.
- **La partie** (serveur réservé, 1 à 4 joueurs) : l'hôtel seul, sans hub.
  - Le groupe arrive sur le **bateau de Récup**, amarré devant l'hôtel. La partie démarre dès que tout le groupe annoncé est là (25 s au plus).
  - Les joueurs sortis ou morts attendent sur le bateau, qui monte avec l'eau.
  - À la fin (extraction ou mort de tous), tout le monde retourne au port, le butin déjà crédité et sauvegardé.
- **Difficulté selon le groupe** (`Tuning.Party`) : vitesse et ouïe du Groom, vitesse de l'eau, avec des valeurs simples à équilibrer.

| Joueurs | Vitesse du Groom | Ouïe | Secondes par étage d'eau |
|---|---|---|---|
| 1 | ×0,88 | ×0,8 | 130 |
| 2 | ×0,94 | ×0,9 | 120 |
| 3 | ×1 | ×1 | 110 |
| 4 | ×1,06 | ×1,1 | 100 |

À l'arrivée au port, un menu d'accueil présente le jeu : choix de la carte (seul le Grand Hôtel Marée est jouable, une 2e carte est annoncée « bientôt ») et bouton « Commencer ». Au port, un encart « Ton but » résume la partie en trois étapes. Dans le lieu « partie », pas de menu : on vient du port.

### Level design (sprint 03B : palace Art déco, plans écrits)

Détails : `docs/sprint03b/ARCHITECTURE.md` (plans étage par étage, langage des portes, variations), procédures de génération et de test : `docs/sprint03b/PROCEDURES.md`, rapport de passation : `docs/sprint03b/README.md`.

- **Plans écrits à ~70 %, variations tirées à ~30 %** (graine reproductible) : chaque étage a un grand espace repère et un chemin principal lisible jusqu'à l'escalier suivant.
  - 1er : Grand Hall, réception, escalier d'honneur vers la mezzanine.
  - 2e : mezzanine au-dessus du hall, chambres.
  - 3e : piscine couverte et spa, sortie de secours du balcon, accès VIP.
  - 4e : restaurant gastronomique et cuisines.
  - 5e : salle de bal ouverte sur le ciel par une verrière, suites présidentielles, bureau secret (environ une partie sur trois, derrière une bibliothèque qui pivote).
  - Toit : radio, hélistation, verrière, châteaux d'eau, climatiseurs.
- **Tiré à chaque partie** : attribution de certaines pièces, portes communicantes, porte de service à sens unique, bureau secret, chambre barricadée (au 2e), portes condamnées (on les force en maintenant 3,5 s), état des couloirs, butin.
- **Objectifs** : clé sur le comptoir de la réception (1er), fusible à remettre dans le tableau du local technique (3e, l'étage est sans courant d'ici là), batterie de la radio au 5e. Pas de verrou aux 2e et 4e. Un repère « CLÉ » / « FUSIBLE » se voit à travers les murs de près, puis de partout sur l'étage après 40 s de recherche.
- **Toit** : la radio a besoin de la batterie du 5e.
- **Butin noyé** : l'eau est trouble mais laisse passer la lueur de rareté des objets submergés. On sait qu'il y a quelque chose à repêcher, au risque de manquer d'air.

### Modifier le jeu sans toucher au code

| Fichier | Contenu |
|---|---|
| `src/shared/Config/Tuning.luau` | Réglages : eau (20 s de préparation, 110 s par étage), oxygène, sac, sorties, garantie de butin, engagement après l'étage 4, distance minimale des objectifs aux escaliers |
| `src/shared/Config/Floors.luau` | Un bloc par niveau : nom, escaliers, cœur d'étage, verrous possibles, portes condamnées, thème de couleurs, étalonnage, butin. Le dernier bloc est le toit |
| `src/shared/Config/Items.luau` | Catalogue du butin (les modèles 3D sont dans `src/server/ItemModels.luau`) |
| `src/shared/Config/Upgrades.luau` | Améliorations de la boutique : effets et coûts par niveau |
| `src/shared/Config/Places.luau` | Identifiants des deux places (à renseigner à leur création) et rôle de la place en cours |
| `src/shared/Config/Building.luau` | Plan de l'hôtel en données : pièces, portes, atrium, balcon ; emplacement du port (`Port`) et du bateau de Récup (`RescueBoat`) |

### Architecture

- `src/server/Expedition.luau` : machine à états (lieu partie : Waiting → Prep → Rising → Ending → Leaving ; place de test : Lobby → Prep → Rising → Ending → Lobby). Gère l'eau, l'oxygène, le sac, les sorties et le bilan. Toute la logique des crédits est côté serveur.
- `src/server/Objectives.luau` : verrous d'étage, grilles d'escalier, clés, fusibles et batterie. L'objectif de chaque étage est publié dans l'attribut `Objective_<n>`.
- `src/server/Doors.luau` : portes condamnées. Un parcours de graphe garantit que chaque pièce reste accessible.
- `src/server/Loot.luau` et `ItemModels.luau` : tirage et rendu du butin, avec une garantie de 150 cr par joueur. Chaque objet (butin, clé, fusible, batterie, objets de survie) a un modèle détaillé construit en pièces, sans asset à télécharger ; le modèle texturé de `Config/ItemMeshes.luau` le remplace quand il se charge.
- `src/server/Profile.luau` : sauvegarde DataStore des crédits, du record et des améliorations. Le jeu bascule en mémoire si les DataStores sont inaccessibles (place non publiée).
- `src/server/Travel.luau` : téléportations port ⇄ partie (serveur réservé, données du groupe, nouvel essai automatique). `src/server/Difficulty.luau` : réglage selon la taille du groupe.
- `src/lobby/` : le port. `Lobby.luau` (assemblage, boutique, filet de sécurité), `Port.luau` (décor), `Shuttles.luau` (navettes), `Displays.luau` (présentoirs), `HotelFacade.luau` (l'hôtel vu du quai). `src/server/Boats.luau` construit les navettes et le bateau de Récup.
- Génération du décor :
  - `HotelLayout.luau` : plans écrits du sprint 03B, tirage des variations, validateur (`check`, `validate`) ;
  - `HotelBuilder.luau` : structure de l'hôtel ;
  - `Interiors.luau`, `Furniture.luau`, `Landmarks.luau` : grands espaces (hall, mezzanine, piscine, restaurant, salle de bal, toit), styles de pièces, mobilier Art déco ;
  - `HotelAudit.luau` : outil Studio qui construit des centaines d'hôtels et les contrôle (jamais appelé en partie) ;
  - `Decor.luau` : mobilier ;
  - `CenterRooms.luau` : cœurs d'étage ;
  - `Hub.luau` : ancien camp (sa boutique `Hub.shop` sert au port) ;
  - `World.luau` : orage, ville engloutie, eau ;
  - `Geo.luau` : primitives communes.
- Les systèmes retrouvent les points clés par **tags** : `HotelStart`, `LootSpawn`, `FirstItem`, `MidExit`, `Radio`, `Helipad`, `DoorSlot`, `StairGate`, `FloorLight`, `LobbySpawn`, `MenuCamera`, `ShopCounter`, `DisplaySlot`, `FindSlot`.
- `src/client/MainMenu.luau` : menu d'accueil. `src/client/Hud.luau` : interface (étage, objectif, repères d'objectif, sac, oxygène, boutique, bilan). `src/client/Ambience.luau` : pluie, éclairs, lumières qui grésillent, vue sous l'eau, étalonnage par étage.

⚠️ Si `Workspace.Hotel` ou le port (`Workspace.Lobby`) existe déjà dans la place, il est réutilisé tel quel (l'ancien camp, lui, est remplacé automatiquement par le port). Après une modification de la configuration, supprime `Hotel`, `Lobby`, `SunkenCity`, `RescueBoat` et `FloodWater` dans Studio pour que le générateur les reconstruise.

### Tester dans Studio

Hôtel : validateur des plans, audit des hôtels construits et marche réelle sont décrits dans `docs/sprint03b/PROCEDURES.md`. ⚠️ En mode Édition, Studio garde en cache le premier `require` d'un module : tester sur une copie fraîche (procédure, § 1).

La téléportation ne marche pas dans Studio. Deux replis :
- **Place de test** (`default.project.json`, `Place1.rbxl`) : lance Play, monte dans une navette au quai (passerelle ou « Embarquer ») ; au bout du compte à rebours, la partie démarre sur le même serveur, puis tout le monde revient sur le quai. La boutique est au Comptoir de Récup, côté Ouest du port.
- **Place « partie » seule** (`game.project.json`) : sans données de groupe, la partie part avec les joueurs présents au bout de 3 s, puis recommence à la fin.

À tester après publication (accord de Cyrille) : la vraie téléportation port ⇄ partie, les serveurs réservés et la relecture du profil d'un lieu à l'autre. Il faudra d'abord créer les deux places dans l'expérience et renseigner leurs identifiants dans `Config/Places.luau`.

En Studio uniquement, `ServerStorage.DebugHook` (BindableFunction) accepte ces commandes :
- `state`
- `start` : lance la partie avec les joueurs présents (sans passer par une navette) ;
- `midExit`
- `radio`
- `solveAll` : ouvre tous les verrous et donne la batterie ;
- `skipWater` : avance l'eau de N secondes ;
- `wakeMonster` : réveille le Groom tout de suite ;
- `monsterTo` : place le Groom à une position (Vector3) ;
- `noise` : fait un bruit de N studs de portée aux pieds du joueur.

**Zone et menu de test du port (sprint 03A.1, Studio seulement).** Dans la place de test et le lieu du port, un carré rayé « 🧪 ZONE DE TEST » (au Sud-Est de la terrasse d'arrivée, vers x = 98, z = −244) porte trois objets sales : Mignonnette, Montre dorée, Caviar. On les ramasse avec le prompt habituel, on les porte au bac, on les nettoie, puis on vend, garde ou expose ; le panneau de la zone les fait réapparaître. La touche **F6** (ou le bouton « 🧪 TEST » en haut à gauche) ouvre le menu : remettre les 3 objets, objet rare ou mythique, +500 / +5 000 / +50 000 crédits, +5 / +10 prestige, niveau de propriété 1 à 5, remplir son stand, profil à zéro.
- Dès la première action de test, le profil passe en **profil de test en mémoire** (pastille « PROFIL DE TEST ») : la vraie sauvegarde est écrite une dernière fois, puis plus jamais pendant la session.
- Tout est vérifié côté serveur (`src/server/DevTools.luau`) : le RemoteEvent `ReplicatedStorage.DevTools.DevAction` n'est créé que si `RunService:IsStudio()` ; le lieu « partie » n'embarque pas le module. Réglages dans `Config/DevTools`.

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

Rojo ne synchronise que **dans un sens : fichiers → Studio**. Il gère trois zones de code, plus deux zones de modèles exportés depuis Studio (voir « Construit dans Studio ») :

- `ServerScriptService.Server`
- `StarterPlayer.StarterPlayerScripts.Client`
- `ReplicatedStorage.Shared`
- `ReplicatedStorage.StudioAssets` et `ServerStorage.StudioAssets` (fichiers `.rbxm` de `assets/`)

Comportement vérifié par test le 14/12/2026 :

| Action | Résultat |
|---|---|
| Objet créé dans Studio/MCP **hors** de ces 3 zones (Workspace, autre dossier de ReplicatedStorage, autre script de ServerScriptService…) | Conservé ✅ |
| Objet créé dans Studio/MCP **dans** une de ces 3 zones | Supprimé à la reconnexion de Rojo ❌ |
| Script géré par Rojo modifié dans Studio/MCP | Écrasé dès que le fichier change ❌ |

Précautions :

1. **Le code des 3 zones se modifie uniquement dans les fichiers `src/`**, jamais dans Studio ni via MCP.
2. **Tout ce qui est construit dans Studio se construit hors de ces zones** (ex. `Workspace`), **puis s'exporte en `.rbxm` dans `assets/`** : c'est le fichier qui fait foi. Ne jamais modifier directement un objet de `StudioAssets` dans Studio : Rojo l'écrase.
3. `default.project.json` ne définit **aucune propriété** de service ni d'objet de la carte, et chaque service porte `$ignoreUnknownInstances: true` : Rojo ne touche pas à ce qu'il ne connaît pas. Ne pas ajouter `$properties` sur Workspace, Lighting, etc. sans en mesurer l'effet.
4. **Toujours lire la fenêtre de confirmation Rojo avant « Accept »** : si elle annonce une suppression inattendue, cliquer sur **Abort**.
5. Ne pas activer la synchro bidirectionnelle expérimentale (« Two-Way Sync ») du plugin.
6. Les fichiers de place (`.rbxl`, `.rbxlx`) ne sont pas versionnés : la place est sauvegardée par Studio (fichier local ou cloud). Ne jamais lancer `rojo build -o` vers le fichier de la vraie place.
7. Sauvegarder la place dans Studio avant toute grosse modification de `default.project.json`.
8. **Arrêter `rojo serve` (Disconnect + Ctrl+C) avant tout `git switch`, `git checkout`, `git merge` ou `git pull`.** Si les fichiers du projet disparaissent pendant un changement de branche, Rojo 7.7.1 plante (« cannot destroy the root instance of a WeakDom »). Relancer ensuite `rojo serve` et se reconnecter.

Le MCP Roblox Studio et Rojo passent par des canaux séparés (Rojo : HTTP sur `localhost:34872` ; MCP : son propre connecteur Studio) et fonctionnent en même temps sans conflit.

## Construit dans Studio : export en .rbxm

Règle du projet (voir `CLAUDE.md`) : tout ce qui est construit dans Studio (modèles, décors, interfaces, modèles du Creator Store, meshes générés) est exporté en `.rbxm` dans le dépôt. Rojo le synchronise dans **les trois projets** : le port, la partie et la place de test le reçoivent à l'identique.

| Dossier du dépôt | Arrive dans Studio | Pour quoi |
|---|---|---|
| `assets/replicated/` | `ReplicatedStorage.StudioAssets` | Ce que les clients doivent voir ou cloner : objets, interfaces, vignettes |
| `assets/server/` | `ServerStorage.StudioAssets` | Ce que seul le serveur place dans le monde : décors, pièces de l'hôtel, gabarits |

Principes :
- **Un fichier = un objet racine**, et le nom du fichier devient le nom de l'objet (`assets/server/Lustre.rbxm` → `ServerStorage.StudioAssets.Lustre`). Mettre de préférence un `Model` ou un `Folder` à la racine.
- **Modèles du Creator Store : supprimer leurs scripts avant l'export.**
- Le code s'en sert ainsi : `ServerStorage.StudioAssets:WaitForChild("Lustre"):Clone()`.
- Un `.rbxm` est binaire : Git ne montre pas de différence lisible. Écrire un message de commit précis (quoi et pourquoi).

### Exporter à la main (dans Studio)

1. Construire l'objet dans le `Workspace`, puis le grouper en un seul `Model` (Ctrl+G) et le nommer.
2. Dans l'Explorateur : clic droit sur l'objet → **Enregistrer dans un fichier…** (*Save to File…*).
3. Choisir le format binaire **.rbxm** et l'enregistrer dans `assets/replicated/` ou `assets/server/` du dépôt.
4. Rojo l'envoie dans `StudioAssets` en quelques secondes. La copie de travail du `Workspace` peut alors être supprimée.
5. Commiter le fichier.

Pour **modifier** un objet déjà exporté : glisser une copie de `StudioAssets` dans le `Workspace`, la modifier, puis l'exporter de nouveau **sous le même nom** (le fichier est remplacé).

### Exporter via le MCP (Claude)

Le MCP ne sait pas écrire de fichier, mais Studio sait sérialiser un objet au format `.rbxm`. Dans `execute_luau` :

```lua
local SS = game:GetService("SerializationService")
local ES = game:GetService("EncodingService")
local obj = workspace.MonModele
return buffer.tostring(ES:Base64Encode(SS:SerializeInstancesAsync({ obj })))
```

Puis décoder le texte obtenu vers le fichier, en une seule écriture : Rojo signale un fichier « malformé » s'il le lit pendant qu'il s'écrit. Exemple en PowerShell, avec le texte placé dans `$b64` :

```powershell
[IO.File]::WriteAllBytes("$PWD\assets\server\MonModele.rbxm", [Convert]::FromBase64String($b64))
```

Méthode vérifiée le 17/12/2026 : elle produit un fichier que Rojo lit dans les trois projets.

### Le port (`assets/server/Port.rbxm`)

Depuis le sprint 03A, le port est le **village tropical de Récup & Fils** (environ 200 × 160 studs, 20 propriétés en 4 quartiers, place à rose des vents, quai et arche, 3 navettes, laverie, Comptoir de plongée, phare, plages et îlots, palace Art déco lointain sous son nuage d'orage). Il est construit dans Studio par `tools/hub/Village.luau` (voir `tools/hub/README.md`), puis exporté ici. `src/lobby/Port.luau` se contente de le cloner dans le monde sous le nom `Lobby`. Fichiers associés dans `assets/server/` : `PortParts.rbxm` (pièces reprises de l'ancien port : cloche, plongeoir, photo, tableaux, phare, lampadaire), `HubMeshes.rbxm` (palmier, rocher, casque de scaphandrier, hibiscus générés), `StandTiers.rbxm` (calques des paliers 2 à 5 des propriétés).
- Le code retrouve les éléments par leurs **tags** : `Stand` (attribut `Index`, 1 = premier attribué), `StandSlot`, `StandTill`, `ShopCounter`, `CleaningStation`, `ContractsBoard`, `Leaderboard`, `PortBell`, `DiveZone`, `DiveReturn`, `PhotoSpot` (attribut `CameraFrom`), `Beacon`, `Marquee` (attribut `Phase`), `ShuttleBerth`, `CollectionBook` (lutrin de chaque propriété), `WorkshopSlot` (atelier, réservé). Ainsi que par les repères `LobbySpawn`, `ReturnSpawn` (retour d'expédition, au bac de lavage) et `MenuCamera`. Tags d'ambiance lus par `src/client/PortMood.luau` : `PortOnly` (palace lointain, brume, nuage d'orage et fond marin Nord, masqués hors du port), `StormFlash` et `LightningBolt` (éclairs du nuage), `Bob` (bouées qui dansent), `Sway` (palmiers qui ondulent). Les garder en modifiant le modèle.
- Depuis le sprint 03A.1, chaque client **masque au port** l'hôtel jouable (`Hotel`, place de test) et la façade du lieu du port (`HotelFacade`) : c'est le palace lointain (`DistantPalace`, z = 300) qu'on voit du quai. Liste réglable dans `Config/PortMood.HideAtPort` ; l'hôtel ne bouge pas et réapparaît en expédition.
- Panneau des travaux (`UpgradeBoard`) devant chaque propriété, au bord de la rue : c'est là que le propriétaire construit le niveau suivant (voir `Config/Collection.Property`). La caisse (`Till`) se récupère avec la touche **R** (manette : Y), l'invite « Gérer mon stand » du comptoir restant sur E.
- L'attribut `Version` du modèle doit valoir `PORT_VERSION` dans `Port.luau` (8 aujourd'hui, sprint 03A.1).
- Attention : `CollectionService:GetTagged` voit aussi `ServerStorage`. Les copies de `StudioAssets` (`Port`, `PortParts`) portent les mêmes tags : chercher toujours sous `workspace.Lobby` (comme `PortLife`), jamais le premier résultat global.
- Les dimensions du port (`Config/Building`, `Port.rect`) et les abscisses des navettes (`Config/Tuning`, `Port.Berths`) doivent rester d'accord avec le modèle.
- L'ambiance (coucher de soleil, sons, phare, fenêtres de l'hôtel) se règle dans `Config/PortMood`.

### Le kit d'interface (`assets/replicated/UiKit.rbxm`)

Style « simulateur » validé par Cyrille : formes épaisses et arrondies en relief, police Fredoka One, fonds bleu lagon, boutons d'action orange bouée, cadres en bois clair. Couleurs de rareté inchangées.
- Les modèles sont construits dans Studio : `Button`, `Panel`, `Pill`, `ItemCard` (carte de la collection), `BagSlot` (case du sac et de la ceinture), `PortWindow` (fenêtre Collection, Réserve et Stand) et `HudButton`. La palette est dans les attributs du dossier (`Lagoon`, `Deep`, `Orange`, `Wood`, `Ink`). `src/client/Kit.luau` les clone et les remplit.
- Les fonds sont des images 9-slice téléversées (panneau, bouton, cadre, case, pastille), générées par `tools/ui-kit/make-9slice.ps1`. Pour un nouveau téléversement, `tools/ui-kit/serve.ps1` les sert en local, car le MCP n'accepte que des adresses http.
- `tools/ui-kit/build-kit.luau` reconstruit le kit de zéro, dans `ReplicatedStorage.UiKit_Build`. `tools/ui-kit/export-kit.luau` l'exporte en base64, avec la commande de décodage en tête de fichier.
- **Ne pas poser de `UICorner` sur une image 9-slice** : il en abîme les coins. Pour un contour arrondi (sélection, marquage), utiliser un cadre transparent à part, avec son propre `UICorner` et son `UIStroke` (voir `SelectRing`).

## Hors Git

Ces réglages vivent sur Roblox (paramètres de l'expérience, sur le Creator Hub ou dans Studio) et ne peuvent pas être dans le dépôt. À refaire à la main si l'expérience est recréée, et à tenir à jour ici.

| Réglage | Où | État au 17/12/2026 |
|---|---|---|
| Expérience et ses deux lieux (port, partie) | Creator Hub → Lieux | Pas encore créés : `LobbyPlaceId` et `GamePlaceId` valent `0` dans `src/shared/Config/Places.luau`, à renseigner une fois les lieux créés |
| Lieu de départ | Creator Hub → Lieux | Doit être le port |
| Nombre de joueurs par serveur | Paramètres de chaque lieu | Port : environ 20. Partie : 4 |
| Accès de Studio aux services d'API (DataStores) | Paramètres de l'expérience → Sécurité | Désactivé : en Studio, la progression reste en mémoire |
| Avatar (R15/R6, contrôleur de personnage) | Paramètres de l'expérience → Avatar | Par défaut. Le Character Controller Library est à choisir ici le jour où on l'adopte |
| Nom, description, icône, miniatures, genre, appareils | Paramètres de l'expérience → Infos de base | À faire avant publication (téléphone en priorité) |
| Questionnaire de maturité, confidentialité, publication | Creator Hub | Jamais sans l'accord de Cyrille |
| Collaborateurs, permissions, Team Create | Paramètres de l'expérience → Permissions | — |
| Fichiers téléversés (textures, sons, meshes générés) | Compte Roblox (Inventaire / Creator Store) | Seuls leurs identifiants `rbxassetid://` sont dans le code |
| Produits et passes (Robux) | Creator Hub → Monétisation | Aucun dans le prototype |
| Données des joueurs | DataStore `EWTL_Profiles_v1` | Hors dépôt par nature |
| Terrain (s'il est utilisé un jour) | Dans la place | Le Terrain ne s'exporte pas en `.rbxm` : il reste sauvegardé avec la place |

## Git

- Branche principale : `main`. Travailler sur des branches (`setup/...`, `feature/...`) puis fusionner.
- `.gitignore` exclut les fichiers de place, les verrous Studio et `sourcemap.json`. Il exclut aussi les `.rbxm`/`.rbxmx`, **sauf ceux du dossier `assets/`**.
- `.gitattributes` force les fins de ligne LF pour `.luau`, `.json`, `.toml`, `.md`, et marque les `.rbxm` comme binaires.
