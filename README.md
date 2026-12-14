# Roblox Sandbox

Projet bac à sable du studio : le code Luau vit dans Git et est synchronisé vers Roblox Studio par **Rojo**. Le reste du jeu (carte, modèles, interfaces) est construit directement dans Studio, à la main ou via le **MCP Roblox Studio**.

## Outils

| Outil | Version | Rôle |
|---|---|---|
| Rokit | 1.2.0 | Gestionnaire d'outils (installe la bonne version de Rojo par projet) |
| Rojo (CLI) | 7.7.1 | Synchronise `src/` vers Studio (épinglé dans `rokit.toml`) |
| Plugin Rojo (Studio) | 7.7.1 | Doit avoir la même version que la CLI |
| MCP Roblox Studio | — | Permet à l'IA de lire et modifier la place ouverte dans Studio |
| Git + GitHub | — | Versionnement du code (`lekardesh67-cloud/roblox-sandbox`) |

Rokit est installé dans `%USERPROFILE%\.rokit\bin`, qui doit être dans le PATH utilisateur (type `REG_EXPAND_SZ`). Après une modification du PATH, rouvrir le terminal, voire se déconnecter de Windows.

## Installation sur une nouvelle machine

```powershell
rokit install        # installe Rojo 7.7.1 d'après rokit.toml
rojo --version       # doit afficher Rojo 7.7.1
```

Puis installer le plugin Rojo 7.7.1 dans Studio (`rojo plugin install`).

## Structure

```
default.project.json   # carte fichiers -> instances Roblox
rokit.toml             # versions des outils
src/
  server/  -> ServerScriptService.Server            (Script, init.server.luau)
  client/  -> StarterPlayer.StarterPlayerScripts.Client (LocalScript, init.client.luau)
  shared/  -> ReplicatedStorage.Shared              (Folder de ModuleScripts)
```

Conventions de nommage Rojo : `*.server.luau` = Script, `*.client.luau` = LocalScript, `*.luau` = ModuleScript, `init.*.luau` = le dossier devient ce script.

## Travailler au quotidien

1. Dans le dossier du projet : `rojo serve` (port 34872).
2. Dans Studio : plugin Rojo → **Connect**, vérifier la liste des changements, puis **Accept**.
3. Modifier les fichiers dans `src/` : Studio se met à jour automatiquement.
4. Arrêter : **Disconnect** dans Studio, puis Ctrl+C dans le terminal.

## Règles de cohabitation Rojo / Studio / MCP (important)

Rojo ne synchronise que **dans un sens : fichiers → Studio**. Il ne gère que trois zones :

- `ServerScriptService.Server`
- `StarterPlayer.StarterPlayerScripts.Client`
- `ReplicatedStorage.Shared`

Comportement vérifié par test le 14/12/2026 :

| Action | Résultat |
|---|---|
| Objet créé dans Studio/MCP **hors** de ces 3 zones (Workspace, autre dossier de ReplicatedStorage, autre script de ServerScriptService…) | Conservé ✅ |
| Objet créé dans Studio/MCP **dans** une de ces 3 zones | Supprimé à la reconnexion de Rojo ❌ |
| Script géré par Rojo modifié dans Studio/MCP | Écrasé dès que le fichier change ❌ |

Précautions :

1. **Le code des 3 zones se modifie uniquement dans les fichiers `src/`**, jamais dans Studio ni via MCP.
2. **Tout ce qui est construit dans Studio va hors des 3 zones** (ex. `Workspace`, `StarterGui`, `ReplicatedStorage.Assets`, `ServerStorage`).
3. `default.project.json` ne définit **aucune propriété** de service ni d'objet de la carte, et chaque service porte `$ignoreUnknownInstances: true` : Rojo ne touche pas à ce qu'il ne connaît pas. Ne pas ajouter `$properties` sur Workspace, Lighting, etc. sans en mesurer l'effet.
4. **Toujours lire la fenêtre de confirmation Rojo avant « Accept »** : si elle annonce une suppression inattendue, cliquer sur **Abort**.
5. Ne pas activer la synchro bidirectionnelle expérimentale (« Two-Way Sync ») du plugin.
6. Les fichiers de place (`.rbxl`, `.rbxlx`) ne sont pas versionnés : la place est sauvegardée par Studio (fichier local ou cloud). Ne jamais lancer `rojo build -o` vers le fichier de la vraie place.
7. Sauvegarder la place dans Studio avant toute grosse modification de `default.project.json`.
8. **Arrêter `rojo serve` (Disconnect + Ctrl+C) avant tout `git switch`, `git checkout`, `git merge` ou `git pull`.** Si les fichiers du projet disparaissent pendant un changement de branche, Rojo 7.7.1 plante (« cannot destroy the root instance of a WeakDom »). Relancer ensuite `rojo serve` et se reconnecter.

Le MCP Roblox Studio et Rojo passent par des canaux séparés (Rojo : HTTP sur `localhost:34872` ; MCP : son propre connecteur Studio) et fonctionnent en même temps sans conflit.

## Git

- Branche principale : `main`. Travailler sur des branches (`setup/...`, `feature/...`) puis fusionner.
- `.gitignore` exclut les fichiers de place, les verrous Studio et `sourcemap.json`.
- `.gitattributes` force les fins de ligne LF pour `.luau`, `.json`, `.toml`, `.md`.
