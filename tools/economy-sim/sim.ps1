<#
  Simulation économique d'Escape With the Loot (lot E, sprint 02). Lecture seule du jeu.

  Lancement, depuis la racine du dépôt :
      powershell -ExecutionPolicy Bypass -File tools/economy-sim/sim.ps1
  Options : -Samples 600 (tirages de butin par cas), -Players 120 (joueurs simulés),
            -Runs 60 (parties par joueur), -Seed 42 (résultats reproductibles).
  Sortie : console et tools/economy-sim/resultats.md (écrasé à chaque lancement).

  Python et Node ne sont pas installés sur le poste : le script utilise Windows PowerShell 5.1.

  Les valeurs du jeu sont LUES dans src/shared/Config/*.luau (analyse simple par expressions
  régulières : Items, Floors, Collection, Upgrades, Progression, Tuning, Tools). Rien n'est
  recopié en dur, sauf :
    - le bloc $H : HYPOTHÈSES de comportement des joueurs (aucune mesure réelle) ;
    - le bloc $Configs : configurations comparées (ACTUELLE = valeurs lues ; les autres
      remplacent StandBase et IncomeScale, et pour PROPOSÉE des multiplicateurs de valeurs
      et de coûts ainsi que les tirages des pièces scellées et coffres).
  Règles de code reproduites (et non lues) : tirage de rareté et garantie (server/Loot.luau),
  coffres et pièces scellées (server/Vaults.luau), XP (Progression.runXp), revenu du stand et
  hors ligne (server/Collection.luau), doublons vendus automatiquement.
#>
param([int]$Samples = 600, [int]$Players = 120, [int]$Runs = 60, [int]$Seed = 42)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$CfgDir = Join-Path $Root 'src\shared\Config'
$Watch = [Diagnostics.Stopwatch]::StartNew()

###########################################################################
# Lecture des fichiers .luau
###########################################################################

function Read-Luau([string]$name) {
	$t = [IO.File]::ReadAllText((Join-Path $CfgDir "$name.luau"), [Text.Encoding]::UTF8)
	return [regex]::Replace($t, '--[^\r\n]*', '') # commentaires retirés
}

# Corps d'une table : du « = { » qui suit l'en-tête jusqu'à l'accolade fermante
function Get-Block([string]$text, [string]$header) {
	$i = $text.IndexOf($header)
	if ($i -lt 0) { throw "Bloc introuvable : $header" }
	$j = $text.IndexOf('= {', $i)
	if ($j -lt 0) { throw "Table introuvable : $header" }
	$j += 2
	$depth = 0
	for ($k = $j; $k -lt $text.Length; $k++) {
		$ch = $text[$k]
		if ($ch -eq '{') { $depth++ }
		elseif ($ch -eq '}') { $depth--; if ($depth -eq 0) { return $text.Substring($j, $k - $j + 1) } }
	}
	throw "Table non fermée : $header"
}

function Get-Num([string]$text, [string]$key) {
	$m = [regex]::Match($text, '(?<![\w.])' + [regex]::Escape($key) + '\s*=\s*(-?[0-9.]+)')
	if (-not $m.Success) { throw "Valeur introuvable : $key" }
	return [double]$m.Groups[1].Value
}

function Get-List([string]$text, [string]$key) {
	$m = [regex]::Match($text, '(?<![\w.])' + [regex]::Escape($key) + '\s*=\s*\{([^{}]*)\}')
	if (-not $m.Success) { return $null }
	$out = New-Object 'System.Collections.Generic.List[double]'
	foreach ($p in $m.Groups[1].Value.Split(',')) { $s = $p.Trim(); if ($s) { $out.Add([double]$s) } }
	return , $out.ToArray()
}

function Get-Map([string]$body) {
	$h = @{}
	foreach ($m in [regex]::Matches($body, '(\w+)\s*=\s*(-?[0-9.]+)')) { $h[$m.Groups[1].Value] = [double]$m.Groups[2].Value }
	return $h
}

# --- Items
$itemsTxt = Read-Luau 'Items'
$Order = @([regex]::Matches((Get-Block $itemsTxt 'Items.Order = {'), '"(\w+)"') | ForEach-Object { $_.Groups[1].Value })
$NR = $Order.Count
$RankOf = @{}; for ($r = 0; $r -lt $NR; $r++) { $RankOf[$Order[$r]] = $r + 1 }
$Items = New-Object System.Collections.ArrayList
foreach ($line in (Get-Block $itemsTxt 'Items.List = {').Split("`n")) {
	if ($line -notmatch 'id\s*=\s*"(\w+)"') { continue }
	$id = $Matches[1]
	$rar = [regex]::Match($line, 'rarity\s*=\s*"(\w+)"').Groups[1].Value
	$ser = [regex]::Match($line, 'series\s*=\s*"(\w+)"')
	$mf = [regex]::Match($line, 'minFloor\s*=\s*(\d+)')
	[void]$Items.Add([pscustomobject]@{
			Id = $id; Rarity = $rar; Rank = $RankOf[$rar]
			Min = [int](Get-Num $line 'minValue'); Max = [int](Get-Num $line 'maxValue')
			Series = $(if ($ser.Success) { $ser.Groups[1].Value } else { '' })
			MinFloor = $(if ($mf.Success) { [int]$mf.Groups[1].Value } else { 1 })
		})
}
$NI = $Items.Count
$ItemMin = New-Object 'int[]' $NI; $ItemMax = New-Object 'int[]' $NI; $ItemRank = New-Object 'int[]' $NI
for ($i = 0; $i -lt $NI; $i++) { $ItemMin[$i] = $Items[$i].Min; $ItemMax[$i] = $Items[$i].Max; $ItemRank[$i] = $Items[$i].Rank }

# --- Floors
$fb = Get-Block (Read-Luau 'Floors') 'local Floors'
$LootCount = @([regex]::Matches($fb, 'lootCount\s*=\s*(\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
$LootExtra = @([regex]::Matches($fb, 'lootPerExtraPlayer\s*=\s*(\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
$WeightMaps = @([regex]::Matches($fb, 'rarityWeights\s*=\s*\{([^}]*)\}') | ForEach-Object { , (Get-Map $_.Groups[1].Value) })
$NF = $LootCount.Count
$MidExit = 0
$exits = [regex]::Matches($fb, 'exit\s*=\s*"(\w+)"')
$floorStarts = [regex]::Matches($fb, 'lootCount\s*=') # repère d'étage : un lootCount par étage
foreach ($e in $exits) {
	if ($e.Groups[1].Value -ne 'mid') { continue }
	$n = 1; foreach ($s in $floorStarts) { if ($s.Index -lt $e.Index) { $n++ } }
	$MidExit = $n
}

# --- Collection
$colTxt = Read-Luau 'Collection'
$Variants = @()
foreach ($line in (Get-Block $colTxt 'Collection.Variants = {').Split("`n")) {
	if ($line -notmatch 'id\s*=\s*"(\w+)"') { continue }
	$vid = $Matches[1]
	$ce = [regex]::Match($line, 'chance\s*=\s*([0-9.\s/]+),').Groups[1].Value.Split('/')
	$chance = if ($ce.Count -eq 2) { [double]$ce[0].Trim() / [double]$ce[1].Trim() } else { [double]$ce[0].Trim() }
	$Variants += [pscustomobject]@{ Id = $vid; Chance = $chance; Value = (Get-Num $line 'value'); Income = (Get-Num $line 'income') }
}
$Income = Get-Map (Get-Block $colTxt 'Collection.Income = {')
$File = @{
	StandBase = Get-Num $colTxt 'Collection.StandBase'
	IncomeScale = Get-Num $colTxt 'Collection.IncomeScale'
	OfflineShare = Get-Num $colTxt 'Collection.OfflineShare'
	OfflineCapHours = Get-Num $colTxt 'Collection.OfflineCapHours'
	ReserveSize = Get-Num $colTxt 'Collection.ReserveSize'
}
$SeriesBonus = @{}
$sbb = Get-Block $colTxt 'Collection.SeriesBonus = {'
foreach ($m in [regex]::Matches($sbb, '(\w+)\s*=\s*\{([^{}]*)\}')) { $SeriesBonus[$m.Groups[1].Value] = Get-Map $m.Groups[2].Value }

# --- Upgrades
$ub = Get-Block (Read-Luau 'Upgrades') 'Upgrades.List = {'
$Upgrades = @()
$ums = [regex]::Matches($ub, 'id\s*=\s*"(\w+)"')
for ($i = 0; $i -lt $ums.Count; $i++) {
	$end = if ($i + 1 -lt $ums.Count) { $ums[$i + 1].Index } else { $ub.Length }
	$seg = $ub.Substring($ums[$i].Index, $end - $ums[$i].Index)
	$Upgrades += [pscustomobject]@{
		Id = $ums[$i].Groups[1].Value; Effect = (Get-Num $seg 'effect')
		Costs = (Get-List $seg 'costs'); Unlock = (Get-List $seg 'unlock'); Steps = (Get-List $seg 'steps')
		Tool = ($seg -match 'tool\s*=\s*true')
	}
}
$UpgById = @{}; foreach ($u in $Upgrades) { $UpgById[$u.Id] = $u }

# --- Progression
$progTxt = Read-Luau 'Progression'
$Xp = Get-Map (Get-Block $progTxt 'Progression.Xp = {')
$Curve = Get-Map (Get-Block $progTxt 'Progression.Curve = {')

# --- Tuning
$tun = Read-Luau 'Tuning'
$PartySpf = @([regex]::Matches((Get-Block $tun 'Tuning.Party = {'), 'SecondsPerFloor\s*=\s*([0-9.]+)') | ForEach-Object { [double]$_.Groups[1].Value })
$waterB = Get-Block $tun 'Tuning.Water = {'
$PrepTime = Get-Num $waterB 'PrepTime'; $Pace = Get-List $waterB 'FloorPace'
$BagBase = [int](Get-Num (Get-Block $tun 'Tuning.Bag = {') 'BaseCapacity')
$lootB = Get-Block $tun 'Tuning.Loot = {'
$GuarValue = Get-Num $lootB 'GuaranteedValuePerPlayer'; $GuarCount = [int](Get-Num $lootB 'GuaranteedCount')
$extB = Get-Block $tun 'Tuning.Extraction = {'
$RoofWait = Get-Num $extB 'RoofWaitTime'; $RoofOpen = Get-Num $extB 'RoofOpenTime'; $MidHold = Get-Num $extB 'MidHoldTime'
$easeB = Get-Block $tun 'Tuning.Ease = {'
$NoviceRuns = [int](Get-Num $easeB 'NoviceRuns'); $NoviceWater = Get-Num $easeB 'NoviceWater'
$PortCountdown = Get-Num (Get-Block $tun 'Tuning.Port = {') 'Countdown'
$EndScreen = Get-Num (Get-Block $tun 'Tuning.Lobby = {') 'EndScreenDelay'

# --- Tools (pièces scellées et coffres, ouverts au pied-de-biche)
$toolsTxt = Read-Luau 'Tools'
$sealB = Get-Block $toolsTxt 'Tools.Sealed = {'; $chestB = Get-Block $toolsTxt 'Tools.Chests = {'
$Sealed = @{ PerFloor = (Get-List $sealB 'PerFloor'); Items = [int](Get-Num $sealB 'ItemsInside'); Rolls = [int](Get-Num $sealB 'Rolls'); Bonus = [int](Get-Num $sealB 'RankBonus'); MaxRank = [int](Get-Num $sealB 'MaxRank') }
$Chests = @{ Extra = (Get-List $chestB 'ExtraPerFloor'); Items = [int](Get-Num $chestB 'Items'); Rolls = [int](Get-Num $chestB 'Rolls'); Bonus = [int](Get-Num $chestB 'RankBonus'); MythicFrom = [int](Get-Num $chestB 'MythicFromFloor'); MaxBelow = [int](Get-Num $chestB 'MaxRankBelow') }

###########################################################################
# HYPOTHÈSES (comportement des joueurs : aucune n'est une mesure réelle)
###########################################################################

$H = @{
	Found = @{ 1 = 0.60; 4 = 0.80 }      # part du butin d'étage (et des coffres) trouvée par l'équipe
	GuaranteedFound = 0.95               # part du butin garanti trouvée
	DeadEndShare = 0.25                  # part des emplacements en cul-de-sac (meilleur de 2 tirages)
	Exit3Share = 0.85                    # sortie au 3e quand l'eau a fait 85 % du chemin jusqu'au sol du 3e
	RoofShare = 0.95                     # appel radio quand l'eau a fait 95 % du chemin jusqu'au sol du 5e
	LoadSec = 30                         # deux téléportations (port -> hôtel -> port)
	PortSec = 45                         # nettoyage, décisions, marche jusqu'à la navette
	Touched = @{ 3 = 7; 6 = 10 }         # objets ramassés comptés pour l'XP (butin, clés, survie)
	Hazard = @{                          # par partie et par joueur
		3 = @{ Fail = 0.05; Grab = 0.20 }  # sortie au 3e : mort rare (étages 1-2 protégés)
		6 = @{ Fail = 0.20; Grab = 0.35 }  # toit : noyade, capture ou hélicoptère raté
	}
	RoofFromRun = 4                      # politique : 3 premières parties au 3e, puis le toit
	BuyOrder = @('glowsticks', 'detector', 'crowbar', 'lamp', 'rope', 'bag', 'stand', 'oxygen', 'sprint', 'fins', 'lure')
}
$OverheadSec = $PortCountdown + $EndScreen + $H.LoadSec + $H.PortSec

# Configurations comparées. Le reste est lu dans les fichiers.
#   StandBase, Scale (IncomeScale) : Config/Collection.luau
#   ValueScale : multiplie toutes les valeurs de vente (Items minValue/maxValue, garantie
#                Tuning.Loot.GuaranteedValuePerPlayer) ; 1 = fichiers actuels
#   CostScale : multiplie tous les coûts (Upgrades costs) ; 1 = fichiers actuels
#   SealedRolls, ChestRolls, SealedItems, ChestItems : Config/Tools.luau
#                (Sealed.Rolls, Chests.Rolls, Sealed.ItemsInside, Chests.Items)
$Configs = @(
	@{ Name = 'ACTUELLE'; StandBase = $File.StandBase; Scale = $File.IncomeScale; ValueScale = 1; CostScale = 1; SealedRolls = $Sealed.Rolls; ChestRolls = $Chests.Rolls; SealedItems = $Sealed.Items; ChestItems = $Chests.Items }
	@{ Name = 'DÉCIDÉE'; StandBase = 4; Scale = 1.0; ValueScale = 1; CostScale = 1; SealedRolls = $Sealed.Rolls; ChestRolls = $Chests.Rolls; SealedItems = $Sealed.Items; ChestItems = $Chests.Items }
	@{ Name = 'INTER 0,5'; StandBase = 4; Scale = 0.5; ValueScale = 1; CostScale = 1; SealedRolls = $Sealed.Rolls; ChestRolls = $Chests.Rolls; SealedItems = $Sealed.Items; ChestItems = $Chests.Items }
	@{ Name = 'PROPOSÉE'; StandBase = 4; Scale = 1.0; ValueScale = 3; CostScale = 4; SealedRolls = 2; ChestRolls = 2; SealedItems = 1; ChestItems = 1 }
)
foreach ($c in $Configs) { $c.Loot = "$($c.SealedRolls)/$($c.ChestRolls)/$($c.SealedItems)/$($c.ChestItems)" }

###########################################################################
# Modèle de butin (server/Loot.luau, server/Vaults.luau)
###########################################################################

$rng = New-Object System.Random $Seed

# Poids cumulés par étage : $Wt[f][0] = total, $Wt[f][r] = poids du rang r
$Wt = New-Object 'object[]' ($NF + 1)
for ($f = 1; $f -le $NF; $f++) {
	$a = New-Object 'double[]' ($NR + 1)
	for ($r = 1; $r -le $NR; $r++) { $w = $WeightMaps[$f - 1][$Order[$r - 1]]; if ($w) { $a[$r] = $w; $a[0] += $w } }
	$Wt[$f] = $a
}
# Candidats par (étage, rang) après repli vers la rareté inférieure (minFloor)
$Cand = New-Object 'object[]' ($NF + 1)
for ($f = 1; $f -le $NF; $f++) {
	$row = New-Object 'object[]' ($NR + 1)
	for ($r = 1; $r -le $NR; $r++) {
		$rr = $r
		do {
			$list = @(for ($i = 0; $i -lt $NI; $i++) { if ($ItemRank[$i] -eq $rr -and $Items[$i].MinFloor -le $f) { $i } })
			$rr--
		} while ($list.Count -eq 0 -and $rr -ge 1)
		$row[$r] = [int[]]$list
	}
	$Cand[$f] = $row
}

function Pick-Rank([int]$f) {
	$w = $Wt[$f]; $roll = $rng.NextDouble() * $w[0]
	for ($r = 1; $r -le $NR; $r++) { if ($roll -lt $w[$r]) { return $r }; $roll -= $w[$r] }
	return 1
}
# Objet encodé en entier : valeur * 1000 + index (tri décroissant = tri par valeur)
function New-Item([int]$rank, [int]$f) {
	$c = $Cand[$f][$rank]; $i = $c[$rng.Next($c.Length)]
	return [long]($rng.Next($ItemMin[$i], $ItemMax[$i] + 1)) * 1000 + $i
}
function Roll-Best([int]$f, [int]$rolls, [int]$bonus, [int]$maxRank) {
	$best = Pick-Rank $f
	for ($k = 2; $k -le $rolls; $k++) { $o = Pick-Rank $f; if ($o -gt $best) { $best = $o } }
	$r = [math]::Min($best + $bonus, $maxRank); if ($r -lt $best) { $r = $best }
	return New-Item $r $f
}

# Objets trouvés par l'équipe dans une partie, triés par valeur décroissante
function New-Run([int]$n, [int]$exitF, [bool]$crowbar, [int]$sealedRolls, [int]$chestRolls, [int]$sealedItems, [int]$chestItems) {
	$found = New-Object 'System.Collections.Generic.List[long]'
	$p = $H.Found[$n]
	for ($pl = 1; $pl -le $n; $pl++) {
		# Garantie : moitié peu communs, moitié communs (étage 1), relevés jusqu'à GuaranteedValuePerPlayer
		$set = @(for ($k = 1; $k -le $GuarCount; $k++) { if ($k -le [math]::Ceiling($GuarCount / 2)) { New-Item 2 1 } else { New-Item 1 1 } })
		$sum = 0; foreach ($it in $set) { $sum += [math]::Floor($it / 1000) }
		$def = $GuarValue - $sum
		for ($k = 0; $k -lt $set.Count -and $def -gt 0; $k++) {
			$idx = $set[$k] % 1000; $v = [math]::Floor($set[$k] / 1000)
			$add = [math]::Min($ItemMax[$idx] - $v, $def); $set[$k] += [long]$add * 1000; $def -= $add
		}
		foreach ($it in $set) { if ($rng.NextDouble() -lt $H.GuaranteedFound) { $found.Add($it) } }
	}
	$last = if ($exitF -ge $NF) { $NF - 1 } else { $exitF }
	for ($f = 1; $f -le $last; $f++) {
		$cnt = $LootCount[$f - 1] + $LootExtra[$f - 1] * ($n - 1)
		for ($k = 0; $k -lt $cnt; $k++) {
			$r = Pick-Rank $f
			if ($rng.NextDouble() -lt $H.DeadEndShare) { $o = Pick-Rank $f; if ($o -gt $r) { $r = $o } }
			$it = New-Item $r $f
			if ($rng.NextDouble() -lt $p) { $found.Add($it) }
		}
		if ($crowbar) {
			$chestMax = if ($f -ge $Chests.MythicFrom) { $NR } else { $Chests.MaxBelow }
			$rooms = [int]$Sealed.PerFloor[[math]::Min($f, $Sealed.PerFloor.Length) - 1]
			$extra = [int]$Chests.Extra[[math]::Min($f, $Chests.Extra.Length) - 1]
			for ($s = 0; $s -lt $rooms; $s++) {
				if ($rng.NextDouble() -ge $p) { continue }
				for ($k = 0; $k -lt $sealedItems; $k++) { $found.Add((Roll-Best $f $sealedRolls $Sealed.Bonus $Sealed.MaxRank)) }
				for ($k = 0; $k -lt $chestItems; $k++) { $found.Add((Roll-Best $f $chestRolls $Chests.Bonus $chestMax)) }
			}
			for ($s = 0; $s -lt $extra; $s++) {
				if ($rng.NextDouble() -ge $p) { continue }
				for ($k = 0; $k -lt $chestItems; $k++) { $found.Add((Roll-Best $f $chestRolls $Chests.Bonus $chestMax)) }
			}
		}
	}
	$arr = $found.ToArray(); [Array]::Sort($arr); [Array]::Reverse($arr)
	return , $arr
}

# Part d'un joueur : l'équipe garde les n × capacité meilleurs objets, répartis à tour de rôle
function Get-Haul([long[]]$sorted, [int]$n, [int]$cap, [int]$p) {
	$h = New-Object 'System.Collections.Generic.List[long]'
	for ($k = 0; $k -lt $cap; $k++) { $i = $p + $k * $n; if ($i -lt $sorted.Length) { $h.Add($sorted[$i]) } }
	return , $h
}

function Roll-Variant {
	$x = $rng.NextDouble(); $acc = 0.0
	for ($i = $Variants.Count - 1; $i -ge 1; $i--) { $acc += $Variants[$i].Chance; if ($x -lt $acc) { return $i } }
	return 0
}
$VarMean = 0.0; $pRest = 1.0
for ($i = $Variants.Count - 1; $i -ge 1; $i--) { $VarMean += $Variants[$i].Chance * $Variants[$i].Value; $pRest -= $Variants[$i].Chance }
$VarMean += $pRest * $Variants[0].Value

###########################################################################
# Durées et XP
###########################################################################

function Get-RunSec([int]$n, [int]$exitF, [bool]$novice) {
	$spf = $PartySpf[$n - 1]; if ($novice) { $spf *= $NoviceWater }
	if ($exitF -lt $NF) {
		$s = 0.0; for ($f = 1; $f -lt $exitF; $f++) { $s += $Pace[$f - 1] }
		return $PrepTime + $spf * $s * $H.Exit3Share + $MidHold
	}
	$s = 0.0; for ($f = 1; $f -lt $NF - 1; $f++) { $s += $Pace[$f - 1] }
	return $PrepTime + $spf * $s * $H.RoofShare + $RoofWait + $RoofOpen / 2
}

function Get-RunXp([int]$maxFloor, [int]$touched, [double]$sec, [bool]$extracted) {
	$x = $Xp.Base + $Xp.PerFloor * [math]::Max(0, $maxFloor - 1) + $Xp.PerItem * $touched + [math]::Floor($Xp.PerMinute * $sec / 60)
	if ($extracted) { $x += $Xp.Extracted }
	if ($extracted -and $maxFloor -ge $NF -and $Xp.ContainsKey('Roof')) { $x += $Xp.Roof } # évasion par le toit
	return $x
}
function Get-Need([int]$level) {
	$k = $level - 1
	$raw = $Curve.First + $Curve.Step * $k + $Curve.Growth * $k * $k
	return [math]::Min($Curve.Cap, [math]::Floor($raw / 10 + 0.5) * 10)
}
# XP cumulée pour atteindre chaque niveau (Progression.level), calculée une fois
$CumXp = New-Object 'double[]' 101
for ($l = 2; $l -le 100; $l++) { $CumXp[$l] = $CumXp[$l - 1] + (Get-Need ($l - 1)) }
function Get-Level([double]$xp) {
	$l = 1
	while ($l -lt 100 -and $xp -ge $CumXp[$l + 1]) { $l++ }
	return $l
}

###########################################################################
# Sortie
###########################################################################

$Out = New-Object 'System.Collections.Generic.List[string]'
function Say([string]$s) { $Out.Add($s); Write-Host $s }
function Table([string[]]$head, $rows) {
	Say ('| ' + ($head -join ' | ') + ' |')
	Say ('|' + (($head | ForEach-Object { '---' }) -join '|') + '|')
	foreach ($r in $rows) { Say ('| ' + ($r -join ' | ') + ' |') }
	Say ''
}
function F0($x) { '{0:N0}' -f $x }
function F1($x) { '{0:N1}' -f $x }
function F2($x) { '{0:N2}' -f $x }
function Pct($x) { '{0:N0} %' -f (100 * $x) }

Say '# Résultats de tools/economy-sim/sim.ps1'
Say ''
Say "Généré le $(Get-Date -Format 'yyyy-MM-dd HH:mm'), graine $Seed, $Samples tirages de butin par cas, $Players joueurs simulés × $Runs parties. Valeurs lues dans src/shared/Config ; hypothèses de comportement dans le bloc `$H du script (aucune mesure réelle de joueurs)."
Say ''
Say "Lu : $NI objets, $NF niveaux (sortie intermédiaire au $MidExit), sac $BagBase, StandBase $($File.StandBase), IncomeScale $($File.IncomeScale), hors ligne $($File.OfflineShare) sur $($File.OfflineCapHours) h, prép. $PrepTime s, rythme de l'eau $($Pace -join '/'), s/étage $($PartySpf -join '/'), multiplicateur moyen de variante $(F2 $VarMean)."
Say ''

###########################################################################
# 1. Valeur de vente
###########################################################################

Say '## 1. Valeur de vente'
Say ''
$rows = foreach ($r in 1..$NR) {
	$its = @($Items | Where-Object { $_.Rank -eq $r })
	$avg = ($its | ForEach-Object { ($_.Min + $_.Max) / 2 } | Measure-Object -Average).Average
	$gold = $Variants | Where-Object { $_.Id -eq 'gold' }; $rain = $Variants | Where-Object { $_.Id -eq 'rainbow' }
	, @($Order[$r - 1], $its.Count, (F0 $avg), (F0 ($avg * $VarMean)), (F0 ($avg * $gold.Value)), (F0 ($avg * $rain.Value)))
}
Table @('Rareté', 'Objets', 'Valeur de base moy.', 'Espérance avec variantes', 'Dorée', 'Arc-en-ciel') $rows


# Banques de parties : (taille, sortie, pied-de-biche, tirages des coffres) -> objets trouvés triés
function Get-BankKey([int]$n, [int]$ex, [bool]$cb, [string]$loot) { if ($cb) { return "$n|$ex|$loot" } else { return "$n|$ex|sans" } }
$LootVariants = [ordered]@{}
foreach ($c in $Configs) { $LootVariants[$c.Loot] = @($c.SealedRolls, $c.ChestRolls, $c.SealedItems, $c.ChestItems) }
$FileLoot = "$($Sealed.Rolls)/$($Chests.Rolls)/$($Sealed.Items)/$($Chests.Items)"
function Get-LootLabel([string]$lk) { $v = $LootVariants[$lk]; $t = "oui, $($v[2])+$($v[3]) obj., meilleur de $($v[0])/$($v[1])"; if ($lk -eq $FileLoot) { $t += ' (actuel)' }; return $t }
$Bank = @{}
foreach ($n in 1, 4) {
	foreach ($ex in $MidExit, $NF) {
		$todo = @(@{ Key = (Get-BankKey $n $ex $false ''); Cb = $false; S = 0; C = 0; SI = 0; CI = 0 })
		foreach ($lk in $LootVariants.Keys) { $todo += @{ Key = (Get-BankKey $n $ex $true $lk); Cb = $true; S = $LootVariants[$lk][0]; C = $LootVariants[$lk][1]; SI = $LootVariants[$lk][2]; CI = $LootVariants[$lk][3] } }
		foreach ($t in $todo) {
			$list = New-Object 'object[]' $Samples
			for ($s = 0; $s -lt $Samples; $s++) { $list[$s] = New-Run $n $ex $t.Cb $t.S $t.C $t.SI $t.CI }
			$Bank[$t.Key] = $list
		}
	}
}
Write-Host "  (banques de butin prêtes en $([int]$Watch.Elapsed.TotalSeconds) s)"

function Get-BankStats([string]$key, [int]$n, [int]$cap) {
	$list = $Bank[$key]; $sum = 0.0; $best = 0.0; $epic = 0
	foreach ($run in $list) {
		$p = $rng.Next($n); $hl = Get-Haul $run $n $cap $p
		$v = 0.0; $top = 0.0; $hasEpic = $false
		foreach ($it in $hl) { $x = [math]::Floor($it / 1000); $v += $x; if ($x -gt $top) { $top = $x }; if ($ItemRank[$it % 1000] -ge 4) { $hasEpic = $true } }
		$sum += $v; $best += $top; if ($hasEpic) { $epic++ }
	}
	return @{ Mean = $sum / $list.Length; Best = $best / $list.Length; Epic = $epic / $list.Length }
}
function Get-ExitName([int]$ex) { if ($ex -eq $NF) { return 'toit' } else { return "$ex" + 'e' } }

Say "Butin moyen rapporté par joueur (valeurs des fichiers actuels, sac de $BagBase puis 7 places), avant et après risques (mort = sac perdu ; Groom = objet le plus cher pris). Hypothèses de risques : 3e $(Pct $H.Hazard[3].Fail) de morts et $(Pct $H.Hazard[3].Grab) de prises ; toit $(Pct $H.Hazard[6].Fail) d'échecs et $(Pct $H.Hazard[6].Grab) de prises. Pied-de-biche : pièces scellées et coffres ouverts (tirages = meilleur de N pour les pièces scellées / les coffres)."
Say ''
$Expect = @{}
$rows = @()
foreach ($ex in $MidExit, $NF) {
	foreach ($n in 1, 4) {
		$keys = @(@{ K = (Get-BankKey $n $ex $false ''); L = 'non' })
		foreach ($lk in $LootVariants.Keys) { $keys += @{ K = (Get-BankKey $n $ex $true $lk); L = (Get-LootLabel $lk) } }
		foreach ($kk in $keys) {
			$st = Get-BankStats $kk.K $n $BagBase
			$st7 = Get-BankStats $kk.K $n 7
			$hz = $H.Hazard[[math]::Min($ex, 6)]
			$net = (1 - $hz.Fail) * ($st.Mean - $hz.Grab * $st.Best) * $VarMean
			$net7 = (1 - $hz.Fail) * ($st7.Mean - $hz.Grab * $st7.Best) * $VarMean
			$Expect[$kk.K] = $net
			$rows += , @((Get-ExitName $ex), $n, $kk.L, (F0 $st.Mean), (Pct $st.Epic), (F0 $net), (F0 $net7))
		}
	}
}
Table @('Sortie', 'Joueurs', 'Pied-de-biche', 'Sac rempli (base)', 'Sac avec épique+', 'Espéré net, sac 4', 'Espéré net, sac 7') $rows

###########################################################################
# 2. Revenus passifs du stand
###########################################################################

$StandSteps = $UpgById['stand'].Steps
Say '## 2. Revenus passifs du stand (cr/min)'
Say ''
$rows = foreach ($c in $Configs) {
	$r = @($c.Name, $c.StandBase, ($StandSteps -join '/'), $c.Scale, $c.ValueScale)
	foreach ($rn in $Order) { $r += (F2 ($Income[$rn] * $c.Scale)) }
	, $r
}
Table (@('Config', 'Places de base', 'Agrandissements', 'IncomeScale', 'ValueScale') + $Order) $rows

Say 'Stand plein d''objets normaux (cr/min), selon la rareté exposée :'
Say ''
$rows = foreach ($c in $Configs) {
	foreach ($slots in @($c.StandBase, 6, 12, 20)) {
		$r = @($c.Name, $slots)
		foreach ($rn in $Order) { $r += (F0 ($Income[$rn] * $c.Scale * $slots)) }
		, $r
	}
}
Table (@('Config', 'Places') + $Order) $rows

Say "Rentabilisation d'un objet exposé (minutes de stand pour égaler sa vente ; valeur moyenne, variante normale ; en ligne / hors ligne) :"
Say ''
$rows = foreach ($c in $Configs) {
	$r = @($c.Name)
	foreach ($rk in 1..$NR) {
		$avg = (@($Items | Where-Object { $_.Rank -eq $rk }) | ForEach-Object { ($_.Min + $_.Max) / 2 } | Measure-Object -Average).Average * $c.ValueScale
		$rate = $Income[$Order[$rk - 1]] * $c.Scale
		$r += ('{0:N0} / {1:N0}' -f ($avg / $rate), ($avg / ($rate * $File.OfflineShare)))
	}
	, $r
}
Table (@('Config') + $Order) $rows

###########################################################################
# 3. Gains par expédition et par minute active
###########################################################################

Say '## 3. Gains par expédition et par minute active (valeurs des fichiers actuels)'
Say ''
Say "Cycle = partie + $([int]$OverheadSec) s hors partie (navette $PortCountdown s et bilan $EndScreen s lus dans Tuning ; hypothèses : chargements $($H.LoadSec) s, port $($H.PortSec) s). Durée de partie calculée depuis PrepTime, Party.SecondsPerFloor, FloorPace (et Ease.NoviceWater pour les $NoviceRuns premières parties) ; hypothèses : sortie au 3e à $(Pct $H.Exit3Share) du chemin de l'eau jusqu'au 3e, appel radio à $(Pct $H.RoofShare) du chemin jusqu'au 5e. Pour PROPOSÉE, multiplier les crédits par ValueScale."
Say ''
$lks = @($LootVariants.Keys)
$rows = foreach ($ex in $MidExit, $NF) {
	foreach ($n in 1, 4) {
		foreach ($nov in $true, $false) {
			$sec = Get-RunSec $n $ex $nov
			$cyc = ($sec + $OverheadSec) / 60
			$xpOk = Get-RunXp $ex $H.Touched[[math]::Min($ex, 6)] $sec $true
			$e0 = $Expect[(Get-BankKey $n $ex $false '')]
			$r = @((Get-ExitName $ex), $n, $(if ($nov) { 'oui' } else { 'non' }), (F1 ($sec / 60)), (F1 $cyc), (F0 $e0), (F0 ($e0 / $cyc)))
			foreach ($lk in $lks) { $r += (F0 ($Expect[(Get-BankKey $n $ex $true $lk)] / $cyc)) }
			$r += (F0 $xpOk)
			, $r
		}
	}
}
$head = @('Sortie', 'Joueurs', 'Novice', 'Partie (min)', 'Cycle (min)', 'Cr/partie', 'Cr/min')
foreach ($lk in $lks) { $head += "Cr/min p.-de-b. $lk" }
Table ($head + @('XP si sortie')) $rows

###########################################################################
# 4-5. Progression simulée (joueurs Monte-Carlo)
###########################################################################

$SeriesItems = @{}
for ($i = 0; $i -lt $NI; $i++) { $sid = $Items[$i].Series; if ($sid) { if (-not $SeriesItems.ContainsKey($sid)) { $SeriesItems[$sid] = @() }; $SeriesItems[$sid] += $i } }

function Invoke-Career([hashtable]$cfg, [int]$n) {
	$stats = @{
		Haul = New-Object 'double[]' ($Runs + 1); Sale = New-Object 'double[]' ($Runs + 1)
		Cycle = New-Object 'double[]' ($Runs + 1); Rate = New-Object 'double[]' ($Runs + 1); Level = New-Object 'double[]' ($Runs + 1)
		Slots = New-Object 'double[]' ($Runs + 1); Spent = New-Object 'double[]' ($Runs + 1)
		LevelRun = @{}; LevelMin = @{}; Buy = @{}
	}
	$vs = $cfg.ValueScale
	for ($pl = 0; $pl -lt $Players; $pl++) {
		$credits = 0.0; $xpTot = 0.0; $level = 1; $time = 0.0; $spent = 0.0
		$upg = @{}; foreach ($u in $Upgrades) { $upg[$u.Id] = 0 }
		$catalog = @{}; $stand = New-Object System.Collections.ArrayList
		for ($run = 1; $run -le $Runs; $run++) {
			$ex = if ($run -ge $H.RoofFromRun) { $NF } else { $MidExit }
			$sec = Get-RunSec $n $ex ($run -le $NoviceRuns)
			$cyc = ($sec + $OverheadSec) / 60
			# bonus de séries (catalogue)
			$bagBonus = 0; $slotBonus = 0; $mult = 1.0
			foreach ($sid in $SeriesItems.Keys) {
				$ok = $true; foreach ($i in $SeriesItems[$sid]) { if (-not $catalog.ContainsKey($i)) { $ok = $false; break } }
				if ($ok -and $SeriesBonus[$sid]) { $b = $SeriesBonus[$sid]; if ($b.bagSlots) { $bagBonus += $b.bagSlots }; if ($b.standSlots) { $slotBonus += $b.standSlots }; if ($b.incomeMult) { $mult *= $b.incomeMult } }
			}
			$slots = $(if ($upg['stand'] -gt 0) { $StandSteps[[math]::Min($upg['stand'], $StandSteps.Length) - 1] } else { $cfg.StandBase }) + $slotBonus
			$cap = $BagBase + $upg['bag'] * $UpgById['bag'].Effect + $bagBonus
			# le stand rapporte aussi pendant la partie (Collection.init : « au port comme en partie »)
			$rate = 0.0; foreach ($e in $stand) { $rate += $e.Rate }; $rate *= $mult
			$credits += $rate * $cyc
			# partie
			$runBank = $Bank[(Get-BankKey $n $ex ($upg['crowbar'] -gt 0) $cfg.Loot)]
			$haul = Get-Haul $runBank[$rng.Next($runBank.Length)] $n $cap ($rng.Next($n))
			$hz = $H.Hazard[[math]::Min($ex, 6)]
			$x = $rng.NextDouble(); $failed = $x -lt $hz.Fail
			if ($failed) { $haul.Clear() } elseif ($x -lt $hz.Fail + $hz.Grab -and $haul.Count -gt 0) { $haul.RemoveAt(0) }
			$touched = $H.Touched[[math]::Min($ex, 6)]
			if ($failed) { $mf = if ($ex -eq $NF) { $NF - 1 } else { $ex }; $xpTot += Get-RunXp $mf ([math]::Round($touched * 0.7)) $sec $false }
			else { $xpTot += Get-RunXp $ex $touched $sec $true }
			# nettoyage : variante, catalogue, doublon vendu, « Exposer le meilleur », vente du reste
			$haulValue = 0.0; $sale = 0.0
			foreach ($it in $haul) {
				$idx = [int]($it % 1000); $b = [math]::Floor($it / 1000) * $vs; $v = Roll-Variant
				$val = [math]::Floor($b * $Variants[$v].Value + 0.5)
				$haulValue += $val
				$catalog[$idx] = $true
				$key = "$idx|$v"
				$dup = $false; foreach ($e in $stand) { if ($e.Key -eq $key) { $dup = $true; break } }
				if ($dup) { $sale += $val; continue }
				$r = $Income[$Items[$idx].Rarity] * $Variants[$v].Income * $cfg.Scale
				if ($stand.Count -lt $slots) { [void]$stand.Add([pscustomobject]@{ Key = $key; Rate = $r; Value = $val }); continue }
				$minE = $null; foreach ($e in $stand) { if ($null -eq $minE -or $e.Rate -lt $minE.Rate) { $minE = $e } }
				if ($r -gt $minE.Rate) { $sale += $minE.Value; [void]$stand.Remove($minE); [void]$stand.Add([pscustomobject]@{ Key = $key; Rate = $r; Value = $val }) }
				else { $sale += $val }
			}
			$credits += $sale; $time += $cyc
			$newLevel = Get-Level $xpTot
			for ($l = $level + 1; $l -le $newLevel; $l++) {
				if (-not $stats.LevelRun.ContainsKey($l)) { $stats.LevelRun[$l] = New-Object System.Collections.ArrayList; $stats.LevelMin[$l] = New-Object System.Collections.ArrayList }
				[void]$stats.LevelRun[$l].Add($run); [void]$stats.LevelMin[$l].Add($time)
			}
			$level = $newLevel
			# achats : tout ce qui est débloqué et payable, dans l'ordre de priorité (coûts × CostScale)
			$bought = $true
			while ($bought) {
				$bought = $false
				foreach ($id in $H.BuyOrder) {
					$u = $UpgById[$id]; $lv = $upg[$id]
					if ($lv -ge $u.Costs.Length) { continue }
					if ($level -lt $u.Unlock[[math]::Min($lv, $u.Unlock.Length - 1)]) { continue }
					$cost = $u.Costs[$lv] * $cfg.CostScale
					if ($credits -lt $cost) { continue }
					$credits -= $cost; $spent += $cost; $upg[$id] = $lv + 1; $bought = $true
					$bk = "$id $($lv + 1)"
					if (-not $stats.Buy.ContainsKey($bk)) { $stats.Buy[$bk] = New-Object System.Collections.ArrayList }
					[void]$stats.Buy[$bk].Add($run)
				}
			}
			# taux du stand après la partie (passif en ligne et hors ligne)
			$rate = 0.0; foreach ($e in $stand) { $rate += $e.Rate }
			$ok = $true; foreach ($i in $SeriesItems['minibar']) { if (-not $catalog.ContainsKey($i)) { $ok = $false; break } }
			if ($ok -and $SeriesBonus['minibar'].incomeMult) { $rate *= $SeriesBonus['minibar'].incomeMult }
			$stats.Haul[$run] += $haulValue; $stats.Sale[$run] += $sale
			$stats.Cycle[$run] += $cyc; $stats.Rate[$run] += $rate; $stats.Level[$run] += $level; $stats.Slots[$run] += $slots; $stats.Spent[$run] += $spent
		}
	}
	return $stats
}

function Median($list) { if (-not $list -or $list.Count -eq 0) { return $null }; $a = @($list | Sort-Object); return $a[[math]::Floor(($a.Count - 1) / 2)] }
function Buy-Cell($s, [string]$k) { $l = $s.Buy[$k]; if ($l) { return "p.$(Median $l) ($(Pct ($l.Count / $Players)))" } else { return 'jamais' } }

$Careers = @{}
foreach ($c in $Configs) { foreach ($n in 1, 4) { $Careers["$($c.Name)|$n"] = Invoke-Career $c $n } }
Write-Host "  (carrières simulées en $([int]$Watch.Elapsed.TotalSeconds) s)"

$Prop = $Configs | Where-Object { $_.Name -eq 'PROPOSÉE' }
Say '## 4. Améliorations : coût, déblocage, moment d''achat'
Say ''
Say ("Politique simulée (hypothèse) : $($H.RoofFromRun - 1) premières parties au $MidExit" + "e, puis le toit ; « Exposer le meilleur » et vente du reste ; achat de tout ce qui est débloqué et payable, dans l'ordre $($H.BuyOrder -join ', ').")
Say ''
$cmp = @($Configs | Where-Object { $_.Name -ne 'INTER 0,5' })
$rows = foreach ($u in $Upgrades) {
	for ($lv = 1; $lv -le $u.Costs.Length; $lv++) {
		$k = "$($u.Id) $lv"
		$r = @($k, $u.Unlock[[math]::Min($lv, $u.Unlock.Length) - 1], (F0 $u.Costs[$lv - 1]), (F0 ($u.Costs[$lv - 1] * $Prop.CostScale)))
		foreach ($c in $cmp) { foreach ($n in 1, 4) { $r += (Buy-Cell $Careers["$($c.Name)|$n"] $k) } }
		, $r
	}
}
$head = @('Amélioration', 'Niveau requis', 'Coût actuel', 'Coût PROPOSÉE')
foreach ($c in $cmp) { $head += "$($c.Name) solo"; $head += "$($c.Name) à 4" }
Table $head $rows
Say "« p.N (x %) » : partie médiane de l'achat chez les joueurs qui l'ont fait en $Runs parties, et part de ceux qui l'ont fait."
Say ''
$tot = 0; foreach ($u in $Upgrades) { if ($u.Id -ne 'stand') { foreach ($x in $u.Costs) { $tot += $x } } }
$totStand = ($UpgById['stand'].Costs | Measure-Object -Sum).Sum
Say "Coûts actuels : $(F0 $tot) cr hors stand, $(F0 $totStand) cr pour le stand, $(F0 ($tot + $totStand)) cr au total."
Say ''

Say '## 5. Vitesse de progression (niveaux)'
Say ''
Say 'L''XP ne dépend pas de la configuration du stand. Médianes des joueurs simulés (même politique).'
Say ''
$rows = @()
for ($l = 2; $l -le 15; $l++) {
	$r = @($l, (F0 (Get-Need ($l - 1))), (F0 $CumXp[$l]))
	foreach ($n in 1, 4) {
		$s = $Careers["ACTUELLE|$n"]
		$lr = $s.LevelRun[$l]; $lm = $s.LevelMin[$l]
		$r += $(if ($lr -and $lr.Count -ge $Players / 2) { "$(Median $lr) p., $(F0 (Median $lm)) min" } else { "au-delà de $Runs parties" })
	}
	$rows += , $r
}
Table @('Niveau', 'XP du palier', 'XP cumulée', 'Solo (médiane)', 'À 4 (médiane)') $rows

###########################################################################
# 6. Stades : actif contre passif, hors ligne
###########################################################################

Say '## 6. Jouer contre attendre, par stade'
Say ''
Say "Actif = valeur de vente rapportée par minute de cycle (toutes trouvailles, variantes, morts et prises comprises). Stand = taux après la partie (en ligne, au port ou en partie). Hors ligne = $($File.OfflineShare) × stand, plafond $($File.OfflineCapHours) h par absence. Moyennes sur une fenêtre de parties autour du stade. Dépensé = crédits cumulés en améliorations."
Say ''
$Stages = @(@{ N = 1; A = 1; B = 1 }, @{ N = 3; A = 2; B = 4 }, @{ N = 10; A = 8; B = 12 }, @{ N = 30; A = 26; B = 34 }, @{ N = 60; A = 55; B = 60 })
$rows = @()
foreach ($c in $Configs) {
	foreach ($n in 1, 4) {
		$s = $Careers["$($c.Name)|$n"]
		foreach ($st in $Stages) {
			if ($st.B -gt $Runs) { continue }
			$hv = 0.0; $cy = 0.0; $rt = 0.0; $lv = 0.0; $sl = 0.0
			for ($k = $st.A; $k -le $st.B; $k++) { $hv += $s.Haul[$k]; $cy += $s.Cycle[$k]; $rt += $s.Rate[$k]; $lv += $s.Level[$k]; $sl += $s.Slots[$k] }
			$w = ($st.B - $st.A + 1) * $Players
			$act = $hv / $cy; $pas = $rt / $w
			$ratio = if ($pas -gt 0) { '{0:N1}' -f ($act / $pas) } else { '-' }
			$rows += , @($c.Name, $n, $st.N, (F1 ($lv / $w)), (F0 ($sl / $w)), (F0 $act), (F1 $pas), (F1 ($pas * $File.OfflineShare)), (F0 ($pas * $File.OfflineShare * 60 * $File.OfflineCapHours)), $ratio, (F0 ($s.Spent[$st.N] / $Players)))
		}
	}
}
Table @('Config', 'Joueurs', 'Après N parties', 'Niveau', 'Places', 'Actif cr/min', 'Stand cr/min', 'Hors ligne cr/min', 'Hors ligne max/absence', 'Actif ÷ stand', 'Dépensé') $rows

Say 'Cas extrêmes (un seul objet exposé) :'
Say ''
$g = ($Variants | Where-Object { $_.Id -eq 'gold' }).Income; $rb = ($Variants | Where-Object { $_.Id -eq 'rainbow' }).Income
$rows = foreach ($c in $Configs) {
	, @($c.Name, (F0 ($Income['Legendary'] * $g * $c.Scale)), (F0 ($Income['Mythic'] * $g * $c.Scale)), (F0 ($Income['Mythic'] * $rb * $c.Scale)), (F0 ($Income['Mythic'] * $rb * $c.Scale * $File.OfflineShare * 60 * $File.OfflineCapHours)))
}
Table @('Config', 'Légendaire doré cr/min', 'Mythique doré cr/min', 'Mythique arc-en-ciel cr/min', 'Idem, 3 h hors ligne (cr)') $rows

Say '## 7. Valeurs de la configuration PROPOSÉE (à recopier)'
Say ''
Say "Config/Items.luau : minValue et maxValue × $($Prop.ValueScale) ; Config/Tuning.luau : Loot.GuaranteedValuePerPlayer = $($GuarValue * $Prop.ValueScale)."
Say ''
$rows = foreach ($it in $Items) { , @($it.Id, $it.Rarity, "$($it.Min)–$($it.Max)", "$($it.Min * $Prop.ValueScale)–$($it.Max * $Prop.ValueScale)") }
Table @('Objet', 'Rareté', 'Actuel', 'Proposé') $rows
Say "Config/Upgrades.luau : costs × $($Prop.CostScale)."
Say ''
$rows = foreach ($u in $Upgrades) { , @($u.Id, ($u.Costs -join ', '), (($u.Costs | ForEach-Object { $_ * $Prop.CostScale }) -join ', ')) }
Table @('Amélioration', 'costs actuels', 'costs proposés') $rows
Say "Config/Tools.luau : Sealed.Rolls = $($Prop.SealedRolls), Sealed.ItemsInside = $($Prop.SealedItems), Chests.Rolls = $($Prop.ChestRolls), Chests.Items = $($Prop.ChestItems). Config/Collection.luau : StandBase = $($Prop.StandBase), IncomeScale = $($Prop.Scale)."
Say ''

Say "Durée du calcul : $([int]$Watch.Elapsed.TotalSeconds) s."
[IO.File]::WriteAllLines((Join-Path $PSScriptRoot 'resultats.md'), $Out, (New-Object Text.UTF8Encoding $false))
