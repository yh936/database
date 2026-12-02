[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$Destination,
  [string]$PartsDirectory,
  [string]$GitExe = 'git'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw | ConvertFrom-Json
if (-not $PartsDirectory) { $PartsDirectory = $Destination.TrimEnd('\') + '.parts' }
New-Item -ItemType Directory -Path $Destination -Force | Out-Null
New-Item -ItemType Directory -Path $PartsDirectory -Force | Out-Null
function Test-Content([string]$Path, [long]$Length, [string]$Sha256) {
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
  if ((Get-Item -LiteralPath $Path).Length -ne $Length) { return $false }
  return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() -eq $Sha256
}
$credentialRequest = "protocol=https`nhost=github.com`n`n"
$credentialLines = $credentialRequest | & $GitExe -c credential.interactive=never credential fill 2>$null
if ($LASTEXITCODE -ne 0) { throw 'GitHub authentication failed. Sign into Git Credential Manager first, or provide -GitExe with your git.exe path.' }
$token = $null
foreach ($line in $credentialLines) { if ($line.StartsWith('password=')) { $token = $line.Substring(9) } }
$credentialLines = $null
if (-not $token) { throw 'No GitHub credential was returned.' }
$client = New-Object System.Net.Http.HttpClient
$client.Timeout = [TimeSpan]::FromHours(6)
function New-Request([string]$Url, [string]$Accept) {
  $request = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Get, $Url)
  $request.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue('Bearer', $token)
  $request.Headers.UserAgent.ParseAdd('plane-ref-restore')
  $request.Headers.Accept.ParseAdd($Accept)
  return $request
}
$assets = @()
try {
  for ($page = 1; ; $page++) {
    $req = New-Request "https://api.github.com/repos/yh936/database/releases/466231129/assets?per_page=100&page=$page" 'application/vnd.github+json'
    try { $res = $client.SendAsync($req).GetAwaiter().GetResult(); try { $res.EnsureSuccessStatusCode() | Out-Null; $items = @($res.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json) } finally { $res.Dispose() } } finally { $req.Dispose() }
    $assets += $items
    if ($items.Count -lt 100) { break }
  }
  $assetMap = @{}
  foreach ($asset in $assets) { $assetMap[$asset.name] = $asset }
  function Receive-Asset([string]$Name, [long]$Length, [string]$Sha256) {
    $target = Join-Path $PartsDirectory $Name
    if (Test-Content $target $Length $Sha256) { Write-Host "Verified: $Name"; return $target }
    if (Test-Path -LiteralPath $target) { throw "Existing file does not match expected content: $target" }
    $asset = $assetMap[$Name]
    if (-not $asset -or [long]$asset.size -ne $Length) { throw "Missing release asset: $Name" }
    $temporary = $target + '.download'
    Write-Host "Downloading: $Name"
    $req = New-Request $asset.url 'application/octet-stream'
    try {
      $res = $client.SendAsync($req, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
      try {
        $res.EnsureSuccessStatusCode() | Out-Null
        $inputStream = $res.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
        $outputStream = [IO.File]::Open($temporary, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $inputStream.CopyTo($outputStream, 65536) } finally { $outputStream.Dispose(); $inputStream.Dispose() }
      } finally { $res.Dispose() }
    } finally { $req.Dispose() }
    if (-not (Test-Content $temporary $Length $Sha256)) { throw "Download SHA-256 mismatch: $Name" }
    [IO.File]::Move($temporary, $target)
    return $target
  }
  foreach ($file in $manifest.files) {
    $target = Join-Path $Destination $file.name
    if (Test-Content $target ([long]$file.size) $file.sha256) { Write-Host "Complete and verified: $($file.name)"; continue }
    if (Test-Path -LiteralPath $target) { throw "Destination file exists with different content: $target" }
    if ($file.parts) {
      $paths = @()
      foreach ($part in $file.parts) {
        if ($part.compression -eq 'gzip') { $paths += Receive-Asset $part.name ([long]$part.storedSize) $part.storedSha256 }
        else { $paths += Receive-Asset $part.name ([long]$part.size) $part.sha256 }
      }
      $temporary = $target + '.restoring'
      $outputStream = [IO.File]::Open($temporary, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)
      try {
        for ($partIndex = 0; $partIndex -lt $paths.Count; $partIndex++) {
          $inputStream = [IO.File]::OpenRead($paths[$partIndex])
          try {
            if ($file.parts[$partIndex].compression -eq 'gzip') {
              $gzip = New-Object IO.Compression.GZipStream($inputStream, [IO.Compression.CompressionMode]::Decompress, $true)
              try { $gzip.CopyTo($outputStream, 65536) } finally { $gzip.Dispose() }
            } else { $inputStream.CopyTo($outputStream, 65536) }
          } finally { $inputStream.Dispose() }
        }
      } finally { $outputStream.Dispose() }
      if (-not (Test-Content $temporary ([long]$file.size) $file.sha256)) { throw "Restored file SHA-256 mismatch: $($file.name)" }
      [IO.File]::Move($temporary, $target)
    } else {
      $download = Receive-Asset $file.assetName ([long]$file.size) $file.sha256
      [IO.File]::Copy($download, $target, $false)
    }
    Write-Host "Complete and verified: $($file.name)"
  }
  Write-Host "Restored all four files to $Destination"
} finally { $client.Dispose(); $token = $null }
