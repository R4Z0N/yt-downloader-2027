# YT Downloader 2027 installer script.
# Setup.exe shows the wizard and runs this script; progress is reported as "##STEP <percent> <text>" lines
# (also appended to -ProgressFile when an elevated copy of Setup runs it for an all-users install).
# Just for me:   %LOCALAPPDATA%\Programs\YT Downloader 2027, no administrator rights needed.
# All users:     %ProgramFiles%\YT Downloader 2027, needs administrator rights.
# Only program files go here; user data lives in %LOCALAPPDATA%\YT Downloader 2027 and is never touched.
param(
    [string]$Dir,            # install folder; default depends on -AllUsers
    [switch]$AllUsers,       # install for everyone on this PC (Program Files, all-users shortcuts)
    [switch]$NoDesktop,      # skip the desktop shortcut
    [switch]$Force,          # stop a running download without asking (the wizard already asked)
    [string]$SetupExe,       # this setup; copied into the program folder as uninstall.exe
    [string]$ProgressFile    # also write progress lines here
)

$ErrorActionPreference = "Stop"
$App = "YT Downloader 2027"
$Src = $PSScriptRoot
$Dst = $(if ($Dir) { $Dir.TrimEnd('\') } elseif ($AllUsers) { Join-Path $env:ProgramFiles $App } else { Join-Path $env:LOCALAPPDATA "Programs\$App" })
$Exe = Join-Path $Dst "$App.exe"
$Hive = $(if ($AllUsers) { "HKLM:" } else { "HKCU:" })
$Key = "$Hive\Software\Microsoft\Windows\CurrentVersion\Uninstall\YTDownloader2027"
$Version = $(try { (Get-Content (Join-Path $Src "VERSION") -TotalCount 1).Trim() } catch { "1.0.0" })

function Write-Out([string]$line) {
    Write-Output $line
    if ($ProgressFile) { Add-Content -LiteralPath $ProgressFile -Value $line -Encoding UTF8 }
}
function Write-Step([int]$pct, [string]$text) { Write-Out "##STEP $pct $text" }

# Stop the app (and its downloads) when it runs from the given folder, so files can be replaced
function Stop-AppIn($folder) {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$folder\*.ps1*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Get-CimInstance Win32_Process -Filter "Name='yt-dlp.exe'" |
        Where-Object { $_.ExecutablePath -like "$folder\*" -or $_.ExecutablePath -like "$env:LOCALAPPDATA\$App\*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

# Puts the app's id (System.AppUserModel.ID) on a shortcut. The app sets the same id on itself, so Windows shows its
# notifications as "YT Downloader 2027" with its icon and groups its taskbar button with the shortcut.
function Set-ShortcutAppId([string]$lnk, [string]$id) {
    try {
        if (-not ("ShortcutAppId" -as [type])) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ShortcutAppId {
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        int GetCount(out uint count);
        int GetAt(uint index, out PropKey key);
        int GetValue(ref PropKey key, IntPtr value);
        int SetValue(ref PropKey key, ref PropVariant value);
        int Commit();
    }
    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    struct PropKey { public Guid Fmtid; public uint Pid; }
    [StructLayout(LayoutKind.Explicit)]
    struct PropVariant { [FieldOffset(0)] public ushort Vt; [FieldOffset(8)] public IntPtr Ptr; }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHGetPropertyStoreFromParsingName(string path, IntPtr bind, int flags, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore store);
    public static void Set(string lnk, string id) {
        Guid iid = typeof(IPropertyStore).GUID;
        IPropertyStore store;
        SHGetPropertyStoreFromParsingName(lnk, IntPtr.Zero, 2, ref iid, out store);   // 2 = GPS_READWRITE
        PropKey key = new PropKey { Fmtid = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Pid = 5 };   // PKEY_AppUserModel_ID
        PropVariant value = new PropVariant { Vt = 31, Ptr = Marshal.StringToCoTaskMemUni(id) };            // VT_LPWSTR
        try { Marshal.ThrowExceptionForHR(store.SetValue(ref key, ref value)); Marshal.ThrowExceptionForHR(store.Commit()); }
        finally { Marshal.FreeCoTaskMem(value.Ptr); Marshal.ReleaseComObject(store); }
    }
}
"@
        }
        [ShortcutAppId]::Set($lnk, $id)
    } catch {}   # only cosmetic: the shortcut works without it
}
try {
    Write-Step 5 "Preparing"
    # Never cut off a running download unless the user agreed to it
    $busy = @(Get-CimInstance Win32_Process -Filter "Name='yt-dlp.exe'" | Where-Object { $_.ExecutablePath -like "$Dst\*" -or $_.ExecutablePath -like "$env:LOCALAPPDATA\$App\*" })
    if ($busy.Count -and -not $Force) { Write-Out "##BUSY"; exit 3 }

    Write-Step 20 "Closing $App if it is running"
    Stop-AppIn $Dst
    New-Item -ItemType Directory -Force $Dst | Out-Null
    Start-Sleep -Milliseconds 400

    Write-Step 40 "Copying program files"
    foreach ($f in "YTDownloader.ps1", "account-check.ps1", "rename-dup.ps1", "get-tools.ps1", "uninstall.ps1", "logo.ico", "logo.png", "VERSION", "LICENSE.txt", "THIRD-PARTY-NOTICES.txt") {
        $from = Join-Path $Src $f
        if (Test-Path -LiteralPath $from) { Copy-Item -LiteralPath $from -Destination $Dst -Force }
    }
    Copy-Item -LiteralPath (Join-Path $Src "YTDownloader.exe") -Destination $Exe -Force
    if ($SetupExe -and (Test-Path -LiteralPath $SetupExe)) { Copy-Item -LiteralPath $SetupExe -Destination (Join-Path $Dst "uninstall.exe") -Force }

    Write-Step 65 "Creating shortcuts"
    $menu    = [Environment]::GetFolderPath($(if ($AllUsers) { "CommonPrograms" } else { "Programs" }))
    $desktop = [Environment]::GetFolderPath($(if ($AllUsers) { "CommonDesktopDirectory" } else { "Desktop" }))
    $desktopLnk = Join-Path $desktop "$App.lnk"
    $places = @(Join-Path $menu "$App.lnk")
    if ($NoDesktop) { Remove-Item -LiteralPath $desktopLnk -Force -ErrorAction SilentlyContinue } else { $places += $desktopLnk }
    $sh = New-Object -ComObject WScript.Shell
    foreach ($lnkPath in $places) {
        $l = $sh.CreateShortcut($lnkPath)
        $l.TargetPath = $Exe; $l.WorkingDirectory = $Dst
        $l.IconLocation = "$Exe,0"; $l.Description = "Download videos and music from YouTube and YouTube Music"
        $l.Save()
        Set-ShortcutAppId $lnkPath "YTDownloader2027"
    }

    Write-Step 80 "Adding $App to Settings > Apps"
    $size = [int]((Get-ChildItem $Dst -Recurse -File | Measure-Object Length -Sum).Sum / 1KB)
    New-Item -Path $Key -Force | Out-Null
    $vals = @{
        DisplayName = $App; DisplayVersion = $Version; Publisher = "$App contributors"
        DisplayIcon = "$Exe,0"; InstallLocation = $Dst
        UninstallString = "`"$Dst\uninstall.exe`" /uninstall"
        QuietUninstallString = "`"$Dst\uninstall.exe`" /uninstall /quiet"
        InstallDate = (Get-Date -Format "yyyyMMdd")
        URLInfoAbout = "https://github.com/R4Z0N/yt-downloader-2027"
    }
    foreach ($k in $vals.Keys) { New-ItemProperty -Path $Key -Name $k -Value $vals[$k] -PropertyType String -Force | Out-Null }
    foreach ($k in "NoModify", "NoRepair") { New-ItemProperty -Path $Key -Name $k -Value 1 -PropertyType DWord -Force | Out-Null }
    New-ItemProperty -Path $Key -Name EstimatedSize -Value $size -PropertyType DWord -Force | Out-Null

    # Moving to an all-users install replaces a just-for-me install of the same user (its data stays)
    if ($AllUsers) {
        $userKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\YTDownloader2027"
        $old = (Get-ItemProperty -Path $userKey -ErrorAction SilentlyContinue).InstallLocation
        if ($old -and $old -ne $Dst -and (Split-Path $old -Leaf) -eq $App -and (Test-Path (Join-Path $old "YTDownloader.ps1"))) {
            Write-Step 90 "Removing the just-for-me copy"
            Stop-AppIn $old
            Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue
            foreach ($lnk in (Join-Path ([Environment]::GetFolderPath("Programs")) "$App.lnk"), (Join-Path ([Environment]::GetFolderPath("Desktop")) "$App.lnk")) {
                Remove-Item -LiteralPath $lnk -Force -ErrorAction SilentlyContinue
            }
            Remove-Item -Path $userKey -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    Write-Step 100 "Done"
    Write-Out "##EXE $Exe"
    exit 0
}
catch {
    Write-Out ("##ERROR " + $_.Exception.Message)
    exit 1
}
