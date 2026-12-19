# Résultats de tools/economy-sim/sim.ps1

Généré le 2026-12-18 02:49, graine 42, 600 tirages de butin par cas, 120 joueurs simulés × 60 parties. Valeurs lues dans src/shared/Config ; hypothèses de comportement dans le bloc $H du script (aucune mesure réelle de joueurs).

Lu : 22 objets, 6 niveaux (sortie intermédiaire au 3), sac 4, StandBase 3, IncomeScale 0.3, hors ligne 0.5 sur 3 h, prép. 20 s, rythme de l'eau 1,4/1,2/1/0,88/0,8, s/étage 130/120/110/100, multiplicateur moyen de variante 1,13.

## 1. Valeur de vente

| Rareté | Objets | Valeur de base moy. | Espérance avec variantes | Dorée | Arc-en-ciel |
|---|---|---|---|---|---|
| Common | 5 | 19 | 21 | 95 | 473 |
| Uncommon | 4 | 58 | 65 | 288 | 1 438 |
| Rare | 4 | 155 | 175 | 775 | 3 875 |
| Epic | 3 | 393 | 444 | 1 967 | 9 833 |
| Legendary | 4 | 1 156 | 1 304 | 5 781 | 28 906 |
| Mythic | 2 | 4 500 | 5 076 | 22 500 | 112 500 |

Butin moyen rapporté par joueur (valeurs des fichiers actuels, sac de 4 puis 7 places), avant et après risques (mort = sac perdu ; Groom = objet le plus cher pris). Hypothèses de risques : 3e 5 % de morts et 20 % de prises ; toit 20 % d'échecs et 35 % de prises. Pied-de-biche : pièces scellées et coffres ouverts (tirages = meilleur de N pour les pièces scellées / les coffres).

| Sortie | Joueurs | Pied-de-biche | Sac rempli (base) | Sac avec épique+ | Espéré net, sac 4 | Espéré net, sac 7 |
|---|---|---|---|---|---|---|
| 3e | 1 | non | 425 | 20 % | 416 | 561 |
| 3e | 1 | oui, 2+2 obj., meilleur de 3/3 (actuel) | 1 086 | 81 % | 1 083 | 1 543 |
| 3e | 1 | oui, 1+1 obj., meilleur de 2/2 | 801 | 59 % | 792 | 1 073 |
| 3e | 4 | non | 366 | 16 % | 355 | 457 |
| 3e | 4 | oui, 2+2 obj., meilleur de 3/3 (actuel) | 744 | 67 % | 727 | 926 |
| 3e | 4 | oui, 1+1 obj., meilleur de 2/2 | 524 | 36 % | 508 | 657 |
| toit | 1 | non | 1 717 | 88 % | 1 255 | 1 539 |
| toit | 1 | oui, 2+2 obj., meilleur de 3/3 (actuel) | 6 016 | 100 % | 4 542 | 5 876 |
| toit | 1 | oui, 1+1 obj., meilleur de 2/2 | 3 701 | 100 % | 2 740 | 3 419 |
| toit | 4 | non | 1 307 | 91 % | 916 | 1 090 |
| toit | 4 | oui, 2+2 obj., meilleur de 3/3 (actuel) | 3 280 | 100 % | 2 360 | 2 804 |
| toit | 4 | oui, 1+1 obj., meilleur de 2/2 | 2 076 | 100 % | 1 476 | 1 850 |

## 2. Revenus passifs du stand (cr/min)

| Config | Places de base | Agrandissements | IncomeScale | ValueScale | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|---|---|---|---|
| ACTUELLE | 3 | 6/9/12/16/20 | 0,3 | 1 | 0,15 | 0,45 | 1,20 | 3,00 | 7,50 | 22,50 |
| DÉCIDÉE | 4 | 6/9/12/16/20 | 1 | 1 | 0,50 | 1,50 | 4,00 | 10,00 | 25,00 | 75,00 |
| INTER 0,5 | 4 | 6/9/12/16/20 | 0,5 | 1 | 0,25 | 0,75 | 2,00 | 5,00 | 12,50 | 37,50 |
| PROPOSÉE | 4 | 6/9/12/16/20 | 1 | 3 | 0,50 | 1,50 | 4,00 | 10,00 | 25,00 | 75,00 |

Stand plein d'objets normaux (cr/min), selon la rareté exposée :

