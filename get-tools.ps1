# Gets the programs the app works with (yt-dlp, FFmpeg and Deno, the JavaScript runtime yt-dlp needs for YouTube)
# from their official GitHub releases into -Tools. The setup runs this at the end of an install, so the app is ready
# at once; the app runs it itself whenever something is missing.
# A program that is already there and starts is left alone. A new one is downloaded next to the others, compared with
# the SHA-256 its project publishes and started once, and only then put in place: a download that was cut short can
# never pass for a finished one.
# Progress is reported as "##STEP <percent> <text>" lines, a failure as "##ERROR <why>" with exit code 1.
param([Parameter(Mandatory = $true)][string]$Tools)

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$Gh = "https://github.com"
$Programs = @(
    @{ Name = "yt-dlp"; Files = @("yt-dlp.exe"); Test = "--version"; Size = 24
       Url = "$Gh/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe"
       Sums = "$Gh/yt-dlp/yt-dlp/releases/latest/download/SHA2-256SUMS" }
    @{ Name = "Deno"; Files = @("deno.exe"); Test = "--version"; Size = 44
       Url = "$Gh/denoland/deno/releases/latest/download/deno-x86_64-pc-windows-msvc.zip"
       Sums = "$Gh/denoland/deno/releases/latest/download/deno-x86_64-pc-windows-msvc.zip.sha256sum" }
    @{ Name = "FFmpeg"; Files = @("ffmpeg.exe", "ffprobe.exe"); Test = "-version"; Size = 208
       Url = "$Gh/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip"
       Sums = "$Gh/yt-dlp/FFmpeg-Builds/releases/download/latest/checksums.sha256" }
)

# The plain reason of an error, without PowerShell's "Exception calling ..." around it
function Get-Why($err) { $err.Exception.GetBaseException().Message -replace '\s+', ' ' }

$script:lastStep = ""
function Write-Step([double]$pct, [string]$text) {
    $line = "##STEP $([int][math]::Floor($pct)) $text"
    if ($line -ne $script:lastStep) { $script:lastStep = $line; [Console]::Out.WriteLine($line) }
}

# It is there and it starts (a damaged or blocked program does not)
function Test-Program([string]$path, [string]$arg) {
    if (-not (Test-Path -LiteralPath $path)) { return $false }
    $ErrorActionPreference = "Continue"
    try { & $path $arg 2>$null | Out-Null; return ($LASTEXITCODE -eq 0) } catch { return $false }
}

function New-Request([string]$url) {
    $rq = [Net.HttpWebRequest]::Create($url)
    $rq.UserAgent = "YT-Downloader-2027"; $rq.Timeout = 30000; $rq.ReadWriteTimeout = 60000
    if ($rq.Proxy) { $rq.Proxy.Credentials = [Net.CredentialCache]::DefaultCredentials }
    return $rq
}

# The published SHA-256 of a file; "" when it can't be read (the size and the test start still have to be right)
function Get-PublishedSum([string]$url, [string]$file) {
    try {
        $rs = (New-Request $url).GetResponse()
        try { $text = (New-Object IO.StreamReader $rs.GetResponseStream()).ReadToEnd() } finally { $rs.Close() }
    } catch { return "" }
    foreach ($l in $text -split "`n") { if ($l -match '^\s*([0-9a-fA-F]{64})\s+\*?(\S+)\s*$' -and $Matches[2] -eq $file) { return $Matches[1] } }
    if ($text -match '(?im)^\s*Hash\s*:\s*([0-9a-f]{64})\s*$') { return $Matches[1] }   # Deno's list for Windows
    return ""
}

