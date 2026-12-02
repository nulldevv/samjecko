# Rewrites the hard-coded server addresses inside the NASA 3.12 binary so the app talks to the proxy.
#
#   .\tools\patch-binary.ps1 -In <extracted>\Payload\NASA.app\NASA -Out .\build\NASA.app\NASA [-ProxyHost nasa.example.com]
#
# Every replacement is shorter than (or as long as) the original C string, so the string is rewritten in place and
# padded with NULs: nothing moves, no pointer changes. The binary is decrypted (cryptid 0), so the patched file
# only needs a fake signature afterwards (ldid -S) before it goes into the package.
param(
    [Parameter(Mandatory = $true)][string]$In,
    [Parameter(Mandatory = $true)][string]$Out,
    [string]$ProxyHost = 'nasa.example.com'
)
$ErrorActionPreference = 'Stop'
$bytes = [IO.File]::ReadAllBytes((Resolve-Path $In).Path)
$latin1 = [Text.Encoding]::GetEncoding(28591)

# whole-string replacements (original -> new); the originals are complete NUL-terminated C strings
$exact = [ordered]@{
    'http://www.nasa.gov/multimedia/nasatv/NTV-Public-IPS.m3u8'    = "http://$ProxyHost/tv/NTV-Public-IPS.m3u8"
    'http://www.nasa.gov/multimedia/nasatv/NTV-Public-IPS-LB.m3u8' = "http://$ProxyHost/tv/NTV-Public-IPS-LB.m3u8"
    'http://2233.live.streamtheworld.com:80/THIRD_ROCKAAC_SC'      = "http://$ProxyHost/radio/thirdrock"
    'http://playerservices.streamtheworld.com/pls/THIRD_ROCKAAC.pls' = "http://$ProxyHost/radio/thirdrock.pls"
    'http://www.rfcmedia.com/thirdrockradio/'                      = "http://$ProxyHost/radio/site"
    'http://m.youtube.com/watch?v=%@&version=3&rel=0&autoplay=1'   = "http://$ProxyHost/yt/watch?v=%@"
    'http://www.youtube.com/embed/%@?autoplay=1'                   = "http://$ProxyHost/yt/embed/%@"
    'http://www.youtube.com/v/%@'                                  = "http://$ProxyHost/v%@"
    'http://i1.ytimg.com/i/LA_DiR1FfKNvjuUpBHmylQ/1.jpg'           = "http://$ProxyHost/yt/avatar/nasa.jpg"
    'http://www.nasa.gov/multimedia/videogallery/index.html'       = "http://$ProxyHost/yt/gallery"
    'http://apod.nasa.gov/apod/%@'                                 = "http://$ProxyHost/a/%@"
    'mobile.arc.nasa.gov'                                          = $ProxyHost
    'iphone22.arc.nasa.gov'                                        = $ProxyHost
}
# substring replacement inside every string that contains it (the API and image URLs)
$sub = @{ 'mobile.arc.nasa.gov' = $ProxyHost }

function Find-All([byte[]]$hay, [byte[]]$needle) {
    $hits = @()
    $i = 0
    while ($true) {
        $i = [Array]::IndexOf($hay, $needle[0], $i)
        if ($i -lt 0) { break }
        $ok = $true
        for ($k = 1; $k -lt $needle.Length; $k++) { if ($hay[$i + $k] -ne $needle[$k]) { $ok = $false; break } }
        if ($ok) { $hits += $i }
        $i++
    }
    $hits
}

