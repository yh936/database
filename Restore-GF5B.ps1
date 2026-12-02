[CmdletBinding()]
param([string]$Destination = (Join-Path $PSScriptRoot 'restored\GF5B'))
$ErrorActionPreference = 'Stop'
$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw | ConvertFrom-Json
if ($manifest.format -ne 1) { throw 'Unsupported manifest format.' }
$targetDirectory = [System.IO.Path]::GetFullPath($Destination)
New-Item -ItemType Directory -Path $targetDirectory -Force | Out-Null
foreach ($entry in $manifest.files) {
    if ([System.IO.Path]::GetFileName([string]$entry.name) -ne $entry.name) { throw 'Invalid file name in manifest.' }
    $target = Join-Path $targetDirectory $entry.name
    if (Test-Path -LiteralPath $target) {
        $existing = Get-Item -LiteralPath $target
        if ($existing.Length -eq $entry.bytes -and (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -eq $entry.sha256) {
            Write-Host "Already verified: $($entry.name)"
            continue
        }
        throw "Destination file already exists with different contents: $target"
    }
    foreach ($part in $entry.parts) {
        $partPath = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot $part.path))
        $repoRoot = [System.IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\') + '\'
        if (-not $partPath.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid part path.' }
        if (-not (Test-Path -LiteralPath $partPath -PathType Leaf)) { throw "Missing part: $($part.path). Run git lfs pull first." }
        if ((Get-Item -LiteralPath $partPath).Length -ne $part.bytes) { throw "Incomplete part: $($part.path). Run git lfs pull first." }
    }
    $temporary = $target + '.assembling'
    $output = [System.IO.File]::Open($temporary, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    try {
        foreach ($part in $entry.parts) {
            $inputStream = [System.IO.File]::OpenRead((Join-Path $PSScriptRoot $part.path))
            try { $inputStream.CopyTo($output, 8388608) } finally { $inputStream.Dispose() }
        }
    } finally { $output.Dispose() }
    if ((Get-Item -LiteralPath $temporary).Length -ne $entry.bytes) { throw "Restored size mismatch: $($entry.name)" }
    if ((Get-FileHash -LiteralPath $temporary -Algorithm SHA256).Hash -ne $entry.sha256) { throw "Restored SHA256 mismatch: $($entry.name)" }
    Move-Item -LiteralPath $temporary -Destination $target
    Write-Host "Restored and verified: $($entry.name)"
}
Write-Host "Completed: $targetDirectory"
