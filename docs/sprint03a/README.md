# Sprint 03A — refonte du hub « Village tropical de Récup & Fils » : rapport de passation

Destinataires : Codex (audit, QA, direction de production) et Cyrille.
Branche `feature/lot1-ascension`, commits locaux seulement (rien de poussé, rien de publié,
aucune dépense). Point de restauration : tag `sprint03a-avant` (commit 51467f3).

| Lot | Commit | Contenu |
|---|---|---|
| 1 | 714c436 | Implantation en volumes, circulation testée |
| 2 | cb38f9a | Propriété de référence, paliers 2 à 5 en calques Studio, test à 400 objets |
| 3 | b289102 | Direction artistique, village exporté dans `Port.rbxm` (port v7) |
| 4 | a6c0baa | Réintégration fonctionnelle vérifiée |
| 5 | 678b3c2, 43a736b | Budget d'ombres, ponton rétabli, ombres des paliers, documentation |

Toutes les mesures sont dans [MESURES.md](MESURES.md). **Elles sont toutes simulées dans Studio**
(un joueur de test, PC, plus l'émulateur iPhone XR de Studio). Aucun test avec de vrais joueurs ni sur un vrai téléphone.

## Avant / après

| | Avant (sprint 02) | Après (sprint 03A) |
|---|---|---|
| Vue aérienne | ![](captures/avant-aerien.jpg) | ![](captures/lot5-400objets-aerien.jpg) |
| Apparition | ![](captures/avant-apparition.jpg) | ![](captures/lot3-apparition.jpg) |
| Menu principal | ![](captures/avant-menu.jpg) | ![](captures/lot3-menu.jpg) |

Autres vues : place ([lot3-place](captures/lot3-place.jpg)), quai et arche
([lot3-quai-arche](captures/lot3-quai-arche.jpg), [lot5-ponton](captures/lot5-ponton.jpg)), laverie
([lot3-laverie](captures/lot3-laverie.jpg)), comptoir ([lot3-comptoir](captures/lot3-comptoir.jpg)),
palace ([lot3-palace](captures/lot3-palace.jpg)), phare ([lot3-phare](captures/lot3-phare.jpg)), rue
du marché ([lot3-rue-marche](captures/lot3-rue-marche.jpg)), plage ([lot5-plage](captures/lot5-plage.jpg)).

Propriétés : niveau 1 ([propriétaire](captures/lot2-niveau1-proprietaire.jpg),
[4 objets](captures/lot2-niveau1-4objets.jpg)), niveau 3 ([12 objets](captures/lot2-niveau3-12objets.jpg)),
niveau 5 ([20 objets](captures/lot2-niveau5-20objets.jpg)), 400 objets
([rue](captures/lot5-400objets-rue.jpg), [aérien](captures/lot5-400objets-aerien.jpg)).

## Ce qui a changé

- **Le port** (`assets/server/Port.rbxm`, version 7) est le village complet :
  - place de 40 × 40 avec rose des vents, panneau d'orientation, bancs, guirlandes et palmiers ;
  - promenade de 24 studs, de la terrasse d'arrivée (Sud) au quai ;
  - quai avec arche RÉCUP & FILS, ponton et 3 navettes ;
  - laverie ouverte (bacs, mousse, bulles) et Comptoir de plongée ;
  - phare, barque orange, bouées, plages et îlots ;
  - 20 propriétés en 4 quartiers ;
  - couronne Art déco du palace dans la brume violette.

  Il est construit par `tools/hub/Village.luau`, puis exporté. Mode d'emploi dans
  [tools/hub/README.md](../../tools/hub/README.md).
- **Propriétés** :
  - socle commun (`tools/hub/Property.luau`) : 20 emplacements en 5 meubles qui apparaissent une fois débloqués, comptoir, caisse, lutrin « Consulter mes collections », atelier fermé ;
  - paliers 2 à 5 en calques Studio (`assets/server/StandTiers.rbxm`), appliqués par `src/lobby/Displays.luau`.
- **Client** (`src/client/PortMood.luau`) : le décor tagué `PortOnly` est masqué hors du port. Les bouées (`Bob`) et les palmiers (`Sway`) sont animés à moins de 220 studs de la caméra.
- **Inchangés** : économie, hôtel, Groom, interface (sauf l'écran « catalog » ouvert par le lutrin), monétisation.

## Résultats principaux (simulés)

| Exigence du brief | Mesure |
|---|---|
| Apparition → navettes en moins de 10 s | 9,8 s (navettes 1 et 3), 10,2 s (navette 2, au bout du ponton) |
| Retour d'expédition près du nettoyage | 9,4 studs du bac (21,5 au lot 1) |
| Ligne de vue apparition → navettes → palace | oui (captures apparition et menu) |
| Fonctions du port | boutique, lutrin, cloche, photo, plongeoir, embarquement, retour : toutes fonctionnent (lot 4) |
| 20 objets sur une propriété | oui, palier 5 |
| Évaluation à 400 objets | 380 objets + 1 propriété joueur : 60 images/s sur PC, 237 000 triangles à l'apparition |
| Port vide, apparition | 126 000 triangles, 372 appels de dessin (553 000 et 952 avant le lot 5) |
| Téléphone (émulateur iPhone XR, qualité 5) | apparition 91 000 triangles, 311 appels ; interface et axe de vue lisibles |

## Problèmes connus et points ouverts

1. **Navette 2 à 10,2 s** de l'apparition (objectif < 10 s). Pour gagner 0,5 s : rapprocher la terrasse d'arrivée de la place, ou raccourcir le ponton. Non fait, à arbitrer avec les cotes.
2. **Emprise plus grande que le brief** : terre ferme de 224 × 130 studs, plages comprises 296 × 166, pour environ 200 × 160 demandés. Ces cotes sont **proposées**, pas validées (voir `docs/DECISIONS.md`).
3. **Mobile testé seulement dans l'émulateur** de Studio (iPhone XR, voir MESURES.md). Images par seconde, chaleur et mémoire restent à mesurer sur un vrai téléphone. Risque principal : les 159 lumières du cas maximal.
4. **Voyage entre les deux places non testé** : les IDs de places valent 0 et il n'y a pas de publication. Les deux projets se construisent avec Rojo et le port y est inclus.
5. **Bout du plongeoir** : en sautant exactement à son extrémité, le personnage peut s'y accrocher (état « grimper »). C'était déjà le cas de l'ancien plongeoir, repris tel quel.
6. **Pathfinding** : le fond marin est praticable pour le pathfinding de Roblox, donc un chemin calculé peut passer par l'eau. Sans effet pour les joueurs (le filet de sécurité les repêche). À traiter avec un `PathfindingModifier` si des PNJ viennent un jour au port.
7. **Tags en double** : `CollectionService:GetTagged` voit aussi les copies dans `ServerStorage` (`StudioAssets.Port`, `PortParts`). `PortLife`, `Displays` et `Shuttles` filtrent sur le port. `Lobby.luau` pose ses invites sur toutes les pièces taguées, y compris ces copies invisibles : c'est sans effet visible.
8. **Barque décorative** : `RecupBoat` contient une pièce nommée `Board`, reprise de l'ancien port. Les navettes ne la lisent pas.
9. **Console** : seul l'avertissement `rbxassetid://203785492` (type d'asset) apparaît. Cet identifiant n'est ni dans `src` ni dans `tools`.
10. **Régression corrigée au lot 5** : le plancher du ponton manquait depuis le lot 3. Le test du lot 4 ne l'avait pas vu, parce que le personnage était placé directement sur la navette. Les trajets à pied du lot 5 couvrent désormais ce cas.

## Arbitrages demandés à Cyrille

- Valider ou corriger les cotes proposées (emprise, ordre d'attribution des propriétés, contenu des paliers) : `docs/DECISIONS.md`, section du 18 décembre.
- Accord pour une publication privée de test, pour mesurer sur téléphone et tester le voyage port ↔ partie.
- Rappel : l'arbitrage économique du sprint 02 (`docs/ECONOMIE-SPRINT02.md`) est toujours en attente.

## Pour reprendre le travail

1. Lire `docs/DECISIONS.md` et `tools/hub/README.md`.
2. Modifier `tools/hub/*.luau`. Reconstruire dans Studio avec une copie fraîche de `HubTools` : le cache de `require` garde l'ancienne version.
3. Exporter `Workspace.Lobby` dans `assets/server/Port.rbxm` en trois morceaux base64.
4. Si les repères changent, augmenter `L.Version` et `PORT_VERSION` ensemble.
5. Vérifier en Play : tags présents sous `workspace.Lobby`, trajets à pied jusqu'aux 3 navettes, invites du port, puis mesures de rendu (vue d'apparition, `SceneAnalysisService`).
