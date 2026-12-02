<#
.SYNOPSIS
Deploy package to iOS 6 device via SSH

.DESCRIPTION
Copies the latest .deb package to the iPad and installs it via dpkg
#>

param(
    [string]$Ip = "device.example.invalid",
    [string]$User = "root",
    [string]$KeyPath = "/path/to/your/ssh-key",
    [switch]$Respring,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\path\to\newfeatures-ios6"
$WslProjectPath = "/path/to/newfeatures-ios6"

Write-Host "=== Deploy to iOS 6 Device ===" -ForegroundColor Cyan
Write-Host "Target: $User@$Ip" -ForegroundColor Gray

# Find latest package
$packages = Get-ChildItem "$ProjectRoot\packages\*.deb" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
if (-not $packages) {
    Write-Error "No packages found. Run build.ps1 -Package first."
    exit 1
}

$latest = $packages[0]
Write-Host "Package: $($latest.Name)" -ForegroundColor Green

# Copy to device
Write-Host "Copying to device..." -ForegroundColor Yellow
$scpCmd = "scp -O -o HostKeyAlgorithms=+ssh-rsa -i '$KeyPath' '$WslProjectPath/packages/$($latest.Name)' $User@$Ip:/var/root/"
$scpResult = wsl.exe -- bash -lc $scpCmd

if ($LASTEXITCODE -ne 0) {
    Write-Error "SCP failed!"
    Write-Host $scpResult -ForegroundColor Red
    exit 1
}
Write-Host "Copy successful" -ForegroundColor Green

# Install on device
Write-Host "Installing via dpkg..." -ForegroundColor Yellow
$installCmd = "ssh -o HostKeyAlgorithms=+ssh-rsa -i '$KeyPath' $User@$Ip 'dpkg -i /var/root/$($latest.Name)'"
$installResult = wsl.exe -- bash -lc $installCmd

if ($LASTEXITCODE -ne 0) {
    Write-Error "Installation failed!"
    Write-Host $installResult -ForegroundColor Red
    exit 1
}
Write-Host "Installation successful" -ForegroundColor Green
Write-Host $installResult -ForegroundColor Gray

# Respring if requested
if ($Respring) {
    Write-Host "Respringing SpringBoard..." -ForegroundColor Yellow
    $respringCmd = "ssh -o HostKeyAlgorithms=+ssh-rsa -i '$KeyPath' $User@$Ip 'killall SpringBoard'"
    $respringResult = wsl.exe -- bash -lc $respringCmd
    Write-Host "Respring command sent" -ForegroundColor Green
}

Write-Host "=== Deploy Complete ===" -ForegroundColor Cyan
Write-Host "Note: Check device for PreferenceLoader entry in Settings.app" -ForegroundColor Yellow