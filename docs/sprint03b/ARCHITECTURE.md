# Sprint 03B · Architecture du Grand Hôtel Marée

Lot A : analyse de l'existant, plans cotés des 6 niveaux et architecture technique.
Les plans ci-dessous sont aussi la source du générateur (`src/server/HotelLayout.luau`) :
ce qu'on lit ici est ce que le jeu construit.

## 1. Ce qui existe et pourquoi ça frustre

| Élément | Aujourd'hui | Problème |
|---|---|---|
| Générateur `FloorPlan` | Tout est tiré au hasard : place du repère, de l'escalier, 3 à 5 branches, 4 à 6 culs-de-sac, un raccourci. 400 essais pour trouver un plan valide. | Le plan change entièrement à chaque partie : aucun repère spatial durable, labyrinthe garanti (8 à 9 culs-de-sac par étage sur la graine 4242), l'escalier est « au bout du dédale ». |
| Couloirs | Bande de 8 studs dans une cellule de 16, portes de 5 studs. | Trop étroit pour se croiser à 4 ou fuir le Groom (1,5 × un avatar). |
| Pièces | 1 cellule (16 × 16), volumes gris provisoires. | Pas de suites, pas de grandes salles, rien à fouiller visuellement. |
| Repère d'étage | Une seule grande pièce, placée au hasard contre la façade. | Le hall n'est pas monumental, l'escalier n'en part pas, la mezzanine n'a pas de vraie vue. |
| Verrous | Clé / fusible / gravats tirés au hasard à chaque étage, portes condamnées aléatoires (2 à 4 par étage). | Chasse à la clé répétée, fausses pistes, portes condamnées sans logique. |
| Étage 4 | « Chambres condamnées » : ruines + chambres. | Répète l'étage 2 en plus sale, pas d'identité. |

Ce qu'on garde (et réutilise tel quel) : la façade 128 × 96 et ses fenêtres, la grille de
cellules de 16 studs, le contrat `Plan` (modules, liaisons, grille) lu par Doors, Monster,
Vaults, Objectives et le client, les modules de couloir habillés (`Corridor`), la chambre
barricadée, les escaliers en U, le balcon de secours, le toit et l'hélicoptère, l'éclairage
(ZoneMap, coupures, étalonnage par étage), l'eau qui monte.

## 2. Décision d'architecture

**70 % d'architecture écrite, 30 % de variation.** Chaque étage a un plan dessiné à la main
(espaces, circulations, repère, escaliers, sorties). La graine ne fait varier que ce que le
brief autorise : attribution des pièces, portes communicantes, passages de service, pièce
rare, état de certaines zones, mobilier secondaire, butin.

Techniquement : un nouveau générateur `HotelLayout` lit les plans ASCII ci-dessous, applique
les variations avec la graine, et **émet exactement le même contrat `Plan`** que l'ancien
`FloorPlan`. HotelBuilder, Doors, Monster, Vaults, Objectives et le client n'ont rien à
réapprendre. `FloorPlan` reste dans le dépôt (outils `reach`, `toText`, constantes) ; son
tirage aléatoire n'est plus appelé.

Contraintes remises en question :

| Contrainte de 03A | Décision 03B |
|---|---|
| Façade 128 × 96 | **Gardée** (port, eau, toit, hélicoptère, vue lointaine en dépendent). |
| Grille 8 × 6 de 16 studs | **Gardée** comme trame. Les espaces couvrent plusieurs cellules : hall 4 × 4, suites 2 × 2, cuisines 4 × 2, restaurant 5 × 2. |
| 3 à 5 branches, 4 à 6 culs-de-sac | **Supprimée.** Remplacée par : boucles autour de chaque repère, pièces en impasse seulement (jamais un couloir), profondeur latérale ≤ 3. |
| Repère jamais en îlot | **Supprimée.** Le hall et la piscine sont entourés de deux circulations (demande du brief). |
| Un raccourci obligatoire par étage | **Assouplie** : 0 ou 1 porte de service à sens unique, tirée parmi des emplacements écrits. |
| Escalier tiré loin de l'arrivée | **Remplacée** par une pile d'escaliers fixe et lisible (§ 4). |

## 3. Cotes

