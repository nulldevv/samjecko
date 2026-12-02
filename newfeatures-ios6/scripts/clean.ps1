<#
.SYNOPSIS
Clean build artifacts for iOS 6 Modern Features
#>

param()

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\path\to\newfeatures-ios6"
$WslProjectPath = "/path/to/newfeatures-ios6"
$TheosPath = "/path/to/theos"

Write-Host "=== Cleaning iOS 6 Modern Features ===" -ForegroundColor Cyan

wsl.exe -- bash -lc "export THEOS='$TheosPath'; cd '$WslProjectPath'; make clean"

# Also clean Windows packages folder
if (Test-Path "$ProjectRoot\packages") {
    Remove-Item "$ProjectRoot\packages\*.deb" -Force -ErrorAction SilentlyContinue
    Write-Host "Cleaned Windows packages folder" -ForegroundColor Gray
}

Write-Host "Clean complete" -ForegroundColor Green