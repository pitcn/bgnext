param([Parameter(Mandatory = $true)][string]$PackagePath)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $PackagePath).Path)
try {
    $files = @($archive.Entries | Where-Object { $_.Name })
    $retired = @($files | Where-Object { $_.FullName -match '(?i)ItemLibrary|item[-_]library' })
    if ($retired.Count) { throw "Retired catalog files remain in package: $($retired.FullName -join ', ')" }
    $toc = $archive.GetEntry('BGNext/BGNext.toc')
    if (-not $toc) { throw 'Packaged BGNext.toc is missing' }
    $reader = [IO.StreamReader]::new($toc.Open())
    try { $text = $reader.ReadToEnd() } finally { $reader.Dispose() }
    if ($text -match '(?i)ItemLibrary') { throw 'Packaged TOC still loads the retired catalog' }
    foreach ($path in @('Core/DB/DB_Loot_Forever.lua', 'Core/Module/Trade.lua',
        'Core/Module/ClearBiaoGe.lua', 'Core/BGNext/WishlistUI.lua', 'Core/Module/ItemLib.lua')) {
        if (-not $archive.GetEntry("BGNext/$path")) { throw "Required core file missing: $path" }
    }
    Write-Output "PASS retired catalog absent; TOC clean; core modules present; files=$($files.Count)"
} finally {
    $archive.Dispose()
}
