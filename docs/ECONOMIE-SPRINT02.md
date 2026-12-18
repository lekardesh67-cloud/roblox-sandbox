# Économie — audit du sprint 02 (lot E)

18 décembre 2026, branche `feature/lot1-ascension`. Configuration lue dans `src/shared/Config` après le commit 2e3e5ce (StandBase 3, IncomeScale 0,3, bonus d'XP du toit compris). Ce document distingue les décisions validées (`docs/DECISIONS.md`) des propositions. **Tous les chiffres viennent d'une simulation fondée sur des hypothèses. Aucun ne mesure de vrais joueurs.**

Simulation relançable : `powershell -ExecutionPolicy Bypass -File tools/economy-sim/sim.ps1`, environ 3 minutes, graine fixe. Python et Node ne sont pas installés sur le poste. Le script lit les valeurs dans les fichiers `.luau` et reproduit les règles de `server/Loot.luau`, `Vaults.luau`, `Collection.luau` et `Progression.runXp`. Toutes ses tables sont dans `tools/economy-sim/resultats.md`.

## 1. Hypothèses (bloc `$H` du script, à remplacer par des mesures)

| Hypothèse | Valeur |
|---|---|
| Part du butin d'étage, des pièces scellées et des coffres trouvée | 60 % en solo, 80 % à 4 |
| Butin garanti trouvé ; emplacements en cul-de-sac | 95 % ; 25 % |
| Sortie au 3e | quand l'eau a parcouru 85 % du trajet jusqu'au 3e |
| Appel radio au toit | à 95 % du trajet de l'eau jusqu'au 5e, puis attente et embarquement (`Tuning.Extraction`) |
| Temps hors partie | 96 s par cycle : navette 15 s et bilan 6 s (Tuning), chargements 30 s, port 45 s |
| Risques par partie, au 3e | 5 % de morts (sac perdu), 20 % de prises par le Groom (objet le plus cher perdu) |
| Risques par partie, au toit | 20 % d'échecs, 35 % de prises |
| Objets touchés comptés pour l'XP | 7 au 3e, 10 au toit |
| Politique du joueur | 3 premières parties au 3e, puis le toit. « Exposer le meilleur », vente du reste. Il achète tout ce qui est débloqué et payable. |
| Groupe de 4 | le butin est partagé équitablement (hypothèse optimiste) |

La durée d'une partie est calculée à partir de `PrepTime`, `Party.SecondsPerFloor`, `FloorPace` et `Ease.NoviceWater`. Au 3e, elle vaut 5,2 min en solo et 4,1 min à 4 (6,1 et 4,8 min pendant les 3 parties de novice). Au toit, elle vaut 10,1 min en solo et 8,0 min à 4 (11,8 et 9,2 min pour un novice). Le stand rapporte aussi pendant la partie (`Collection.init`). Le modèle ne simule pas les effets en jeu de l'air, des palmes, du sprint et du leurre.

**Critère retenu pour « jouer doit rapporter bien plus qu'attendre » (proposition)** : actif ÷ stand ≥ 2 jusqu'à 10 parties, puis ≥ 1. Comme le stand tourne aussi pendant le jeu, jouer rapporte alors au moins 2 fois plus qu'attendre connecté, et 4 fois plus qu'être absent.

## 2. Résultats

### 2.1 Vente et butin par expédition (valeurs actuelles)

Valeur de base moyenne par rareté, du commun au mythique : 19, 58, 155, 393, 1 156 et 4 500 cr. Le multiplicateur moyen des variantes est de 1,13. Le sac part à 4 places.

| Espéré net par joueur et par partie | Solo | À 4 | Solo, pied-de-biche actuel | À 4, pied-de-biche actuel | Solo, pied-de-biche proposé | À 4, pied-de-biche proposé |
|---|---|---|---|---|---|---|
| Sortie au 3e | 416 | 355 | 1 083 | 727 | 792 | 508 |
| Toit | 1 255 | 916 | 4 542 | 2 360 | 2 740 | 1 476 |

| Cr/min actives (hors novice) | Sans pied-de-biche | Pied-de-biche actuel | Pied-de-biche proposé | XP si sortie |
|---|---|---|---|---|
| 3e, solo / à 4 | 61 / 62 | 159 / 128 | 116 / 89 | 253 / 240 |
| Toit, solo / à 4 | 107 / 96 | 388 / 247 | 234 / 154 | 501 / 475 (bonus toit `Xp.Roof` compris) |

Au toit, le gain par minute est 1,75 fois celui du 3e : la cupidité paie, ce qui respecte la décision. Le pied-de-biche, en revanche, multiplie le gain par 3,6 au toit en solo. Avec lui, le sac se remplit d'objets épiques ou mieux dans 100 % des parties au toit.

### 2.2 Stand

| Config | Places | Barème réel (cr/min, du commun au mythique) | Rentabilisation d'un objet exposé, en ligne / hors ligne |
|---|---|---|---|
| ACTUELLE | 3 | 0,15 / 0,45 / 1,2 / 3 / 7,5 / 22,5 | 2 h 06 à 3 h 20 / double |
| DÉCIDÉE | 4 | 0,5 / 1,5 / 4 / 10 / 25 / 75 | **38 à 60 min** / 76 à 120 min |
| INTER 0,5 | 4 | 0,25 / 0,75 / 2 / 5 / 12,5 / 37,5 | 76 à 120 min / double |
| PROPOSÉE | 4 | 0,5 / 1,5 / 4 / 10 / 25 / 75 (valeurs ×3) | 1 h 53 à 3 h / double |

Avec DÉCIDÉE appliquée seule, un objet exposé rapporte sa valeur de vente en 40 minutes de jeu. Exposer l'emporte alors sur vendre dès la première séance, ce qui affaiblit « vendre utile tout de suite ».

### 2.3 Progression et améliorations

L'XP ne dépend pas du stand. Le niveau 3 s'obtient après 1 partie, le 6 après 4, le 10 après 11 parties (1 h 57 en solo, 1 h 36 à 4) et le 14 après 24 à 25 parties (3 h 50 à 4 h 30).

| Achat, niveau requis | ACTUELLE solo / à 4 | DÉCIDÉE solo / à 4 | PROPOSÉE solo / à 4 (coûts ×4) |
|---|---|---|---|
| Bâtons lumineux, 2 | partie 2 / 2 | 2 / 2 | 3 / 3 |
| Détecteur, 4 | 4 / 4 | 4 / 4 | 5 / 5 |
| Pied-de-biche, 6 | 6 / 8 | 5 / 7 | 7 / 11 |
| Lampe, 8 | 8 / 10 | 7 / 9 | 10 / 16 |
| Corde, 10 | 11 / 13 | 11 / 12 | 13 / 19 |
| Stand 12 places, 7 | 10 / 16 | 9 / 13 | 15 / 22 |
| Stand 20 places, 14 | 24 / 28 | 24 / 25 | 27 / 43 |

Les chiffres sont des numéros de partie médians. Les outils sont achetés dans l'ordre 2, 4, 6, 8, 10 et leurs coûts croissent (200 à 2 800). C'est cohérent avec la décision. Mais **avec les coûts actuels, les crédits ne freinent presque rien** : chaque outil suit son déblocage de 0 à 4 parties, et seuls les grands agrandissements du stand demandent d'épargner. Les 51 920 cr de la boutique sont dépensés vers la 24e à 28e partie, soit environ 5 h. Ensuite, plus rien ne s'achète.

### 2.4 Jouer contre attendre, par stade

Actif = valeur de vente rapportée par minute de cycle. Stand = revenu du stand en cr/min. Solo, après N parties :

| Config | 1 | 3 | 10 | 30 | 60 |
|---|---|---|---|---|---|
| ACTUELLE (actif / stand) | 50 / 2,4 | 80 / 6,1 | 450 / 67 | 490 / 207 | 493 / 308 |
| DÉCIDÉE | 49 / 8,2 | 77 / 21 | 468 / 280 | 467 / 609 | 494 / 944 |
| INTER 0,5 | 51 / 4,2 | 74 / 11 | 459 / 116 | 471 / 303 | 465 / 471 |
| PROPOSÉE | 140 / 7,7 | 247 / 24 | 772 / 160 | 850 / 491 | 869 / 753 |

| Actif ÷ stand, solo / à 4 | 1 | 3 | 10 | 30 | 60 | Critère respecté |
|---|---|---|---|---|---|---|
| ACTUELLE | 21 / 25 | 13 / 14 | 6,7 / 5,9 | 2,4 / 2,1 | 1,6 / 1,3 | oui |
| DÉCIDÉE | 6,0 / 7,2 | 3,6 / 4,1 | **1,7 / 1,8** | **0,8 / 0,6** | **0,5 / 0,4** | **non, dès 10 parties** |
| INTER 0,5 | 12 / 14 | 6,6 / 8,2 | 4,0 / 3,7 | 1,6 / 1,4 | 1,0 / 0,8 | de justesse |
| PROPOSÉE | 18 / 21 | 10 / 12 | 4,8 / 4,1 | 1,7 / 1,8 | 1,2 / 1,1 | oui |

Hors ligne, 50 % sur 3 h. Une absence plafonnée équivaut à ce temps de jeu actif (solo, après 10 et 30 parties) :

| Config | Après 10 parties | Après 30 parties |
|---|---|---|
| ACTUELLE | 13 min | 38 min |
| DÉCIDÉE | 54 min | 1 h 57 |
| INTER 0,5 | 23 min | 58 min |
| PROPOSÉE | 19 min | 52 min |

Le rapport baisse toujours avec le temps : le stand finit plein de légendaires, alors qu'une partie rapporte 4 à 7 objets. Quand les objets ont la même rentabilisation à toutes les raretés, le rapport final dépend surtout de cette durée de rentabilisation. Il faut environ 2 h en ligne pour que le stand reste sous le jeu avec 20 places. La note de `Config/Collection.luau` (« avec 0,3, le stand reste autour d'un tiers ») le confirme.

