# Build distributable .rbz packages (an .rbz is a ZIP with forward-slash paths).
# Usage: powershell -File scripts/build_rbz.ps1
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null

# Read version from OpenSketchUp_Registry.rb
$regRoot = Join-Path $root 'registry_extension\OpenSketchUp_Registry.rb'
$versionMatch = Select-String -Path $regRoot -Pattern "extension\.version\s*=\s*['""]([^'""]+)['""]"
if (-not $versionMatch) { throw "Could not find extension.version in $regRoot" }
$version = $versionMatch.Matches[0].Groups[1].Value

$rbz = Join-Path $dist "OpenSketchUp_Registry_v$version.rbz"
if (Test-Path $rbz) { Remove-Item $rbz -Force }

# Write ZIP entries with '/' separators so macOS SketchUp extracts folders properly
$regDir = Join-Path $root 'registry_extension'
$archive = [System.IO.Compression.ZipFile]::Open($rbz, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  $files = @(
    Get-Item $regRoot
    Get-ChildItem -Path (Join-Path $regDir 'OpenSketchUp_Registry') -Recurse -File
  )
  foreach ($file in $files) {
    $relPath = $file.FullName.Substring($regDir.Length + 1).Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
      $archive, $file.FullName, $relPath, [System.IO.Compression.CompressionLevel]::Optimal
    ) | Out-Null
  }
} finally {
  $archive.Dispose()
}

Write-Output "Built $rbz"
