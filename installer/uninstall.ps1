# YT Downloader 2027 uninstaller script. uninstall.exe (the setup wizard in uninstall mode) runs it.
# Downloaded music and videos are never touched. User data (settings, download history, sign-in, yt-dlp)
# in %LOCALAPPDATA%\YT Downloader 2027 is only removed with -RemoveData.
param(
    [string]$Dir = $PSScriptRoot,   # the program folder
    [switch]$AllUsers,              # it was installed for everyone (needs administrator rights)
    [switch]$RemoveData,            # also delete this user's data folder
    [string]$ProgressFile           # also write progress lines here
)

$ErrorActionPreference = "Stop"
$App = "YT Downloader 2027"
$Dir = $Dir.TrimEnd('\')
$Hive = $(if ($AllUsers) { "HKLM:" } else { "HKCU:" })
$Key = "$Hive\Software\Microsoft\Windows\CurrentVersion\Uninstall\YTDownloader2027"
$DataDir = Join-Path $env:LOCALAPPDATA $App

function Write-Out([string]$line) {
    Write-Output $line
    if ($ProgressFile) { Add-Content -LiteralPath $ProgressFile -Value $line -Encoding UTF8 }
}
function Write-Step([int]$pct, [string]$text) { Write-Out "##STEP $pct $text" }

try {
    Write-Step 15 "Closing $App if it is running"
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$Dir\YTDownloader.ps1*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Get-CimInstance Win32_Process -Filter "Name='yt-dlp.exe'" |
        Where-Object { $_.ExecutablePath -like "$Dir\*" -or $_.ExecutablePath -like "$DataDir\*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 500

    Write-Step 40 "Removing shortcuts"
    $menu    = [Environment]::GetFolderPath($(if ($AllUsers) { "CommonPrograms" } else { "Programs" }))
    $desktop = [Environment]::GetFolderPath($(if ($AllUsers) { "CommonDesktopDirectory" } else { "Desktop" }))
    foreach ($lnk in (Join-Path $menu "$App.lnk"), (Join-Path $desktop "$App.lnk")) { Remove-Item -LiteralPath $lnk -Force -ErrorAction SilentlyContinue }

    Write-Step 55 "Removing $App from Settings > Apps"
    Remove-Item -Path $Key -Recurse -Force -ErrorAction SilentlyContinue

    # Older versions kept user data in the program folder: move it to the data folder first,
    # so "keep my data" really keeps it (unless the user asked to remove it)
    if (-not $RemoveData) {
        $legacy = Get-ChildItem -LiteralPath $Dir -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -in "settings.json", "downloaded-archive.txt", "downloaded-files.tsv" -or $_.Name -like "*cookies*.txt" }
        foreach ($f in $legacy) {
            New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
            $to = Join-Path $DataDir $f.Name
            if (-not (Test-Path -LiteralPath $to)) { Copy-Item -LiteralPath $f.FullName -Destination $to -Force }
        }
    }

    Write-Step 70 "Removing program files"
    # Only delete the folder if it really is the program folder
    if ((Split-Path $Dir -Leaf) -eq $App -and (Test-Path (Join-Path $Dir "YTDownloader.ps1")) -and (Test-Path (Join-Path $Dir "$App.exe"))) {
        Set-Location $env:TEMP
        Remove-Item -LiteralPath $Dir -Recurse -Force -ErrorAction SilentlyContinue
    }

    if ($RemoveData -and (Test-Path $DataDir)) {
        Write-Step 90 "Removing your settings and download history"
        Remove-Item -LiteralPath $DataDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    Write-Step 100 "Done"
    exit 0
}
catch {
    Write-Out ("##ERROR " + $_.Exception.Message)
    exit 1
}
