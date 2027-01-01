# YT Downloader 2027 — YouTube and YouTube Music downloads (a friendly front end for yt-dlp)
# Start: the installed "YT Downloader 2027" shortcut, or "YT Downloader 2027.bat" in this folder

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Root      = Split-Path -Parent $MyInvocation.MyCommand.Path
# User data (settings, history, sign-in, yt-dlp/ffmpeg) lives apart from the program, so the program
# folder can be read-only, e.g. in Program Files. A file named "portable" next to this script keeps
# everything in the program folder instead (handy on a USB stick, and used while developing).
$DataDir   = $(if (Test-Path (Join-Path $Root "portable")) { $Root } else { Join-Path $env:LOCALAPPDATA "YT Downloader 2027" })
$Tools     = Join-Path $DataDir "tools"
New-Item -ItemType Directory -Force $DataDir, $Tools | Out-Null
if ($DataDir -ne $Root) {
    # versions before 1.0 kept their data in the program folder: take it over once
    foreach ($n in "settings.json", "downloaded-archive.txt", "downloaded-files.tsv", "cookies-youtube.txt") {
        $old = Join-Path $Root $n; $new = Join-Path $DataDir $n
        if ((Test-Path $old) -and -not (Test-Path $new)) { try { Move-Item -LiteralPath $old -Destination $new } catch { Copy-Item -LiteralPath $old -Destination $new -ErrorAction SilentlyContinue } }
    }
    foreach ($x in @(Get-ChildItem (Join-Path $Root "tools") -File -ErrorAction SilentlyContinue)) {
        $new = Join-Path $Tools $x.Name
        if (-not (Test-Path $new)) { try { Move-Item -LiteralPath $x.FullName -Destination $new } catch { Copy-Item -LiteralPath $x.FullName -Destination $new -ErrorAction SilentlyContinue } }
    }
}
$YtDlp     = Join-Path $Tools "yt-dlp.exe"
$FFmpeg    = Join-Path $Tools "ffmpeg.exe"
$Deno      = Join-Path $Tools "deno.exe"
$GetTools  = Join-Path $Root "get-tools.ps1"
$AccScript = Join-Path $Root "account-check.ps1"
$Archive   = Join-Path $DataDir "downloaded-archive.txt"
$FileMap   = Join-Path $DataDir "downloaded-files.tsv"
$DupScript = Join-Path $Root "rename-dup.ps1"
# App version comes from the VERSION file shipped next to the script; releases are looked up on GitHub
$AppVersion = $(try { (Get-Content (Join-Path $Root "VERSION") -TotalCount 1).Trim() } catch { "0.0.0" })
$RepoSlug   = "R4Z0N/yt-downloader-2027"
# An installed copy runs under its own app id, which its Start menu and desktop shortcuts also carry, so Windows
# shows notifications and the taskbar button as "YT Downloader 2027" with its icon instead of "Windows PowerShell".
# A portable or source copy has no such shortcut and keeps the default.
if (Test-Path (Join-Path $Root "uninstall.exe")) {
    try {
        Add-Type -Namespace YTD -Name AppId -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);'
        [void][YTD.AppId]::SetCurrentProcessExplicitAppUserModelID("YTDownloader2027")
    } catch {}
}
$Settings  = Join-Path $DataDir "settings.json"

# ---------- Translations ----------
$L = @{
en = @{
    tagline = "YouTube & YouTube Music"
    update = "Update"; update_tip = "Update yt-dlp. YouTube changes often — if something stops working, try this first."
    h_link = "LINK"; url_hint = "Paste a YouTube or YouTube Music link (video, song, album, playlist, channel)…"; url_need = "Paste at least one link first (https://…)"
    paste = "Paste"; clear = "Clear"; multi = "Several links? One per line."
    h_what = "WHAT TO DOWNLOAD"; video = "Video"; audio = "Audio only"; format = "Format"; quality = "Quality"; best = "Best"
    h_save = "SAVE TO"; change = "Change"; open_tip = "Open folder"; pick_folder = "Where should downloads be saved?"
    h_account = "ACCOUNT"; check = "Check"; checking = "Checking…"; source = "Sign-in source"
    guest = "Guest (no sign-in)"; src_app = "Sign-in window"; file = "cookies.txt file…"
    acc_guest = "Not signed in — guest"; acc_guest_sub = "Public videos work fine. Limit ≈ 300 videos/hour."
    acc_signed = "Signed in"; acc_unknown = "Not checked yet"; acc_unknown_sub = "Click Check to see which account is used."
    acc_warn = "Using an account raises the limit to ≈ 2000 videos/hour, but YouTube can ban the account itself. Use a secondary account."
    acc_err = "Can't read sign-in"
    err_locked = "{0} is running and keeps its cookies locked. Close it completely (also from the tray) and check again."
    err_encrypted = "{0} encrypts its cookies on Windows, so they can't be read. Use Firefox or a cookies.txt file."
    err_nobrowser = "{0} doesn't seem to be installed."
    err_nofile = "The cookies file doesn't exist."
    err_nodata = "The cookies file has no YouTube cookies."
    err_expired = "These cookies have expired (YouTube rotates them). Export them again — ideally from a private window you close right after."
    err_network = "Couldn't reach YouTube to check the account."
    err_other = "Unexpected error: {0}"
    hint_guest = "Recommended for everyday use. No account involved, nothing to ban but your IP's guest session."
    hint_app = "Signed in with the app's own sign-in window (Sign in above). Sign out forgets it."
    hint_firefox = "Works best. Sign in to YouTube in Firefox first."
    hint_chrome = "Chrome locks and encrypts its cookies on Windows — use the quick 3-step import above."
    hint_edge = "Edge encrypts its cookies on Windows — use the quick 3-step import above."
    hint_brave = "Brave locks and encrypts its cookies like Chrome — use the quick 3-step import above."
    hint_file = "Safest way to use an account: open a private window, sign in, go to youtube.com/robots.txt, export with the 'Get cookies.txt LOCALLY' extension, then close the private window."
    pick_cookies = "Select a cookies.txt file"
    imp_title = "Import your sign-in from the browser"
    imp_why = "Chrome, Edge and Brave lock and encrypt their cookies on Windows, so no program can read them directly. This 1-minute import always works."
    imp_s1 = "Install the free 'Get cookies.txt LOCALLY' extension (recommended by yt-dlp; it never sends data anywhere)."
    imp_s1_btn = "Open extension page"
    imp_s2 = "Open YouTube, make sure you're signed in, click the extension icon (puzzle piece → Get cookies.txt LOCALLY) and press Export."
    imp_s2_btn = "Open YouTube"
    imp_s3 = "That's it — the app picks the file up from Downloads automatically, moves it to its own folder and shows your account."
    imp_wait = "Waiting for the exported file…"; imp_done = "Imported ✓"; imp_manual = "Choose file manually"
    pl_loading = "Loading list…"; pl_info = "{0} videos · {1} selected"; pl_all = "All"; pl_none = "None"
    pl_many = "{0} playlists"; pl_fail = "Couldn't load this list"; pl_wait = "The list is still loading. Wait a moment, then choose what to download."; pl_none_sel = "Tick at least one video in the list."
    h_name = "FILE NAME"; n_pattern = "Name"; n_auto = "Automatic"; n_at = "Artist - Title"; n_t = "Title"; n_ta = "Title - Artist"; n_ct = "Channel - Title"; n_custom = "Custom"
    n_fields = "Add a field where the cursor is"; n_presets = "Ready-made patterns"; n_dat = "Date Title"; n_ti = "No. - Title"; o_sb = "SponsorBlock"; o_sb_d = "Cuts parts that viewers marked on sponsor.ajay.app. Ads: sponsors and self-promotion. Music only: also intros, outros and talking in music videos."; sb_off = "Off"; sb_ads = "Ads"; sb_music = "Music only"; notice_done = "Downloads finished"; notice_body = "{0} file(s) saved to {1}"; notice_fail = "{0} failed"; o_par = "At once"; o_par_d = "How many songs or videos download at the same time. Works for a playlist opened in the preview; other links go one at a time."; par_warn = "At your own risk: several downloads at once make it more likely that YouTube slows you down, asks you to sign in or blocks you for a while."; par_status = "{0} downloading at once"; par_log = "Parallel downloads: up to {0} at once"; par_cant = "Only files of a playlist opened in the preview can start on their own"; f_start = "Start now"; f_gone = "Not found in the list"; radio = "Autoplay"; radio_off = "Off"; radio_d = "Also get the songs YouTube would play after this one. It makes a new list each time."; pl_read = "Read list"; pl_reread = "Read again"; pl_retry = "Try again"; pl_link = "Playlist link"; pl_read_hint = "Read the list to see its songs and pick which ones to download."; par_tip = "Or type any number from 1 to 50"; pl_go_when = "Download when the list is read"; pl_have = "{0} already downloaded"; pl_tag = "downloaded"; f_ready = "Ready"; report = "Report a problem"; report_err = "Something went wrong · Report it"; report_tip = "Opens a new issue on GitHub, filled in with the app version, settings and the last errors. Personal folder and account names are taken out, and you see everything before you send it."; report_sent = "Report opened in your browser. Add a few words about what happened and submit it."; flt_all = "All"; flt_active = "Downloading"; flt_waiting = "Waiting"; flt_done = "Done"; flt_skipped = "Skipped"; flt_failed = "Failed"; flt_deleted = "Deleted"; flt_sel = "Ticked"; flt_unsel = "Not ticked"; flt_new = "New"; flt_have = "Already have"; flt_audio = "Audio"; flt_video = "Video"; flt_none = "No files match this filter."; par_status2 = "{0} downloading · {1} getting ready"; pl_search = "Search this list…"; f_retry = "Try again"; retry_all = "Try failed again ({0})"; e_403 = "YouTube refused the download. Update yt-dlp, then try again"; e_gone = "This video is no longer available"; e_geo = "Not available in your country"; e_net = "Network problem. Check the connection and try again"; close_title = "Downloads are still running"; close_text = "Closing now stops them. Files that were half-way continue next time you download the same list."; close_ok = "Stop and close"; close_keep = "Keep downloading"; close_run = "{0} downloading · {1} converting"; pl_autogo = "Starts as soon as the list is read · click to cancel"; app_new = "Version {0} is out"; n_folder_name = "Folder name"; fk_playlist = "{playlist} Playlist name"; fk_channel = "{channel} Channel"; fk_today = "{today} Download date"; n_dup = "If another file already has this name"; dup_num = "Add a number: Name (2)"; dup_id = "Add the ID: Name [ID]"; dup_skip = "Skip it"; n_pv_dup = "If that name is already taken"; dup_skipped = "not downloaded, skipped"; n_folder = "Each playlist in its own folder"; si_title = "Sign in to YouTube"; si_desc = "Opens a Google sign-in window. Once you're signed in it closes by itself and downloads use that account."; si_btn = "Sign in"; si_again = "Sign in again"; si_wait = "Sign in in the window that opened. It closes by itself when you're done."; si_done = "Signed in. The sign-in window has been closed."; si_closed = "The sign-in window was closed before you signed in."; si_timeout = "Sign-in took too long, so the window was closed. Try again."; si_nobrowser = "The sign-in window needs Microsoft Edge or Google Chrome."; si_fail = "Couldn't read the sign-in: {0}"; si_out = "Sign out"; si_signed_out = "Signed out. The app now downloads as a guest."; app_upd_tip = "Download and install the new version. The app restarts by itself."; app_upd_dl = "Downloading update… {0}%"; app_upd_inst = "Installing update…"; app_upd_busy = "Will update when the downloads finish"; app_upd_fail = "Update failed, opening the download page"; conv_wait = "Downloaded, waiting to convert"; conv_left = "Converting the last files… {0} left"; conv_fail = "Conversion failed"; lib_all = "All"; lib_del_pl = "Delete playlist"; del_pl_title = "Delete the whole playlist?"; del_pl_text = "All its files go to the Recycle Bin and are taken out of the download history, so if you add the playlist again it downloads from the start."; lib_del_busy = "Wait until the downloads finish."; hist_sync = "Download history: {0} deleted file(s) will download again"
    n_preview = "HOW IT WILL LOOK"; n_pv_list = "From a playlist"; n_pv_single = "Single video"; sample_pl = "My playlist"; sample_title = "Artist - Song Title"; sample_artist = "Artist"; sample_album = "Greatest Hits"
    n_auto_d = "Automatic: audio is named Artist - Title, video by its title."; n_noid = "Two videos with the same name: the second one is skipped."; n_applies = "{index} appears only for playlists, together with the separator after it. Applies to new downloads; downloaded files keep their names."
    tk_title = "{title} Title"; tk_artist = "{artist} Artist"; tk_channel = "{channel} Channel"; tk_album = "{album} Album"; tk_date = "{date} Date"; tk_index = "{index} Playlist no."; tk_id = "{id} YouTube ID"
    download_sel = "Download {0} of {1}"; max_tip = "Maximize"; min_tip = "Minimize"; close_tip = "Close"; acc_tip = "Account and block protection"; h_files = "FILES IN THIS JOB"; files_done = "{0} of {1} done"; files_skip = "{0} skipped"; files_fail = "{0} failed"; f_have = "already have it"; lib = "Downloaded"; h_lib = "DOWNLOADED FILES"; lib_sum = "{0} files · {1}"; lib_refresh_tip = "Refresh"; search_lib = "Search by title, artist or folder…"; lib_empty = "Nothing found."; search_files = "Search in this job…"; q_applying = "Updating the queue…"; del_title = "Delete this file?"; del_text = "It goes to the Recycle Bin, so you can still restore it. It's also removed from the download history, so you can download it again later."; del_ok = "Delete"; cancel = "Cancel"; f_deleted = "deleted"; tab_dl = "Download"; tab_queue = "Queue"; tab_lib = "Downloaded"; tab_set = "Settings"; pl_hint_h = "Playlists"; pl_hint = "Paste a playlist, mix or album link and its songs show up here, so you can pick exactly which ones to download."; q_empty = "Paste a link and click Download. While something is downloading you can keep adding videos, songs or playlists: they wait in this queue."
    h_queue = "QUEUE"; q_clear = "Clear finished"; resume = "Resume"; add_queue = "Add to queue"; add_queue_sel = "Add {0} of {1} to queue"
    q_done_all = "All done ✓"; q_done_err = "Finished: {0} done, {1} with errors"; q_videos = "{0} videos"
    h_protect = "PROTECTION FROM BLOCKS"
    p_fast = "Fast"; p_balanced = "Balanced"; p_safe = "Safe"; p_stealth = "Stealth"
    pd_fast = "No pauses. Fine for a few single videos."
    pd_balanced = "Short pauses: 0.75 s between requests, 5–10 s between videos."
    pd_safe = "Recommended by yt-dlp (-t sleep): 0.75 s between requests, 10–20 s between videos."
    pd_stealth = "Very cautious: 2 s between requests, 20–45 s between videos, speed capped at 3 MB/s. For huge playlists."
    est = "≈ {0} videos/hour at most · your limit ≈ {1}/hour"
    est_fast = "No pacing · your limit ≈ {0}/hour — fine for a handful of videos"
    h_opts = "OPTIONS"
    o_pl = "Whole playlist"; o_pl_d = "Off: a link with &list= downloads only that one video."
    o_arch = "Skip already downloaded"; o_arch_d = "Remembers what you've downloaded and never asks YouTube for it again."
    o_thumb = "Cover and info"; o_thumb_d = "Thumbnail, title and channel are written into the file."
    o_subs = "Subtitles"; o_subs_d = "Video only. Embeds English, Serbian, Croatian and Bosnian subtitles when available."
    o_max = "Max per run"; o_max_d = "Stops after this many downloads. Split big jobs to stay under the radar."
    unlimited = "All"
    o_limit = "Speed (MB/s)"; o_limit_d = "A moderate speed looks more natural on big playlists."
    nolimit = "Off"
    download = "Download"; stop = "Stop"
    show_log = "Show details  ▾"; hide_log = "Hide details  ▴"
    starting = "Starting…"; connecting = "Connecting to YouTube…"; queued = "{0} links queued"
    prep = "Getting tools ready…"; prep_sub = "Only what is missing: yt-dlp, FFmpeg and Deno (270 MB at most)."; prep_get = "Downloading {0}: {1} of {2} MB"; prep_unpack = "Unpacking {0}…"; prep_check = "Checking the tools…"
    ready = "Ready ✓"; ready_sub = "Tools downloaded."; prep_fail = "Couldn't download the tools"; prep_fail_sub = "Check your internet connection and try again."
    remaining = "{0} left"; skip = "Already downloaded — skipping"; pause = "Short pause {0:0} s — staying under the radar"
    merging = "Merging video and audio…"; extracting = "Converting to audio…"; embedding = "Writing cover and info…"; reading = "Reading video info…"
    done = "Done ✓"; done_sub = "Saved to: {0}"; maxed = "Reached the limit for this run ✓"; maxed_sub = "Click Download again later to continue where it stopped."
    stopped = "Stopped"; stopped_sub = "Click Download again to resume where it stopped."
    failed = "Finished with errors"; see_log = "See details below."
    f_bot = "YouTube wants you to confirm you're not a bot. Wait a while, use Safe or Stealth protection, and/or sign in with a secondary account."
    f_429 = "Too many requests (429). Wait an hour or two and switch to Stealth protection."
    f_private = "This video is private or restricted — sign in with an account that can see it."
    f_url = "This link isn't supported — check that it's correct."
    f_sig = "YouTube changed something — click Update (top right) and try again."
    upd_ok = "yt-dlp is up to date ✓"; upd_fail = "Update failed"; upd_run = "Updating yt-dlp…"; upd_sub = "Checking for a new version"
    nojs = "Deno, which yt-dlp needs for YouTube, could not be downloaded, so downloads may fail. Check your internet connection: the app tries again at the next download."
    h_fmt = @{ mp4 = "Plays everywhere — phone, TV, Windows. H.264 video (YouTube offers it up to 1080p)."
               mkv = "Best possible quality (incl. 4K), any codec. Great for VLC and PCs."
               webm = "VP9/AV1 + Opus. Excellent quality, smaller file; some devices can't play it."
               mp3 = "Plays absolutely everywhere."
               m4a = "AAC — YouTube's original audio without re-encoding, smaller than MP3."
               opus = "YouTube's original audio, best quality per megabyte."
               flac = "No further loss (but not better than the source). Large file."
               wav = "Uncompressed, for editing. Huge file." }
}
sr = @{
    tagline = "YouTube i YouTube Music"
    update = "Ažuriraj"; update_tip = "Ažuriraj yt-dlp. YouTube često mijenja sistem — ako nešto prestane raditi, prvo ovo."
    h_link = "LINK"; url_hint = "Zalijepi YouTube ili YouTube Music link (video, pjesma, album, plejlista, kanal)…"; url_need = "Prvo zalijepi bar jedan link (https://…)"
    paste = "Zalijepi"; clear = "Očisti"; multi = "Više linkova? Jedan po redu."
    h_what = "ŠTA PREUZIMAM"; video = "Video"; audio = "Samo audio"; format = "Format"; quality = "Kvalitet"; best = "Najbolji"
    h_save = "SAČUVAJ U"; change = "Promijeni"; open_tip = "Otvori folder"; pick_folder = "Gdje da čuvam preuzete fajlove?"
    h_account = "NALOG"; check = "Provjeri"; checking = "Provjeravam…"; source = "Izvor prijave"
    guest = "Gost (bez prijave)"; src_app = "Prozor za prijavu"; file = "cookies.txt fajl…"
    acc_guest = "Nisi prijavljen — gost"; acc_guest_sub = "Javni videi rade bez problema. Limit ≈ 300 videa/sat."
    acc_signed = "Prijavljen"; acc_unknown = "Još nije provjereno"; acc_unknown_sub = "Klikni Provjeri da vidiš koji se nalog koristi."
    acc_warn = "Sa nalogom je limit ≈ 2000 videa/sat, ali YouTube može banovati sam nalog. Koristi sporedni nalog."
    acc_err = "Ne mogu pročitati prijavu"
    err_locked = "{0} je otvoren i drži kolačiće zaključane. Zatvori ga potpuno (i iz trake pored sata) pa provjeri ponovo."
    err_encrypted = "{0} na Windowsu šifruje kolačiće pa se ne mogu pročitati. Koristi Firefox ili cookies.txt fajl."
    err_nobrowser = "{0} izgleda nije instaliran."
    err_nofile = "Fajl sa kolačićima ne postoji."
    err_nodata = "U fajlu nema YouTube kolačića."
    err_expired = "Kolačići su istekli (YouTube ih rotira). Izvezi ih ponovo — najbolje iz privatnog prozora koji odmah zatvoriš."
    err_network = "Ne mogu dobiti YouTube da provjerim nalog."
    err_other = "Neočekivana greška: {0}"
    hint_guest = "Preporučeno za svakodnevno. Bez naloga — nema šta da se banuje osim gost sesije tvoje IP adrese."
    hint_app = "Prijavljen preko prozora za prijavu u programu (Prijavi se iznad). Odjavi se briše prijavu."
    hint_firefox = "Radi najbolje. Prvo se prijavi na YouTube u Firefoxu."
    hint_chrome = "Chrome na Windowsu zaključava i šifruje kolačiće — koristi brzi uvoz u 3 koraka iznad."
    hint_edge = "Edge na Windowsu šifruje kolačiće — koristi brzi uvoz u 3 koraka iznad."
    hint_brave = "Brave zaključava i šifruje kolačiće kao Chrome — koristi brzi uvoz u 3 koraka iznad."
    hint_file = "Najsigurniji način za nalog: otvori privatni prozor, prijavi se, idi na youtube.com/robots.txt, izvezi ekstenzijom 'Get cookies.txt LOCALLY' i zatvori privatni prozor."
    pick_cookies = "Izaberi cookies.txt fajl"
    imp_title = "Uvezi prijavu iz browsera"
    imp_why = "Chrome, Edge i Brave na Windowsu zaključavaju i šifruju kolačiće, pa ih nijedan program ne može direktno pročitati. Ovaj uvoz od 1 minute radi uvijek."
    imp_s1 = "Instaliraj besplatnu ekstenziju 'Get cookies.txt LOCALLY' (preporuka yt-dlp-a; ne šalje podatke nigdje)."
    imp_s1_btn = "Otvori stranicu ekstenzije"
    imp_s2 = "Otvori YouTube, provjeri da si prijavljen, klikni ikonicu ekstenzije (slagalica → Get cookies.txt LOCALLY) i pritisni Export."
    imp_s2_btn = "Otvori YouTube"
    imp_s3 = "To je to — program sam pokupi fajl iz Downloads, prebaci ga u svoj folder i pokaže tvoj nalog."
    imp_wait = "Čekam izvezeni fajl…"; imp_done = "Uvezeno ✓"; imp_manual = "Izaberi fajl ručno"
    pl_loading = "Učitavam listu…"; pl_info = "{0} videa · {1} izabrano"; pl_all = "Sve"; pl_none = "Ništa"
    pl_many = "{0} plejliste"; pl_fail = "Ne mogu učitati ovu listu"; pl_wait = "Lista se još učitava. Sačekaj trenutak, pa izaberi šta preuzimaš."; pl_none_sel = "Označi bar jedan video sa liste."
    h_name = "NAZIV FAJLA"; n_pattern = "Naziv"; n_auto = "Automatski"; n_at = "Izvođač - Naslov"; n_t = "Naslov"; n_ta = "Naslov - Izvođač"; n_ct = "Kanal - Naslov"; n_custom = "Vlastiti"
    n_fields = "Dodaj polje tamo gdje je kursor"; n_presets = "Gotovi šabloni"; n_dat = "Datum Naslov"; n_ti = "Broj - Naslov"; o_sb = "SponsorBlock"; o_sb_d = "Izbacuje dijelove koje su gledaoci označili na sponsor.ajay.app. Reklame: sponzori i samopromocija. Samo muzika: i uvodi, odjave i pričanje u muzičkim spotovima."; sb_off = "Isključeno"; sb_ads = "Reklame"; sb_music = "Samo muzika"; notice_done = "Preuzimanje završeno"; notice_body = "{0} fajl(ova) sačuvano u {1}"; notice_fail = "{0} nije uspjelo"; o_par = "Istovremeno"; o_par_d = "Koliko pjesama ili videa se skida u isto vrijeme. Radi za plejlistu otvorenu u pregledu; ostali linkovi idu jedan po jedan."; par_warn = "Na tvoju odgovornost: više preuzimanja odjednom povećava šansu da te YouTube uspori, traži prijavu ili privremeno blokira."; par_status = "{0} se skida istovremeno"; par_log = "Paralelno preuzimanje: do {0} odjednom"; par_cant = "Posebno mogu krenuti samo fajlovi plejliste otvorene u pregledu"; f_start = "Pokreni odmah"; f_gone = "Nije pronađen u listi"; radio = "Autoplay"; radio_off = "Isključeno"; radio_d = "Skini i pjesme koje bi YouTube pustio poslije ove. Svaki put pravi novu listu."; pl_read = "Očitaj listu"; pl_reread = "Očitaj ponovo"; pl_retry = "Pokušaj ponovo"; pl_link = "Link liste"; pl_read_hint = "Očitaj listu da vidiš pjesme i izabereš koje preuzimaš."; par_tip = "Ili upiši bilo koji broj od 1 do 50"; pl_go_when = "Preuzmi kad se lista učita"; pl_have = "{0} već preuzeto"; pl_tag = "preuzeto"; f_ready = "Spremno"; report = "Prijavi problem"; report_err = "Nešto nije u redu · Prijavi"; report_tip = "Otvara novu prijavu na GitHubu, popunjenu verzijom aplikacije, podešavanjima i zadnjim greškama. Lična imena foldera i naloga su uklonjena, a sve vidiš prije slanja."; report_sent = "Prijava je otvorena u pregledniku. Dopiši par riječi šta se desilo i pošalji."; flt_all = "Sve"; flt_active = "Skida se"; flt_waiting = "Čeka"; flt_done = "Preuzeto"; flt_skipped = "Preskočeno"; flt_failed = "Greška"; flt_deleted = "Obrisano"; flt_sel = "Izabrano"; flt_unsel = "Nije izabrano"; flt_new = "Novo"; flt_have = "Već preuzeto"; flt_audio = "Audio"; flt_video = "Video"; flt_none = "Nijedan fajl ne odgovara ovom filteru."; par_status2 = "{0} se skida · {1} se priprema"; pl_search = "Traži u ovoj listi…"; f_retry = "Pokušaj ponovo"; retry_all = "Ponovo neuspjele ({0})"; e_403 = "YouTube je odbio preuzimanje. Ažuriraj yt-dlp pa pokušaj ponovo"; e_gone = "Ovaj video više nije dostupan"; e_geo = "Nije dostupno u tvojoj zemlji"; e_net = "Problem sa mrežom. Provjeri vezu i pokušaj ponovo"; close_title = "Preuzimanje je još u toku"; close_text = "Ako sada zatvoriš, preuzimanje staje. Započeti fajlovi se nastavljaju kad sljedeći put preuzimaš istu listu."; close_ok = "Zaustavi i zatvori"; close_keep = "Nastavi preuzimanje"; close_run = "{0} se skida · {1} se konvertuje"; pl_autogo = "Kreće čim se lista učita · klik za otkazivanje"; app_new = "Izašla je verzija {0}"; n_folder_name = "Naziv foldera"; fk_playlist = "{playlist} Naziv plejliste"; fk_channel = "{channel} Kanal"; fk_today = "{today} Datum preuzimanja"; n_dup = "Ako neki fajl već ima to ime"; dup_num = "Dodaj broj: Ime (2)"; dup_id = "Dodaj ID: Ime [ID]"; dup_skip = "Preskoči"; n_pv_dup = "Ako je to ime već zauzeto"; dup_skipped = "ne preuzima se, preskače se"; n_folder = "Svaka plejlista u svom folderu"; si_title = "Prijava na YouTube"; si_desc = "Otvara Google prozor za prijavu. Kad se prijaviš, zatvori se sam i preuzimanje koristi taj nalog."; si_btn = "Prijavi se"; si_again = "Prijavi se ponovo"; si_wait = "Prijavi se u prozoru koji se otvorio. Zatvoriće se sam kad završiš."; si_done = "Prijavljen si. Prozor za prijavu je zatvoren."; si_closed = "Prozor za prijavu je zatvoren prije nego što si se prijavio."; si_timeout = "Prijava je trajala predugo pa je prozor zatvoren. Pokušaj ponovo."; si_nobrowser = "Za prozor za prijavu treba Microsoft Edge ili Google Chrome."; si_fail = "Ne mogu pročitati prijavu: {0}"; si_out = "Odjavi se"; si_signed_out = "Odjavljen si. Program sad preuzima kao gost."; app_upd_tip = "Preuzmi i instaliraj novu verziju. Program se sam ponovo pokrene."; app_upd_dl = "Preuzimam ažuriranje… {0}%"; app_upd_inst = "Instaliram ažuriranje…"; app_upd_busy = "Ažuriraće se kad se preuzimanja završe"; app_upd_fail = "Ažuriranje nije uspjelo, otvaram stranicu za preuzimanje"; conv_wait = "Preuzeto, čeka konverziju"; conv_left = "Konvertujem zadnje fajlove… još {0}"; conv_fail = "Konverzija nije uspjela"; lib_all = "Sve"; lib_del_pl = "Obriši plejlistu"; del_pl_title = "Obrisati cijelu plejlistu?"; del_pl_text = "Svi njeni fajlovi idu u korpu za otpatke i brišu se iz istorije preuzimanja, pa se plejlista, ako je ponovo dodaš, skida od početka."; lib_del_busy = "Sačekaj da se preuzimanja završe."; hist_sync = "Istorija preuzimanja: {0} obrisanih fajlova se skida ponovo"
    n_preview = "KAKO ĆE IZGLEDATI"; n_pv_list = "Iz plejliste"; n_pv_single = "Pojedinačni video"; sample_pl = "Moja plejlista"; sample_title = "Izvođač - Naziv pjesme"; sample_artist = "Izvođač"; sample_album = "Najveći hitovi"
    n_auto_d = "Automatski: audio dobija naziv Izvođač - Naslov, video naslov videa."; n_noid = "Dva videa istog naziva: drugi se preskače."; n_applies = "{index} se pojavljuje samo kod plejlista, zajedno sa znakom iza njega. Važi za nova preuzimanja; već preuzeti fajlovi zadržavaju svoje ime."
    tk_title = "{title} Naslov"; tk_artist = "{artist} Izvođač"; tk_channel = "{channel} Kanal"; tk_album = "{album} Album"; tk_date = "{date} Datum"; tk_index = "{index} Broj u plejlisti"; tk_id = "{id} YouTube ID"
    download_sel = "Preuzmi {0} od {1}"; max_tip = "Maksimizuj"; min_tip = "Minimizuj"; close_tip = "Zatvori"; acc_tip = "Nalog i zaštita od blokade"; h_files = "FAJLOVI U OVOM POSLU"; files_done = "{0} od {1} gotovo"; files_skip = "{0} preskočeno"; files_fail = "{0} sa greškom"; f_have = "već postoji"; lib = "Preuzeto"; h_lib = "PREUZETI FAJLOVI"; lib_sum = "{0} fajlova · {1}"; lib_refresh_tip = "Osvježi"; search_lib = "Traži po nazivu, izvođaču ili folderu…"; lib_empty = "Ništa nije pronađeno."; search_files = "Traži u ovom poslu…"; q_applying = "Ažuriram red…"; del_title = "Obrisati ovaj fajl?"; del_text = "Ide u Korpu za otpatke, pa ga možeš vratiti. Briše se i iz istorije preuzimanja, pa ga kasnije možeš ponovo preuzeti."; del_ok = "Obriši"; cancel = "Otkaži"; f_deleted = "obrisano"; tab_dl = "Preuzimanje"; tab_queue = "Red"; tab_lib = "Preuzeto"; tab_set = "Podešavanja"; pl_hint_h = "Plejliste"; pl_hint = "Zalijepi link plejliste, miksa ili albuma i ovdje će se pojaviti sve pjesme, pa biraš tačno koje preuzimaš."; q_empty = "Zalijepi link i klikni Preuzmi. Dok traje preuzimanje, možeš dodavati nove videe, pjesme ili plejliste: čekaju ovdje u redu."
    h_queue = "RED ZA PREUZIMANJE"; q_clear = "Očisti završene"; resume = "Nastavi"; add_queue = "Dodaj u red"; add_queue_sel = "Dodaj {0} od {1} u red"
    q_done_all = "Sve završeno ✓"; q_done_err = "Završeno: {0} uspješno, {1} sa greškom"; q_videos = "{0} videa"
    h_protect = "ZAŠTITA OD BLOKADE"
    p_fast = "Brzo"; p_balanced = "Umjereno"; p_safe = "Sigurno"; p_stealth = "Neprimjetno"
    pd_fast = "Bez pauza. U redu za par pojedinačnih videa."
    pd_balanced = "Kratke pauze: 0.75 s između zahtjeva, 5–10 s između videa."
    pd_safe = "Preporuka yt-dlp-a (-t sleep): 0.75 s između zahtjeva, 10–20 s između videa."
    pd_stealth = "Vrlo oprezno: 2 s između zahtjeva, 20–45 s između videa, brzina do 3 MB/s. Za ogromne plejliste."
    est = "≈ najviše {0} videa/sat · tvoj limit ≈ {1}/sat"
    est_fast = "Bez usporavanja · tvoj limit ≈ {0}/sat — u redu za par videa"
    h_opts = "OPCIJE"
    o_pl = "Cijela plejlista"; o_pl_d = "Isključeno: iz linka sa &list= skida se samo taj jedan video."
    o_arch = "Preskoči već preuzeto"; o_arch_d = "Pamti šta je skinuto i ne traži to ponovo od YouTube-a."
    o_thumb = "Omot i podaci"; o_thumb_d = "Sličica, naslov i kanal upisani u sam fajl."
    o_subs = "Titlovi"; o_subs_d = "Samo za video. Ugrađuje engleske, srpske, hrvatske i bosanske ako postoje."
    o_max = "Najviše odjednom"; o_max_d = "Staje nakon ovoliko preuzimanja. Podijeli velike poslove da ostaneš ispod radara."
    unlimited = "Sve"
    o_limit = "Brzina (MB/s)"; o_limit_d = "Kod velikih plejlisti umjerena brzina izgleda prirodnije."
    nolimit = "Bez"
    download = "Preuzmi"; stop = "Zaustavi"
    show_log = "Prikaži detalje  ▾"; hide_log = "Sakrij detalje  ▴"
    starting = "Pokrećem…"; connecting = "Povezujem se sa YouTube-om…"; queued = "{0} linkova u redu"
    prep = "Pripremam alate…"; prep_sub = "Samo ono što nedostaje: yt-dlp, FFmpeg i Deno (najviše 270 MB)."; prep_get = "Preuzimam {0}: {1} od {2} MB"; prep_unpack = "Raspakujem {0}…"; prep_check = "Provjeravam alate…"
    ready = "Spremno ✓"; ready_sub = "Alati su preuzeti."; prep_fail = "Preuzimanje alata nije uspjelo"; prep_fail_sub = "Provjeri internet vezu pa probaj ponovo."
    remaining = "još {0}"; skip = "Već preuzeto — preskačem"; pause = "Kratka pauza {0:0} s — ostajem ispod radara"
    merging = "Spajam video i zvuk…"; extracting = "Pretvaram u audio…"; embedding = "Upisujem omot i podatke…"; reading = "Čitam podatke o videu…"
    done = "Gotovo ✓"; done_sub = "Sačuvano u: {0}"; maxed = "Dostignut limit za ovo pokretanje ✓"; maxed_sub = "Klikni Preuzmi kasnije da nastaviš gdje je stalo."
    stopped = "Zaustavljeno"; stopped_sub = "Klikni Preuzmi ponovo da nastaviš gdje je stalo."
    failed = "Završeno uz greške"; see_log = "Pogledaj detalje ispod."
    f_bot = "YouTube traži potvrdu da nisi bot. Sačekaj malo, uključi Sigurno ili Neprimjetno i/ili se prijavi sporednim nalogom."
    f_429 = "Previše zahtjeva (429). Sačekaj sat-dva i prebaci na Neprimjetno."
    f_private = "Video je privatan ili ograničen — prijavi se nalogom koji ga može vidjeti."
    f_url = "Link nije podržan — provjeri da je ispravan."
    f_sig = "YouTube je nešto promijenio — klikni Ažuriraj (gore desno) pa probaj ponovo."
    upd_ok = "yt-dlp je ažuran ✓"; upd_fail = "Ažuriranje nije uspjelo"; upd_run = "Ažuriram yt-dlp…"; upd_sub = "Provjeravam novu verziju"
    nojs = "Deno, koji yt-dlp-u treba za YouTube, nije preuzet, pa preuzimanja mogu pasti. Provjeri internet: aplikacija pokušava ponovo pri sljedećem preuzimanju."
    h_fmt = @{ mp4 = "Radi svuda — telefon, TV, Windows. H.264 video (YouTube ga nudi do 1080p)."
               mkv = "Najbolji mogući kvalitet (i 4K), svi kodeci. Za VLC i računar."
               webm = "VP9/AV1 + Opus. Odličan kvalitet, manji fajl; neki uređaji ga ne čitaju."
               mp3 = "Radi apsolutno svuda."
               m4a = "AAC — originalni YouTube zvuk bez ponovne konverzije, manji od MP3."
               opus = "Originalni YouTube zvuk, najbolji kvalitet po megabajtu."
               flac = "Bez dodatnog gubitka (ali ne bolje od izvora). Veliki fajl."
               wav = "Nekompresovano, za montažu. Ogroman fajl." }
}
}
$script:lang = "en"
function T($key) {
    $s = $L[$script:lang][$key]; if ($null -eq $s) { $s = $L.en[$key] }; if ($null -eq $s) { $s = $key }
    if ($args.Count) { $s = $s -f $args }
    return $s
}

