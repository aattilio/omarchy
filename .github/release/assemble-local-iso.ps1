$ErrorActionPreference = 'Stop'

$baseUrl = 'https://github.com/aattilio/os/releases/latest/download'
$output = Join-Path (Get-Location) 'omarchy-local.iso'
$workDir = Join-Path ([System.IO.Path]::GetTempPath()) ("omarchy-local-iso-" + [guid]::NewGuid().ToString('N'))

if (Test-Path -LiteralPath $output) {
  throw "Output already exists: $output. Move it or rename it before assembling the ISO."
}

New-Item -ItemType Directory -Path $workDir | Out-Null

try {
  Invoke-WebRequest -UseBasicParsing -Uri "$baseUrl/omarchy-local.iso.parts" -OutFile (Join-Path $workDir 'parts')
  Invoke-WebRequest -UseBasicParsing -Uri "$baseUrl/omarchy-local.iso.sha256" -OutFile (Join-Path $workDir 'sha256')

  $parts = Get-Content -LiteralPath (Join-Path $workDir 'parts')
  if ($parts.Count -eq 0) {
    throw 'The release has no ISO parts.'
  }

  $outputStream = [System.IO.File]::Open((Join-Path $workDir 'omarchy-local.iso'), [System.IO.FileMode]::CreateNew)
  try {
    foreach ($part in $parts) {
      if ($part -notmatch '^omarchy-local\.iso\.part-[0-9]{2}$') {
        throw "Invalid ISO part name in release manifest: $part"
      }

      $partPath = Join-Path $workDir $part
      Invoke-WebRequest -UseBasicParsing -Uri "$baseUrl/$part" -OutFile $partPath
      $partStream = [System.IO.File]::OpenRead($partPath)
      try {
        $partStream.CopyTo($outputStream)
      } finally {
        $partStream.Dispose()
      }
    }
  } finally {
    $outputStream.Dispose()
  }

  $expectedHash = ((Get-Content -LiteralPath (Join-Path $workDir 'sha256') -Raw).Trim() -split '\s+')[0]
  $actualHash = (Get-FileHash -LiteralPath (Join-Path $workDir 'omarchy-local.iso') -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($actualHash -ne $expectedHash.ToLowerInvariant()) {
    throw "ISO checksum mismatch. Expected $expectedHash, got $actualHash."
  }

  Move-Item -LiteralPath (Join-Path $workDir 'omarchy-local.iso') -Destination $output
  Write-Output "Assembled and verified ISO: $output"
} finally {
  Remove-Item -LiteralPath $workDir -Recurse -Force -ErrorAction SilentlyContinue
}