| Élément | Brief | 03B | Remarque |
|---|---|---|---|
| Grand Hall | ~64 × 64, h 28–36 | 64 × 64, nef de 32 × 64 sur deux niveaux (h 27) | Bas-côtés sous la mezzanine (h 13). |
| Couloir principal (galerie) | 14–18 | 15 (cellule entière) | Habillage `Corridor` en mode ouvert. |
| Couloir secondaire | 10–12 | 10 | Bande de `Corridor` élargie (était 8). |
| Passage de service | 8–10 | 8 | Bande d'origine. |
| Porte simple | 6–8 | 6 × 9 | Était 5 × 9. |
| Porte double | 10–14 | 12 × 10 | Nouvelle, avec enseigne. |
| Escalier monumental | 16–20 | volée de 18 | Hall → mezzanine, droit avec palier. |
| Escaliers d'étage | – | U de 2 × 7 dans 16 × 32 | Inchangés. |
| Chambre | ~20 × 20 | 15 × 15 (1 cellule) | Écart assumé : la trame de 16 reste. |
| Suite | ~32 × 32 | 31 × 31 (2 × 2) ou 31 × 15 (2 × 1) | |
| Plafond | 12–14 | 13 | Hauteur d'étage 14 moins dalle. |

Gabarits de jeu : avatar ~2 × 5, Groom ~3 × 7,5. Une porte de 6 laisse passer le Groom
sans le coincer ; une porte double laisse deux joueurs fuir côte à côte. Tout couloir de
10 et plus permet de croiser un coéquipier. Chaque grande salle garde des allées de 8 studs
libres de mobilier (rien ne bloque une fuite) et des meubles hauts pour casser la ligne de vue.

## 4. Pile d'escaliers

L'escalier d'un étage est l'arrivée de l'étage suivant (même emprise, trou dans la dalle).
Les positions sont fixes : on sait toujours où monter.

| Étage | Arrivée (sortie) | Escalier vers le haut | Verrou |
|---|---|---|---|
| 1 Grand Hall | entrée Sud | **escalier d'honneur** 2 × 2 au fond du hall (cases 3–4, 2–3), volée de 18 | clé passe-partout **posée à la réception** |
| 2 Mezzanine | haut de l'escalier d'honneur (sort au Nord, sur la galerie) | U (6–7, 5), palier (5, 5) | aucun |
| 3 Piscine | (6–7, 5), sort à l'Ouest | U (0–1, 5) « ACCÈS VIP », palier (2, 5) | **fusible** : le tableau du local technique (0, 4) remet le courant de l'accès VIP |
| 4 Restaurant | (0–1, 5), sort à l'Est | U (7, 0–1), palier (7, 2) | aucun |
| 5 Suites | (7, 0–1), sort au Nord | U (0, 0–1), palier (0, 2) | aucun ; batterie de la radio cachée ici |
| 6 Toit | (0, 0–1), sort au Nord | – | radio + hélicoptère (inchangés) |

Point de non-retour gardé : l'étage 3 annonce « SORTIE SUIVANTE : TOIT » au-dessus de
l'accès VIP. Le balcon de secours (sortie intermédiaire) reste au Sud de l'étage 3,
cellule (5, 0), visible depuis la piscine.

## 5. Plans

Lecture : vue de dessus, **façade d'entrée (Sud) en haut**, x de 0 à 7 vers la droite
(une case = 16 studs). Le code de chaque case est le module ; deux cases voisines du même
module ne sont pas séparées.

Légende des bords : `|` `---` mur · espace : même module · `o` ouvert sans mur ·
`.` passage de couloir · `w` arche · `d` porte simple · `D` porte double ·
`?` porte communicante (tirée par la graine) · `>` `<` `v` `^` porte de service à sens
unique (s'ouvre depuis la case d'où part la flèche, tirée par la graine).

### Étage 1 · Grand Hall (émerveillement et malaise)

```
+---+---+---+---+---+---+---+---+
|r1 dc1 DH   H   H   H  Dc2 dr5 |
+-?-+   +   +   +   +   +   +-?-+
|r2 dc1 |H   H   H   H  |c2 dr6 |
+-?-+   +   + o + o +   +   +-?-+
|r3 dc1 |H  oST  ST oH  |c2 dr7 |
+-?-+   +   +   +   +   +   +-?-+
|r4 dc1 |H  oST  ST oH  |c2 dBO |
+-?-+-d-+ w +---+---+ w +-d-+-?-+
|BA  BA DG   G   G   G  DSA  SA |
+   +   +-d-+ w + w +-d-+   +   +
|BA  BA |DI |LF  LF |BG |SA  SA |
+---+---+---+---+---+---+---+---+
```