# Protection profiles: seconds between requests, min/max seconds between videos, subtitle sleep, speed cap
$Profiles = [ordered]@{
    fast     = @{ req = 0;    min = 0;  max = 0;  subs = 0;  rate = "" }
    balanced = @{ req = 0.75; min = 5;  max = 10; subs = 3;  rate = "" }
    safe     = @{ req = 0.75; min = 10; max = 20; subs = 5;  rate = "" }
    stealth  = @{ req = 2;    min = 20; max = 45; subs = 10; rate = "3M" }
}

# ---------- Background process runner (keeps the window responsive) ----------
Add-Type -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Collections.Concurrent;
public class PlItem : System.ComponentModel.INotifyPropertyChanged {
    public event System.ComponentModel.PropertyChangedEventHandler PropertyChanged;
    private bool _sel = true;
    public bool Selected {
        get { return _sel; }
        set { if (_sel != value) { _sel = value; if (PropertyChanged != null) PropertyChanged(this, new System.ComponentModel.PropertyChangedEventArgs("Selected")); } }
    }
    public string Num { get; set; }
    public string Id { get; set; }
    public string Path { get; set; }
    public string Title { get; set; }
    public string Channel { get; set; }
    public string Duration { get; set; }
    public string Playlist { get; set; }
    public bool Have { get; set; }   // already in the download history
    public string PlUploader { get; set; }
}
public class QJob : System.ComponentModel.INotifyPropertyChanged {
    public event System.ComponentModel.PropertyChangedEventHandler PropertyChanged;
    private void N(string p) { if (PropertyChanged != null) PropertyChanged(this, new System.ComponentModel.PropertyChangedEventArgs(p)); }
    private string _title, _detail, _state = "waiting";
    public string Title  { get { return _title; }  set { _title = value; N("Title"); } }
    public string Detail { get { return _detail; } set { _detail = value; N("Detail"); } }
    public string State  { get { return _state; }  set { _state = value; N("State"); } }
    public string Args { get; set; }
    public string ListUploader { get; set; }
    public string ListTitle { get; set; }  // its title from the preview (a file fetched on its own keeps the playlist folder)
    public string ListUrl { get; set; }    // the one playlist link of a job opened in the preview (null = can't run one yt-dlp per file)
    public string PostArgs { get; set; }   // audio jobs: the background conversion run, with {INFO} for the info json (null = no pipeline)
    public string Folder { get; set; }
    public string Format { get; set; }
    public int Total { get; set; }
    public bool Named { get; set; }
    private bool _picked;
    public bool Picked { get { return _picked; } set { _picked = value; N("Picked"); } }   // shown in the files list
    public string[] Keep;   // only these video ids (null = all)
    public System.Collections.Generic.List<string> Removed = new System.Collections.Generic.List<string>();
    public System.Collections.ObjectModel.ObservableCollection<QFile> Files = new System.Collections.ObjectModel.ObservableCollection<QFile>();
}
// One file inside a job (shown in the per-file list)
public class QFile : System.ComponentModel.INotifyPropertyChanged {
    public event System.ComponentModel.PropertyChangedEventHandler PropertyChanged;
    private void N(string p) { if (PropertyChanged != null) PropertyChanged(this, new System.ComponentModel.PropertyChangedEventArgs(p)); }
    private string _title, _info, _state = "waiting"; private double _pct;
    public string Title { get { return _title; } set { _title = value; N("Title"); } }
    public string Info  { get { return _info; }  set { _info = value; N("Info"); } }
    public string State { get { return _state; } set { _state = value; N("State"); } }
    public double Pct   { get { return _pct; }   set { _pct = value; N("Pct"); } }
    public string Num { get; set; }
    public string Id { get; set; }
    public string Path { get; set; }
    public bool Forced { get; set; }   // "start now": runs right away, beyond the parallel limit
}
// Keeps Windows awake while something downloads
public static class Power {
    [System.Runtime.InteropServices.DllImport("kernel32.dll")]
    public static extern uint SetThreadExecutionState(uint flags);
}
public class ProcRunner {
    public ConcurrentQueue<string> Lines = new ConcurrentQueue<string>();
    public Process P;
    // running until it has exited AND both outputs were read to the end: the last lines (a finished download's
    // hand-over, for one) are still on their way when the process is already gone
    volatile bool outDone, errDone;
    public bool Running { get { return P != null && (!P.HasExited || !outDone || !errDone); } }
    public int ExitCode { get { return (P != null && P.HasExited) ? P.ExitCode : -1; } }
    public void Start(string exe, string args) {
        var psi = new ProcessStartInfo(exe, args);
        psi.UseShellExecute = false; psi.CreateNoWindow = true;
        psi.RedirectStandardOutput = true; psi.RedirectStandardError = true;
        psi.StandardOutputEncoding = System.Text.Encoding.UTF8;
        psi.StandardErrorEncoding = System.Text.Encoding.UTF8;
        psi.EnvironmentVariables["PYTHONIOENCODING"] = "utf-8";
        psi.EnvironmentVariables["PYTHONUTF8"] = "1";
        P = new Process(); P.StartInfo = psi;
        P.OutputDataReceived += (s, e) => { if (e.Data != null) Lines.Enqueue(e.Data); else outDone = true; };
        P.ErrorDataReceived  += (s, e) => { if (e.Data != null) Lines.Enqueue(e.Data); else errDone = true; };
        P.Start(); P.BeginOutputReadLine(); P.BeginErrorReadLine();
    }
    public void Kill() {
        if (P == null || P.HasExited) return;
        try {
            var k = new ProcessStartInfo("taskkill", "/T /F /PID " + P.Id);
            k.CreateNoWindow = true; k.UseShellExecute = false;
            Process.Start(k).WaitForExit();
        } catch {}
    }
}
"@

