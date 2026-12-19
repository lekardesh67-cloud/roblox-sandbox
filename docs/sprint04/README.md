# Sprint 04 « Le Groom » : ce qui a été livré

Sept lots, un commit local chacun, sur `feature/lot1-ascension`. **Rien n'est poussé sur GitHub, rien n'est publié,
la place n'a pas été enregistrée.** Audit de départ : `AUDIT.md`. Choix à valider : fin de ce document et
`docs/DECISIONS.md`.

| Lot | Commit | En une phrase |
| --- | --- | --- |
| A | `bbd78b1` | Un Groom fidèle à la référence : 9,7 studs, 203 pièces, 16 segments articulés (`assets/replicated/Groom.rbxm`). |
| B | `eb21f37` | Un corps animé côté client (`GroomRig`) : marche boiteuse, mains jointes sur la sonnette, tête qui précède le corps, il se baisse sous les portes. |
| C | `68a39c1` | Une identité sonore (`GroomAudio`) : sonnette (signature), pas mouillés, souffle étouffé par les murs, nappe de poursuite. |
| D | `ba330e8` | Une première apparition mise en scène au 1er étage, **vérifiée côté client** et rejouée si elle est ratée. |
| E | `73c56ad` | Un metteur en scène (`GroomDirector`) qui rythme sa présence pour chaque joueur, sans jamais le téléporter sous les yeux de quelqu'un. |
| F | `31338b3` | Une capture juste : l'objet tombe au sol, il le garde quelques secondes, la victime peut fuir ; le toit est un refuge. |
| G | ce commit | Les mesures par joueur (`GroomStats`), les tests et cette documentation. |

## Ce que voit le joueur maintenant

1. **Au 1er étage, 9 s après le début de la montée des eaux** : la lumière coupe une demi-seconde. Quand elle revient, le
   Groom est là, au bout de son regard (16 à 40 studs), immobile, il le fixe, la tête qui se penche, et sonne une fois.
   S'il est vraiment remarqué, il le fixe encore 3 s, puis s'éloigne et disparaît. Aucun danger au 1er étage.
   S'il n'est pas remarqué en 8 s, il repart et réessaie (2 fois au 1er), puis une version sans coupure au 2e.
