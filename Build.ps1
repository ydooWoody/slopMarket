param([switch]$RefreshPages)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.IO.Compression
$src = Join-Path $PSScriptRoot 'plugin'
if ($RefreshPages) {
    # Refresh the bundled offline copy from sibling checkouts in this workspace.
    $pages = [ordered]@{}
    $catalog = Get-Content -LiteralPath "$src/Catalog.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($repo in (($catalog.packages.repo + @('slopMarket')) | Sort-Object -Unique)) {
        if ($repo -notmatch '^[a-zA-Z0-9_-]+$') { throw "Invalid repository name" }
        $dir = Join-Path (Split-Path $PSScriptRoot -Parent) $repo
        if ($repo -eq 'slopReplay') { $dir = Join-Path $dir 'github-release/slopReplay' }
        $page = [IO.File]::ReadAllText((Join-Path $dir 'SLOPMARKET.md')).Replace("`r","").Trim()
        if (!$page.StartsWith('# ') -or !$page.Contains("`n- ")) { throw "Invalid overview for $repo" }
        $pages[$repo] = $page
    }
    [IO.File]::WriteAllText("$src/Pages.json", ($pages | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
}
$out = Join-Path $PSScriptRoot 'slopMarket.op'
$temp = "$out.$([guid]::NewGuid()).tmp"
[IO.Compression.ZipFile]::CreateFromDirectory($src,$temp)
try {
    $worker = [IO.MemoryStream]::new()
    $zip = [IO.Compression.ZipArchive]::new($worker, 'Create', $true)
    try {
        foreach ($file in 'updater/info.toml','updater/Main.as','plugin/Hash.as','plugin/Catalog.as','plugin/Install.as') {
            $entry = $zip.CreateEntry([IO.Path]::GetFileName($file))
            $entry.LastWriteTime = [DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero)
            $stream = $entry.Open()
            try {
                $data = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $file))
                $stream.Write($data,0,$data.Length)
            } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
    $worker.Position = 0
    $hash = (Get-FileHash -InputStream $worker).Hash.ToLowerInvariant()
    $payload = '{"digest":"' + $hash + '","bytes":[' + ($worker.ToArray() -join ',') + ']}'
    $worker.Dispose()
    $z = [IO.Compression.ZipFile]::Open($temp,'Update')
    try {
        $writer = [IO.StreamWriter]::new($z.CreateEntry('Updater.json').Open(),[Text.UTF8Encoding]::new($false))
        try { $writer.Write($payload) } finally { $writer.Dispose() }
    } finally { $z.Dispose() }
    $z = [IO.Compression.ZipFile]::OpenRead($temp)
    try {
        if (!$z.GetEntry('info.toml') -or !$z.GetEntry('Main.as') -or !$z.GetEntry('Catalog.json') -or !$z.GetEntry('Pages.json') -or !$z.GetEntry('Updater.json') -or ($z.Entries.FullName -notmatch '^(info\.toml|Pages\.json|Catalog\.json|Updater\.json|[A-Za-z]+\.as)$')) { throw 'Unexpected files in package' }
    } finally { $z.Dispose() }
    Copy-Item -LiteralPath $temp -Destination $out -Force
} finally { Remove-Item -LiteralPath $temp }
Get-FileHash $out