# ---------- UI ----------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="YT Downloader 2027" Width="1280" Height="720" MinWidth="960" MinHeight="540"
        WindowStartupLocation="Manual" Background="#0B0D24" Foreground="#E8EAED"
        FontFamily="Segoe UI" FontSize="13" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="48" ResizeBorderThickness="6" GlassFrameThickness="0" CornerRadius="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>

  <Window.Resources>
    <!-- Logo: rounded corner-bracket frame with a YouTube-style play tile -->
    <LinearGradientBrush x:Key="LogoGrad" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#085FE5" Offset="0"/>
      <GradientStop Color="#00A8FF" Offset="1"/>
    </LinearGradientBrush>
    <DrawingImage x:Key="Logo">
      <DrawingImage.Drawing>
        <DrawingGroup>
          <GeometryDrawing Brush="Transparent" Geometry="M0,0 H64 V64 H0 Z"/>
          <GeometryDrawing Geometry="M4,15 V9 A5,5 0 0 1 9,4 H15 M49,4 H55 A5,5 0 0 1 60,9 V15 M60,49 V55 A5,5 0 0 1 55,60 H49 M15,60 H9 A5,5 0 0 1 4,55 V49">
            <GeometryDrawing.Pen>
              <Pen Thickness="4" StartLineCap="Round" EndLineCap="Round" Brush="{StaticResource LogoGrad}"/>
            </GeometryDrawing.Pen>
          </GeometryDrawing>
          <GeometryDrawing Brush="#0A4CC0">
            <GeometryDrawing.Geometry><RectangleGeometry Rect="14,23,36,25" RadiusX="7" RadiusY="7"/></GeometryDrawing.Geometry>
          </GeometryDrawing>
          <GeometryDrawing Brush="{StaticResource LogoGrad}">
            <GeometryDrawing.Geometry><RectangleGeometry Rect="14,17,36,26" RadiusX="7" RadiusY="7"/></GeometryDrawing.Geometry>
          </GeometryDrawing>
          <GeometryDrawing Brush="White" Geometry="M28,23.5 L39,30 L28,36.5 Z">
            <GeometryDrawing.Pen><Pen Brush="White" Thickness="2" LineJoin="Round"/></GeometryDrawing.Pen>
          </GeometryDrawing>
        </DrawingGroup>
      </DrawingImage.Drawing>
    </DrawingImage>

    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#12152F"/>
      <Setter Property="BorderBrush" Value="#1D2148"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="14"/>
      <Setter Property="Padding" Value="18,14"/>
      <Setter Property="Margin" Value="0,0,0,12"/>
    </Style>
    <Style x:Key="H" TargetType="TextBlock">
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="Margin" Value="0,0,0,10"/>
    </Style>
    <Style x:Key="Sub" TargetType="TextBlock">
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
    <Style x:Key="Icon" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe MDL2 Assets"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
    </Style>

    <Style x:Key="Chip" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#C8CCE4"/>
      <Setter Property="Margin" Value="0,0,6,6"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="#181C3A" BorderBrush="#262B55" BorderThickness="1" CornerRadius="16" Padding="13,6" MinWidth="50">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#3A4180"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#085FE5"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#085FE5"/>
                <Setter Property="Foreground" Value="White"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Smaller chip for the filters above lists -->
    <Style x:Key="FChip" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#AEB3D4"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Margin" Value="0,0,6,6"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="#151936" BorderBrush="#262B55" BorderThickness="1" CornerRadius="13" Padding="11,4">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#3A4180"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#16204D"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#085FE5"/>
                <Setter Property="Foreground" Value="White"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Segment" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="Transparent" CornerRadius="10" Padding="0,9">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#E8EAED"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#232858"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Lang" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="Transparent" CornerRadius="6" Padding="9,4">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#E8EAED"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#232858"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Tab" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,0,4"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="Transparent" BorderBrush="Transparent" BorderThickness="1" CornerRadius="10" Padding="14,10">
              <ContentPresenter HorizontalAlignment="Stretch" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#181C3A"/>
                <Setter Property="Foreground" Value="#E8EAED"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#085FE5"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#2F7BFF"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,0,10"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Background="Transparent">
              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
              <ContentPresenter VerticalAlignment="Center"/>
              <Border x:Name="track" Grid.Column="1" Width="42" Height="24" CornerRadius="12" Background="#262B55" Margin="16,0,0,0" VerticalAlignment="Center">
                <Ellipse x:Name="knob" Width="18" Height="18" Fill="#8E94B8" HorizontalAlignment="Left" Margin="3,0"/>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="track" Property="Background" Value="#085FE5"/>
                <Setter TargetName="knob" Property="Fill" Value="White"/>
                <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Slim dark scrollbars everywhere -->
    <ControlTemplate x:Key="ThumbTpl" TargetType="Thumb">
      <Border x:Name="t" CornerRadius="4" Background="#2E3466" Margin="2"/>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="Background" Value="#4A5299"/></Trigger>
        <Trigger Property="IsDragging" Value="True"><Setter TargetName="t" Property="Background" Value="#085FE5"/></Trigger>
      </ControlTemplate.Triggers>
    </ControlTemplate>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="MinWidth" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Border Background="Transparent"><Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb><Thumb Template="{StaticResource ThumbTpl}"/></Track.Thumb>
            </Track></Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/>
          <Setter Property="MinWidth" Value="0"/>
          <Setter Property="Height" Value="10"/>
          <Setter Property="MinHeight" Value="10"/>
          <Setter Property="Template">
            <Setter.Value>
              <ControlTemplate TargetType="ScrollBar">
                <Border Background="Transparent"><Track x:Name="PART_Track">
                  <Track.Thumb><Thumb Template="{StaticResource ThumbTpl}"/></Track.Thumb>
                </Track></Border>
              </ControlTemplate>
            </Setter.Value>
          </Setter>
        </Trigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="Tick" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="box" Width="18" Height="18" CornerRadius="5" BorderThickness="1.5" BorderBrush="#3A4180" Background="Transparent">
              <Path x:Name="mark" Data="M3,8 L6.5,11.5 L12.5,4.5" Stroke="White" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Visibility="Collapsed"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="box" Property="Background" Value="#085FE5"/>
                <Setter TargetName="box" Property="BorderBrush" Value="#085FE5"/>
                <Setter TargetName="mark" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Primary" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Height" Value="52"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="#085FE5" CornerRadius="12">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#2272F0"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Background" Value="#0A4CC0"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Secondary" TargetType="Button">
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Padding" Value="14,8"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="#181C3A" BorderBrush="#262B55" BorderThickness="1" CornerRadius="10" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#1F2449"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Background" Value="#151935"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Ghost" TargetType="Button">
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="Transparent" CornerRadius="8" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#181C3A"/>
                <Setter Property="Foreground" Value="#E8EAED"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="CloseBtn" TargetType="Button" BasedOn="{StaticResource Ghost}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#E81123"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Input" TargetType="TextBox">
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="CaretBrush" Value="#E8EAED"/>
      <Setter Property="SelectionBrush" Value="#085FE5"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Padding" Value="12,10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <!-- no Padding here: the TextBox applies its own Padding inside the content host -->
            <Border x:Name="b" Background="#0B0D24" BorderBrush="#262B55" BorderThickness="1" CornerRadius="10">
              <ScrollViewer x:Name="PART_ContentHost" VerticalScrollBarVisibility="Auto"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#085FE5"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Bar" TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" CornerRadius="4" Background="#1D2148"/>
              <Border x:Name="PART_Indicator" CornerRadius="4" Background="{TemplateBinding Foreground}" HorizontalAlignment="Left"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Link" TargetType="ToggleButton">
      <Setter Property="Foreground" Value="#8E94B8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToggleButton">
            <Border Background="Transparent" Padding="2,4"><ContentPresenter/></Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#E8EAED"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid x:Name="RootGrid">
    <Grid.RowDefinitions><RowDefinition Height="48"/><RowDefinition Height="*"/></Grid.RowDefinitions>
    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>

    <!-- Title bar -->
    <DockPanel Grid.Row="0" Grid.ColumnSpan="2" Margin="20,0,0,0" LastChildFill="False">
      <Image DockPanel.Dock="Left" Source="{StaticResource Logo}" Width="28" Height="28" VerticalAlignment="Center"/>
      <TextBlock DockPanel.Dock="Left" FontSize="15" VerticalAlignment="Center" Margin="11,0,0,1">
        <Run Text="YT Downloader" FontWeight="Bold"/><Run Text=" 2027" Foreground="#00A8FF"/>
      </TextBlock>
      <TextBlock DockPanel.Dock="Left" Uid="tagline" Foreground="#5C6290" FontSize="12" VerticalAlignment="Center" Margin="9,1,0,0"/>
      <TextBlock x:Name="LblVer" DockPanel.Dock="Left" Foreground="#444A78" FontSize="11" VerticalAlignment="Center" Margin="10,2,0,0"/>

      <Button x:Name="BtnClose" DockPanel.Dock="Right" Style="{StaticResource CloseBtn}" Width="48" Height="48" Uid="close">
        <TextBlock Style="{StaticResource Icon}" Text="&#xE8BB;" FontSize="10"/>
      </Button>
      <Button x:Name="BtnMax" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Width="48" Height="48" Uid="max">
        <TextBlock x:Name="MaxIcon" Style="{StaticResource Icon}" Text="&#xE922;" FontSize="10"/>
      </Button>
      <Button x:Name="BtnMin" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Width="48" Height="48" Uid="min">
        <TextBlock Style="{StaticResource Icon}" Text="&#xE921;" FontSize="10"/>
      </Button>
      <Border DockPanel.Dock="Right" Background="#12152F" CornerRadius="8" Padding="3" Margin="0,0,10,0" VerticalAlignment="Center">
        <StackPanel Orientation="Horizontal">
          <RadioButton x:Name="RbEn" Style="{StaticResource Lang}" GroupName="lang" Content="EN"/>
          <RadioButton x:Name="RbSr" Style="{StaticResource Lang}" GroupName="lang" Content="SR"/>
        </StackPanel>
      </Border>
      <Button x:Name="BtnAppUpd" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="10,6" Margin="0,0,8,0" VerticalAlignment="Center" Visibility="Collapsed">
        <StackPanel Orientation="Horizontal">
          <Ellipse Width="7" Height="7" Fill="#2FD27A" Margin="0,0,8,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="AppUpdText" FontSize="12" Foreground="#2FD27A"/>
        </StackPanel>
      </Button>
      <Button x:Name="BtnUpdate" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="10,6" Margin="0,0,8,0" VerticalAlignment="Center" Uid="update">
        <StackPanel Orientation="Horizontal">
          <TextBlock Style="{StaticResource Icon}" Text="&#xE895;" FontSize="12" Margin="0,0,7,0"/>
          <TextBlock Uid="update" FontSize="12"/>
        </StackPanel>
      </Button>
      <Button x:Name="BtnAcc" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="0" Margin="0,0,10,0" VerticalAlignment="Center" Uid="acc">
        <Border x:Name="AccPill" Background="#12152F" BorderBrush="#262B55" BorderThickness="1" CornerRadius="13" Padding="12,5">
          <StackPanel Orientation="Horizontal">
            <Ellipse x:Name="AccPillDot" Width="8" Height="8" Fill="#5C6290" Margin="0,0,8,0" VerticalAlignment="Center"/>
            <TextBlock x:Name="AccPillText" FontSize="12" Foreground="#E8EAED" MaxWidth="180" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
            <TextBlock x:Name="AccPillProt" FontSize="12" Foreground="#8E94B8" Margin="8,0,0,0" VerticalAlignment="Center"/>
            <TextBlock x:Name="AccPillArrow" Style="{StaticResource Icon}" Text="&#xE70D;" FontSize="9" Foreground="#00A8FF" Margin="10,1,0,0" VerticalAlignment="Center"/>
          </StackPanel>
        </Border>
      </Button>
    </DockPanel>

    <!-- Navigation rail: wide screens have spare width, so pages keep all the height -->
    <DockPanel Grid.Row="1" Width="214" Margin="14,4,0,16">
      <!-- What the queue is doing, visible from every page; click opens the queue -->
      <Border x:Name="QMini" DockPanel.Dock="Bottom" Background="#12152F" BorderBrush="#262B55" BorderThickness="1" CornerRadius="12" Padding="12,10" Cursor="Hand" Visibility="Collapsed">
        <StackPanel>
          <DockPanel Margin="0,0,0,2">
            <TextBlock DockPanel.Dock="Right" Text="{Binding Text, ElementName=LblCount}" Foreground="#8E94B8" FontSize="11" Margin="8,0,0,0" VerticalAlignment="Center"/>
            <TextBlock Text="{Binding Text, ElementName=LblTitle}" FontWeight="SemiBold" FontSize="12" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
          <TextBlock Text="{Binding Text, ElementName=LblStatus}" Foreground="#8E94B8" FontSize="11" TextTrimming="CharacterEllipsis" Margin="0,0,0,8"/>
          <ProgressBar Style="{StaticResource Bar}" Minimum="0" Maximum="100" Value="{Binding Value, ElementName=Prog, Mode=OneWay}" Foreground="{Binding Foreground, ElementName=Prog}"/>
        </StackPanel>
      </Border>
      <!-- report a problem: always at hand, amber when the app ran into an error -->
      <ToggleButton x:Name="BtnReport" DockPanel.Dock="Bottom" Style="{StaticResource Link}" Margin="14,0,0,6" HorizontalAlignment="Left">
        <StackPanel Orientation="Horizontal">
          <TextBlock Style="{StaticResource Icon}" Text="&#xEBE8;" FontSize="12" Margin="0,0,10,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="ReportText" FontSize="12"/>
        </StackPanel>
      </ToggleButton>
      <StackPanel>
        <RadioButton x:Name="TabDl" Style="{StaticResource Tab}" GroupName="tabs" IsChecked="True">
          <DockPanel><TextBlock Style="{StaticResource Icon}" Text="&#xE896;" Margin="0,0,12,0" VerticalAlignment="Center"/><TextBlock Uid="tab_dl"/></DockPanel>
        </RadioButton>
        <RadioButton x:Name="TabQueue" Style="{StaticResource Tab}" GroupName="tabs">
          <DockPanel>
            <TextBlock Style="{StaticResource Icon}" Text="&#xE8FD;" Margin="0,0,12,0" VerticalAlignment="Center"/>
            <Border x:Name="TabQueueBadge" DockPanel.Dock="Right" Background="#00A8FF" CornerRadius="9" MinWidth="20" Height="18" Padding="6,0" Visibility="Collapsed">
              <TextBlock x:Name="TabQueueCount" FontSize="11" FontWeight="Bold" Foreground="#0B0D24" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <TextBlock Uid="tab_queue"/>
          </DockPanel>
        </RadioButton>
        <RadioButton x:Name="TabLib" Style="{StaticResource Tab}" GroupName="tabs">
          <DockPanel><TextBlock Style="{StaticResource Icon}" Text="&#xE8F1;" Margin="0,0,12,0" VerticalAlignment="Center"/><TextBlock Uid="tab_lib"/></DockPanel>
        </RadioButton>
        <RadioButton x:Name="TabSet" Style="{StaticResource Tab}" GroupName="tabs">
          <DockPanel>
            <TextBlock Style="{StaticResource Icon}" Text="&#xE713;" Margin="0,0,12,0" VerticalAlignment="Center"/>
            <Ellipse x:Name="TabSetDot" DockPanel.Dock="Right" Width="8" Height="8" Fill="#F5B971" VerticalAlignment="Center" Visibility="Collapsed"/>
            <TextBlock Uid="tab_set"/>
          </DockPanel>
        </RadioButton>
      </StackPanel>
    </DockPanel>

    <!-- Page: Download -->
    <ScrollViewer x:Name="MainScroll" Grid.Row="1" Grid.Column="1" VerticalScrollBarVisibility="Auto">
      <Grid Margin="16,4,20,16">
        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <Border x:Name="JsWarn" Grid.ColumnSpan="3" Background="#2A1E12" BorderBrush="#5C3B14" BorderThickness="1" CornerRadius="10" Padding="14,10" Margin="0,0,0,14" Visibility="Collapsed">
          <TextBlock Uid="nojs" Foreground="#F5B971" TextWrapping="Wrap"/>
        </Border>
        <StackPanel x:Name="Col1" Grid.Row="1" Grid.Column="0">
        <!-- Link -->
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Style="{StaticResource H}" Uid="h_link"/>
            <Grid>
              <TextBox x:Name="TxtUrls" Style="{StaticResource Input}" Height="76" AcceptsReturn="True" TextWrapping="Wrap"/>
              <TextBlock x:Name="UrlHint" Uid="url_hint" IsHitTestVisible="False" Margin="15,11,0,0" Foreground="#5C6290" FontSize="14"/>
            </Grid>
            <DockPanel Margin="0,12,0,0">
              <Button x:Name="BtnPaste" Style="{StaticResource Secondary}" DockPanel.Dock="Left">
                <StackPanel Orientation="Horizontal">
                  <TextBlock Style="{StaticResource Icon}" Text="&#xE77F;" Margin="0,0,8,0"/><TextBlock Uid="paste"/>
                </StackPanel>
              </Button>
              <Button x:Name="BtnClear" Style="{StaticResource Ghost}" Padding="12,8" Margin="6,0,0,0" DockPanel.Dock="Left">
                <TextBlock Uid="clear"/>
              </Button>
              <TextBlock Uid="multi" Foreground="#5C6290" FontSize="12" VerticalAlignment="Center" HorizontalAlignment="Right"/>
            </DockPanel>
            <!-- One song in the box: also take the songs YouTube would play after it -->
            <DockPanel x:Name="RadioBox" Margin="0,14,0,0" Visibility="Collapsed">
              <TextBlock Uid="radio" Foreground="#C8CCE4" Margin="0,7,18,0" VerticalAlignment="Top"/>
              <StackPanel>
                <WrapPanel x:Name="PnlRadio"/>
                <TextBlock Uid="radio_d" Style="{StaticResource Sub}" TextWrapping="Wrap" Margin="2,0,0,0"/>
              </StackPanel>
            </DockPanel>
          </StackPanel>
        </Border>

        <!-- Format -->
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Style="{StaticResource H}" Uid="h_what"/>
            <Border Background="#0B0D24" CornerRadius="12" Padding="4" Margin="0,0,0,12">
              <UniformGrid Columns="2">
                <RadioButton x:Name="RbVideo" Style="{StaticResource Segment}" GroupName="mode">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Style="{StaticResource Icon}" Text="&#xE714;" FontSize="15" Margin="0,0,10,0"/>
                    <TextBlock Uid="video" FontSize="14" FontWeight="SemiBold"/>
                  </StackPanel>
                </RadioButton>
                <RadioButton x:Name="RbAudio" Style="{StaticResource Segment}" GroupName="mode">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Style="{StaticResource Icon}" Text="&#xE8D6;" FontSize="15" Margin="0,0,10,0"/>
                    <TextBlock Uid="audio" FontSize="14" FontWeight="SemiBold"/>
                  </StackPanel>
                </RadioButton>
              </UniformGrid>
            </Border>
            <!-- labels sit beside their chips to keep the card short -->
            <Grid Grid.IsSharedSizeScope="True">
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto" SharedSizeGroup="fl"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <TextBlock Uid="format" Foreground="#C8CCE4" Margin="0,9,18,0" VerticalAlignment="Top"/>
                <StackPanel Grid.Column="1">
                  <WrapPanel x:Name="PnlVFmt"/>
                  <WrapPanel x:Name="PnlAFmt"/>
                  <TextBlock x:Name="FmtHint" Style="{StaticResource Sub}" Margin="2,0,0,10"/>
                </StackPanel>
              </Grid>
              <Grid x:Name="QualityBox" Grid.Row="1">
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto" SharedSizeGroup="fl"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <TextBlock Uid="quality" Foreground="#C8CCE4" Margin="0,9,18,0" VerticalAlignment="Top"/>
                <StackPanel Grid.Column="1">
                  <WrapPanel x:Name="PnlVQ"/>
                  <WrapPanel x:Name="PnlAQ"/>
                </StackPanel>
              </Grid>
            </Grid>
          </StackPanel>
        </Border>

        <!-- Action -->
        <Grid Margin="0,0,0,12">
          <Button x:Name="BtnGo" Style="{StaticResource Primary}">
            <StackPanel Orientation="Horizontal">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE896;" FontSize="16" Margin="0,0,10,0"/>
              <TextBlock x:Name="GoText" Uid="download"/>
            </StackPanel>
          </Button>
        </Grid>

        </StackPanel>
        <StackPanel x:Name="Col2" Grid.Row="1" Grid.Column="2">
        <!-- Playlist preview -->
        <Border x:Name="PlCard" Style="{StaticResource Card}" Visibility="Collapsed">
          <StackPanel>
            <DockPanel Margin="0,0,0,10">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="BtnPlReload" Style="{StaticResource Ghost}" Padding="10,5" Visibility="Collapsed">
                  <StackPanel Orientation="Horizontal"><TextBlock Style="{StaticResource Icon}" Text="&#xE72C;" FontSize="11" Margin="0,0,6,0" VerticalAlignment="Center"/><TextBlock Uid="pl_reread"/></StackPanel>
                </Button>
                <Button x:Name="BtnPlAll" Style="{StaticResource Ghost}" Padding="10,5"><TextBlock Uid="pl_all"/></Button>
                <Button x:Name="BtnPlNone" Style="{StaticResource Ghost}" Padding="10,5"><TextBlock Uid="pl_none"/></Button>
              </StackPanel>
              <StackPanel>
                <TextBlock x:Name="PlTitle" FontWeight="SemiBold" FontSize="14" TextTrimming="CharacterEllipsis"/>
                <TextBlock x:Name="PlInfo" Style="{StaticResource Sub}" Margin="0,2,0,0"/>
              </StackPanel>
            </DockPanel>
            <Button x:Name="BtnPlRead" Style="{StaticResource Primary}" Height="42" MinWidth="170" HorizontalAlignment="Left" Margin="0,2,0,4" Visibility="Collapsed">
              <StackPanel Orientation="Horizontal" Margin="22,0">
                <TextBlock Style="{StaticResource Icon}" Text="&#xE8FD;" FontSize="14" Margin="0,0,10,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="PlReadText" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
            <Grid x:Name="PlSearchBox" Margin="0,0,0,8" Visibility="Collapsed">
              <TextBox x:Name="PlSearch" Style="{StaticResource Input}" Padding="34,7,10,7" FontSize="13"/>
              <TextBlock Style="{StaticResource Icon}" Text="&#xE721;" FontSize="12" Foreground="#5C6290" Margin="13,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
              <TextBlock x:Name="PlSearchHint" Uid="pl_search" Foreground="#5C6290" FontSize="13" Margin="37,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
            </Grid>
            <WrapPanel x:Name="PnlPlFilter" Margin="0,0,0,2" Visibility="Collapsed"/>
            <ListBox x:Name="PlList" Height="230" Background="Transparent" BorderThickness="0"
                     ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling">
              <ListBox.ItemContainerStyle>
                <Style TargetType="ListBoxItem">
                  <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
                  <Setter Property="Cursor" Value="Hand"/>
                  <Setter Property="Template">
                    <Setter.Value>
                      <ControlTemplate TargetType="ListBoxItem">
                        <Border x:Name="b" Background="Transparent" CornerRadius="8" Padding="8,6"><ContentPresenter/></Border>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#181C3A"/></Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Setter.Value>
                  </Setter>
                </Style>
              </ListBox.ItemContainerStyle>
              <ListBox.ItemTemplate>
                <DataTemplate>
                  <DockPanel>
                    <CheckBox DockPanel.Dock="Left" Style="{StaticResource Tick}" IsChecked="{Binding Selected, Mode=TwoWay}" VerticalAlignment="Center" Margin="0,0,12,0"/>
                    <TextBlock DockPanel.Dock="Left" Text="{Binding Num}" Foreground="#5C6290" Width="30" VerticalAlignment="Center" FontSize="12"/>
                    <TextBlock DockPanel.Dock="Right" Text="{Binding Duration}" Foreground="#8E94B8" FontSize="12" VerticalAlignment="Center" Margin="10,0,4,0"/>
                    <Border x:Name="have" DockPanel.Dock="Right" Background="#16304A" CornerRadius="6" Padding="7,2" Margin="8,0,0,0" VerticalAlignment="Center" Visibility="Collapsed">
                      <StackPanel Orientation="Horizontal"><TextBlock Style="{StaticResource Icon}" Text="&#xE73E;" FontSize="9" Foreground="#2FBF71" Margin="0,0,5,0" VerticalAlignment="Center"/><TextBlock Text="{DynamicResource tipHave}" Foreground="#8EC9A8" FontSize="11"/></StackPanel>
                    </Border>
                    <StackPanel x:Name="rowText">
                      <TextBlock Text="{Binding Title}" TextTrimming="CharacterEllipsis" Foreground="#E8EAED"/>
                      <TextBlock Text="{Binding Channel}" Foreground="#8E94B8" FontSize="11" TextTrimming="CharacterEllipsis"/>
                    </StackPanel>
                  </DockPanel>
                  <DataTemplate.Triggers>
                    <DataTrigger Binding="{Binding Selected}" Value="False"><Setter TargetName="rowText" Property="Opacity" Value="0.4"/></DataTrigger>
                    <DataTrigger Binding="{Binding Have}" Value="True"><Setter TargetName="have" Property="Visibility" Value="Visible"/></DataTrigger>
                  </DataTemplate.Triggers>
                </DataTemplate>
              </ListBox.ItemTemplate>
            </ListBox>
          </StackPanel>
        </Border>

        <!-- Shown until a playlist is pasted -->
        <Border x:Name="PlHint" Background="Transparent" BorderBrush="#262B55">
          <Border.Style>
            <Style TargetType="Border" BasedOn="{StaticResource Card}">
              <Style.Triggers>
                <DataTrigger Binding="{Binding Visibility, ElementName=PlCard}" Value="Visible"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger>
              </Style.Triggers>
            </Style>
          </Border.Style>
          <DockPanel>
            <Border DockPanel.Dock="Left" Width="40" Height="40" CornerRadius="12" Background="#14204A" Margin="0,0,14,0" VerticalAlignment="Top">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE90B;" FontSize="16" Foreground="#00A8FF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <StackPanel>
              <TextBlock Style="{StaticResource H}" Uid="pl_hint_h" Margin="0,2,0,4"/>
              <TextBlock Uid="pl_hint" Style="{StaticResource Sub}" TextWrapping="Wrap"/>
            </StackPanel>
          </DockPanel>
        </Border>
        </StackPanel>
      </Grid>
    </ScrollViewer>

    <!-- Page: Queue -->
    <Grid x:Name="PageQueue" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Margin="16,4,20,16">
        <Border x:Name="ProgCard" Style="{StaticResource Card}" Visibility="Collapsed" Margin="0">
          <Grid>
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
            <Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="24"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions>
            <StackPanel Grid.ColumnSpan="3" Margin="0,0,0,14">
            <DockPanel Margin="0,0,0,10">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                <Button x:Name="BtnStop" Style="{StaticResource Ghost}" Padding="10,5" Visibility="Collapsed">
                  <StackPanel Orientation="Horizontal"><TextBlock Style="{StaticResource Icon}" Text="&#xE71A;" FontSize="11" Margin="0,0,6,0"/><TextBlock Uid="stop"/></StackPanel>
                </Button>
                <Button x:Name="BtnResume" Style="{StaticResource Ghost}" Padding="10,5" Visibility="Collapsed">
                  <StackPanel Orientation="Horizontal"><TextBlock Style="{StaticResource Icon}" Text="&#xE768;" FontSize="11" Margin="0,0,6,0"/><TextBlock Uid="resume"/></StackPanel>
                </Button>
                <Button x:Name="BtnClearDone" Style="{StaticResource Ghost}" Padding="10,5"><TextBlock Uid="q_clear"/></Button>
              </StackPanel>
              <TextBlock Style="{StaticResource H}" Uid="h_queue" Margin="0" VerticalAlignment="Center"/>
            </DockPanel>
            <DockPanel Margin="0,0,0,4">
              <TextBlock x:Name="LblCount" DockPanel.Dock="Right" Foreground="#8E94B8" FontSize="12" VerticalAlignment="Center"/>
              <TextBlock x:Name="LblTitle" FontSize="14" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
            </DockPanel>
            <TextBlock x:Name="LblStatus" Style="{StaticResource Sub}" Margin="0,0,0,10"/>
            <ProgressBar x:Name="Prog" Style="{StaticResource Bar}" Foreground="#085FE5" Minimum="0" Maximum="100"/>
            </StackPanel>
            <DockPanel Grid.Row="1">
            <TextBox x:Name="TxtLog" DockPanel.Dock="Bottom" Visibility="Collapsed" Margin="0,8,0,0" Height="160" IsReadOnly="True" TextWrapping="NoWrap"
                     HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Auto"
                     Background="#0B0D24" Foreground="#AAB0D0" BorderBrush="#262B55" FontFamily="Consolas" FontSize="11" Padding="8">
              <TextBox.Resources>
                <!-- the corner between the two scroll bars is painted with the system control colour: make it dark -->
                <SolidColorBrush x:Key="{x:Static SystemColors.ControlBrushKey}" Color="#0B0D24"/>
              </TextBox.Resources>
            </TextBox>
            <ToggleButton x:Name="TglLog" DockPanel.Dock="Bottom" Style="{StaticResource Link}" Margin="0,8,0,0" HorizontalAlignment="Left">
              <TextBlock x:Name="LogToggleText" FontSize="12"/>
            </ToggleButton>
            <ScrollViewer x:Name="QScroll" VerticalScrollBarVisibility="Auto">
              <ItemsControl x:Name="QList">
                <ItemsControl.ItemTemplate>
                  <DataTemplate>
                    <Border x:Name="row" CornerRadius="8" Padding="10,6" Margin="0,0,4,4" Background="#0F1230" BorderThickness="1" BorderBrush="Transparent" Cursor="Hand">
                      <DockPanel>
                        <Button x:Name="rm" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="7,5" Tag="{Binding}" VerticalAlignment="Center">
                          <TextBlock Style="{StaticResource Icon}" Text="&#xE711;" FontSize="9"/>
                        </Button>
                        <TextBlock x:Name="ico" DockPanel.Dock="Left" Style="{StaticResource Icon}" Text="&#xE823;" Foreground="#8E94B8" FontSize="13" Margin="0,0,10,0"/>
                        <StackPanel VerticalAlignment="Center">
                          <TextBlock Text="{Binding Title}" TextTrimming="CharacterEllipsis" Foreground="#E8EAED"/>
                          <TextBlock Text="{Binding Detail}" Foreground="#8E94B8" FontSize="11" TextTrimming="CharacterEllipsis"/>
                        </StackPanel>
                      </DockPanel>
                    </Border>
                    <DataTemplate.Triggers>
                      <DataTrigger Binding="{Binding State}" Value="active">
                        <Setter TargetName="ico" Property="Text" Value="&#xE896;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#00A8FF"/>
                        <Setter TargetName="row" Property="Background" Value="#14204A"/>
                        <Setter TargetName="rm" Property="Visibility" Value="Hidden"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="done">
                        <Setter TargetName="ico" Property="Text" Value="&#xE73E;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#2FBF71"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding Picked}" Value="True">
                        <Setter TargetName="row" Property="BorderBrush" Value="#085FE5"/>
                        <Setter TargetName="row" Property="Background" Value="#16204D"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="failed">
                        <Setter TargetName="ico" Property="Text" Value="&#xE783;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#F5B971"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="stopped">
                        <Setter TargetName="ico" Property="Text" Value="&#xE769;"/>
                      </DataTrigger>
                    </DataTemplate.Triggers>
                  </DataTemplate>
                </ItemsControl.ItemTemplate>
              </ItemsControl>
            </ScrollViewer>
            </DockPanel>
            <!-- Files of the current job, one row each -->
            <DockPanel x:Name="FilesBox" Grid.Row="1" Grid.Column="2" Visibility="Collapsed">
              <DockPanel DockPanel.Dock="Top" Margin="0,0,0,8">
                <TextBlock x:Name="FilesSum" DockPanel.Dock="Right" Foreground="#8E94B8" FontSize="12" VerticalAlignment="Center"/>
                <Button x:Name="BtnRetryAll" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="10,4" Margin="0,0,12,0" Visibility="Collapsed">
                  <StackPanel Orientation="Horizontal"><TextBlock Style="{StaticResource Icon}" Text="&#xE72C;" FontSize="11" Foreground="#F5B971" Margin="0,0,6,0" VerticalAlignment="Center"/><TextBlock x:Name="RetryAllText" Foreground="#F5B971" FontSize="12"/></StackPanel>
                </Button>
                <TextBlock Style="{StaticResource H}" Uid="h_files" Margin="0" VerticalAlignment="Center"/>
              </DockPanel>
              <Grid DockPanel.Dock="Top" Margin="0,0,0,8">
                <TextBox x:Name="FSearch" Style="{StaticResource Input}" Padding="34,7,10,7" FontSize="13"/>
                <TextBlock Style="{StaticResource Icon}" Text="&#xE721;" FontSize="12" Foreground="#5C6290" Margin="13,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                <TextBlock x:Name="FSearchHint" Uid="search_files" Foreground="#5C6290" FontSize="13" Margin="37,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
              </Grid>
              <WrapPanel x:Name="PnlFFilter" DockPanel.Dock="Top" Margin="0,0,0,2" Visibility="Collapsed"/>
              <TextBlock x:Name="FEmpty" DockPanel.Dock="Top" Uid="flt_none" Style="{StaticResource Sub}" Margin="2,6,0,0" Visibility="Collapsed"/>
              <ListBox x:Name="FList" Background="Transparent" BorderThickness="0"
                       ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling">
                <ListBox.ItemContainerStyle>
                  <Style TargetType="ListBoxItem">
                    <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
                    <Setter Property="Template">
                      <Setter.Value>
                        <ControlTemplate TargetType="ListBoxItem">
                          <Border x:Name="sel" CornerRadius="8" BorderThickness="1" BorderBrush="Transparent" Margin="0,0,4,0"><ContentPresenter/></Border>
                          <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="sel" Property="Background" Value="#151936"/></Trigger>
                            <Trigger Property="IsSelected" Value="True">
                              <Setter TargetName="sel" Property="Background" Value="#16204D"/>
                              <Setter TargetName="sel" Property="BorderBrush" Value="#085FE5"/>
                            </Trigger>
                          </ControlTemplate.Triggers>
                        </ControlTemplate>
                      </Setter.Value>
                    </Setter>
                  </Style>
                </ListBox.ItemContainerStyle>
                <ListBox.ItemTemplate>
                  <DataTemplate>
                    <Border x:Name="row" CornerRadius="8" Padding="10,6" Margin="0,0,4,3" Background="Transparent">
                      <StackPanel>
                        <DockPanel>
                          <TextBlock x:Name="ico" DockPanel.Dock="Left" Style="{StaticResource Icon}" Text="&#xE823;" Foreground="#5C6290" FontSize="12" Margin="0,0,10,0" VerticalAlignment="Center"/>
                          <TextBlock DockPanel.Dock="Left" Text="{Binding Num}" Foreground="#5C6290" FontSize="11" Width="30" VerticalAlignment="Center"/>
                          <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" Margin="6,0,0,0">
                            <Button x:Name="fretry" Style="{StaticResource Ghost}" Padding="6,4" Tag="{Binding}" Visibility="Collapsed" ToolTip="{DynamicResource tipRetry}"><TextBlock Style="{StaticResource Icon}" Text="&#xE72C;" FontSize="11" Foreground="#F5B971"/></Button>
                            <Button x:Name="fgo" Style="{StaticResource Ghost}" Padding="6,4" Tag="{Binding}" Visibility="Collapsed" ToolTip="{DynamicResource tipStart}"><TextBlock Style="{StaticResource Icon}" Text="&#xE945;" FontSize="11" Foreground="#00A8FF"/></Button>
                            <Button x:Name="fplay" Style="{StaticResource Ghost}" Padding="6,4" Tag="{Binding}" Visibility="Collapsed"><TextBlock Style="{StaticResource Icon}" Text="&#xE768;" FontSize="10"/></Button>
                            <Button x:Name="fdir" Style="{StaticResource Ghost}" Padding="6,4" Tag="{Binding}" Visibility="Collapsed"><TextBlock Style="{StaticResource Icon}" Text="&#xED25;" FontSize="11"/></Button>
                            <Button x:Name="fdel" Style="{StaticResource Ghost}" Padding="6,4" Tag="{Binding}" Visibility="Collapsed"><TextBlock Style="{StaticResource Icon}" Text="&#xE74D;" FontSize="11"/></Button>
                            <Button x:Name="frm" Style="{StaticResource Ghost}" Padding="6,4" Tag="{Binding}"><TextBlock Style="{StaticResource Icon}" Text="&#xE711;" FontSize="9"/></Button>
                          </StackPanel>
                          <TextBlock x:Name="info" DockPanel.Dock="Right" Text="{Binding Info}" Foreground="#8E94B8" FontSize="11" Margin="10,0,0,0" VerticalAlignment="Center"/>
                          <TextBlock x:Name="ttl" Text="{Binding Title}" Foreground="#8E94B8" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                        </DockPanel>
                        <ProgressBar x:Name="bar" Style="{StaticResource Bar}" Height="3" Margin="40,6,0,0" Minimum="0" Maximum="100" Value="{Binding Pct, Mode=OneWay}" Foreground="#00A8FF" Visibility="Collapsed"/>
                      </StackPanel>
                    </Border>
                    <DataTemplate.Triggers>
                      <DataTrigger Binding="{Binding State}" Value="waiting">
                        <Setter TargetName="fgo" Property="Visibility" Value="Visible"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="failed">
                        <Setter TargetName="fretry" Property="Visibility" Value="Visible"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="active">
                        <Setter TargetName="row" Property="Background" Value="#14204A"/>
                        <Setter TargetName="ico" Property="Text" Value="&#xE896;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#00A8FF"/>
                        <Setter TargetName="ttl" Property="Foreground" Value="#E8EAED"/>
                        <Setter TargetName="info" Property="Foreground" Value="#00A8FF"/>
                        <Setter TargetName="bar" Property="Visibility" Value="Visible"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="done">
                        <Setter TargetName="ico" Property="Text" Value="&#xE73E;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#2FBF71"/>
                        <Setter TargetName="ttl" Property="Foreground" Value="#E8EAED"/>
                        <Setter TargetName="frm" Property="Visibility" Value="Collapsed"/>
                        <Setter TargetName="row" Property="Cursor" Value="Hand"/>
                        <Setter TargetName="fplay" Property="Visibility" Value="Visible"/>
                        <Setter TargetName="fdir" Property="Visibility" Value="Visible"/>
                        <Setter TargetName="fdel" Property="Visibility" Value="Visible"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="skipped">
                        <Setter TargetName="ico" Property="Text" Value="&#xE72A;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#8E94B8"/>
                        <Setter TargetName="frm" Property="Visibility" Value="Collapsed"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="deleted">
                        <Setter TargetName="ico" Property="Text" Value="&#xE74D;"/>
                        <Setter TargetName="ttl" Property="TextDecorations" Value="Strikethrough"/>
                        <Setter TargetName="row" Property="Opacity" Value="0.5"/>
                        <Setter TargetName="frm" Property="Visibility" Value="Collapsed"/>
                      </DataTrigger>
                      <DataTrigger Binding="{Binding State}" Value="failed">
                        <Setter TargetName="ico" Property="Text" Value="&#xE783;"/>
                        <Setter TargetName="ico" Property="Foreground" Value="#F5B971"/>
                        <Setter TargetName="info" Property="Foreground" Value="#F5B971"/>
                      </DataTrigger>
                    </DataTemplate.Triggers>
                  </DataTemplate>
                </ListBox.ItemTemplate>
              </ListBox>
            </DockPanel>
          </Grid>
        </Border>
        <!-- Empty queue: explains that links can be added while something downloads -->
        <Border x:Name="QEmpty" Style="{StaticResource Card}" Background="Transparent" BorderBrush="#262B55" VerticalAlignment="Top">
          <DockPanel>
            <Border DockPanel.Dock="Left" Width="40" Height="40" CornerRadius="12" Background="#14204A" Margin="0,0,14,0" VerticalAlignment="Top">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE8FD;" FontSize="16" Foreground="#00A8FF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <StackPanel>
              <TextBlock Style="{StaticResource H}" Uid="h_queue" Margin="0,2,0,4"/>
              <TextBlock Uid="q_empty" Style="{StaticResource Sub}" TextWrapping="Wrap"/>
            </StackPanel>
          </DockPanel>
        </Border>
    </Grid>

    <!-- Page: Downloaded files -->
    <Border x:Name="PageLib" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Style="{StaticResource Card}" Margin="16,4,20,16">
        <DockPanel>
          <DockPanel DockPanel.Dock="Top" Margin="0,0,0,12">
            <Button x:Name="BtnLibRefresh" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="10,8" Margin="0,0,4,0" Uid="lib_refresh">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE72C;" FontSize="12"/>
            </Button>
            <StackPanel VerticalAlignment="Center">
              <TextBlock Style="{StaticResource H}" Uid="h_lib" Margin="0,0,0,2"/>
              <TextBlock x:Name="LibSum" Style="{StaticResource Sub}"/>
            </StackPanel>
          </DockPanel>
          <Grid DockPanel.Dock="Top" Margin="0,0,0,10">
            <TextBox x:Name="LibSearch" Style="{StaticResource Input}" Padding="34,8,10,8" FontSize="13"/>
            <TextBlock Style="{StaticResource Icon}" Text="&#xE721;" FontSize="12" Foreground="#5C6290" Margin="13,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
            <TextBlock x:Name="LibSearchHint" Uid="search_lib" Foreground="#5C6290" FontSize="13" Margin="37,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
          </Grid>
          <WrapPanel x:Name="PnlLibType" DockPanel.Dock="Top" Margin="0,0,0,4" Visibility="Collapsed"/>
          <!-- One chip per playlist folder: filters the list; a picked folder can be deleted as a whole -->
          <ScrollViewer x:Name="LibFoldersBox" DockPanel.Dock="Top" MaxHeight="92" VerticalScrollBarVisibility="Auto" Margin="0,0,0,6" Visibility="Collapsed">
            <WrapPanel x:Name="PnlLibFolders"/>
          </ScrollViewer>
          <DockPanel x:Name="LibFolderBar" DockPanel.Dock="Top" Margin="2,0,0,10" Visibility="Collapsed">
            <Button x:Name="BtnLibDelFolder" DockPanel.Dock="Right" Style="{StaticResource Ghost}" Padding="10,6">
              <StackPanel Orientation="Horizontal">
                <TextBlock Style="{StaticResource Icon}" Text="&#xE74D;" FontSize="11" Foreground="#FF6B6B" Margin="0,0,8,0" VerticalAlignment="Center"/>
                <TextBlock Uid="lib_del_pl" Foreground="#FF6B6B" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
            <TextBlock x:Name="LibFolderInfo" Style="{StaticResource Sub}" VerticalAlignment="Center"/>
          </DockPanel>
          <TextBlock x:Name="LibEmpty" DockPanel.Dock="Top" Uid="lib_empty" Style="{StaticResource Sub}" Margin="2,10,0,0" Visibility="Collapsed"/>
          <ListBox x:Name="LibList" Background="Transparent" BorderThickness="0"
                   ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling">
            <ListBox.ItemContainerStyle>
              <Style TargetType="ListBoxItem">
                <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
                <Setter Property="Template">
                  <Setter.Value>
                    <ControlTemplate TargetType="ListBoxItem">
                      <Border x:Name="b" Background="Transparent" CornerRadius="8" Padding="10,6" Margin="0,0,4,2" BorderThickness="1" BorderBrush="Transparent"><ContentPresenter/></Border>
                      <ControlTemplate.Triggers>
                        <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#181C3A"/></Trigger>
                        <Trigger Property="IsSelected" Value="True">
                          <Setter TargetName="b" Property="Background" Value="#16204D"/>
                          <Setter TargetName="b" Property="BorderBrush" Value="#085FE5"/>
                        </Trigger>
                      </ControlTemplate.Triggers>
                    </ControlTemplate>
                  </Setter.Value>
                </Setter>
              </Style>
            </ListBox.ItemContainerStyle>
            <ListBox.ItemTemplate>
              <DataTemplate>
                <DockPanel x:Name="row" Cursor="Hand" Background="Transparent">
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" Margin="8,0,0,0" VerticalAlignment="Center">
                    <Button x:Name="lplay" Style="{StaticResource Ghost}" Padding="7,5" Tag="{Binding}"><TextBlock Style="{StaticResource Icon}" Text="&#xE768;" FontSize="10"/></Button>
                    <Button x:Name="ldir" Style="{StaticResource Ghost}" Padding="7,5" Tag="{Binding}"><TextBlock Style="{StaticResource Icon}" Text="&#xED25;" FontSize="11"/></Button>
                    <Button x:Name="ldel" Style="{StaticResource Ghost}" Padding="7,5" Tag="{Binding}"><TextBlock Style="{StaticResource Icon}" Text="&#xE74D;" FontSize="11"/></Button>
                  </StackPanel>
                  <TextBlock DockPanel.Dock="Left" x:Name="ico" Style="{StaticResource Icon}" Text="&#xE8D6;" Foreground="#00A8FF" FontSize="13" Margin="0,0,12,0" VerticalAlignment="Center"/>
                  <StackPanel VerticalAlignment="Center">
                    <TextBlock x:Name="ttl" Text="{Binding Title}" Foreground="#E8EAED" TextTrimming="CharacterEllipsis"/>
                    <TextBlock Text="{Binding Info}" Foreground="#8E94B8" FontSize="11" TextTrimming="CharacterEllipsis"/>
                  </StackPanel>
                </DockPanel>
                <DataTemplate.Triggers>
                  <DataTrigger Binding="{Binding Num}" Value="video"><Setter TargetName="ico" Property="Text" Value="&#xE714;"/></DataTrigger>
                  <DataTrigger Binding="{Binding State}" Value="deleted">
                    <Setter TargetName="row" Property="Opacity" Value="0.4"/>
                    <Setter TargetName="ttl" Property="TextDecorations" Value="Strikethrough"/>
                    <Setter TargetName="lplay" Property="Visibility" Value="Collapsed"/>
                    <Setter TargetName="ldir" Property="Visibility" Value="Collapsed"/>
                    <Setter TargetName="ldel" Property="Visibility" Value="Collapsed"/>
                  </DataTrigger>
                </DataTemplate.Triggers>
              </DataTemplate>
            </ListBox.ItemTemplate>
          </ListBox>
        </DockPanel>
    </Border>

    <!-- Page: Settings -->
    <ScrollViewer x:Name="PageSet" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
      <Grid Margin="16,4,20,16">
        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="16"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <StackPanel>
        <!-- Folder -->
        <Border Style="{StaticResource Card}">
          <DockPanel>
            <Button x:Name="BtnOpen" Style="{StaticResource Ghost}" DockPanel.Dock="Right" Padding="10,8" Margin="6,0,0,0" Uid="open">
              <TextBlock Style="{StaticResource Icon}" Text="&#xED25;" FontSize="15"/>
            </Button>
            <Button x:Name="BtnBrowse" Style="{StaticResource Secondary}" DockPanel.Dock="Right"><TextBlock Uid="change"/></Button>
            <StackPanel VerticalAlignment="Center">
              <TextBlock Style="{StaticResource H}" Uid="h_save" Margin="0,0,0,4"/>
              <TextBlock x:Name="LblFolder" TextTrimming="CharacterEllipsis"/>
            </StackPanel>
          </DockPanel>
        </Border>

        <!-- Options -->
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Style="{StaticResource H}" Uid="h_opts"/>
            <UniformGrid Columns="2">
              <CheckBox x:Name="ChkPl" Style="{StaticResource Switch}" Margin="0,0,28,10"><TextBlock Uid="o_pl"/></CheckBox>
              <CheckBox x:Name="ChkArch" Style="{StaticResource Switch}" Margin="0,0,0,10"><TextBlock Uid="o_arch"/></CheckBox>
              <CheckBox x:Name="ChkThumb" Style="{StaticResource Switch}" Margin="0,0,28,10"><TextBlock Uid="o_thumb"/></CheckBox>
              <CheckBox x:Name="ChkSubs" Style="{StaticResource Switch}" Margin="0,0,0,10"><TextBlock Uid="o_subs"/></CheckBox>
            </UniformGrid>
            <Grid Margin="0,4,0,-6">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
              <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
              <TextBlock x:Name="LblMax" Uid="o_max" Foreground="#C8CCE4" Margin="0,9,18,0" Cursor="Help" VerticalAlignment="Top" HorizontalAlignment="Left"/>
              <WrapPanel x:Name="PnlMax" Grid.Column="1" Margin="0,0,0,6"/>
              <TextBlock x:Name="LblLimit" Grid.Row="1" Uid="o_limit" Foreground="#C8CCE4" Margin="0,9,18,0" Cursor="Help" VerticalAlignment="Top" HorizontalAlignment="Left"/>
              <WrapPanel x:Name="PnlLimit" Grid.Row="1" Grid.Column="1" Margin="0,0,0,6"/>
              <TextBlock x:Name="LblSb" Grid.Row="2" Uid="o_sb" Foreground="#C8CCE4" Margin="0,9,18,0" Cursor="Help" VerticalAlignment="Top" HorizontalAlignment="Left"/>
              <WrapPanel x:Name="PnlSb" Grid.Row="2" Grid.Column="1" Margin="0,0,0,6"/>
              <TextBlock x:Name="LblPar" Grid.Row="3" Uid="o_par" Foreground="#C8CCE4" Margin="0,9,18,0" Cursor="Help" VerticalAlignment="Top" HorizontalAlignment="Left"/>
              <WrapPanel Grid.Row="3" Grid.Column="1">
                <WrapPanel x:Name="PnlPar"/>
                <TextBox x:Name="TxtPar" Style="{StaticResource Input}" Width="64" Padding="10,6" FontSize="13" MaxLength="2" VerticalAlignment="Center" HorizontalContentAlignment="Center" Margin="2,0,0,6"/>
              </WrapPanel>
              <TextBlock x:Name="ParWarn" Grid.Row="4" Grid.Column="1" Uid="par_warn" Foreground="#F5B971" FontSize="11" TextWrapping="Wrap" Margin="2,6,0,8" Visibility="Collapsed"/>
            </Grid>
          </StackPanel>
        </Border>

        <!-- File name: one pattern decides the whole name -->
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Style="{StaticResource H}" Uid="h_name"/>
            <TextBox x:Name="TxtNameTpl" Style="{StaticResource Input}" Padding="12,8" FontSize="14"/>
            <TextBlock Uid="n_fields" Foreground="#8E94B8" FontSize="11" Margin="2,10,0,4"/>
            <WrapPanel x:Name="PnlTokens"/>
            <TextBlock Uid="n_presets" Foreground="#8E94B8" FontSize="11" Margin="2,6,0,4"/>
            <WrapPanel x:Name="PnlNamePresets"/>
            <StackPanel x:Name="NameDupBox" Margin="0,6,0,0">
              <TextBlock Uid="n_dup" Foreground="#8E94B8" FontSize="11" Margin="2,0,0,6"/>
              <WrapPanel x:Name="PnlNameDup"/>
            </StackPanel>
            <UniformGrid Columns="2" Margin="0,10,0,0">
              <CheckBox x:Name="ChkNameFolder" Style="{StaticResource Switch}" Margin="0,0,28,10"><TextBlock Uid="n_folder"/></CheckBox>
            </UniformGrid>
            <StackPanel x:Name="NameFolderBox" Margin="0,0,0,10">
              <TextBlock Uid="n_folder_name" Foreground="#8E94B8" FontSize="11" Margin="2,0,0,4"/>
              <TextBox x:Name="TxtFolderTpl" Style="{StaticResource Input}" Padding="12,8" FontSize="14"/>
              <WrapPanel x:Name="PnlFolderTokens" Margin="0,6,0,0"/>
            </StackPanel>
            <Border Background="#0B0D24" BorderBrush="#262B55" BorderThickness="1" CornerRadius="10" Padding="14,11" Margin="0,4,0,0">
              <StackPanel>
                <TextBlock Uid="n_preview" Foreground="#8E94B8" FontSize="11" FontWeight="SemiBold" Margin="0,0,0,8"/>
                <TextBlock Uid="n_pv_list" Foreground="#5C6290" FontSize="11"/>
                <TextBlock x:Name="NamePvList" FontSize="13" TextWrapping="Wrap" Margin="0,1,0,8"/>
                <TextBlock Uid="n_pv_single" Foreground="#5C6290" FontSize="11"/>
                <TextBlock x:Name="NamePvSingle" FontSize="13" TextWrapping="Wrap" Margin="0,1,0,0"/>
                <StackPanel x:Name="NamePvDupBox" Margin="0,8,0,0">
                  <TextBlock Uid="n_pv_dup" Foreground="#5C6290" FontSize="11"/>
                  <TextBlock x:Name="NamePvDup" FontSize="13" TextWrapping="Wrap" Margin="0,1,0,0"/>
                </StackPanel>
              </StackPanel>
            </Border>
            <TextBlock x:Name="NameNote" Style="{StaticResource Sub}" TextWrapping="Wrap" Margin="2,8,0,0"/>
          </StackPanel>
        </Border>

        </StackPanel>
        <Border Grid.Column="2" Style="{StaticResource Card}" VerticalAlignment="Top">
          <StackPanel>
            <DockPanel Margin="0,0,0,14">
              <TextBlock Style="{StaticResource H}" Uid="h_account" Margin="0" VerticalAlignment="Center"/>
            </DockPanel>
            <Border Background="#0B0D24" CornerRadius="12" Padding="14,12" Margin="0,0,0,16">
              <DockPanel>
                <Button x:Name="BtnCheck" Style="{StaticResource Secondary}" DockPanel.Dock="Right" VerticalAlignment="Center">
                  <TextBlock x:Name="BtnCheckText" Uid="check"/>
                </Button>
                <Grid DockPanel.Dock="Left" Width="40" Height="40" Margin="0,0,14,0" VerticalAlignment="Center">
                  <Ellipse x:Name="AccAvatar" Fill="#232858"/>
                  <TextBlock x:Name="AccInitial" HorizontalAlignment="Center" VerticalAlignment="Center" FontSize="16" FontWeight="SemiBold"/>
                  <TextBlock x:Name="AccGuestIcon" Style="{StaticResource Icon}" Text="&#xE77B;" FontSize="16" HorizontalAlignment="Center" Foreground="#8E94B8"/>
                </Grid>
                <StackPanel VerticalAlignment="Center" Margin="0,0,10,0">
                  <TextBlock x:Name="AccName" FontSize="14" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                  <TextBlock x:Name="AccSub" Style="{StaticResource Sub}" Margin="0,2,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border x:Name="AccWarn" Background="#2A1E12" BorderBrush="#5C3B14" BorderThickness="1" CornerRadius="10" Padding="12,9" Margin="0,0,0,16" Visibility="Collapsed">
              <TextBlock Uid="acc_warn" Foreground="#F5B971" FontSize="12" TextWrapping="Wrap"/>
            </Border>

            <!-- Guided import for Chromium browsers (their cookie store can't be read directly on Windows) -->
            <Border x:Name="ImportBox" Background="#0E1A3A" BorderBrush="#1F3E8A" BorderThickness="1" CornerRadius="12" Padding="16,14" Margin="0,0,0,16" Visibility="Collapsed">
              <StackPanel>
                <ToggleButton x:Name="TglImp" Style="{StaticResource Link}" Foreground="#E8EAED">
                  <DockPanel>
                    <TextBlock x:Name="ImpArrow" DockPanel.Dock="Right" Text="▾" Foreground="#00A8FF" VerticalAlignment="Center"/>
                    <TextBlock Style="{StaticResource Icon}" Text="&#xE8B5;" Foreground="#00A8FF" Margin="0,0,10,0"/>
                    <TextBlock Uid="imp_title" FontWeight="SemiBold" FontSize="14"/>
                  </DockPanel>
                </ToggleButton>
                <StackPanel x:Name="ImpSteps" Visibility="Collapsed">
                <TextBlock Uid="imp_why" Style="{StaticResource Sub}" Margin="0,6,0,12"/>
                <DockPanel Margin="0,0,0,10">
                  <Border DockPanel.Dock="Left" Width="22" Height="22" CornerRadius="11" Background="#085FE5" Margin="0,0,10,0" VerticalAlignment="Top">
                    <TextBlock Text="1" FontSize="11" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel>
                    <TextBlock Uid="imp_s1" TextWrapping="Wrap" Margin="0,2,0,6"/>
                    <Button x:Name="BtnImpExt" Style="{StaticResource Secondary}" HorizontalAlignment="Left"><TextBlock Uid="imp_s1_btn"/></Button>
                  </StackPanel>
                </DockPanel>
                <DockPanel Margin="0,0,0,10">
                  <Border DockPanel.Dock="Left" Width="22" Height="22" CornerRadius="11" Background="#085FE5" Margin="0,0,10,0" VerticalAlignment="Top">
                    <TextBlock Text="2" FontSize="11" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel>
                    <TextBlock Uid="imp_s2" TextWrapping="Wrap" Margin="0,2,0,6"/>
                    <Button x:Name="BtnImpYt" Style="{StaticResource Secondary}" HorizontalAlignment="Left"><TextBlock Uid="imp_s2_btn"/></Button>
                  </StackPanel>
                </DockPanel>
                <DockPanel>
                  <Border DockPanel.Dock="Left" Width="22" Height="22" CornerRadius="11" Background="#085FE5" Margin="0,0,10,0" VerticalAlignment="Top">
                    <TextBlock Text="3" FontSize="11" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel>
                    <TextBlock Uid="imp_s3" TextWrapping="Wrap" Margin="0,2,0,6"/>
                    <StackPanel Orientation="Horizontal">
                      <TextBlock x:Name="ImpStatus" Foreground="#00A8FF" VerticalAlignment="Center" Margin="0,0,12,0"/>
                      <Button x:Name="BtnImpManual" Style="{StaticResource Ghost}" Padding="10,6"><TextBlock Uid="imp_manual"/></Button>
                    </StackPanel>
                  </StackPanel>
                </DockPanel>
                </StackPanel>
              </StackPanel>
            </Border>

            <!-- Sign-in window: a real Google sign-in page in a separate Edge/Chrome profile; the cookies are read when it's done -->
            <Border x:Name="SignInBox" Background="#0E1A3A" BorderBrush="#1F3E8A" BorderThickness="1" CornerRadius="12" Padding="16,14" Margin="0,0,0,16">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnSignIn" Style="{StaticResource Primary}" DockPanel.Dock="Right" VerticalAlignment="Center" Height="40" MinWidth="120" FontSize="13" Margin="16,0,0,0">
                    <TextBlock x:Name="BtnSignInText" Uid="si_btn" Margin="20,0"/>
                  </Button>
                  <TextBlock Style="{StaticResource Icon}" Text="&#xE77B;" Foreground="#00A8FF" FontSize="18" Margin="0,0,12,0" VerticalAlignment="Center"/>
                  <StackPanel VerticalAlignment="Center">
                    <TextBlock Uid="si_title" FontWeight="SemiBold" FontSize="14"/>
                    <TextBlock Uid="si_desc" Style="{StaticResource Sub}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel x:Name="SignInRow" Margin="30,10,0,0" Visibility="Collapsed">
                  <Button x:Name="BtnSignOut" Style="{StaticResource Ghost}" DockPanel.Dock="Right" Padding="10,5" Visibility="Collapsed"><TextBlock Uid="si_out"/></Button>
                  <TextBlock x:Name="SignInStatus" Foreground="#00A8FF" TextWrapping="Wrap" VerticalAlignment="Center"/>
                </DockPanel>
              </StackPanel>
            </Border>

            <TextBlock Uid="source" Foreground="#C8CCE4" Margin="0,0,0,8"/>
            <WrapPanel x:Name="PnlCook"/>
            <TextBlock x:Name="CookHint" Style="{StaticResource Sub}" Margin="2,0,0,14"/>

            <TextBlock Style="{StaticResource H}" Uid="h_protect"/>
            <WrapPanel x:Name="PnlProt"/>
            <TextBlock x:Name="ProtDesc" Style="{StaticResource Sub}" Foreground="#C8CCE4" Margin="2,0,0,4"/>
            <TextBlock x:Name="ProtEst" Style="{StaticResource Sub}" Margin="2,0,0,0"/>
          </StackPanel>
        </Border>
      </Grid>
    </ScrollViewer>

    <!-- Dims the whole window while a dialog is open -->
    <Border x:Name="DimShade" Grid.RowSpan="2" Grid.ColumnSpan="2" Background="#B0050614" Visibility="Collapsed" Panel.ZIndex="10"/>
  </Grid>
</Window>
'@

$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
$xaml.SelectNodes("//*[@*[local-name()='Name']]") | ForEach-Object {
    $n = ($_.Attributes | Where-Object { $_.LocalName -eq "Name" } | Select-Object -First 1).Value
    $ui[$n] = $win.FindName($n)
}
$ChipStyle = $win.FindResource("Chip")
$FChipStyle = $win.FindResource("FChip")

# ---------- Filter chips above a list: one per group with its count; empty groups hide ----------
# $defs: list of @(key, label key, count). "all" always shows, the picked group shows even when empty.
# Returns how many chips show.
$script:chipQuiet = $false
$script:fSel = "all"; $script:plSel = "all"; $script:libType = "all"
function Set-FilterChips($panel, $defs, [string]$sel, $onPick) {
    if ($panel.Children.Count -ne $defs.Count) {
        $panel.Children.Clear()
        foreach ($d in $defs) {
            $rb = New-Object Windows.Controls.RadioButton
            $rb.Style = $FChipStyle; $rb.GroupName = $panel.Name; $rb.Tag = $d[0]
            $rb.Add_Checked($onPick)
            [void]$panel.Children.Add($rb)
        }
    }
    $shown = 0; $i = 0
    foreach ($d in $defs) {
        $rb = $panel.Children[$i]; $i++
        $text = "{0}  {1}" -f (T $d[1]), $d[2]
        if ([string]$rb.Content -ne $text) { $rb.Content = $text }
        $vis = ($d[0] -eq "all" -or $d[2] -gt 0 -or $d[0] -eq $sel)
        $rb.Visibility = $(if ($vis) { "Visible" } else { "Collapsed" })
        if ($vis) { $shown++ }
        if ($d[0] -eq $sel -and -not $rb.IsChecked) { $script:chipQuiet = $true; $rb.IsChecked = $true; $script:chipQuiet = $false }
    }
    return $shown
}
$onFPick   = { param($s) if (-not $script:chipQuiet) { $script:fSel = [string]$s.Tag; Update-FilesFilter } }
$onPlPick  = { param($s) if (-not $script:chipQuiet) { $script:plSel = [string]$s.Tag; $script:plView.Refresh() } }
$onLibPick = { param($s) if (-not $script:chipQuiet) { $script:libType = [string]$s.Tag; Update-LibraryFilter } }
$win.Icon = $win.FindResource("Logo")

# 16:9 window that always fits inside the work area (taskbar excluded, DPI-aware)
$wa = [Windows.SystemParameters]::WorkArea
$w = [math]::Min(1280, $wa.Width * 0.9)
$h = $w * 9 / 16
if ($h -gt $wa.Height * 0.92) { $h = $wa.Height * 0.92; $w = $h * 16 / 9 }
$win.MinWidth = [math]::Min($win.MinWidth, $w); $win.MinHeight = [math]::Min($win.MinHeight, $h)
$win.MaxWidth = $wa.Width; $win.MaxHeight = $wa.Height   # never larger than the screen, even when resizing
$win.Width = $w; $win.Height = $h
$win.Left = $wa.Left + ($wa.Width - $w) / 2
$win.Top  = $wa.Top + ($wa.Height - $h) / 2
$bc = New-Object Windows.Media.BrushConverter
$Accent = $bc.ConvertFrom("#085FE5"); $Red = $bc.ConvertFrom("#FF5A6A"); $Green = $bc.ConvertFrom("#2FBF71"); $Amber = $bc.ConvertFrom("#F5B971"); $Gray = $bc.ConvertFrom("#5C6290")

# ---------- Settings ----------
$cfg = @{
    Lang = "en"; Folder = (Join-Path $env:USERPROFILE "Downloads\YT Downloader 2027")
    Mode = "video"; VideoFmt = "mp4"; VideoQ = "1080"; AudioFmt = "mp3"; AudioQ = "0"
    Cookies = ""; CookieFile = ""; Protection = "safe"; MaxDl = ""; Limit = ""
    Playlist = $false; Subs = $false; Thumb = $true; Archive = $true
    NameTpl = ""; NameFolder = $true; NameDup = "num"; FolderTpl = ""; Sb = ""; Parallel = "1"
}
if (Test-Path $Settings) {
    try { (Get-Content $Settings -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value } } catch {}
}
$script:lang = $cfg.Lang
$script:cookieFile = $cfg.CookieFile

# ---------- Chips ----------
# Item format: "value|label" where label is either literal text or "@key" for a translated label
function Add-Chips($panel, $items, $selected, $onChange) {
    foreach ($it in $items) {
        $parts = $it -split "\|", 2
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $ChipStyle; $rb.Tag = $parts[0]; $rb.GroupName = $panel.Name
        if ($parts[1].StartsWith("@")) { $rb.Uid = $parts[1].Substring(1) } else { $rb.Content = $parts[1] }
        if ($parts[0] -eq [string]$selected) { $rb.IsChecked = $true }
        if ($onChange) { $rb.Add_Checked($onChange) }
        [void]$panel.Children.Add($rb)
    }
    if (-not ($panel.Children | Where-Object { $_.IsChecked })) { $panel.Children[0].IsChecked = $true }
}
function Get-Chip($panel) { [string](($panel.Children | Where-Object { $_.IsChecked } | Select-Object -First 1).Tag) }
function Set-Chip($panel, $value) { $panel.Children | Where-Object { [string]$_.Tag -eq $value } | ForEach-Object { $_.IsChecked = $true } }

# ---------- Translation of the whole window ----------
function Apply-Lang {
    $walk = {
        param($el)
        if ($el -is [Windows.UIElement] -and $el.Uid) {
            $k = $el.Uid
            if ($el -is [Windows.Controls.TextBlock]) { $el.Text = T $k }
            elseif ($el -is [Windows.Controls.RadioButton]) { $el.Content = T $k }
            elseif ($el -is [Windows.Controls.Button]) { $el.ToolTip = T ($k + "_tip") }
        }
        foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($el)) { if ($c -is [Windows.DependencyObject]) { & $walk $c } }
    }
    & $walk $win
    # Option descriptions live in hover tooltips to keep the card compact
    $ui.ChkPl.ToolTip = T "o_pl_d"; $ui.ChkArch.ToolTip = T "o_arch_d"; $ui.ChkThumb.ToolTip = T "o_thumb_d"; $ui.ChkSubs.ToolTip = T "o_subs_d"
    $ui.LblMax.ToolTip = T "o_max_d"; $ui.LblLimit.ToolTip = T "o_limit_d"; $ui.LblSb.ToolTip = T "o_sb_d"; $ui.LblPar.ToolTip = T "o_par_d"; $ui.TxtPar.ToolTip = T "par_tip"
    $ui.FList.Resources["tipStart"] = T "f_start"; $ui.FList.Resources["tipRetry"] = T "f_retry"; $ui.PlList.Resources["tipHave"] = T "pl_tag"
    $ui.LogToggleText.Text = $(if ($ui.TxtLog.Visibility -eq "Visible") { T "hide_log" } else { T "show_log" })
    if (Get-Command Update-ReportLink -ErrorAction SilentlyContinue) { Update-ReportLink; $ui.BtnReport.ToolTip = T "report_tip" }
    if (Get-Command Update-FileChips -ErrorAction SilentlyContinue) { Update-FileChips; Update-LibTypeChips }
    Update-Ui; Update-Protection; Update-CookieHint; Render-Account; Update-PlInfo
}