## 3. Écarts et incohérences

1. **Écart avec les décisions** : `StandBase = 3` alors que le stand doit compter de 4 à 20 places. `IncomeScale = 0.3` alors que le barème validé est de 0,5 à 75 cr/min. Un objet peu commun rapporte donc 0,45 cr/min.
2. **Deux décisions se contredisent avec les valeurs de vente actuelles.** Appliquer le barème tel quel (IncomeScale 1) fait passer le stand devant le jeu entre la 15e et la 20e partie. Le rapport tombe à 0,8 à 30 parties et 0,5 à 60. Une absence de 3 h vaut alors 2 h de jeu. Pour garder le barème en cr/min, il faut des valeurs de vente environ 3 fois plus hautes.
3. **Le pied-de-biche est trop fort.** Pour 1 000 cr au niveau 6, il multiplie les gains par 3,6. Une pièce scellée et 1 à 2 coffres par étage donnent jusqu'à 6 objets « meilleur de 3, +1 cran ». Ils remplissent tout le sac et rendent le butin ordinaire inutile après le niveau 6.
4. **Les coûts sont trop faibles.** Seul le niveau compte. Il n'y a plus rien à acheter après 24 à 28 parties, soit environ 5 h.
5. **Jouer en groupe est pénalisé.** Par joueur et par partie, un groupe de 4 gagne 73 à 85 % de ce que gagne un joueur seul sans pied-de-biche, et 52 à 67 % avec. Par minute, l'écart se réduit (90 à 100 % sans, 64 à 80 % avec), car l'eau monte plus vite à 4. `lootPerExtraPlayer = 2` pour 5 à 7 objets de base, et les pièces scellées et les coffres ne s'adaptent pas au groupe. Cela va contre la priorité donnée à la coopération. Ce point est à mesurer, car le partage simulé est optimiste.
6. **Cas extrêmes des variantes**, conformes à la décision ×5 / ×25 appliquée aussi au revenu. Un mythique arc-en-ciel rapporte 1 875 cr/min avec le barème, soit 168 750 cr pour une absence de 3 h. Un légendaire arc-en-ciel rapporte 625 cr/min. Sur 60 parties, un joueur a environ une chance sur deux d'obtenir au moins un objet arc-en-ciel.
7. Le bonus de la série « La Suite » (+1 place) porte le stand à 21 places au-delà des 20 prévues. C'est sans gravité, mais la décision devrait le dire.
8. Le retour quotidien décidé n'existe pas encore dans le code : ni contrats ni objet de la semaine. Seule la caisse existe. Le tableau « Contrat du jour » de `Hub.luau` est un simple décor.

