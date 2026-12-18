# Sprint 02 — gameplay, satisfaction et rétention (transmission pour audit)

Branche `feature/lot1-ascension`, du 18 décembre 2026. Base de départ : e661952.
Commits locaux, **rien n'est poussé ni publié**. Tests faits dans Studio (place combinée « dev »)
avec Rojo branché sur ce dépôt. Les DataStores sont coupés dans Studio : la sauvegarde n'est
pas testée en vrai.

Ce document sépare ce qui est **décidé** (inscrit dans `docs/DECISIONS.md`) de ce qui est
**proposé** (prototypes à valider en test, réglages dans `src/shared/Config`).

## Commits du sprint

| Commit | Lot | Contenu |
|---|---|---|
| 90fdbab | A | Télémétrie du parcours (entonnoir 8 étapes, événements sans double compte), repère d'air sous l'eau |
| 2e3e5ce | B | Guide discret (bulles novices), choix du 3e, point de non-retour, bilan « Évasion par le toit » (+60 XP) |
| 015d850 | C | Révélation proportionnelle à la rareté, nettoyage rapide, célébration « Série complète » |
| 3112606 | E | Audit économique simulé, stand à 4 places (max 20), pied-de-biche rééquilibré |
| eedb601 | D | Stand évolutif en 5 paliers (prestige), likes gardés entre sessions |
| ee8b5eb | F | Butin vivant : poisson chantant, cuvette en or, coffre englouti (désactivables) |
| ab12809 | G | Coopération : badge à rapporter, seconde chance solo, liste ÉQUIPE, ping « SORTIE ! » |
| f44a6ea | H | Corrections du test intégré (mobile, fermeture du nettoyage au départ) |

## Ce qui a changé, lot par lot

### A — reprise et mesures
- `server/Telemetry.luau` : entonnoir d'accueil (arrivée, départ, premier trésor, extraction,
  nettoyage, décision, achat, 2e départ), marqué une seule fois par joueur via `Profile.first`
  (sauvegardé). Événements : Partie_Fin, Valeur_Transportee, Valeur_Recuperee, Extraction_*,
  Abandon, Mort, Decision_Nettoyage, Achat, Session_Minutes, puis Butin_Vivant, Stand_Palier,
  Sauvetage_Badge, Seconde_Chance.
- Repère « ESCALIER ↑ · AIR » forcé quand la tête est sous l'eau (`client/Waypoints.luau`).

### B — première expérience
- `client/Coach.luau` : une bulle à la fois, file de 2, conseils novices (3 premières parties)
  et rappels à chaque partie (sortie de secours au 3e, point de non-retour, radio).
- Panneau « Prochain objectif » au port (amélioration achetable ou prochain déblocage).
- Bilan de fin : « ÉVASION PAR LE TOIT ! » avec rayons et bonus d'XP du toit.