# ---------- Format / quality ----------
function Update-Ui {
    $v = [bool]$ui.RbVideo.IsChecked
    $vis = { param($b) if ($b) { "Visible" } else { "Collapsed" } }
    $ui.PnlVFmt.Visibility = & $vis $v; $ui.PnlVQ.Visibility = & $vis $v
    $ui.PnlAFmt.Visibility = & $vis (-not $v); $ui.PnlAQ.Visibility = & $vis (-not $v)
    if ($v) { $f = Get-Chip $ui.PnlVFmt; $ui.QualityBox.Visibility = "Visible" }
    else    { $f = Get-Chip $ui.PnlAFmt; $ui.QualityBox.Visibility = & $vis ($f -in @("mp3", "m4a", "opus")) }
    $ui.FmtHint.Text = (T "h_fmt")[$f]
    $ui.ChkSubs.IsEnabled = $v
    Update-NameUi
}

# ---------- File name ----------
# The whole name is one pattern with {field} tokens; they become yt-dlp template fields when the arguments are built
# {title} is the name exactly as YouTube shows it, which usually already reads "Artist - Song"
$DefaultNameTpl = "{title}"
$NamePresetOrder = "t", "ti", "at", "ct", "dat"
$NamePresets = @{ t = "{title}"; ti = "{index} - {title}"; at = "{artist} - {title}"; ct = "{channel} - {title}"; dat = "{date} {title}" }
$NameTokens = "title", "artist", "channel", "album", "date", "index", "id"
# A token plus the separator right after it ("{index} - "), so an empty field takes its separator with it
$NameTokenRx = '\{(\w+)\}([\s\-_.]*)'

function Get-NamePattern { $c = $ui.TxtNameTpl.Text; if ($c -and $c.Trim()) { $c.Trim() } else { $DefaultNameTpl } }
# Characters Windows doesn't allow in a file name are dropped, so the pattern can't create folders
function Clear-NameText([string]$s) { ($s -replace '[\\/:*?"<>|]', '').Trim() }

function Convert-NamePattern([string]$pattern, [bool]$audio, [bool]$inList) {
    $s = (Clear-NameText $pattern).Replace("%", "%%")
    $s = [regex]::Replace($s, $NameTokenRx, {
        param($m)
        $sep = $m.Groups[2].Value
        switch ($m.Groups[1].Value.ToLower()) {
            "index"   { if ($inList) { "%(playlist_index&{:02d}" + $sep + "|)s" } else { "" } }
            "album"   { "%(album&{}" + $sep + "|)s" }
            "title"   { "%(title)s" + $sep }
            "artist"  { "%(artist,creator,uploader)s" + $sep }
            "channel" { "%(channel,uploader)s" + $sep }
            "date"    { "%(upload_date>%Y-%m-%d|)s" + $sep }
            "id"      { "%(id)s" + $sep }
            default   { $sep }
        }
    })
    if (-not $s.Trim()) { $s = Convert-NamePattern $DefaultNameTpl $audio $inList }
    $s.Trim()
}

# Playlist folder: every field has a fallback, because an empty folder name would point yt-dlp at the drive root
$DefaultFolderTpl = "{playlist}"
$FolderTokens = "playlist", "channel", "today"
function Get-FolderPattern { $c = $ui.TxtFolderTpl.Text; if ($c -and (Clear-NameText $c)) { $c.Trim() } else { $DefaultFolderTpl } }
function Convert-FolderPattern([string]$pattern) {
    $s = (Clear-NameText $pattern).Replace("%", "%%")
    $s = [regex]::Replace($s, '\{(\w+)\}', {
        param($m)
        switch ($m.Groups[1].Value.ToLower()) {
            "playlist" { "%(playlist_title,playlist_id|Singles)s" }
            "channel"  { "%(playlist_uploader,playlist_channel,channel,uploader|Unknown)s" }
            "today"    { "%(epoch>%Y-%m-%d)s" }
            default    { "" }
        }
    }).Trim()
    if (-not ($s -replace '[\s.]', '')) { $s = "%(playlist_title,playlist_id|Singles)s" }
    $s
}
function Get-FolderSample([string]$pattern) {
    $v = @{ playlist = T "sample_pl"; channel = T "sample_artist"; today = (Get-Date -Format "yyyy-MM-dd") }
    $s = [regex]::Replace((Clear-NameText $pattern), '\{(\w+)\}', { param($m) [string]$v[$m.Groups[1].Value.ToLower()] }).Trim()
    if (-not ($s -replace '[\s.]', '')) { $s = T "sample_pl" }
    $s
}

# The whole file name part of -o (the playlist folder is added separately)
# Without {id} two videos can end up with the same name; unless the user chose to skip them, the file is saved
# as "Name [id]" and rename-dup.ps1 then gives it its final name (adding a number or keeping the ID if taken)
function Get-DupMode { if ((Get-NamePattern) -match '\{id\}') { return "" }; $d = Get-Chip $ui.PnlNameDup; if ($d -eq "skip") { "" } else { $d } }
function Get-NameTemplate([bool]$audio, [bool]$inList) {
    $n = Convert-NamePattern (Get-NamePattern) $audio $inList
    if (Get-DupMode) { $n += " [%(id)s]" }
    $n + ".%(ext)s"
}

function Get-NameSample([string]$pattern, [bool]$audio, [bool]$inList) {
    $v = @{
        title = $(if ($audio) { T "sample_title" } else { (T "sample_title") + " (Official Video)" }); artist = T "sample_artist"; channel = T "sample_artist"
        album = T "sample_album"; date = "1991-05-12"; index = "01"; id = "a1B2c3D4e5F"
    }
    $s = [regex]::Replace((Clear-NameText $pattern), $NameTokenRx, {
        param($m)
        $k = $m.Groups[1].Value.ToLower()
        if ($k -eq "index" -and -not $inList) { return "" }
        if ($v.ContainsKey($k)) { $v[$k] + $m.Groups[2].Value } else { $m.Groups[2].Value }
    })
    if (-not $s.Trim()) { $s = Get-NameSample $DefaultNameTpl $audio $inList }
    $s.Trim()
}

function Set-NamePreview($tb, [string]$folder, [string]$name, [string]$ext) {
    $tb.Inlines.Clear()
    $add = { param($text, $color) if ($text) { $r = New-Object Windows.Documents.Run $text; $r.Foreground = $bc.ConvertFrom($color); $tb.Inlines.Add($r) } }
    & $add $folder "#5C6290"; & $add $name "#E8EAED"; & $add $ext "#00A8FF"
}

function Update-NameUi {
    if (-not $ui.PnlAFmt.Children.Count) { return }
    $audio = [bool]$ui.RbAudio.IsChecked
    $ext = "." + $(if ($audio) { Get-Chip $ui.PnlAFmt } else { Get-Chip $ui.PnlVFmt })
    $pat = Get-NamePattern
    $folder = $(if ($ui.ChkNameFolder.IsChecked) { (Get-FolderSample (Get-FolderPattern)) + "\" } else { "" })
    $ui.NameFolderBox.Visibility = $(if ($ui.ChkNameFolder.IsChecked) { "Visible" } else { "Collapsed" })
    Set-NamePreview $ui.NamePvList $folder (Get-NameSample $pat $audio $true) $ext
    $single = Get-NameSample $pat $audio $false
    Set-NamePreview $ui.NamePvSingle "" $single $ext
    $noId = $pat -notmatch '\{id\}'
    $dup = Get-Chip $ui.PnlNameDup
    $ui.NameDupBox.Visibility = $(if ($noId) { "Visible" } else { "Collapsed" })
    $ui.NamePvDupBox.Visibility = $ui.NameDupBox.Visibility
    switch ($dup) {
        "id"    { Set-NamePreview $ui.NamePvDup "" ($single + " [a1B2c3D4e5F]") $ext }
        "skip"  { Set-NamePreview $ui.NamePvDup "" "" ""; $r = New-Object Windows.Documents.Run (T "dup_skipped"); $r.Foreground = $bc.ConvertFrom("#8E94B8"); $ui.NamePvDup.Inlines.Add($r) }
        default { Set-NamePreview $ui.NamePvDup "" ($single + " (2)") $ext }
    }
    $noId = $noId -and $dup -eq "skip"
    $notes = @()
    if ($noId) { $notes += T "n_noid" }
    $notes += T "n_applies"
    $ui.NameNote.Text = $notes -join " "
    $ui.NameNote.Foreground = $bc.ConvertFrom($(if ($noId) { "#F5B971" } else { "#8E94B8" }))
}

# ---------- Protection ----------
# One-line summary shown in the collapsed account header
function Update-AccSummary {
    $p = Get-Chip $ui.PnlProt
    $ui.AccPillProt.Text = $(if ($p) { "·  " + (T ("p_" + $p)) } else { "" })
}

# One page at a time; the rail on the left switches between them
function Set-Tab([string]$name) {
    $pages = @{ Dl = $ui.MainScroll; Queue = $ui.PageQueue; Lib = $ui.PageLib; Set = $ui.PageSet }
    foreach ($k in $pages.Keys) { $pages[$k].Visibility = $(if ($k -eq $name) { "Visible" } else { "Collapsed" }) }
    if (-not $ui["Tab$name"].IsChecked) { $ui["Tab$name"].IsChecked = $true }
    $open = $name -eq "Set"
    $ui.AccPillArrow.Text = $(if ($open) { [string][char]0xE70E } else { [string][char]0xE70D })
    $ui.AccPill.BorderBrush = $bc.ConvertFrom($(if ($open) { "#085FE5" } else { "#262B55" }))
    if ($name -eq "Lib") { Update-LibraryList; [void]$ui.LibSearch.Focus() }
    if ($name -eq "Dl") { Request-PlResize }
}
function Set-AccOpen([bool]$open) { Set-Tab $(if ($open) { "Set" } else { "Dl" }) }

function Update-Protection {
    Update-AccSummary
    $p = Get-Chip $ui.PnlProt; $pr = $Profiles[$p]
    $limit = $(if ($script:acc.State -eq "account") { 2000 } else { 300 })
    $ui.ProtDesc.Text = T ("pd_" + $p)
    if ($p -eq "fast") { $ui.ProtEst.Text = T "est_fast" $limit; $ui.ProtEst.Foreground = $Amber; return }
    # rough estimate: average pause + ~4 page/player requests + ~5 s of actual download per video
    $perVideo = (($pr.min + $pr.max) / 2) + (4 * $pr.req) + 5
    $ui.ProtEst.Text = T "est" ([math]::Floor(3600 / $perVideo)) $limit
    $ui.ProtEst.Foreground = $Green
}

# ---------- Account ----------
$script:acc = @{ State = "unknown"; Name = ""; Handle = ""; Email = ""; Code = ""; Detail = "" }
$script:accRunner = $null
$accTimer = New-Object Windows.Threading.DispatcherTimer
$accTimer.Interval = [TimeSpan]::FromMilliseconds(200)

function Get-SourceLabel {
    $c = Get-Chip $ui.PnlCook
    if ($c -eq "file") { return "cookies.txt" }
    if ($c -eq "app") { return T "src_app" }
    return (Get-Culture).TextInfo.ToTitleCase($c)
}

function Update-CookieHint {
    $c = Get-Chip $ui.PnlCook
    $ui.CookHint.Text = T ("hint_" + $(if ($c) { $c } else { "guest" }))
}

function Render-Account {
    $a = $script:acc
    $ui.AccInitial.Text = ""; $ui.AccGuestIcon.Visibility = "Visible"; $ui.AccAvatar.Fill = $bc.ConvertFrom("#232858")
    $ui.AccWarn.Visibility = "Collapsed"; $ui.AccName.Foreground = $bc.ConvertFrom("#E8EAED")
    switch ($a.State) {
        "account" {
            $ui.AccName.Text = $a.Name
            $ui.AccSub.Text = (@($a.Handle, $a.Email, ((T "acc_signed") + " · " + (Get-SourceLabel))) | Where-Object { $_ }) -join "  ·  "
            $ui.AccInitial.Text = $a.Name.Substring(0, 1).ToUpper(); $ui.AccGuestIcon.Visibility = "Collapsed"; $ui.AccAvatar.Fill = $Accent
            $ui.AccWarn.Visibility = "Visible"
            $ui.AccPillDot.Fill = $Green; $ui.AccPillText.Text = $a.Name
        }
        "guest" {
            $ui.AccName.Text = T "acc_guest"; $ui.AccSub.Text = T "acc_guest_sub"
            $ui.AccPillDot.Fill = $Gray; $ui.AccPillText.Text = T "guest"
        }
        "error" {
            $ui.AccName.Text = T "acc_err"; $ui.AccName.Foreground = $Amber
            $ui.AccSub.Text = $(if ($a.Code -eq "other") { T "err_other" $a.Detail } else { T ("err_" + $a.Code) (Get-SourceLabel) })
            $ui.AccPillDot.Fill = $Amber; $ui.AccPillText.Text = T "acc_err"
        }
        "checking" {
            $ui.AccName.Text = T "checking"; $ui.AccSub.Text = Get-SourceLabel
            $ui.AccPillDot.Fill = $Gray; $ui.AccPillText.Text = T "checking"
        }
        default {
            $ui.AccName.Text = T "acc_unknown"; $ui.AccSub.Text = T "acc_unknown_sub"
            $ui.AccPillDot.Fill = $Gray; $ui.AccPillText.Text = T "acc_unknown"
        }
    }
    $ui.BtnCheck.IsEnabled = $a.State -ne "checking"
    # Chromium browsers can't be read directly on Windows: offer the guided import
    $c = Get-Chip $ui.PnlCook
    if ($c -in @("chrome", "edge", "brave")) { $script:importBrowser = $c }
    $showImport = ($c -in @("chrome", "edge", "brave")) -or ($a.State -eq "error" -and $a.Code -in @("locked", "encrypted"))
    $ui.ImportBox.Visibility = $(if ($showImport) { "Visible" } else { "Collapsed" })
    # a sign-in problem needs attention: mark the Settings tab so it isn't missed
    $ui.TabSetDot.Visibility = $(if ($a.State -eq "error" -or $showImport) { "Visible" } else { "Collapsed" })
    # Sign-in window: "Sign in again" once an account works; Sign out when the app holds the sign-in itself
    $ui.BtnSignInText.Text = T $(if ($a.State -eq "account") { "si_again" } else { "si_btn" })
    $own = $CookieStore -and $c -eq "app" -and (Test-Path -LiteralPath $CookieStore)
    $ui.BtnSignOut.Visibility = $(if ($own) { "Visible" } else { "Collapsed" })
    if ($own) { $ui.SignInRow.Visibility = "Visible" }
    Update-Protection
}

function Start-AccountCheck {
    $c = Get-Chip $ui.PnlCook
    if (-not $c) { $script:acc = @{ State = "guest" }; Render-Account; return }
    if (-not (Test-Path $YtDlp)) { return }
    if ($script:accRunner -and $script:accRunner.Running) { $script:accRunner.Kill() }
    $script:acc = @{ State = "checking" }; Render-Account
    $a = "-NoProfile -ExecutionPolicy Bypass -File `"$AccScript`" -YtDlp `"$YtDlp`" "
    $a += $(if ($c -eq "app") { "-CookieFile `"$CookieStore`"" } elseif ($c -eq "file") { "-CookieFile `"$($script:cookieFile)`"" } else { "-Browser $c" })
    $script:accRunner = New-Object ProcRunner
    $script:accRunner.Start("powershell.exe", $a)
    $accTimer.Start()
}

$accTimer.Add_Tick({ try {
    if ($script:accRunner.Running) { return }
    $accTimer.Stop()
    $line = $null; $result = ""
    while ($script:accRunner.Lines.TryDequeue([ref]$line)) { if ($line -match '^(ACCOUNT|GUEST|ERROR)') { $result = $line } }
    $p = $result -split "\|"
    switch ($p[0]) {
        "ACCOUNT" { $script:acc = @{ State = "account"; Name = $p[1]; Handle = $p[2]; Email = $p[3] } }
        "GUEST"   { $script:acc = @{ State = "guest" } }
        "ERROR"   { $script:acc = @{ State = "error"; Code = $p[1]; Detail = ($p[2..($p.Count - 1)] -join " ") } }
        default   { $script:acc = @{ State = "error"; Code = "other"; Detail = "no response" } }
    }
    Render-Account
 } catch { Write-TickError $_ } })

# ---------- Build the chips ----------
Add-Chips $ui.PnlVFmt  @("mp4|MP4", "mkv|MKV", "webm|WEBM") $cfg.VideoFmt { Update-Ui }
Add-Chips $ui.PnlAFmt  @("mp3|MP3", "m4a|M4A", "opus|OPUS", "flac|FLAC", "wav|WAV") $cfg.AudioFmt { Update-Ui }
Add-Chips $ui.PnlVQ    @("best|@best", "2160|4K", "1440|1440p", "1080|1080p", "720|720p", "480|480p", "360|360p") $cfg.VideoQ $null
Add-Chips $ui.PnlAQ    @("0|@best", "320K|320k", "256K|256k", "192K|192k", "128K|128k") $cfg.AudioQ $null
Add-Chips $ui.PnlProt  @("fast|@p_fast", "balanced|@p_balanced", "safe|@p_safe", "stealth|@p_stealth") $cfg.Protection { Update-Protection }
Add-Chips $ui.PnlMax   @("|@unlimited", "25|25", "50|50", "100|100", "250|250") $cfg.MaxDl $null
Add-Chips $ui.PnlLimit @("|@nolimit", "10M|10", "5M|5", "2M|2", "1M|1") $cfg.Limit $null
Add-Chips $ui.PnlSb    @("|@sb_off", "ads|@sb_ads", "music|@sb_music") $cfg.Sb $null
# How many at once: a chip, or any number typed in the box next to them (the box always shows the value in use)
function Get-ParValue { $n = 0; if ([int]::TryParse($ui.TxtPar.Text.Trim(), [ref]$n) -and $n -ge 1) { [math]::Min(50, $n) } else { 1 } }
function Update-ParWarn { $ui.ParWarn.Visibility = $(if ((Get-ParValue) -gt 1) { "Visible" } else { "Collapsed" }) }
$script:parSync = $false
Add-Chips $ui.PnlPar   @("1|1", "2|2", "3|3", "5|5", "10|10") $cfg.Parallel { if (-not $script:parSync) { $script:parSync = $true; $ui.TxtPar.Text = Get-Chip $ui.PnlPar; $script:parSync = $false }; Update-ParWarn }
$ui.TxtPar.Text = $(if ($cfg.Parallel) { [string]$cfg.Parallel } else { "1" })
$ui.TxtPar.Add_PreviewTextInput({ param($s, $e) if ($e.Text -notmatch '^\d+$') { $e.Handled = $true } })
$ui.TxtPar.Add_TextChanged({
    if ($script:parSync) { return }
    $script:parSync = $true
    $v = [string](Get-ParValue)
    foreach ($c in $ui.PnlPar.Children) { $c.IsChecked = ([string]$c.Tag -eq $v -and $ui.TxtPar.Text.Trim()) }
    $script:parSync = $false
    Update-ParWarn
})
$ui.TxtPar.Add_LostFocus({ $ui.TxtPar.Text = [string](Get-ParValue) })
foreach ($c in $ui.PnlPar.Children) { $c.IsChecked = ([string]$c.Tag -eq [string](Get-ParValue)) }
Update-ParWarn
Add-Chips $ui.PnlNameDup @("num|@dup_num", "id|@dup_id", "skip|@dup_skip") $cfg.NameDup { Update-NameUi }
# Field buttons insert at the caret; ready-made patterns replace the whole text
function New-NameButton([string]$tag, [string]$uid, $onClick) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.FindResource("Ghost"); $b.Padding = "10,4"; $b.Margin = "0,0,4,4"; $b.Tag = $tag
    $tbk = New-Object Windows.Controls.TextBlock; $tbk.Uid = $uid; $tbk.FontSize = 12; $b.Content = $tbk
    $b.Add_Click($onClick)
    $b
}
foreach ($k in $NameTokens) {
    [void]$ui.PnlTokens.Children.Add((New-NameButton "{$k}" "tk_$k" {
        param($s, $e)
        $box = $ui.TxtNameTpl; $pos = $box.CaretIndex
        $box.Text = $box.Text.Insert($pos, [string]$s.Tag); $box.CaretIndex = $pos + ([string]$s.Tag).Length; [void]$box.Focus()
    }))
}
foreach ($k in $FolderTokens) {
    [void]$ui.PnlFolderTokens.Children.Add((New-NameButton "{$k}" "fk_$k" {
        param($s, $e)
        $box = $ui.TxtFolderTpl; $pos = $box.CaretIndex
        $box.Text = $box.Text.Insert($pos, [string]$s.Tag); $box.CaretIndex = $pos + ([string]$s.Tag).Length; [void]$box.Focus()
    }))
}
foreach ($k in $NamePresetOrder) {
    [void]$ui.PnlNamePresets.Children.Add((New-NameButton $NamePresets[$k] "n_$k" {
        param($s, $e)
        $ui.TxtNameTpl.Text = [string]$s.Tag; $ui.TxtNameTpl.CaretIndex = $ui.TxtNameTpl.Text.Length; [void]$ui.TxtNameTpl.Focus()
    }))
}
Add-Chips $ui.PnlCook  @("|@guest", "app|@src_app", "firefox|Firefox", "chrome|Chrome", "edge|Edge", "brave|Brave", "file|@file") $cfg.Cookies $null

# Grey out browsers that aren't installed
$BrowserDirs = @{
    firefox = "$env:APPDATA\Mozilla\Firefox\Profiles"
    chrome  = "$env:LOCALAPPDATA\Google\Chrome\User Data"
    edge    = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
    brave   = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"
}
foreach ($rb in $ui.PnlCook.Children) {
    $dir = $BrowserDirs[[string]$rb.Tag]
    if ($dir -and -not (Test-Path $dir)) {
        $rb.Opacity = 0.35; $rb.IsHitTestVisible = $false
        [Windows.Controls.ToolTipService]::SetShowOnDisabled($rb, $true)
        if ($rb.IsChecked) { Set-Chip $ui.PnlCook "" }
    }
}

# ---------- Guided cookie import (Chromium browsers) ----------
$BrowserExe = @{
    chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")
    edge   = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
    brave  = @("$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe")
}
$ExtensionUrl = "https://chromewebstore.google.com/detail/get-cookiestxt-locally/cclelndahbckbenkjhflpdbgdldlbecc"
$CookieStore = Join-Path $DataDir "cookies-youtube.txt"
# Versions 1.1 to 1.3 saved the sign-in window's cookies as a "cookies.txt file" source: show them as the sign-in window
if ((Get-Chip $ui.PnlCook) -eq "file" -and $script:cookieFile -eq $CookieStore -and (Test-Path -LiteralPath $CookieStore) -and
    ((Get-Content -LiteralPath $CookieStore -TotalCount 2) -join "`n") -match "from its sign-in window") {
    Set-Chip $ui.PnlCook "app"; $script:cookieFile = ""
}
try { $Downloads = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path } catch { $Downloads = $null }
if (-not $Downloads -or -not (Test-Path $Downloads)) { $Downloads = Join-Path $env:USERPROFILE "Downloads" }

$script:importBrowser = "chrome"
$watchTimer = New-Object Windows.Threading.DispatcherTimer
$watchTimer.Interval = [TimeSpan]::FromSeconds(1)

function Open-InBrowser($url) {
    $exe = $BrowserExe[$script:importBrowser] | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($exe) { Start-Process $exe $url } else { Start-Process $url }
    Start-CookieWatch
}

function Start-CookieWatch {
    if (-not $watchTimer.IsEnabled) { $script:watchSince = (Get-Date).AddSeconds(-5) }
    $ui.ImpStatus.Text = T "imp_wait"
    $watchTimer.Start()
}

function Import-CookieFile($path, $removeOriginal) {
    # yt-dlp wants a Netscape header and CRLF line endings on Windows
    $lines = @(Get-Content $path -Encoding UTF8)
    if ($lines.Count -eq 0 -or $lines[0] -notmatch '^# (Netscape )?HTTP Cookie File') { $lines = @("# Netscape HTTP Cookie File") + $lines }
    [IO.File]::WriteAllText($CookieStore, (($lines -join "`r`n") + "`r`n"))
    if ($removeOriginal) { Remove-Item $path -Force -ErrorAction SilentlyContinue }   # don't leave a sign-in file lying in Downloads
    $script:cookieFile = $CookieStore
    Set-Chip $ui.PnlCook "file"
    $ui.ImpStatus.Text = T "imp_done"
    Update-CookieHint; Save-Cfg; Start-AccountCheck
}

$watchTimer.Add_Tick({ try {
    if (((Get-Date) - $script:watchSince).TotalMinutes -gt 15) { $watchTimer.Stop(); $ui.ImpStatus.Text = ""; return }
    $hit = Get-ChildItem $Downloads -Filter *.txt -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -gt $script:watchSince -and $_.Length -gt 0 } |
        Sort-Object LastWriteTime -Descending |
        Where-Object { ((Get-Content $_.FullName -TotalCount 300 -ErrorAction SilentlyContinue) -join "`n") -match '(?m)^(#HttpOnly_)?\.?(www\.)?youtube\.com\t' } |
        Select-Object -First 1
    if ($hit) { $watchTimer.Stop(); Import-CookieFile $hit.FullName $true }
 } catch { Write-TickError $_ } })

# ---------- Sign-in window ----------
# Google refuses sign-in inside embedded browsers, so this opens a real Edge (or Chrome) app window with its own
# profile and remote debugging on a free local port. When YouTube's sign-in cookie shows up, the youtube.com
# cookies are read over the DevTools protocol, saved as cookies.txt for yt-dlp, and the window is closed
# (an open YouTube tab keeps rotating the cookies, which would make the saved copy stop working).
$SignInProfile = Join-Path $DataDir "signin-profile"
$script:si = $null
$siTimer = New-Object Windows.Threading.DispatcherTimer
$siTimer.Interval = [TimeSpan]::FromSeconds(2)

function Set-SignInStatus([string]$text, $brush) {
    $ui.SignInStatus.Text = $text
    $ui.SignInStatus.Foreground = $(if ($brush) { $brush } else { $bc.ConvertFrom("#00A8FF") })
    $ui.SignInRow.Visibility = "Visible"
}

function Get-SignInBrowser {
    foreach ($k in "edge", "chrome") {
        $exe = $BrowserExe[$k] | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($exe) { return $exe }
    }
    return $null
}

# Sends one DevTools command to the sign-in browser and returns the parsed reply (none for Browser.close)
function Invoke-DevTools([string]$method) {
    $info = (New-Object Net.WebClient).DownloadString("http://127.0.0.1:$($script:si.Port)/json/version") | ConvertFrom-Json
    $ws = New-Object Net.WebSockets.ClientWebSocket
    $none = [Threading.CancellationToken]::None
    try {
        if (-not $ws.ConnectAsync([Uri]$info.webSocketDebuggerUrl, $none).Wait(3000)) { throw "no answer from the browser" }
        $msg = [Text.Encoding]::UTF8.GetBytes('{"id":1,"method":"' + $method + '"}')
        [void]$ws.SendAsync((New-Object 'ArraySegment[byte]' (,$msg)), [Net.WebSockets.WebSocketMessageType]::Text, $true, $none).Wait(3000)
        if ($method -eq "Browser.close") { return $null }
        $buf = New-Object byte[] 65536; $ms = New-Object IO.MemoryStream
        do {
            $t = $ws.ReceiveAsync((New-Object 'ArraySegment[byte]' (,$buf)), $none)
            if (-not $t.Wait(5000)) { throw "no answer from the browser" }
            $ms.Write($buf, 0, $t.Result.Count)
        } until ($t.Result.EndOfMessage)
        return ([Text.Encoding]::UTF8.GetString($ms.ToArray()) | ConvertFrom-Json)
    }
    finally { $ws.Dispose() }
}

# Netscape cookies.txt, the format yt-dlp reads with --cookies
function Save-SignInCookies($cookies) {
    $lines = @("# Netscape HTTP Cookie File", "# Written by YT Downloader 2027 from its sign-in window. Keep this file private.", "")
    foreach ($c in $cookies) {
        $domain = [string]$c.domain
        $exp = $(if ($c.session -or [double]$c.expires -le 0) { 0 } else { [long][math]::Floor([double]$c.expires) })
        $lines += ($(if ($c.httpOnly) { "#HttpOnly_" } else { "" }) + $domain + "`t" + $(if ($domain.StartsWith(".")) { "TRUE" } else { "FALSE" }) +
            "`t" + $c.path + "`t" + $(if ($c.secure) { "TRUE" } else { "FALSE" }) + "`t" + $exp + "`t" + $c.name + "`t" + $c.value)
    }
    [IO.File]::WriteAllText($CookieStore, (($lines -join "`r`n") + "`r`n"))
}

function Close-SignInWindow {
    $s = $script:si; if (-not $s) { return }
    if (-not $s.Proc.HasExited) {
        try { [void](Invoke-DevTools "Browser.close") } catch {}
        if (-not $s.Proc.WaitForExit(3000)) { try { $s.Proc.Kill() } catch {} }
    }
}

function Stop-SignIn {
    $siTimer.Stop(); $script:si = $null; $ui.BtnSignIn.IsEnabled = $true
}

function Start-SignIn {
    if ($script:si) { return }
    $exe = Get-SignInBrowser
    if (-not $exe) { Set-SignInStatus (T "si_nobrowser") $Amber; return }
    $listener = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback, 0)
    $listener.Start(); $port = $listener.LocalEndpoint.Port; $listener.Stop()
    New-Item -ItemType Directory -Force -Path $SignInProfile | Out-Null
    # YouTube's own sign-in link: Google's sign-in page, then back to youtube.com, which sets LOGIN_INFO
    $next = "https://www.youtube.com/signin?action_handle_signin=true&app=desktop&next=" + [Uri]::EscapeDataString("https://www.youtube.com/")
    $url = "https://accounts.google.com/ServiceLogin?service=youtube&uilel=3&passive=true&continue=" + [Uri]::EscapeDataString($next)
    $a = "--user-data-dir=`"$SignInProfile`" --remote-debugging-port=$port --no-first-run --no-default-browser-check " +
         "--disable-sync --window-size=520,760 --app=`"$url`""
    try { $p = Start-Process $exe $a -PassThru } catch { Set-SignInStatus (T "si_fail" $_.Exception.Message) $Amber; return }
    $script:si = @{ Proc = $p; Port = $port; Since = Get-Date; Seen = $false }
    $ui.BtnSignIn.IsEnabled = $false
    Set-SignInStatus (T "si_wait") $null
    $siTimer.Start()
}

$siTimer.Add_Tick({ try {
    $s = $script:si; if (-not $s) { $siTimer.Stop(); return }
    if ($s.Proc.HasExited) {
        Stop-SignIn; Set-SignInStatus (T "si_closed") $Amber
        if ((Get-Chip $ui.PnlCook) -eq "app" -and -not (Test-Path -LiteralPath $CookieStore)) { Set-Chip $ui.PnlCook ""; Update-CookieHint; Save-Cfg; Start-AccountCheck }
        return
    }
    if (((Get-Date) - $s.Since).TotalMinutes -gt 15) { Close-SignInWindow; Stop-SignIn; Set-SignInStatus (T "si_timeout") $Amber; return }
    try { $r = Invoke-DevTools "Storage.getCookies" } catch { return }   # the browser may still be starting
    $yt = @($r.result.cookies | Where-Object { [string]$_.domain -match '(^|\.)youtube\.com$' })
    if (-not ($yt | Where-Object { $_.name -eq "LOGIN_INFO" })) { return }
    # give the redirect one more tick to set the rest of the cookies
    if (-not $s.Seen) { $s.Seen = $true; return }
    try {
        Save-SignInCookies $yt
        Close-SignInWindow; Stop-SignIn
        Set-Chip $ui.PnlCook "app"
        Set-SignInStatus (T "si_done") $Green
        Update-CookieHint; Save-Cfg; Start-AccountCheck
    }
    catch { Close-SignInWindow; Stop-SignIn; Set-SignInStatus (T "si_fail" $_.Exception.Message) $Amber }
 } catch { Write-TickError $_ } })

$ui.BtnSignIn.Add_Click({ Start-SignIn })
$ui.BtnSignOut.Add_Click({
    if ($script:si) { Close-SignInWindow; Stop-SignIn }
    # forget the saved cookies and the sign-in window's profile (its Google session)
    Remove-Item -LiteralPath $CookieStore -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $SignInProfile -Recurse -Force -ErrorAction SilentlyContinue
    if ($script:cookieFile -eq $CookieStore) { $script:cookieFile = "" }
    Set-Chip $ui.PnlCook ""
    Set-SignInStatus (T "si_signed_out") $null
    Update-CookieHint; Save-Cfg; Start-AccountCheck
})

# ---------- Search helpers ----------
# Every word typed must appear somewhere in the title or the info line
# Lower case without accents, so "balasevic" finds "Balašević" and "djordje" or "dorde" finds "Đorđe"
function ConvertTo-SearchText([string]$s) {
    $d = $s.ToLower().Replace("đ", "dj").Normalize([Text.NormalizationForm]::FormD)
    $sb = New-Object Text.StringBuilder
    foreach ($ch in $d.ToCharArray()) { if ([Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch) -ne "NonSpacingMark") { [void]$sb.Append($ch) } }
    $sb.ToString()
}
function Test-SearchMatch($item, $query) {
    if (-not $query) { return $true }
    $hay = ConvertTo-SearchText ([string]$item.Title + " " + [string]$item.Info)
    $alt = $hay.Replace("dj", "d")
    foreach ($w in ((ConvertTo-SearchText $query) -split '\s+' | Where-Object { $_ })) { if (-not $hay.Contains($w) -and -not $alt.Contains($w)) { return $false } }
    return $true
}

# ---------- Library: everything in the download folder ----------
$script:libItems = New-Object 'System.Collections.ObjectModel.ObservableCollection[QFile]'
$ui.LibList.ItemsSource = $script:libItems
$script:libView = [Windows.Data.CollectionViewSource]::GetDefaultView($script:libItems)
$script:libView.Filter = [Predicate[object]]{ param($o) ($script:libType -eq "all" -or $o.Num -eq $script:libType) -and (-not $script:libSel -or $script:libFolderOf[$o.Path] -eq $script:libSel) -and (Test-SearchMatch $o $ui.LibSearch.Text) }
$MediaExt = @(".mp3", ".m4a", ".opus", ".flac", ".wav", ".ogg", ".aac", ".mp4", ".mkv", ".webm", ".mov")
$VideoExt = @(".mp4", ".mkv", ".webm", ".mov")

function Format-Bytes($n) {
    if ($n -ge 1GB) { return "{0:0.0} GB" -f ($n / 1GB) }
    return "{0:0.0} MB" -f ($n / 1MB)
}

$script:libSel = ""          # the folder picked in the library ("" = all)
$script:libFolderOf = @{}    # file path -> its folder, relative to the download folder ("" = the folder itself)

function Update-LibraryList {
    $script:libItems.Clear(); $script:libFolderOf = @{}
    $root = $ui.LblFolder.Text
    $files = @()
    if (Test-Path -LiteralPath $root) {
        $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $MediaExt -contains $_.Extension.ToLower() -and $_.FullName -notlike "*\$ConvDirName\*" } | Sort-Object LastWriteTime -Descending)
    }
    $sum = 0
    $ids = @{}
    if (Test-Path $FileMap) {
        foreach ($ln in [IO.File]::ReadAllLines($FileMap, [Text.Encoding]::UTF8)) { $p = $ln -split "`t", 2; if ($p.Count -eq 2) { $ids[$p[1]] = $p[0] } }
    }
    foreach ($x in $files) {
        $q = New-Object QFile
        $q.Title = $x.BaseName -replace '\s*\[[\w-]{11}\]$', ''
        if ($x.BaseName -match '\[([\w-]{11})\]$') { $q.Id = $Matches[1] } elseif ($ids[$x.FullName]) { $q.Id = $ids[$x.FullName] }
        $rel = $x.DirectoryName.Substring([math]::Min($root.Length, $x.DirectoryName.Length)).TrimStart('\')
        $script:libFolderOf[$x.FullName] = $rel
        $q.Info = (@($rel, $x.Extension.TrimStart('.').ToUpper(), (Format-Bytes $x.Length), $x.LastWriteTime.ToString("d.M.yyyy HH:mm")) | Where-Object { $_ }) -join "  ·  "
        $q.Path = $x.FullName; $q.State = "done"
        $q.Num = $(if ($VideoExt -contains $x.Extension.ToLower()) { "video" } else { "audio" })
        $script:libItems.Add($q); $sum += $x.Length
    }
    $ui.LibSum.Text = T "lib_sum" $files.Count (Format-Bytes $sum)
    Update-LibTypeChips
    Update-LibFolders
    Update-LibraryFilter
}

