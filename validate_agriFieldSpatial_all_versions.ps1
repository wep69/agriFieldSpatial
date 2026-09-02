param(
  [string]$Base = "D:\afs_validate",
  [switch]$SkipR,
  [switch]$SkipBuildCheck
)

$ErrorActionPreference = "Stop"

$matrix = @(
  @{v="0.1.0"; exp=17; fn=9;  cls=8; vig=2;  zip="a2d85c4cc7bd3fbf3a9392f4edc12b43cfba2cf92b93b0562cf5ca05928a170b"},
  @{v="0.2.0"; exp=26; fn=18; cls=8; vig=3;  zip="5eabde8bcdfb5a72a18910a545175ef5dd80752bfee64b4d5536fb1204ea2b76"},
  @{v="0.3.0"; exp=34; fn=26; cls=8; vig=4;  zip="11e14acccd88ca2a4fb4b27054f28862a3efa493070b98aa11ca7ddf24b9d64a"},
  @{v="0.4.0"; exp=41; fn=33; cls=8; vig=6;  zip="aff3e48ae03b679f886a334930f476e2f99e8fc8e55d0474706c8fe7f7564081"},
  @{v="0.5.0"; exp=52; fn=44; cls=8; vig=10; zip="c32fcc0a20da221793314d8eebbeea1c0e73d4e6d5b52af1eb907e5398b113a6"},
  @{v="0.6.0"; exp=60; fn=52; cls=8; vig=12; zip="847710851e96e77a80c7381cae2750196820e8165be5f0e391a7eff2034402c9"},
  @{v="0.7.0"; exp=70; fn=62; cls=8; vig=14; zip="1a629aefbf087e39ddb2ba5f5dcf99244f1e913926fdc27c076a6c1968f5547c"},
  @{v="0.8.0"; exp=73; fn=65; cls=8; vig=15; zip="3bb028e19a2f5f87983e0dff3f260939194cbb3d56d42999f7d22449eec2145b"},
  @{v="0.9.0"; exp=83; fn=75; cls=8; vig=18; zip="d6d2c239f58f28a0c95c37d31850a0f92b2fa6f01583046707b4e43a7c044595"},
  @{v="1.0.0"; exp=83; fn=75; cls=8; vig=18; zip="04c88433c97ad8c5efd97186e031dd2a57c189dffa944bedf5daad23b8ed7238"}
)

$archives = Join-Path $Base "archives"
$extracted = Join-Path $Base "extracted"
$builds = Join-Path $Base "builds"
$checks = Join-Path $Base "checks"
$logs = Join-Path $Base "logs"
$scripts = Join-Path $Base "scripts"

foreach ($p in @($archives,$extracted,$builds,$checks,$logs,$scripts)) {
  New-Item -ItemType Directory -Force $p | Out-Null
}

$helper = Join-Path $scripts "validate_agriFieldSpatial_version.R"
if (-not $SkipR -and -not (Test-Path $helper)) {
  throw "Copy validate_agriFieldSpatial_version.R to $helper before running this script."
}

foreach ($m in $matrix) {
  $v = $m.v
  Write-Host "`n============================================================" -ForegroundColor Cyan
  Write-Host "Validating agriFieldSpatial $v" -ForegroundColor Cyan
  Write-Host "============================================================" -ForegroundColor Cyan

  $zip = Join-Path $archives "agriFieldSpatial_${v}_source_snapshot.zip"
  if (-not (Test-Path $zip)) { throw "Missing archive: $zip" }

  $hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
  if ($hash -ne $m.zip) {
    throw "SHA256 mismatch for $zip`nExpected: $($m.zip)`nFound:    $hash"
  }
  Write-Host "SHA256: PASS" -ForegroundColor Green

  $dest = Join-Path $extracted $v
  Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force $dest | Out-Null
  Expand-Archive $zip -DestinationPath $dest
  $src = Join-Path $dest "agriFieldSpatial"
  if (-not (Test-Path (Join-Path $src "DESCRIPTION"))) { throw "Invalid extracted tree: $src" }

  Push-Location $src
  try {
    & py ".\tools\static_validate.py"
    if ($LASTEXITCODE -ne 0) { throw "Static validation failed for $v" }

    if ($v -eq "1.0.0" -and (Test-Path ".\tools\static_validate_1.0.0.py")) {
      & py ".\tools\static_validate_1.0.0.py"
      if ($LASTEXITCODE -ne 0) { throw "Consolidated static validation failed for $v" }
    }

    if ([version]$v -ge [version]"0.3.0") {
      $num = ".\tools\numerical_fixture_check_${v}.py"
      if (Test-Path $num) {
        & py $num
        if ($LASTEXITCODE -ne 0) { throw "Numerical fixture failed for $v" }
      }
    }

    if (-not $SkipR) {
      & Rscript $helper $src $v $m.exp $m.fn $m.cls $m.vig
      if ($LASTEXITCODE -ne 0) { throw "R helper validation failed for $v" }
    }
  }
  finally {
    Pop-Location
  }

  if (-not $SkipR -and -not $SkipBuildCheck) {
    $buildDir = Join-Path $builds $v
    $checkDir = Join-Path $checks $v
    New-Item -ItemType Directory -Force $buildDir | Out-Null
    Remove-Item $checkDir -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force $checkDir | Out-Null

    Push-Location $dest
    try {
      & R CMD build agriFieldSpatial
      if ($LASTEXITCODE -ne 0) { throw "R CMD build failed for $v" }
      $tar = Join-Path $dest "agriFieldSpatial_${v}.tar.gz"
      if (-not (Test-Path $tar)) { throw "Expected R-built tarball not found: $tar" }
      Copy-Item $tar $buildDir -Force
    }
    finally { Pop-Location }

    $tarBuild = Join-Path $buildDir "agriFieldSpatial_${v}.tar.gz"
    Push-Location $checkDir
    try {
      & R CMD check --as-cran $tarBuild
      if ($LASTEXITCODE -ne 0) { throw "R CMD check returned non-zero for $v" }
    }
    finally { Pop-Location }

    $checkLog = Join-Path $checkDir "agriFieldSpatial.Rcheck\00check.log"
    if (-not (Test-Path $checkLog)) { throw "00check.log not found for $v" }
    $statusLine = Select-String -Path $checkLog -Pattern '^Status:' | Select-Object -Last 1
    if ($null -ne $statusLine) {
      Write-Host $statusLine.Line
      if ($statusLine.Line -match 'ERROR|WARNING') {
        throw "R CMD check has ERROR/WARNING for $v. Inspect $checkLog"
      }
      if ($statusLine.Line -match 'NOTE') {
        Write-Warning "R CMD check has NOTE(s) for $v. Inspect and document them before promotion."
      }
    }

    $formalHash = (Get-FileHash $tarBuild -Algorithm SHA256).Hash
    $formalHash | Out-File (Join-Path $logs "R_build_SHA256_${v}.txt")
  }

  Write-Host "Version $v: automated sequence completed" -ForegroundColor Green
}

Write-Host "`nAll requested versions completed. Inspect every 00check.log before declaring release validation." -ForegroundColor Yellow