## 4. Recommandation

La configuration PROPOSÉE simulée applique les lignes R1 à R5 ensemble. La configuration DÉCIDÉE correspond à R1 et R2 seules : il ne faut pas l'appliquer sans R3.

| # | Fichier, clé | Actuel | Recommandé | Nature |
|---|---|---|---|---|
| R1 | `src/shared/Config/Collection.luau`, `Collection.StandBase` | 3 | **4** | Décision appliquée (4 à 20 places) |
| R2 | `src/shared/Config/Collection.luau`, `Collection.IncomeScale` | 0.3 | **1** | Décision appliquée (barème 0,5 à 75 cr/min), **seulement avec R3** |
| R3 | `src/shared/Config/Items.luau`, `minValue` et `maxValue` de chaque objet | voir § 7 de `resultats.md` | **×3** (ex. canette 30–84, cuvette 2400–3900, trident 9000–15000) | Proposition |
| R3 bis | `src/shared/Config/Tuning.luau`, `Tuning.Loot.GuaranteedValuePerPlayer` | 150 | **450** | Proposition (suit R3) |
| R4 | `src/shared/Config/Upgrades.luau`, `costs` de chaque amélioration | — | **×4** : sac 480/1200/2600, air 400/1000/2200, palmes 600/1600, sprint 800/1800/3600, leurre 600/1600, stand 2000/6000/16000/40000/100000, bâtons 800, détecteur 2000, pied-de-biche 4000, lampe 7200, corde 11200 | Proposition |
| R5 | `src/shared/Config/Tools.luau`, `Tools.Sealed.Rolls` / `ItemsInside` | 3 / 2 | **2 / 1** | Proposition |
| R5 bis | `src/shared/Config/Tools.luau`, `Tools.Chests.Rolls` / `Items` | 3 / 2 | **2 / 1** | Proposition (garder `RankBonus = 1` : jamais de commun) |

