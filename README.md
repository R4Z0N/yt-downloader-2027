<p align="center"><img src="logo.png" width="96" alt="YT Downloader 2027 logo"></p>

<h1 align="center">YT Downloader 2027</h1>

<p align="center">A clean, friendly Windows app for downloading videos and music from YouTube and YouTube Music.<br>
Built on <a href="https://github.com/yt-dlp/yt-dlp">yt-dlp</a>. Free and open source (MIT).</p>

<p align="center"><a href="https://github.com/R4Z0N/yt-downloader-2027/releases/latest"><b>Download the installer</b></a></p>

![Download page](docs/download.png)

## Features

- **Video or audio**: MP4, MKV and WebM video up to 4K, or MP3, M4A, Opus, FLAC and WAV audio, with quality presets.
- **Playlists, albums, mixes and channels**: paste the link and the songs show up right away while the list is read. While songs download, the next few are already being prepared, so each one starts the moment the previous is done. Tick exactly the ones you want, search inside the list, filter it (ticked, not ticked, new, already have), Shift+click to tick a range, and read the list again at any time. Songs you already have are marked and left unticked; songs whose files you deleted show as new again. Click Download while the list is still loading and it starts as soon as the list is read.
- **Autoplay**: paste the link of one song and pick 25, 50 or 100 to also get the songs YouTube would play after it, without repeats.
- **Queue**: keep adding links while something is downloading; the files of a job can be searched and filtered by state (downloading, waiting, done, skipped, failed); progress also shows on the taskbar button, and a Windows notification tells you when everything is done.
- **Several downloads at once (optional, at your own risk)**: download up to 10 songs or videos of a playlist at the same time, and click the lightning button on any waiting file to start it right away. Type any number up to 50 if 10 is not enough. More downloads at once make it more likely that YouTube slows you down or asks you to sign in.
- **Download and convert at the same time**: for audio, downloading never waits for converting. The next songs download while finished ones are converted in the background, several at once. A conversion cut short by closing the app finishes on the next start.
- **Downloaded library**: search your downloads (accents are ignored), filter by playlist folder or by audio and video, play them, open their folder, delete them one by one or delete a whole playlist. Deleted songs, even ones deleted outside the app, download again from the start when you add the playlist again.
- **File names your way**: one pattern such as `{artist} - {title}` or `{index} - {title}`, with a live preview. When a name is already taken, add a number, add the video ID, or skip the download.
- **Playlist folders**: optionally put each playlist in its own folder, named by playlist, channel or date.
- **Cover and info**: thumbnail, title, artist and chapters are written into the file; optional subtitles.
- **Skip already downloaded**: a download history means nothing is fetched twice.
- **SponsorBlock**: optionally cut sponsor segments, or everything that is not music.
- **Protection from blocks**: request pacing presets keep you well under YouTube's rate limits.
- **Optional sign-in**: click **Sign in** and a Google sign-in window opens; when you're signed in it closes by itself and downloads use that account (needs Microsoft Edge or Google Chrome). A browser's session or a `cookies.txt` file work too. Guest mode is the default.
- **Try again**: failed files get a retry button, and one click retries every failed file of a list. Errors are explained in plain words (sign-in needed, video removed, network problem…), with the full yt-dlp output in the details log.
- **Safe closing**: closing the window while downloads run asks first.
- **Report a problem**: the link at the bottom of the sidebar opens a new GitHub issue filled in with the app version, the main settings, recent errors and the end of the details log, with your folder and account names taken out. Nothing is sent until you submit it. The link turns amber when the app has run into an error, and the app keeps running instead of stopping.
- **Keyboard**: Ctrl+V adds links from anywhere, Ctrl+Enter downloads, Ctrl+1–4 switch tabs, Ctrl+F searches the page you're on.
- **Drag and drop** links onto the window, or copy a link and it is filled in for you.
- **English and Serbian** interface.
- **Updates**: yt-dlp updates with one click. When a new version of the app is out, click the green pill in the title bar: the app downloads it, checks its SHA-256 against the one GitHub publishes, installs it and restarts.

![Settings](docs/settings.png)

