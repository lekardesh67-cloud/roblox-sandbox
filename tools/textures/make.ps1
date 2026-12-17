$ErrorActionPreference = 'Stop'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
Add-Type -Path (Join-Path $dir 'Tex.cs') -ReferencedAssemblies System.Drawing
$out = Join-Path $dir 'out'
New-Item -ItemType Directory -Force $out | Out-Null
$sw = [Diagnostics.Stopwatch]::StartNew()
[Tex]::RoomWallpaper((Join-Path $out 'room_wallpaper.png'), 512, 728, 6.4, 3.45, 12.55, 4.7, 11)
$themes = @(
    @{ n = 1; wall = 214,196,160; wain = 96,62,44;  carpet = 130,30,40 },
    @{ n = 2; wall = 116,124,126; wain = 38,48,58;  carpet = 40,70,110 },
    @{ n = 3; wall = 196,210,170; wain = 70,90,50;  carpet = 48,78,62 },
    @{ n = 4; wall = 150,140,150; wain = 60,50,60;  carpet = 70,40,70 },
    @{ n = 5; wall = 230,205,190; wain = 110,80,40; carpet = 150,110,40 }
)
foreach ($t in $themes) {
    $w = $t.wall; $l = $t.wain; $c = $t.carpet
    [Tex]::CorridorWall((Join-Path $out "corridor_wall_$($t.n).png"), 512, 832, 8.0, 13.0, 4.7, $w[0], $w[1], $w[2], $l[0], $l[1], $l[2], 20 + $t.n)
    [Tex]::Carpet((Join-Path $out "carpet_$($t.n).png"), 512, 8.0, $c[0], $c[1], $c[2], 40 + $t.n)
}
[Tex]::Ceiling((Join-Path $out 'ceiling.png'), 512, 61)
[Tex]::Mould((Join-Path $out 'mould.png'), 256, 512, 71)
[Tex]::Stain((Join-Path $out 'stain.png'), 512, 81)
[Tex]::Silt((Join-Path $out 'silt.png'), 512, 91)
"OK en $([math]::Round($sw.Elapsed.TotalSeconds,1)) s"
Get-ChildItem $out | Select-Object Name, Length | Format-Table -AutoSize | Out-String
