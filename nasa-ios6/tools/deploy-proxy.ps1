# Uploads the proxy to the Pi, installs/restarts it as a systemd service (venv, no Docker) and installs the nginx
# server block.
#   .\tools\deploy-proxy.ps1            # proxy + nginx
#   .\tools\deploy-proxy.ps1 -NoNginx   # proxy only
# Settings (optional) in tools\local.json: { "host": "127.0.0.1", "user": "your-user", "key": "~/.ssh/rpi" }
# Why no Docker: building an image on the Pi's USB stick rebooted the Pi twice (2026-10-14); a venv with two wheels is light.
param([switch]$NoNginx)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$cfg = @{ host = '127.0.0.1'; user = 'your-user'; key = '~/.ssh/rpi'; remote = '/home/your-user/nasa'; nginxConf = '/home/your-user/nginx/conf.d' }
$cfgPath = Join-Path $PSScriptRoot 'local.json'
if (Test-Path $cfgPath) {
    $j = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($p in $j.PSObject.Properties) { $cfg[$p.Name] = $p.Value }
}
$target = "$($cfg.user)@$($cfg.host)"
$keyPath = $cfg.key -replace '^~', $env:USERPROFILE
$sshOpts = @('-i', $keyPath, '-o', 'ConnectTimeout=20', '-o', 'BatchMode=yes')
function Invoke-Remote([string]$Command) {
    $ErrorActionPreference = 'Continue'   # ssh's stderr (warnings) must not become a terminating error
    & ssh @sshOpts $target $Command 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ } }
    if ($LASTEXITCODE) { throw "ssh failed ($LASTEXITCODE): $Command" }
}
function Invoke-RemoteScript([string]$Path) {
    # cmd does the redirect: a PowerShell pipe into ssh would prepend a UTF-8 BOM
    $tmp = Join-Path $env:TEMP ('nasa-' + [guid]::NewGuid().ToString('n') + '.sh')
    [IO.File]::WriteAllText($tmp, ([IO.File]::ReadAllText($Path)).Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding($false)))
    try { cmd /c "ssh -i `"$keyPath`" -oBatchMode=yes -oConnectTimeout=20 $target bash -s < `"$tmp`" 2>&1" | ForEach-Object { "$_" } }
    finally { Remove-Item $tmp -ErrorAction SilentlyContinue }
}
function Copy-Remote([string[]]$Paths, [string]$Dest) {
    $ErrorActionPreference = 'Continue'
    & scp @sshOpts -r @Paths "${target}:$Dest" 2>&1 | ForEach-Object { if ($_ -is [Management.Automation.ErrorRecord]) { $_.Exception.Message } else { $_ } }
    if ($LASTEXITCODE) { throw "scp failed: $Dest" }
}

Invoke-Remote "mkdir -p '$($cfg.remote)/cache'"
Copy-Remote @((Join-Path $root 'proxy\nasa_proxy.py'), (Join-Path $root 'proxy\assets')) "$($cfg.remote)/"
Invoke-Remote "sed -i 's/\r`$//' '$($cfg.remote)/nasa_proxy.py'"
Invoke-RemoteScript (Join-Path $PSScriptRoot 'pi-install.sh')
if (-not $NoNginx) {
    Copy-Remote @((Join-Path $root 'nginx\nasa.conf')) "$($cfg.nginxConf)/nasa.conf"
    Invoke-Remote "sed -i 's/\r`$//' '$($cfg.nginxConf)/nasa.conf' && docker exec nginx nginx -t && docker exec nginx nginx -s reload"
}
Invoke-Remote "curl -s -m 10 -H 'Host: nasa.example.com' http://127.0.0.1/health; echo"
Write-Host 'deployed'