| Config | Places | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|---|
| ACTUELLE | 3 | 0 | 1 | 4 | 9 | 23 | 68 |
| ACTUELLE | 6 | 1 | 3 | 7 | 18 | 45 | 135 |
| ACTUELLE | 12 | 2 | 5 | 14 | 36 | 90 | 270 |
| ACTUELLE | 20 | 3 | 9 | 24 | 60 | 150 | 450 |
| DÉCIDÉE | 4 | 2 | 6 | 16 | 40 | 100 | 300 |
| DÉCIDÉE | 6 | 3 | 9 | 24 | 60 | 150 | 450 |
| DÉCIDÉE | 12 | 6 | 18 | 48 | 120 | 300 | 900 |
| DÉCIDÉE | 20 | 10 | 30 | 80 | 200 | 500 | 1 500 |
| INTER 0,5 | 4 | 1 | 3 | 8 | 20 | 50 | 150 |
| INTER 0,5 | 6 | 2 | 5 | 12 | 30 | 75 | 225 |
| INTER 0,5 | 12 | 3 | 9 | 24 | 60 | 150 | 450 |
| INTER 0,5 | 20 | 5 | 15 | 40 | 100 | 250 | 750 |
| PROPOSÉE | 4 | 2 | 6 | 16 | 40 | 100 | 300 |
| PROPOSÉE | 6 | 3 | 9 | 24 | 60 | 150 | 450 |
| PROPOSÉE | 12 | 6 | 18 | 48 | 120 | 300 | 900 |
| PROPOSÉE | 20 | 10 | 30 | 80 | 200 | 500 | 1 500 |

Rentabilisation d'un objet exposé (minutes de stand pour égaler sa vente ; valeur moyenne, variante normale ; en ligne / hors ligne) :

| Config | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|
| ACTUELLE | 126 / 252 | 128 / 256 | 129 / 258 | 131 / 262 | 154 / 308 | 200 / 400 |
| DÉCIDÉE | 38 / 76 | 38 / 77 | 39 / 78 | 39 / 79 | 46 / 93 | 60 / 120 |
| INTER 0,5 | 76 / 151 | 77 / 153 | 78 / 155 | 79 / 157 | 93 / 185 | 120 / 240 |
| PROPOSÉE | 113 / 227 | 115 / 230 | 116 / 233 | 118 / 236 | 139 / 278 | 180 / 360 |

## 3. Gains par expédition et par minute active (valeurs des fichiers actuels)

Cycle = partie + 96 s hors partie (navette 15 s et bilan 6 s lus dans Tuning ; hypothèses : chargements 30 s, port 45 s). Durée de partie calculée depuis PrepTime, Party.SecondsPerFloor, FloorPace (et Ease.NoviceWater pour les 3 premières parties) ; hypothèses : sortie au 3e à 85 % du chemin de l'eau jusqu'au 3e, appel radio à 95 % du chemin jusqu'au 5e. Pour PROPOSÉE, multiplier les crédits par ValueScale.

| Sortie | Joueurs | Novice | Partie (min) | Cycle (min) | Cr/partie | Cr/min | Cr/min p.-de-b. 3/3/2/2 | Cr/min p.-de-b. 2/2/1/1 | XP si sortie |
|---|---|---|---|---|---|---|---|---|---|
| 3e | 1 | oui | 6,1 | 7,7 | 416 | 54 | 141 | 103 | 263 |
| 3e | 1 | non | 5,2 | 6,8 | 416 | 61 | 159 | 116 | 253 |
| 3e | 4 | oui | 4,8 | 6,4 | 355 | 56 | 114 | 80 | 248 |
| 3e | 4 | non | 4,1 | 5,7 | 355 | 62 | 128 | 89 | 240 |
| toit | 1 | oui | 11,8 | 13,4 | 1 255 | 94 | 340 | 205 | 521 |
| toit | 1 | non | 10,1 | 11,7 | 1 255 | 107 | 388 | 234 | 501 |
| toit | 4 | oui | 9,2 | 10,8 | 916 | 84 | 218 | 136 | 490 |
| toit | 4 | non | 8,0 | 9,6 | 916 | 96 | 247 | 154 | 475 |

## 4. Améliorations : coût, déblocage, moment d'achat

