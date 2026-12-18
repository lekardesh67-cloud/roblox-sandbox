# Sprint 03A — mesures

Toutes les mesures sont **simulées** dans Studio (un seul joueur, PC de développement plafonné
à 60 images/s). Aucune n'a encore été faite avec de vrais joueurs ni sur un vrai téléphone.

## Lot 1 — implantation en volumes

| Mesure | Résultat |
|---|---|
| Apparition → passerelle de la navette 1, marche directe | 8,4 s (objectif < 10 s) |
| Navette 1 → quai de la navette 2 | ≈ 1,2 s de plus |
| Embarquement (marcher sur Board) | Boat = 1, compteur 1 |
| Quitter la navette | retour sur la jetée (62 ; 9,5 ; −112) |
| Boucle complète quai → ruelles → place → plage sud | 39,1 s, aucun blocage, aucune impasse |
| Point de retour → station de lavage (volumes) | 21,5 studs (à rapprocher au lot 3) |

## Lot 2 — propriété de référence

Une propriété (socle seul) : 75 pièces. Calques : palier 2 = 40, palier 3 = 41, palier 4 = 38,
palier 5 = 40 pièces. 20 emplacements d'exposition, en 5 meubles de 4 qui n'apparaissent
qu'une fois débloqués (palier 1 : la table seule).

**Cas maximal** : 19 propriétés libres habillées au palier 5 avec 20 objets chacune
(380 objets), plus la propriété du joueur de test. Construction côté serveur : 0,12 s.

| Vue | Avant correction | Après (objets et petits ornements sans ombre) |
|---|---|---|
| Aérienne (tout le marché) | 1 331 062 triangles, 819 appels de dessin | 543 346 triangles, 519 appels |
| Dans une rue | 1 246 488 triangles, 394 appels | 249 397 triangles, 261 appels |
| Images par seconde (PC) | 60, pire image 28 ms | 60, pire image 30 ms |

Référence (propriétés au palier 1, sans objet) : 117 279 triangles, 303 appels. Les calques des
paliers 2 à 5 coûtent environ 7 000 triangles par propriété ; l'essentiel du coût restant vient
des modèles d'objets générés (environ 1 300 triangles chacun après la correction, LOD automatique).

Instances du port dans le cas maximal : 7 747 pièces, 136 lumières, 146 émetteurs de particules.
**À surveiller au lot 5** (simulation mobile) : les 136 lumières ponctuelles et les émetteurs
des objets dorés ou arc-en-ciel.

## Lot 3 — direction artistique

Tout est **simulé dans Studio** (un seul joueur de test, PC), pas de test avec de vrais joueurs.

