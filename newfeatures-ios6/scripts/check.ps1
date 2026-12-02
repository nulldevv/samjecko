<#
.SYNOPSIS
Verify build artifacts and environment for iOS 6 Modern Features
#>

param()

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\path\to\newfeatures-ios6"
$WslProjectPath = "/path/to/newfeatures-ios6"
$TheosPath = "/path/to/theos"
$SdkPath = "$TheosPath/sdks/iPhoneOS6.1.sdk"

Write-Host "=== Environment Check ===" -ForegroundColor Cyan

# Check Theos
$theosCheck = wsl.exe -- bash -lc "test -f '$TheosPath/makefiles/common.mk' && echo 'OK' || echo 'MISSING'"
Write-Host "Theos: $theosCheck" -ForegroundColor ($theosCheck -match 'OK' ? 'Green' : 'Red')

# Check SDK
$sdkCheck = wsl.exe -- bash -lc "test -f '$SdkPath/SDKSettings.plist' && echo 'OK' || echo 'MISSING'"
Write-Host "SDK: $sdkCheck" -ForegroundColor ($sdkCheck -match 'OK' ? 'Green' : 'Red')

# Run SDK validation
Write-Host ""
Write-Host "Running SDK validation..." -ForegroundColor Yellow
wsl.exe -- bash -lc "export THEOS='$TheosPath'; '$TheosPath/../scripts/check-sdk.sh' '$SdkPath'"

# Check project structure
Write-Host ""
Write-Host "Project structure:" -ForegroundColor Yellow
$structure = wsl.exe -- bash -lc "cd '$WslProjectPath'; find . -maxdepth 3 -type f \( -name '*.m' -o -name '*.h' -o -name '*.x' -o -name '*.plist' -o -name 'Makefile' -o -name 'control' \) | head -30 | sort"
Write-Host $structure -ForegroundColor Gray

# Check existing packages
Write-Host ""
Write-Host "Existing packages:" -ForegroundColor Yellow
$packages = Get-ChildItem "$ProjectRoot\packages\*.deb" -ErrorAction SilentlyContinue
if ($packages) {
    foreach ($pkg in $packages) {
        Write-Host "  $($pkg.Name) - $([math]::Round($pkg.Length/1024, 1)) KB" -ForegroundColor Gray
    }
} else {
    Write-Host "  None" -ForegroundColor Gray
}

Write-Host ""
Write-Host "=== Check Complete ===" -ForegroundColor Cyan