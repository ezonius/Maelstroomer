param(
    [string]$OutputDirectory = "dist"
)

$ErrorActionPreference = "Stop"

$root = $PSScriptRoot

if (-not [System.IO.Path]::IsPathRooted($OutputDirectory)) {
    $OutputDirectory = Join-Path $root $OutputDirectory
}

$info = Get-Content (Join-Path $root "info.json") -Raw | ConvertFrom-Json
$version = $info.version
$stage = Join-Path $OutputDirectory "Maelstroomer"
$archive = Join-Path $OutputDirectory "Maelstroomer-$version.zip"

New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null

if (Test-Path $stage) {
    Remove-Item $stage -Recurse -Force
}

New-Item -ItemType Directory -Path $stage -Force | Out-Null

foreach ($item in @("Maelstroomer.mod", "info.json", "README.md", "LICENSE", "scripts")) {
    Copy-Item (Join-Path $root $item) (Join-Path $stage $item) -Recurse
}

if (Test-Path $archive) {
    Remove-Item $archive -Force
}

try {
    Compress-Archive -Path $stage -DestinationPath $archive
}
finally {
    if (Test-Path $stage) {
        Remove-Item $stage -Recurse -Force
    }
}

Write-Host "Created $archive"
