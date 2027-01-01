// YT Downloader 2027 Setup and uninstaller: a small dark-themed wizard around install.ps1 / uninstall.ps1.
// The app files travel inside this exe as payload.zip; they are unpacked to a temp folder and the scripts
// do the work, reporting progress as "##STEP <percent> <text>" lines.
//
//   Setup.exe                      install wizard
//   Setup.exe /quiet               install or update without a window (keeps the current install's scope)
//   Setup.exe /quiet /launch       the same, then start the app (the app's own update uses this)
//   uninstall.exe /uninstall       uninstall wizard (the setup copies itself into the program folder as uninstall.exe)
//   uninstall.exe /uninstall /quiet
//
// An install for everyone on the PC needs administrator rights: only that step runs in an elevated copy of
// this exe, so the app itself is never started elevated. Written for the C# 5 compiler that ships with
// Windows (csc.exe of .NET Framework 4.x).
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

static class Theme {
    public static readonly Color Back    = Color.FromArgb(0x0E, 0x11, 0x30);
    public static readonly Color Field   = Color.FromArgb(0x0B, 0x0D, 0x24);
    public static readonly Color Line    = Color.FromArgb(0x26, 0x2B, 0x55);
    public static readonly Color Hover   = Color.FromArgb(0x18, 0x1C, 0x3A);
    public static readonly Color Accent  = Color.FromArgb(0x08, 0x5F, 0xE5);
    public static readonly Color AccentH = Color.FromArgb(0x2F, 0x7B, 0xFF);
    public static readonly Color Cyan    = Color.FromArgb(0x00, 0xA8, 0xFF);
    public static readonly Color Text    = Color.FromArgb(0xE8, 0xEA, 0xED);
    public static readonly Color Sub     = Color.FromArgb(0x8E, 0x94, 0xB8);
    public static readonly Color Amber   = Color.FromArgb(0xF5, 0xB9, 0x71);
    public static readonly Color Green   = Color.FromArgb(0x2F, 0xD2, 0x7A);
    public static readonly Color Red     = Color.FromArgb(0xD9, 0x3F, 0x4C);
    public static readonly Color RedH    = Color.FromArgb(0xE8, 0x5A, 0x66);

    public static GraphicsPath Round(RectangleF r, float radius) {
        var p = new GraphicsPath();
        float d = radius * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }
    public static float Scale(Graphics g) { return g.DpiX / 96f; }
}

abstract class Painted : Control {
    protected bool hover;
    protected Painted() {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent; ForeColor = Theme.Text;
    }
    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
    protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }
}

// Flat rounded button: filled (primary, or red when Danger), outlined, or Ghost (hover background only)
class Btn : Painted {
    public bool Primary, Ghost, Danger;
    public Btn(string text, bool primary) { Text = text; Primary = primary; Cursor = Cursors.Hand; Font = new Font("Segoe UI Semibold", 10f); }
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        float s = Theme.Scale(g);
        using (var path = Theme.Round(new RectangleF(0.5f, 0.5f, Width - 1.5f, Height - 1.5f), 8 * s)) {
            if (Primary) {
                Color c = !Enabled ? Color.FromArgb(0x23, 0x2A, 0x58) : Danger ? (hover ? Theme.RedH : Theme.Red) : (hover ? Theme.AccentH : Theme.Accent);
                using (var b = new SolidBrush(c)) g.FillPath(b, path);
            } else {
                if (hover && Enabled) using (var b = new SolidBrush(Theme.Hover)) g.FillPath(b, path);
                if (!Ghost) using (var pen = new Pen(Theme.Line, 1)) g.DrawPath(pen, path);
            }
        }
        TextRenderer.DrawText(g, Text, Font, ClientRectangle, Enabled ? ForeColor : Theme.Sub,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine);
    }
}