$count = 0
foreach ($k in $exact.Keys) {
    $old = $latin1.GetBytes($k); $new = $latin1.GetBytes($exact[$k])
    if ($new.Length -gt $old.Length) { throw "replacement longer than original: $k" }
    foreach ($pos in (Find-All $bytes $old)) {
        # only whole C strings: NUL before and after
        if ($bytes[$pos - 1] -ne 0 -or $bytes[$pos + $old.Length] -ne 0) { continue }
        [Array]::Copy($new, 0, $bytes, $pos, $new.Length)
        for ($j = $new.Length; $j -lt $old.Length; $j++) { $bytes[$pos + $j] = 0 }
        $count++
        Write-Host ("{0:x6}  {1}  ->  {2}" -f $pos, $k, $exact[$k])
    }
}
foreach ($k in $sub.Keys) {
    $old = $latin1.GetBytes($k); $new = $latin1.GetBytes($sub[$k])
    foreach ($pos in (Find-All $bytes $old)) {
        # the string this hit belongs to
        $start = $pos; while ($bytes[$start - 1] -ne 0) { $start-- }
        $end = $pos; while ($bytes[$end] -ne 0) { $end++ }
        $str = $latin1.GetString($bytes, $start, $end - $start)
        if (-not $str.Contains($k)) { continue }
        $repl = $str.Replace($k, $sub[$k])
        $rb = $latin1.GetBytes($repl)
        if ($rb.Length -gt ($end - $start)) { throw "replacement longer than original: $str" }
        [Array]::Copy($rb, 0, $bytes, $start, $rb.Length)
        for ($j = $rb.Length; $j -lt ($end - $start); $j++) { $bytes[$start + $j] = 0 }
        $count++
        Write-Host ("{0:x6}  {1}" -f $start, $repl)
    }
}
# Objective-C string literals (@"...") are CFConstantString structs {isa, flags, pointer, length} in __DATA,__cfstring:
# the LENGTH is stored, so a shortened literal would otherwise carry its NUL padding into the URL (seen as %00%00%00
# in the requests). Walk the load commands, find the section and fix every length to the real strlen.
$ncmds = [BitConverter]::ToUInt32($bytes, 16)
$off = 28
$textVm = -1; $textFo = 0; $cfOff = 0; $cfSize = 0
for ($i = 0; $i -lt $ncmds; $i++) {
    $cmd = [BitConverter]::ToUInt32($bytes, $off); $sz = [BitConverter]::ToUInt32($bytes, $off + 4)
    if ($cmd -eq 1) {   # LC_SEGMENT (32-bit)
        $segName = $latin1.GetString($bytes, $off + 8, 16).TrimEnd([char]0)
        if ($segName -eq '__TEXT') { $textVm = [BitConverter]::ToUInt32($bytes, $off + 24); $textFo = [BitConverter]::ToUInt32($bytes, $off + 32) }
        $nsects = [BitConverter]::ToUInt32($bytes, $off + 48)
        $so = $off + 56
        for ($s = 0; $s -lt $nsects; $s++) {
            $sect = $latin1.GetString($bytes, $so, 16).TrimEnd([char]0)
            if ($sect -eq '__cfstring') { $cfOff = [BitConverter]::ToUInt32($bytes, $so + 40); $cfSize = [BitConverter]::ToUInt32($bytes, $so + 36) }
            $so += 68
        }
    }
    $off += $sz
}
if ($cfOff -eq 0 -or $textVm -lt 0) { throw 'no __cfstring section or __TEXT segment found' }
$fixed = 0
for ($e = $cfOff; $e -lt $cfOff + $cfSize; $e += 16) {
    $ptr = [BitConverter]::ToUInt32($bytes, $e + 8); $len = [BitConverter]::ToUInt32($bytes, $e + 12)
    $flags = [BitConverter]::ToUInt32($bytes, $e + 4)
    if (($flags -band 0xFF) -ne 0xC8) { continue }   # 8-bit (ASCII) literal; UTF-16 ones (0xD0) are untouched
    $fo = $ptr - $textVm + $textFo
    if ($fo -lt 0 -or $fo -ge $bytes.Length) { continue }
    $real = 0; while ($bytes[$fo + $real] -ne 0) { $real++ }
    if ($real -ne $len) {
        [Array]::Copy([BitConverter]::GetBytes([uint32]$real), 0, $bytes, $e + 12, 4)
        $fixed++
        Write-Host ("cfstring {0:x6}: length {1} -> {2}  {3}" -f $e, $len, $real, $latin1.GetString($bytes, $fo, $real))
    }
}
Write-Host "$fixed CFString lengths fixed"

New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
[IO.File]::WriteAllBytes($Out, $bytes)
Write-Host "$count strings patched -> $Out"
$left = (Find-All $bytes ($latin1.GetBytes('arc.nasa.gov'))).Count
Write-Host "remaining 'arc.nasa.gov' occurrences: $left"