2. **Aux étages 2 à 5**, il erre et chasse au bruit comme avant, mais un metteur en scène veille : si un joueur n'a ni vu
   ni entendu le Groom depuis trop longtemps (30 à 45 s au 2e, 18 à 28 s au 5e), il lui fait **une apparition** (il entre
   dans son champ de vision, s'arrête, le fixe ou lui tourne le dos, repart) ou **une présence sonore** (il approche
   derrière les murs, on entend ses pas, il s'arrête, écoute, sonne parfois, repart).
3. **Capture** : l'objet le plus précieux tombe au sol. Le Groom le garde 6 à 9 s, puis s'en va. La victime n'est plus
   poursuivie pendant 12 s et ne peut pas être reprise avant 25 s. Revenir chercher l'objet pendant qu'il le garde,
   c'est se faire repérer et risquer une nouvelle capture.
4. **Le toit** est un refuge : il y abandonne la poursuite.

## Mesures (lot G)

Pour chaque joueur et chaque partie (`src/server/GroomStats.luau`) :

- **quatre niveaux de perception** : *présent* (même étage), *visible en théorie* (aucun mur entre eux, calcul serveur),
  *à l'écran* (dans le champ de la caméra, sans obstacle, mesuré par le client), *remarqué* (resté visible 0,45 s et
  passé près du centre de l'écran) ;
- première apparition remarquée (en secondes depuis la montée des eaux) et nombre d'essais ;
- vues distinctes (12 s sans le voir entre deux), manifestations sonores distinctes, **plus long silence** ;
- poursuites (étage, durée, issue : capture, quasi-capture à moins de 7 studs, fuite), captures, quasi-captures.

En fin de partie : événements de télémétrie `Groom_Premiere_Vue` et `Groom_Bilan`, et dans Studio une ligne `[Groom]`
dans la sortie, par exemple :

```
[Groom] LeReal6668 · 101s · 1re vue 21.1s (essais 1) · vues 1 · sons 2 · plus long silence 79s · présent 22s / visible en théorie 14s / à l'écran 1.8s · poursuites 0 () · captures 0 · quasi 0
```

### Comparaison avec et sans metteur en scène

Même partie scriptée de 3 minutes (graine fixe) : 30 s au 1er sans bouger, 80 s au 2e, 70 s au 3e, en changeant de
place toutes les 16 s et en faisant un petit bruit toutes les 6 s. Un seul essai par colonne : ce sont des ordres de
grandeur, pas une statistique. Les captures viennent surtout des téléportations du test (le joueur atterrit parfois à
côté du Groom).

| Mesure | Sans metteur en scène | Avec (premier réglage) | Avec (réglage livré) |
| --- | --- | --- | --- |
| Première apparition remarquée | 72 s | 9,8 s | 9,7 s |
| Vues distinctes | 3 | 2 | 4 |
| Manifestations sonores | 6 | 5 | 8 |
| Plus long silence | 36 s | 58 s | 36 s |
| Présent / visible en théorie | 126 s / 28 s | 129 s / 50 s | 147 s / 59 s |
| À l'écran | 16 s | 15 s | 31 s |
| Poursuites / captures | 2 / 2 | 1 / 1 | 3 / 3 |

Le premier réglage laissait jusqu'à 70 s de silence au 2e étage : les fenêtres ont été resserrées (`Tuning.Groom.Floors`).
Sans metteur en scène, le joueur ne voit pas le Groom avant plus d'une minute et ne sait pas qu'il existe en arrivant
au 2e.

## Tester dans Studio

En Play, depuis la barre de commande du serveur : `game.ServerStorage.DebugHook:Invoke(commande, joueur?, ...)`.

| Commande | Effet |
| --- | --- |
| `"start"` | Lance une partie. |
| `"intro"` | Rejoue la première apparition pour le joueur. |
| `"sight"` / `"sound"` | Force une apparition / une présence sonore (renvoie la raison si c'est impossible ici). |
| `"overdue"` | Le joueur est « en retard » : le metteur en scène agit au prochain tick. |
| `"director", nil, false` | Coupe le metteur en scène (comparaisons). |
| `"groom"` | État du metteur en scène, du Groom et des mesures en cours. |
| `"pick"` | Ramasse l'objet le plus proche (pour tester la capture). |
| `"wakeMonster"`, `"monsterTo", nil, position`, `"noise", nil, rayon` | Comme avant. |

## Vérifié en jeu (Play solo)

- Première apparition : coupure, il apparaît à la réception face au joueur, remarqué en 0,5 à 0,8 s, il fixe, repart à
  pied et disparaît hors de vue (capture `D_premiere_apparition_vue_joueur.jpg`). Ratée : il repart et l'essai est compté.
- Sonnette double à la détection, pas mouillés (11 en 5 s de marche) étouffés derrière deux murs, nappe de poursuite
  seulement pour le joueur poursuivi.
- Présence sonore : il arrive caché à 45 studs, s'approche à 17-23 studs derrière les murs, écoute, repart.
- Apparition en couloir (capture `E_apparition_couloir_26studs.jpg`).
- Capture : objet au sol, garde, fuite ignorée malgré le bruit, retour pendant la garde : poursuite puis nouvelle capture.
- Bilan de fin de partie : télémétrie et ligne `[Groom]`, écran de fin intact.
- Console sans erreur (seulement les avertissements déjà connus : DataStore en Studio, un identifiant de son).

## Limites connues

- **Les apparitions ont besoin d'une ligne de vue.** Dans les chambres et les couloirs courts, le metteur en scène ne trouve
  pas toujours où se montrer : il choisit alors la présence sonore. En partie réelle (joueurs qui bougent, lampe allumée)
  ce sera plus favorable que dans le test scripté.
- **Dans le noir, à 25 studs et sans lampe**, il n'est qu'une silhouette avec deux yeux lumineux
  (`E_apparition_couloir_26studs.jpg`). C'est voulu pour la peur, mais à surveiller avec de vrais joueurs.
- **Je ne peux pas écouter les sons.** Ils ont été choisis par leur description (Pro Sound Effects, APM) et mesurés
  (début et fin de chaque extrait) avec un analyseur audio. À vérifier à l'oreille.
- Le test du metteur en scène a été fait en solo. À plusieurs, le partage d'un seul Groom (« chacun son tour ») n'a pas
  encore été essayé en vrai.

## À valider par Cyrille

Repris dans `docs/DECISIONS.md` (section du 18 décembre, sprint 04).

1. **Modèle fait main** retenu plutôt que l'avatar généré par IA (gardé dans `assets/server/GroomIA.rbxm` pour comparer).
2. **Sons** : sonnette de réception (5 variantes), pas mouillés, inspiration, froissement, nappe de poursuite. À écouter.
3. **Rythme du metteur en scène** : silences maximaux par étage, part des apparitions (45 % au 2e, 60 % au 5e).
4. **Capture** : l'objet tombe et redevient récupérable (avant : « le Groom garde un objet »). Garde 6 à 9 s, immunité
   12 s, pas de nouvelle capture avant 25 s.
5. **Toit refuge** : le Groom n'y poursuit plus personne.
6. **Coupure de courant** pour la première apparition (le seul moment où il « apparaît » sous les yeux du joueur).
