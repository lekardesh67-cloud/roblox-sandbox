--!strict
-- Outils de test du port (sprint 03A.1), pour Cyrille : Studio UNIQUEMENT.
-- Hors Studio (jeu publié), rien n'est créé : ni zone, ni menu, ni remote (voir DevTools.luau).
-- Enabled = false pour tester le port sans la zone (elle est optionnelle).

local DevTools = {}

DevTools.Enabled = true

-- Zone de test : petit carré au bord de la promenade sud, près de l'apparition (hauteur du
-- sol trouvée au lancement). Repérable : dalle rayée, panneau « ZONE DE TEST · STUDIO ».
DevTools.ZoneCenter = Vector3.new(98, 0, -244)

-- Les trois trouvailles à ramasser (id, variante, valeur de base, nom affiché)
DevTools.Items = {
	{ id = "mini_bottle", v = "normal", b = 25, name = "Mignonnette" },
	{ id = "watch", v = "gold", b = 75, name = "Montre dorée" },
	{ id = "caviar", v = "normal", b = 160, name = "Caviar" },
}

-- Boutons du menu (F6) : montants autorisés côté serveur, rien d'autre n'est accepté
DevTools.Credits = { 500, 5000, 50000 }
DevTools.Prestige = { 5, 10 }

-- Touche du menu (Studio : F6 n'est pas un raccourci du mode Play)
DevTools.Key = Enum.KeyCode.F6

return DevTools
