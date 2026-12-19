# Règles de travail du projet

## Studio d'abord, le code ensuite
- Par défaut, on utilise Studio et ses contenus : éditeur de construction et d'interface, modèles du Creator Store (scripts supprimés), meshes générés, et systèmes natifs Roblox (ProximityPrompt, barre d'objets, leaderstats, fenêtres d'achat, Input Action System).
- Le code (Rojo) seulement quand Studio ne peut pas le faire (logique de jeu, génération aléatoire, économie, sauvegarde), ou quand on a testé la solution Studio et que Cyrille a choisi autre chose.
- Avant de construire en code un modèle, un décor ou une interface, vérifie si Studio ou un système natif le fait. En cas de doute sur le rendu, fais les deux versions, montre-les à Cyrille et laisse-le choisir.

## Rien ne se perd
- Tout ce qui est construit dans Studio est exporté en fichier .rbxm dans le dépôt et synchronisé par Rojo (dans Git, partagé entre le lobby et la partie). Méthode d'export documentée dans le README.
- Ce qui ne peut pas être dans Git (réglages d'expérience) est listé dans le README, section « Hors Git ».

## Interfaces
- Codes Roblox familiers d'abord : ProximityPrompt pour les interactions, barre d'objets en bas (touches 1, 2, 3), leaderstats, gros boutons Boutique, Catalogue et Stand à gauche. La forme est familière, le style est le nôtre.

## Toujours
- Messages en français. Jamais de publication du jeu ni de push GitHub sans l'accord de Cyrille.

## Coordination

Plusieurs agents travaillent sur ce dépôt. Avant de commencer, lis git log et docs/DECISIONS.md. Ne travaille pas sur les mêmes fichiers ni dans la même session Studio qu'un autre agent en même temps. Toute nouvelle décision validée par Cyrille est ajoutée à docs/DECISIONS.md.
