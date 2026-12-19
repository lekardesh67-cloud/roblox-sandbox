# Sprint 03B · Refonte architecturale du Grand Hôtel Marée · rapport de passation

18 décembre 2026 · branche `feature/lot1-ascension` · commits locaux, rien de poussé ni
publié, aucune dépense.

## En bref

Les cinq étages et le toit sont réécrits en palace Art déco des années 1920 : un grand
espace repère par étage, un chemin principal lisible jusqu'à l'escalier suivant, environ
70 % écrit et 30 % tiré par graine (reproductible). Une manche complète a été jouée à pied
dans Studio, du hall jusqu'à l'extraction en hélicoptère. 150 plans et 100 hôtels
construits passent les contrôles sans anomalie.

| Lot | Commit | Contenu |
|---|---|---|
| A | `85c2475` | Analyse, architecture et plans écrits (`ARCHITECTURE.md`, `HotelLayout`) |
| B | `e22045b` | Grand Hall, mezzanine, kit d'intérieurs et mobilier Art déco |
| C | `723929e` | Piscine couverte et spa, sortie du balcon, accès VIP, coupure de courant |
| D | `46dd0c4` | Restaurant, salle de bal sous verrière, bureau secret, toit |
| E | `ccd24a0` | Validateur étendu, reproductibilité, `HotelAudit`, corrections trouvées |
| F | (ce commit) | Marche intégrale, captures, rapport, README et décisions |

Documents : `ARCHITECTURE.md` (plans, langage des portes, variations, réalisation lot par
lot avec mesures), `PROCEDURES.md` (génération et tests), `captures/`.

## Validation logique (outils, reproductible)

| Contrôle | Résultat |
|---|---|
| Plans (`HotelLayout.validate`, graines 1 à 150) | 150 valides, 150 bâtiments différents, reproductibles (double tirage identique), 7,2 ms par plan |
| Hôtels construits (`HotelAudit`, graines 1 à 100, chemins compris) | 100 sans anomalie |
| Construction | 3,0 à 3,4 s (moyenne 3,15), 11 770 à 12 045 pièces, ~100 lumières |
| Butin par étage | 1er 47–58, 2e 48–54, 3e 39–48, 4e 46–58, 5e 59–67 points ; tous posés, aucun enfoui |
| Chemins arrivée → escalier | ≤ 42, 55, 109, 116, 112 studs du 1er au 5e |
| Toit | arrivée → hélistation ~57 studs, → radio ~120 studs |
| Bureau secret | 33 % des graines ; bibliothèque présente si et seulement si tirée |
| Chambre barricadée | toujours au 2e, sur 11 emplacements |

L'audit a trouvé et fait corriger : cartons d'étagères qui flottaient ou recouvraient le
butin, ustensiles sous le butin, plateau du standard traversable, lampe du pupitre et seau
du bar sur le butin, butin au-dessus d'une planche cassée dans un couloir inondé.

## Marche intégrale (Play, sans téléportation)

Graine 227204, un joueur, objectifs connus d'avance (c'est un chronométrage du parcours,
pas une partie de découverte). Déplacements réels (`Humanoid:MoveTo` le long d'un chemin
calculé avec les réglages du Groom, sans saut).

