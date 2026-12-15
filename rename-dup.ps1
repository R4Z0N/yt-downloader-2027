# Gives a downloaded file its final name. yt-dlp saves it as "Name [id].ext"; this removes the " [id]"
# and, when "Name.ext" is already taken by another file, adds a number (Name (2)) or keeps the ID (Name [id]).
# yt-dlp runs it after the file is moved into place (--exec after_move).
param([string]$Path, [string]$Id, [string]$Mode = "num", [string]$Map)

try {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { exit 0 }
    $dir  = [IO.Path]::GetDirectoryName($Path)
    $base = [IO.Path]::GetFileNameWithoutExtension($Path)
    $ext  = [IO.Path]::GetExtension($Path)
    $tag  = " [$Id]"
    if (-not $base.EndsWith($tag)) { exit 0 }

    $want = $base.Substring(0, $base.Length - $tag.Length)
    $final = $want
    if (Test-Path -LiteralPath (Join-Path $dir ($want + $ext))) {
        if ($Mode -eq "id") { $final = $base }
        else {
            $k = 2
            while (Test-Path -LiteralPath (Join-Path $dir ("$want ($k)$ext"))) { $k++ }
            $final = "$want ($k)"
        }
    }
    if ($final -ne $base) {
        # subtitles and other files with the same name move along with the media file
        Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Name.StartsWith($base + ".") } |
            ForEach-Object { Rename-Item -LiteralPath $_.FullName -NewName ($final + $_.Name.Substring($base.Length)) }
    }
    # the app finds the file by its ID even though the name no longer shows it
    if ($Map) { [IO.File]::AppendAllText($Map, "$Id`t$(Join-Path $dir ($final + $ext))`r`n", (New-Object Text.UTF8Encoding $false)) }
    exit 0
}
catch { exit 1 }