Politique simulée (hypothèse) : 3 premières parties au 3e, puis le toit ; « Exposer le meilleur » et vente du reste ; achat de tout ce qui est débloqué et payable, dans l'ordre glowsticks, detector, crowbar, lamp, rope, bag, stand, oxygen, sprint, fins, lure.

| Amélioration | Niveau requis | Coût actuel | Coût PROPOSÉE | ACTUELLE solo | ACTUELLE à 4 | DÉCIDÉE solo | DÉCIDÉE à 4 | PROPOSÉE solo | PROPOSÉE à 4 |
|---|---|---|---|---|---|---|---|---|---|
| bag 1 | 1 | 120 | 480 | p.2 (100 %) | p.3 (100 %) | p.2 (100 %) | p.3 (100 %) | p.3 (100 %) | p.2 (100 %) |
| bag 2 | 3 | 300 | 1 200 | p.4 (100 %) | p.4 (100 %) | p.4 (100 %) | p.5 (100 %) | p.5 (100 %) | p.5 (100 %) |
| bag 3 | 5 | 650 | 2 600 | p.7 (100 %) | p.7 (100 %) | p.6 (100 %) | p.7 (100 %) | p.7 (100 %) | p.8 (100 %) |
| oxygen 1 | 1 | 100 | 400 | p.3 (100 %) | p.3 (100 %) | p.3 (100 %) | p.3 (100 %) | p.3 (100 %) | p.4 (100 %) |
| oxygen 2 | 2 | 250 | 1 000 | p.6 (100 %) | p.6 (100 %) | p.5 (100 %) | p.6 (100 %) | p.6 (100 %) | p.7 (100 %) |
| oxygen 3 | 4 | 550 | 2 200 | p.8 (100 %) | p.9 (100 %) | p.7 (100 %) | p.9 (100 %) | p.10 (100 %) | p.10 (100 %) |
| fins 1 | 2 | 150 | 600 | p.5 (100 %) | p.6 (100 %) | p.5 (100 %) | p.5 (100 %) | p.6 (100 %) | p.7 (100 %) |
| fins 2 | 4 | 400 | 1 600 | p.8 (100 %) | p.10 (100 %) | p.7 (100 %) | p.9 (100 %) | p.10 (100 %) | p.12 (100 %) |
| sprint 1 | 2 | 200 | 800 | p.6 (100 %) | p.6 (100 %) | p.5 (100 %) | p.6 (100 %) | p.7 (100 %) | p.7 (100 %) |
| sprint 2 | 4 | 450 | 1 800 | p.8 (100 %) | p.10 (100 %) | p.7 (100 %) | p.9 (100 %) | p.10 (100 %) | p.11 (100 %) |
| sprint 3 | 6 | 900 | 3 600 | p.9 (100 %) | p.12 (100 %) | p.8 (100 %) | p.10 (100 %) | p.12 (100 %) | p.14 (100 %) |
| lure 1 | 1 | 150 | 600 | p.7 (100 %) | p.8 (100 %) | p.6 (100 %) | p.7 (100 %) | p.8 (100 %) | p.10 (100 %) |
| lure 2 | 3 | 400 | 1 600 | p.9 (100 %) | p.12 (100 %) | p.8 (100 %) | p.10 (100 %) | p.12 (100 %) | p.14 (100 %) |
| stand 1 | 2 | 500 | 2 000 | p.6 (100 %) | p.7 (100 %) | p.6 (100 %) | p.7 (100 %) | p.7 (100 %) | p.8 (100 %) |
| stand 2 | 4 | 1 500 | 6 000 | p.8 (100 %) | p.12 (100 %) | p.8 (100 %) | p.10 (100 %) | p.11 (100 %) | p.16 (100 %) |
| stand 3 | 7 | 4 000 | 16 000 | p.10 (100 %) | p.16 (100 %) | p.9 (100 %) | p.13 (100 %) | p.15 (100 %) | p.22 (100 %) |
| stand 4 | 10 | 10 000 | 40 000 | p.13 (100 %) | p.19 (100 %) | p.11 (100 %) | p.16 (100 %) | p.19 (100 %) | p.29 (100 %) |
| stand 5 | 14 | 25 000 | 100 000 | p.24 (100 %) | p.28 (100 %) | p.24 (100 %) | p.25 (100 %) | p.27 (100 %) | p.43 (100 %) |
| glowsticks 1 | 2 | 200 | 800 | p.2 (100 %) | p.2 (100 %) | p.2 (100 %) | p.2 (100 %) | p.3 (100 %) | p.3 (100 %) |
| detector 1 | 4 | 500 | 2 000 | p.4 (100 %) | p.4 (100 %) | p.4 (100 %) | p.4 (100 %) | p.5 (100 %) | p.5 (100 %) |
| crowbar 1 | 6 | 1 000 | 4 000 | p.6 (100 %) | p.8 (100 %) | p.5 (100 %) | p.7 (100 %) | p.7 (100 %) | p.11 (100 %) |
| lamp 1 | 8 | 1 800 | 7 200 | p.8 (100 %) | p.10 (100 %) | p.7 (100 %) | p.9 (100 %) | p.10 (100 %) | p.16 (100 %) |
| rope 1 | 10 | 2 800 | 11 200 | p.11 (100 %) | p.13 (100 %) | p.11 (100 %) | p.12 (100 %) | p.13 (100 %) | p.19 (100 %) |

