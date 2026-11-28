<#
.SYNOPSIS
  Builds release packages of Briscola into release/.

.DESCRIPTION
  release/briscola.love         runs anywhere LOVE 11.5 is installed
  release/briscola-win64.zip    standalone Windows build (fused briscola.exe + LOVE's DLLs)

  The .love holds only main.lua, conf.lua and src/ (no tests or docs), with main.lua at
  the zip root and forward-slash paths, as LOVE requires.

.PARAMETER LovePath
  Folder containing love.exe and its DLLs (default: C:\Program Files\LOVE).

.PARAMETER LoveOnly
  Build just the .love file, skipping the Windows build.

.PARAMETER SkipTests
  Skip the rules tests that run before packaging.

.EXAMPLE
  ./build.ps1
  ./build.ps1 -LoveOnly
  ./build.ps1 -LovePath D:\Tools\love-11.5-win64
#>
param(
  [string]$LovePath = "C:\Program Files\LOVE",
  [switch]$LoveOnly,
  [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = $PSScriptRoot
$out = Join-Path $root "release"
$loveFile = Join-Path $out "briscola.love"

if (-not $SkipTests) {
  $lovec = Join-Path $LovePath "lovec.exe"
  if (-not (Test-Path $lovec)) { throw "lovec.exe not found in '$LovePath' (use -LovePath or -SkipTests)" }
  Write-Host "Running tests..."
  & $lovec $root --test --games=50 | Select-String -Pattern "passed|FAIL" | ForEach-Object { "  $_" }
  if ($LASTEXITCODE -ne 0) { throw "Tests failed (exit code $LASTEXITCODE); nothing was packaged" }
}

if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory -Force $out | Out-Null

# --- briscola.love ---------------------------------------------------------
$files = @("main.lua", "conf.lua") | ForEach-Object { Get-Item (Join-Path $root $_) }
$files += Get-ChildItem -Path (Join-Path $root "src") -Recurse -File

$zip = [System.IO.Compression.ZipFile]::Open($loveFile, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($f in $files) {
    $entry = $f.FullName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $entry, "Optimal") | Out-Null
  }
} finally { $zip.Dispose() }
Write-Host ("Built {0} ({1} files, {2:N0} KB)" -f $loveFile, $files.Count, ((Get-Item $loveFile).Length / 1KB))

if ($LoveOnly) { return }

# --- standalone Windows build -------------------------------------------------
$loveExe = Join-Path $LovePath "love.exe"
if (-not (Test-Path $loveExe)) { throw "love.exe not found in '$LovePath' (use -LovePath, or -LoveOnly)" }

$stage = Join-Path $out "briscola"
New-Item -ItemType Directory -Force $stage | Out-Null

# fuse: love.exe with the .love appended
$exe = [System.IO.File]::Create((Join-Path $stage "briscola.exe"))
try {
  foreach ($part in @($loveExe, $loveFile)) {
    $in = [System.IO.File]::OpenRead($part)
    try { $in.CopyTo($exe) } finally { $in.Dispose() }
  }
} finally { $exe.Dispose() }

Copy-Item (Join-Path $LovePath "*.dll") $stage
Copy-Item (Join-Path $LovePath "license.txt") $stage   # LOVE's license asks for this
Copy-Item (Join-Path $root "README.md") $stage

$winZip = Join-Path $out "briscola-win64.zip"
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $winZip, "Optimal", $true)
Write-Host ("Built {0} ({1:N0} KB)" -f $winZip, ((Get-Item $winZip).Length / 1KB))
Write-Host "Unzipped folder: $stage"
