# Signs the patched app (ldid -S on the Pi) and packs it as a Cydia .deb (dpkg-deb, gzip so iOS 6's dpkg reads it).
#   .\tools\make-deb.ps1 [-Version 3.12-1]
# Needs build\NASA.app (tools\patch-binary.ps1) and ldid + dpkg-deb on the Pi. Output: packages\com.ios6.nasa_<ver>_iphoneos-arm.deb
param([string]$Version = '3.12-1')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$cfg = @{ host = '127.0.0.1'; user = 'your-user'; key = '~/.ssh/rpi'; remote = '/home/your-user/nasa-work' }
$cfgPath = Join-Path $PSScriptRoot 'local.json'
if (Test-Path $cfgPath) {
    $j = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($p in $j.PSObject.Properties) { $cfg[$p.Name] = $p.Value }
}
$target = "$($cfg.user)@$($cfg.host)"
$sshOpts = @('-i', $cfg.key, '-o', 'ConnectTimeout=20', '-o', 'BatchMode=yes')
function Invoke-Remote([string]$Command) {
    $ErrorActionPreference = 'Continue'   # ssh's stderr (warnings) must not become a terminating error
    & ssh @sshOpts $target $Command 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ } }
    if ($LASTEXITCODE) { throw "ssh failed ($LASTEXITCODE): $Command" }
}

$app = Join-Path $root 'build\NASA.app'
if (-not (Test-Path (Join-Path $app 'NASA'))) { throw "build\NASA.app is missing: run tools\patch-binary.ps1 first" }
$pkg = 'com.ios6.nasa'
$deb = "${pkg}_${Version}_iphoneos-arm.deb"
$control = @"
Package: $pkg
Name: NASA
Version: $Version
Architecture: iphoneos-arm
Description: The official NASA app of 2013 (3.12), revived: missions, images, videos, news, NASA TV and Third Rock Radio through a proxy
Maintainer: Developer
Author: NASA Ames Research Center
Section: Education
Priority: optional
Depends: firmware (>= 5.0), firmware (<< 11.0)
Tag: purpose::uikit
"@

$remote = "$($cfg.remote)/deb"
Invoke-Remote "sudo rm -rf '$remote' && mkdir -p '$remote/root/Applications' '$remote/root/DEBIAN'"
& scp @sshOpts -r $app "${target}:$remote/root/Applications/"
if ($LASTEXITCODE) { throw 'scp failed' }
$tmp = Join-Path $env:TEMP 'nasa-control'
[IO.File]::WriteAllText($tmp, $control.Replace("`r`n", "`n") + "`n", (New-Object Text.UTF8Encoding($false)))
& scp @sshOpts $tmp "${target}:$remote/root/DEBIAN/control"
if ($LASTEXITCODE) { throw 'scp failed' }
# scp from Windows gives the folders mode 700, which hides the app from SpringBoard (it runs as mobile): normalize
Invoke-Remote "cd '$remote' && find root -type d -exec chmod 755 {} + && find root -type f -exec chmod 644 {} + && chmod 755 root/Applications/NASA.app/NASA && ldid -S root/Applications/NASA.app/NASA && ldid -e root/Applications/NASA.app/NASA | head -c 300; echo; sudo chown -R 0:0 root; sudo chmod 755 root root/DEBIAN; sudo dpkg-deb -Zgzip -b root '$deb' && ls -la '$deb'"
New-Item -ItemType Directory -Force (Join-Path $root 'packages') | Out-Null
& scp @sshOpts "${target}:$remote/$deb" (Join-Path $root "packages\$deb")
if ($LASTEXITCODE) { throw 'scp failed' }
Write-Host "packages\$deb"