« p.N (x %) » : partie médiane de l'achat chez les joueurs qui l'ont fait en 60 parties, et part de ceux qui l'ont fait.

Coûts actuels : 10 920 cr hors stand, 41 000 cr pour le stand, 51 920 cr au total.

## 5. Vitesse de progression (niveaux)

L'XP ne dépend pas de la configuration du stand. Médianes des joueurs simulés (même politique).

| Niveau | XP du palier | XP cumulée | Solo (médiane) | À 4 (médiane) |
|---|---|---|---|---|
| 2 | 90 | 90 | 1 p., 8 min | 1 p., 6 min |
| 3 | 150 | 240 | 1 p., 8 min | 1 p., 6 min |
| 4 | 220 | 460 | 2 p., 15 min | 2 p., 13 min |
| 5 | 310 | 770 | 3 p., 23 min | 4 p., 29 min |
| 6 | 420 | 1 190 | 4 p., 35 min | 4 p., 29 min |
| 7 | 540 | 1 730 | 5 p., 46 min | 6 p., 48 min |
| 8 | 680 | 2 410 | 7 p., 70 min | 7 p., 57 min |
| 9 | 830 | 3 240 | 9 p., 93 min | 9 p., 76 min |
| 10 | 1 000 | 4 240 | 11 p., 117 min | 11 p., 96 min |
| 11 | 1 190 | 5 430 | 13 p., 140 min | 14 p., 124 min |
| 12 | 1 390 | 6 820 | 16 p., 175 min | 17 p., 153 min |
| 13 | 1 610 | 8 430 | 20 p., 222 min | 21 p., 191 min |
| 14 | 1 840 | 10 270 | 24 p., 269 min | 25 p., 230 min |
| 15 | 2 090 | 12 360 | 28 p., 315 min | 30 p., 277 min |

## 6. Jouer contre attendre, par stade

Actif = valeur de vente rapportée par minute de cycle (toutes trouvailles, variantes, morts et prises comprises). Stand = taux après la partie (en ligne, au port ou en partie). Hors ligne = 0.5 × stand, plafond 3 h par absence. Moyennes sur une fenêtre de parties autour du stade. Dépensé = crédits cumulés en améliorations.