Le village est construit par `tools/hub/Village.luau` puis exporté dans `assets/server/Port.rbxm`
(128 Ko, version 7 du port). Contrôle en Play : `Port.build` remplace l'ancien port sauvegardé et
clone le village ; tous les tags attendus par le code sont présents (20 Stand, 20 CollectionBook,
3 ShuttleBerth, LobbySpawn, ReturnSpawn, MenuCamera, CleaningStation, ShopCounter, PortBell,
DiveZone, DiveReturn, PhotoSpot, Leaderboard, ContractsBoard, Beacon, 32 Marquee). Console : rien
de nouveau (avertissement DataStore connu de Studio, `rbxassetid://203785492` qui n'est pas à nous).

| Mesure | Résultat |
|---|---|
| Point de retour → bac de lavage | 9,2 studs (21,5 au lot 1) |
| Port (en jeu) | 2 256 pièces, 26 lumières, 10 émetteurs |
| Vue aérienne | 453 942 triangles, 522 appels de dessin |
| Vue d'apparition | 552 869 triangles, 952 appels de dessin |
| Place centrale | 423 105 triangles, 889 appels de dessin |
| Images par seconde (PC) | 60, pire image 19 ms |

Décor réservé au port (couronne Art déco, brume violette, fond marin Nord : 76 pièces taguées
`PortOnly`) : visible avec le statut `lobby`, masqué avec 0 émetteur actif avec le statut `active`
(vérifié en changeant l'attribut). Bouées (`Bob`, 6) et palmiers (`Sway`, 43) animés côté client,
seulement à moins de 220 studs de la caméra.

**À traiter au lot 5** : les appels de dessin (≈ 950 à l'apparition, 303 pour la maquette du
lot 2) viennent surtout des palmiers et rochers générés et des nombreux matériaux ; piste :
moins de palmiers visibles en même temps, `RenderFidelity` Performance au loin, regrouper les
petites pièces décoratives.

## Lot 4 — réintégration fonctionnelle

Simulé dans Studio, un joueur de test, en déclenchant les vraies invites (ProximityPrompt) côté
client ; aucun test avec de vrais joueurs.

| Fonction | Résultat |
|---|---|
| Attribution de propriété | propriété n° 1 au joueur (attribut Display = 1), palier 1, 4 emplacements |
| Comptoir « Ouvrir la boutique » | fenêtre du Comptoir ouverte, bouton FERMER fonctionne |
| Lutrin « Consulter mes collections » | catalogue ouvert sur l'onglet Collection (0/22), croix de fermeture fonctionne |
| Cloche du port | sonne (compteur BellRings = 1) |
| Point photo | caméra cadrée sur le joueur, palace et couronne en fond, message « Souvenir… » |
| Plongeoir | éclaboussure puis retour sur le ponton en 1,8 s (compteur Dives = 1) |
| Embarquement navette 1 | Boat = 1, départ 6,3 s après, arrivée à l'hôtel (statut active) |
| Sortie de secours de l'hôtel → port | retour en 6 s à 9,4 studs du bac de lavage, écran « Sorti vivant ! » |
| Classement et tableau des contrats | textes affichés, tournés vers la place |
| Phare, ampoules, bouées, palmiers | animés côté client (mesuré au lot 3) |
| Caméra du menu principal | cadre l'axe apparition → place → arche → palace (capture lot3-menu) |
| Façade de l'hôtel (place lobby) | même hauteur de toit (y 74) et même enseigne que l'hôtel : la couronne s'y pose pareil |
| Places lobby et partie | `rojo build` des deux projets réussi (StudioAssets inclus dans les deux) |

Non testé ici : le lavage avec des objets dans le sac (chemin de code inchangé, seule l'invite a
été vérifiée), les navettes 2 et 3 (même code que la 1), le voyage réel entre deux places
publiées (impossible sans publication, IDs de places à 0).

Remarques : la barque décorative `RecupBoat` contient une pièce nommée `Board` (copie de l'ancien
port, sans effet : les navettes ne lisent que leurs propres pièces). En sautant juste au bout du
plongeoir, le personnage peut s'accrocher à son extrémité (état « grimper ») au lieu de tomber ;
comportement de l'ancien plongeoir, à surveiller au lot 5.

## Lot 5 — tests et optimisation

Simulé dans Studio sur PC (un joueur de test) ; pas d'appareil mobile réel ni de vrais joueurs.

### Rendu

La passe d'ombres représentait 74 % des triangles (398 000 sur 537 000) et 59 % des appels de
dessin (562 sur 948) à l'apparition. Correction dans `Village.luau` (`shadowBudget`) : plus
d'ombre pour les pièces de moins de 40 studs³ ni pour les palmiers et rochers générés des plages
et îlots ; les palmiers de la place et de la terrasse gardent la leur. Pièces du port avec ombre :
191 sur 2 703.

| Vue | Lot 3 | Lot 5 |
|---|---|---|
| Apparition | 552 869 triangles, 952 appels | 125 932 triangles, 372 appels |
| Place centrale | 423 105 triangles, 889 appels | 157 181 triangles, 457 appels |
| Vue aérienne | 453 942 triangles, 522 appels | 186 229 triangles, 352 appels |
| Quai | — | 74 405 triangles, 251 appels |
| Images par seconde (PC) | 60, pire image 19 ms | 59, pire image 34 ms |

Ces chiffres comprennent l'hôtel complet de la place de test ; dans la place lobby publiée, il
est remplacé par la façade (`HotelFacade`), plus légère.

### Circulation

| Trajet (marche réelle du personnage, 16 studs/s) | Résultat |
|---|---|
| Apparition → navette 1 | 9,8 s, embarqué |
| Apparition → navette 2 (bout du ponton) | 10,2 s, embarqué (objectif < 10 s dépassé de 0,2 s) |
| Apparition → navette 3 | 9,8 s, embarqué |
| Pathfinding apparition → comptoir, lavage, cloche, photo, plongeoir, phare, propriétés 1, 6, 11, 16, 20 | tous trouvés (63 à 205 studs) |

**Régression trouvée et corrigée** : le plancher du ponton des navettes (entre l'arche et les
trois navettes) manquait depuis le lot 3 ; on tombait à l'eau et on était repêché au lavage. Le
test d'embarquement du lot 4 ne l'avait pas vu (personnage placé directement sur la navette).

### Console et divers

Aucune erreur nouvelle. Port : 26 lumières, 10 émetteurs de particules (hors objets exposés).

### Simulation mobile (émulateur d'appareils de Studio, iPhone XR en paysage, 896 × 414)

Menu, apparition et quai lisibles, commandes tactiles en place, axe apparition → arche → palace
dégagé (captures `lot5-mobile-*`). Rendu au niveau de qualité 5 (ce que Roblox choisit
souvent sur un téléphone moyen) : apparition 90 743 triangles / 311 appels, place 77 662 / 302,
vue aérienne 174 035 / 333, sans passe d'ombres ; la brume violette du palace reste visible.
Réglages du simulateur remis comme au départ (aucun appareil, qualités automatiques).
Reste à faire : un essai sur un vrai téléphone (images par seconde, chaleur, mémoire), après une
publication privée soumise à l'accord de Cyrille.

### Cas maximal dans le village final (380 objets au palier 5)

Commande `showcase` (19 propriétés libres au palier 5 avec 20 objets, plus celle du joueur) :
0,14 s côté serveur ; port à 8 916 pièces, 159 lumières, 156 émetteurs. Les ornements des
paliers passent au même seuil d'ombre que le village (40 studs³ au lieu de 6, `Displays.luau`).

| Vue | Seuil 6 studs³ | Seuil 40 studs³ (dont passe opaque) |
|---|---|---|
| Apparition | 598 987 triangles, 896 appels | 236 779 triangles, 515 appels (opaque 162 029 / 255) |
| Place centrale | 713 664 triangles, 958 appels | 364 797 triangles, 645 appels (opaque 286 282 / 295) |
| Rue des Perles | 914 516 triangles, 833 appels | 640 305 triangles, 532 appels (opaque 570 298 / 231) |
| Aérienne | 796 274 triangles, 696 appels | 672 894 triangles, 560 appels (opaque 662 165 / 258) |
| Images par seconde (PC) | 60, pire image 19 ms | 60, pire image 27 ms |

Le reste du coût vient des modèles d'objets exposés (LOD automatique). Sur téléphone, Roblox
baisse la qualité graphique et coupe les ombres en premier : la passe opaque est le chiffre à
surveiller. Les 159 lumières (projecteurs et ampoules des paliers 4 et 5, objets dorés) restent
le principal risque mobile : à mesurer sur un vrai téléphone.
