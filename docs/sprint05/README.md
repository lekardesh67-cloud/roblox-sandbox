# Sprint 05 « Prototype jouable » : ce qui a été livré

Quatre lots, un commit local chacun, sur `feature/lot1-ascension` (base `c1a03fe`). **Rien n'est poussé sur GitHub,
rien n'est publié, la place n'a pas été enregistrée, aucune dépense.** Tout est du code synchronisé par Rojo depuis ce
dépôt (`default.project.json`). Choix à valider : fin de ce document et `docs/DECISIONS.md`.

| Lot | Commit | En une phrase |
| --- | --- | --- |
| A | `a5f0c9d` | Première personne imposée en expédition seulement ; troisième personne au port, y compris après une mort (`ViewMode`). |
| B | `d679a19` | HUD Art déco épuré : réticule, cible surlignée, cartouche PC, bouton contextuel au pouce droit sur tactile, objectif bref, repère de zone (`Deco`, `Interact`, `Thumb`). |
| C | `1c47d28` | Narration de la première entrée : texte de transition, radio sous-titrée, rappel de la cloche si le Groom est raté (`Narration`). |
| D | ce commit | Tests en Play, captures et cette documentation (les corrections trouvées pendant les tests sont déjà dans les lots B et C). |

## Ce que voit le joueur maintenant

1. **Au port (troisième personne, souris libre).** En haut, un bandeau Art déco donne l'étape : « Embarque dans une
   navette pour l'hôtel ». Le repère EMBARQUE mène au quai. À droite, la carte « TA MISSION » explique la boucle
   (rapporter, laver, vendre ou exposer). On embarque avec l'invite native (E / toucher).
2. **Première navette.** Pendant le fondu : « LE PALACE A FERMÉ SES PORTES. » puis « Personne n'a prévenu le
   personnel. ». Aucune attente ajoutée : le fond s'efface 0,4 s après l'arrivée, le texte reste 2,9 s par-dessus le jeu.
   Les runs suivantes gardent l'ancien titre court (« EN ROUTE VERS L'HÔTEL… »).
3. **Dans l'hôtel (première personne).** Le joueur arrive face au hall. 2,8 s plus tard, la radio grésille et le
   sous-titre s'écrit : « Ramène les trésors au port pour les **vendre** ou les **exposer**. L'eau monte, grimpe ! »
   (7 s). Aux runs suivantes : « L'eau monte, grimpe ! » (3,5 s).
4. **Objectif bref, selon l'état réel.** « Trouve un premier trésor » (repère TRÉSOR), puis
   « Trouve la clé · Réception » avec le repère « CLÉ · RÉCEPTION ≈ 5 m » (centre de la zone, pas la position exacte),
   puis « Monte à l'étage 2 », etc. S'il n'y a aucun trésor d'introduction, on passe directement à la clé.
5. **Interactions.** Un petit point au centre ; à portée d'une cible, un anneau doré, la cible surlignée en or et :
   - sur PC : un cartouche « [E] Prendre la clé de l'étage » sous le réticule, avec une barre de maintien ;
   - sur tactile : un gros bouton rond au-dessus du saut (icône, étiquette « RAMASSER »), qui se remplit d'or pendant le
     maintien et disparaît sans cible. Sprint à gauche du saut, lampe en diagonale : rien ne se chevauche.
   Les invites restent les ProximityPrompt natives (clavier, manette, validations serveur inchangées). Dans l'hôtel
   elles sont dessinées par notre interface (style Custom) ; au port, le dessin natif de Roblox reste.
6. **Le Groom (sprint 04).** Première apparition inchangée. Si elle est ratée, la radio dit : « Tu as entendu cette
   cloche ? Il reste quelqu'un dans l'hôtel… Ouvre l'œil. » Rien n'est bloqué, même sans butin.
7. **Retour au port.** Bilan en troisième personne, souris libre ; puis le bandeau « Nettoie ta trouvaille au bac », le
   repère BAC et le bouton BAC (1). Au bac, pendant les 3 premières parties, l'explication remplace le conseil :
   « **Vendre** : des crédits tout de suite. **Exposer** : ton stand rapporte, même hors ligne. »