// Check box (square) or radio button (round, part of a group) with a label
class Check : Painted {
    bool on;
    public readonly bool Radio;
    public Check[] Group;
    public event EventHandler Changed;
    public bool Checked {
        get { return on; }
        set {
            if (on == value) return;
            on = value; Invalidate();
            if (on && Group != null) foreach (var c in Group) if (c != this) c.Checked = false;
            if (Changed != null) Changed(this, EventArgs.Empty);
        }
    }
    public Check(string text, bool value, bool radio) { Text = text; on = value; Radio = radio; Cursor = Cursors.Hand; Font = new Font("Segoe UI", 10f); }
    protected override void OnClick(EventArgs e) { if (Radio) Checked = true; else Checked = !Checked; base.OnClick(e); }
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        float s = Theme.Scale(g), box = 18 * s, y = (Height - box) / 2f;
        var r = new RectangleF(0.5f, y, box, box);
        Color edge = hover ? Theme.AccentH : Color.FromArgb(0x3A, 0x40, 0x70);
        if (Radio) {
            using (var b = new SolidBrush(Theme.Field)) g.FillEllipse(b, r);
            using (var pen = new Pen(on ? Theme.Accent : edge, 1.4f * s)) g.DrawEllipse(pen, r);
            if (on) using (var b = new SolidBrush(hover ? Theme.AccentH : Theme.Accent)) g.FillEllipse(b, r.X + 4.5f * s, y + 4.5f * s, box - 9 * s, box - 9 * s);
        } else {
            using (var path = Theme.Round(r, 5 * s)) {
                if (on) using (var b = new SolidBrush(hover ? Theme.AccentH : Theme.Accent)) g.FillPath(b, path);
                else {
                    using (var b = new SolidBrush(Theme.Field)) g.FillPath(b, path);
                    using (var pen = new Pen(edge, 1.2f * s)) g.DrawPath(pen, path);
                }
            }
            if (on) using (var pen = new Pen(Color.White, 2f * s)) {
                pen.StartCap = pen.EndCap = LineCap.Round;
                g.DrawLines(pen, new[] { new PointF(r.X + 4.5f * s, y + 9.5f * s), new PointF(r.X + 7.8f * s, y + 12.8f * s), new PointF(r.X + 13.5f * s, y + 5.5f * s) });
            }
        }
        var tr = new Rectangle((int)(box + 10 * s), 0, Width - (int)(box + 10 * s), Height);
        TextRenderer.DrawText(g, Text, Font, tr, Enabled ? ForeColor : Theme.Sub, TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.SingleLine);
    }
}

// Progress bar that glides toward its target value
class Bar : Painted {
    float shown, target;
    readonly System.Windows.Forms.Timer anim = new System.Windows.Forms.Timer();
    public Bar() {
        anim.Interval = 15;
        anim.Tick += delegate { shown += (target - shown) * 0.12f; if (Math.Abs(target - shown) < 0.2f) { shown = target; anim.Stop(); } Invalidate(); };
    }
    public float Value { get { return target; } set { target = Math.Max(0, Math.Min(100, value)); anim.Start(); } }
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        var r = new RectangleF(0, 0, Width - 1, Height - 1);
        using (var path = Theme.Round(r, r.Height / 2)) using (var b = new SolidBrush(Color.FromArgb(0x1C, 0x20, 0x45))) g.FillPath(b, path);
        float w = r.Width * shown / 100f;
        if (w >= r.Height) {
            using (var path = Theme.Round(new RectangleF(0, 0, w, r.Height), r.Height / 2))
            using (var b = new LinearGradientBrush(new RectangleF(0, 0, Math.Max(1, w), r.Height), Theme.Accent, Theme.Cyan, LinearGradientMode.Horizontal)) g.FillPath(b, path);
        }
    }
}

// "YT Downloader 2027" with the year in the accent colour
class TitleText : Painted {
    public TitleText() { Font = new Font("Segoe UI Semibold", 17f); }
    protected override void OnPaint(PaintEventArgs e) {
        var flags = TextFormatFlags.NoPadding | TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter;
        var first = "YT Downloader ";
        var size = TextRenderer.MeasureText(e.Graphics, first, Font, Size, flags);
        TextRenderer.DrawText(e.Graphics, first, Font, new Rectangle(0, 0, size.Width, Height), Theme.Text, flags);
        TextRenderer.DrawText(e.Graphics, "2027", Font, new Rectangle(size.Width, 0, Width - size.Width, Height), Theme.Cyan, flags);
    }
}

// Round status badge: green check or red cross
class Badge : Painted {
    public bool Ok = true;
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        float s = Width;
        var c = Ok ? Theme.Green : Theme.Red;
        using (var b = new SolidBrush(Color.FromArgb(40, c))) g.FillEllipse(b, 0, 0, s - 1, s - 1);
        using (var pen = new Pen(c, s / 14f)) {
            pen.StartCap = pen.EndCap = LineCap.Round;
            if (Ok) g.DrawLines(pen, new[] { new PointF(s * 0.29f, s * 0.52f), new PointF(s * 0.44f, s * 0.66f), new PointF(s * 0.72f, s * 0.36f) });
            else { g.DrawLine(pen, s * 0.34f, s * 0.34f, s * 0.66f, s * 0.66f); g.DrawLine(pen, s * 0.66f, s * 0.34f, s * 0.34f, s * 0.66f); }
        }
    }
}