- **H** Grand Hall (repère) : nef double hauteur au centre (cases 3–4), bas-côtés sous la
  mezzanine (cases 2 et 5). Entrée au milieu de la façade Sud, tapis central, lustre
  monumental, verrière Art déco rétroéclairée au plafond de la nef.
- **ST** escalier d'honneur, visible dès la porte : grille de laiton au pied (clé).
- Réception dans le bas-côté Est (comptoir, casiers à clés, **passe-partout**, premier
  trésor facile) ; salon d'attente et piano à queue dans le bas-côté Ouest.
- Deux circulations autour du hall : par les arches Nord (H → G → H, derrière l'escalier) et
  par les couloirs latéraux c1 / c2 (portes doubles au Sud du hall).
- **G** galerie Nord ; **LF** ascenseurs hors service ; **DI** bureau du directeur ;
  **BG** bagagerie ; **BA** bar américain ; **SA** jardin d'hiver (salon de thé, plantes).
- r1–r7, BO : boutique, salle des coffres, vestiaire, coiffeur, conciergerie… (tirés).
- Apparition non hostile du Groom : en haut de l'escalier d'honneur, sur la mezzanine,
  face à l'entrée (marqueur `GroomCameo`).

### Étage 2 · Mezzanine et chambres (curiosité et suspense)

```
+---+---+---+---+---+---+---+---+
|r1 dc1 DM   M   M   M  Dc2 dr6 |
+-?-+   +   +   +   +   +   +-?-+
|r2 dc1 |M   M   M   M  |c2 dr7 |
+-?-+   +   + o + o +   +   +-?-+
|r3 dc1 |M  oAR  AR oM  |c2 dr8 |
+-?-+   +   +   +   +   +   +-?-+
|r4 dc1 |M  oAR  AR oM  |c2 dr9 |
+-?-+   + o + o + o + o +   +-?-+
|r5 dc1 .G   G   G   G  .c2 dra |
+-?-+-d-+-d-+-d-+-d-+ o +---+---+
|SU  SU |LI |rb |OF >P5 oS2  S2 |
+---+---+---+---+---+---+---+---+
```

- **M** mezzanine (repère) : deux bras au-dessus des bas-côtés, passerelle le long de la
  façade Sud, garde-corps sur le vide de la nef et de l'escalier d'honneur. On voit le
  rez-de-chaussée s'inonder.
- **AR** arrivée de l'escalier d'honneur ; on débouche sur la galerie Nord **G**.
- Les deux ailes (c1 et c2, couloirs de 10) mènent à la galerie, donc à l'escalier **S2** :
  boucle complète autour de l'atrium pour les premières poursuites.
- Chambres numérotées 201–210, suite familiale **SU**, lingerie **LI** (chariots),
  office d'étage **OF** avec porte de service vers le palier (si tirée).

### Étage 3 · Piscine et spa (surprise et décision)

```
+---+---+---+---+---+---+---+---+
|V1 dc1 |PO  PO  PO |TE ?BT  BT |
+-?-+   +   +   +   +-d-+   +   +
|V2 dc1 |PO  PO  PO  PO DBT  BT |
+-?-+   +   +   +   +   +-d-+---+
|HM dc1 DPO  PO  PO  PO Dc2 dM1 |
+-?-+   +   +   +   +   +   +-?-+
|SA dc1 |PO  PO  PO  PO |c2 dM2 |
+-?-+ . +---+ w + w +---+ . +---+
|TC dG   G   G   G   G   G  dLI |
+---+---+ w +-d-+---+ o +---+---+
|S3  S3 oVI |MC  MC |P  oAR  AR |
+---+---+---+---+---+---+---+---+
```

- **PO** piscine couverte (repère) : grand bassin, verrière, plages, transats, palmiers.
  Vue sur la piscine depuis la galerie par deux arches.
- **TE** terrasse : porte vitrée sur le **balcon de secours** (sortie intermédiaire),
  enseigne verte visible depuis la piscine. Optionnelle.
- **BT** bar tropical ouvert sur la piscine ; **V1/V2** vestiaires ; **HM** hammam ;
  **SA** sauna ; **M1/M2** soins ; **LI** réserve de serviettes.
- Zone technique au Nord-Ouest : **TC** local technique (tableau électrique) et **MC**
  machinerie de la piscine. Remettre le fusible dans le tableau rend le courant à
  l'**accès VIP** (**VI** + escalier **S3**). Emplacement prévu pour un futur incident
  d'inondation déclenché par la remise sous tension (marqueur `FloodIncident`).

### Étage 4 · Restaurant et cuisines (tension)

```
+---+---+---+---+---+---+---+---+
|SP dRS  RS  RS  RS  RS |OF |S4 |
+   +   +   +   +   +   +   +   +
|SP |RS  RS  RS  RS  RS dOF |S4 |
+-?-+-D-+---+-d-+-d-+---+-d-+ o +
|BA dc1 dCU  CU  CU  CU dc2 .P4 |
+-?-+   +   +   +   +   +   +---+
|VE dc1 |CU  CU  CU  CU |c2 dPL |
+-?-+ . +-d-+---+---+-d-+ . +---+
|CA dG   G   G   G   G   G  dCF |
+---+---+ o +-d-+-d-+-d-+---+   +
|AR  AR oP  |EP |RE |EC  EC >CF |
+---+---+---+---+---+---+---+---+
```

- **RS** restaurant gastronomique (repère) le long de la façade Sud : tables dressées,
  nappes, banquettes, cloisons basses pour casser la ligne de vue.
- **CU** cuisine professionnelle : îlots, fourneaux, passe vers la salle (deux portes
  battantes), portes vers les deux couloirs et la galerie.
- Trois chemins courts vers l'escalier **S4** : galerie de service + couloir Est ;
  à travers la cuisine ; à travers la salle et l'office **OF**. Aucun verrou.
- Réserves au Nord : épicerie **EP**, réserve sèche **RE**, économat **EC**, chambre
  froide **CF**, plonge **PL**, cave à vins **CA**, vestiaire du personnel **VE**,
  fumoir **BA**, salon privé **SP**.

### Étage 5 · Suites présidentielles (richesse, avidité, tension maximale)

```
+---+---+---+---+---+---+---+---+
|S5 |SA  SA ?GA  GA ?SB  SB |AR |
+   +   +   +   +   +   +   +   +
|S5 |SA  SA |GA  GA |SB  SB |AR |
+ o +---+-d-+ w + w +-d-+---+ o +
|P5 oG   G   G   G   G   G  oP  |
+---+-d-+---+-D-+-D-+---+-d-+---+
|SC  SC ?BR  BR  BR  BR |BU  BU |
+   +   +   +   +   +   +-d-+---+
|SC  SC |BR  BR  BR  BR ?SD  SD |
+-d-+-d-+   +   +   +   +   +   +
|CO |AN ?BR  BR  BR  BR |SD  SD |
+---+---+---+---+---+---+---+---+
```

- Itinéraire de fuite lisible : arrivée à l'Est, **une seule grande galerie G** droite
  jusqu'à l'escalier du toit **S5** à l'Ouest (128 studs). Tout le reste s'y branche.
- **BR** salle de bal (repère) : lustres, piste, scène, deux portes doubles sur la galerie.
- Suites **SA SB SC SD** (2 × 2), galerie d'art **GA**, bureau du propriétaire **BU**,
  cabinet des antiquités **AN**, salle des coffres **CO**. Pièce rare : **bureau secret**
  derrière une bibliothèque (CO devient accessible par un passage dérobé, ~1 partie sur 3).
- La **batterie de la radio** est toujours ici (suite, salle de bal ou coffres).

### Étage 6 · Toit (urgence et soulagement)

Arrivée au Sud-Ouest (0, 0–1). Hélistation au Nord-Ouest (cases 1–2, 4–5), radio au
Nord-Est (6–7, 5), enseigne monumentale sur la façade Sud, châteaux d'eau, groupes de
climatisation, verrière de la salle de bal en saillie, blocs de secours. Les installations
forment des obstacles pour contourner le Groom sans jamais fermer la ligne de vue vers
l'hélistation.

## 6. Langage des portes

| État | Rendu | Logique |
|---|---|---|
| Accessible | Porte ouverte ou battant entrouvert, plaque numérotée, chambranle bois/laiton | `door`, `double` |
| Explorée | Reste ouverte (aucun changement visuel obligatoire) | – |
| Verrouillée | Serrure + marque (coffre, pièce scellée) | `Vaults` |
| Demande un outil | Obstruction identifiable (gravats, porte coincée) | `Vaults` |
| Condamnée définitivement | Planches clouées + « CONDAMNÉ » — exceptionnel, jamais sur un passage obligé | `Doors` (au plus 1 par étage, portes de chambre seulement) |
| Personnel | Porte métallique « SERVICE · PRIVÉ », barre anti-panique d'un seul côté | `OneWayDoor` |

Signalétique : numéros de chambre au-dessus des portes, enseigne au-dessus de chaque porte
double (« BAR AMÉRICAIN », « PISCINE », « RESTAURANT »…), flèches « ESCALIER » au sol des
couloirs du chemin principal, panneau d'étage à chaque arrivée. Les marqueurs d'aide
(clé, fusible, batterie) restent ceux d'Objectives.

## 7. Variations (graine)

Fixe : espaces, circulations, repères, escaliers, sorties, verrous d'étage.

Tiré à chaque partie (déterministe, graine reproductible) :
1. attribution des pièces marquées « tirées » (r1…) dans le répertoire de l'étage ;
2. portes communicantes `?` (environ une sur deux, sans jamais isoler une pièce) ;
3. 0 ou 1 porte de service à sens unique parmi les emplacements `>` de l'étage ;
4. pièce rare (bureau secret de l'étage 5) ;
5. une chambre barricadée : une chambre simple à une seule porte, donc au 2e, le seul
   étage de chambres (11 emplacements différents sur 150 graines) ;
6. état des zones : couloirs effondrés ou inondés (déjà dans `Corridor`), mobilier
   secondaire, lumières en panne ;
7. butin, coffres, pièces scellées (systèmes existants).

## 8. Contrat technique

`HotelLayout.generate(seed, Floors)` renvoie un `Plan` identique en forme à celui de
`FloorPlan` (`floors[i].modules / links / grid / arrival / stair / landmark / terrace /
shortcut / mainPath`), avec quelques champs en plus que les anciens consommateurs ignorent :

| Champ | Rôle |
|---|---|
| `Module.style` | constructeur à utiliser (« grandStair », « suite », « kitchen »…) |
| `Module.band` | largeur praticable d'un couloir (8, 10) ; galeries = cellule entière |
| `Module.exit` | côté par lequel on sort d'une arrivée (U : côté d'entrée ; escalier d'honneur : opposé) |
| `Link.kind` | en plus de `open`, `wide`, `door`, `landmark`, `shortcut` : `merge` (ouvert sans mur) et `double` (porte de 12) |
| `Floor.voids` | trous de dalle écrits (vide de la nef au-dessus du hall) |
| `Floor.marks` | points écrits : réception, tableau électrique, apparition du Groom, incident futur |

Nouveaux genres de modules : `Gallery` (couloir ouvert de 15), et des `Room` de plusieurs
cellules (suites, bar, cuisine…). `FloorPlan.reach` et `FloorPlan.CORRIDOR_LIKE`
continuent de servir.

## 9. Validation prévue

- `HotelLayout.check` sur 100 graines (outil reproductible) : accès à l'escalier depuis
  partout, objectifs, zones de butin, sortie intermédiaire, toit ; aucune pièce isolée ;
  aucune porte condamnable sur un passage obligé ; cohérence des portes ; présence des
  passages de service ; hall et mezzanine superposés.
- Mesures : longueur du chemin principal, profondeur des chemins latéraux, pièces en
  impasse, temps de génération et de construction, nombre de pièces (instances), FPS.
- Marche réelle dans Studio, sans téléportation, étage par étage.
- On sépare la validation logique (outil) de la validation du plaisir (à faire jouer).

## 10. Réalisation

### Lot B · Grand Hall et mezzanine (18 décembre)

Code :
- `src/server/Furniture.luau` : kit de mobilier Art déco low poly (44 meubles, palette
  crème, marbre, laiton, laque, velours). Chaque meuble renvoie ses points de butin, posés
  0,8 au-dessus de la surface (convention de `Loot.spawnAt`).
- `src/server/Interiors.luau` : analyse d'une pièce (cellules, portes, moyeu, allées),
  habillage des murs, plaques, éclairage, styles de pièce (chambre, suite, office, coffres,
  cuisine, hammam…), puis les deux repères écrits du lot : `grandHall` et `mezzanine`.
- `HotelBuilder` : escalier d'honneur (`buildGrandStair`, deux volées de 14 marches et un
  palier à mi-hauteur, pilastres en laiton « ↑ ÉTAGE n »), arrivée de la galerie du 2e
  (`buildGrandArrival`), structure de la nef (piliers, lustre, verrière Art déco sous la
  dalle du 3e), portes doubles de 12 avec plaque des deux côtés, liaisons `merge` sans mur.
- Portes simples élargies à 6 (5 avant) : `Corridor`, `RoomBarricaded` et les fentes de
  porte suivent. Couloirs de 10 (`band`) gérés par `Corridor`.
- Une porte n'est verrouillable que si exactement un côté est une pièce et que le passage
  n'est ni obligé ni secret.

Écarts par rapport au plan écrit :
- Passerelle Sud de la mezzanine profonde de **8** (vide de la nef de z 8 à 32 au lieu de
  6) : 6 studs libres entre garde-corps et façade, plus deux palmiers.
- Les repères des étages 3 à 5 (piscine, restaurant, salle de bal) gardent pour l'instant
  les anciens constructeurs spa et salle de bal ; ils sont remplacés aux lots C et D.

Mesures (Studio, mode édition) :
- Construction complète : 2,8 à 3,6 s ; 11 100 à 11 250 pièces ; 98 lumières.
- `HotelLayout.validate` : 150 graines, 150 valides, 150 bâtiments différents, 2,6 ms par
  plan.
- Butin : 254 à 265 points par hôtel (14 graines). Aucun point dans un mur ou un meuble,
  hors les deux pianos provisoires des étages 4 et 5.
- Accessibilité (pathfinding, depuis l'escalier d'arrivée) : tous les espaces des
  étages 1 à 5 atteints, ainsi que l'escalier suivant.
- Marche réelle en Play (sans téléportation) : départ → comptoir de réception 32 studs,
  2,8 s ; clé prise par l'invite ; comptoir → pied de l'escalier d'honneur 2,9 s ;
  montée jusqu'à la galerie du 2e 4,6 s.

Connu :
- Le pathfinding de Roblox voit une coupure dans la volée basse de l'escalier du 5e vers
  le toit, alors qu'un personnage la monte sans problème (testé en Play). Aucun système
  ne calcule de trajet d'un étage à l'autre (le Groom reste sur son étage), donc sans effet
  en jeu.
- Captures 3D impossibles tant que la fenêtre de Studio est réduite (seule l'interface
  sort). À refaire au lot F.

### Lot C · Piscine, spa, sortie intermédiaire, accès VIP (18 décembre)

- `Interiors.pool` : bassin surélevé de 36 × 32 (margelle de marbre de 1,3, frise de
  mosaïque, fond sombre à lignes d'eau et soleil Art déco, eau translucide), plongeoir,
  échelles de laiton, quatre colonnes Art déco, verrière à 16 vitres et losanges de laiton,
  plages : transats par paires sous parasol le long des fenêtres, chaise de maître-nageur,
  dessertes à serviettes, palmiers. Allées libres entre les quatre portes, les arches et la
  terrasse.
- Le courant compte : verrière, projecteurs immergés et appliques portent l'étiquette
  `FloorLight` ; ils restent éteints pendant la coupure du 3e et s'allument quand le
  fusible est remis. Les blocs de secours restent allumés.
- Sortie intermédiaire : enseigne verte « SORTIE DE SECOURS · BALCON » au-dessus de la
  porte de la terrasse, visible depuis le bassin. La terrasse est meublée (style `terrace`).
- `Interiors.vip` : enseigne « ACCÈS VIP · SUITES PRÉSIDENTIELLES » sur l'arche de la
  galerie, avec un néon doré qui s'allume au retour du courant ; panneau suspendu
  « ↑ SORTIE SUIVANTE : TOIT » ; cordons de velours.
- Nouveaux meubles : transat, parasol, chaise de maître-nageur, desserte à serviettes.
- Indice d'objectif : un objet posé dans le grand espace de l'étage est annoncé « au bord
  de la piscine », « dans le restaurant » ou « dans la salle de bal ».

Mesures :
- Accessibilité (pathfinding depuis l'arrivée du 3e) : tous les espaces, le balcon de
  secours, le tableau électrique et l'accès VIP.
- Marche réelle en Play : arrivée → fusible (sur une desserte de la piscine) 106 studs,
  8,8 s ; → tableau du local technique 92 studs, 6,9 s ; fusible remis, escalier ouvert,
  néon VIP allumé ; → palier VIP 3,2 s ; → pied de l'escalier 2 s ; montée au 4e 3,7 s.
- 8 graines : construction 3,2 s en moyenne, ~11 500 pièces, 259 points de butin, aucun
  point enfoui hors pianos provisoires des étages 4 et 5.

### Lot D · Restaurant, salle de bal, bureau secret, toit (18 décembre)

- `Interiors.restaurant` (4e, 5 × 2 cases le long de la façade Sud) : parquet, tenture de
  soie dorée sur boiseries, tapis rouge de l'allée centrale ; cinq tables dressées le long
  des fenêtres, deux paravents laqués ; estrade d'orchestre à l'Est (piano à queue,
  pupitres, rideau de velours) ; banquettes de velours et tables de deux contre le mur des
  cuisines ; chariot des desserts et éventail doré entre les deux portes de service ;
  pupitre du maître d'hôtel près de la porte double ; trois lustres à pampilles.
- `Interiors.ballroom` (5e, 4 × 3 cases) : parquet sombre, piste de danse en marqueterie
  claire à filets de laiton et médaillon étoilé, scène au Nord (marches, rideau, piano à
  queue, micro), tables rondes de part et d'autre, bar à champagne contre le mur Est,
  pilastres dorés, quatre lustres. Au centre, **la salle s'ouvre sur le ciel** : une
  trémie de 24 × 20 dans la dalle du toit (`HotelLayout.SKYLIGHT`), habillée d'une
  corniche dorée, sous une verrière plate posée sur le toit.
- **Bureau secret** (environ une graine sur trois, 34 % mesuré sur 200) : le passage
  dérobé depuis la suite royale est une bibliothèque garnie (livres, rayonnages) côté
  suite, un panneau de bois sombre côté bureau. Invite « Pousser la bibliothèque » ;
  message « … a découvert un passage secret ! ». Elle ne s'ouvre que depuis la suite.
- `Interiors.roof` : verrière de la salle de bal, deux châteaux d'eau sur pieds (angle
  Sud-Est), cinq groupes de climatisation (bas : on voit par-dessus, on s'y cache),
  quatre cheminées d'aération, six blocs de secours sur poteaux, panneau
  « RADIO DE SECOURS → / ↑ HÉLISTATION » à la sortie de l'escalier. Hélistation et radio
  inchangées. Les anciens équipements aléatoires du toit restent pour le plan 03A.
- Les pianos provisoires (`kit.buildBallroom`) ne servent plus aux étages 4 et 5 ; la
  fonction reste en secours pour un plan sans grand espace écrit.

Écarts :
- Pas de portes battantes aux cuisines : un battant qui ne bloque pas le joueur se lit
  mal en low poly ; les deux portes de service restent ouvertes, encadrées de laiton.
- La batterie peut tomber dans une suite, la salle de bal ou les coffres (règle
  d'Objectives inchangée) ; l'indice dit alors « dans la salle de bal ».

Mesures :
- Accessibilité (pathfinding, graine 4242) : tous les espaces des étages 4 et 5 ; toit :
  arrivée → hélistation 57 studs, arrivée → radio 120 studs (contournement des
  climatiseurs et de la verrière).
- Bureau secret (graine 4) : bibliothèque côté suite, ouverture dégagée des deux côtés ;
  porte ouverte, les 13 points libres du bureau sont atteints depuis la suite.
- Marche réelle en Play (graine 627164, arrivée au 4e par téléportation de diagnostic) :
  palier → restaurant 98 studs, 6,7 s ; → estrade 2,2 s ; → cuisines 2,6 s ; → palier de
  l'escalier 3,6 s ; montée au 5e 74 studs, 4,9 s ; → salle de bal 4,2 s ; → scène 1,9 s ;
  batterie prise sur le banc du piano (« Batterie récupérée : monte jusqu'au toit ! ») ;
  → palier S5 5,8 s ; montée au toit 75 studs, 5,0 s ; → radio 116 studs, 7,7 s, appel
  lancé ; → hélistation 84 studs, 5,6 s.
- Bibliothèque en Play : bloquée côté bureau, ouverte côté suite.
- Points de butin des grands espaces 4e et 5e : tous à 0,8 au-dessus d'un meuble
  (table, banquette, chariot, banc du piano, scène, comptoir), aucun enfoui.
- 8 graines : construction 3,0 à 3,6 s, ~11 950 pièces, 252 à 266 points de butin.
  Validateur : 150 graines valides, 150 bâtiments différents, 2,5 ms par plan.

### Lot E · Variabilité et validateurs (18 décembre)

- `HotelLayout.check` contrôle en plus : ancres d'objectifs (réception du Grand Hall pour
  la clé, tableau électrique dans une pièce pour le fusible, suite / coffres / grand
  espace sous le toit pour la batterie), pièce rare à une seule entrée dérobée qui
  s'ouvre depuis sa pièce d'origine, verrière au-dessus de la salle de bal et loin de
  l'escalier, de l'hélistation et de la radio.
- `HotelLayout.validate` tire chaque graine deux fois (reproductibilité) et relève la
  variabilité : bureau secret, emplacements de la chambre barricadée, couples étage-pièce.
- Nouveau `HotelAudit` (outil Studio) : construit vraiment les hôtels et mesure temps,
  pièces, lumières, butin par étage, butin posé et jamais enfoui, butin des grands
  espaces et de la réception, bibliothèque secrète, ciel de la salle de bal, chemins
  arrivée → escalier et toit → hélistation / radio.
- Procédures : `docs/sprint03b/PROCEDURES.md` (dont le piège du cache de `require` en
  mode Édition, qui faisait tester une ancienne config `Floors`).

Corrections trouvées par l'audit :
- Étagères de réserve : les cartons flottaient ou s'enfonçaient (hauteur ignorée) et
  recouvraient le butin ; ils sont posés à plat et laissent un vide de 1,6 au butin.
- Îlot de cuisine : ustensiles sur la moitié gauche, butin à droite.
- Standard téléphonique : le plateau devient solide (on le traversait).
- Pupitre du maître d'hôtel : élargi, lampe déplacée hors du butin.
- Bar de la salle de bal : seau à champagne et bouteilles déplacés hors du butin.
- Couloir inondé : le butin s'écarte de la planche soulevée.

Variabilité mesurée (150 plans) : 150 bâtiments différents ; pièces en impasse,
portes communicantes et boucles varient à chaque étage (par exemple 2e : impasses 2–13,
portes communicantes 0–8, boucles 11–19) ; bureau secret 33 % ; chambre barricadée sur
11 emplacements du 2e ; 49 couples étage-pièce. Fixes par conception : espaces,
circulations, repères, escaliers et longueur du chemin principal (16, 77, 106, 142,
160 studs du 1er au 5e).

Mesures (100 hôtels construits, graines 1 à 100, chemins compris) : 100 sans anomalie ;
construction 3,0 à 3,4 s (moyenne 3,15) ; 11 770 à 12 045 pièces ; ~100 lumières ;
butin par étage 1er 47–58, 2e 48–54, 3e 39–48, 4e 46–58, 5e 59–67 ; chemins arrivée →
escalier ≤ 42, 55, 109, 116, 112 studs du 1er au 5e. Plans : 150 valides,
reproductibles, 7,2 ms par plan (double tirage compris).

Limite connue : le contrôle « enfoui » regarde un rayon de 0,3 autour du point ; un
objet de butin volumineux peut encore frôler un meuble voisin.

### Lot F · Validation intégrée (18 décembre)

Marche intégrale en Play sans téléportation (du hall à l'extraction en hélicoptère),
captures, validation logique séparée de la validation du plaisir : voir le rapport de
passation `docs/sprint03b/README.md`.