# Downloads to a file; what an earlier try already got is continued
function Save-Url([string]$url, [string]$out, [scriptblock]$onProgress) {
    $have = $(if (Test-Path -LiteralPath $out) { (Get-Item -LiteralPath $out).Length } else { 0 })
    $rq = New-Request $url
    if ($have) { $rq.AddRange([long]$have) }
    $rs = $rq.GetResponse()
    try {
        if ($have -and [int]$rs.StatusCode -ne 206) { $have = 0 }   # no continuing here: from the start
        $total = $(if ($rs.ContentLength -gt 0) { $have + $rs.ContentLength } else { 0 })
        $in = $rs.GetResponseStream()
        $fs = New-Object IO.FileStream $out, $(if ($have) { [IO.FileMode]::Append } else { [IO.FileMode]::Create })
        try {
            $buf = New-Object byte[] 262144; $got = [long]$have
            while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) { $fs.Write($buf, 0, $n); $got += $n; & $onProgress $got $total }
        } finally { $fs.Close() }
        if ($total -and $got -ne $total) { throw "the connection was cut off" }
    } finally { $rs.Close() }
}

function Get-Program($p, [string]$dir, [double]$from, [double]$to) {
    $file = ([Uri]$p.Url).Segments[-1]
    $tmp = Join-Path $dir $file
    $span = $to - $from
    for ($try = 1; ; $try++) {
        try {
            $sum = Get-PublishedSum $p.Sums $file
            Save-Url $p.Url $tmp {
                param($got, $total)
                $mb = [int]($got / 1MB); $all = [int]($(if ($total) { $total / 1MB } else { $p.Size }))
                Write-Step ($from + $span * 0.9 * [math]::Min(1, $mb / [math]::Max(1, $all))) "Downloading $($p.Name) ($mb of $all MB)"
            }
            if ($sum -and (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $sum) {
                Remove-Item -LiteralPath $tmp -Force
                throw "the file that arrived is damaged"
            }
            break
        } catch {
            if ($try -ge 4) { throw "$($p.Name) could not be downloaded: $(Get-Why $_)" }
            Write-Output "$($p.Name): $(Get-Why $_) - trying again"
            Start-Sleep -Seconds (2 * $try)
        }
    }
    Write-Step ($from + $span * 0.9) "Unpacking $($p.Name)"
    if ($file -like "*.zip") {
        $zip = [IO.Compression.ZipFile]::OpenRead($tmp)
        try {
            foreach ($f in $p.Files) {
                $entry = $zip.Entries | Where-Object { $_.Name -eq $f } | Select-Object -First 1
                if (-not $entry) { throw "$f is missing from the $($p.Name) download" }
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $dir $f), $true)
            }
        } finally { $zip.Dispose() }
        Remove-Item -LiteralPath $tmp -Force
    }
    foreach ($f in $p.Files) {
        if (-not (Test-Program (Join-Path $dir $f) $p.Test)) { throw "$f does not start on this PC (an antivirus program may be blocking it)" }
    }
    foreach ($f in $p.Files) {
        $dst = Join-Path $Tools $f
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Force }
        Move-Item -LiteralPath (Join-Path $dir $f) -Destination $dst
    }
    Write-Output "$($p.Name): ready$(if ($sum) { ', SHA-256 checked' })"
}

$new = Join-Path $Tools ".new-$PID"
try {
    New-Item -ItemType Directory -Force $Tools | Out-Null
    # left behind by a run that was stopped
    Get-ChildItem -LiteralPath $Tools -Directory -Force -Filter ".new-*" | Where-Object { -not (Get-Process -Id ($_.Name -replace '\D') -ErrorAction SilentlyContinue) } |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

    Write-Step 0 "Checking the tools"
    $todo = @($Programs | Where-Object { $p = $_; @($p.Files | Where-Object { -not (Test-Program (Join-Path $Tools $_) $p.Test) }).Count })
    if ($todo.Count) {
        New-Item -ItemType Directory -Force $new | Out-Null
        $all = ($todo | ForEach-Object { $_.Size } | Measure-Object -Sum).Sum; $done = 0
        foreach ($p in $todo) {
            Get-Program $p $new (100 * $done / $all) (100 * ($done + $p.Size) / $all)
            $done += $p.Size
        }
    }
    Write-Step 100 "Done"
    $code = 0
} catch {
    Write-Output ("##ERROR " + (Get-Why $_))
    $code = 1
} finally {
    if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Recurse -Force -ErrorAction SilentlyContinue }
}
exit $code
