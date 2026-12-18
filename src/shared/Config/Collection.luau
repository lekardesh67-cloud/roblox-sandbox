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

-- Stand : emplacements de base ; les agrandissements (6, 9, 12, 16 puis 20) sont vendus
-- au Comptoir : amélioration « stand » de Config.Upgrades (champ steps).
Collection.StandBase = 4 -- barème validé le 18 : 4 à 20 places
Collection.StandMax = 20 -- plafond, bonus de série compris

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
	suite = { text = "+1 emplacement de stand", standSlots = 1 },
	lost = { text = "+1 place dans le sac", bagSlots = 1 },
	trends = { text = "Cosmétique exclusif : la casquette à hélice", cosmetic = "propeller_cap" },
	treasures = { text = "Titre « Gardien du Trésor » et enseigne dorée", title = "Gardien du Trésor", goldenSign = true },
}

return Collection
