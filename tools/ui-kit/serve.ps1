# Petit serveur HTTP local (localhost:8765) qui sert tools/ui-kit/out, le temps du
# téléversement des images vers Roblox (l'outil de téléversement n'accepte que des URL).
$root = Join-Path $PSScriptRoot "out"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:8765/")
$listener.Start()
Write-Output "Serveur prêt sur http://localhost:8765/"
while ($listener.IsListening) {
	$ctx = $listener.GetContext()
	$name = [System.IO.Path]::GetFileName($ctx.Request.Url.AbsolutePath)
	$file = Join-Path $root $name
	if ($name -and (Test-Path $file)) {
		$bytes = [System.IO.File]::ReadAllBytes($file)
		$ctx.Response.ContentType = "image/png"
		$ctx.Response.ContentLength64 = $bytes.Length
		$ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
	} else {
		$ctx.Response.StatusCode = 404
	}
	$ctx.Response.Close()
}