// Where (and for whom) the app is installed now, from Settings > Apps
class Existing {
    public string Dir, Version; public bool AllUsers;
    const string Key = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\YTDownloader2027";
    public static Existing Find() {
        foreach (var hive in new[] { Registry.CurrentUser, Registry.LocalMachine }) {
            using (var k = hive.OpenSubKey(Key)) {
                if (k == null) continue;
                var dir = k.GetValue("InstallLocation") as string;
                if (string.IsNullOrEmpty(dir)) continue;
                return new Existing { Dir = dir.TrimEnd('\\'), Version = k.GetValue("DisplayVersion") as string, AllUsers = hive == Registry.LocalMachine };
            }
        }
        return null;
    }
}

static class Runner {
    public const string App = "YT Downloader 2027";
    public static bool IsAdmin() { return new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator); }
    public static string DataDir() { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), App); }
    public static string DefaultDir(bool allUsers) {
        return allUsers ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), App)
                        : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\" + App);
    }

    static void Parse(string line, Action<int, string> onStep, ref string error) {
        if (line.StartsWith("##STEP ")) {
            var parts = line.Substring(7).Split(new[] { ' ' }, 2);
            int pct; if (int.TryParse(parts[0], out pct) && onStep != null) onStep(pct, parts.Length > 1 ? parts[1] : "");
        }
        else if (line.StartsWith("##ERROR ")) error = line.Substring(8).Trim();
    }

    // Gets the programs the app works with (yt-dlp, FFmpeg, Deno) into this user's data folder, so the app is ready
    // right after the install. Never elevated: they belong to the person who uses the app. When it fails or is
    // skipped the app gets them on its first start.
    public static int GetTools(Action<int, string> onStep, out string error) {
        return RunScript("get-tools.ps1", "-Tools \"" + Path.Combine(DataDir(), "tools") + "\"", onStep, out error);
    }

    // Stops the script that is running, or the next one if it hasn't started yet
    static volatile bool stopping;
    static volatile Process current;
    public static void Stop() {
        stopping = true;
        try { var p = current; if (p != null) p.Kill(); } catch { }
    }

    // Unpacks the payload and runs one of its scripts (install.ps1 / get-tools.ps1 / uninstall.ps1)
    public static int RunScript(string script, string args, Action<int, string> onStep, out string error) {
        error = null;
        string tmp = Path.Combine(Path.GetTempPath(), "YTDownloaderSetup_" + Guid.NewGuid().ToString("N").Substring(0, 8));
        try {
            Directory.CreateDirectory(tmp);
            string zip = Path.Combine(tmp, "payload.zip");
            using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))
            using (FileStream f = File.Create(zip)) { s.CopyTo(f); }
            ZipFile.ExtractToDirectory(zip, Path.Combine(tmp, "app"));
            string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            var psi = new ProcessStartInfo(ps, "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Path.Combine(tmp, "app", script) + "\" " + args) {
                UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, StandardOutputEncoding = Encoding.UTF8, WorkingDirectory = tmp
            };
            using (var p = Process.Start(psi)) {
                current = p;
                if (stopping) Stop();
                try {
                    string line;
                    while ((line = p.StandardOutput.ReadLine()) != null) Parse(line, onStep, ref error);
                    p.WaitForExit();
                    return p.ExitCode;
                }
                finally { current = null; }
            }
        }
        finally { try { Directory.Delete(tmp, true); } catch { } }
    }

    // Runs a script in an elevated copy of this exe; progress comes back through a temp file.
    // Throws Win32Exception (1223) when the user declines the administrator prompt.
    public static int RunElevated(string script, string args, Action<int, string> onStep, out string error) {
        error = null;
        string pf = Path.Combine(Path.GetTempPath(), "YTDownloaderSetup_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".log");
        File.WriteAllText(pf, "");
        try {
            string encoded = Convert.ToBase64String(Encoding.UTF8.GetBytes(args));
            var psi = new ProcessStartInfo(Application.ExecutablePath, "/elevated " + script + " " + encoded + " \"" + pf + "\"") { UseShellExecute = true, Verb = "runas" };
            using (var p = Process.Start(psi)) {
                long pos = 0;
                while (true) {
                    bool exited = p.WaitForExit(150);
                    using (var fs = new FileStream(pf, FileMode.Open, FileAccess.Read, FileShare.ReadWrite)) {
                        fs.Seek(pos, SeekOrigin.Begin);
                        using (var r = new StreamReader(fs, Encoding.UTF8)) {
                            string rest = r.ReadToEnd();
                            int cut = rest.LastIndexOf('\n');
                            if (cut >= 0) {
                                foreach (var line in rest.Substring(0, cut).Split('\n')) Parse(line.Trim('\r', '\uFEFF'), onStep, ref error);
                                pos += Encoding.UTF8.GetByteCount(rest.Substring(0, cut + 1));
                            }
                        }
                    }
                    if (exited) return p.ExitCode;
                }
            }
        }
        finally { try { File.Delete(pf); } catch { } }
    }

    // In the elevated copy: run the script and let it write progress into the parent's file
    public static int ElevatedMain(string script, string encoded, string progressFile) {
        string args = Encoding.UTF8.GetString(Convert.FromBase64String(encoded)) + " -ProgressFile \"" + progressFile + "\"";
        string error;
        try { return RunScript(script, args, null, out error); } catch { return 1; }
    }

    public static string InstallArgs(string target, bool allUsers, bool desktop, bool force) {
        string a = "-Dir \"" + target + "\" -SetupExe \"" + Application.ExecutablePath + "\"";
        if (allUsers) a += " -AllUsers";
        if (!desktop) a += " -NoDesktop";
        if (force) a += " -Force";
        return a;
    }
    public static string UninstallArgs(Existing ex, bool removeData) {
        string a = "-Dir \"" + ex.Dir + "\"";
        if (ex.AllUsers) a += " -AllUsers";
        if (removeData) a += " -RemoveData";
        return a;
    }

    public static bool DownloadRunning(string dir) {
        string[] roots = { dir.TrimEnd('\\') + "\\", DataDir() + "\\" };
        foreach (var p in Process.GetProcessesByName("yt-dlp")) {
            try { foreach (var r in roots) if (p.MainModule.FileName.StartsWith(r, StringComparison.OrdinalIgnoreCase)) return true; } catch { }
        }
        return false;
    }

    // Version of the app inside this exe (VERSION file in the payload)
    public static string PayloadVersion() {
        try {
            using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))
            using (var z = new ZipArchive(s, ZipArchiveMode.Read)) {
                var entry = z.GetEntry("VERSION");
                if (entry != null) using (var r = new StreamReader(entry.Open())) return r.ReadLine().Trim();
            }
        } catch { }
        return "1.0.0";
    }
}

