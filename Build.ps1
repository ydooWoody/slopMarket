$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$src = Join-Path $PSScriptRoot 'plugin'
$out = Join-Path $PSScriptRoot 'slopMarket.op'
$temp = "$out.$([guid]::NewGuid()).tmp"
[IO.Compression.ZipFile]::CreateFromDirectory($src,$temp)
try {
    $z = [IO.Compression.ZipFile]::OpenRead($temp)
    try {
        if (!$z.GetEntry('info.toml') -or !$z.GetEntry('Main.as') -or ($z.Entries.FullName -notmatch '^(info\.toml|[A-Za-z]+\.as)$')) { throw 'Unexpected files in package' }
    } finally { $z.Dispose() }
    Copy-Item -LiteralPath $temp -Destination $out -Force
} finally { Remove-Item -LiteralPath $temp }
Get-FileHash $out
