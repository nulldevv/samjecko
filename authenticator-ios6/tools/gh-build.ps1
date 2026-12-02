# Waits for the latest GitHub Actions run, prints errors on failure, downloads the packages on success
# (both builds: armv7 for iOS 5-10 and arm64 for iOS 14-17) and optionally installs them over SSH:
# the armv7 IPA/deb on the iPad, the arm64 deb on the iPhone (rootless jailbreak).
# Usage: .\tools\gh-build.ps1 [-Repo owner/name] [-Token ghp_xxx] [-Trigger] [-Download] [-Install] [-IPadHost <address>]
#                             [-InstallIPhone] [-IPhoneHost <address>] [-Arch all|armv7|arm64] [-HeadSha <commit>]
param(
    [string]$Repo = '',
    [string]$Token = $env:GH_TOKEN,
    [string]$Branch = '',
    [switch]$Trigger,
    [switch]$Download,
    [switch]$Install,
    [switch]$InstallIPhone,
    [string]$IPadHost = '',
    [string]$IPhoneHost = '',
    [ValidateSet('all', 'armv7', 'arm64')][string]$Arch = 'all',
    [string]$OutDir = '',
    [int]$TimeoutSec = 1800,
    [long]$AfterRunId = 0,
    [string]$HeadSha = ''
)

$AppName = 'Authenticator'

$ErrorActionPreference = 'Stop'
if (-not $OutDir) { $OutDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'packages' }
$localCfg = Join-Path $PSScriptRoot 'local.json'
if (Test-Path $localCfg) {
    $cfg = Get-Content $localCfg -Raw | ConvertFrom-Json
    if (-not $Repo -and $cfg.repo) { $Repo = $cfg.repo }
    if (-not $Token -and $cfg.token) { $Token = $cfg.token }
    if (-not $IPadHost -and $cfg.ipad) { $IPadHost = $cfg.ipad }
    if (-not $IPhoneHost -and $cfg.iphone) { $IPhoneHost = $cfg.iphone }
}
if ($Install -and -not $IPadHost) { throw "Missing iPad address: pass -IPadHost or set `"ipad`" in tools/local.json" }
if ($InstallIPhone -and -not $IPhoneHost) { throw "Missing iPhone address: pass -IPhoneHost or set `"iphone`" in tools/local.json" }
if (-not $Repo) { throw "Missing repo: pass -Repo or set it in tools/local.json" }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
if (-not $Token) { throw "Missing token: pass -Token or set GH_TOKEN" }

$Headers = @{
    Authorization          = "Bearer $Token"
    Accept                 = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
    'User-Agent'           = "$($AppName.ToLower())-ios6-build"
}
$Api = "https://api.github.com/repos/$Repo"

function Invoke-GH {
    param([string]$Path, [string]$Method = 'GET', $Body = $null, [switch]$Raw)
    $uri = if ($Path -like 'https://*') { $Path } else { "$Api/$Path" }
    $p = @{ Uri = $uri; Method = $Method; Headers = $Headers }
    if ($Body) { $p.Body = ($Body | ConvertTo-Json -Depth 6); $p.ContentType = 'application/json' }
    if ($Raw) { return (Invoke-RestMethod @p) }
    Invoke-RestMethod @p
}

function Download-ArtifactZip {
    param([string]$DownloadUrl, [string]$TargetZip)
    $req = [System.Net.HttpWebRequest]::Create($DownloadUrl)
    $req.Headers.Add("Authorization", "Bearer $Token")
    $req.Headers.Add("X-GitHub-Api-Version", "2022-11-28")
    $req.UserAgent = "$($AppName.ToLower())-ios6-build"
    $req.AllowAutoRedirect = $true
    $resp = $req.GetResponse()
    $s = $resp.GetResponseStream()
    $fs = [System.IO.File]::Create($TargetZip)
    try { $s.CopyTo($fs) } finally { $fs.Dispose(); $s.Dispose(); $resp.Dispose() }
}

Write-Host "== GitHub Actions Helper for $AppName ($Repo) ==" -ForegroundColor Cyan