class Wizard : Form {
    const string App = Runner.App;
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, int w, int l);

    readonly bool uninstall;
    readonly string version;
    readonly Existing existing;
    readonly Panel pageOptions = new Panel(), pageWork = new Panel(), pageDone = new Panel();
    readonly TextBox path = new TextBox();
    readonly Check radioMe = new Check("Just for me", true, true);
    readonly Check radioAll = new Check("Everyone on this PC (asks for administrator permission)", false, true);
    readonly Check chkDesktop = new Check("Create a desktop shortcut", true, false);
    readonly Check chkLaunch = new Check("Start " + App + " when setup finishes", true, false);
    readonly Check chkLaunchNow = new Check("Start " + App + " now", true, false);
    readonly Check chkData = new Check("Also delete my settings, download history and sign-in", false, false);
    readonly Label note = new Label(), workText = new Label(), workPath = new Label(), doneTitle = new Label(), doneText = new Label();
    readonly Bar bar = new Bar();
    readonly Badge badge = new Badge();
    readonly Btn primary = new Btn("Install", true), secondary = new Btn("Cancel", false), close = new Btn("\u2715", false);
    bool busyConfirmed, working, finished, failed, gettingTools, skipped;
    string exePath;
    float k = 1f;

    public Wizard(bool uninstall, string version, Existing existing) {
        this.uninstall = uninstall; this.version = version; this.existing = existing;
        Text = App + (uninstall ? " Uninstall" : " Setup");
        FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.CenterScreen;
        AutoScaleMode = AutoScaleMode.None;   // layout is scaled by hand below; fonts in points already follow the DPI
        ClientSize = new Size(640, 480); BackColor = Theme.Back; ForeColor = Theme.Text;
        Font = new Font("Segoe UI", 10f); DoubleBuffered = true;
        try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

        // header: logo, name, version; dragging it moves the window
        var logo = new PictureBox { Location = new Point(32, 30), Size = new Size(60, 60), SizeMode = PictureBoxSizeMode.Zoom, BackColor = Color.Transparent };
        using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("logo.png")) if (s != null) using (var img = Image.FromStream(s)) logo.Image = new Bitmap(img);
        var title = new TitleText { Location = new Point(106, 30), Size = new Size(420, 36) };
        var sub = MakeLabel(uninstall ? "Uninstall" : "Version " + version + "  \u00B7  Videos and music from YouTube and YouTube Music", 9.5f, Theme.Sub);
        sub.Location = new Point(108, 66); sub.Size = new Size(500, 22);
        close.Location = new Point(596, 10); close.Size = new Size(34, 30); close.Font = new Font("Segoe UI", 9f); close.Ghost = true; close.ForeColor = Theme.Sub;
        close.Click += delegate { if (!working) Close(); };
        foreach (Control c in new Control[] { this, logo, title, sub }) c.MouseDown += DragWindow;

        if (uninstall) BuildUninstall(); else BuildOptions();
        BuildWork(); BuildDone();
        secondary.Location = new Point(390, 422); secondary.Size = new Size(110, 38);
        primary.Location = new Point(510, 422); primary.Size = new Size(110, 38);
        secondary.Click += delegate {
            if (gettingTools) { skipped = true; secondary.Enabled = false; Runner.Stop(); }
            else if (!working) Close();
        };
        primary.Click += OnPrimary;
        Controls.AddRange(new Control[] { logo, title, sub, close, pageOptions, pageWork, pageDone, secondary, primary });
        ShowPage(pageOptions);
        if (uninstall) { primary.Text = "Uninstall"; primary.Danger = true; }

        // everything above is laid out for 96 DPI; grow it to the screen's DPI (e.g. 125%)
        using (var g = CreateGraphics()) k = g.DpiX / 96f;
        if (k != 1f) Scale(new SizeF(k, k));
    }

    protected override CreateParams CreateParams {
        get { var cp = base.CreateParams; cp.ClassStyle |= 0x20000; return cp; }   // CS_DROPSHADOW
    }
    protected override void OnPaint(PaintEventArgs e) {
        base.OnPaint(e);
        using (var pen = new Pen(Theme.Line)) e.Graphics.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
        using (var pen = new Pen(Color.FromArgb(0x1C, 0x20, 0x45))) {
            int y = (int)(112 * e.Graphics.DpiY / 96f);
            e.Graphics.DrawLine(pen, 1, y, Width - 2, y);
        }
    }
    void DragWindow(object sender, MouseEventArgs e) {
        if (e.Button == MouseButtons.Left) { ReleaseCapture(); SendMessage(Handle, 0xA1, 2, 0); }
    }
    static Label MakeLabel(string text, float size, Color color) {
        return new Label { Text = text, Font = new Font("Segoe UI", size), ForeColor = color, BackColor = Color.Transparent, AutoSize = false };
    }
    void MakePage(Panel p) { p.Location = new Point(32, 132); p.Size = new Size(576, 276); p.BackColor = Color.Transparent; }
    void ShowPage(Panel p) { foreach (var x in new[] { pageOptions, pageWork, pageDone }) x.Visible = x == p; }

    void BuildOptions() {
        MakePage(pageOptions);
        var forLbl = MakeLabel("Install for", 9f, Theme.Sub); forLbl.Location = new Point(0, 0); forLbl.Size = new Size(300, 20);
        radioAll.Location = new Point(0, 22); radioAll.Size = new Size(576, 26);
        radioMe.Location = new Point(0, 50); radioMe.Size = new Size(576, 26);
        radioMe.Group = radioAll.Group = new[] { radioMe, radioAll };
        // a new install defaults to Program Files (everyone); an update keeps the current scope
        bool allUsers = existing == null || existing.AllUsers;
        if (allUsers) radioAll.Checked = true;
        EventHandler scope = delegate {
            // follow the scope with the default folder unless the user typed another one
            string other = Runner.DefaultDir(!radioAll.Checked);
            if (string.Equals(path.Text.TrimEnd('\\'), other, StringComparison.OrdinalIgnoreCase)) path.Text = Runner.DefaultDir(radioAll.Checked);
            UpdateNote();
        };
        radioMe.Changed += scope; radioAll.Changed += scope;

        var lbl = MakeLabel("Install to", 9f, Theme.Sub); lbl.Location = new Point(0, 92); lbl.Size = new Size(300, 20);
        var box = new Panel { Location = new Point(0, 114), Size = new Size(458, 38), BackColor = Theme.Field };
        box.Paint += delegate(object s, PaintEventArgs e) {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            using (var pth = Theme.Round(new RectangleF(0.5f, 0.5f, box.Width - 1.5f, box.Height - 1.5f), 8 * Theme.Scale(e.Graphics)))
            using (var pen = new Pen(Theme.Line)) e.Graphics.DrawPath(pen, pth);
        };
        path.BorderStyle = BorderStyle.None; path.BackColor = Theme.Field; path.ForeColor = Theme.Text;
        path.Font = new Font("Segoe UI", 10f); path.Location = new Point(12, 9); path.Size = new Size(436, 22);
        path.Text = existing != null ? existing.Dir : Runner.DefaultDir(allUsers);
        path.TextChanged += delegate { busyConfirmed = false; UpdateNote(); };
        box.Controls.Add(path);
        var browse = new Btn("Browse\u2026", false) { Location = new Point(468, 114), Size = new Size(108, 38) };
        browse.Font = new Font("Segoe UI", 10f);
        browse.Click += delegate {
            using (var d = new FolderBrowserDialog { Description = "Choose where to install " + App, SelectedPath = path.Text }) {
                if (d.ShowDialog(this) == DialogResult.OK) path.Text = TargetFor(d.SelectedPath);
            }
        };
        chkDesktop.Location = new Point(0, 170); chkDesktop.Size = new Size(576, 28);
        chkLaunch.Location = new Point(0, 202); chkLaunch.Size = new Size(576, 28);
        note.Location = new Point(0, 238); note.Size = new Size(576, 40); note.BackColor = Color.Transparent; note.Font = new Font("Segoe UI", 9.5f);
        pageOptions.Controls.AddRange(new Control[] { forLbl, radioMe, radioAll, lbl, box, browse, chkDesktop, chkLaunch, note });
        UpdateNote();
    }

    void BuildUninstall() {
        MakePage(pageOptions);
        var q = MakeLabel("Remove " + App + " from this computer?", 13f, Theme.Text);
        q.Font = new Font("Segoe UI Semibold", 13f); q.Location = new Point(0, 4); q.Size = new Size(576, 30);
        var where = MakeLabel(existing == null ? "No installation was found." :
            "Version " + (existing.Version ?? "?") + (existing.AllUsers ? ", installed for everyone on this PC" : ", installed just for you") + ", in " + existing.Dir,
            9.5f, Theme.Sub);
        where.Location = new Point(0, 40); where.Size = new Size(576, 44);
        chkData.Location = new Point(0, 100); chkData.Size = new Size(576, 28);
        var dataNote = MakeLabel("Your downloaded music and videos are never deleted; they stay in their folders.", 9.5f, Theme.Sub);
        dataNote.Location = new Point(0, 140); dataNote.Size = new Size(576, 40);
        note.Location = new Point(0, 200); note.Size = new Size(576, 60); note.BackColor = Color.Transparent; note.Font = new Font("Segoe UI", 9.5f);
        if (existing != null && existing.AllUsers && !Runner.IsAdmin()) { note.ForeColor = Theme.Sub; note.Text = "Windows will ask for administrator permission."; }
        pageOptions.Controls.AddRange(new Control[] { q, where, chkData, dataNote, note });
        if (existing == null) { chkData.Enabled = false; primary.Enabled = false; }
    }

    void BuildWork() {
        MakePage(pageWork);
        workText.Text = "Preparing\u2026"; workText.Font = new Font("Segoe UI Semibold", 12f); workText.ForeColor = Theme.Text;
        workText.BackColor = Color.Transparent; workText.Location = new Point(0, 50); workText.Size = new Size(576, 28);
        bar.Location = new Point(0, 92); bar.Size = new Size(576, 8);
        workPath.Font = new Font("Segoe UI", 9f); workPath.ForeColor = Theme.Sub; workPath.BackColor = Color.Transparent;
        workPath.Location = new Point(0, 112); workPath.Size = new Size(576, 40);
        pageWork.Controls.AddRange(new Control[] { workText, bar, workPath });
    }
    void BuildDone() {
        MakePage(pageDone);
        badge.Location = new Point(0, 20); badge.Size = new Size(52, 52);
        doneTitle.Font = new Font("Segoe UI Semibold", 14f); doneTitle.ForeColor = Theme.Text; doneTitle.BackColor = Color.Transparent;
        doneTitle.Location = new Point(70, 20); doneTitle.Size = new Size(506, 30);
        doneText.Font = new Font("Segoe UI", 10f); doneText.ForeColor = Theme.Sub; doneText.BackColor = Color.Transparent;
        doneText.Location = new Point(72, 52); doneText.Size = new Size(504, 70);
        chkLaunchNow.Location = new Point(0, 140); chkLaunchNow.Size = new Size(576, 28);
        pageDone.Controls.AddRange(new Control[] { badge, doneTitle, doneText, chkLaunchNow });
    }

    // An install folder always ends in "YT Downloader 2027", so choosing D:\Apps installs into D:\Apps\YT Downloader 2027
    static string TargetFor(string folder) {
        folder = folder.TrimEnd('\\');
        return string.Equals(Path.GetFileName(folder), App, StringComparison.OrdinalIgnoreCase) ? folder : Path.Combine(folder, App);
    }

    void UpdateNote() {
        if (uninstall) return;
        bool same = existing != null && string.Equals(existing.Dir, TargetFor(path.Text), StringComparison.OrdinalIgnoreCase);
        bool admin = radioAll.Checked && !Runner.IsAdmin();
        if (busyConfirmed) {
            note.ForeColor = Theme.Amber;
            note.Text = App + " is downloading right now. Installing stops the download; unfinished files continue when you add the link again.";
            primary.Text = "Stop and install";
        } else {
            note.ForeColor = Theme.Sub;
            string t = same ? "Version " + (existing.Version ?? "?") + " is installed here. Updating keeps your settings, download history and sign-in." : "";
            if (admin) t = (t.Length > 0 ? t + " " : "") + "Windows will ask for administrator permission.";
            note.Text = t;
            primary.Text = same ? "Update" : "Install";
        }
        // positions are logical (96 DPI) until the form has been scaled, then real pixels
        primary.Width = (int)((busyConfirmed ? 150 : 110) * k); primary.Left = (int)(620 * k) - primary.Width;
        secondary.Left = primary.Left - (int)(10 * k) - secondary.Width;
    }

    void OnPrimary(object sender, EventArgs e) {
        if (finished) {
            if (!failed && !uninstall && chkLaunchNow.Checked) StartApp();
            Close(); return;
        }
        if (working) return;
        if (uninstall) { StartUninstall(); return; }

        string target;
        try { target = TargetFor(Path.GetFullPath(path.Text.Trim())); }
        catch { note.ForeColor = Theme.Red; note.Text = "That folder path is not valid."; return; }
        if (!busyConfirmed && Runner.DownloadRunning(target)) { busyConfirmed = true; UpdateNote(); return; }

        bool allUsers = radioAll.Checked, desktop = chkDesktop.Checked;
        string args = Runner.InstallArgs(target, allUsers, desktop, busyConfirmed);
        exePath = Path.Combine(target, App + ".exe");
        Work(target, "install.ps1", args, allUsers, desktop);
    }

    void StartUninstall() {
        string args = Runner.UninstallArgs(existing, chkData.Checked);
        Work(existing.Dir, "uninstall.ps1", args, existing.AllUsers, false);
    }

    void Work(string target, string script, string args, bool elevate, bool desktop) {
        working = true; ShowPage(pageWork); primary.Enabled = false; secondary.Enabled = false; close.Enabled = false;
        workPath.Text = target;
        elevate = elevate && !Runner.IsAdmin();
        var t = new Thread(() => {
            string error = null; int code = 1; bool tools = false;
            Action<int, string> step = (pct, text) => BeginInvoke((Action)(() => { bar.Value = pct; workText.Text = text + "\u2026"; }));
            // installing the app itself takes seconds, the download after it most of the time
            Action<int, string> first = uninstall ? step : (pct, text) => { if (pct < 100) step(pct / 10, text); };
            try { code = elevate ? Runner.RunElevated(script, args, first, out error) : Runner.RunScript(script, args, first, out error); }
            catch (Win32Exception ex) { if (ex.NativeErrorCode == 1223) code = -2; else error = ex.Message; }
            catch (Exception ex) { error = ex.Message; }
            if (code == 0 && !uninstall) {
                BeginInvoke((Action)ShowSkip);
                string why;
                try { tools = Runner.GetTools((pct, text) => step(10 + pct * 9 / 10, text), out why) == 0; } catch { }
            }
            BeginInvoke((Action)(() => Done(code, error, desktop, tools)));
        });
        t.IsBackground = true; t.Start();
    }

    // The app is installed; the programs it works with are on their way. That can take a while on a slow connection.
    void ShowSkip() {
        gettingTools = true;
        workPath.Text = "The app works with yt-dlp, FFmpeg and Deno (270 MB at most). If you skip this, the app downloads them when you first start it.";
        secondary.Text = "Skip"; secondary.Enabled = true; secondary.Invalidate();
    }

    void Done(int code, string error, bool desktop, bool tools) {
        working = false; gettingTools = false; close.Enabled = true;
        if (code == 3 || code == -2) {   // a download started in the meantime, or the administrator prompt was declined
            ShowPage(pageOptions); primary.Enabled = secondary.Enabled = true;
            if (code == 3) busyConfirmed = true;
            UpdateNote();
            if (code == -2) { note.ForeColor = Theme.Amber; note.Text = "Administrator permission was not given, so nothing was changed."; }
            return;
        }
        finished = true; failed = code != 0;
        bar.Value = 100;
        badge.Ok = !failed; badge.Invalidate();
        chkLaunchNow.Visible = !failed && !uninstall;
        if (failed) {
            doneTitle.Text = uninstall ? "Uninstall could not finish" : "Setup could not finish";
            doneText.Text = string.IsNullOrEmpty(error) ? "Something went wrong (code " + code + ")." : error;
        } else if (uninstall) {
            doneTitle.Text = App + " has been removed";
            doneText.Text = "Thanks for using it. Your downloaded music and videos are still in their folders.";
        } else {
            string find = "You'll find it in the Start menu" + (desktop ? " and on the desktop" : "") + ". ";
            doneTitle.Text = App + (tools ? " is ready" : " is installed");
            doneText.Text = find + (tools ? "Paste a YouTube link and press Download."
                : (skipped ? "" : "yt-dlp, FFmpeg and Deno could not be downloaded now. ") + "On its first start it downloads the programs it works with, so it needs the internet then.");
            chkLaunchNow.Checked = chkLaunch.Checked;
        }
        primary.Danger = false; primary.Text = failed ? "Close" : "Finish"; primary.Enabled = true;
        primary.Width = (int)(110 * k); primary.Left = (int)(620 * k) - primary.Width;
        secondary.Visible = false;
        ShowPage(pageDone);
    }

    void StartApp() {
        try { if (exePath != null && File.Exists(exePath)) Process.Start(new ProcessStartInfo(exePath) { WorkingDirectory = Path.GetDirectoryName(exePath) }); } catch { }
    }
}

