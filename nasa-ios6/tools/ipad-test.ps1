# Drives the NASA app on the jailbroken iPad (iOS 6) over SSH for a smoke test: launches it, waits, and prints the
# app's syslog lines (NSLog) of the last minutes. The app has no debug commands of its own; what it parses and where it
# fails shows up in the syslog ("JSON error", "Failed to save to data store", "AFerror", ...).
#   .\tools\ipad-test.ps1 -Launch -Wait 20
#   .\tools\ipad-test.ps1 -Log            # just the recent log lines
#   .\tools\ipad-test.ps1 -Kill
# The iPad's address lives in tools\local.json ("ipad") or -IPadHost; key ~/.ssh/ipad_ios6 (root).
param([switch]$Launch, [switch]$Kill, [switch]$Log, [int]$Wait = 15, [string]$IPadHost = '', [int]$Minutes = 10)
$ErrorActionPreference = 'Continue'
$cfgPath = Join-Path $PSScriptRoot 'local.json'
if (-not $IPadHost -and (Test-Path $cfgPath)) { try { $IPadHost = (Get-Content $cfgPath -Raw | ConvertFrom-Json).ipad } catch {} }
if (-not $IPadHost) { throw 'no iPad address: tools\local.json {"ipad": "..."} or -IPadHost' }
$o = @('-i', (Join-Path $env:USERPROFILE '.ssh\ipad_ios6'), '-oHostKeyAlgorithms=+ssh-rsa', '-oStrictHostKeyChecking=accept-new', '-oConnectTimeout=10', '-oBatchMode=yes', '-oLogLevel=ERROR')
function Invoke-IPad([string]$cmd) { & ssh.exe @o "root@$IPadHost" $cmd 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ } } }

if ($Kill) { Invoke-IPad "killall NASA 2>/dev/null; echo killed" }
if ($Launch) {
    # the app registers only the Facebook SDK scheme; opening it launches the app
    Invoke-IPad "killall NASA 2>/dev/null; sleep 1; uiopen 'fb371759855637://'; sleep $Wait; echo launched"
}
if ($Log -or $Launch) {
    # the syslog on the iPad is huge; sed prints only lines of the app, the last $Minutes minutes by the hour:minute prefix
    $now = Get-Date
    $pat = (0..$Minutes | ForEach-Object { $now.AddMinutes(-$_).ToString('MMM d HH:mm').Replace('  ', ' ') }) -join '\|'
    Invoke-IPad "grep -a 'NASA\[' /var/log/syslog | grep -a '$pat' | sed -e :a -e '`$q;N;201,`$D;ba'"
}
