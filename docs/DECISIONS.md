# Escape With the Loot — décisions de conception

Référence commune au 18 décembre 2026. Cyrille tranche. Les décisions les plus récentes priment. Les objectifs ci-dessous ne certifient pas la livraison des fonctionnalités.

## Promesse et v1

Une équipe pille un hôtel qui sombre. L’eau qui monte est la signature du jeu. L’horreur domine dans l’hôtel, la collection au port. Pour les 10–15 ans, sur mobile en priorité, viser une peur qui finit en rire, sans gore, avec l’humour de Récup & Fils. Titre à revoir avant lancement.

Le plaisir passe avant les finitions. Conserver une nuit lisible, une lampe utile, des silhouettes et repères lumineux, du butin visible et une luminosité réglable. Reporter la finition artistique. Base v1 de six niveaux dont le toit, un seul monstre et environ 14 modules. Réévaluer quatre étages plus le toit après essais. Façade fixe, plan intérieur renouvelé et vérifié, repère thématique par étage, branches, raccourcis, verticalité, verrous et bureau secret rare.

## Expédition

- Sortie possible au troisième. Monter au quatrième engage jusqu’au toit. La cupidité doit pousser à choisir le risque. Le danger paraît fort, la difficulté réelle reste accessible.
- Deux premiers étages protégés de la noyade. Le Groom recrache le joueur à la première capture et garde un objet. Seule une nouvelle capture en étant blessé aux étages supérieurs peut tuer. Retarder les aides visuelles des objectifs.
- Ajuster au groupe, faciliter les trois premières parties et aider discrètement après des échecs. Même en cas de perte du sac, l’expérience et les acquis restent. Sur les trois premières parties, viser au moins 80 % de sorties avec butin et moins de 20 % de morts. Suivre aussi les abandons.

## Deux lieux et retour

Port partagé d’environ 20 joueurs, refuge lumineux face à l’hôtel. Les navettes complètent les groupes. Hôtel en serveur réservé de 1 à 4 joueurs. La place combinée sert aux tests Studio.
Au retour, guider vers le bac, révéler la variante et signaler les nouveautés, puis vendre, exposer ou réserver. Guider vers le stand, sa caisse, la boutique et les navettes. Mur des trouvailles et classement. Stands décorables, agrandissables, visibles et appréciables par les autres, sans vol ni échange en v1.

## Progression

- Vendre automatiquement les doublons ordinaires en respectant les protections. Réserve de 20 places. Catalogue permanent dès la première découverte. Cinq séries de quatre objets avec bonus, plus un ou deux secrets. Cette cible remplace les 40 objets envisagés le 17.
- Barème validé le 18 pour 4 à 20 places, en crédits par minute du commun au mythique, 0,5 / 1,5 / 4 / 10 / 25 / 75. Variante dorée ×5, arc-en-ciel ×25. Hors ligne à 50 % sur trois heures maximum. Jouer doit rapporter bien plus qu’attendre.
- Écart constaté au commit da85e76 dans Config/Collection.luau, trois places initiales et coefficient de revenu 0,3. Tester séparément vente et revenu avant de modifier l’économie.
- L’expérience donne niveaux et titres. Les niveaux débloquent les achats en crédits. Améliorer sac, air, palmes, sprint et leurre. Outils aux niveaux 2, 4, 6, 8 et 10 dans cet ordre, bâtons lumineux, détecteur, pied-de-biche, lampe améliorée et corde. Retour quotidien via caisse, trois contrats et objet de la semaine.

## Interface

Style simulateur Roblox, gros boutons arrondis, caractères gras, bleu lagon, orange bouée, bois clair. Cartes 3D par rareté, onglets, détail, cadenas, revenu total et « Exposer le meilleur ». En expédition, sac et ceinture visibles, reste de l’interface discret. Aucune fenêtre bloquante en jeu. Sac plein en bandeau. Au port, libérer la souris et immobiliser le joueur pendant les fenêtres.

## Priorités et lancement

1. Retours, difficulté et expérience, puis boucle du port et outils.
2. Coopération avec pings, butin lourd à deux et fragile, sauvetage par badge et seconde chance solo. Tester avec de vrais joueurs. Ensuite, modificateurs, comportements du Groom et verrous.
3. Mobile, première minute, mesures, monétisation de base et vignette avant test restreint. Repères du test, 25 % de retour le lendemain, plus de 10 minutes par session et 1 à 2 % d’acheteurs une fois les achats disponibles.
4. Aucun Robux dans le prototype. Pistes retenues pour plus tard, réanimation limitée à une ou deux par partie y compris pour un ami, passes argent ×2, sac et VIP, cosmétiques, serveurs privés et chance temporaire encadrée. Exclure sauts d’étage payants, caisses aléatoires payantes et vente directe de raretés. Budget, publication même privée et lancement soumis à Cyrille.

## 18 décembre — découverte du jeu

Conserver le port pour faire découvrir les collections. Apprendre en jouant, une action à la fois. Montrer la navette avant le stand, guider vers la première trouvaille, expliquer le secours au troisième et le point de non-retour. Au bac, permettre de frotter directement ou avec un bouton, comparer la vente immédiate au revenu du stand, montrer la série et rappeler que la découverte reste au catalogue. Garder la réserve accessible. Tester le parcours sur mobile.

## 18 décembre — économie, sprint 02 (lot E)

Appliqué, conforme au barème validé ou réversible :
- Stand de base à 4 places, plafond de 20 places bonus de série compris (`Collection.StandBase`, `Collection.StandMax`).
- Pied-de-biche rééquilibré : 1 objet par pièce scellée et par coffre, 2 tirages au lieu de 3 (`Config/Tools.luau`). Gain simulé au toit en solo ramené de ×3,6 à ×2,2.

En attente d'arbitrage de Cyrille (proposition, non appliquée) :
- Le barème de revenu validé (0,5 à 75 cr/min, soit `IncomeScale` = 1) rembourse un objet exposé en 40 minutes avec les prix actuels ; le stand dépasse alors le jeu actif vers la 15e partie, contre la règle « jouer rapporte bien plus qu'attendre ». Le coefficient 0,3 est donc gardé pour l'instant.
- Option simulée : appliquer le barème validé avec des prix de vente ×3, des coûts d'amélioration ×4 et 450 cr de butin garanti. Détail et chiffres dans `docs/ECONOMIE-SPRINT02.md` ; outil `tools/economy-sim/sim.ps1`.