**Justification**

- R1 et R2 appliquent les décisions à la lettre.
- R3 rétablit une rentabilisation d'environ 2 h en ligne et 4 h hors ligne. Vendre rapporte ainsi tout de suite (vendre la première partie paie le sac et l'air), et un objet exposé se rembourse en une journée de jeu normale, ce qui rend l'exposition intéressante sur la durée. Le rapport actif ÷ stand reste à 4,1 ou plus jusqu'à 10 parties, et à 1,1 ou plus à 60 parties. Économiquement, R2 + R3 équivaut à un IncomeScale de 0,33, mais le barème affiché reste celui qui a été validé.
- R4 aligne les coûts sur R3 (×3) et ajoute un tiers (×4) pour que les crédits comptent. En solo, chaque outil arrive alors 2 à 3 parties après son déblocage, et jusqu'à 9 parties après à 4. Les agrandissements du stand deviennent l'objectif de long terme. Le stand de 20 places arrive vers la 27e partie en solo et la 43e à 4.
- R5 ramène le gain du pied-de-biche de ×3,6 à ×2,2 au toit en solo. Il reste le meilleur outil, et le butin ordinaire garde un intérêt.

**Repli si Cyrille refuse de toucher aux valeurs de vente** : appliquer R1, garder `IncomeScale = 0.3` (ACTUELLE avec 4 places, critère respecté) et inscrire dans `DECISIONS.md` que le barème est relatif. INTER 0,5 reste au bord de la règle. Il est déconseillé.

Après application, mettre à jour la note de `Config/Collection.luau` sur IncomeScale et chercher dans les textes d'interface les montants écrits en dur.

**À trancher sans recommandation chiffrée** :

- point 5 (groupe) : mesurer avec 4 vrais joueurs, puis tester `lootPerExtraPlayer = 3` ;
- point 6 : garder ×25 sur le revenu ou le ramener à 10 pour l'arc-en-ciel ;
- un débouché pour les crédits après 30 parties (décoration des stands) ;
- les contrats quotidiens.

## 5. À remplacer par des mesures

Taux de morts et de prises par étage, part du butin trouvée en solo et à 4, durée réelle des parties et du port, part des joueurs qui montent au toit, ventes contre expositions, temps d'absence entre deux sessions. Le script se relance avec ces valeurs en modifiant seulement le bloc `$H`.
