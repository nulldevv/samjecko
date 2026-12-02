<#
.SYNOPSIS
Create final release package for iOS 6 Modern Features
#>

param()

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\path\to\newfeatures-ios6"
$WslProjectPath = "/path/to/newfeatures-ios6"
$TheosPath = "/path/to/theos"

Write-Host "=== Creating Release Package ===" -ForegroundColor Cyan

wsl.exe -- bash -lc "export THEOS='$TheosPath'; cd '$WslProjectPath'; make clean; make package FINALPACKAGE=1 messages=yes"

# Copy to Windows packages folder
wsl.exe -- bash -lc "mkdir -p '$WslProjectPath/packages'; cp -f '$WslProjectPath/.theos/packages/'*.deb '$WslProjectPath/packages/' 2>/dev/null || true"

$packages = Get-ChildItem "$ProjectRoot\packages\*.deb" -ErrorAction SilentlyContinue
if ($packages) {
    Write-Host "Release packages:" -ForegroundColor Green
    foreach ($pkg in $packages) {
        Write-Host "  $($pkg.Name) - $([math]::Round($pkg.Length/1024, 1)) KB" -ForegroundColor Gray
    }
    
    # Verify package
    $latest = $packages | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    Write-Host ""
    Write-Host "Verifying $($latest.Name)..." -ForegroundColor Yellow
    
    $verify = wsl.exe -- bash -lc "dpkg-deb -I '$WslProjectPath/packages/$($latest.Name)'"
    Write-Host $verify -ForegroundColor Gray
    
    $contents = wsl.exe -- bash -lc "dpkg-deb -c '$WslProjectPath/packages/$($latest.Name)'"
    Write-Host $contents -ForegroundColor Gray
}

Write-Host "=== Package Complete ===" -ForegroundColor Cyan