param([switch]$RefreshPages)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$src = Join-Path $PSScriptRoot 'plugin'
if ($RefreshPages) {
    # Refresh the bundled offline copy from sibling checkouts in this workspace.
    $pages = [ordered]@{}
    $catalog = Get-Content -LiteralPath "$src/Catalog.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($repo in ($catalog.packages.repo | Sort-Object -Unique)) {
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
    $z = [IO.Compression.ZipFile]::OpenRead($temp)
    try {
        if (!$z.GetEntry('info.toml') -or !$z.GetEntry('Main.as') -or !$z.GetEntry('Catalog.json') -or !$z.GetEntry('Pages.json') -or ($z.Entries.FullName -notmatch '^(info\.toml|Pages\.json|Catalog\.json|[A-Za-z]+\.as)$')) { throw 'Unexpected files in package' }
    } finally { $z.Dispose() }
    Copy-Item -LiteralPath $temp -Destination $out -Force
} finally { Remove-Item -LiteralPath $temp }
Get-FileHash $out