Économie, difficulté et matchmaking ne changent pas (seul ajout serveur : l'attribut `Zone` des objets d'objectif, le
relais du signal « Groom raté » et la direction d'arrivée dans l'événement `intro`).

## Tests réalisés (Studio, Play solo, 19 décembre)

Studio « Échapper au butin » (placeId 127750830914718), Rojo 7.7.1 lancé depuis ce dépôt, sources vérifiées octet par
octet après chaque synchronisation. Console : aucune erreur de script sur toutes les passes (seuls les avertissements
connus : DataStore 403 en Studio, asset 203785492).

| Scénario | Résultat | Preuve |
| --- | --- | --- |
| Port, premier écran | bandeau, repère EMBARQUE, carte TA MISSION | `captures/01_port_premier_ecran.jpg` |
| Embarquer au clavier (E) | `Boat = 1`, départ 13 s | état client |
| Transition de la 1re navette | « LE PALACE A FERMÉ SES PORTES. » visible au départ | script (étiquette visible) ; trop bref pour l'outil de capture |
| Arrivée 1re run | `LockFirstPerson`, souris verrouillée et cachée, caméra à 0,5 du visage, radio longue | `02_arrivee_radio_premiere_run.jpg`, `02b_arrivee_navette_face_au_hall.jpg` |
| Cible, PC | anneau, surbrillance de l'objet, cartouche lisible | `03_pc_cible_cartouche.jpg` |
| Ramasser (maintien E) | sac 1/4, objectif → « Trouve la clé · Réception » + repère de zone | état |
| Groom raté | 1 essai raté compté, la radio de la cloche s'affiche, 2e essai lancé | état du metteur en scène + texte de la bulle |
| Clé (E) | validée par le serveur, `StairOpen_1`, objectif « Monte à l'étage 2 » | état |
| Étage 2 | « ÉTAGE 2 · MEZZANINE », « Monte à l'étage 3 » | `12_etage2_objectif.jpg` |
| Sortie (commande de test midExit) | `Classic`, zoom 6-22, souris libre, bilan | `04_bilan_sortie.jpg` |
| Retour au port | bandeau « Nettoie ta trouvaille au bac », repère et bouton BAC | `05_retour_port_bac.jpg` |
| Bac | vendre / exposer en deux lignes | `06_bac_vendre_exposer.jpg` |
| Seconde run | titre court, radio courte, pas de trésor d'introduction | `07_seconde_run_titre_court.jpg` (avant la correction du regard) |
| Mort dans l'hôtel | retour au port, `Classic`, souris libre, zoom 6 | état |
| Mobile simulé (DevTouch) | sprint, lampe, saut, bouton contextuel aux emplacements fixes | `08_mobile_arrivee.jpg`, `09_mobile_bouton_contextuel.jpg` |
| Maintien tactile | ramassage par le bouton, bouton caché ensuite ; bulle du coach au-dessus de la carte de ramassage (232-326 px contre 357 px) | `10_mobile_apres_ramassage.jpg` + mesures |
| Repère hors champ | texte entier, flèche au bord | `11_repere_au_bord.jpg` |

### Corrigé pendant les tests

- **Arrivée face à une fenêtre (2e run).** En première personne, le personnage pivotait vers l'ancien regard de la
  caméra au port. Le serveur envoie maintenant la direction d'arrivée ; le joueur fait face au hall.
- **Cartouche PC illisible sur mur clair** : fond encre léger derrière l'action et l'objet.
- **« Trouve la clé · rÉception »** : majuscule accentuée mal convertie (`Deco.capitalize`).
- **Vendre / exposer débordait du panneau** et doublonnait le conseil : fusionné dans la ligne de conseil.
- **Doublon au port** : la carte « REJOINS UNE NAVETTE » répétait le bandeau, elle s'appelle « TA MISSION ».
- **Repères au bord** : le titre sortait de l'écran ; en haut, il touchait le bandeau. Il reste entier et passe sous le
  losange près du haut (`ScreenMarker`, utile aussi aux pings et aux coéquipiers).
