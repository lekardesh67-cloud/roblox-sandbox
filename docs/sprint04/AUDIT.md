# Sprint 04 « Le Groom » : audit et plan de production

Audit du Groom tel qu'il était au commit 592377a (sprint 03B), puis plan de production des lots A à G.
Cyrille a demandé le 18/12 au soir de produire directement après l'audit, sans attendre sa validation :
les choix ouverts sont listés en fin de document et dans `docs/DECISIONS.md` (« à valider »).

## 1. Ce qui existait

| Élément | Fichier | État |
| --- | --- | --- |
| Cerveau du Groom (serveur) | `src/server/Monster.luau` | Aveugle, chasse au bruit. Une pièce invisible `workspace.Monster` porte `State`, `Speed`, `Target`. États : Dormant, Wander, Investigate, Search, Chase, Grab, Repelled, Cameo, Sniff. |
| Corps (client) | `src/client/Monster.luau` | ~40 pièces reconstruites à chaque image, balancement sinusoïdal, sonnette dans la main gauche, visage ovale « sans visage ». |
| Apparition de l'étage 1 | `Monster.cameo` + `Expedition` | Une seule tentative, 14 s après le début de la montée des eaux, seulement si un joueur est encore au 1er. |
| Capture | `Expedition.onGrab` | Blessure, 1,4 s de prise, l'objet le plus précieux est **supprimé** (le commentaire dit « récupérable », le code ne le repose pas). |
| Sons | `Config/Sounds.luau` | Souffle en boucle (grognement animal), grognement au réveil, cri à la capture, sonnette à la détection. **Aucun bruit de pas.** |

## 2. Pourquoi on ne voit presque jamais le Groom (playtest : une rencontre au 2e, plus rien ensuite)

1. **Il reste coincé en bas.** Ses trajets entre étages passent par des escaliers verrouillés et de longs chemins, que le
   pathfinding rate souvent. Le relais (`relayPoint`) ne fonctionne qu'à l'intérieur d'un étage, et il ne « refait surface »
   que lorsqu'il est deux étages sous l'eau. Les joueurs montent, lui reste derrière.
2. **Son errance ignore les joueurs.** Il vise un point de butin au hasard (60 % à l'étage d'un joueur), le plus souvent
   au fond d'une chambre. Les étages font 77 à 160 studs de long : on peut traverser un étage entier sans croiser sa route.
3. **L'apparition du 1er étage rate souvent, sans le savoir.** Elle n'a lieu qu'une fois, à heure fixe, et seulement si
   le joueur est resté au 1er. Elle échoue sans bruit s'il n'y a pas de couloir avec du butin (le Grand Hall du 03B n'en
   a pas) ou si le chemin échoue. Son message « Quelque chose a traversé le couloir… » s'affiche **même si personne
   n'a rien vu**.
4. **Rien ne le fait exister à distance.** Pas de pas, pas de sonnette d'ambiance. Le souffle porte à 60 studs, à travers
   les murs, sans étouffement.
5. **Il est aveugle et chasse au bruit.** C'est un bon principe de jeu, mais un joueur prudent ne le rencontre jamais :
   rien ne force ni ne rythme sa présence.
6. **La capture punit sans laisser de chance.** L'objet volé disparaît, donc revenir le chercher (ce qu'a tenté le
   testeur) ne sert à rien.

## 3. La référence

Images : `docs/sprint04/reference/` (image fournie, corps entier, visage).

- Très grand et très mince : jambes ≈ 59 % de la hauteur, veste ≈ 20 %, tête et calot ≈ 13 %, cou long.
- Épaules carrées et rembourrées, taille fine. Veste croisée bordeaux à passepoils dorés, 2 × 4 boutons dorés,
  col officier galonné, insigne doré en éventail avec une clochette.
- Manches à deux galons, gants blancs joints devant lui tenant une **sonnette à main** en laiton.
- Pantalon noir, souliers noirs pointus. Calot bordeaux à deux galons dorés, porté de travers.
- Cheveux noirs en mèches anguleuses, peau pâle, menton long et pointu, long nez, **immense sourire serré plein de
  dents**, **orbites noires avec deux minuscules pupilles lumineuses**, tête penchée. Style low poly à facettes.
