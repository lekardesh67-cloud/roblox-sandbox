--!strict
-- Collection du port : variantes découvertes au nettoyage, réserve, stand qui rapporte,
-- bonus de série. Toutes les valeurs d'équilibrage sont ici (aucune dans le code).

local Collection = {}

-- Variantes, tirées à la sortie de l'hôtel et révélées au nettoyage.
-- chance = probabilité (1 sur N) ; value = multiplicateur de la valeur de vente ;
-- income = multiplicateur du revenu du stand.
Collection.Variants = {
	{ id = "normal", label = "Normale", chance = 1, value = 1, income = 1 },
	{ id = "gold", label = "Dorée", chance = 1 / 50, value = 5, income = 5, color = Color3.fromRGB(255, 205, 70) },
	{ id = "rainbow", label = "Arc-en-ciel", chance = 1 / 500, value = 25, income = 25 },
}

function Collection.variant(id: string): any
	for _, v in Collection.Variants do
		if v.id == id then
			return v
		end
	end
	return Collection.Variants[1]
end

-- Réserve : objets gardés sans être exposés
Collection.ReserveSize = 20

-- Révélation au nettoyage (sprint 02) : suspense proportionnel à la rareté (secondes),
-- pour ne pas ralentir les objets ordinaires et garder l'exceptionnel exceptionnel.
Collection.Reveal = {
	Suspense = { Common = 0.25, Uncommon = 0.35, Rare = 0.6, Epic = 0.8, Legendary = 1.0, Mythic = 1.4 },
	-- Raretés traitées par le nettoyage rapide (les nouveautés et variantes gardent leur révélation)
	Quick = { Common = true, Uncommon = true },
	QuickMin = 2, -- bouton « nettoyage rapide » à partir de ce nombre d'objets ordinaires
}

-- Stand : emplacements du premier niveau de propriété et plafond (voir Collection.Property)
Collection.StandBase = 4 -- barème validé le 18 : 4 à 20 places
Collection.StandMax = 20

-- Revenu par minute d'un objet exposé, selon sa rareté (valeurs du brief), puis multiplié
-- par la variante et par IncomeScale.
Collection.Income = { Common = 0.5, Uncommon = 1.5, Rare = 4, Epic = 10, Legendary = 25, Mythic = 75 }
-- Équilibre : une partie doit toujours rapporter bien plus par minute que le stand.
-- Mesure (voir le rapport de la partie 2) : avec le barème brut, un stand de 12 objets
-- rares et épiques rapporte presque autant qu'une partie au 3e-4e étage, et un stand plein
-- de légendaires dépasse une partie complète. Avec 0,3, le stand reste autour d'un tiers.
Collection.IncomeScale = 0.3
-- Hors connexion : une part du revenu, plafonnée en durée
Collection.OfflineShare = 0.5
Collection.OfflineCapHours = 3

-- Bonus de série complète (les 4 objets trouvés, quelle que soit la variante)
Collection.SeriesBonus = {
	minibar = { text = "+10 % de revenus du stand", incomeMult = 1.1 },
	-- Sprint 03A.1 : remplace l'ancien « +1 emplacement », incompatible avec les capacités
	-- 4/8/12/16/20 des niveaux de propriété (proposition, à valider par Cyrille)
	suite = { text = "Coffre de la suite : la caisse du stand se remplit 6 h hors connexion (au lieu de 3 h)", offlineHours = 6 },
	lost = { text = "+1 place dans le sac", bagSlots = 1 },
	trends = { text = "Cosmétique exclusif : la casquette à hélice", cosmetic = "propeller_cap" },
	treasures = { text = "Titre « Gardien du Trésor » et enseigne dorée", title = "Gardien du Trésor", goldenSign = true },
}

-- Prestige du collectionneur (sprint 02), visible de tous au port : découvertes + variantes
-- dorées et arc-en-ciel + séries complètes + 👍 reçus (toutes sessions). Depuis le sprint
-- 03A.1, il débloque les niveaux de propriété (Collection.Property) sans changer le décor seul.
Collection.Prestige = {
	Discovery = 1, -- par objet découvert au catalogue
	Variant = 2, -- par variante dorée ou arc-en-ciel découverte
	Series = 5, -- par série complète
	LikesPer = 3, -- 1 point tous les 3 👍 reçus...
	LikesMax = 10, -- ...plafonné : la popularité aide, la collection décide
}

-- Propriété (sprint 03A.1, décision de Cyrille) : progression unique, esthétique ET capacité.
-- Le prestige débloque le niveau suivant, les crédits financent sa construction, et le joueur
-- la déclenche lui-même au panneau d'amélioration devant sa propriété. Achat permanent.
-- Tarifs : premier équilibrage, à tester. perk = ce que le joueur voit changer.
Collection.Property = {
	{ name = "Table de récupération", slots = 4, prestige = 0, cost = 0, perk = "Une table et ta première vitrine" },
	{ name = "Stand de marché", slots = 8, prestige = 5, cost = 500, perk = "Auvent rayé, guirlande et plantes" },
	{ name = "Boutique de collection", slots = 12, prestige = 12, cost = 3000, perk = "Murs à clins, volets et lanternes" },
	{ name = "Galerie", slots = 16, prestige = 22, cost = 10000, perk = "Portique Art déco et projecteurs" },
	{ name = "Musée des trésors", slots = 20, prestige = 35, cost = 25000, perk = "Soleil Art déco, oriflammes et tapis rouge" },
}

function Collection.property(level: number): { name: string, slots: number, prestige: number, cost: number, perk: string }
	return Collection.Property[math.clamp(math.floor(level), 1, #Collection.Property)]
end

-- Ancien barème (avant le sprint 03A.1) : places achetées au Comptoir (amélioration « stand »,
-- niveaux 1 à 5) et palier de décor gagné automatiquement au prestige. Sert uniquement à la
-- migration des profils (Profile.luau) : on ne perd jamais ni capacité ni décor.
Collection.LegacyStandSteps = { 6, 9, 12, 16, 20 }
Collection.LegacyTierScores = { 0, 5, 12, 22, 35 }

-- Score de prestige d'une collection (catalogue, séries complètes, 👍 reçus)
function Collection.prestige(catalog: { [string]: string }, seriesDone: number, likes: number): number
	local p = Collection.Prestige
	local score = 0
	for _, found in catalog do
		if found ~= "" then
			score += p.Discovery
			if string.find(found, "g", 1, true) then
				score += p.Variant
			end
			if string.find(found, "r", 1, true) then
				score += p.Variant
			end
		end
	end
	return score + seriesDone * p.Series + math.min(math.floor(likes / p.LikesPer), p.LikesMax)
end

-- Niveau de propriété qu'avait un profil sous l'ancien barème : places achetées (et l'ancien
-- bonus de série +1), arrondies au niveau supérieur, ou décor déjà gagné au prestige, le plus
-- haut des deux. Personne ne perd de place ni de décor ; les places en trop sont offertes.
function Collection.migratedLevel(legacyStandUpg: number, suiteDone: boolean, prestige: number): number
	local lvl = math.clamp(math.floor(legacyStandUpg), 0, #Collection.LegacyStandSteps)
	local slots = if lvl > 0 then Collection.LegacyStandSteps[lvl] else Collection.StandBase
	if suiteDone then
		slots += 1
	end
	slots = math.min(slots, Collection.StandMax)
	local bySlots = math.ceil(slots / 4)
	local byDecor = 1
	for i, score in Collection.LegacyTierScores do
		if prestige >= score then
			byDecor = i
		end
	end
	return math.clamp(math.max(bySlots, byDecor), 1, #Collection.Property)
end

return Collection