# Chips: All + one per folder that holds files (playlist folders)
function Update-LibFolders {
    $count = @{}
    foreach ($q in $script:libItems) { $r = $script:libFolderOf[$q.Path]; if ($r) { $count[$r] = 1 + [int]$count[$r] } }
    $ui.PnlLibFolders.Children.Clear()
    if ($script:libSel -and -not $count.ContainsKey($script:libSel)) { $script:libSel = "" }
    if ($count.Count -eq 0) { $ui.LibFoldersBox.Visibility = "Collapsed"; Update-LibFolderBar; return }
    foreach ($name in @("") + @($count.Keys | Sort-Object)) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $ChipStyle; $rb.GroupName = "libfolders"; $rb.Tag = $name
        $rb.Content = $(if ($name) { "$name  ($($count[$name]))" } else { T "lib_all" })
        $rb.IsChecked = ($name -eq $script:libSel)
        $rb.Add_Checked({ param($s) $script:libSel = [string]$s.Tag; Update-LibraryFilter; Update-LibFolderBar })
        [void]$ui.PnlLibFolders.Children.Add($rb)
    }
    $ui.LibFoldersBox.Visibility = "Visible"
    Update-LibFolderBar
}

function Get-LibFolderItems([string]$rel) {
    @($script:libItems | Where-Object { $_.State -ne "deleted" -and $script:libFolderOf[$_.Path] -eq $rel })
}

function Update-LibFolderBar {
    if (-not $script:libSel) { $ui.LibFolderBar.Visibility = "Collapsed"; return }
    $items = Get-LibFolderItems $script:libSel
    $size = 0; foreach ($q in $items) { try { $size += (Get-Item -LiteralPath $q.Path -ErrorAction Stop).Length } catch {} }
    $ui.LibFolderInfo.Text = T "lib_sum" $items.Count (Format-Bytes $size); $ui.LibFolderInfo.Foreground = $Gray
    $ui.BtnLibDelFolder.Visibility = $(if ($items.Count) { "Visible" } else { "Collapsed" })
    $ui.LibFolderBar.Visibility = "Visible"
}

# Delete a whole playlist folder: to the Recycle Bin, and out of the download history
function Remove-LibFolder([string]$rel) {
    if (-not $rel) { return }
    if ($script:busy -or (Get-ConvPending)) { $ui.LibFolderInfo.Text = T "lib_del_busy"; $ui.LibFolderInfo.Foreground = $Amber; return }
    $dir = Join-Path $ui.LblFolder.Text $rel
    $items = Get-LibFolderItems $rel
    if (-not $items.Count -or -not (Test-Path -LiteralPath $dir)) { return }
    if (-not (Show-DeleteDialog $null -Folder -FolderName $rel -FolderSub $ui.LibFolderInfo.Text)) { return }
    # every video of the folder: the IDs the library found, plus everything the map saved into it
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($q in $items) { if ($q.Id) { $ids.Add($q.Id) } }
    $map = Get-MapPaths
    $prefix = $dir.TrimEnd('\') + '\'
    foreach ($k in $map.Keys) { if (@($map[$k] | Where-Object { $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) }).Count) { $ids.Add($k) } }
    Add-Type -AssemblyName Microsoft.VisualBasic
    $paths = @($items | ForEach-Object { $_.Path })
    $other = @(Get-ChildItem -LiteralPath $dir -Recurse -Force -File -ErrorAction SilentlyContinue | Where-Object { $paths -notcontains $_.FullName -and $_.Extension -notin @(".jpg", ".webp", ".png", ".part", ".ytdl", ".json") })
    if ($other.Count -eq 0) {
        # nothing else of the user's in it: the folder goes to the Recycle Bin as one item
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($dir, "OnlyErrorDialogs", "SendToRecycleBin")
    } else {
        foreach ($p in $paths) { if (Test-Path -LiteralPath $p) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($p, "OnlyErrorDialogs", "SendToRecycleBin") } }
    }
    [void](Remove-FromArchive $ids)
    $script:libSel = ""
    Update-LibraryList
}
$ui.BtnLibDelFolder.Add_Click({ Remove-LibFolder $script:libSel })

# Audio / Video chips: only when the folder holds both
function Update-LibTypeChips {
    $na = 0; $nv = 0
    foreach ($q in $script:libItems) { if ($q.Num -eq "video") { $nv++ } else { $na++ } }
    if (-not ($na -and $nv)) { $script:libType = "all" }
    [void](Set-FilterChips $ui.PnlLibType @(@("all", "flt_all", ($na + $nv)), @("audio", "flt_audio", $na), @("video", "flt_video", $nv)) $script:libType $onLibPick)
    $ui.PnlLibType.Visibility = $(if ($na -and $nv) { "Visible" } else { "Collapsed" })
}

function Update-LibraryFilter {
    $script:libView.Refresh()
    $ui.LibSearchHint.Visibility = $(if ($ui.LibSearch.Text) { "Collapsed" } else { "Visible" })
    $ui.LibEmpty.Visibility = $(if ($script:libView.IsEmpty) { "Visible" } else { "Collapsed" })
}

$ui.BtnLibRefresh.Add_Click({ Update-LibraryList })
$ui.LibSearch.Add_TextChanged({ Update-LibraryFilter })
$ui.LibList.AddHandler([Windows.Controls.Button]::ClickEvent, [Windows.RoutedEventHandler]{
    param($s, $e)
    $b = $e.OriginalSource; $q = $b.Tag
    if ($q -isnot [QFile]) { return }
    switch ($b.Name) {
        "lplay" { Open-Media $q.Path }
        "ldir"  { Show-InFolder $q.Path }
        "ldel"  { if (Remove-DownloadedFile $q.Path $q.Id) { $q.State = "deleted" } }
    }
})

# ---------- Files of a job: search and per-file buttons ----------
function Update-FilesFilter {
    $ui.FSearchHint.Visibility = $(if ($ui.FSearch.Text) { "Collapsed" } else { "Visible" })
    if ($ui.FList.ItemsSource) { [Windows.Data.CollectionViewSource]::GetDefaultView($ui.FList.ItemsSource).Refresh() }
    Update-FileChips
}

# Chips by state above the files: All · Downloading · Waiting · Done · Skipped · Failed · Deleted
function Update-FileChips {
    $files = $ui.FList.ItemsSource
    if (-not $files) { $ui.PnlFFilter.Visibility = "Collapsed"; $ui.FEmpty.Visibility = "Collapsed"; return }
    $n = @{ active = 0; waiting = 0; done = 0; skipped = 0; failed = 0; deleted = 0 }
    foreach ($f in $files) { $st = $f.State; if ($n.ContainsKey($st)) { $n[$st]++ } }
    $shown = Set-FilterChips $ui.PnlFFilter @(
        @("all", "flt_all", $files.Count), @("active", "flt_active", $n.active), @("waiting", "flt_waiting", $n.waiting),
        @("done", "flt_done", $n.done), @("skipped", "flt_skipped", $n.skipped), @("failed", "flt_failed", $n.failed),
        @("deleted", "flt_deleted", $n.deleted)) $script:fSel $onFPick
    $ui.PnlFFilter.Visibility = $(if ($shown -gt 2 -or $script:fSel -ne "all") { "Visible" } else { "Collapsed" })
    $ui.FEmpty.Visibility = $(if ([Windows.Data.CollectionViewSource]::GetDefaultView($files).IsEmpty) { "Visible" } else { "Collapsed" })
}
# counts change as files move on: keep the chips fresh while the list shows
$chipTimer = New-Object Windows.Threading.DispatcherTimer
$chipTimer.Interval = [TimeSpan]::FromMilliseconds(700)
$chipTimer.Add_Tick({ try { if ($ui.FilesBox.IsVisible) { Update-FileChips } } catch { Write-TickError $_ } })
$chipTimer.Start()
$ui.FSearch.Add_TextChanged({ Update-FilesFilter })
$ui.FList.AddHandler([Windows.Controls.Button]::ClickEvent, [Windows.RoutedEventHandler]{
    param($s, $e)
    $b = $e.OriginalSource; $f = $b.Tag
    if ($f -isnot [QFile]) { return }
    switch ($b.Name) {
        "frm"   { $job = $script:queue | Where-Object { $_.Files.Contains($f) } | Select-Object -First 1; if ($job) { Remove-QueuedFile $job $f } }
        "fgo"   { Start-FileNow $f }
        "fretry" { $job = $script:queue | Where-Object { $_.Files.Contains($f) } | Select-Object -First 1; if ($job) { Restart-Failed $job @($f) } }
        "fplay" { Open-Media (Get-LivePath $f.Path $f.Id) }
        "fdir"  { Show-InFolder (Get-LivePath $f.Path $f.Id) }
        "fdel"  { if (Remove-DownloadedFile (Get-LivePath $f.Path $f.Id) $f.Id) { $f.Info = T "f_deleted"; Set-FileState $f "deleted" } }
    }
})

# Clicking a finished row (not one of its buttons) plays the file, in the job's files and in the library
function Test-InButton($el) {
    while ($el -and $el -isnot [Windows.Controls.ListBoxItem]) {
        if ($el -is [Windows.Controls.Primitives.ButtonBase]) { return $true }
        $el = $(if ($el -is [Windows.Media.Visual]) { [Windows.Media.VisualTreeHelper]::GetParent($el) } else { [Windows.LogicalTreeHelper]::GetParent($el) })
    }
    return $false
}
$ui.FList.Add_PreviewMouseLeftButtonUp({
    param($s, $e)
    $q = $e.OriginalSource.DataContext
    if ($q -is [QFile] -and $q.State -eq "done" -and -not (Test-InButton $e.OriginalSource)) { Open-Media (Get-LivePath $q.Path $q.Id) }
})
$ui.LibList.Add_PreviewMouseLeftButtonUp({
    param($s, $e)
    $q = $e.OriginalSource.DataContext
    if ($q -is [QFile] -and $q.State -ne "deleted" -and -not (Test-InButton $e.OriginalSource)) { Open-Media $q.Path }
})

$ui.BtnAcc.Add_Click({ if ($ui.TabSet.IsChecked) { Set-Tab "Dl" } else { Set-Tab "Set" } })
$ui.TabDl.Add_Checked({ Set-Tab "Dl" })
$ui.TabQueue.Add_Checked({ Set-Tab "Queue" })
$ui.TabLib.Add_Checked({ Set-Tab "Lib" })
$ui.TabSet.Add_Checked({ Set-Tab "Set" })
$ui.QMini.Add_MouseLeftButtonUp({ Set-Tab "Queue" })
$ui.TglImp.Add_Click({
    $open = [bool]$ui.TglImp.IsChecked
    $ui.ImpSteps.Visibility = $(if ($open) { "Visible" } else { "Collapsed" })
    $ui.ImpArrow.Text = $(if ($open) { "▴" } else { "▾" })
})
$ui.BtnImpExt.Add_Click({ Open-InBrowser $ExtensionUrl })
$ui.BtnImpYt.Add_Click({ Open-InBrowser "https://www.youtube.com/" })
$ui.BtnImpManual.Add_Click({
    $d = New-Object Microsoft.Win32.OpenFileDialog
    $d.Title = T "pick_cookies"; $d.Filter = "cookies.txt|*.txt|*.*|*.*"; $d.InitialDirectory = $Downloads
    if ($d.ShowDialog() -eq $true) { $watchTimer.Stop(); Import-CookieFile $d.FileName $false }
})

# Cookie source change: pick a file if needed, then re-check the account
foreach ($rb in $ui.PnlCook.Children) {
    $rb.Add_Click({
        param($s)
        if ($s.Tag -eq "app" -and -not (Test-Path -LiteralPath $CookieStore)) { Update-CookieHint; Start-SignIn; return }
        if ($s.Tag -eq "file") {
            $d = New-Object Microsoft.Win32.OpenFileDialog
            $d.Title = T "pick_cookies"; $d.Filter = "cookies.txt|*.txt|*.*|*.*"
            if ($d.ShowDialog() -eq $true) { $script:cookieFile = $d.FileName } elseif (-not $script:cookieFile) { Set-Chip $ui.PnlCook ""; }
        }
        Update-CookieHint; Save-Cfg; Start-AccountCheck
    })
}

$ui.ChkPl.IsChecked = [bool]$cfg.Playlist; $ui.ChkArch.IsChecked = [bool]$cfg.Archive
$ui.ChkThumb.IsChecked = [bool]$cfg.Thumb; $ui.ChkSubs.IsChecked = [bool]$cfg.Subs
$ui.LblFolder.Text = $cfg.Folder
$ui.TxtNameTpl.Text = $(if ([string]$cfg.NameTpl) { [string]$cfg.NameTpl } else { $DefaultNameTpl })
$ui.ChkNameFolder.IsChecked = [bool]$cfg.NameFolder
$ui.TxtNameTpl.Add_TextChanged({ Update-NameUi })
$ui.TxtFolderTpl.Text = $(if ([string]$cfg.FolderTpl) { [string]$cfg.FolderTpl } else { $DefaultFolderTpl })
$ui.TxtFolderTpl.Add_TextChanged({ Update-NameUi })
$ui.ChkNameFolder.Add_Checked({ Update-NameUi }); $ui.ChkNameFolder.Add_Unchecked({ Update-NameUi })
if ($cfg.Mode -eq "audio") { $ui.RbAudio.IsChecked = $true } else { $ui.RbVideo.IsChecked = $true }
if ($script:lang -eq "sr") { $ui.RbSr.IsChecked = $true } else { $ui.RbEn.IsChecked = $true }
$ui.RbVideo.Add_Checked({ Update-Ui }); $ui.RbAudio.Add_Checked({ Update-Ui })
$ui.RbEn.Add_Checked({ $script:lang = "en"; Apply-Lang; Save-Cfg })
$ui.RbSr.Add_Checked({ $script:lang = "sr"; Apply-Lang; Save-Cfg })

# JS runtime: yt-dlp needs one to unlock YouTube formats. The app brings its own (Deno, among the tools), so nothing
# has to be installed on the PC; until that is there, a Node.js 22+ found on the PC does.
$script:hasNode = $false
if (-not (Test-Path -LiteralPath $Deno)) {
    try { $nv = (& node --version) -replace '^v', ''; if ([version]$nv -ge [version]"22.0.0") { $script:hasNode = $true } } catch {}
}
function Test-JsRuntime { $script:hasNode -or (Test-Path -LiteralPath $Deno) }
function Get-JsArgs { if (Test-Path -LiteralPath $Deno) { "--js-runtimes " + (Q "deno:$Deno") } elseif ($script:hasNode) { "--js-runtimes node" } else { "" } }
function Test-ToolsReady { (Test-Path -LiteralPath $YtDlp) -and (Test-Path -LiteralPath $FFmpeg) -and (Test-JsRuntime) }

# ---------- Playlist preview ----------
$script:plItems = New-Object 'System.Collections.ObjectModel.ObservableCollection[PlItem]'
$ui.PlList.ItemsSource = $script:plItems
$script:plKey = ""          # which links the current list belongs to
$script:plRunner = $null
$script:plLoading = $false
$script:plMax = 0           # autoplay: stop reading at this many songs (0 = read the whole list)
$script:plSeen = New-Object 'System.Collections.Generic.HashSet[string]'   # autoplay: songs it already gave
$script:plFocus = @{}; $script:plBulk = $false
$script:plFailed = $false   # the last read of this link found nothing
$script:plUnticked = @{}    # ids left unticked before "Read again", kept unticked after it
$script:plHave = New-Object 'System.Collections.Generic.HashSet[string]'
$script:plLast = $null      # the row clicked last (Shift+click ticks or unticks everything between)
$script:plAutoGo = $false   # Download was clicked while the list was loading: start as soon as it is read

function Test-ListUrl($u) { $u -match 'list=|/playlist|/channel/|/@|/c/|/user/|music\.youtube\.com/browse' }

# A channel root lists its tabs (Videos/Shorts/Live) instead of videos — point it at /videos
function Normalize-Url($u) {
    if ($u -match '^https?://(www\.|m\.)?youtube\.com/(@[^/?#]+|channel/[^/?#]+|c/[^/?#]+|user/[^/?#]+)/?(\?.*)?$') {
        return "https://www.youtube.com/" + $Matches[2] + "/videos"
    }
    return $u
}

