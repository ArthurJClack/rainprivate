// Rainshadow.exe: gets the newest build, then starts it. The player only ever opens this one file.
// Builds with the C# 5 compiler that comes with Windows, so there's nothing to install. docs/systems/release.md
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("Rainshadow")]
[assembly: AssemblyProduct("Rainshadow")]

static class Launcher
{
    // Raise this when this file changes: older copies then replace themselves. tools/launcher/package.py reads it.
    public const int Version = 1;          // of Rainshadow.exe alone: tools/server/Server.cs has its own
    const string Feed = "https://github.com/ArthurJClack/rainprivate/releases/latest/download/manifest.json";
    internal const string GameExe = "Rainshadow-game.exe";

    internal static string home, builds;
    static bool quiet;          // the release workflow: no message boxes, wait for the game and pass on its exit code
    static Splash splash;       // null in the server's program, which uses the same code to stay up to date
    static int exitCode = 0;

    [STAThread]
    static int Main(string[] args)
    {
        string own = Environment.GetEnvironmentVariable("RAINSHADOW_HOME");
        Setup(string.IsNullOrEmpty(own) ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Rainshadow") : own);
        quiet = Environment.GetEnvironmentVariable("RAINSHADOW_QUIET") == "1";

        Application.EnableVisualStyles();
        splash = new Splash();
        splash.Shown += delegate
        {
            var t = new Thread(delegate() { Work(args); });
            t.IsBackground = true;
            t.Start();
        };
        Application.Run(splash);
        return exitCode;
    }

    static void Work(string[] args)
    {
        Process game = null;
        try
        {
            using (var one = new Mutex(false, "RainshadowLauncher"))
            {
                try { one.WaitOne(); } catch (AbandonedMutexException) { }
                try
                {
                    string problem = null;
                    try
                    {
                        if (Update(args)) { splash.Done(); return; }        // a newer launcher took over
                    }
                    catch (Exception e)
                    {
                        problem = e.Message;
                        Log("update failed: " + e);
                    }
                    string dir = Installed();
                    if (dir == null)
                        throw new Exception("Couldn't download the game. Check your internet and open this again.\n\n" + problem);
                    splash.Say(problem == null ? "Starting" : "Couldn't update, starting the version you have", -1);
                    Log("starting " + dir);
                    var info = new ProcessStartInfo(Path.Combine(dir, GameExe), Join(args));
                    info.WorkingDirectory = dir;
                    info.UseShellExecute = false;
                    game = Process.Start(info);
                }
                finally { one.ReleaseMutex(); }
            }
            if (quiet)
            {
                game.WaitForExit();
                exitCode = game.ExitCode;
            }
        }
        catch (Exception e)
        {
            Log("failed: " + e);
            exitCode = 1;
            if (!quiet)
                MessageBox.Show(e.Message, "Rainshadow", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
        splash.Done();
    }

    // ------------------------------------------------------------------------------------------------- updating
    static bool Update(string[] args)
    {
        Say("Checking for updates", -1);
        string text = Encoding.UTF8.GetString(Fetch(FeedUrl()));
        var m = Parse(text);

        // Builds can move to another address (say, when the repo goes private): the last build here names the new one.
        object moved;
        if (m.TryGetValue("feed", out moved) && ((string)moved).StartsWith("https://"))
            File.WriteAllText(Path.Combine(home, "feed.txt"), (string)moved);

        var launcher = (Dictionary<string, object>)m["launcher"];
        if (splash != null && Convert.ToInt32(launcher["version"]) > Version)
        {
            try
            {
                ReplaceSelf(launcher, args);
                return true;
            }
            catch (Exception e) { Log("couldn't replace the launcher: " + e.Message); }
        }

        string build = Convert.ToInt32(m["build"]).ToString();
        string dir = Path.Combine(builds, build);
        string old = Installed();
        if (old == dir)
            return false;

        var have = new Dictionary<string, string>();        // sha256 -> a file of the build we have
        if (old != null)
            foreach (Dictionary<string, object> f in Files(Parse(File.ReadAllText(Path.Combine(old, "manifest.json")))))
                have[(string)f["sha256"]] = Path.Combine(old, Name(f));

        var files = Files(m);
        long total = 0, got = 0;
        foreach (Dictionary<string, object> f in files)
            if (!have.ContainsKey((string)f["sha256"]))
                total += Convert.ToInt64(f["download"]);

        string part = Path.Combine(home, "new");
        if (Directory.Exists(part))
            Directory.Delete(part, true);
        Directory.CreateDirectory(part);
        foreach (Dictionary<string, object> f in files)
        {
            string to = Path.Combine(part, Name(f)), from;
            if (have.TryGetValue((string)f["sha256"], out from) && File.Exists(from))
            {
                File.Copy(from, to);
                if (Hash(to) == (string)f["sha256"])
                    continue;
                File.Delete(to);
            }
            Log("downloading " + Name(f));
            Download(f, to, ref got, total);
        }
        File.WriteAllText(Path.Combine(part, "manifest.json"), text);
        if (Directory.Exists(dir))
            Directory.Delete(dir, true);
        Directory.Move(part, dir);
        File.WriteAllText(Path.Combine(home, "current.txt"), build);
        Log("installed build " + build);
        Clean(build);
        return false;
    }

    internal static void Setup(string where)
    {
        ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;     // TLS 1.2
        home = where;
        builds = Path.Combine(home, "builds");
        Directory.CreateDirectory(builds);
    }

    static void Say(string what, int pct)
    {
        if (splash != null)
            splash.Say(what, pct);
    }

    /// The number of the newest build there is.
    internal static int Newest()
    {
        return Convert.ToInt32(Parse(Encoding.UTF8.GetString(Fetch(FeedUrl())))["build"]);
    }

    internal static void Refresh()
    {
        Update(new string[0]);
    }

    static string FeedUrl()
    {
        string test = Environment.GetEnvironmentVariable("RAINSHADOW_FEED");
        if (!string.IsNullOrEmpty(test))
            return test;
        string moved = Path.Combine(home, "feed.txt");
        return File.Exists(moved) ? File.ReadAllText(moved).Trim() : Feed;
    }

    /// The folder of the build to play, or null. A build only counts once all of it is there.
    internal static string Installed()
    {
        string f = Path.Combine(home, "current.txt");
        if (!File.Exists(f))
            return null;
        string dir = Path.Combine(builds, File.ReadAllText(f).Trim());
        string list = Path.Combine(dir, "manifest.json");
        if (!File.Exists(list))
            return null;
        foreach (Dictionary<string, object> x in Files(Parse(File.ReadAllText(list))))
        {
            var i = new FileInfo(Path.Combine(dir, Name(x)));
            if (!i.Exists || i.Length != Convert.ToInt64(x["size"]))
                return null;
        }
        return dir;
    }

    static void Clean(string keep)
    {
        foreach (string d in Directory.GetDirectories(builds))
        {
            if (Path.GetFileName(d) == keep)
                continue;
            try
            {
                string gone = d.EndsWith(".old") ? d : d + ".old";
                if (gone != d)
                    Directory.Move(d, gone);        // fails while that build is still running, and then it stays whole
                Directory.Delete(gone, true);
            }
            catch (Exception e) { Log("left " + d + ": " + e.Message); }
        }
    }

    /// Windows lets a running .exe be renamed, not overwritten.
    static void ReplaceSelf(Dictionary<string, object> f, string[] args)
    {
        string me = Application.ExecutablePath, fresh = me + ".new", old = me + ".old";
        long got = 0;
        splash.Say("Updating", -1);
        Download(f, fresh, ref got, 0);
        if (File.Exists(old))
            File.Delete(old);
        File.Move(me, old);
        try { File.Move(fresh, me); }
        catch { File.Move(old, me); throw; }
        Log("launcher replaced");
        var info = new ProcessStartInfo(me, Join(args));
        info.UseShellExecute = false;
        var p = Process.Start(info);
        if (quiet)
        {
            // The new copy waits for the lock this one holds, so only its start can be checked here.
            exitCode = p.HasExited ? p.ExitCode : 0;
        }
    }

    // -------------------------------------------------------------------------------------------------- plumbing
    static WebResponse Open(string url)
    {
        var r = WebRequest.Create(url);
        r.Timeout = 15000;
        var http = r as HttpWebRequest;
        if (http != null)
        {
            http.UserAgent = "Rainshadow";
            http.ReadWriteTimeout = 30000;
            http.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
        }
        return r.GetResponse();
    }

    static byte[] Fetch(string url)
    {
        using (var r = Open(url))
        using (var s = r.GetResponseStream())
        using (var m = new MemoryStream())
        {
            s.CopyTo(m);
            return m.ToArray();
        }
    }

    /// Unpacks while it downloads. Throws if what arrived isn't what the manifest says.
    static void Download(Dictionary<string, object> f, string to, ref long got, long total)
    {
        string hash;
        using (var r = Open((string)f["url"]))
        using (var net = new Counted(r.GetResponseStream()))
        using (var gz = new GZipStream(net, CompressionMode.Decompress))
        using (var sha = SHA256.Create())
        {
            using (var file = File.Create(to))
            using (var both = new CryptoStream(file, sha, CryptoStreamMode.Write))
            {
                var buf = new byte[1 << 17];
                int n;
                while ((n = gz.Read(buf, 0, buf.Length)) > 0)
                {
                    both.Write(buf, 0, n);
                    if (total > 0)
                        Say(string.Format("Downloading  {0} of {1} MB", (got + net.Count) >> 20, Math.Max(1, total >> 20)), (int)((got + net.Count) * 100 / total));
                }
                both.FlushFinalBlock();
            }
            got += net.Count;
            hash = Hex(sha.Hash);
        }
        if (hash != (string)f["sha256"])
        {
            File.Delete(to);
            throw new Exception(Path.GetFileName(to) + " didn't download right.");
        }
    }

    static Dictionary<string, object> Parse(string json)
    {
        return new JavaScriptSerializer().Deserialize<Dictionary<string, object>>(json);
    }

    static System.Collections.ArrayList Files(Dictionary<string, object> m)
    {
        return (System.Collections.ArrayList)m["files"];
    }

    static string Name(Dictionary<string, object> f)
    {
        return Path.GetFileName((string)f["name"]);
    }

    static string Hash(string path)
    {
        using (var sha = SHA256.Create())
        using (var f = File.OpenRead(path))
            return Hex(sha.ComputeHash(f));
    }

    static string Hex(byte[] b)
    {
        return BitConverter.ToString(b).Replace("-", "").ToLowerInvariant();
    }

    static string Join(string[] args)
    {
        var s = new StringBuilder();
        foreach (string a in args)
            s.Append(s.Length > 0 ? " " : "").Append(a.Contains(" ") ? "\"" + a + "\"" : a);
        return s.ToString();
    }

    internal static void Log(string line)
    {
        try
        {
            string f = Path.Combine(home, "launcher.log");
            if (File.Exists(f) && new FileInfo(f).Length > 200000)
                File.Delete(f);
            File.AppendAllText(f, DateTime.Now.ToString("s") + "  " + line + Environment.NewLine);
        }
        catch (IOException) { }
    }
}

/// Counts what came over the wire, for the progress bar.
class Counted : Stream
{
    readonly Stream s;
    public long Count;
    public Counted(Stream inner) { s = inner; }
    public override int Read(byte[] b, int o, int n) { int r = s.Read(b, o, n); Count += r; return r; }
    public override bool CanRead { get { return true; } }
    public override bool CanSeek { get { return false; } }
    public override bool CanWrite { get { return false; } }
    public override long Length { get { throw new NotSupportedException(); } }
    public override long Position { get { return Count; } set { throw new NotSupportedException(); } }
    public override void Flush() { }
    public override long Seek(long o, SeekOrigin w) { throw new NotSupportedException(); }
    public override void SetLength(long v) { throw new NotSupportedException(); }
    public override void Write(byte[] b, int o, int n) { throw new NotSupportedException(); }
    protected override void Dispose(bool d) { if (d) s.Dispose(); base.Dispose(d); }
}

class Splash : Form
{
    string line = "";
    int percent = -1;

    public Splash()
    {
        Text = "Rainshadow";
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(460, 170);
        BackColor = Color.FromArgb(12, 16, 20);
        DoubleBuffered = true;
        try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }
    }

    public void Say(string what, int pct)
    {
        if (what == line && pct == percent)
            return;
        line = what;
        percent = pct;
        BeginInvoke((MethodInvoker)Invalidate);
    }

    public void Done()
    {
        BeginInvoke((MethodInvoker)Close);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;
        using (var big = new Font("Segoe UI", 24, FontStyle.Bold))
        using (var small = new Font("Segoe UI", 10))
        using (var ink = new SolidBrush(Color.FromArgb(219, 230, 230)))
        using (var dim = new SolidBrush(Color.FromArgb(133, 150, 156)))
        using (var hot = new SolidBrush(Color.FromArgb(255, 178, 87)))
        using (var track = new SolidBrush(Color.FromArgb(34, 42, 48)))
        {
            g.DrawString("RAINSHADOW", big, ink, 26, 28);
            g.DrawString(line, small, dim, 30, 88);
            g.FillRectangle(track, 32, 124, 396, 4);
            if (percent >= 0)
                g.FillRectangle(hot, 32, 124, 396 * Math.Min(percent, 100) / 100, 4);
        }
    }
}