## Install

1. Download `YTDownloader2027-Setup.exe` from the [latest release](https://github.com/R4Z0N/yt-downloader-2027/releases/latest).
2. Run it and choose **Everyone on this PC** (installs to `C:\Program Files`, asks for administrator permission) or **Just for me** (installs to your user folder, no administrator needed).

At the end of the install, Setup downloads the programs the app works with (yt-dlp, FFmpeg and Deno, up to 270 MB) from their official GitHub releases, so there is nothing else to install. If you skip that or have no internet at the time, the app downloads them on its first start.

The installer is not code-signed, so Windows SmartScreen may warn you the first time: click **More info**, then **Run anyway**.

<img src="docs/setup.png" width="560" alt="Setup">

### Uninstall

Use **Settings > Apps > YT Downloader 2027 > Uninstall**. Your downloaded music and videos are never deleted. You can choose to also delete your settings and download history.

### Silent install

```
YTDownloader2027-Setup.exe /quiet
"C:\Program Files\YT Downloader 2027\uninstall.exe" /uninstall /quiet
```

## Where things are kept

| What | Where |
| --- | --- |
| Program | `C:\Program Files\YT Downloader 2027` or `%LOCALAPPDATA%\Programs\YT Downloader 2027` |
| Settings, download history, error log (`errors.log`), yt-dlp, FFmpeg and Deno | `%LOCALAPPDATA%\YT Downloader 2027` |
| Your downloads | `Downloads\YT Downloader 2027` by default (change it in Settings) |

**Portable mode**: put an empty file named `portable` next to `YTDownloader.ps1` and everything is kept in that folder instead.

## Run from source

Requirements: Windows 10 or 11 with Windows PowerShell 5.1 (built in). Nothing else to install.

```
git clone https://github.com/R4Z0N/yt-downloader-2027.git
cd yt-downloader-2027
powershell -NoProfile -STA -ExecutionPolicy Bypass -File YTDownloader.ps1
```

Or double-click `YT Downloader 2027.bat`.

## Build the installer

```
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

This compiles `dist\YTDownloader2027-Setup.exe` with the C# compiler that ships with Windows (.NET Framework 4.x). No SDK is needed. The version comes from the `VERSION` file.

| File | What it is |
| --- | --- |
| `YTDownloader.ps1` | The app (PowerShell + WPF) |
| `account-check.ps1` | Checks which YouTube account yt-dlp will use |
| `rename-dup.ps1` | Gives a file a free name such as `Name (2)` after a download |
| `get-tools.ps1` | Downloads yt-dlp, FFmpeg and Deno, checks them and puts them in place |
| `installer\Setup.cs` | The setup and uninstall wizard |
| `installer\Launcher.cs` | `YT Downloader 2027.exe`, starts the app without a console window |
| `installer\install.ps1`, `uninstall.ps1` | The install and uninstall steps the wizard runs |

## Privacy

YT Downloader 2027 has no accounts, ads, analytics or telemetry. It only connects to:

- YouTube, through yt-dlp, to download what you ask for;
- GitHub, to download yt-dlp, FFmpeg and Deno, to update yt-dlp and to check for a new version of this app;
- sponsor.ajay.app, only when SponsorBlock is turned on.

Errors are written only to `errors.log` on your computer. **Report a problem** opens a pre-filled GitHub issue in your browser; you see the whole text and decide whether to submit it.

If you choose to sign in, you type your password into Google's own sign-in page; the app never sees it. Afterwards the app keeps your YouTube cookies in `%LOCALAPPDATA%\YT Downloader 2027` and only yt-dlp uses them, to talk to YouTube. **Sign out** deletes them.

## Legal

YT Downloader 2027 is an independent project. It is not affiliated with, endorsed by or sponsored by YouTube or Google LLC. YouTube and YouTube Music are trademarks of Google LLC.

Only download content that you own, that is in the public domain or under a license that allows it, or that you have the rights holder's permission to download. You are responsible for following the laws of your country and YouTube's Terms of Service.

## License

[MIT](LICENSE). See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for SponsorBlock data and the tools the app downloads.
