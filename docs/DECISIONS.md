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

## 18 décembre — sprint 03A, refonte du hub

Validé par Cyrille (brief du sprint 03A) :
- Le port devient le « Village tropical de Récup & Fils » : low poly premium, Caraïbes avec touches Art déco années 1920. Palette #32C9C4, #1689B8, #F5DEB3, #FFF4DC, #FF853D, #F47768, #49A66B, #A96C42, #D9AA52.
- Le palace Art déco inquiétant, dans une brume violette, reste visible au large. L'éclairage du port reste séparé de celui de l'expédition.
- Environ 20 joueurs et 20 propriétés en 4 quartiers. Mer, palace et navettes au Nord, place à rose des vents au centre, apparition au Sud. Ligne de vue apparition → navettes → palace, moins de 10 s de marche jusqu'aux navettes. Retour d'expédition près du nettoyage.
- Propriétés : 5 paliers de prestige gardés, jusqu'à 20 objets exposés par propriété.
- Hors périmètre : coffres à minuterie, nouvelle économie, intérieur de l'hôtel, comportement du Groom, refonte complète de l'interface, monétisation.

Proposé par Claude, appliqué mais **à valider** (cotes dans `tools/hub/Layout.luau`) :
- Terre ferme de 224 × 130 studs, plages comprises 296 × 166 ; promenade de 24 studs, rues de 12, place de 40 × 40, propriétés de 16 × 24 sur deux rangées par quartier.
- Ordre d'attribution des propriétés : la plus en vue depuis la place d'abord, puis en s'éloignant en alternant Ouest / Est.
- Paliers en calques cumulatifs : 2 auvent rayé et guirlande, 3 boutique en bois à volets, 4 façade Art déco et projecteurs, 5 soleil doré, étoile et tapis rouge. Les meubles d'exposition n'apparaissent qu'une fois débloqués.
- Décor réservé au port (couronne du palace, brume, fond marin Nord) masqué côté client en expédition. Bouées et palmiers animés côté client.
- Budget d'ombres : pas d'ombre pour les pièces de moins de 40 studs³ ni pour la végétation des plages. Les objets exposés et les petits ornements des paliers sont aussi sans ombre.
- Atelier de chaque propriété présent mais fermé (« ATELIER · BIENTÔT »), réservé pour plus tard.

## 18 décembre — sprint 03A.1, corrections du hub et progression des propriétés

