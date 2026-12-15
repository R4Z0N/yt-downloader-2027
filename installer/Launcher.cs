// YT Downloader 2027 launcher: starts the PowerShell/WPF app without a console window.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;


static class Launcher {
    [STAThread]
    static void Main() {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "YTDownloader.ps1");
        if (!File.Exists(script)) {
            MessageBox.Show("YTDownloader.ps1 is missing. Please reinstall YT Downloader 2027.", "YT Downloader 2027",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }
        string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        var psi = new ProcessStartInfo(ps, "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\"");
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.WorkingDirectory = dir;
        Process.Start(psi);
    }
}