| Config | Joueurs | Après N parties | Niveau | Places | Actif cr/min | Stand cr/min | Hors ligne cr/min | Hors ligne max/absence | Actif ÷ stand | Dépensé |
|---|---|---|---|---|---|---|---|---|---|---|
| ACTUELLE | 1 | 1 | 2,9 | 3 | 50 | 2,4 | 1,2 | 213 | 21,2 | 20 |
| ACTUELLE | 1 | 3 | 4,9 | 3 | 80 | 6,1 | 3,0 | 546 | 13,1 | 589 |
| ACTUELLE | 1 | 10 | 9,3 | 10 | 450 | 67,4 | 33,7 | 6 068 | 6,7 | 13 217 |
| ACTUELLE | 1 | 30 | 15,0 | 21 | 490 | 206,6 | 103,3 | 18 596 | 2,4 | 51 920 |
| ACTUELLE | 1 | 60 | 20,2 | 21 | 493 | 308,3 | 154,2 | 27 748 | 1,6 | 51 920 |
| ACTUELLE | 4 | 1 | 2,9 | 3 | 56 | 2,2 | 1,1 | 201 | 24,9 | 10 |
| ACTUELLE | 4 | 3 | 4,5 | 3 | 88 | 6,2 | 3,1 | 562 | 14,0 | 529 |
| ACTUELLE | 4 | 10 | 9,1 | 6 | 217 | 36,8 | 18,4 | 3 309 | 5,9 | 6 720 |
| ACTUELLE | 4 | 30 | 14,6 | 20 | 278 | 131,1 | 65,5 | 11 796 | 2,1 | 45 878 |
| ACTUELLE | 4 | 60 | 19,6 | 21 | 259 | 199,3 | 99,6 | 17 933 | 1,3 | 51 920 |
| DÉCIDÉE | 1 | 1 | 2,9 | 4 | 49 | 8,2 | 4,1 | 735 | 6,0 | 24 |
| DÉCIDÉE | 1 | 3 | 4,9 | 4 | 77 | 21,4 | 10,7 | 1 925 | 3,6 | 672 |
| DÉCIDÉE | 1 | 10 | 9,3 | 11 | 468 | 279,6 | 139,8 | 25 167 | 1,7 | 15 131 |
| DÉCIDÉE | 1 | 30 | 14,9 | 21 | 467 | 608,8 | 304,4 | 54 795 | 0,8 | 51 920 |
| DÉCIDÉE | 1 | 60 | 20,2 | 21 | 494 | 943,9 | 471,9 | 84 948 | 0,5 | 51 920 |
| DÉCIDÉE | 4 | 1 | 3,0 | 4 | 54 | 7,6 | 3,8 | 681 | 7,2 | 10 |
| DÉCIDÉE | 4 | 3 | 4,6 | 4 | 74 | 17,8 | 8,9 | 1 606 | 4,1 | 544 |
| DÉCIDÉE | 4 | 10 | 9,1 | 8 | 263 | 148,3 | 74,2 | 13 350 | 1,8 | 9 049 |
| DÉCIDÉE | 4 | 30 | 14,6 | 21 | 286 | 483,6 | 241,8 | 43 524 | 0,6 | 51 920 |
| DÉCIDÉE | 4 | 60 | 19,6 | 21 | 277 | 710,2 | 355,1 | 63 922 | 0,4 | 51 920 |
| INTER 0,5 | 1 | 1 | 2,9 | 4 | 51 | 4,2 | 2,1 | 378 | 12,0 | 21 |
| INTER 0,5 | 1 | 3 | 4,9 | 4 | 74 | 11,3 | 5,6 | 1 013 | 6,6 | 573 |
| INTER 0,5 | 1 | 10 | 9,3 | 10 | 459 | 115,5 | 57,7 | 10 391 | 4,0 | 13 061 |
| INTER 0,5 | 1 | 30 | 15,0 | 21 | 471 | 302,8 | 151,4 | 27 254 | 1,6 | 51 920 |
| INTER 0,5 | 1 | 60 | 20,2 | 21 | 465 | 470,6 | 235,3 | 42 353 | 1,0 | 51 920 |
| INTER 0,5 | 4 | 1 | 2,9 | 4 | 56 | 3,9 | 2,0 | 353 | 14,3 | 12 |
| INTER 0,5 | 4 | 3 | 4,5 | 4 | 84 | 10,3 | 5,1 | 925 | 8,2 | 482 |
| INTER 0,5 | 4 | 10 | 9,1 | 7 | 241 | 65,9 | 32,9 | 5 930 | 3,7 | 7 518 |
| INTER 0,5 | 4 | 30 | 14,6 | 20 | 284 | 205,8 | 102,9 | 18 518 | 1,4 | 49 628 |
| INTER 0,5 | 4 | 60 | 19,5 | 21 | 276 | 330,3 | 165,1 | 29 726 | 0,8 | 51 920 |
| PROPOSÉE | 1 | 1 | 2,9 | 4 | 140 | 7,7 | 3,8 | 691 | 18,2 | 25 |
| PROPOSÉE | 1 | 3 | 4,9 | 4 | 247 | 24,3 | 12,1 | 2 185 | 10,2 | 1 518 |
| PROPOSÉE | 1 | 10 | 9,3 | 7 | 772 | 159,6 | 79,8 | 14 364 | 4,8 | 29 703 |
| PROPOSÉE | 1 | 30 | 15,0 | 20 | 850 | 490,8 | 245,4 | 44 175 | 1,7 | 190 180 |
| PROPOSÉE | 1 | 60 | 20,2 | 21 | 869 | 752,8 | 376,4 | 67 753 | 1,2 | 207 680 |
| PROPOSÉE | 4 | 1 | 3,0 | 4 | 180 | 8,4 | 4,2 | 758 | 21,3 | 7 |
| PROPOSÉE | 4 | 3 | 4,6 | 4 | 234 | 19,7 | 9,8 | 1 769 | 11,9 | 1 399 |
| PROPOSÉE | 4 | 10 | 9,1 | 6 | 361 | 88,3 | 44,1 | 7 943 | 4,1 | 15 550 |
| PROPOSÉE | 4 | 30 | 14,6 | 15 | 557 | 303,6 | 151,8 | 27 321 | 1,8 | 96 247 |
| PROPOSÉE | 4 | 60 | 19,6 | 21 | 540 | 491,3 | 245,7 | 44 221 | 1,1 | 207 680 |