Validé par Cyrille (brief du sprint 03A.1) :
- Un seul système pour l'apparence et la capacité : le prestige débloque, les crédits paient, le joueur déclenche la construction au panneau devant sa propriété. Plus de transformation automatique, plus de condition de niveau de compte. Niveau définitif, jamais perdu.
- Niveaux (`Config/Collection.Property`) : 1 Table de récupération, 4 places, gratuite ; 2 Stand de marché, 8 places, prestige 5, 500 cr ; 3 Boutique de collection, 12 places, prestige 12, 3 000 cr ; 4 Galerie, 16 places, prestige 22, 10 000 cr ; 5 Musée des trésors, 20 places, prestige 35, 25 000 cr.
- Formule de prestige inchangée (+1 découverte, +2 or, +2 arc-en-ciel, +5 série, +1 par 3 « j'aime » avec le plafond existant).
- L'amélioration du stand quitte la boutique générale ; l'équipement du joueur y reste.
- Pas d'ouverture automatique du nettoyage au retour : message « N trouvailles à nettoyer ! » et repère jusqu'au bac ; la fenêtre ne s'ouvre qu'au bac. Le bouton de nettoyage à distance du catalogue devient « 📍 BAC (N) », qui guide jusqu'au bac.
- Boutons Collection, Stand et Boutique toujours présents au port, masqués seulement en expédition ou derrière une fenêtre qui les couvrirait. Comportement « premier voyage » retiré.
- Outils de test réservés à Studio, impossibles en production, sur des données de test temporaires.

Proposé par Claude, appliqué mais **à valider** :
- Ancien bonus de la série « suite » (+1 place) remplacé par : « la caisse du stand se remplit 6 h hors connexion au lieu de 3 h » (`SeriesBonus.suite.offlineHours`).
- Migration des profils sans niveau : on garde le plus favorable entre la capacité achetée (anciennes places, bonus de série compris, arrondi au niveau supérieur) et le palier de décor déjà atteint au prestige. Personne ne perd de place ni d'objet exposé. Journal `[Profile] migration`.
- Panneau des travaux à côté de l'entrée de chaque propriété, côté rue, tourné vers le passant.
- Repère « EMBARQUE » plus petit et masqué quand le joueur gère sa propriété (près de son stand ou d'une fenêtre ouverte).
- Zone de test au Sud-Est de la terrasse d'arrivée (x = 98, z = −244) ; menu sur F6 (aucun raccourci du jeu ne l'utilise ; vérifié en Play : Studio ne l'intercepte pas). Le profil de test est en mémoire seule : la vraie sauvegarde est écrite une dernière fois au passage en test, puis plus du tout.
- Palace : l'hôtel jouable n'est pas déplacé. Au port, chaque client le masque (ainsi que la façade du lieu du port) et montre à la place un palace Art déco plus grand, trois fois plus loin (façade Sud à z = 300 au lieu de 0), à gradins et ailes en retrait, pied noyé dans une brume prune sombre, sous un nuage d'orage localisé avec éclairs et tonnerre de temps en temps.
- Cloche du port déplacée sur un îlot de pieux dans l'eau, juste à l'Est de l'arche (x = 81, z = −122,6) : visible en remontant la promenade, sonnable depuis le garde-corps.
- Piliers de l'arche sortis du quai (dans l'eau, de part et d'autre du ponton) pour libérer la circulation le long de l'eau.
- Panneau directionnel : « Rue des Coquillages » et « Rue des Perles » gardées, chacune avec les numéros de ses stands (ceux peints sur chaque propriété).
- Anti-scintillement : jamais deux faces de pièces différentes dans le même plan ; sols étagés d'au moins 4 centièmes de stud (6 pour la rose des vents).
- « Récupérer la caisse » passe sur la touche R (manette : Y) et s'affiche toujours : posée sur le comptoir à côté de « Gérer mon stand » (E), elle était souvent masquée par cette invite voisine et ne se déclenchait pas. R ne sert en expédition qu'à la fusée, jamais au port.
- Grand libellé « ⬇ TON STAND ⬇ » masqué quand on est devant sa propriété (il cachait les objets exposés) ; le contour doré reste.
- Panneau des travaux avancé au bord de la rue (−12,7 au lieu de −10,8 dans le repère de la propriété) : aux niveaux 2 à 5, les pots et les urnes de l'entrée le masquaient.

## 18 décembre — sprint 03B, refonte architecturale du Grand Hôtel Marée

Validé par Cyrille (brief du sprint 03B) :
- Palace Art déco des années 1920, low poly soigné ; cinq étages et le toit repensés pour qu'on sache toujours où est l'escalier.
- Bâtiment environ 70 % écrit, 30 % généré, reproductible par graine ; validateur sur au moins 100 graines.
- Un commit local par lot validé, sans publication, sans push, sans dépense. Hors périmètre : IA du Groom, interface, monétisation, économie, hub.

Proposé par Claude, appliqué mais **à valider** :
- Plans écrits par étage (`docs/sprint03b/ARCHITECTURE.md`) : 1 Grand Hall, 2 Mezzanine, 3 Piscine et spa, 4 Restaurant et cuisines, 5 Suites présidentielles, 6 Toit.
- Objectifs : clé sur le comptoir de la réception (1er), fusible pour le tableau du local technique (3e), batterie de la radio dans les suites (5e). Pas de verrou aux 2e et 4e.
- Escalier d'honneur au centre du hall (1er → 2e), puis escaliers de service alternés.
- Portes simples de 6 studs (5 avant), portes doubles de 12 pour les grandes salles.
- Passerelle Sud de la mezzanine profonde de 8 studs.
- Salle de bal du 5e ouverte sur le ciel : trémie de 24 × 20 dans la dalle du toit, sous une verrière plate visible depuis le toit (lot D).
- Bureau secret (environ une partie sur trois) derrière une bibliothèque qui pivote ; elle ne s'ouvre que depuis la suite royale (lot D).
- La batterie de la radio peut tomber dans une suite, la salle de bal ou les coffres du 5e ; l'indice nomme l'endroit (lot D).
- Pas de portes battantes aux cuisines : les deux portes de service restent ouvertes (lot D).
- Toit écrit : verrière, châteaux d'eau à l'angle Sud-Est, climatiseurs bas, blocs de secours, panneau « radio / hélistation » ; rien de haut entre l'escalier et l'hélistation (lot D).
- La chambre barricadée reste une chambre d'hôtel : elle tombe donc toujours au 2e, sur l'un de 11 emplacements (lot E).
- Contrôle qualité de l'hôtel : `HotelLayout.validate` (150 plans) et `HotelAudit` (100 hôtels construits) avant chaque livraison touchant l'hôtel ; procédure dans `docs/sprint03b/PROCEDURES.md` (lot E).

## 18 décembre — sprint 04, le Groom

Validé par Cyrille (brief du sprint 04) :
- Rendre le Groom iconique : modèle proche de la référence, animations et personnalité, identité sonore, première
  apparition mise en scène et vérifiée, présence dynamique, progression par étage, mesures.
- Un seul Groom physique partagé par tous les joueurs ; repositionnement invisible uniquement.
- Aucun danger au 1er étage. Après une capture, le joueur doit vraiment pouvoir fuir ; l'objet perdu est récupérable,
  et revenir le chercher est un nouveau risque. Pas de boucle de capture.
- Non gore, pour les 10-15 ans. Ressources autorisées uniquement. Un commit local par lot, sans push, sans publication,
  sans dépense. Production directe sans attendre la validation de l'audit (message du 18 au soir).

Proposé par Claude, appliqué mais **à valider** (détails : `docs/sprint04/README.md`) :
- Modèle fait main (`tools/groom/BuildGroom.luau`, 203 pièces) plutôt que l'avatar généré par IA (gardé pour comparer).
- Sons : sonnette de réception (signature, double coup à la détection), pas mouillés, inspiration, froissement, nappe de
  poursuite APM ; étouffement derrière les murs et entre étages. À vérifier à l'oreille.
- Première apparition : coupure de courant d'une demi-seconde, il est là au bout du regard et fixe le joueur ;
  « remarqué » = visible 0,45 s et passé près du centre de l'écran ; 2 essais au 1er, puis une version douce au 2e.
- Silences maximaux par étage : 80-110 s au 1er, 30-45 s au 2e, 26-38 s au 3e, 22-32 s au 4e, 18-28 s au 5e ; part des
  apparitions 45 % au 2e, 50 %, 55 %, 60 % au 5e ; le reste en présence sonore.
- Capture : l'objet tombe au sol (récupérable) au lieu d'être gardé ; le Groom le garde 6 à 9 s ; victime épargnée 12 s,
  pas de nouvelle capture du même joueur avant 25 s, sauf s'il revient près de l'objet pendant la garde.
- Toit refuge : le Groom n'y poursuit personne.
- Mesures par joueur (présent, visible en théorie, à l'écran, remarqué ; vues, sons, plus long silence, poursuites,
  captures, quasi-captures) envoyées en télémétrie en fin de partie (`Groom_Bilan`, `Groom_Premiere_Vue`).

## 19 décembre — sprint 05, prototype jouable

Validé par Cyrille (brief du sprint 05) :
- Première personne stable imposée uniquement en expédition ; troisième personne au port, y compris après une mort ou
  une réapparition ; souris libre dans les menus ; pas de secousses gênantes.
- HUD Art déco épuré, PC et mobile : petit réticule, cible à portée surlignée, bouton contextuel au pouce droit à
  emplacement fixe (icône, maintien), caché hors cible ; clavier et validations serveur conservés, sans doublon ni
  conflit avec la caméra ou le saut. Sac et valeur discrets, un objectif bref en haut, repère de zone dans l'hôtel,
  repères précis vers la navette et le nettoyage au retour, vendre / exposer expliqués.
- Première entrée sans attente ajoutée : texte de transition, radio sous-titrée, première trouvaille puis clé selon
  l'état réel, apparition du Groom du sprint 04 réutilisée avec rappel de la cloche si elle est manquée, sans rien
  bloquer ; textes raccourcis aux runs suivantes. Économie, difficulté et matchmaking inchangés.
- Pas de push, de publication, de dépense ; un commit local par lot.

Proposé par Claude, appliqué mais **à valider** (détails : `docs/sprint05/README.md`) :
- Première personne sans bouton pour revenir en troisième personne dans l'hôtel.
- Style Art déco (Josefin Sans, or, ivoire, encre) dans l'hôtel seulement ; le port garde le style simulateur.
- ProximityPrompt toujours seule source d'interaction ; dessinées par notre interface (style Custom) dans l'hôtel,
  dessin natif de Roblox au port.
- Repère de zone de l'objet d'objectif (« CLÉ · RÉCEPTION », centre de la zone) à la place du repère précis qui
  apparaissait après 45 s ; dès le début à la 1re run, après 45 s sur l'étage ensuite.
- Radio affichée dans la bulle du coach (lagon, texte qui s'écrit, grésillement), sans voix enregistrée.
- Vendre / exposer expliqués pendant les 3 premières parties.
- Attribut `DevTouch` (Studio seulement) pour simuler la disposition tactile.
