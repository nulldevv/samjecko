<# 
.SYNOPSIS
Build script for iOS 6 Modern Features tweak via WSL

.DESCRIPTION
Builds the Theos project in WSL Ubuntu and copies the resulting .deb to the Windows packages folder
#>

param(
    [switch]$Clean,
    [switch]$Package,
    [switch]$Final
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\path\to\newfeatures-ios6"
$WslProjectPath = "/path/to/newfeatures-ios6"
$TheosPath = "/path/to/theos"
$SdkPath = "$TheosPath/sdks/iPhoneOS6.1.sdk"

Write-Host "=== iOS 6 Modern Features Build Script ===" -ForegroundColor Cyan
Write-Host "Project: $ProjectRoot" -ForegroundColor Gray

# Verify WSL is available
try {
    wsl.exe --status | Out-Null
} catch {
    Write-Error "WSL not available. Please install WSL and Ubuntu."
    exit 1
}

# Verify Theos
$theosCheck = wsl.exe -- bash -lc "test -f '$TheosPath/makefiles/common.mk' && echo 'OK' || echo 'MISSING'"
if ($theosCheck -notmatch 'OK') {
    Write-Error "Theos not found at $TheosPath"
    exit 1
}
Write-Host "Theos: OK" -ForegroundColor Green

# Verify SDK
$sdkCheck = wsl.exe -- bash -lc "test -f '$SdkPath/SDKSettings.plist' && echo 'OK' || echo 'MISSING'"
if ($sdkCheck -notmatch 'OK') {
    Write-Error "iOS 6.1 SDK not found at $SdkPath"
    exit 1
}
Write-Host "SDK: OK" -ForegroundColor Green

# Run SDK check script
Write-Host "Running SDK validation..." -ForegroundColor Yellow
wsl.exe -- bash -lc "export THEOS='$TheosPath'; '$TheosPath/../scripts/check-sdk.sh' '$SdkPath'"

# Change to project directory in WSL
$cdCmd = "cd '$WslProjectPath'"

if ($Clean) {
    Write-Host "Cleaning..." -ForegroundColor Yellow
    wsl.exe -- bash -lc "export THEOS='$TheosPath'; $cdCmd; make clean"
    Write-Host "Clean OK" -ForegroundColor Green
}

$buildCmd = "make all messages=yes"
if ($Package -or $Final) {
    $buildCmd = "make package messages=yes"
    if ($Final) {
        $buildCmd = "make package FINALPACKAGE=1 messages=yes"
    }
}

Write-Host "Building..." -ForegroundColor Yellow
Write-Host "Command: $buildCmd" -ForegroundColor Gray

$result = wsl.exe -- bash -lc "export THEOS='$TheosPath'; $cdCmd; $buildCmd"

if ($LASTEXITCODE -ne 0) {
    Write-Error "Build failed!"
    Write-Host $result -ForegroundColor Red
    exit 1
}

Write-Host "Build successful!" -ForegroundColor Green

# Copy packages to Windows folder
if ($Package -or $Final) {
    Write-Host "Copying packages..." -ForegroundColor Yellow
    wsl.exe -- bash -lc "mkdir -p '$WslProjectPath/packages'; cp -f '$WslProjectPath/.theos/packages/'*.deb '$WslProjectPath/packages/' 2>/dev/null || cp -f '$WslProjectPath/packages/'*.deb '$WslProjectPath/packages/' 2>/dev/null || true"
    
    $packages = Get-ChildItem "$ProjectRoot\packages\*.deb" -ErrorAction SilentlyContinue
    if ($packages) {
        Write-Host "Packages created:" -ForegroundColor Green
        foreach ($pkg in $packages) {
            Write-Host "  $($pkg.Name) - $([math]::Round($pkg.Length/1024, 1)) KB" -ForegroundColor Gray
        }
    }
}

# Verify binary architecture
$dylibPath = "$WslProjectPath/.theos/obj/debug/armv7/IOS6ModernFeatures.dylib"
$verify = wsl.exe -- bash -lc "file '$dylibPath' 2>/dev/null || file '$WslProjectPath/.theos/_/Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures.dylib' 2>/dev/null || echo 'NOT_FOUND'"
if ($verify -match 'armv7') {
    Write-Host "Binary architecture: ARMv7 confirmed" -ForegroundColor Green
} elseif ($verify -match 'NOT_FOUND') {
    Write-Host "Warning: Could not locate built dylib for verification" -ForegroundColor Yellow
} else {
    Write-Host "Binary check: $verify" -ForegroundColor Yellow
}

Write-Host "=== Build Complete ===" -ForegroundColor Cyan