Cas extrêmes (un seul objet exposé) :

| Config | Légendaire doré cr/min | Mythique doré cr/min | Mythique arc-en-ciel cr/min | Idem, 3 h hors ligne (cr) |
|---|---|---|---|---|
| ACTUELLE | 38 | 113 | 563 | 50 625 |
| DÉCIDÉE | 125 | 375 | 1 875 | 168 750 |
| INTER 0,5 | 63 | 188 | 938 | 84 375 |
| PROPOSÉE | 125 | 375 | 1 875 | 168 750 |

## 7. Valeurs de la configuration PROPOSÉE (à recopier)

Config/Items.luau : minValue et maxValue × 3 ; Config/Tuning.luau : Loot.GuaranteedValuePerPlayer = 450.

| Objet | Rareté | Actuel | Proposé |
|---|---|---|---|
| energy_can | Common | 10–28 | 30–84 |
| mini_bottle | Common | 14–30 | 42–90 |
| ice_bucket | Uncommon | 40–75 | 120–225 |
| caviar | Rare | 120–190 | 360–570 |
| watch | Uncommon | 45–80 | 135–240 |
| diamond_shades | Rare | 130–200 | 390–600 |
| jewel | Epic | 300–480 | 900–1440 |
| golden_toilet | Legendary | 800–1300 | 2400–3900 |
| phone | Common | 10–30 | 30–90 |
| snow_globe | Common | 10–25 | 30–75 |
| selfie_stick | Uncommon | 40–70 | 120–210 |
| dentures | Rare | 120–180 | 360–540 |
| whoopee | Common | 10–22 | 30–66 |
| viral_plush | Uncommon | 40–70 | 120–210 |
| rgb_headset | Rare | 120–180 | 360–540 |
| views_plaque | Epic | 320–500 | 960–1500 |
| relic | Epic | 300–460 | 900–1380 |
| singing_fish | Legendary | 850–1400 | 2550–4200 |
| chandelier_tear | Legendary | 900–1500 | 2700–4500 |
| trident | Mythic | 3000–5000 | 9000–15000 |
| mermaid_egg | Legendary | 1000–1500 | 3000–4500 |
| groom_cap | Mythic | 4000–6000 | 12000–18000 |

Config/Upgrades.luau : costs × 4.

| Amélioration | costs actuels | costs proposés |
|---|---|---|
| bag | 120, 300, 650 | 480, 1200, 2600 |
| oxygen | 100, 250, 550 | 400, 1000, 2200 |
| fins | 150, 400 | 600, 1600 |
| sprint | 200, 450, 900 | 800, 1800, 3600 |
| lure | 150, 400 | 600, 1600 |
| stand | 500, 1500, 4000, 10000, 25000 | 2000, 6000, 16000, 40000, 100000 |
| glowsticks | 200 | 800 |
| detector | 500 | 2000 |
| crowbar | 1000 | 4000 |
| lamp | 1800 | 7200 |
| rope | 2800 | 11200 |

Config/Tools.luau : Sealed.Rolls = 2, Sealed.ItemsInside = 1, Chests.Rolls = 2, Chests.Items = 1. Config/Collection.luau : StandBase = 4, IncomeScale = 1.

Durée du calcul : 144 s.
