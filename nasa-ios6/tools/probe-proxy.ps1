# Hits the proxy's main URLs (through nginx on the Pi, Host header = the public name) and prints a line per URL.
#   .\tools\probe-proxy.ps1 [-Target 127.0.0.1] [-ProxyHost nasa.example.com] [-Full]
param([string]$Target = '127.0.0.1', [string]$ProxyHost = 'nasa.example.com', [switch]$Full)
$ErrorActionPreference = 'Continue'
$base = "http://$Target"
$paths = @(
    '/health',
    '/public/iexplore/scripts/v15/getspringboard.php?missiondate=2013-01-01&v=3',
    '/public/iexplore/scripts/v15/getmissions.php',
    '/public/iexplore/scripts/v15/getmissions.php?feeds=(3)&q=mars',
    '/public/iexplore/scripts/v15/getmission.php?id=501',
    '/public/iexplore/scripts/v15/getimagesv2.php?extraFields=1&version=2&feeds=(1,2)&limit=3',
    '/public/iexplore/scripts/v15/getimagedesc.php?id=317150',
    '/public/iexplore/scripts/v15/getnews.php?limit=3',
    '/public/iexplore/scripts/v15/getnews.php?feeds=(11,6)&timestamp=2013-01-01&limit=3',
    '/public/iexplore/scripts/v15/getvideos.php?limit=3&',
    '/public/iexplore/scripts/v15/getvideos.php?feeds=(15)&limit=2&q=mars',
    '/public/iexplore/scripts/v15/getvideoid.php?id=5b3n-u_0QAI',
    '/public/iexplore/scripts/v15/gettweetsv2.php?feeds=(1)&limit=3',
    '/public/iexplore/scripts/v15/getfeatured.php?v=3',
    '/public/iexplore/scripts/v15/getprograms.php',
    '/public/iexplore/scripts/v15/getcenters.php',
    '/public/iexplore/scripts/v15/getglobalsearch.php?limit=0&q=mars',
    '/public/iexplore/scripts/v15/getmissiondetail.php?id=1',
    '/public/iexplore/scripts/v15/getmissionupdate.php?id=1',
    '/public/iexplore/scripts/v15/getpassesjson.php?lat=50&lon=14&lm=10&date=2026-10-14',
    '/public/iexplore/scripts/v15/getlatesttvhtml.php?date=2026-10-14&tz=2',
    '/public/iexplore/scripts/v15/getlspfleet.php',
    '/public/iexplore/missions/orbiters.txt',
    '/public/iexplore/missions/pages/ace.htm',
    '/public/iexplore/missions/pages/http://nasa.example.com/m/ace.htm',
    '/public/iexplore/missions/pages/solarsystem/mars.html',
    '/public/iexplore/missions/pages/solarsystem/marsfacts.html',
    '/public/iexplore/missions/pages/sightingshelp.htm',
    '/public/iexplore/missions/news/ios/posts-1056421.html',
    '/public/iexplore/icons/moonmars.jpg',
    '/public/iexplore/icons/nasa_icon.png',
    '/public/iexplore/missions/banners/320/psyche.webp',
    '/public/iexplore/missions/banners/320/ace.jpg',
    '/public/iexplore/missions/banners/ace.jpg',
    '/public/iexplore/images/apod/320/JupiterMoons_Upreti_3105.jpg',
    '/public/iexplore/images/nasa/thumbs/55558916046-731625cbe5-o.jpg',
    '/public/iexplore/images/iotd/320/55558916046-731625cbe5-o.jpg',
    '/public/iexplore/springboard/nasatv/nasatv.png',
    '/public/iexplore/springboard/centers/ames.jpg',
    '/public/iexplore/springboard/programs/large/lsp-black.jpg',
    '/public/iexplore/springboard/featured/featured.jpg',
    '/public/iexplore/radio/thirdrock.html',
    '/tv/NTV-Public-IPS.m3u8',
    '/yt/watch?v=5b3n-u_0QAI',
    '/yt/embed/5b3n-u_0QAI',
    '/a/astropix.html',
    '/radio/thirdrock.pls'
)
foreach ($p in $paths) {
    try {
        $r = Invoke-WebRequest -UseBasicParsing -Uri ($base + $p) -Headers @{ Host = $ProxyHost } -TimeoutSec 60
        $c = $r.Content
        if ($c -is [byte[]]) { $len = $c.Length; $txt = [Text.Encoding]::UTF8.GetString($c, 0, [Math]::Min(160, $len)) } else { $len = $c.Length; $txt = $c.Substring(0, [Math]::Min(160, $len)) }
        $txt = ($txt -replace '\s+', ' ')
        if ($Full) { "`n=== $p ($($r.StatusCode) $($r.Headers['Content-Type']) $len)"; if ($c -is [byte[]]) { "[binary]" } else { $c.Substring(0, [Math]::Min(2500, $c.Length)) } }
        else { "{0} {1,-28} {2,8}  {3}  {4}" -f $r.StatusCode, ($r.Headers['Content-Type'] -replace ';.*', ''), $len, $p, ($txt -replace '[^\x20-\x7e]', '.').Substring(0, [Math]::Min(70, $txt.Length)) }
    } catch {
        $code = 0; if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        "ERR {0} {1}  {2}" -f $code, $p, $_.Exception.Message
    }
}