function Get-Urls { @($ui.TxtUrls.Text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^https?://' } | ForEach-Object { Normalize-Url $_ }) }

# The list links in the box, and whether they are all songs opened inside a list (watch?v=X&list=Y): those
# download just that song without reading the list first
function Get-ListLinks { @(Get-Urls | Where-Object { Test-ListUrl $_ }) }
function Test-AllFocus($lists) { -not (Test-Radio) -and $lists.Count -gt 0 -and -not @($lists | Where-Object { $_ -notmatch '[?&]v=[\w-]{11}' }).Count }

# Autoplay: YouTube's endless mix of one song (list=RD…), read until it gave $radioMax different songs.
# It belongs to the one link in the box; adding another link turns it off.
$script:radioUrl = ""; $script:radioMax = 0; $script:radioFrom = ""; $script:radioQuiet = $false
function Test-Radio { $u = @(Get-Urls); $script:radioMax -gt 0 -and $u.Count -eq 1 -and $u[0] -eq $script:radioUrl }
# The mix link for a link to one song (or to a song opened in its mix); "" for anything else. RDCLAK… lists are
# ordinary playlists made by YouTube Music.
function Get-RadioUrl {
    $u = @(Get-Urls)
    if ($u.Count -ne 1 -or $u[0] -notmatch '^https?://(?:(?:www\.|m\.|music\.)?youtube\.com/watch\?(?:[^#]*&)?v=|youtu\.be/)([\w-]{11})(?![\w-])') { return "" }
    $id = $Matches[1]
    if ($u[0] -match '[?&]list=([\w-]+)') { return $(if ($Matches[1] -cmatch '^RD(?!CLAK)') { $u[0] } else { "" }) }
    if ($u[0] -match '^https?://music\.') { return "https://music.youtube.com/watch?v=$id&list=RDAMVM$id" }
    return "https://www.youtube.com/watch?v=$id&list=RD$id"
}
function Update-RadioUi {
    if ($script:radioMax -and -not (Test-Radio)) {
        $url = $script:radioUrl; $from = $script:radioFrom; $box = $ui.TxtUrls
        $script:radioUrl = ""; $script:radioMax = 0; $script:radioFrom = ""
        # another link was added: the first one goes back to being just that song
        if ($from -ne $url -and $box.Text.Contains($url)) {
            $end = $box.Text.Length - $box.CaretIndex
            $box.Text = $box.Text.Replace($url, $from)
            $box.CaretIndex = [math]::Max(0, $box.Text.Length - $end)
        }
    }
    $ui.RadioBox.Visibility = $(if (Get-RadioUrl) { "Visible" } else { "Collapsed" })
    $script:radioQuiet = $true
    foreach ($c in $ui.PnlRadio.Children) { $c.IsChecked = ([int]$c.Tag -eq $script:radioMax) }
    $script:radioQuiet = $false
}
function Set-Radio([int]$max) {
    if ($max -eq $script:radioMax) { return }
    $text = $script:radioFrom
    if ($max) {
        $text = Get-RadioUrl
        if (-not $text) { return }
        if (-not $script:radioMax) { $script:radioFrom = @(Get-Urls)[0] }
        $script:radioUrl = $text
    }
    $script:radioMax = $max
    Clear-Playlist
    $ui.TxtUrls.Text = $text
    Update-RadioUi
    $plDebounce.Stop(); $plDebounce.Start()   # the text may be the same as before: read the list again anyway
}

function Test-PlUnread { $l = Get-ListLinks; $l.Count -gt 0 -and -not $script:plLoading -and ($script:plItems.Count -eq 0 -or $script:plKey -ne ($l -join "|")) }

function Update-PlInfo {
    $total = $script:plItems.Count
    $sel = @($script:plItems | Where-Object { $_.Selected }).Count
    $unread = Test-PlUnread
    $ui.PlInfo.Foreground = $bc.ConvertFrom("#8E94B8")
    if ($unread) {
        # a list link that hasn't been read yet (or couldn't be): the card only offers to read it
        $ui.PlTitle.Text = $(if ($script:plFailed) { T "pl_fail" } else { T "pl_link" })
        $ui.PlInfo.Text = T "pl_read_hint"
        $ui.PlReadText.Text = $(if ($script:plFailed) { T "pl_retry" } else { T "pl_read" })
        $ui.BtnPlRead.Visibility = "Visible"; $ui.PlList.Visibility = "Collapsed"; $ui.PlSearchBox.Visibility = "Collapsed"; $ui.PnlPlFilter.Visibility = "Collapsed"
        $ui.BtnPlAll.Visibility = "Collapsed"; $ui.BtnPlNone.Visibility = "Collapsed"; $ui.BtnPlReload.Visibility = "Collapsed"
    } else {
        if ($script:plLoading) { $ui.PlInfo.Text = (T "pl_loading") + "  ($total)" } else { $ui.PlInfo.Text = T "pl_info" $total $sel }
        $nh = @($script:plItems | Where-Object { $_.Have }).Count
        if ($nh) { $ui.PlInfo.Text += "  ·  " + (T "pl_have" $nh) }
        $lists = @($script:plItems | ForEach-Object { $_.Playlist } | Select-Object -Unique)
        $ui.PlTitle.Text = $(if ($lists.Count -gt 1) { T "pl_many" $lists.Count } elseif ($lists.Count -eq 1 -and $lists[0]) { $lists[0] } else { T "pl_link" })
        $ui.BtnPlRead.Visibility = "Collapsed"; $ui.PlList.Visibility = "Visible"
        $ui.PlSearchBox.Visibility = $(if ($total -gt 8) { "Visible" } else { "Collapsed" })
        # Ticked / Not ticked / New / Already have (a group that equals the whole list hides)
        $shown = Set-FilterChips $ui.PnlPlFilter @(
            @("all", "flt_all", $total), @("sel", "flt_sel", $(if ($sel -lt $total) { $sel } else { 0 })), @("unsel", "flt_unsel", ($total - $sel)),
            @("new", "flt_new", $(if ($nh) { $total - $nh } else { 0 })), @("have", "flt_have", $nh)) $script:plSel $onPlPick
        $pv = $(if ($total -gt 8 -and ($shown -gt 1 -or $script:plSel -ne "all")) { "Visible" } else { "Collapsed" })
        if ($ui.PnlPlFilter.Visibility -ne $pv) { $ui.PnlPlFilter.Visibility = $pv; Request-PlResize }
        $ui.BtnPlAll.Visibility = "Visible"; $ui.BtnPlNone.Visibility = "Visible"
        $ui.BtnPlReload.Visibility = $(if ($script:plLoading) { "Collapsed" } else { "Visible" })
    }
    $partial = $total -gt 0 -and -not $script:plLoading -and $sel -lt $total
    $lists = Get-ListLinks
    # The main button reads a list link first; once the list is read it downloads (or adds to the queue)
    $ui.GoText.Text = $(if ($lists.Count -and -not (Test-AllFocus $lists) -and $unread) { T "pl_read" }
                        elseif ($lists.Count -and -not (Test-AllFocus $lists) -and $script:plLoading) { if ($script:plAutoGo) { T "pl_autogo" } else { T "pl_go_when" } }
                        elseif ($script:busy) { if ($partial) { T "add_queue_sel" $sel $total } else { T "add_queue" } }
                        elseif ($partial) { T "download_sel" $sel $total } else { T "download" })
}

# The text changed: a new list link waits for "Read list" (nothing is fetched until then)
function Update-PlPending {
    $lists = Get-ListLinks
    if (-not $lists) { Clear-Playlist; return }
    if ($script:plLoading -and $script:plKey -eq ($lists -join "|")) { return }
    if ($script:plItems.Count -and $script:plKey -eq ($lists -join "|")) { Update-PlInfo; return }
    Clear-Playlist
    $ui.PlCard.Visibility = "Visible"
    Update-PlInfo
}

function Clear-Playlist {
    $plTimer.Stop()   # a half-loaded list must not refill the card afterwards
    if ($script:plRunner -and $script:plRunner.Running) { $script:plRunner.Kill() }
    $script:plItems.Clear(); $script:plKey = ""; $script:plLoading = $false; $script:plFailed = $false; $script:plAutoGo = $false; $script:plLast = $null
    if ($ui.PlSearch.Text) { $ui.PlSearch.Text = "" }
    if ($script:plSel -ne "all") { $script:plSel = "all"; $script:plView.Refresh() }
    $ui.PlCard.Visibility = "Collapsed"; Update-PlInfo
}

$plTimer = New-Object Windows.Threading.DispatcherTimer
$plTimer.Interval = [TimeSpan]::FromMilliseconds(150)

function Start-PlaylistLoad([switch]$Again, [switch]$Auto) {
    $lists = Get-ListLinks
    $key = $lists -join "|"
    if (-not $lists) { Clear-Playlist; return }
    if ($key -eq $script:plKey -and -not $Again) { return }
    if (-not (Test-Path $YtDlp)) { if ($Auto) { Update-PlPending } else { Start-Setup { Start-PlaylistLoad } }; return }
    # reading again keeps what was unticked (and doesn't go back to ticking only the opened song)
    $off = @{}; if ($Again) { foreach ($i in $script:plItems) { if (-not $i.Selected) { $off[$i.Id] = $true } } }
    Clear-Playlist
    $script:plKey = $key; $script:plLoading = $true; $script:plUnticked = $off; $script:plFailed = $false
    # what the download history already has (marked in the list and left unticked); songs whose files were
    # deleted, in the app or outside it, are taken out of the history first, so they show as new again
    $script:plHave = New-Object 'System.Collections.Generic.HashSet[string]'
    if ($ui.ChkArch.IsChecked) { try { Sync-Archive } catch {} }
    if ($ui.ChkArch.IsChecked -and (Test-Path -LiteralPath $Archive)) {
        try { foreach ($ln in [IO.File]::ReadAllLines($Archive)) { $sp2 = $ln.IndexOf(" "); if ($sp2 -gt 0) { [void]$script:plHave.Add($ln.Substring($sp2 + 1).Trim()) } } } catch {}
    }
    # A song opened from inside a playlist/mix (watch?v=X&list=Y): show the list, but tick only that song
    $script:plFocus = @{}
    if (-not $Again -and -not (Test-Radio)) { foreach ($u in $lists) { if ($u -match '[?&]v=([\w-]{11})') { $script:plFocus[$Matches[1]] = $true } } }
    $ui.PlCard.Visibility = "Visible"; $ui.ChkPl.IsChecked = $true
    Update-PlInfo
    $a = "--ignore-config --flat-playlist --yes-playlist --lazy-playlist --no-warnings --encoding utf-8 "
    # a mix repeats songs, so more is asked for; the timer stops yt-dlp once there are enough different ones
    $script:plSeen.Clear(); $script:plMax = $(if (Test-Radio) { $script:radioMax } else { 0 })
    if ($script:plMax) { $a += "--playlist-end $($script:plMax * 6) " }
    $a += (Get-JsArgs) + " " + (Get-CookieArgs) + " "
    $a += "--print " + (Q "%(playlist_title|)s`t%(playlist_index|)s`t%(id)s`t%(title)s`t%(duration_string|)s`t%(channel,uploader|)s`t%(playlist_uploader,playlist_channel|)s") + " -- "
    $a += ($lists | ForEach-Object { Q $_ }) -join " "
    $script:plRunner = New-Object ProcRunner
    $script:plRunner.Start($YtDlp, $a)
    $plTimer.Start()
}

$plTimer.Add_Tick({ try {
    $line = $null; $full = $false
    while (-not $full -and $script:plRunner.Lines.TryDequeue([ref]$line)) {
        $p = $line -split "`t"
        if ($p.Count -lt 6 -or $p[2] -notmatch '^[\w-]{11}$') { continue }
        if ($script:plMax) {
            if (-not $script:plSeen.Add($p[2])) { continue }
            $p[1] = [string]$script:plSeen.Count   # numbered without the gaps the repeated songs leave
            $full = $script:plSeen.Count -ge $script:plMax
        }
        $it = New-Object PlItem
        $it.Playlist = $p[0]; $it.Id = $p[2]; $it.Title = $p[3]; $it.Duration = $p[4]; $it.Channel = $p[5]
        if ($p.Count -ge 7 -and $p[6] -ne "NA") { $it.PlUploader = $p[6] }
        $nn = 0; $it.Num = $(if ([int]::TryParse($p[1], [ref]$nn)) { "{0:D3}" -f $nn } else { $p[1] })
        $it.Have = $script:plHave.Contains($it.Id)
        if ($it.Duration -eq "NA") { $it.Duration = "" }; if ($it.Channel -eq "NA") { $it.Channel = "" }
        if ($script:plFocus.Count) { $it.Selected = $script:plFocus.ContainsKey($it.Id) }
        if ($script:plUnticked.ContainsKey($it.Id) -or $it.Have) { $it.Selected = $false }   # already downloaded: unticked, still shown
        $it.add_PropertyChanged({ if (-not $script:plBulk) { Update-PlInfo } })
        $script:plItems.Add($it)
    }
    if ($full) { $script:plRunner.Kill() }
    elseif ($script:plRunner.Running) { Update-PlInfo; return }
    $plTimer.Stop(); $script:plLoading = $false
    # Listing failed while a sign-in was used? Retry once as a guest
    if ($script:plItems.Count -eq 0 -and -not $script:plRetried -and (Get-Chip $ui.PnlCook)) {
        $script:plRetried = $true; $script:noCookies = $true; $script:plKey = ""; Start-PlaylistLoad; $script:noCookies = $false; return
    }
    if ($script:plItems.Count -eq 0) { $script:plKey = ""; $script:plFailed = $true; $script:plAutoGo = $false; Update-PlInfo }
    else {
        # the focused song wasn't in the list after all: fall back to everything ticked
        if ($script:plFocus.Count -and -not @($script:plItems | Where-Object { $_.Selected }).Count) { Set-AllPlItems $true }
        Update-PlInfo
        $first = @($script:plItems | Where-Object { $_.Selected } | Select-Object -First 1)
        $ui.PlList.ScrollIntoView($(if ($first.Count) { $first[0] } else { $script:plItems[0] }))
        # Download was clicked while it loaded: go now, with whatever is ticked
        if ($script:plAutoGo) { $script:plAutoGo = $false; Start-Download }
    }
 } catch { Write-TickError $_ } })

# Let the playlist fill the left column down to the bottom of the window
function Resize-PlList {
    if ($ui.PlCard.Visibility -ne "Visible" -or $ui.MainScroll.ActualHeight -le 0) { return }
    $top = $ui.PlList.TranslatePoint((New-Object Windows.Point 0, 0), $ui.MainScroll).Y + $ui.MainScroll.VerticalOffset
    $ui.PlList.Height = [math]::Max(180, $ui.MainScroll.ActualHeight - $top - 46)
}
function Request-PlResize { [void]$win.Dispatcher.BeginInvoke([Action]{ Resize-PlList }, [Windows.Threading.DispatcherPriority]::Loaded) }
$win.Add_SizeChanged({ Request-PlResize })
$ui.PlCard.Add_IsVisibleChanged({ Request-PlResize })
# the empty-queue hint shows only until the real queue card appears
$ui.ProgCard.Add_IsVisibleChanged({ $ui.QEmpty.Visibility = $(if ($ui.ProgCard.Visibility -eq "Visible") { "Collapsed" } else { "Visible" }) })


# Search inside the list: All / None then work on the rows found
$script:plView = [Windows.Data.CollectionViewSource]::GetDefaultView($script:plItems)
$script:plView.Filter = [Predicate[object]]{
    param($o)
    $g = switch ($script:plSel) { "sel" { $o.Selected } "unsel" { -not $o.Selected } "new" { -not $o.Have } "have" { $o.Have } default { $true } }
    $g -and (Test-SearchMatch $o $ui.PlSearch.Text)
}
$ui.PlSearch.Add_TextChanged({
    $ui.PlSearchHint.Visibility = $(if ($ui.PlSearch.Text) { "Collapsed" } else { "Visible" })
    $script:plView.Refresh()
})

# Clicking anywhere on a row toggles it; Shift+click sets every row from the last one clicked to the same state
$ui.PlList.Add_PreviewMouseLeftButtonUp({
    param($s, $e)
    $src = $e.OriginalSource; $box = $false
    while ($src -and -not ($src -is [Windows.Controls.ListBoxItem])) {
        if ($src -is [Windows.Controls.CheckBox]) { $box = $true }
        $src = [Windows.Media.VisualTreeHelper]::GetParent($src)
    }
    if (-not $src) { return }
    $it = $src.DataContext
    $shift = [Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Shift
    if ($shift -and $script:plLast -and $script:plItems.Contains($script:plLast)) {
        $want = $(if ($box) { $it.Selected } else { -not $it.Selected })
        $a = $script:plItems.IndexOf($script:plLast); $b = $script:plItems.IndexOf($it)
        $script:plBulk = $true
        foreach ($k in [math]::Min($a, $b)..[math]::Max($a, $b)) { $x = $script:plItems[$k]; if ($script:plView.PassesFilter($x)) { $x.Selected = $want } }
        $script:plBulk = $false; Update-PlInfo
    } elseif (-not $box) { $it.Selected = -not $it.Selected }
    $script:plLast = $it
})
# Bulk select without recounting once per row (keeps big lists snappy); with a search, only the rows found
function Set-AllPlItems($value) {
    $script:plBulk = $true
    foreach ($i in @($script:plView)) { $i.Selected = $value }
    $script:plBulk = $false; Update-PlInfo
}
$ui.BtnPlAll.Add_Click({ Set-AllPlItems $true })
$ui.BtnPlNone.Add_Click({ Set-AllPlItems $false })

$plDebounce = New-Object Windows.Threading.DispatcherTimer
$plDebounce.Interval = [TimeSpan]::FromMilliseconds(350)
$plDebounce.Add_Tick({ try { $plDebounce.Stop(); $script:plRetried = $false; Update-PlPending; Start-PlaylistLoad -Auto  } catch { Write-TickError $_ } })
Add-Chips $ui.PnlRadio @("0|@radio_off", "25|25", "50|50", "100|100") "0" { param($s) if (-not $script:radioQuiet) { Set-Radio ([int]$s.Tag) } }
$ui.BtnPlRead.Add_Click({ $script:plRetried = $false; Start-PlaylistLoad })
$ui.BtnPlReload.Add_Click({ $script:plRetried = $false; Start-PlaylistLoad -Again })

function Get-CookieArgs {
    $ck = Get-Chip $ui.PnlCook
    # Sign-in known to be unreadable (locked/encrypted browser): fall back to guest instead of failing
    if ($script:acc.State -eq "error" -or $script:noCookies) { return "" }
    if ($ck -eq "app") { return $(if (Test-Path -LiteralPath $CookieStore) { "--cookies " + (Q $CookieStore) } else { "" }) }
    if ($ck -eq "file" -and $script:cookieFile) { return "--cookies " + (Q $script:cookieFile) }
    if ($ck -and $ck -ne "file") { return "--cookies-from-browser $ck" }
    return ""
}

# ---------- yt-dlp arguments ----------
function Q($s) { '"' + ($s -replace '"', '\"') + '"' }

# The background conversion keeps its files here until they're finished (hidden, inside the download folder).
# handover.tsv: "id<TAB>path" of each finished download, written by yt-dlp in UTF-8 (cmd's echo would mangle
# letters like đ or š in the path, so only the id is echoed)
$ConvDirName = ".converting"
$HandoverName = "handover.tsv"

function Build-Args($urls, $filterIds) {
    $script:lastPostArgs = $null
    $base = New-Object System.Collections.Generic.List[string]   # both runs
    $base.Add("--newline --no-colors --encoding utf-8 --ignore-config")
    $base.Add("--ffmpeg-location " + (Q $Tools))
    $base.Add("--continue --no-overwrites --windows-filenames --trim-filenames 160 --ignore-errors")

    $a = New-Object System.Collections.Generic.List[string]      # the download run
    $js = Get-JsArgs; if ($js) { $a.Add($js) }
    $a.Add("--retries 10 --fragment-retries 10 --extractor-retries 5")
    $a.Add("--retry-sleep exp=2:60 --retry-sleep fragment:exp=1:30")   # back off harder after each failure
    $a.Add("--concurrent-fragments 1")                                  # one connection, like a normal browser

    $pr = $Profiles[(Get-Chip $ui.PnlProt)]
    if ($pr.req -gt 0) { $a.Add(("--sleep-requests {0} --sleep-interval {1} --max-sleep-interval {2} --sleep-subtitles {3}" -f $pr.req, $pr.min, $pr.max, $pr.subs).Replace(",", ".")) }
    $lim = Get-Chip $ui.PnlLimit; if (-not $lim) { $lim = $pr.rate }; if ($lim) { $a.Add("--limit-rate $lim") }
    $max = Get-Chip $ui.PnlMax;   if ($max) { $a.Add("--max-downloads $max") }

    $cookieArgs = Get-CookieArgs; if ($cookieArgs) { $a.Add($cookieArgs) }
    # Only the videos ticked in the playlist preview (plus any single-video links)
    $a.Add("{FILTER}")   # filled per run from the job's ticked/removed videos (see Get-JobArgs)
    if ($ui.ChkArch.IsChecked) { $a.Add("--download-archive " + (Q $Archive)) }

    # Audio uses music-style names ("Artist - Track"); YouTube Music fills artist/track/album metadata
    $isMusic = @($urls | Where-Object { $_ -match 'music\.youtube\.com' }).Count -gt 0
    $audio = [bool]$ui.RbAudio.IsChecked
    $hasList = @($urls | Where-Object { Test-ListUrl $_ }).Count -gt 0
    # Audio with the download history on is pipelined: yt-dlp only downloads (and reads the next video right
    # away) while a second yt-dlp converts the finished ones in the background. The history is needed because
    # the download run can't see that a converted file already exists.
    $pipe = $audio -and [bool]$ui.ChkArch.IsChecked
    $final = $ui.LblFolder.Text
    $stage = Join-Path $final $ConvDirName

    # Playlist videos go into a folder named after the list, single videos straight into the folder.
    # Decided here, not in the template: a "/" inside a field becomes "⧸" (no folder), and an empty
    # or "." folder makes yt-dlp write the thumbnail to the drive root.
    $folder = $(if ($hasList -and $ui.ChkNameFolder.IsChecked) { (Convert-FolderPattern (Get-FolderPattern)) + "/" } else { "" })
    $name = New-Object System.Collections.Generic.List[string]   # output template: must be the same in both runs
    if ($ui.ChkPl.IsChecked) {
        $a.Add("--yes-playlist")
        $name.Add("-o " + (Q ($folder + (Get-NameTemplate $audio $true))))
        if ($audio -and $hasList) { $name.Add("--parse-metadata " + (Q "playlist_index:%(track_number)s")) }
    } else {
        $a.Add("--no-playlist")
        $name.Add("-o " + (Q (Get-NameTemplate $audio $false)))
    }
    if ($isMusic -and $audio) { $name.Add("--parse-metadata " + (Q "%(artist,creator,uploader)s:%(album_artist)s")) }

    $pp = New-Object System.Collections.Generic.List[string]     # post-processing (the conversion run when pipelined)
    # Remember which file belongs to which video, so deleting works even without [id] in the name
    $pp.Add("--print-to-file " + (Q "after_move:%(id)s`t%(filepath)s") + " " + (Q $FileMap))
    $dup = Get-DupMode
    if ($dup) {
        $pp.Add("--exec " + (Q "after_move:powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$DupScript`" -Mode $dup -Map `"$FileMap`" -Id %(id)q -Path %(filepath)q"))
    }

    $fmtArg = ""
    if ($ui.RbVideo.IsChecked) {
        $fmt = Get-Chip $ui.PnlVFmt; $q = Get-Chip $ui.PnlVQ
        $res = $(if ($q -eq "best") { "" } else { "res:$q" })
        $fmtArg = "-f " + (Q "bv*+ba/b")
        switch ($fmt) {
            "mp4"  { $pp.Add("-S " + (Q ((@($res, "vcodec:h264", "acodec:aac") | Where-Object { $_ }) -join ",")) + " --merge-output-format mp4 --remux-video mp4") }
            "webm" { $pp.Add("-S " + (Q ((@($res, "vcodec:vp9", "acodec:opus") | Where-Object { $_ }) -join ",")) + " --merge-output-format webm") }
            "mkv"  { if ($res) { $pp.Add("-S " + (Q $res)) }; $pp.Add("--merge-output-format mkv --remux-video mkv") }
        }
        if ($ui.ChkSubs.IsChecked) { $pp.Add("--write-subs --sub-langs " + (Q "en.*,sr.*,hr.*,bs.*") + " --embed-subs") }
    } else {
        $fmt = Get-Chip $ui.PnlAFmt; $aq = Get-Chip $ui.PnlAQ
        if ($fmt -notin @("mp3", "m4a", "opus")) { $aq = "0" }
        $fmtArg = "-f " + (Q "ba/b")
        $pp.Add("-x --audio-format $fmt --audio-quality $aq")
    }
    if ($ui.ChkThumb.IsChecked) {
        $pp.Add("--embed-metadata --embed-chapters")
        $noThumb = ($audio -and (Get-Chip $ui.PnlAFmt) -eq "wav") -or ($ui.RbVideo.IsChecked -and (Get-Chip $ui.PnlVFmt) -eq "webm")
        if (-not $noThumb) { $pp.Add("--embed-thumbnail --convert-thumbnails jpg") }
    }
    # SponsorBlock: cut community-marked segments (ads, or everything that is not music)
    switch (Get-Chip $ui.PnlSb) {
        "ads"   { $pp.Add("--sponsorblock-remove sponsor,selfpromo,interaction") }
        "music" { $pp.Add("--sponsorblock-remove sponsor,selfpromo,interaction,intro,outro,preview,music_offtopic") }
    }

    if ($pipe) {
        # download run: raw audio + its info json into the hidden folder, then a ##PIPE line hands it over
        $dl = @($base) + "-P " + (Q $stage) + @($a) + @($name) + $fmtArg +
              "--write-info-json --no-write-playlist-metafiles" +
              ("--print-to-file " + (Q "after_move:%(id)s`t%(filepath)s") + " " + (Q (Join-Path $stage $HandoverName))) +
              ("--exec " + (Q "after_move:echo ##PIPE %(id)q"))
        # conversion run: finds the downloaded file in the temp path, converts it there, then moves it to the folder
        $script:lastPostArgs = ((@($base) + "-P " + (Q $final) + ("-P " + (Q "temp:$stage")) + @($name) + $fmtArg +
              "--no-write-info-json" + @($pp) + "--load-info-json {INFO}") -join " ")
        $all = $dl
    } else {
        $all = @($base) + "-P " + (Q $final) + @($a) + @($name) + $fmtArg + @($pp)
    }
    $all += "--"
    foreach ($u in $urls) { $all += (Q $u) }
    return ($all -join " ")
}

# ---------- Running yt-dlp ----------
$script:runner = $null; $script:kind = ""; $script:onDone = $null; $script:stopped = $false
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(120)

function Write-Log($s) { $ui.TxtLog.AppendText("$s`r`n"); $ui.TxtLog.ScrollToEnd() }

function Set-Busy($busy) {
    $script:busy = [bool]$busy
    # no sleep while downloading (screen may still turn off); back to normal when idle
    $awake = $script:busy -and $script:kind -eq "download"
    [void][Power]::SetThreadExecutionState($(if ($awake) { [uint32]"0x80000001" } else { [uint32]"0x80000000" }))
    $ui.BtnStop.Visibility = $(if ($busy -and $script:kind -eq "download") { "Visible" } else { "Collapsed" })
    $ui.BtnUpdate.IsEnabled = -not $busy
    $win.TaskbarItemInfo.ProgressState = $(if ($awake) { "Normal" } else { "None" })
    Update-QueueUi
}

# ---------- Download queue ----------
$script:queue = New-Object 'System.Collections.ObjectModel.ObservableCollection[QJob]'
$ui.QList.ItemsSource = $script:queue
$script:curJob = $null; $script:busy = $false

function Update-QueueUi {
    $waiting = @($script:queue | Where-Object { $_.State -in @("waiting", "stopped") }).Count
    $ui.BtnResume.Visibility = $(if (-not $script:busy -and $waiting -gt 0) { "Visible" } else { "Collapsed" })
    $ui.BtnClearDone.Visibility = $(if (@($script:queue | Where-Object { $_.State -in @("done", "failed") }).Count) { "Visible" } else { "Collapsed" })
    $ui.QScroll.Visibility = $(if ($script:queue.Count) { "Visible" } else { "Collapsed" })
    if ($script:queue.Count -or $script:busy) { $ui.ProgCard.Visibility = "Visible" }
    $open = @($script:queue | Where-Object { $_.State -in @("waiting", "active") }).Count
    $ui.TabQueueCount.Text = "$open"
    $ui.TabQueueBadge.Visibility = $(if ($open) { "Visible" } else { "Collapsed" })
    $ui.QMini.Visibility = $(if ($script:queue.Count -or $script:busy) { "Visible" } else { "Collapsed" })
    Update-PlInfo
}

# Short "MP3 · Best" style summary of the current format settings
function Get-FormatSummary {
    if ($ui.RbVideo.IsChecked) {
        $q = Get-Chip $ui.PnlVQ
        return ((Get-Chip $ui.PnlVFmt).ToUpper() + " · " + $(if ($q -eq "best") { T "best" } elseif ($q -eq "2160") { "4K" } else { "${q}p" }))
    }
    $f = Get-Chip $ui.PnlAFmt; $q = Get-Chip $ui.PnlAQ
    $s = $f.ToUpper(); if ($f -in @("mp3", "m4a", "opus")) { $s += " · " + $(if ($q -eq "0") { T "best" } else { $q.Replace("K", " kbps") }) }
    return $s
}

function Start-NextJob {
    if ($script:busy) { return }
    $job = $script:queue | Where-Object { $_.State -eq "waiting" } | Select-Object -First 1
    if (-not $job) {
        if (Get-ConvPending) { Show-ConvLeft; Update-QueueUi; return }   # the last files are still being converted
        if ($script:curJob) {
            $sd = Join-Path $script:curJob.Folder $ConvDirName
            Remove-Item -LiteralPath (Join-Path $sd $HandoverName) -Force -ErrorAction SilentlyContinue
            # empty playlist folders inside it go too (deepest first), so the hidden folder itself can go
            if (Test-Path -LiteralPath $sd) {
                Get-ChildItem -LiteralPath $sd -Directory -Recurse -Force -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending |
                    Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue) } | Remove-Item -Force -ErrorAction SilentlyContinue
            }
            if ((Test-Path -LiteralPath $sd) -and -not (Get-ChildItem -LiteralPath $sd -Force -ErrorAction SilentlyContinue)) { Remove-Item -LiteralPath $sd -Force -ErrorAction SilentlyContinue }
        }
        $done = @($script:queue | Where-Object { $_.State -eq "done" }).Count
        $failed = @($script:queue | Where-Object { $_.State -eq "failed" }).Count
        if ($script:curJob -and -not $script:stopped) {
            $ui.LblTitle.Text = $(if ($failed) { T "q_done_err" $done $failed } else { T "q_done_all" })
            $ui.LblStatus.Text = T "done_sub" $script:curJob.Folder; $ui.LblCount.Text = ""
            $ui.Prog.Value = 100; $ui.Prog.Foreground = $(if ($failed) { $Amber } else { $Green })
            [System.Media.SystemSounds]::Asterisk.Play()
            if (-not $win.IsActive) {
                $nf = 0; $nx = 0
                foreach ($j in $script:queue) { foreach ($x in $j.Files) { if ($x.State -eq "done") { $nf++ } elseif ($x.State -eq "failed") { $nx++ } } }
                $body = T "notice_body" $nf (Split-Path $script:curJob.Folder -Leaf)
                if ($nx) { $body += "`n" + (T "notice_fail" $nx) }
                Show-Notice (T "notice_done") $body $script:curJob.Folder
            }
        }
        $script:curJob = $null; Update-QueueUi
        # an update asked for during the downloads starts now that the queue is idle
        if ($script:updWanted -and -not $script:stopped) { Start-AppUpdate }
        return
    }
    $script:curJob = $job; $script:stopped = $false
    $job.State = "active"
    $script:dlTotal = $job.Total; $script:dlIndex = 0; $script:dlSeen = @{}
    # a resumed job keeps its finished files; anything left half-way starts over
    foreach ($x in $job.Files) { if ($x.State -eq "active" -and -not (Test-Working $x)) { $x.State = "waiting"; $x.Pct = 0; $x.Info = "" } }
    $script:curFile = $null
    Show-JobFiles $job
    New-Item -ItemType Directory -Force $job.Folder | Out-Null
    $ui.TxtLog.Clear()
    try { Sync-Archive } catch {}
    Show-Progress $job.Title (T "connecting")
    # several at once, or a file of it was started on its own: one yt-dlp per file
    if (Test-ParJob $job) { Start-ParJob $job; return }
    Write-Log "yt-dlp $(Get-JobArgs $job)`r`n"
    Start-Runner $YtDlp (Get-JobArgs $job) "download" $null
}

function Finish-Job($code) {
    $job = $script:curJob; if (-not $job) { return }
    $log = $ui.TxtLog.Text
    Close-CurFile $(if ($script:stopped) { "waiting" } elseif ($code -eq 0 -or $code -eq 101) { "done" } else { "failed" })
    if ($code -eq 0 -or ($code -eq 101 -and -not $script:stopped)) {
        $job.State = "done"; $job.Detail = $job.Format + "  ·  " + $(if ($code -eq 101) { T "maxed" } else { T "done" })
        $ui.Prog.Value = 100; $ui.Prog.Foreground = $Green
    } elseif ($script:stopped) {
        $job.State = "stopped"; $job.Detail = $job.Format + "  ·  " + (T "stopped")
        $ui.LblTitle.Text = T "stopped"; $ui.LblStatus.Text = T "stopped_sub"
    } else {
        $msg = T "see_log"
        if     ($log -match "Sign in to confirm|not a bot")               { $msg = T "f_bot" }
        elseif ($log -match "HTTP Error 429|rate.limit|try again later")  { $msg = T "f_429" }
        elseif ($log -match "Private video|members-only|age-restricted|Sign in to confirm your age") { $msg = T "f_private" }
        elseif ($log -match "Unsupported URL")                             { $msg = T "f_url" }
        elseif ($log -match "Signature|nsig|n challenge|Requested format is not available") { $msg = T "f_sig" }
        $job.State = "failed"; $job.Detail = $msg
        $ui.LblTitle.Text = T "failed"; $ui.LblStatus.Text = $msg
        $ui.TxtLog.Visibility = "Visible"; $ui.LogToggleText.Text = T "hide_log"
    }
    # files tried again while it ran: the list goes once more (finished files are skipped)
    if ($script:retryJobs.Contains($job)) {
        $script:retryJobs.Remove($job)
        if (-not $script:stopped -and @($job.Files | Where-Object { $_.State -eq "waiting" }).Count) { $job.State = "waiting"; $job.Detail = $job.Format }
    }
}

# Remove a queued item (the × on each row)
$ui.QList.AddHandler([Windows.Controls.Button]::ClickEvent, [Windows.RoutedEventHandler]{
    param($s, $e)
    $job = $e.OriginalSource.Tag
    if ($job -is [QJob] -and $job.State -ne "active") { [void]$script:queue.Remove($job); Close-JobFiles $job; Update-QueueUi }
})

# Click a job row to see its files
$ui.QList.Add_PreviewMouseLeftButtonUp({
    param($s, $e)
    $job = $e.OriginalSource.DataContext
    if ($job -is [QJob] -and $e.OriginalSource -isnot [Windows.Controls.Button] -and $job.Files.Count) { Show-JobFiles $job }
})

function Show-Progress($title, $status) {
    $ui.ProgCard.Visibility = "Visible"
    $ui.LblTitle.Text = $title; $ui.LblStatus.Text = $status
    $ui.Prog.Foreground = $Accent; $ui.Prog.Value = 0; $ui.LblCount.Text = ""
}

function Start-Runner($exe, $argString, $kind, $onDone) {
    $script:runner = New-Object ProcRunner
    $script:kind = $kind; $script:onDone = $onDone
    $script:runner.Start($exe, $argString)
    if ($kind -ne "silent") { Set-Busy $true }
    $timer.Start()
}

function Format-Size($s) { $s -replace "MiB", " MB" -replace "GiB", " GB" -replace "KiB", " KB" }

# ---------- Per-file tracking inside the running job ----------
$script:curFile = $null; $script:curSize = ""
$script:fCount = @{ done = 0; skipped = 0; failed = 0 }

function Set-FileState($f, $state) {
    if (-not $f -or $f.State -eq $state) { return }
    if ($script:fCount.ContainsKey($f.State)) { $script:fCount[$f.State]-- }
    $f.State = $state
    if ($script:fCount.ContainsKey($state)) { $script:fCount[$state]++ }
    Update-FilesSum
}

function Update-FilesSum {
    $job = $ui.FList.ItemsSource
    if (-not $job) { $ui.FilesSum.Text = ""; return }
    $parts = @(T "files_done" $script:fCount.done $job.Count)
    if ($script:fCount.skipped) { $parts += T "files_skip" $script:fCount.skipped }
    if ($script:fCount.failed)  { $parts += T "files_fail" $script:fCount.failed }
    $ui.BtnRetryAll.Visibility = $(if ($script:fCount.failed) { "Visible" } else { "Collapsed" })
    $ui.RetryAllText.Text = T "retry_all" $script:fCount.failed
    $ui.FilesSum.Text = $parts -join "  ·  "
}

# "Try again" on failed files: they go back to waiting and run again (half-done parts resume)
$script:retryJobs = New-Object System.Collections.ArrayList   # running lists that go once more when their run ends
function Restart-Failed($job, $files) {
    $again = @()
    foreach ($x in @($files)) { if ($x.State -eq "failed") { $x.Pct = 0; $x.Info = ""; Set-QFileState $job $x "waiting"; $again += $x } }
    if (-not $again.Count) { return }
    Update-FilesSum
    if ([object]::ReferenceEquals($script:wJob, $job)) { Fill-Workers; return }
    if ($job.State -eq "active") {
        # the list is running as one yt-dlp: go on per file, or run it once more at the end
        if (Test-ParJob $job) { Start-FileNow $again[0] } elseif (-not $script:retryJobs.Contains($job)) { [void]$script:retryJobs.Add($job) }
        return
    }
    $job.State = "waiting"; $job.Detail = $job.Format
    Update-QueueUi
    if (-not $script:busy) { $script:stopped = $false; Start-NextJob }
}
$ui.BtnRetryAll.Add_Click({
    $job = $script:queue | Where-Object { [object]::ReferenceEquals($_.Files, $ui.FList.ItemsSource) } | Select-Object -First 1
    if ($job) { Restart-Failed $job $job.Files }
})

# A job left the queue: its files go from the list too (the running job's files show instead, if there is one)
function Close-JobFiles($job) {
    if (-not [object]::ReferenceEquals($ui.FList.ItemsSource, $job.Files)) { return }
    if ($script:curJob -and $script:queue.Contains($script:curJob)) { Show-JobFiles $script:curJob; return }
    $ui.FList.ItemsSource = $null; $ui.FilesBox.Visibility = "Collapsed"; $ui.FilesSum.Text = ""
}

# Show the files of a job in the list (the running one, or one clicked in the queue)
function Show-JobFiles($job) {
    foreach ($j in $script:queue) { $j.Picked = ($j -eq $job) }
    if (-not [object]::ReferenceEquals($script:fJob, $job)) { $script:fSel = "all"; $script:fJob = $job }
    $ui.FList.ItemsSource = $job.Files
    $fv = [Windows.Data.CollectionViewSource]::GetDefaultView($job.Files)
    $fv.Filter = [Predicate[object]]{ param($o) ($script:fSel -eq "all" -or $o.State -eq $script:fSel) -and (Test-SearchMatch $o $ui.FSearch.Text) }
    # a file whose state changes moves in or out of the filtered list by itself
    if ($fv -is [Windows.Data.ListCollectionView]) { $fv.IsLiveFiltering = $true; if (-not $fv.LiveFilteringProperties.Contains("State")) { $fv.LiveFilteringProperties.Add("State") } }
    Update-FilesFilter
    $ui.FilesBox.Visibility = $(if ($job.Files.Count) { "Visible" } else { "Collapsed" })
    $script:fCount = @{ done = 0; skipped = 0; failed = 0 }
    foreach ($f in $job.Files) { if ($script:fCount.ContainsKey($f.State)) { $script:fCount[$f.State]++ } }
    Update-FilesSum
}

function Find-File($id) {
    $job = $script:curJob; if (-not $job) { return $null }
    $f = $null
    foreach ($x in $job.Files) { if ($x.Id -eq $id) { $f = $x; break } }
    if (-not $f) {
        $f = New-Object QFile; $f.Id = $id; $f.Title = $id; $f.Num = "{0:00}" -f ($job.Files.Count + 1)
        $job.Files.Add($f); $ui.FilesBox.Visibility = "Visible"
    }
    return $f
}

# A new video starts: the previous one is finished
function Open-File($id) {
    Close-CurFile "done"
    $f = Find-File $id; if (-not $f) { return }
    if ($f.State -in @("done", "skipped")) { return }
    if ($f.State -eq "failed") { $script:fCount.failed--; $f.State = "waiting" }
    Set-FileState $f "active"; $f.Pct = 0; $f.Info = T "reading"
    $script:curFile = $f; $script:curSize = ""
    $ui.FList.ScrollIntoView($f)
}

function Close-CurFile($state) {
    $f = $script:curFile; $script:curFile = $null
    if (-not $f -or $f.State -ne "active") { return }
    if ($state -eq "waiting") { $f.Pct = 0; $f.Info = ""; Set-FileState $f "waiting"; return }
    if ($state -eq "done") { $f.Pct = 100; $f.Info = $script:curSize }
    Set-FileState $f $state
}

# The job's arguments with its current video filter (ticked videos minus the ones removed later)
function Get-JobArgs($job) {
    $filter = ""
    if ($job.Keep) {
        $ids = @($job.Keep | Where-Object { -not $job.Removed.Contains($_) })
        if ($ids.Count -eq 0) { $ids = @("-") }   # nothing left: matches no video
        $filter = "--match-filter " + (Q ("id~='^(?:" + ($ids -join "|") + ")$'"))
    } elseif ($job.Removed.Count) {
        $filter = "--match-filter " + (Q ("id!~='^(?:" + ($job.Removed -join "|") + ")$'"))
    }
    return $job.Args.Replace("{FILTER}", $filter)
}

# Remove a file from a job before it is downloaded. A running job restarts with the new filter
# (finished files are skipped through the archive, a half-done file resumes).
$script:restartPending = $false; $script:restarting = $false
$rmTimer = New-Object Windows.Threading.DispatcherTimer
$rmTimer.Interval = [TimeSpan]::FromMilliseconds(1200)   # several removals in a row = one restart
$rmTimer.Add_Tick({ try {
    $rmTimer.Stop()
    if ($script:restartPending -and $script:busy -and $script:kind -eq "download" -and $script:runner.Running) {
        $script:restartPending = $false; $script:restarting = $true
        $ui.LblStatus.Text = T "q_applying"
        $script:runner.Kill()
    }
 } catch { Write-TickError $_ } })

function Remove-QueuedFile($job, $f) {
    $pending = $f.State -in @("waiting", "active")
    if ($pending -and -not $job.Removed.Contains($f.Id)) { $job.Removed.Add($f.Id) }
    if ($f -eq $script:curFile) { $script:curFile = $null }
    if ([object]::ReferenceEquals($ui.FList.ItemsSource, $job.Files) -and $script:fCount.ContainsKey($f.State)) { $script:fCount[$f.State]-- }
    [void]$job.Files.Remove($f)
    $job.Total = $job.Files.Count
    if ($job.Total -gt 1) { $job.Detail = $job.Format + "  ·  " + (T "q_videos" $job.Total) } else { $job.Detail = $job.Format }
    if ($job -eq $script:curJob) { $script:dlTotal = $job.Files.Count }
    Update-FilesSum
    foreach ($w in @($script:workers) + @($script:readers)) { if ([object]::ReferenceEquals($w.File, $f)) { $w.Dropped = $true; $w.Runner.Kill() } }
    Drop-Ready $f
    if ($pending -and $job.State -eq "active" -and -not [object]::ReferenceEquals($script:wJob, $job)) { $script:restartPending = $true; $rmTimer.Stop(); $rmTimer.Start() }
}

# Delete a downloaded file (to the Recycle Bin) and forget it in the archive so it can be fetched again
# Themed "delete this file?" dialog (replaces the grey system message box). Returns $true on Delete.
# One file (path), or a whole playlist folder (-Folder with its name and summary)
function Show-DeleteDialog($path, [switch]$Folder, [string]$FolderName, [string]$FolderSub, [switch]$Close) {
    if ($Close) {
        $title = $FolderName; $sub = ""; $isVideo = $false
    } elseif ($Folder) {
        $title = $FolderName; $sub = $FolderSub; $isVideo = $false
    } else {
        $fi = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
        $title = [IO.Path]::GetFileNameWithoutExtension($path) -replace '\s*\[[\w-]{11}\]$', ''
        $sub = (@(
            $(if ($fi) { $fi.Directory.Name }),
            [IO.Path]::GetExtension($path).TrimStart('.').ToUpper(),
            $(if ($fi) { Format-Bytes $fi.Length })
        ) | Where-Object { $_ }) -join "  ·  "
        $isVideo = $VideoExt -contains [IO.Path]::GetExtension($path).ToLower()
    }
    [xml]$dx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="NoResize"
        ShowInTaskbar="False" SizeToContent="Height" Width="480" WindowStartupLocation="CenterOwner"
        FontFamily="Segoe UI" Foreground="#E8EAED" UseLayoutRounding="True">
  <Window.Resources>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#E8EAED"/><Setter Property="Background" Value="#1C2045"/>
      <Setter Property="BorderBrush" Value="#2E3466"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="14"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="20,10"/><Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template"><Setter.Value>
        <ControlTemplate TargetType="Button">
          <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="10" Padding="{TemplateBinding Padding}">
            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.85"/></Trigger>
            <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#00A8FF"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <Border Margin="24" Background="#12152F" BorderBrush="#262B55" BorderThickness="1" CornerRadius="16" Padding="26,24,26,22">
    <Border.Effect><DropShadowEffect BlurRadius="28" ShadowDepth="0" Opacity="0.7" Color="#000000"/></Border.Effect>
    <StackPanel>
      <DockPanel Margin="0,0,0,16">
        <Border DockPanel.Dock="Left" Width="44" Height="44" CornerRadius="22" Background="#3A1820" Margin="0,0,14,0" VerticalAlignment="Center">
          <TextBlock FontFamily="Segoe MDL2 Assets" Text="&#xE74D;" FontSize="18" Foreground="#FF6B6B" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <TextBlock x:Name="DTitle" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center" TextWrapping="Wrap"/>
      </DockPanel>
      <Border Background="#0B0D24" CornerRadius="10" Padding="14,11" Margin="0,0,0,14">
        <DockPanel>
          <TextBlock x:Name="DIcon" DockPanel.Dock="Left" FontFamily="Segoe MDL2 Assets" Text="&#xE8D6;" FontSize="15" Foreground="#00A8FF" Margin="0,0,12,0" VerticalAlignment="Center"/>
          <StackPanel>
            <TextBlock x:Name="DName" FontSize="14" TextWrapping="Wrap"/>
            <TextBlock x:Name="DSub" FontSize="12" Foreground="#8E94B8" Margin="0,3,0,0" TextTrimming="CharacterEllipsis"/>
          </StackPanel>
        </DockPanel>
      </Border>
      <TextBlock x:Name="DText" FontSize="13" Foreground="#AAB0D0" TextWrapping="Wrap" LineHeight="19" Margin="0,0,0,20"/>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button x:Name="DCancel" Style="{StaticResource Btn}" IsCancel="True" Margin="0,0,10,0"/>
        <Button x:Name="DOk" Style="{StaticResource Btn}" Background="#D93F4C" BorderBrush="#D93F4C"/>
      </StackPanel>
    </StackPanel>
  </Border>
</Window>
"@
    $dlg = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $dx))
    $dlg.Owner = $win
    $dlg.FindName("DTitle").Text = $(if ($Close) { T "close_title" } elseif ($Folder) { T "del_pl_title" } else { T "del_title" })
    $dlg.FindName("DName").Text = $title
    $dlg.FindName("DSub").Text = $sub
    $dlg.FindName("DText").Text = $(if ($Close) { T "close_text" } elseif ($Folder) { T "del_pl_text" } else { T "del_text" })
    if ($Close) { $dlg.FindName("DSub").Visibility = "Collapsed" }
    if ($isVideo) { $dlg.FindName("DIcon").Text = [string][char]0xE714 }
    if ($Folder) { $dlg.FindName("DIcon").Text = [string][char]0xE8B7 }
    if ($Close) { $dlg.FindName("DIcon").Text = [string][char]0xE896 }
    $ok = $dlg.FindName("DOk"); $ok.Content = $(if ($Close) { T "close_ok" } elseif ($Folder) { T "lib_del_pl" } else { T "del_ok" })
    $dlg.FindName("DCancel").Content = $(if ($Close) { T "close_keep" } else { T "cancel" })
    $ok.Add_Click({ $dlg.DialogResult = $true })
    $dlg.Add_ContentRendered({ [void]$dlg.FindName("DCancel").Focus() })   # safe default: Enter/Space won't delete by accident
    $ui.DimShade.Visibility = "Visible"
    try { $res = $dlg.ShowDialog() } finally { $ui.DimShade.Visibility = "Collapsed" }
    return [bool]$res
}

function Remove-DownloadedFile($path, $id) {
    $name = [IO.Path]::GetFileName($path)
    if (-not (Show-DeleteDialog $path)) { return $false }
    if (Test-Path -LiteralPath $path) {
        Add-Type -AssemblyName Microsoft.VisualBasic
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($path, "OnlyErrorDialogs", "SendToRecycleBin")
    }
    if (-not $id -and $name -match '\[([\w-]{11})\]\.\w+$') { $id = $Matches[1] }
    if ($id -and (Test-Path $Archive)) {
        $keep = @(Get-Content $Archive | Where-Object { $_ -notmatch (" " + [regex]::Escape($id) + "$") })
        Set-Content $Archive $keep -Encoding ascii
    }
    return $true
}

# "id -> every path it was saved under", from the ID map (ordinal keys: YouTube IDs are case-sensitive)
function Get-MapPaths {
    $map = New-Object 'System.Collections.Generic.Dictionary[string,System.Collections.Generic.List[string]]' ([StringComparer]::Ordinal)
    if (Test-Path -LiteralPath $FileMap) {
        foreach ($ln in [IO.File]::ReadAllLines($FileMap, [Text.Encoding]::UTF8)) {
            $p = $ln -split "`t", 2
            if ($p.Count -eq 2) { if (-not $map.ContainsKey($p[0])) { $map[$p[0]] = New-Object System.Collections.Generic.List[string] }; $map[$p[0]].Add($p[1]) }
        }
    }
    return ,$map
}

# Takes videos out of the download history (archive lines are "youtube <id>")
function Remove-FromArchive($ids) {
    if (-not $ids -or -not (Test-Path -LiteralPath $Archive)) { return 0 }
    $drop = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($i in $ids) { if ($i) { [void]$drop.Add([string]$i) } }
    $lines = [IO.File]::ReadAllLines($Archive, [Text.Encoding]::UTF8)
    $keep = @($lines | Where-Object { -not $drop.Contains(($_ -split ' ', 2)[-1]) })
    if ($keep.Count -ne $lines.Count) { [IO.File]::WriteAllLines($Archive, [string[]]$keep) }
    return ($lines.Count - $keep.Count)
}

# Files deleted outside the app (one song or a whole playlist folder) must not stay "already downloaded":
# before each run, history entries whose saved files are all gone are dropped, so they download again.
# Videos the map doesn't know (or still being converted) are left alone.
function Sync-Archive {
    if (-not (Test-Path -LiteralPath $Archive)) { return }
    $map = Get-MapPaths
    $gone = foreach ($ln in [IO.File]::ReadAllLines($Archive, [Text.Encoding]::UTF8)) {
        $id = ($ln -split ' ', 2)[-1]
        if ($map.ContainsKey($id) -and -not @($map[$id] | Where-Object { Test-Path -LiteralPath $_ }).Count) { $id }
    }
    $n = Remove-FromArchive @($gone)
    if ($n) { Write-Log (T "hist_sync" $n) }
}