static class Setup {
    static bool Has(string[] args, string name) { return Array.Exists(args, a => a.Equals(name, StringComparison.OrdinalIgnoreCase)); }

    [STAThread]
    static int Main(string[] args) {
        // elevated helper: /elevated <script> <base64 args> <progress file>
        if (args.Length == 4 && args[0] == "/elevated") return Runner.ElevatedMain(args[1], args[2], args[3]);

        bool quiet = Has(args, "/quiet") || Has(args, "/q");
        bool uninstall = Has(args, "/uninstall");
        var existing = Existing.Find();

        if (uninstall) {
            // the program folder is about to be deleted, so the uninstaller runs from a temp copy of itself
            string self = Application.ExecutablePath;
            if (!Has(args, "/fromtemp")) {
                string copy = Path.Combine(Path.GetTempPath(), "YTDownloader2027-uninstall-" + Guid.NewGuid().ToString("N").Substring(0, 6) + ".exe");
                File.Copy(self, copy, true);
                Process.Start(new ProcessStartInfo(copy, "/uninstall /fromtemp" + (quiet ? " /quiet" : "")) { UseShellExecute = false });
                return 0;
            }
            int code = 0;
            try {
                if (quiet) {
                    if (existing != null) {
                        string error;
                        string a = Runner.UninstallArgs(existing, false);
                        code = existing.AllUsers && !Runner.IsAdmin() ? Runner.RunElevated("uninstall.ps1", a, null, out error) : Runner.RunScript("uninstall.ps1", a, null, out error);
                    }
                } else {
                    Application.EnableVisualStyles();
                    Application.SetCompatibleTextRenderingDefault(false);
                    Application.Run(new Wizard(true, Runner.PayloadVersion(), existing));
                }
            } catch { code = 1; }
            // remove this temp copy once it has exited
            try {
                Process.Start(new ProcessStartInfo("cmd.exe", "/c ping 127.0.0.1 -n 3 > nul & del \"" + self + "\"") { CreateNoWindow = true, UseShellExecute = false, WindowStyle = ProcessWindowStyle.Hidden });
            } catch { }
            return code;
        }

        if (quiet) {
            bool allUsers = existing != null && existing.AllUsers;
            string target = existing != null ? existing.Dir : Runner.DefaultDir(false);
            string desktopDir = Environment.GetFolderPath(allUsers ? Environment.SpecialFolder.CommonDesktopDirectory : Environment.SpecialFolder.DesktopDirectory);
            bool desktop = existing == null || File.Exists(Path.Combine(desktopDir, Runner.App + ".lnk"));
            string a = Runner.InstallArgs(target, allUsers, desktop, false), error;
            int rc;
            try { rc = allUsers && !Runner.IsAdmin() ? Runner.RunElevated("install.ps1", a, null, out error) : Runner.RunScript("install.ps1", a, null, out error); }
            catch { rc = 1; }   // includes a declined administrator prompt
            // The app's own update skips this: the app comes back at once and gets what is missing itself, in its window.
            // The same goes for an install run by Windows itself (SYSTEM), which has no person to get them for.
            if (rc == 0 && !Has(args, "/launch") && !WindowsIdentity.GetCurrent().IsSystem) {
                try { Runner.GetTools(null, out error); } catch { }
            }
            // /launch (used by the app's own update): start the app again, the new version or, if that failed, the old one.
            // This process is not elevated, so neither is the app.
            if (Has(args, "/launch")) {
                string exe = Path.Combine(target, Runner.App + ".exe");
                try { if (File.Exists(exe)) Process.Start(new ProcessStartInfo(exe) { WorkingDirectory = target }); } catch { }
            }
            return rc;
        }

        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Wizard(false, Runner.PayloadVersion(), existing));
        return 0;
    }
}
