# Build distributable .rbz packages (an .rbz is just a ZIP).
# Usage: powershell -File scripts/build_rbz.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null

# --- Registry extension ---
$staging = Join-Path $env:TEMP 'osf_rbz_staging'
Remove-Item -Recurse -Force $staging -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $staging | Out-Null
Copy-Item (Join-Path $root 'registry_extension\OpenSketchUp_Registry.rb') $staging
Copy-Item -Recurse (Join-Path $root 'registry_extension\OpenSketchUp_Registry') $staging

$zip = Join-Path $dist 'OpenSketchUp_Registry_v0.3.0.zip'
$rbz = [System.IO.Path]::ChangeExtension($zip, '.rbz')
Compress-Archive -Path "$staging\*" -DestinationPath $zip -Force
Move-Item $zip $rbz -Force
Remove-Item -Recurse -Force $staging
Write-Output "Built $rbz"
