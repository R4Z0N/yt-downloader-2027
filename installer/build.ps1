# Builds dist\YTDownloader2027-Setup.exe with the C# compiler that ships with Windows (no SDK needed):
#   1. compiles the launcher (YT Downloader 2027.exe, starts the app without a console window)
#   2. zips the app files (payload.zip)
#   3. compiles the setup wizard with that zip and the logo embedded
# The version comes from the VERSION file. yt-dlp, FFmpeg and Deno are not bundled: the setup downloads them at the end
# of the install (get-tools.ps1).
$ErrorActionPreference = "Stop"
$Here    = $PSScriptRoot
$Root    = Split-Path $Here -Parent
$Stage   = Join-Path $Here "stage"
$Dist    = Join-Path $Root "dist"
$Setup   = Join-Path $Dist "YTDownloader2027-Setup.exe"
$Fw      = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319"
$csc     = Join-Path $Fw "csc.exe"
$Version = (Get-Content (Join-Path $Root "VERSION") -TotalCount 1).Trim()
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "VERSION must look like 1.2.3, found '$Version'" }

if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }
New-Item -ItemType Directory -Force $Stage, $Dist | Out-Null

# Shared assembly information (file version shown in Explorer > Properties)
$info = Join-Path $Here "AssemblyInfo.generated.cs"
@"
using System.Reflection;
[assembly: AssemblyProduct("YT Downloader 2027")]
[assembly: AssemblyCompany("YT Downloader 2027")]
[assembly: AssemblyVersion("$Version.0")]
[assembly: AssemblyFileVersion("$Version.0")]
[assembly: AssemblyInformationalVersion("$Version")]
"@ | Set-Content $info -Encoding UTF8

try {
    # 1. Launcher
    & $csc /nologo /target:winexe /optimize+ "/win32icon:$Root\logo.ico" "/win32manifest:$Here\app.manifest" "/out:$Stage\YTDownloader.exe" `
        /r:System.Windows.Forms.dll "$Here\Launcher.cs" $info
    if ($LASTEXITCODE -ne 0) { throw "Launcher build failed" }

    # 2. App files -> payload.zip
    foreach ($f in "YTDownloader.ps1", "account-check.ps1", "rename-dup.ps1", "get-tools.ps1", "logo.ico", "logo.png", "VERSION") { Copy-Item (Join-Path $Root $f) $Stage }
    foreach ($f in "install.ps1", "uninstall.ps1") { Copy-Item (Join-Path $Here $f) $Stage }
    Copy-Item (Join-Path $Root "LICENSE") (Join-Path $Stage "LICENSE.txt")
    Copy-Item (Join-Path $Root "THIRD-PARTY-NOTICES.md") (Join-Path $Stage "THIRD-PARTY-NOTICES.txt")
    $zip = Join-Path $Here "payload.zip"
    if (Test-Path $zip) { Remove-Item $zip -Force }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($Stage, $zip)

    # 3. Setup wizard with the zip and logo inside
    if (Test-Path $Setup) { Remove-Item $Setup -Force }
    & $csc /nologo /target:winexe /optimize+ "/win32icon:$Root\logo.ico" "/win32manifest:$Here\app.manifest" "/out:$Setup" `
        /r:System.Windows.Forms.dll /r:System.Drawing.dll "/r:$Fw\System.IO.Compression.dll" "/r:$Fw\System.IO.Compression.FileSystem.dll" `
        "/resource:$zip,payload.zip" "/resource:$Root\logo.png,logo.png" "$Here\Setup.cs" $info
    if ($LASTEXITCODE -ne 0) { throw "Setup build failed" }
}
finally {
    Remove-Item $info, (Join-Path $Here "payload.zip") -Force -ErrorAction SilentlyContinue
    Remove-Item $Stage -Recurse -Force -ErrorAction SilentlyContinue
}
"Built: $Setup (version $Version, $([math]::Round((Get-Item $Setup).Length / 1KB)) KB)"