| Étape | Distance | Temps |
|---|---|---|
| Départ → comptoir de la réception, clé prise (escalier d'honneur ouvert) | ~33 studs | ~3 s (estimé : le premier essai visait le dessus du comptoir et a buté ; lot B : 32 studs, 2,8 s) |
| Réception → mezzanine par l'escalier d'honneur | 86 | 7,4 s |
| Mezzanine → palier de l'escalier S2 | 53 | 3,7 s |
| Montée au 3e | 75 | 5,2 s |
| 3e → fusible (étage sans courant) | 94 | 6,6 s |
| Fusible → tableau du local technique, fusible remis (courant et escalier rendus) | 72 | 5,0 s |
| Montée au 4e | 99 | 6,8 s |
| 4e → palier de l'escalier S4 | 107 | 7,5 s |
| Montée au 5e | 74 | 5,2 s |
| 5e → batterie (suite près de l'arrivée) | 9 | 1,0 s |
| Batterie → palier S5 | 109 | 7,5 s |
| Montée au toit (volée par volée) | 78 | 5,0 s |
| Toit → radio, appel des secours | 123 | 8,5 s |
| Radio → hélistation | 80 | 5,6 s |
| Hélicoptère 25 s après l'appel ; extraction dès l'arrivée sur l'hélistation | | |

Total : ~1 090 studs et ~78 s de marche pure. Console : aucune erreur nouvelle (restent les avertissements connus : DataStore indisponible en Studio, un identifiant de son au mauvais type d'asset, antérieur au sprint).
Lot D, autre graine : restaurant, estrade et cuisines, salle de bal, scène, batterie posée
sur le banc du piano, bibliothèque secrète bloquée côté bureau et ouverte côté suite.

## Validation du plaisir (à faire jouer, non validée)

Les outils prouvent que tout est accessible et cohérent ; ils ne disent rien du plaisir.
Questions pour la première partie test :
1. **Orientation** : trouve-t-on l'escalier suivant sans aide à chaque étage ? Les grands
   espaces servent-ils de repères ?
2. **Rythme** : l'eau monte d'un étage toutes les ~110 s ; le chemin principal se fait en
   10 à 15 s par étage. Le temps de fouille paraît-il tendu ou trop large ?
3. **Lumière** : avec l'éclairage réel, la salle de bal est presque noire (capture 11).
   Est-ce effrayant ou illisible, lampe torche comprise ?
4. **Bureau secret** : la bibliothèque se voit-elle trop, pas assez ?
5. **Cuisines** : encore dépouillées (capture 06) ; à enrichir si elles paraissent vides.
6. **Toit** : la fuite vers l'hélistation est-elle assez dramatique ?

## Captures

Prises en mode Édition sur la graine 4, avec un **éclairage de contrôle** (jour neutre)
pour lire l'architecture, puis l'éclairage d'origine a été restauré. La capture 11 montre
l'éclairage réel. L'angle très large vient de la fenêtre de Studio.

| # | Fichier | Sujet |
|---|---|---|
| 1 | `captures/01_F1_grand_hall.jpg` | Hall : réception, escalier d'honneur, médaillon, mezzanine |
| 2 | `captures/02_F2_mezzanine.jpg` | Mezzanine au-dessus du hall |
| 3 | `captures/03_F3_piscine.jpg` | Bassin, verrière, colonnes, chaise de maître-nageur |
| 4 | `captures/04_F3_acces_VIP.jpg` | Accès VIP, panneau « sortie suivante : toit », cordons |
| 5 | `captures/05_F4_restaurant.jpg` | Restaurant : tables aux fenêtres, tapis, banquettes, scène |
| 6 | `captures/06_F4_cuisines.jpg` | Cuisines |
| 7 | `captures/07_F5_salle_de_bal.jpg` | Salle de bal : piste, scène, tables rondes, pilastres, lustres |
| 8 | `captures/08_F5_verriere_depuis_la_piste.jpg` | Le ciel à travers la verrière |
| 9 | `captures/09_F5_bibliotheque_secrete.jpg` | Bibliothèque du bureau secret, côté suite royale |
| 10 | `captures/10_toit_vue_ensemble.jpg` | Toit : escalier, verrière, climatiseurs, châteaux d'eau, hélistation |
| 11 | `captures/11_ambiance_salle_de_bal_eclairage_reel.jpg` | Salle de bal, éclairage réel de la place |

## Limites connues

- Navigation : le maillage a un trou dans la première volée de l'escalier S5 vers le toit.
  Le joueur monte sans problème. Le Groom reste à son étage, donc aucun effet en jeu.
- Un chemin calculé **avec saut** passe par-dessus la joue de l'escalier d'honneur. Le
  Groom calcule sans saut, donc aucun effet. Les tests utilisent ses réglages.
- Le contrôle « enfoui » regarde 0,3 stud autour du point. Un gros objet de butin peut
  encore frôler un meuble voisin.
- En mode Édition, le cache de `require` donne d'anciens modules : voir `PROCEDURES.md`.

## Décisions à valider

Dans `docs/DECISIONS.md`, section du 18 décembre, partie « à valider » : plans par étage,
objectifs, escaliers, portes, passerelle, verrière, bibliothèque secrète, emplacement de la
batterie, cuisines sans portes battantes, toit écrit, chambre barricadée au 2e, contrôles
avant livraison.

## État laissé

- Git : 6 commits locaux sur `feature/lot1-ascension`, rien de poussé.
- Studio (place de test) : non enregistrée. `workspace.Hotel` contient la graine 4
  construite par les tests (comme d'habitude, le jeu le reconstruit). Éclairage d'origine
  restauré. Le dossier temporaire `ServerScriptService._Tmp03B` est supprimé.
- Rojo (`rojo serve default.project.json`) tourne encore, lancé par Claude pour ce sprint.