# The path a row remembers can change when rename-dup.ps1 renames the file; the ID map knows the new one
function Get-LivePath([string]$path, [string]$id) {
    if ($path -and (Test-Path -LiteralPath $path)) { return $path }
    if ($id -and (Test-Path $FileMap)) {
        $hit = [IO.File]::ReadAllLines($FileMap, [Text.Encoding]::UTF8) | Where-Object { $_.StartsWith("$id`t") } | Select-Object -Last 1
        if ($hit) { $p = $hit.Substring($id.Length + 1); if (Test-Path -LiteralPath $p) { return $p } }
    }
    $path
}
function Open-Media($path) { if ($path -and (Test-Path -LiteralPath $path)) { Start-Process -FilePath $path } }
function Show-InFolder($path) { if ($path -and (Test-Path -LiteralPath $path)) { Start-Process explorer.exe "/select,`"$path`"" } }

# Top bar: whole-job progress when the job has several files
function Update-Overall($pct) {
    $total = $(if ($script:curJob) { $script:curJob.Files.Count } else { 0 })
    if ($script:dlTotal -gt $total) { $total = $script:dlTotal }
    if ($total -le 1) { $ui.Prog.Value = $pct; return }
    $finished = $script:fCount.done + $script:fCount.skipped + $script:fCount.failed
    $ui.Prog.Value = [math]::Min(100, (($finished + $pct / 100) / $total) * 100)
}

function Handle-Line($line) {
    if ($line -match 'yt-dlp|stable|nightly|Updat|version' -and $line -match '(\d{4}\.\d{2}\.\d{2}(\.\d+)?)') { $ui.LblVer.Text = "yt-dlp " + $Matches[1] }
    if ($script:kind -eq "silent") { return }
    if ($script:kind -eq "setup" -and $line -match '^##STEP (\d+) (.*)$') {
        $ui.Prog.Value = [int]$Matches[1]; $what = $Matches[2]
        $ui.LblStatus.Text = $(if ($what -match '^Downloading (\S+) \((\d+) of (\d+) MB\)') { T "prep_get" $Matches[1] $Matches[2] $Matches[3] }
                               elseif ($what -match '^Unpacking (\S+)') { T "prep_unpack" $Matches[1] } else { T "prep_check" })
        return   # not worth a log line
    }

    if ($line -match '^\[download\]\s+([\d\.]+)% of\s+~?\s*(\S+)(?:\s+at\s+(\S+))?(?:\s+ETA\s+(\S+))?') {
        $pct = [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)
        $script:curSize = Format-Size $Matches[2]
        $st = "{0:0}%  ·  {1}" -f $pct, $script:curSize
        $fi = "{0:0}%" -f $pct
        if ($Matches[3] -and $Matches[3] -notmatch "Unknown") { $st += "  ·  " + (Format-Size $Matches[3]); $fi += "  ·  " + (Format-Size $Matches[3]) }
        if ($Matches[4] -and $Matches[4] -notmatch "Unknown") { $st += "  ·  " + (T "remaining" $Matches[4]) }
        $ui.LblStatus.Text = $st
        if ($script:curFile) { $script:curFile.Pct = $pct; $script:curFile.Info = $fi }
        Update-Overall $pct
        if ($pct -lt 100) { return }
    }
    elseif ($line -match '^ERROR: (?:\[[\w:]+\] )?([\w-]{11}): (.+)$') {
        # one video failed; the job goes on with the rest (--ignore-errors)
        $f = $(if ($script:curFile -and $script:curFile.Id -eq $Matches[1]) { $script:curFile } else { Find-File $Matches[1] })
        $why = Get-FriendlyError $Matches[2]
        if ($f) { $f.Info = $why; $f.Pct = 0; if ($f -eq $script:curFile) { $script:curFile = $null }; Set-FileState $f "failed" }
    }
    elseif ($line -match '^\[download\] Destination: (.+)$') {
        $name = [IO.Path]::GetFileNameWithoutExtension($Matches[1]) -replace '\.f\d+$', '' -replace '\s*\[[\w-]{11}\]$', '' -replace '^\d+ - ', ''
        $ui.LblTitle.Text = $name
        # a single-link job gets its real title as soon as it's known
        if ($script:curJob -and -not $script:curJob.Named) { $script:curJob.Title = $name; $script:curJob.Named = $true }
        if ($script:curFile -and $script:curFile.Title -eq $script:curFile.Id) { $script:curFile.Title = $name }
        if ($script:curFile) { $script:curFile.Path = $Matches[1].Trim() }
    }
    elseif ($line -match '^\[download\] ([\w-]{11}):.* has already been recorded in the archive') {
        $ui.LblStatus.Text = T "skip"
        $f = Find-File $Matches[1]
        if ($f -and $f.State -ne "done") { if ($f -eq $script:curFile) { $script:curFile = $null }; $f.Info = T "f_have"; $f.Pct = 0; Set-FileState $f "skipped" }
    }
    elseif ($line -match '^\[download\] (.+) has already been downloaded') {
        $ui.LblStatus.Text = T "skip"
        $f = $script:curFile; if ($f) { $f.Path = $Matches[1].Trim(); $script:curFile = $null; $f.Info = T "f_have"; Set-FileState $f "skipped" }
    }
    elseif ($line -match 'Downloading item (\d+) of (\d+)') {
        if (-not $script:dlTotal) { $script:dlTotal = [int]$Matches[2] }
        $ui.LblCount.Text = "$($Matches[1]) / $($script:dlTotal)"
    }
    # (a URL that still carries list= is the playlist itself, not a video starting)
    elseif ((($line -notmatch '[?&]list=' -and $line -match '^\[youtube\] Extracting URL: \S*(?:[?&]v=|youtu\.be/|shorts/)([\w-]{11})') -or $line -match '^\[youtube\] ([\w-]{11}): Downloading webpage') -and -not $script:dlSeen[$Matches[1]]) {
        $script:dlSeen[$Matches[1]] = $true; $script:dlIndex++
        Open-File $Matches[1]
        if ($script:dlTotal) { $ui.LblCount.Text = "$([math]::Min($script:dlIndex, $script:dlTotal)) / $($script:dlTotal)" }
        $ui.LblStatus.Text = T "reading"
    }
    elseif ($line -match '^##PIPE "?([\w-]+)"?\s*$') {
        Add-Handover $script:curJob $Matches[1]
        return   # not worth a log line
    }
    elseif ($line -match '^\[Exec\] Executing command: echo ##PIPE') { return }
    elseif ($line -match 'Sleeping ([\d\.]+) seconds') { $ui.LblStatus.Text = T "pause" ([double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)) }
    elseif ($script:curFile -and ($line -match '^\[Merger\] Merging formats into "(.+)"$' -or $line -match '^\[(?:ExtractAudio|VideoRemuxer)\].*Destination: (.+)$' -or $line -match '^\[ExtractAudio\] Not converting audio (.+); file is already')) {
        $script:curFile.Path = $Matches[1].Trim()
        $st = $(if ($line -match '^\[ExtractAudio\]') { T "extracting" } else { T "merging" })
        $ui.LblStatus.Text = $st; $script:curFile.Info = $st
    }
    elseif ($line -match '^\[(Merger|VideoRemuxer)\]') { $ui.LblStatus.Text = T "merging"; if ($script:curFile) { $script:curFile.Info = T "merging" } }
    elseif ($line -match '^\[ExtractAudio\]') { $ui.LblStatus.Text = T "extracting"; if ($script:curFile) { $script:curFile.Info = T "extracting" } }
    elseif ($line -match '^\[(EmbedThumbnail|Metadata)\]') { $ui.LblStatus.Text = T "embedding"; if ($script:curFile) { $script:curFile.Info = T "embedding" } }
    elseif ($line -match '^\[youtube\].*Downloading webpage') { $ui.LblStatus.Text = T "reading" }
    Write-Log $line
}

$timer.Add_Tick({ try {
    $line = $null
    while ($script:runner.Lines.TryDequeue([ref]$line)) { Handle-Line $line }
    if ($script:runner.Running) { return }

    $timer.Stop()
    $code = $script:runner.ExitCode; $kind = $script:kind
    if ($kind -ne "silent") { Set-Busy $false }

    switch ($kind) {
        "download" {
            if ($script:toWorkers) {
                # a file was started on its own: the job goes on as one yt-dlp per file (half-done files resume)
                $script:toWorkers = $false; $script:restarting = $false; $script:restartPending = $false
                Close-CurFile "waiting"
                if ($script:curJob) { Start-ParJob $script:curJob } else { Start-NextJob }
                return
            }
            if ($script:restarting) {
                # files were removed from the running job: start it again with the new filter
                $script:restarting = $false
                Close-CurFile "waiting"
                $job = $script:curJob
                if ($job -and @($job.Files | Where-Object { $_.State -in @("waiting", "active") }).Count -eq 0 -and $job.Keep) {
                    Finish-Job 0; Start-NextJob
                } else {
                    $script:dlIndex = 0; $script:dlSeen = @{}
                    Write-Log "`r`n— yt-dlp $(Get-JobArgs $job)`r`n"
                    Start-Runner $YtDlp (Get-JobArgs $job) "download" $null
                }
                return
            }
            Finish-Job $code
            if (-not $script:stopped) { Start-NextJob } else { Update-QueueUi }   # keep the queue moving
        }
        "update" {
            $ui.LblTitle.Text = $(if ($code -eq 0) { T "upd_ok" } else { T "upd_fail" })
            $ui.LblStatus.Text = $ui.LblVer.Text; $ui.Prog.Value = 100
            if ($code -eq 0) { $ui.Prog.Foreground = $Green }
        }
        "setup" {
            $ok = $code -eq 0 -and (Test-ToolsReady)
            $ui.JsWarn.Visibility = $(if (-not (Test-JsRuntime)) { "Visible" } else { "Collapsed" })
            if ($ok) { $ui.LblTitle.Text = T "ready"; $ui.LblStatus.Text = T "ready_sub"; $ui.Prog.Value = 100; $ui.Prog.Foreground = $Green }
            else { $ui.LblTitle.Text = T "prep_fail"; $ui.LblStatus.Text = T "prep_fail_sub"; $ui.TxtLog.Visibility = "Visible" }
            # without Deno some downloads still work, so only yt-dlp and FFmpeg have to be there to go on
            if ($ok -or ((Test-Path -LiteralPath $YtDlp) -and (Test-Path -LiteralPath $FFmpeg))) {
                if (-not $script:updRunner) { Start-SilentUpdate }   # skipped at start; also resumes leftover conversions
                if (Get-Chip $ui.PnlCook) { Start-AccountCheck }
                if ($script:onDone) { $cb = $script:onDone; $script:onDone = $null; & $cb }
            }
        }
    }
 } catch { Write-TickError $_ } })

# ---------- Errors in plain words (the raw yt-dlp line stays in the details log) ----------
function Get-FriendlyError([string]$m) {
    if     ($m -match "Sign in to confirm you.re not a bot|not a bot")                        { $s = T "f_bot" }
    elseif ($m -match "HTTP Error 429|Too Many Requests|rate.limit")                            { $s = T "f_429" }
    elseif ($m -match "HTTP Error 403|Forbidden")                                               { $s = T "e_403" }
    elseif ($m -match "Private video|members-only|Join this channel|confirm your age|age-restricted|inappropriate") { $s = T "f_private" }
    elseif ($m -match "not available in your country|blocked it in your country|geo")           { $s = T "e_geo" }
    elseif ($m -match "Video unavailable|has been removed|no longer available|account .* terminated|This video is not available") { $s = T "e_gone" }
    elseif ($m -match "Requested format is not available|Signature|nsig|n challenge")           { $s = T "f_sig" }
    elseif ($m -match "timed out|getaddrinfo|Connection (reset|refused|aborted)|Unable to download webpage|Network is unreachable") { $s = T "e_net" }
    else { $s = $m }
    if ($s.Length -gt 70) { $s = $s.Substring(0, 67) + "…" }
    return $s
}

# ---------- Per-file downloads, with the next files read ahead ----------
# A job with a known track list (one playlist link, opened in the preview) runs one yt-dlp per file. Reading a
# video's details (web page, player, signature) takes several seconds, so "readers" do that ahead of time for the
# next files (--skip-download --write-info-json) while others download; a download then starts at once from the
# saved details (--load-info-json). Each file is fetched through its own link with the playlist's title, uploader,
# id and the file's position written in, so it lands in the playlist folder with its number, exactly like a whole-
# list run, without loading the list page again for every song. "At once" limits the downloads; a file started on
# its own runs right away, beyond the limit.
$script:workers = New-Object System.Collections.ArrayList   # downloads running
$script:readers = New-Object System.Collections.ArrayList   # details being read ahead
$script:ready = New-Object 'System.Collections.Generic.Dictionary[object,string]'   # file -> its saved details
$script:archSet = New-Object 'System.Collections.Generic.HashSet[string]'          # ids in the history, at job start
$script:wJob = $null        # the current job, while it runs one yt-dlp per file
$script:toWorkers = $false  # the current job's single yt-dlp is being stopped to go on per file
$wTimer = New-Object Windows.Threading.DispatcherTimer
$wTimer.Interval = [TimeSpan]::FromMilliseconds(150)

function Get-ParLimit { Get-ParValue }

function Test-ParJob($job) {
    if (-not $job -or -not $job.ListUrl -or $job.Files.Count -eq 0 -or $job.Args -match '--max-downloads') { return $false }
    foreach ($x in $job.Files) { $n = 0; if (-not [int]::TryParse([string]$x.Num, [ref]$n) -or $n -lt 1) { return $false } }
    return $true
}

function Test-Working($f) {
    foreach ($w in $script:workers) { if ([object]::ReferenceEquals($w.File, $f)) { return $true } }
    return $false
}
function Test-Reading($f) {
    foreach ($r in $script:readers) { if ([object]::ReferenceEquals($r.File, $f)) { return $true } }
    return $false
}

# The job's arguments for one file: its position, the playlist's title / uploader / id written in (a value set from
# outside is text, so the number goes straight into the name pattern), without the link
function Get-DirectBase($job, $f) {
    $a = $job.Args; $a = $a.Substring(0, $a.LastIndexOf(" -- "))
    $n = [int]$f.Num
    $a = [regex]::Replace($a, '%\(playlist_index&\{:02d\}(.*?)\|\)s', { param($m) ("{0:D2}" -f $n) + $m.Groups[1].Value })
    $a = $a.Replace((Q "playlist_index:%(track_number)s"), (Q "$n%(none|)s:%(track_number)s"))
    $esc = { param($s) ([string]$s -replace '%', '%%' -replace ':', '\:') + "%(none|)s" }
    if ($job.ListTitle) { $a += " --parse-metadata " + (Q ((& $esc $job.ListTitle) + ":%(playlist_title)s")) }
    if ($job.ListUploader) { $a += " --parse-metadata " + (Q ((& $esc $job.ListUploader) + ":%(playlist_uploader)s")) }
    if ($job.ListUrl -match '[?&]list=([\w-]+)') { $a += " --parse-metadata " + (Q ((& $esc $Matches[1]) + ":%(playlist_id)s")) }
    return $a
}
function Get-DirectArgs($job, $f) {
    $site = $(if ($job.ListUrl -match 'music\.youtube\.com') { "https://music.youtube.com" } else { "https://www.youtube.com" })
    return (Get-DirectBase $job $f) + " --no-playlist -- " + (Q "$site/watch?v=$($f.Id)")
}
function Get-IdFilter($f) { "--match-filter " + (Q ("id~='^" + $f.Id + "$'")) }

# Read one file's details ahead (no history file here: reading must not mark it as downloaded)
function Start-Reader($job, $f) {
    $dir = Join-Path (Join-Path $job.Folder $ConvDirName) ".info"
    New-Item -ItemType Directory -Force $dir | Out-Null
    try { $di = Get-Item -LiteralPath (Join-Path $job.Folder $ConvDirName) -Force; $di.Attributes = $di.Attributes -bor [IO.FileAttributes]::Hidden } catch {}
    $info = Join-Path $dir ($f.Id + ".info.json")
    Remove-Item -LiteralPath $info -Force -ErrorAction SilentlyContinue
    # only the details: nothing recorded as downloaded, no file hand-over, no after-download commands
    $qs = '"(?:[^"\\]|\\.)*"'
    $a = (Get-DirectArgs $job $f).Replace("{FILTER}", (Get-IdFilter $f)) -replace " --download-archive $qs", '' -replace " --print-to-file $qs $qs", '' -replace " --exec $qs", ''
    $a = $a.Replace(" --no-playlist -- ", " --no-playlist --skip-download --write-info-json --no-write-playlist-metafiles -o " + (Q ("infojson:" + (Join-Path $dir $f.Id))) + " -- ")
    $r = @{ Job = $job; File = $f; Runner = (New-Object ProcRunner); Info = $info; Error = ""; Dropped = $false; Tag = "[" + $f.Num + "] " }
    $f.Info = T "reading"
    $r.Runner.Start($YtDlp, $a)
    [void]$script:readers.Add($r)
    $wTimer.Start()
}

function Close-Reader($r) {
    $f = $r.File; $job = $r.Job
    if ($r.Dropped) { return }
    if ($script:stopped) { if ($f.State -eq "waiting") { $f.Info = "" }; return }
    if ($r.Runner.ExitCode -eq 0 -and (Test-Path -LiteralPath $r.Info)) {
        $script:ready[$f] = $r.Info
        if ($f.State -eq "waiting") { $f.Info = T "f_ready" }
        return
    }
    Write-Log ($r.Tag + "[reader] exit " + $r.Runner.ExitCode)
    $f.Pct = 0; $f.Info = $(if ($r.Error) { Get-FriendlyError $r.Error } else { T "f_gone" }); Set-QFileState $job $f "failed"
}

function Drop-Ready($f) {
    if ($script:ready.ContainsKey($f)) { Remove-Item -LiteralPath $script:ready[$f] -Force -ErrorAction SilentlyContinue; [void]$script:ready.Remove($f) }
}

# Download one file: from its saved details when they were read ahead, otherwise through its own link
function Start-Worker($job, $f, [string]$mode = "") {
    if (-not $mode) { $mode = $(if ($script:ready.ContainsKey($f)) { "info" } else { "direct" }) }
    if ($mode -eq "info") { $wargs = (Get-DirectBase $job $f).Replace("{FILTER}", (Get-IdFilter $f)) + " --load-info-json " + (Q $script:ready[$f]) }
    else { $wargs = (Get-DirectArgs $job $f).Replace("{FILTER}", (Get-IdFilter $f)) }
    $w = @{ Job = $job; File = $f; Runner = (New-Object ProcRunner); Mode = $mode; Got = $false; Skip = $false
            Handed = $false; Dropped = $false; Error = ""; Size = ""; Tag = "[" + $f.Num + "] " }
    if ($f.State -ne "active") { Set-QFileState $job $f "active" }
    $f.Pct = 0; $f.Info = $(if ($mode -eq "info") { T "connecting" } else { T "reading" })
    $w.Runner.Start($YtDlp, $wargs)
    [void]$script:workers.Add($w)
    $wTimer.Start()
}

function Handle-WorkerLine($w, [string]$line) {
    $f = $w.File
    if ($line -match '^\[download\]\s+([\d\.]+)% of\s+~?\s*(\S+)(?:\s+at\s+(\S+))?') {
        $pct = [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)
        $w.Size = Format-Size $Matches[2]; $w.Got = $true
        $fi = "{0:0}%" -f $pct
        if ($Matches[3] -and $Matches[3] -notmatch "Unknown") { $fi += "  ·  " + (Format-Size $Matches[3]) }
        $f.Pct = $pct; $f.Info = $fi
        return   # progress of several files at once would flood the log
    }
    if ($line -match '^ERROR: (?:\[[\w:]+\] )?(?:[\w-]{11}: )?(.+)$') { $w.Error = $Matches[1] }
    elseif ($line -match '^\[download\] Destination: (.+)$') {
        $w.Got = $true; $f.Path = $Matches[1].Trim()
        if ($f.Title -eq $f.Id) { $f.Title = [IO.Path]::GetFileNameWithoutExtension($f.Path) -replace '\.f\d+$', '' -replace '\s*\[[\w-]{11}\]$', '' }
    }
    elseif ($line -match '^\[download\] [\w-]{11}:.* has already been recorded in the archive') { $w.Got = $true; $w.Skip = $true }
    elseif ($line -match '^\[download\] (.+) has already been downloaded') { $w.Got = $true; $w.Skip = $true; $f.Path = $Matches[1].Trim() }
    elseif ($line -match '^##PIPE "?([\w-]+)"?\s*$') { $w.Got = $true; $w.Handed = $true; Add-Handover $w.Job $Matches[1]; return }
    elseif ($line -match '^\[Exec\] Executing command: echo ##PIPE') { return }
    elseif ($line -match 'Sleeping ([\d\.]+) seconds') { $f.Info = T "pause" ([double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)) }
    elseif ($line -match '^\[Merger\] Merging formats into "(.+)"$' -or $line -match '^\[(?:ExtractAudio|VideoRemuxer)\].*Destination: (.+)$' -or $line -match '^\[ExtractAudio\] Not converting audio (.+); file is already') {
        $w.Got = $true; $f.Path = $Matches[1].Trim()
        $f.Info = $(if ($line -match '^\[ExtractAudio\]') { T "extracting" } else { T "merging" })
    }
    elseif ($line -match '^\[(EmbedThumbnail|Metadata)\]') { $f.Info = T "embedding" }
    Write-Log ($w.Tag + $line)
}

# A download ended: settle its file
function Close-Worker($w) {
    $f = $w.File; $job = $w.Job
    Write-Log ($w.Tag + "[worker] exit " + $w.Runner.ExitCode + ", " + $w.Mode + $(if ($w.Got) { ", found" } else { ", not found" }) + $(if ($w.Handed) { ", handed to conversion" }) + $(if ($w.Skip) { ", already had" }))
    if ($w.Dropped) { Drop-Ready $f; return }        # taken off the list while it ran
    if ($script:stopped) { $f.Pct = 0; $f.Info = ""; Set-QFileState $job $f "waiting"; return }
    $code = $w.Runner.ExitCode
    # saved details that no longer work (links expire after some hours): read it again through its own link
    if ($w.Mode -eq "info" -and -not $w.Handed -and -not ($code -eq 0 -and $w.Got)) { Drop-Ready $f; Start-Worker $job $f "direct"; return }
    Drop-Ready $f
    if ($w.Handed) { return }                        # downloaded: the background conversion finishes it
    if ($code -eq 0 -and $w.Got) {
        if ($w.Skip) { $f.Pct = 0; $f.Info = T "f_have"; Set-QFileState $job $f "skipped"; return }
        $f.Pct = 100; Set-FileSize $f
        Set-QFileState $job $f "done"; return
    }
    $why = $(if ($w.Error) { Get-FriendlyError $w.Error } elseif ($code -eq 0) { T "f_gone" } else { T "see_log" })
    $f.Pct = 0; $f.Info = $why; Set-QFileState $job $f "failed"
}

function Update-ParProgress {
    $job = $script:wJob; if (-not $job -or $job.Files.Count -eq 0) { return }
    $fin = 0; $part = 0.0
    foreach ($x in $job.Files) {
        if ($x.State -in @("done", "skipped", "failed", "deleted")) { $fin++ } elseif ($x.State -eq "active") { $part += $x.Pct / 100 }
    }
    $n = $job.Files.Count
    $ui.Prog.Value = [math]::Min(100, 100 * ($fin + $part) / $n)
    $ui.LblCount.Text = "$fin / $n"
    $run = @($script:workers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count
    $rd = @($script:readers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count
    $ui.LblTitle.Text = $job.Title
    $ui.LblStatus.Text = $(if ($run -and $rd) { T "par_status2" $run $rd } elseif ($run) { T "par_status" $run } elseif (Get-ConvPending) { T "conv_left" (Get-ConvPending) } else { T "reading" })
}

# Keep the current job moving: files started on their own first, downloads up to the limit, the next few files read
# ahead; finish the job when everything is settled
function Fill-Workers {
    $job = $script:wJob; if (-not $job) { return }
    if (-not $script:stopped) {
        $wait = @($job.Files | Where-Object { $_.State -eq "waiting" -and -not (Test-Working $_) })
        # already in the download history: nothing to read or download
        foreach ($f in $wait) { if ($script:archSet.Contains($f.Id) -and -not (Test-Reading $f)) { $f.Pct = 0; $f.Info = T "f_have"; Set-QFileState $job $f "skipped" } }
        $wait = @($wait | Where-Object { $_.State -eq "waiting" })
        foreach ($f in $wait) {
            if (-not $f.Forced) { continue }
            if ($script:ready.ContainsKey($f) -or -not (Test-Reading $f)) { Start-Worker $job $f }
        }
        $limit = Get-ParLimit
        $regular = @($script:workers | Where-Object { -not $_.File.Forced }).Count
        foreach ($f in $wait) {
            if ($regular -ge $limit) { break }
            if (-not $f.Forced -and $script:ready.ContainsKey($f) -and -not (Test-Working $f)) { Start-Worker $job $f; $regular++ }
        }
        # nothing ready and nothing reading yet (the very first file): download it straight away
        if ($regular -lt $limit -and -not @($script:readers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count) {
            $first = $wait | Where-Object { -not (Test-Working $_) -and -not $script:ready.ContainsKey($_) } | Select-Object -First 1
            if ($first -and -not @($script:workers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count) { Start-Worker $job $first; $regular++ }
        }
        # read ahead a few files beyond those downloading
        $ahead = [math]::Min(6, [math]::Max(2, $limit))
        $pending = @($script:readers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count + @($wait | Where-Object { $script:ready.ContainsKey($_) -and -not (Test-Working $_) }).Count
        foreach ($f in $wait) {
            if ($pending -ge $ahead) { break }
            if ((Test-Working $f) -or (Test-Reading $f) -or $script:ready.ContainsKey($f)) { continue }
            Start-Reader $job $f; $pending++
        }
    }
    if (@($script:workers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count) { return }
    if (@($script:readers | Where-Object { [object]::ReferenceEquals($_.Job, $job) }).Count) { return }
    if (-not $script:stopped -and @($job.Files | Where-Object { $_.State -eq "waiting" }).Count) { return }
    # all of its files are settled (some may still be converting in the background)
    $script:wJob = $null
    if ($script:stopped) { foreach ($x in @($job.Files)) { if ($x.State -eq "waiting") { $x.Info = "" } } }
    $ok = @($job.Files | Where-Object { $_.State -in @("done", "skipped", "active") }).Count
    $bad = @($job.Files | Where-Object { $_.State -eq "failed" }).Count
    Set-Busy $false
    Finish-Job $(if ($bad -and -not $ok) { 1 } else { 0 })
    if (-not $script:stopped) { Start-NextJob } else { Update-QueueUi }
}

function Start-ParJob($job) {
    $script:wJob = $job; $script:kind = "download"; $script:curFile = $null
    $script:archSet = New-Object 'System.Collections.Generic.HashSet[string]'
    if ($job.Args -match '--download-archive' -and (Test-Path -LiteralPath $Archive)) {
        try { foreach ($ln in [IO.File]::ReadAllLines($Archive)) { $k = $ln.IndexOf(" "); if ($k -gt 0) { [void]$script:archSet.Add($ln.Substring($k + 1).Trim()) } } } catch {}
    }
    Set-Busy $true
    Write-Log ((T "par_log" (Get-ParLimit)) + "`r`n" + "yt-dlp " + (Get-DirectArgs $job ([pscustomobject]@{ Num = "1"; Id = "ID" })) + "`r`n")
    Fill-Workers
    Update-ParProgress
}

$wTimer.Add_Tick({ try {
    foreach ($r in @($script:readers)) {
        $line = $null
        while ($r.Runner.Lines.TryDequeue([ref]$line)) { if ($line -match '^ERROR: (?:\[[\w:]+\] )?(?:[\w-]{11}: )?(.+)$') { $r.Error = $Matches[1]; Write-Log ($r.Tag + $line) } }
        if ($r.Runner.Running) { continue }
        $script:readers.Remove($r)
        Close-Reader $r
    }
    foreach ($w in @($script:workers)) {
        $line = $null
        while ($w.Runner.Lines.TryDequeue([ref]$line)) { Handle-WorkerLine $w $line }
        if ($w.Runner.Running) { continue }
        $script:workers.Remove($w)
        Close-Worker $w
    }
    Update-ParProgress
    Fill-Workers
    if ($script:workers.Count -eq 0 -and $script:readers.Count -eq 0) { $wTimer.Stop() }
 } catch { Write-TickError $_ } })
# "Start now" on a waiting file
function Start-FileNow($f) {
    $job = $script:queue | Where-Object { $_.Files.Contains($f) } | Select-Object -First 1
    if (-not $job -or $f.State -ne "waiting" -or (Test-Working $f)) { return }
    if (-not (Test-ParJob $job)) { $ui.LblStatus.Text = T "par_cant"; return }
    $f.Forced = $true
    if ([object]::ReferenceEquals($script:wJob, $job)) { Fill-Workers; return }
    if ([object]::ReferenceEquals($script:curJob, $job) -and $script:busy -and $script:kind -eq "download" -and $script:runner -and $script:runner.Running) {
        # one yt-dlp is going through the whole list: stop it and go on with one per file
        $script:toWorkers = $true; $ui.LblStatus.Text = T "q_applying"; $script:runner.Kill(); return
    }
    if (-not $script:busy) {
        # nothing running: this list goes now, starting with this file
        $i = $script:queue.IndexOf($job); if ($i -gt 0) { $script:queue.Move($i, 0) }
        $job.State = "waiting"; $script:stopped = $false
        Start-NextJob; return
    }
    # another list is running: this file goes right away anyway (its own list starts per file later and skips it)
    Start-Worker $job $f
}
# ---------- Background conversion (pipelined audio jobs) ----------
# For each finished download the download run prints "##PIPE <id> <file>". The files are converted one at a time
# by a second yt-dlp that reads the saved info json, while the download run is already reading the next video.
$script:convQ = New-Object 'System.Collections.Generic.Queue[object]'
$script:convs = New-Object System.Collections.ArrayList   # the conversions running now
# conversions are independent of the downloads and of each other: several run at once (one ffmpeg each)
$ConvMax = [math]::Max(1, [math]::Min(4, [Environment]::ProcessorCount - 1))
$convTimer = New-Object Windows.Threading.DispatcherTimer
$convTimer.Interval = [TimeSpan]::FromMilliseconds(250)

function Get-ConvPending { return $script:convQ.Count + $script:handWait.Count + $script:convs.Count }

# The file counters belong to the job shown in the files list
function Set-QFileState($job, $f, $state) {
    # (ReferenceEquals: -eq on a collection filters its items instead of comparing)
    if ($job -and [object]::ReferenceEquals($ui.FList.ItemsSource, $job.Files)) { Set-FileState $f $state } else { $f.State = $state }
}

function Show-ConvLeft {
    if (-not $script:busy -and $script:curJob -and (Get-ConvPending)) { $ui.LblStatus.Text = T "conv_left" (Get-ConvPending) }
}

# A download finished: mark it at once, then find its path in handover.tsv (yt-dlp may write that line a moment later)
$script:handWait = New-Object System.Collections.ArrayList
$handTimer = New-Object Windows.Threading.DispatcherTimer
$handTimer.Interval = [TimeSpan]::FromMilliseconds(300)

function Add-Handover($job, [string]$id) {
    if (-not $job -or -not $job.PostArgs) { return }
    foreach ($x in $job.Files) {
        if ($x.Id -eq $id) {
            if ($x -eq $script:curFile) { $script:curFile = $null }   # downloaded: the next video may start now
            $x.Pct = 100; $x.Info = T "conv_wait"
        }
    }
    [void]$script:handWait.Add(@{ Job = $job; Id = $id; Since = Get-Date })
    Resolve-Handover
}

function Resolve-Handover {
    foreach ($w in @($script:handWait)) {
        $file = Join-Path (Join-Path $w.Job.Folder $ConvDirName) $HandoverName
        $hit = $null
        if (Test-Path -LiteralPath $file) {
            try { $hit = [IO.File]::ReadAllLines($file, [Text.Encoding]::UTF8) | Where-Object { $_.StartsWith($w.Id + "`t") } | Select-Object -Last 1 } catch {}
        }
        if ($hit) {
            $script:handWait.Remove($w)
            Add-Conversion $w.Job $w.Id $hit.Substring($w.Id.Length + 1).Trim()
        } elseif (((Get-Date) - $w.Since).TotalSeconds -gt 30) {
            $script:handWait.Remove($w)
            Write-Log "[convert] $($w.Id): handover not found"
        }
    }
    if ($script:handWait.Count) { $handTimer.Start() } else { $handTimer.Stop() }
}
$handTimer.Add_Tick({ try { Resolve-Handover  } catch { Write-TickError $_ } })

function Add-Conversion($job, [string]$id, [string]$media, [string]$postArgs) {
    if (-not $postArgs -and $job) { $postArgs = $job.PostArgs }
    if (-not $postArgs) { return }
    $info = [IO.Path]::ChangeExtension($media, ".info.json")
    if (-not (Test-Path -LiteralPath $info)) { return }
    # a note next to the file, so a conversion cut short by closing the app is finished on the next start
    try { [IO.File]::WriteAllText([IO.Path]::ChangeExtension($media, ".convert.txt"), $postArgs) } catch {}
    if ($job) {
        $sd = Join-Path $job.Folder $ConvDirName
        try { $di = Get-Item -LiteralPath $sd -Force; if (-not ($di.Attributes -band [IO.FileAttributes]::Hidden)) { $di.Attributes = $di.Attributes -bor [IO.FileAttributes]::Hidden } } catch {}
    }
    $f = $null
    if ($job) { foreach ($x in $job.Files) { if ($x.Id -eq $id) { $f = $x; break } } }
    if ($f) {
        if ($f -eq $script:curFile) { $script:curFile = $null }   # downloaded: the next video may start now
        if ($f.State -ne "active") { Set-QFileState $job $f "active" }
        $f.Pct = 100; $f.Info = T "conv_wait"
    }
    $script:convQ.Enqueue(@{ Job = $job; File = $f; Id = $id; Info = $info; Media = $media; Args = $postArgs.Replace("{INFO}", (Q $info)) })
    Start-NextConversion
}

function Start-NextConversion {
    while ($script:convs.Count -lt $ConvMax -and $script:convQ.Count -gt 0) {
        $c = $script:convQ.Dequeue()
        $c.Runner = New-Object ProcRunner
        $c.Runner.Start($YtDlp, $c.Args)
        [void]$script:convs.Add($c)
        if ($c.File) { $c.File.Info = T "extracting" }
    }
    Show-ConvLeft
    if ($script:convs.Count) { $convTimer.Start() }
}

$convTimer.Add_Tick({ try {
    if ($script:convs.Count -eq 0) { $convTimer.Stop(); return }
    $ended = $false
    foreach ($c in @($script:convs)) {
        $line = $null
        while ($c.Runner.Lines.TryDequeue([ref]$line)) {
            if ($line -match '^\[MoveFiles\] Moving file ".+" to "(.+)"$') { $c.Final = $Matches[1] }
            elseif ($line -match '^\[(EmbedThumbnail|Metadata)\]' -and $c.File) { $c.File.Info = T "embedding" }
            elseif ($line -match '^ERROR: (?:\[[\w:]+\] )?(?:[\w-]{11}: )?(.+)$') { $c.Error = $Matches[1] }
        }
        if ($c.Runner.Running) { continue }
        $script:convs.Remove($c); $ended = $true
        Complete-Conversion $c
    }
    if (-not $ended) { return }
    if ($script:convs.Count -eq 0) { $convTimer.Stop() }
    Start-NextConversion
    # the queue had nothing left but conversions: now it's really finished (unless the user pressed Stop)
    if (-not (Get-ConvPending) -and -not $script:busy -and -not $script:stopped) { Start-NextJob }
    Update-QueueUi
 } catch { Write-TickError $_ } })

$script:sizeLater = New-Object System.Collections.ArrayList
$sizeTimer = New-Object Windows.Threading.DispatcherTimer
$sizeTimer.Interval = [TimeSpan]::FromSeconds(2)
$sizeTimer.Add_Tick({ try {
    $sizeTimer.Stop()
    foreach ($x in @($script:sizeLater)) { $script:sizeLater.Remove($x); Set-FileSize $x.F $x.Try }
 } catch { Write-TickError $_ } })
function Set-FileSize($f, [int]$try = 0) {
    $f.Path = Get-LivePath $f.Path $f.Id
    $n = $(try { (Get-Item -LiteralPath $f.Path -ErrorAction Stop).Length } catch { 0 })
    if ($n -ge 64KB -or $try -ge 3) { $f.Info = $(if ($n) { "{0:0.0} MB" -f ($n / 1MB) } else { "" }); return }
    # still being renamed or written: look again shortly
    [void]$script:sizeLater.Add(@{ F = $f; Try = $try + 1 }); $sizeTimer.Start()
}

function Complete-Conversion($c) {
    $f = $c.File
    if ($c.Runner.ExitCode -eq 0) {
        # the info json, the note and anything yt-dlp left behind (e.g. a file it didn't move because it already existed)
        $stem = [IO.Path]::Combine([IO.Path]::GetDirectoryName($c.Media), [IO.Path]::GetFileNameWithoutExtension($c.Media))
        Get-ChildItem -LiteralPath ([IO.Path]::GetDirectoryName($c.Media)) -Force -File -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName.StartsWith($stem + ".") } | Remove-Item -Force -ErrorAction SilentlyContinue
        if ($f) {
            # the duplicate-name step may have renamed it (the map knows the new name)
            if ($c.Final) { $f.Path = $c.Final }
            Set-FileSize $f
            Set-QFileState $c.Job $f "done"
        }
    } else {
        $why = $(if ($c.Error) { Get-FriendlyError $c.Error } else { T "conv_fail" })
        if ($f) { $f.Info = $why; $f.Pct = 0; Set-QFileState $c.Job $f "failed" }
        Write-Log ("[convert] " + $why)
        # the download run already put it in the history: take it out again, so the next try downloads it
        if ($c.Id -and (Test-Path -LiteralPath $Archive)) {
            try {
                $keep = [IO.File]::ReadAllLines($Archive, [Text.Encoding]::UTF8) | Where-Object { $_ -notmatch ("^\S+ " + [regex]::Escape($c.Id) + "$") }
                [IO.File]::WriteAllLines($Archive, [string[]]@($keep))
            } catch {}
        }
    }
}

