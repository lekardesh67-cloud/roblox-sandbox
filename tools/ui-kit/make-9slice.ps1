# Génère les images 9-slice du kit d'interface (style simulateur : épais, arrondi, en relief).
# Images en niveaux de gris : la couleur vient de ImageColor3 dans Studio (lagon, bouée, bois, rareté).
# Usage : powershell -File tools/ui-kit/make-9slice.ps1   (écrit dans tools/ui-kit/out)
Add-Type -AssemblyName System.Drawing

$out = Join-Path $PSScriptRoot "out"
New-Item -ItemType Directory -Force $out | Out-Null

function New-RoundPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
	$p = New-Object System.Drawing.Drawing2D.GraphicsPath
	$d = $r * 2
	$p.AddArc($x, $y, $d, $d, 180, 90)
	$p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
	$p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
	$p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
	$p.CloseFigure()
	return $p
}

function Gray([int]$v, [int]$a = 255) { return [System.Drawing.Color]::FromArgb($a, $v, $v, $v) }

function New-Canvas([int]$size) {
	$bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
	$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
	$g.Clear([System.Drawing.Color]::Transparent)
	return @($bmp, $g)
}

# Bloc en relief : contour sombre, lèvre du bas plus foncée, face en dégradé, reflet en haut.
function Draw-Block($g, [int]$size, [float]$radius, [int]$outline, [int]$lip, [int]$faceTop, [int]$faceBottom, [int]$lipGray) {
	$o = New-RoundPath 0 0 $size $size $radius
	$g.FillPath((New-Object System.Drawing.SolidBrush (Gray 70)), $o)
	$l = New-RoundPath $outline $outline ($size - 2 * $outline) ($size - 2 * $outline) ($radius - $outline)
	$g.FillPath((New-Object System.Drawing.SolidBrush (Gray $lipGray)), $l)
	$fh = $size - 2 * $outline - $lip
	$f = New-RoundPath $outline $outline ($size - 2 * $outline) $fh ($radius - $outline)
	$rect = New-Object System.Drawing.RectangleF $outline, $outline, ($size - 2 * $outline), $fh
	$grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, (Gray $faceTop), (Gray $faceBottom), 90
	$g.FillPath($grad, $f)
	# Reflet : bande claire en haut de la face
	$hl = New-RoundPath ($outline + 6) ($outline + 4) ($size - 2 * $outline - 12) ($fh * 0.32) ($radius - $outline - 4)
	$g.FillPath((New-Object System.Drawing.SolidBrush (Gray 255 70)), $hl)
}

# 1. Panneau (fond lagon) : 128 px, coins 36
$c = New-Canvas 128; Draw-Block $c[1] 128 36 4 9 245 205 150; $c[0].Save((Join-Path $out "panel.png")); $c[1].Dispose()
# 2. Bouton (orange bouée) : 96 px, coins 28, lèvre plus marquée
$c = New-Canvas 96; Draw-Block $c[1] 96 28 4 10 255 215 140; $c[0].Save((Join-Path $out "button.png")); $c[1].Dispose()

# 3. Cadre en bois : anneau épais biseauté, centre transparent
$c = New-Canvas 128; $g = $c[1]
$outer = New-RoundPath 0 0 128 128 40
$g.FillPath((New-Object System.Drawing.SolidBrush (Gray 80)), $outer)
$ring = New-RoundPath 3 3 122 122 37
$rect = New-Object System.Drawing.RectangleF 3, 3, 122, 122
$g.FillPath((New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, (Gray 255), (Gray 185), 90), $ring)
# Rainures du bois (fines lignes le long des bords)
$pen = New-Object System.Drawing.Pen (Gray 150 90), 1.5
$g.DrawPath($pen, (New-RoundPath 8 8 112 112 32))
$inner = New-RoundPath 17 17 94 94 24
$g.FillPath((New-Object System.Drawing.SolidBrush (Gray 70)), $inner)
$g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
$g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::Transparent)), (New-RoundPath 20 20 88 88 21))
$c[0].Save((Join-Path $out "frame.png")); $g.Dispose()

# 4. Case d'objet / carte : anneau clair (couleur de rareté), intérieur sombre teinté, lèvre
$c = New-Canvas 96; $g = $c[1]
$g.FillPath((New-Object System.Drawing.SolidBrush (Gray 60)), (New-RoundPath 0 0 96 96 26))
$g.FillPath((New-Object System.Drawing.SolidBrush (Gray 165)), (New-RoundPath 3 3 90 90 23))
$rect = New-Object System.Drawing.RectangleF 3, 3, 90, 84
$g.FillPath((New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, (Gray 255), (Gray 225), 90), (New-RoundPath 3 3 90 84 23))
$rect = New-Object System.Drawing.RectangleF 10, 10, 76, 70
$g.FillPath((New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, (Gray 62), (Gray 40), 90), (New-RoundPath 10 10 76 70 17))
$c[0].Save((Join-Path $out "tile.png")); $g.Dispose()

# 5. Pastille ronde (cadenas, compteurs) : disque en relief
$c = New-Canvas 64; Draw-Block $c[1] 64 32 3 6 255 210 150; $c[0].Save((Join-Path $out "pill.png")); $c[1].Dispose()

Get-ChildItem $out | Select-Object Name, Length
