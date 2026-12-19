# Sprint 03A.1 : corrections du hub et progression des propriétés

Rapport de passation (Claude → Codex et Cyrille), 18 décembre 2026, branche `feature/lot1-ascension`.
Commits locaux uniquement : rien n'a été poussé sur GitHub, rien n'a été publié sur Roblox, aucune dépense.

## Ce qui a changé, lot par lot

| Lot | Contenu | Commit |
|---|---|---|
| 1 | Pivots des calques de propriété : Rojo perd `PrimaryPart` (référence) en lisant un `.rbxm`, pas `WorldPivot`. `Tiers.build` fixe donc `WorldPivot` sur le repère `Origin`. `Displays` vérifie chaque calque avant de le poser. | `7004946` |
| 2 | Cinq niveaux de propriété (`Config/Collection.Property`) : le prestige débloque, les crédits paient, le joueur lance les travaux. Migration des anciens profils, ancien bonus de série « suite » remplacé, contrôle serveur, jamais de double paiement. | `0c4db78` |
| 3 | Panneau des travaux devant chaque propriété (`UpgradeBoard`, propriétaire seulement), fenêtre avec conditions, aperçu fantôme de 10 s, chantier animé (sons, particules), emplacements mis à jour aussitôt, objets gardés. Amélioration retirée de la boutique générale. | `0c4db78` |
| 4 | Plus d'ouverture automatique du nettoyage : message, repère « BAC · N À NETTOYER » et bouton « 📍 BAC (N) ». Boutons Collection, Stand et Boutique toujours présents au port. | `ff1e5d0` |
| 5 | Zone de test (3 objets, x = 98, z = −244) et menu F6, Studio seulement, profil de test en mémoire. | `92f94bb` |
| 6 | Village : rose des vents, sols et murs sans scintillement, cloche sur un îlot à l'Est de l'arche, piliers de l'arche sortis du quai, panneau directionnel avec les numéros de stands, repère EMBARQUE plus petit. | `48996d6` |
| 7 | Palace Art déco lointain (z = 300), brume, nuage d'orage, éclairs et tonnerre ; l'hôtel jouable n'a pas bougé (masqué au port par chaque client). | `48996d6` |
| 8 | Validation, corrections trouvées pendant les tests (ci-dessous), documentation. | dernier commit |

