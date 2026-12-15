# Detects which YouTube account a cookie source is signed into.
# Uses yt-dlp itself (it keeps up with YouTube's auth changes): the private "Liked videos"
# playlist (list=LL) only exists for a signed-in user, and its owner is that account.
# Prints exactly one line:
#   ACCOUNT|name|@handle|
#   GUEST
#   ERROR|code|details      (code: locked, encrypted, nobrowser, nofile, nodata, expired, network, other)
param([string]$Browser = "", [string]$CookieFile = "", [string]$YtDlp = "")

$ErrorActionPreference = "Continue"
$Root  = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $YtDlp) { $YtDlp = Join-Path $Root "tools\yt-dlp.exe" }

function Out-Error($code, $details = "") { "ERROR|$code|" + ($details -replace "[\r\n|]+", " ").Trim(); exit }

if ($Browser) { $cookieArgs = @("--cookies-from-browser", $Browser) }
elseif ($CookieFile) {
    if (-not (Test-Path $CookieFile)) { Out-Error "nofile" }
    $text = Get-Content $CookieFile -Raw -Encoding UTF8
    if ($text -notmatch '(?m)^(#HttpOnly_)?\.?(www\.|music\.)?youtube\.com\t') { Out-Error "nodata" }
    $cookieArgs = @("--cookies", $CookieFile)
}
else { "GUEST"; exit }

$out = & $YtDlp --ignore-config @cookieArgs --flat-playlist -I 1 --socket-timeout 20 `
    --print "playlist:ACC`t%(channel,uploader|)s`t%(uploader_id|)s" "https://www.youtube.com/playlist?list=LL" 2>&1 | ForEach-Object { "$_" }
$all = $out -join "`n"

$acc = $out | Where-Object { $_ -match '^ACC\t' } | Select-Object -First 1
if ($acc) {
    $p = $acc -split "`t"
    $handle = $(if ($p[2] -match '^@') { $p[2] } else { "" })
    "ACCOUNT|$($p[1])|$handle|"; exit
}

$err = ($out | Where-Object { $_ -match 'ERROR' } | Select-Object -Last 1)
if ($all -match "Could not copy|database is locked|Permission denied")        { Out-Error "locked" $err }
if ($all -match "DPAPI|decrypt|App-Bound|app_bound")                          { Out-Error "encrypted" $err }
if ($all -match "could not find .* cookies|unsupported browser")             { Out-Error "nobrowser" $err }
if ($all -match "no longer valid|rotated")                                    { Out-Error "expired" $err }
if ($all -match "does not exist|Sign in|login required|not available")        { "GUEST"; exit }
if ($all -match "Unable to download|timed out|getaddrinfo|Connection")        { Out-Error "network" $err }
Out-Error "other" $err