### C — nettoyage et révélation (`client/Cleaning.luau`)
- Paliers : ordinaire court → nouveauté → épique/légendaire → dorée/secret → mythique/arc-en-ciel
  (rayons, éclair d'écran, tremblement, sons). Suspense par rareté : `Collection.Reveal.Suspense`.
- Nettoyage rapide des objets ordinaires (Commun, Peu commun) : liste, VENDRE TOUT ou tri un par
  un. Les nouveautés, variantes, doublons protégés et séries complétées gardent leur révélation.
- Bandeau « SÉRIE COMPLÈTE » avec bonus et confettis. Bouton Exposer avec places libres.
- La fenêtre se ferme d'elle-même au départ en expédition (les objets restent à nettoyer).

### D — stand évolutif (`lobby/Displays.luau`, `server/Collection.luau`)
- Prestige = découvertes (1) + variantes dorées/arc-en-ciel (2) + séries complètes (5)
  + 1 point par 3 👍 reçus (10 au plus). Paliers : Petite table (0), Stand organisé (5),
  Boutique de collection (12), Galerie (22), Exposition (35). `Collection.StandTiers`.
- Décor cumulatif visible de tous : guirlande et plantes, tapis et lanternes, cordons, cadre doré
  et projecteurs, oriflammes et étoile. Enseigne : palier en étoiles et total de 👍.
- 👍 sauvegardés dans le profil (`coll.likes`). Notification et événement à chaque palier.

### E — économie
- Voir `docs/ECONOMIE-SPRINT02.md` et `tools/economy-sim/` (PowerShell, graine fixe).
- Appliqué : stand de base 4, plafond 20 ; pied-de-biche 1 objet / 2 tirages.
- **En attente d'arbitrage** : barème de revenu validé (IncomeScale 1) avec prix ×3 et coûts ×4.
  Sans ce paquet, le barème validé fait passer le stand devant le jeu actif vers la 15e partie.

### F — butin vivant (proposition, `server/LivingLoot.luau`, `Config/LivingLoot.luau`)
- Poisson chantant : alerte 4 s, chant = bruit de portée 75 pour le Groom, « Chut ! » ×3
  (25 s de calme), lâcher (X ou bouton). Vitrine : 35 % des parties, au 3e.
- Cuvette en or : vitesse ×0,62 seul, ×0,92 avec un coéquipier à moins de 12 studs ; 15 % de sa
  valeur pour chaque aidant (12 s d'aide au moins) à la sortie. Vitrine : 25 %, au 4e.
- Coffre englouti (étages 1-2) : rouillé au sec, s'ouvre recouvert d'1,5 stud d'eau ; trésor
  tiré avec bonus de rareté. Bulles quand il est immergé.
- Chaque comportement se coupe par `LivingLoot.Enabled`. Backlog : diamant instable, œuf de
  sirène, couronne maudite, objets fragiles.

### G — coopération (`server/Rescue.luau`, `client/Team.luau`)
- Badge : un joueur tombé avec un sac non vide laisse son badge (repère doré visible à travers
  les murs). Le coéquipier qui le ramasse et sort vivant renvoie les trouvailles au port, à
  nettoyer. Badge retombé si le porteur tombe ou se déconnecte.
- Seconde chance solo, une fois par partie : noyade → poche d'air (l'hôtel garde l'objet le plus
  précieux) ; prise mortelle → prise ordinaire. `Tuning.Coop`.
- Déconnexion en partie : le sac reste au sol pour les coéquipiers.
- Liste ÉQUIPE (état, étage, sac, badges) et repère des coéquipiers éloignés.
- Ping « SORTIE ! » (escalier ouvert, sortie de secours, hélipad) après objet et Groom.
- Aucune fonction ne dépend du chat vocal.

## Tests réellement faits (Studio, un joueur)

- Télémétrie : chaque étape et chaque événement visibles dans la console, sans doublon.
- Nettoyage : 7 objets (4 ordinaires, 1 dorée, caviar complétant le Minibar, trident mythique).
  Rapide → 4 ordinaires vendus 40 cr, dorée révélée ensuite ; série complète ; mythique ;
  récapitulatif 4 040 cr juste. Mobile (iPhone XR) : fenêtre et liste rapide entières.
- Stand : nouveau joueur à 4 places ; palier 2 avec 6 découvertes ; palier 5 avec le catalogue
  complet, capture du décor.
- Butin vivant : poisson ramassé, alerte, « Chut ! » (2 restants, chant repoussé), chant
  (bruit 0,88, événement), lâcher ; cuvette : vitesse 6,2 au lieu de 10 ; coffre englouti ouvert
  sous l'eau. Panneau vérifié sur PC et sur mobile.
- Seconde chance : noyade au 3e en solo → poche d'air une fois, puis noyade normale.
- Console : aucune erreur nouvelle. Restent les avertissements connus (DataStore 403 dans Studio,
  asset 203785492).

## Non testé, à faire par un humain

1. **À 2 joueurs ou plus** : badge (tomber avec un sac, ramasser, sortir) ; aide à la cuvette et
   part de 15 % ; liste ÉQUIPE et repères ; ping « SORTIE ! » vu par l'autre ; sac laissé au sol
   à la déconnexion ; 👍 sur le stand d'un autre et montée de palier.
2. **Sur téléphone** : glisser pour frotter, boutons CHUT et LÂCHER, ping tactile.
3. Le coffre englouti en vraie partie : revenir plonger au 1er ou au 2e quand l'eau monte.
4. Sauvegarde réelle (place publiée, DataStores actifs) des likes, des premières fois et du stand.
5. Prise mortelle du Groom en solo (chemin « caught » de la seconde chance).
6. Ressenti : vitesse avec la cuvette, fréquence du chant, durée des révélations.

## Points à auditer (Codex)

- `server/LivingLoot.luau` : chaque comportement se coupe vraiment seul ; pas de fuite d'état
  entre parties (`LivingLoot.clear` dans `resetWorld`).
- `server/Rescue.luau` et `Expedition.fail` : pas de double livraison (badge rapporté plus sortie
  normale), pas de badge pour soi-même, badges remis au sol à la déconnexion.
- `Expedition.onPlayerRemoving` : le sac posé au sol ne crée pas de doublon dans la télémétrie.
- `Collection.publish` : `StandTier` est calculé à chaque publication. La notification de palier
  ne doit pas partir au chargement du profil (`before` est nil au premier passage).
- Nettoyage rapide : file réorganisée (`queue`) et total (`total`) cohérents si une réponse du
  serveur manque.
- Économie : choisir entre le paquet « barème validé + prix ×3 » et le repli (IncomeScale 0,3).

## Recommandations pour le sprint suivant

1. Test à 4 joueurs réels sur le lieu « partie », pour mesurer la coopération et l'entonnoir.
2. Arbitrer l'économie, puis rejouer `tools/economy-sim/sim.ps1`.
3. Garder ou couper chaque butin vivant d'après les mesures de Butin_Vivant ; ajouter un
   quatrième comportement seulement après.
4. Débouché des crédits après 30 parties (contrats quotidiens, objet de la semaine).
5. Décor du stand : passer les décors en modèles Studio (.rbxm) si Cyrille valide les paliers.