# Conversions cut short last time (the app was closed): finish them now
function Resume-Conversions {
    $sd = Join-Path $ui.LblFolder.Text $ConvDirName
    if (-not (Test-Path -LiteralPath $sd)) { return }
    foreach ($note in @(Get-ChildItem -LiteralPath $sd -Recurse -Force -File -Filter *.convert.txt -ErrorAction SilentlyContinue)) {
        $stem = $note.FullName.Substring(0, $note.FullName.Length - ".convert.txt".Length)
        $media = Get-ChildItem -LiteralPath $note.DirectoryName -Force -File -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName.StartsWith($stem + ".") -and $_.Name -notmatch '\.(info\.json|convert\.txt|part|ytdl|webp|jpg|png)$' } | Select-Object -First 1
        if ($media) { Add-Conversion $null "" $media.FullName ([IO.File]::ReadAllText($note.FullName)) }
    }
}

# Quiet "yt-dlp -U" on start, in its own runner so it can never collide with a download
$updTimer = New-Object Windows.Threading.DispatcherTimer
$updTimer.Interval = [TimeSpan]::FromMilliseconds(500)
function Start-SilentUpdate {
    $script:updRunner = New-Object ProcRunner
    $script:updRunner.Start($YtDlp, "-U")
    $updTimer.Start()
}
$updTimer.Add_Tick({ try {
    $line = $null
    while ($script:updRunner.Lines.TryDequeue([ref]$line)) {
        if ($line -match 'yt-dlp|stable|nightly|Updat|version' -and $line -match '(\d{4}\.\d{2}\.\d{2}(\.\d+)?)') { $ui.LblVer.Text = "yt-dlp " + $Matches[1] }
    }
    if (-not $script:updRunner.Running) { $updTimer.Stop(); Resume-Conversions }
 } catch { Write-TickError $_ } })

# Get the missing tools (yt-dlp, FFmpeg, Deno) in a child process so the window stays responsive
function Start-Setup($then) {
    if ($script:busy) {
        # already at it: go on with the latest wish when it's done. Downloads running: they must not be disturbed.
        if ($script:kind -eq "setup") { if ($then) { $script:onDone = $then } } elseif ($then) { & $then }
        return
    }
    Show-Progress (T "prep") (T "prep_sub")
    Start-Runner "powershell.exe" ("-NoProfile -ExecutionPolicy Bypass -File " + (Q $GetTools) + " -Tools " + (Q $Tools)) "setup" $then
}

function Start-Download {
    # @() keeps a single link as a list; otherwise $urls[0] would be its first letter
    $urls = @(Get-Urls)
    if ($urls.Count -eq 0) {
        $ui.TxtUrls.Focus() | Out-Null
        $ui.UrlHint.Text = T "url_need"; $ui.UrlHint.Foreground = $Red
        return
    }
    # Playlist preview: download only the ticked videos
    $filterIds = $null; $total = 0; $title = ""; $sel = @(); $radio = Test-Radio
    $lists = Get-ListLinks
    $loaded = $script:plItems.Count -gt 0 -and -not $script:plLoading -and $script:plKey -eq ($lists -join "|")
    $unread = $lists.Count -gt 0 -and -not $loaded -and -not $script:plLoading
    # a list link is read first (the button says so); a song opened inside a list downloads right away
    if ($unread -and -not (Test-AllFocus $lists)) { $script:plRetried = $false; Start-PlaylistLoad; if ($script:plLoading) { $script:plAutoGo = $true; Update-PlInfo }; return }
    if ($unread) { $script:plFocus = @{}; foreach ($u in $lists) { if ($u -match '[?&]v=([\w-]{11})') { $script:plFocus[$Matches[1]] = $true } } }
    if ($loaded) {
        $sel = @($script:plItems | Where-Object { $_.Selected })
        if ($sel.Count -eq 0) { $ui.PlInfo.Text = T "pl_none_sel"; $ui.PlInfo.Foreground = $Red; return }
        # Autoplay has to run file by file, because reading the mix again gives other songs. --max-downloads would
        # prevent that, so its limit is applied here.
        $max = Get-Chip $ui.PnlMax
        if ($radio -and $max) { $sel = @($sel | Select-Object -First ([int]$max)) }
    }
    # Only the pasted song(s) of a list link wanted (or the list is still loading)?
    # Then drop list= from the link: yt-dlp fetches just that video instead of paging the whole list.
    $focusOnly = $script:plFocus.Count -gt 0 -and (
        ($script:plLoading) -or ($unread) -or
        ($loaded -and -not @($sel | Where-Object { -not $script:plFocus.ContainsKey($_.Id) }).Count))
    # A whole playlist still loading: wait for the list so the user sees (and can untick) what comes
    if ($script:plLoading -and -not $focusOnly) { $script:plAutoGo = -not $script:plAutoGo; Update-PlInfo; return }
    if ($focusOnly) {
        $urls = @($urls | ForEach-Object { if ((Test-ListUrl $_) -and $_ -match '[?&]v=[\w-]{11}') { ($_ -replace '([?&])(list|index|start_radio|pp)=[^&]*', '$1' -replace '&{2,}', '&' -replace '[?&]+$', '' -replace '\?&', '?') } else { $_ } })
        $sel = @()
    }
    elseif ($loaded) {
        $ui.ChkPl.IsChecked = $true
        $total = $sel.Count
        if ($radio -or $sel.Count -lt $script:plItems.Count) {
            $single = @($urls | Where-Object { -not (Test-ListUrl $_) } | ForEach-Object { if ($_ -match '(?:v=|youtu\.be/|shorts/)([\w-]{11})') { $Matches[1] } })
            $filterIds = @($sel | ForEach-Object { $_.Id }) + $single
        }
        $title = $(if ($sel.Count -eq 1) { $sel[0].Title } else { $ui.PlTitle.Text })
    }
    Save-Cfg
    # Snapshot everything into a job — later setting changes don't affect it
    $job = New-Object QJob
    $job.Args = Build-Args $urls
    if ($radio) { $job.Args = $job.Args -replace '--max-downloads \d+ ?', '' }
    $job.PostArgs = $script:lastPostArgs
    $job.Keep = $filterIds
    $job.ListUrl = $(if ($loaded -and -not $focusOnly -and $urls.Count -eq 1 -and (Test-ListUrl $urls[0])) { $urls[0] } else { $null })
    $job.ListTitle = $(if ($job.ListUrl -and $sel.Count) { [string]$sel[0].Playlist } else { $null })
    $job.ListUploader = $(if ($job.ListUrl -and $sel.Count) { [string]$sel[0].PlUploader } else { $null })
    $job.Folder = $ui.LblFolder.Text
    $job.Total = $total
    $job.Format = Get-FormatSummary
    $job.Named = [bool]$title
    $job.Title = $(if ($title) { $title } elseif ($urls.Count -gt 1) { T "queued" $urls.Count } else { $urls[0] -replace '^https?://(www\.)?', '' })
    $job.Detail = $job.Format + $(if ($total -gt 1) { "  ·  " + (T "q_videos" $total) } else { "" })
    # The ticked videos are known up front: list them as waiting
    foreach ($it in $sel) {
        $qf = New-Object QFile; $qf.Id = $it.Id; $qf.Title = $it.Title; $qf.Num = $it.Num; $qf.Info = $it.Duration
        $job.Files.Add($qf)
    }
    $script:queue.Add($job)
    # Ready for the next link right away
    $ui.TxtUrls.Clear(); Clear-Playlist
    Update-QueueUi
    Start-NextJob
}

# ---------- Events ----------
$ui.TxtUrls.Add_TextChanged({
    $ui.UrlHint.Visibility = $(if ($ui.TxtUrls.Text.Length -gt 0) { "Collapsed" } else { "Visible" })
    $ui.UrlHint.Text = T "url_hint"; $ui.UrlHint.Foreground = $Gray
    # A YouTube Music link almost always means "I want the song" — switch to audio
    if ($ui.TxtUrls.Text -match 'music\.youtube\.com' -and -not $script:musicSwitched) {
        $ui.RbAudio.IsChecked = $true; $script:musicSwitched = $true
    }
    if ($ui.TxtUrls.Text -notmatch 'music\.youtube\.com') { $script:musicSwitched = $false }
    Update-RadioUi
    $plDebounce.Stop(); $plDebounce.Start()   # a list link is read as soon as typing settles
})
$ui.BtnPaste.Add_Click({
    $t = [Windows.Clipboard]::GetText().Trim()
    if ($t) { if ($ui.TxtUrls.Text.Trim()) { $ui.TxtUrls.AppendText("`r`n" + $t) } else { $ui.TxtUrls.Text = $t } }
})
$ui.BtnClear.Add_Click({ $ui.TxtUrls.Clear(); Clear-Playlist })

# ---------- Links from drag and drop and from the clipboard ----------
$LinkRx = 'https?://(?:www\.|m\.|music\.)?(?:youtube\.com|youtu\.be)/[^\s"<>]+'
function Add-Links([string]$text) {
    $links = @([regex]::Matches([string]$text, $LinkRx) | ForEach-Object { $_.Value } | Select-Object -Unique)
    if (-not $links.Count) { return $false }
    $have = $ui.TxtUrls.Text
    $new = @($links | Where-Object { -not $have.Contains($_) })
    if ($new.Count) {
        $add = $new -join "`r`n"
        if ($have.Trim()) { $ui.TxtUrls.AppendText("`r`n" + $add) } else { $ui.TxtUrls.Text = $add }
    }
    Set-Tab "Dl"
    $true
}
function Get-DropText($data) {
    foreach ($fmt in "UniformResourceLocatorW", "UnicodeText", "Text") {
        if ($data.GetDataPresent($fmt)) {
            $v = $data.GetData($fmt)
            if ($v -is [IO.MemoryStream]) { $v = [Text.Encoding]::Unicode.GetString($v.ToArray()).TrimEnd([char]0) }
            if ($v) { return [string]$v }
        }
    }
    ""
}
$win.AllowDrop = $true
$win.Add_PreviewDragOver({
    param($s, $e)
    $e.Effects = $(if ((Get-DropText $e.Data) -match $LinkRx) { "Copy" } else { "None" })
    $e.Handled = $true
})
$win.Add_PreviewDrop({ param($s, $e) if (Add-Links (Get-DropText $e.Data)) { $e.Handled = $true } })

# A link copied while the app was in the background is filled in when you come back (only into an empty box)
$script:lastClip = ""
$win.Add_Activated({
    try { $c = [Windows.Clipboard]::GetText().Trim() } catch { return }
    if ($c -and $c -ne $script:lastClip -and $c -match "^$LinkRx$" -and -not $ui.TxtUrls.Text.Trim() -and -not $ui.PageSet.IsVisible) {
        $ui.TxtUrls.Text = $c
    }
    $script:lastClip = $c
})

# ---------- Taskbar progress and Windows notifications ----------
$win.TaskbarItemInfo = New-Object Windows.Shell.TaskbarItemInfo
$ui.Prog.Add_ValueChanged({ $win.TaskbarItemInfo.ProgressValue = $ui.Prog.Value / 100 })
# An installed copy shows a real Windows notification under its own name and icon (its Start menu shortcut
# registers the app id); clicking it opens the download folder. The old tray balloon is the fallback: Windows
# always labels that one with the process ("Windows PowerShell").
function Show-Toast([string]$title, [string]$text, [string]$folder) {
    if (-not (Test-Path (Join-Path $Root "uninstall.exe"))) { return $false }
    try {
        [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
        [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
        $e = { param($s) [Security.SecurityElement]::Escape([string]$s) }
        $launch = $(if ($folder -and (Test-Path -LiteralPath $folder)) { " activationType=`"protocol`" launch=`"" + (& $e ([Uri]$folder).AbsoluteUri) + "`"" } else { "" })
        $logo = Join-Path $Root "logo.png"
        $img = $(if (Test-Path -LiteralPath $logo) { "<image placement=`"appLogoOverride`" src=`"" + (& $e ([Uri]$logo).AbsoluteUri) + "`"/>" } else { "" })
        $lines = (($text -split "`n") | ForEach-Object { "<text>" + (& $e $_) + "</text>" }) -join ""
        $x = New-Object Windows.Data.Xml.Dom.XmlDocument
        $x.LoadXml("<toast$launch><visual><binding template=`"ToastGeneric`">$img<text>" + (& $e $title) + "</text>$lines</binding></visual></toast>")
        [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("YTDownloader2027").Show((New-Object Windows.UI.Notifications.ToastNotification $x))
        return $true
    } catch { return $false }
}
function Show-Notice([string]$title, [string]$text, [string]$folder) {
    if (Show-Toast $title $text $folder) { return }
    try {
        if (-not $script:notice) {
            $script:notice = New-Object System.Windows.Forms.NotifyIcon
            $script:notice.Icon = New-Object System.Drawing.Icon (Join-Path $Root "logo.ico")
            $script:notice.Text = "YT Downloader 2027"
            # Clicking the notification brings the window back on the Queue tab; the tray icon only lives as long as it
            $script:notice.Add_BalloonTipClicked({
                $script:notice.Visible = $false
                if ($win.WindowState -eq "Minimized") { $win.WindowState = "Normal" }
                $win.Activate(); $ui.TabQueue.IsChecked = $true
            })
            $script:notice.Add_BalloonTipClosed({ $script:notice.Visible = $false })
        }
        $script:notice.Visible = $true
        # No standard icon: the notification then shows the app's own icon instead of the blue "i"
        $script:notice.ShowBalloonTip(6000, $title, $text, [System.Windows.Forms.ToolTipIcon]::None)
    } catch {}
}

# ---------- New app version on GitHub ----------
# Asked at start and again every two hours while the app stays open, in the background. Clicking the pill downloads the new setup, checks its SHA-256 against the
# digest GitHub publishes for it, runs it quietly (it keeps the install's place, scope and settings; an install for
# everyone asks for administrator permission) and the setup starts the new version. A portable or source copy only
# opens the release page.
$script:relTask = $null; $script:rel = $null; $script:updDl = $null; $script:updWanted = $false
$relTimer = New-Object Windows.Threading.DispatcherTimer
$relTimer.Interval = [TimeSpan]::FromMilliseconds(700)
function Start-ReleaseCheck {
    if ($RepoSlug -match '@' -or $script:updDl -or ($script:relTask -and -not $script:relTask.IsCompleted)) { return }
    try {
        $wc = New-Object Net.WebClient
        $wc.Headers.Add("User-Agent", "YT-Downloader-2027")
        $script:relTask = $wc.DownloadStringTaskAsync("https://api.github.com/repos/$RepoSlug/releases/latest")
        $relTimer.Start()
    } catch {}
}
$relTimer.Add_Tick({ try {
    if (-not $script:relTask -or -not $script:relTask.IsCompleted) { if (-not $script:relTask) { $relTimer.Stop() }; return }
    $relTimer.Stop()
    if ($script:relTask.Status -ne "RanToCompletion") { return }
    try {
        $r = $script:relTask.Result | ConvertFrom-Json
        $latest = ([string]$r.tag_name).TrimStart("v")
        if ([version]$latest -gt [version]$AppVersion) {
            $asset = @($r.assets) | Where-Object { $_.name -like "*Setup.exe" } | Select-Object -First 1
            $script:rel = @{ Version = $latest; Page = [string]$r.html_url; Url = [string]$asset.browser_download_url; Size = [long]$asset.size; Digest = [string]$asset.digest }
            $ui.AppUpdText.Text = T "app_new" $latest
            $ui.BtnAppUpd.ToolTip = T "app_upd_tip"
            $ui.BtnAppUpd.Visibility = "Visible"
        }
    } catch {}
 } catch { Write-TickError $_ } })
Start-ReleaseCheck
$relRecheck = New-Object Windows.Threading.DispatcherTimer
$relRecheck.Interval = [TimeSpan]::FromHours(2)
$relRecheck.Add_Tick({ try { Start-ReleaseCheck  } catch { Write-TickError $_ } })
$relRecheck.Start()

$appUpdTimer = New-Object Windows.Threading.DispatcherTimer
$appUpdTimer.Interval = [TimeSpan]::FromMilliseconds(300)

function Stop-AppUpdate([string]$why) {
    $appUpdTimer.Stop(); $script:updDl = $null
    $ui.AppUpdText.Text = T "app_upd_fail"
    if ($script:rel) { Start-Process $script:rel.Page }
}

function Start-AppUpdate {
    $r = $script:rel
    if (-not $r -or $script:updDl) { return }
    # only an installed copy updates itself (the setup puts uninstall.exe next to the app)
    if (-not $r.Url -or -not (Test-Path (Join-Path $Root "uninstall.exe"))) { Start-Process $r.Page; return }
    if ($script:busy -or (Get-ConvPending)) { $script:updWanted = $true; $ui.AppUpdText.Text = T "app_upd_busy"; return }
    $script:updWanted = $false
    $dst = Join-Path $env:TEMP ("YTDownloader2027-Setup-" + $r.Version + ".exe")
    Remove-Item -LiteralPath $dst -Force -ErrorAction SilentlyContinue
    $wc = New-Object Net.WebClient
    $wc.Headers.Add("User-Agent", "YT-Downloader-2027")
    try { $task = $wc.DownloadFileTaskAsync([Uri]$r.Url, $dst) } catch { Stop-AppUpdate $_.Exception.Message; return }
    $script:updDl = @{ Task = $task; Path = $dst }
    $ui.AppUpdText.Text = T "app_upd_dl" 0
    $appUpdTimer.Start()
}

$appUpdTimer.Add_Tick({ try {
    $d = $script:updDl; if (-not $d) { $appUpdTimer.Stop(); return }
    if (-not $d.Task.IsCompleted) {
        $got = $(try { (Get-Item -LiteralPath $d.Path -ErrorAction Stop).Length } catch { 0 })
        $ui.AppUpdText.Text = T "app_upd_dl" ([math]::Min(99, [int](100 * $got / [math]::Max(1, $script:rel.Size))))
        return
    }
    $appUpdTimer.Stop()
    if ($d.Task.Status -ne "RanToCompletion") { Stop-AppUpdate "download failed"; return }
    # never run a setup that isn't byte for byte the one published on GitHub
    if ($script:rel.Digest -match '^sha256:([0-9a-fA-F]{64})$') {
        if ((Get-FileHash -LiteralPath $d.Path -Algorithm SHA256).Hash -ne $Matches[1]) {
            Remove-Item -LiteralPath $d.Path -Force -ErrorAction SilentlyContinue
            Stop-AppUpdate "checksum mismatch"; return
        }
    }
    if ($script:busy -or (Get-ConvPending)) { $script:updDl = $null; $script:updWanted = $true; $ui.AppUpdText.Text = T "app_upd_busy"; return }
    $ui.AppUpdText.Text = T "app_upd_inst"
    try { Start-Process -FilePath $d.Path -ArgumentList "/quiet /launch" } catch { Stop-AppUpdate $_.Exception.Message; return }
    $script:closeOk = $true; $win.Close()
 } catch { Write-TickError $_ } })
$ui.BtnAppUpd.Add_Click({ Start-AppUpdate })
$ui.BtnBrowse.Add_Click({
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.SelectedPath = $ui.LblFolder.Text; $d.Description = T "pick_folder"
    if ($d.ShowDialog() -eq "OK") { $ui.LblFolder.Text = $d.SelectedPath; Save-Cfg }
})
$ui.BtnOpen.Add_Click({ New-Item -ItemType Directory -Force $ui.LblFolder.Text | Out-Null; Start-Process explorer.exe $ui.LblFolder.Text })
$ui.BtnCheck.Add_Click({ Start-AccountCheck })
# ---------- Problem reports ----------
# Nothing is sent by itself. Mistakes in the app's own code that nothing handled (in a timer, a button, anything
# that would have stopped a timer or closed the app) are kept in errors.log in the user data folder. "Report a
# problem" opens a new GitHub issue in the browser, filled in with the version, the main settings, the last errors and the end of the details log, with personal folder and account
# names taken out; the person sees all of it and decides whether to submit. Each new issue notifies the developer.
$ErrLog = Join-Path $DataDir "errors.log"
$script:errKeys = New-Object 'System.Collections.Generic.HashSet[string]'   # each mistake once per session
$script:errNew = $false

# a mistake inside a timer would stop that timer for good (downloads would look stuck): write it down and go on
function Write-TickError($err) {   # (also any other unhandled mistake that carries its script line)
    try {
        $ii = $err.InvocationInfo; $msg = ([string]$err.Exception.Message -replace '\s+', ' ').Trim()
        $key = "$($ii.ScriptLineNumber)|$msg"
        if ($script:errKeys.Add($key)) { Add-ErrLog ("line " + $ii.ScriptLineNumber + ": " + $msg + "  <<  " + ([string]$ii.Line).Trim()) }
    } catch {}
}
function Hide-Personal([string]$s) {
    if (-not $s) { return "" }
    foreach ($p in @($env:USERPROFILE, $env:LOCALAPPDATA, $env:APPDATA) | Where-Object { $_ }) { $s = [regex]::Replace($s, [regex]::Escape($p), "%USERPROFILE%", "IgnoreCase") }
    foreach ($w in @($env:USERNAME, $env:COMPUTERNAME, $env:USERDOMAIN) | Where-Object { $_ -and $_.Length -ge 3 }) { $s = [regex]::Replace($s, "(?<![\w])" + [regex]::Escape($w) + "(?![\w])", "<user>", "IgnoreCase") }
    $s = [regex]::Replace($s, '(?i)((?:SAPISID|APISID|HSID|SSID|SID|LOGIN_INFO|__Secure-[\w-]+)\s*[=\t ]\s*)\S+', '$1<hidden>')
    $s = [regex]::Replace($s, '[\w.+-]+@[\w-]+\.[\w.-]+', '<email>')
    return $s
}

function Add-ErrLog([string]$text) {
    try {
        if ((Test-Path -LiteralPath $ErrLog) -and (Get-Item -LiteralPath $ErrLog).Length -gt 256KB) {
            $keep = [IO.File]::ReadAllLines($ErrLog); [IO.File]::WriteAllLines($ErrLog, $keep[[int]($keep.Count / 2)..($keep.Count - 1)])
        }
        [IO.File]::AppendAllText($ErrLog, ((Get-Date).ToString("yyyy-MM-dd HH:mm:ss") + "  " + $AppVersion + "  " + $text + "`r`n"), [Text.Encoding]::UTF8)
    } catch {}
    $script:errNew = $true; Update-ReportLink
}

function Update-ReportLink {
    $ui.ReportText.Text = $(if ($script:errNew) { T "report_err" } else { T "report" })
    $ui.BtnReport.Foreground = $(if ($script:errNew) { New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(0xF2, 0xB8, 0x4B)) } else { $null })
    if (-not $script:errNew) { $ui.BtnReport.ClearValue([Windows.Controls.Control]::ForegroundProperty) }
}

function Open-ProblemReport {
    $yv = "?"
    try { if (Test-Path -LiteralPath $YtDlp) { $yv = ((& $YtDlp --version) | Select-Object -First 1).Trim() } } catch {}
    $os = [Environment]::OSVersion.Version.ToString()
    $where = $(if (Test-Path (Join-Path $Root "portable")) { "portable" } elseif (Test-Path (Join-Path $Root "uninstall.exe")) { "installed" } else { "run from source" })
    $set = "mode " + $cfg.Mode + " · video " + $cfg.VideoFmt + " " + $cfg.VideoQ + " · audio " + $cfg.AudioFmt + " " + $cfg.AudioQ + " · at once " + (Get-ParValue) + " · protection " + $cfg.Protection + " · signed in " + $(if ($cfg.Cookies -or $cfg.CookieFile) { "yes" } else { "no" }) + " · history " + $cfg.Archive + " · language " + $cfg.Lang
    $errs = ""
    if (Test-Path -LiteralPath $ErrLog) { try { $errs = (@([IO.File]::ReadAllLines($ErrLog, [Text.Encoding]::UTF8)) | Select-Object -Last 12) -join "`n" } catch {} }
    $failed = @($script:queue | ForEach-Object { $j = $_; $_.Files | Where-Object { $_.State -eq "failed" } | ForEach-Object { "$($j.Title) / $($_.Title): $($_.Info)" } }) + @($script:queue | Where-Object { $_.State -eq "failed" } | ForEach-Object { "$($_.Title): $($_.Detail)" }) | Select-Object -Last 10
    $log = @(($ui.TxtLog.Text -split "`r?`n") | Where-Object { $_ -notmatch '^\s*$' }) | Select-Object -Last 60
    $fence = '```'
    $head = "**What happened?**`n<!-- Describe what you did and what went wrong. -->`n`n`n" +
            "**App** $AppVersion ($where) · **yt-dlp** $yv · **Windows** $os`n**Settings** $set`n"
    $tail = ""
    if ($errs) { $tail += "`n**App errors**`n$fence`n$errs`n$fence`n" }
    if ($failed.Count) { $tail += "`n**Failed downloads**`n$fence`n" + ($failed -join "`n") + "`n$fence`n" }
    $full = Hide-Personal ($head + $tail + $(if ($log.Count) { "`n**Details log (end)**`n$fence`n" + ($log -join "`n") + "`n$fence`n" }))
    # a link can hold only so much: drop log lines from the top until it fits, the full text goes to the clipboard
    $title = $(if ($script:errNew) { "App error in $AppVersion" } else { "Problem in $AppVersion" })
    $base = "https://github.com/$RepoSlug/issues/new?title=" + [Uri]::EscapeDataString($title) + "&body="
    $body = $full; $n = $log.Count
    while (($base.Length + [Uri]::EscapeDataString($body).Length) -gt 7000 -and $n -gt 0) {
        $n = [math]::Max(0, $n - 10)
        $body = Hide-Personal ($head + $tail + $(if ($n) { "`n**Details log (end)**`n$fence`n" + (($log | Select-Object -Last $n) -join "`n") + "`n$fence`n" }))
    }
    if (($base.Length + [Uri]::EscapeDataString($body).Length) -gt 7000) { $body = $body.Substring(0, [math]::Min($body.Length, 2500)) }
    try { [Windows.Clipboard]::SetText($full) } catch {}
    Start-Process ($base + [Uri]::EscapeDataString($body))
    $ui.LblStatus.Text = T "report_sent"
    $script:errNew = $false; Update-ReportLink
}

$ui.BtnReport.ToolTip = T "report_tip"
$ui.BtnReport.Add_Click({ $ui.BtnReport.IsChecked = $false; Open-ProblemReport })
# anything that would have closed the app is written down and the app keeps running
$win.Dispatcher.Add_UnhandledException({
    param($s, $e)
    $x = $e.Exception; while ($x.InnerException -and -not $x.ErrorRecord) { $x = $x.InnerException }
    if ($x.ErrorRecord -and $x.ErrorRecord.InvocationInfo) { Write-TickError $x.ErrorRecord }
    else { Add-ErrLog ("crash avoided: " + (([string]$x.Message) -replace '\s+', ' ') + "  <<  " + ((([string]$x.StackTrace) -split "`n" | Select-Object -First 2 | ForEach-Object { $_.Trim() }) -join " / ")) }
    $e.Handled = $true
})
# the app closed on an error last time
$CrashFlag = Join-Path $DataDir "crashed.flag"
if (Test-Path -LiteralPath $CrashFlag) { Remove-Item -LiteralPath $CrashFlag -Force -ErrorAction SilentlyContinue; $script:errNew = $true }
Update-ReportLink
$ui.TglLog.Add_Click({
    $open = $ui.TxtLog.Visibility -ne "Visible"
    $ui.TxtLog.Visibility = $(if ($open) { "Visible" } else { "Collapsed" })
    $ui.LogToggleText.Text = $(if ($open) { T "hide_log" } else { T "show_log" })
})
$ui.BtnGo.Add_Click({ if (Test-ToolsReady) { Start-Download } else { Start-Setup { Start-Download } } })
$ui.BtnStop.Add_Click({
    if ($script:runner -and $script:runner.Running) { $script:stopped = $true; $script:runner.Kill() }
    if ($script:workers.Count -or $script:readers.Count) { $script:stopped = $true; foreach ($w in @($script:workers) + @($script:readers)) { $w.Runner.Kill() } }
})
$ui.BtnResume.Add_Click({
    foreach ($j in $script:queue) { if ($j.State -eq "stopped") { $j.State = "waiting"; $j.Detail = $j.Format } }
    $script:stopped = $false; Start-NextJob
})
$ui.BtnClearDone.Add_Click({
    foreach ($j in @($script:queue | Where-Object { $_.State -in @("done", "failed") })) { [void]$script:queue.Remove($j); Close-JobFiles $j }
    Update-QueueUi
})
$ui.BtnUpdate.Add_Click({
    if (-not (Test-Path $YtDlp)) { Start-Setup $null; return }
    $ui.TxtLog.Clear(); Show-Progress (T "upd_run") (T "upd_sub"); $ui.Prog.Value = 50
    Start-Runner $YtDlp "-U" "update" $null
})
$ui.BtnMin.Add_Click({ $win.WindowState = "Minimized" })
$ui.BtnClose.Add_Click({ $win.Close() })
# Maximize = fill the work area exactly (taskbar stays visible, nothing spills off-screen)
$script:isMax = $false; $script:restore = $null
function Switch-Maximize {
    $wa = [Windows.SystemParameters]::WorkArea
    if ($script:isMax) {
        $r = $script:restore
        $win.Left = $r.X; $win.Top = $r.Y; $win.Width = $r.Width; $win.Height = $r.Height
        $script:isMax = $false; $ui.MaxIcon.Text = [string][char]0xE922
    } else {
        $script:restore = New-Object Windows.Rect $win.Left, $win.Top, $win.Width, $win.Height
        $win.MaxWidth = $wa.Width; $win.MaxHeight = $wa.Height
        $win.Left = $wa.Left; $win.Top = $wa.Top; $win.Width = $wa.Width; $win.Height = $wa.Height
        $script:isMax = $true; $ui.MaxIcon.Text = [string][char]0xE923
    }
}
$ui.BtnMax.Add_Click({ Switch-Maximize })
# Double-clicking the title bar (or Win+Up) asks Windows to maximize — do our own version instead
$win.Add_StateChanged({
    if ($win.WindowState -eq "Maximized") { $win.WindowState = "Normal"; if (-not $script:isMax) { Switch-Maximize } }
})
$win.Add_KeyDown({ param($s, $e) if ($e.Key -eq "Escape" -and -not $ui.TabDl.IsChecked) { Set-Tab "Dl"; return }; if ($e.Key -eq "Return" -and [Windows.Input.Keyboard]::Modifiers -eq "Control") { $ui.BtnGo.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Button]::ClickEvent))) } })

function Save-Cfg {
    [ordered]@{
        Lang = $script:lang; Folder = $ui.LblFolder.Text; Mode = $(if ($ui.RbAudio.IsChecked) { "audio" } else { "video" })
        VideoFmt = Get-Chip $ui.PnlVFmt; VideoQ = Get-Chip $ui.PnlVQ; AudioFmt = Get-Chip $ui.PnlAFmt; AudioQ = Get-Chip $ui.PnlAQ
        Cookies = Get-Chip $ui.PnlCook; CookieFile = $script:cookieFile; Protection = Get-Chip $ui.PnlProt
        MaxDl = Get-Chip $ui.PnlMax; Limit = Get-Chip $ui.PnlLimit
        Playlist = [bool]$ui.ChkPl.IsChecked; Archive = [bool]$ui.ChkArch.IsChecked
        Thumb = [bool]$ui.ChkThumb.IsChecked; Subs = [bool]$ui.ChkSubs.IsChecked
        NameTpl = $ui.TxtNameTpl.Text; NameFolder = [bool]$ui.ChkNameFolder.IsChecked; NameDup = Get-Chip $ui.PnlNameDup; FolderTpl = $ui.TxtFolderTpl.Text; Sb = Get-Chip $ui.PnlSb
        Parallel = [string](Get-ParValue)
    } | ConvertTo-Json | Set-Content $Settings -Encoding UTF8
}
# Keyboard: Ctrl+1..4 tabs, Ctrl+Enter Download, Ctrl+V adds links from anywhere, Ctrl+F searches the page shown
$win.Add_PreviewKeyDown({
    param($s, $e)
    if (-not ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control)) { return }
    $inBox = [Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.Primitives.TextBoxBase]
    switch ([string]$e.Key) {
        "D1" { Set-Tab "Dl"; $e.Handled = $true }
        "D2" { Set-Tab "Queue"; $e.Handled = $true }
        "D3" { Set-Tab "Lib"; $e.Handled = $true }
        "D4" { Set-Tab "Set"; $e.Handled = $true }
        "Return" {
            if ($ui.MainScroll.Visibility -eq "Visible") { $ui.BtnGo.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))); $e.Handled = $true }
        }
        "V" {
            if (-not $inBox) {
                $c = $(try { [Windows.Clipboard]::GetText().Trim() } catch { "" })
                if ($c) { Set-Tab "Dl"; if ($ui.TxtUrls.Text.Trim()) { $ui.TxtUrls.AppendText("`r`n" + $c) } else { $ui.TxtUrls.Text = $c }; $e.Handled = $true }
            }
        }
        "F" {
            $box = $(if ($ui.PageLib.Visibility -eq "Visible") { $ui.LibSearch } elseif ($ui.PageQueue.Visibility -eq "Visible") { $ui.FSearch } elseif ($ui.PlSearchBox.Visibility -eq "Visible") { $ui.PlSearch } else { $null })
            if ($box) { [void]$box.Focus(); $box.SelectAll(); $e.Handled = $true }
        }
    }
})

$script:closeOk = $false
$win.Add_Closing({
    param($s, $e)
    # still downloading or converting: ask first (the safe answer, Keep downloading, has the focus)
    $dl = $script:workers.Count + $(if ($script:runner -and $script:runner.Running -and $script:kind -eq "download") { 1 } else { 0 })
    $cv = Get-ConvPending
    if (($dl -or $cv) -and -not $script:closeOk) {
        $e.Cancel = $true
        if (Show-DeleteDialog "" -Close -FolderName (T "close_run" $dl $cv)) {
            $script:closeOk = $true
            [void]$win.Dispatcher.BeginInvoke([Action]{ $win.Close() })
        }
        return
    }
    Save-Cfg
    if ($script:runner) { $script:runner.Kill() }
    if ($script:accRunner) { $script:accRunner.Kill() }
    if ($script:updRunner) { $script:updRunner.Kill() }
    if ($script:plRunner) { $script:plRunner.Kill() }
    if ($script:si) { Close-SignInWindow }
    foreach ($c in @($script:convs)) { $c.Runner.Kill() }
    foreach ($w in @($script:workers) + @($script:readers)) { $w.Runner.Kill() }
    if ($script:notice) { $script:notice.Dispose() }
})

$win.Add_ContentRendered({
    Apply-Lang
    # If a YouTube link is on the clipboard, drop it in right away
    try { $c = [Windows.Clipboard]::GetText().Trim(); if ($c -match '^https?://(www\.|m\.|music\.)?(youtube\.com|youtu\.be)/') { $ui.TxtUrls.Text = $c } } catch {}
    if (-not (Test-ToolsReady)) { Start-Setup $null }
    else {
        Start-SilentUpdate   # quiet self-update on every start (own process, never blocks downloads)
        Start-AccountCheck   # (leftover conversions resume when the quiet yt-dlp update is done)
    }
    # setups downloaded by an earlier app update
    Get-ChildItem -LiteralPath $env:TEMP -Filter "YTDownloader2027-Setup-*.exe" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
})

Switch-Maximize   # open maximized by default (the 16:9 size is kept for "restore")
try { [void]$win.ShowDialog() }
catch {
    # the app closed on an error: write it down and offer the report next time
    try { Add-ErrLog ("closed on error: " + ($_.Exception.Message -replace '\s+', ' ') + "  <<  " + ([string]$_.InvocationInfo.Line).Trim()) } catch {}
    try { Set-Content -LiteralPath $CrashFlag -Value "1" } catch {}
}