### Corrections trouvées pendant les tests du lot 8
- **Caisse impossible à récupérer** : posée à côté de « Gérer mon stand » avec la même touche (E), Roblox n'affichait qu'une des deux invites. La caisse passe sur **R** (manette : Y) et s'affiche toujours. Vérifié au clavier : « +26 cr récupérés ».
- **Panneau des travaux caché** par les pots et urnes de l'entrée aux niveaux 2 à 5 : avancé au bord de la rue.
- **« ⬇ TON STAND ⬇ »** cachait les objets exposés quand on est devant : masqué à proximité, le contour doré reste.
- **Bouton « CONSTRUIRE · 3 000 cr » coupé** : fenêtre élargie et taille de texte minimale abaissée ; vérifié jusqu'à « 25 000 cr ».
- **Menu F6** : « Objet mythique » coupé, devenu « Mythique ».
- **Calque Galerie** : la frise doublait la face extérieure des pilastres (scintillement possible) ; frise ramenée à 16,2 studs. `StandTiers.rbxm` réexporté.
- **Saut de niveau** : message clair (« Construis d'abord … ») au lieu de « déjà faite ».
- Crochet de test `DebugHook` (Studio) : accepte le joueur ou son nom.
- Dernier réglage du nuage d'orage et position du panneau des travaux réexportés dans `Port.rbxm`.

## Tests réellement faits (Studio, Play, 18/12)

Lancement et intégrité
- `rojo build` des trois projets (lobby, game, default) : OK. Les 128 scripts compilent (contrôle `loadstring` dans Studio).
- Port version 8 chargé ; console sans erreur du jeu (seul le message connu 403 DataStore en Studio).
- Outils de test absents hors Studio : `DevTools` n'existe que dans les projets lobby et default, et se coupe si `RunService:IsStudio()` est faux (relecture du code).

Lot 1, pivots
- Après export puis relecture par Rojo, les pivots des calques 2 à 5 sont à (0, 0, 0).
- Niveaux 2 à 5 sur le stand du joueur (rangée A) et sur des propriétés libres des deux rangées (A et B, orientations opposées) avec 4, 8, 12, 16 et 20 objets : écart entre chaque calque et son repère = 0,000 en position et en orientation. Captures 11 et 12.
- Recherche de faces superposées dans un stand au niveau 5 : seule la frise du niveau 4 posait problème (corrigée) ; le stand au niveau 1 n'en a aucune.

Lots 2 et 3, progression
- Fenêtre sans crédits : conditions affichées (prestige 5/5 ✔, crédits 0/500 ✖, « Il te manque 500 crédits »). Le serveur refuse CONSTRUIRE sans débiter.
- Niveau 2 construit depuis la fenêtre : 500 cr débités une seule fois, 8 emplacements, objets conservés, chantier et message « Stand de marché construit ! ». Capture 9.
- Niveau 3 avec prestige 10/12 : bouton grisé, refus serveur, rien débité. Capture 10.
- Aperçu : fantôme bleu 10 s. Capture 8.
- Niveaux 3, 4, 5 par le menu F6 puis « Remplir mon stand » : 12, 16, 20 emplacements remplis.
- Vente depuis la réserve (+25 cr) et récupération de la caisse au clavier (R).
- Fluidité : 60 images/s (plafond de Studio), pire image 19 ms, 5 propriétés habillées, 15 530 pièces.

Lot 4, nettoyage
- 3 objets ramassés dans la zone de test : la fenêtre ne s'ouvre pas seule ; repère « BAC · 3 À NETTOYER » et bouton « 📍 BAC (3) ». Capture 4.
- Au bac, l'invite ouvre « NETTOYAGE 1/3 » ; les 3 objets frottés et gardés ; les boutons de gauche reviennent ensuite et le bouton BAC disparaît.

Lot 5, outils de test
- F6 ouvre bien le menu en Play (Studio ne l'intercepte pas). Capture 6.
- « +500 cr », niveaux, remplissage, prestige : OK. « Profil à zéro » : niveau 1, 0 cr, prestige 0, 4 emplacements, calques retirés, 3 objets de nouveau à ramasser.

Lots 6 et 7, village et palace
- Chemins à pied depuis la place jusqu'aux 3 bornes « Embarquer », sous l'arche : trouvés (recherche de chemin Roblox).
- Plus aucun élément de l'arche sur le quai (balayage des obstacles).
- Cloche sonnée depuis le quai (compteur serveur `BellRings`).
- Éclairs : 20 échantillons allumés en 35 s, éclair visible ; hôtel jouable masqué au port.
- Repère EMBARQUE plus petit et lisible depuis la place ; masqué devant sa propriété. Capture apres_01.

## Reste à vérifier (pas fait)
- **Téléphone et tablette** : émulateur de Studio non piloté pendant ce sprint (une capture mobile « avant » existe, pas d'« après »). À vérifier : lisibilité de la fenêtre des travaux, invites R et E sur tactile (sur mobile, les invites se touchent : pas de conflit de touche), bouton BAC.
- **Embarquement complet** jusqu'à l'expédition et **retour au bac** (repère et message) : seule la logique a été testée dans la zone de test.
- **Plusieurs joueurs** : invites réservées au propriétaire, « j'aime » d'un visiteur, aperçu vu seulement par son auteur.
- **Vrai DataStore** (place publiée) : migration d'un ancien profil réel, sauvegarde du niveau acheté. En Studio, l'accès aux API est fermé (403) et tout est en mémoire.
- **Exposition depuis le nettoyage** (choix « exposer ») : seul « garder » a été cliqué au bac ; l'exposition a été testée par le menu (« Remplir mon stand »).
- Ambiance du palace de nuit et rendu sur matériel modeste.

## État de Studio et points d'attention
- Le prototype de Codex `ServerScriptService.HubLootTest` (et `HubTestUI`) a été **supprimé de la session Studio ouverte** après vérification du remplaçant. Son code est archivé dans `prototype-codex/`. **La place n'a pas été sauvegardée** par Claude : la suppression ne tiendra qu'après une sauvegarde (Fichier → Enregistrer, pas Publier) faite par Cyrille.
- Ne pas laisser `workspace.Lobby` dans la place en Édition : le serveur reclone le port en Play.
- Pour reconstruire le port ou les calques, toujours partir d'une copie fraîche de `HubTools` (cache de `require`) ; méthode d'export dans `tools/hub/README.md`.
- Toujours vérifier un `.rbxm` exporté (il doit commencer par `<roblox!` et ne pas être vide) avant de le copier : Rojo recharge aussitôt le fichier.

## Proposé par Claude, à valider par Cyrille
Voir `docs/DECISIONS.md`, section du 18 décembre. En bref : bonus « suite » (caisse 6 h hors connexion), règle de migration, emplacement du panneau des travaux, repère EMBARQUE réduit, zone de test et F6, palace lointain, cloche, arche, panneau directionnel, règle anti-scintillement, caisse sur R, « TON STAND » masqué de près.

## Captures (`captures/`)
Avant : `avant_01` vue large (hôtel trop proche, gros EMBARQUE), `avant_02` place, `avant_03` rangée B (calques mal posés), `avant_04` arche et hôtel (vue mobile).
Après : `apres_01` place, `apres_02` quai, arche, palace et cloche, `apres_03` palace et nuage, `apres_04` zone de test et repère du bac, `apres_05` bac et cloche, `apres_06` menu F6, `apres_07` fenêtre des travaux, `apres_08` aperçu, `apres_09` stand de marché construit, `apres_10` refus faute de prestige (libellé encore coupé, corrigé après), `apres_11` musée plein (20 objets), `apres_12` rangée B niveaux 2 à 5, `apres_13` caisse récupérée avec R.
