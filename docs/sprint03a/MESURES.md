# Sprint 03A — mesures

Toutes les mesures sont **simulées** dans Studio (un seul joueur, PC de développement plafonné
à 60 images/s). Aucune n'a encore été faite avec de vrais joueurs ni sur un vrai téléphone.

## Lot 1 — implantation en volumes

| Mesure | Résultat |
|---|---|
| Apparition → passerelle de la navette 1, marche directe | 8,4 s (objectif < 10 s) |
| Navette 1 → quai de la navette 2 | ≈ 1,2 s de plus |
| Embarquement (marcher sur Board) | Boat = 1, compteur 1 |
| Quitter la navette | retour sur la jetée (62 ; 9,5 ; −112) |
| Boucle complète quai → ruelles → place → plage sud | 39,1 s, aucun blocage, aucune impasse |
| Point de retour → station de lavage (volumes) | 21,5 studs (à rapprocher au lot 3) |

## Lot 2 — propriété de référence

Une propriété (socle seul) : 75 pièces. Calques : palier 2 = 40, palier 3 = 41, palier 4 = 38,
palier 5 = 40 pièces. 20 emplacements d'exposition, en 5 meubles de 4 qui n'apparaissent
qu'une fois débloqués (palier 1 : la table seule).

**Cas maximal** : 19 propriétés libres habillées au palier 5 avec 20 objets chacune
(380 objets), plus la propriété du joueur de test. Construction côté serveur : 0,12 s.

| Vue | Avant correction | Après (objets et petits ornements sans ombre) |
|---|---|---|
| Aérienne (tout le marché) | 1 331 062 triangles, 819 appels de dessin | 543 346 triangles, 519 appels |
| Dans une rue | 1 246 488 triangles, 394 appels | 249 397 triangles, 261 appels |
| Images par seconde (PC) | 60, pire image 28 ms | 60, pire image 30 ms |

Référence (propriétés au palier 1, sans objet) : 117 279 triangles, 303 appels. Les calques des
paliers 2 à 5 coûtent environ 7 000 triangles par propriété ; l'essentiel du coût restant vient
des modèles d'objets générés (environ 1 300 triangles chacun après la correction, LOD automatique).

Instances du port dans le cas maximal : 7 747 pièces, 136 lumières, 146 émetteurs de particules.
**À surveiller au lot 5** (simulation mobile) : les 136 lumières ponctuelles et les émetteurs
des objets dorés ou arc-en-ciel.