- **Simulation tactile** : les écrans « Kit » (bulle du coach) ne changeaient pas d'échelle avec DevTouch, ce qui
  faisait croire à un chevauchement avec la carte de ramassage. Ils suivent maintenant le même calcul qu'un téléphone.

### Fausse alerte vérifiée

Les invites natives du port n'apparaissent pas sur les captures : l'outil de capture ne dessine pas leurs
BillboardGui. Elles sont bien affichées (BillboardGui actif, `PromptShown` reçu) et E fonctionne. Une invite hors du
champ de la caméra ne s'affiche pas (comportement normal de Roblox).

## Limites

- **Aucun vrai téléphone.** DevTouch (Studio seulement) simule la disposition et les échelles. Le bouton de saut a été
  remplacé, pour les captures, par une copie temporaire aux cotes officielles de Roblox (120 px, à 170/210 du coin).
  Le vrai TouchGui, le joystick et le multitouche ne sont pas testés.
- **Place de partie (téléportation) non testée** : la légende d'arrivée du rôle « game » ne tourne pas en Studio.
- **Multijoueur non testé** (radio, cloche et objectifs sont par joueur, mais rien n'a été essayé à plusieurs).
- **Son non écouté** : grésillement de la radio (`RadioStatic`) et cloche à vérifier à l'oreille.
- En Studio, la progression n'est pas sauvegardée (DataStore 403) : chaque Play repart de la 1re partie.

## À vérifier sur téléphone (Cyrille)

1. Au port : rien ne se superpose en haut (bandeau, repère EMBARQUE, boutons Roblox) et la carte TA MISSION reste lisible.
2. Toucher l'invite « Embarquer » au quai fonctionne du premier coup.
3. Dans l'hôtel, la vue à la première personne ne donne pas le mal de mer en tournant au doigt ; les secousses restent
   supportables.
4. Le bouton contextuel est **au-dessus du saut**, assez gros pour le pouce, et ne déclenche jamais un saut ; le
   maintien (remplissage d'or) se voit sous le doigt.
5. Sprint et lampe ne gênent ni le saut ni le pouce ; aucun bouton ne passe sous un autre.
6. La radio (bulle lagon) se lit en entier avant de disparaître et ne cache pas la cible au centre.
7. Le repère « CLÉ · RÉCEPTION » et les flèches au bord restent lisibles en paysage.
8. Après une mort ou une sortie : retour en troisième personne au port, le bac se trouve facilement.
9. Au bac : les deux lignes vendre / exposer se lisent sans zoomer.

## Choix à valider

- Première personne **imposée** dans l'hôtel (pas de bouton pour revenir en troisième personne).
- Style Art déco (Josefin Sans, or, ivoire, encre) **seulement dans l'hôtel** ; le port garde le style simulateur.
- Invites dessinées par notre interface **seulement dans l'hôtel** ; au port, le dessin natif de Roblox.
- Le repère de zone (« CLÉ · RÉCEPTION », centre de la zone à 16 studs près) remplace le repère précis de l'objet qui
  apparaissait après 45 s ; il est là dès le début à la 1re run, après 45 s sur l'étage ensuite.
- La radio passe par la bulle du coach (couleur lagon, texte qui s'écrit) plutôt que par une voix enregistrée.
- Vendre / exposer expliqué pendant les 3 premières parties seulement.
- Attribut `DevTouch` (Studio seulement) pour tester la disposition tactile.

## Pourquoi du code et pas Studio

Les nouveaux éléments du HUD (réticule, cartouche, bouton contextuel, bandeau) sont dynamiques : leur position dépend du
bouton de saut de Roblox, de l'échelle de l'écran et de l'état de la partie, comme le reste du HUD déjà en code. Les
systèmes natifs sont gardés : ProximityPrompt (seule source d'interaction), Highlight, `CameraMode.LockFirstPerson`,
bouton de saut du TouchGui. Rien n'a été construit dans Studio : aucun export `.rbxm` à ajouter.