- La référence ne montre pas de « noyé » : on l'ajoute discrètement (bas de pantalon mouillé, algues sur l'épaule,
  gouttes).

## 4. Modèle (lot A) : deux pistes essayées

| Piste | Résultat | Limites |
| --- | --- | --- |
| **Construction à la main dans Studio** (`tools/groom/BuildGroom.luau`, 203 pièces) | Fidèle à la silhouette, au sourire, aux orbites et aux pupilles. Lisible de loin, léger, articulé en 16 segments. | Facettes simples (pièces et coins), pas de textures peintes. |
| **Avatar généré par IA** (outil de génération d'avatar de Studio, `assets/server/GroomIA.rbxm`) | Textures riches (veste, galons, insigne, calot). | Proportions humaines (6 studs), visage « Joker » souriant sans orbites noires, en T-pose (rig R15). La génération à partir de l'image a échoué (erreur interne), seule la description texte a marché. |

**Choix retenu pour la production : le modèle fait main**, plus proche de la référence et des traits qui le rendent
iconique (silhouette, sourire, yeux). L'avatar IA est gardé à côté pour comparaison (captures `A_face_et_avatar_IA.jpg`,
`A_avatar_IA_visage.jpg`). Blender n'est pas installé : pas de mesh sculpté à la main.

## 5. Plan de production

| Lot | Contenu |
| --- | --- |
| A | Modèle articulé `assets/replicated/Groom.rbxm` (os ancrés + pièces soudées), outils de construction et d'export, captures. |
| B | Nouveau corps client : cinématique par os (16 os déplacés par image avec `BulkMoveTo`), marche boiteuse calée sur la distance parcourue, tête qui précède le corps, mains jointes sur la sonnette, respiration, immobilité, écoute (tête penchée), inspection, suspicion (reniflement), poursuite (bras tendus), saisie, rejet (se protège de la lumière), retour au calme (il rajuste son uniforme), il se baisse sous les portes. |
| C | Identité sonore : sonnette de réception (signature, double coup à la détection), pas mouillés irréguliers calés sur l'animation, respiration, tissu, nappe de tension en poursuite. Étouffement derrière les murs et entre étages, anti-répétition, silences. Sons Pro Sound Effects et APM uniquement. |
| D | Première apparition mise en scène au 1er : coupure de lumière, il est là au bout du regard, immobile, la tête qui se penche, puis il repart et disparaît. Le client confirme qu'il a été **vraiment vu** ; sinon elle est rejouée (2 fois au 1er, puis une version douce au 2e). Aucun danger au 1er. |
| E | Metteur en scène (`GroomDirector`) : rythme de présence par joueur (vu, entendu, silence), repositionnement invisible (jamais devant un joueur), apparitions de passage, présence sonore derrière les murs, équité entre joueurs. Un seul Groom physique pour tous. |
| F | Progression par étage dans `Tuning.Groom` : 1er démonstration, 2e menace, 3e à 5e de plus en plus actif, toit sans Groom. Capture : l'objet tombe au sol (récupérable), le Groom le garde quelques secondes puis s'en va, immunité de la victime, pas de boucle de capture. Revenir chercher l'objet pendant qu'il le garde est un vrai risque. |
| G | Mesures par joueur (première apparition, vues, sons, silences, poursuites, captures, quasi-captures, étages, issue), avec la distinction présent / potentiellement visible / à l'écran / remarqué. Événement de télémétrie en fin de partie, commande de test, documentation. |

## 6. Risques

- **Lisibilité dans le noir** : le bordeaux disparaît dans les étages sombres ; les pupilles lumineuses et la petite
  lueur du visage servent de repère.
- **Taille et portes** : il fait 9,7 studs et les portes 9 : il doit se baisser (animation prévue au lot B).
- **Réseau** : le serveur ne déplace toujours qu'une pièce ; tout le corps et les sons restent côté client.
- **Rapports de visibilité** : venant du client, ils ne servent qu'à la mise en scène et aux mesures, jamais à une
  décision de danger (pas de triche possible qui protège un joueur).
- **Sons** : impossible pour moi de les écouter ; les extraits sont choisis par la description de la bibliothèque et
  bornés dans le temps. À vérifier à l'oreille par Cyrille.
