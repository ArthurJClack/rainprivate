// RainshadowServer.exe: keeps the one world running on a Windows PC. Opened by hand it installs itself as a service, or takes
// orders if it already is one. The service starts with the PC, gets new builds from where the players get theirs, starts the
// world again when it stops, and stays out of the way of whatever else the PC is doing.
// Built from this and tools/launcher/Launcher.cs with the C# 5 compiler that comes with Windows. docs/systems/server.md
using System;
using System.Diagnostics;
using System.IO;
using System.Net.Sockets;
using System.ServiceProcess;
using System.Text;
using System.Threading;
using System.Windows.Forms;

static class Server
{
    const string Name = "RainshadowServer";
    const string Title = "Rainshadow world server";
    static int LookEvery = 300;         // s between two looks for a new build
    const int Again = 75;               // the world's exit code when it wants to be started again

    static readonly ManualResetEvent stop = new ManualResetEvent(false);
    static Process world;
    static string home;
    static int port = 27491;

    [STAThread]
    static int Main(string[] args)
    {
        home = Environment.GetEnvironmentVariable("RAINSHADOW_SERVER_HOME");
        if (string.IsNullOrEmpty(home))
            home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), Name);
        string look = Environment.GetEnvironmentVariable("RAINSHADOW_LOOK");
        if (!string.IsNullOrEmpty(look))
            LookEvery = int.Parse(look);
        string what = args.Length > 0 ? args[0] : "";
        try
        {
            switch (what)
            {
                case "service": ServiceBase.Run(new Service()); return 0;
                case "run": Launcher.Setup(home); return Keep() ? 0 : 1;     // without a service: tests, or trying it out
                case "install": Install(); return 0;
                case "remove": Remove(); return 0;
                case "order":               // <line> <file for the answer>
                    port = ConsolePort(Path.Combine(Path.Combine(home, "world"), "server.cfg"));
                    File.WriteAllText(args[2], Order(args[1]));
                    return 0;
            }
            ByHand();
            return 0;
        }
        catch (Exception e)
        {
            if (Directory.Exists(home))
                Try(delegate { Launcher.Setup(home); Launcher.Log("server: " + e); });
            if (what == "" || what == "install" || what == "remove")
                MessageBox.Show(e.Message, Title, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
        }
    }

    // ------------------------------------------------------------------------------------------------- the service
    class Service : ServiceBase
    {
        Thread thread;
        public Service() { ServiceName = Name; CanShutdown = true; }
        protected override void OnStart(string[] args)
        {
            thread = new Thread(delegate()
            {
                try
                {
                    Launcher.Setup(home);
                    if (Keep())
                    {
                        Stop();                 // it was told to close
                        return;
                    }
                }
                catch (Exception e) { Try(delegate { Launcher.Log("server: " + e); }); }
                Environment.Exit(1);            // Windows starts us again
            });
            thread.IsBackground = true;
            thread.Start();
        }
        protected override void OnStop() { Quit(); }
        protected override void OnShutdown() { Quit(); }
        void Quit()
        {
            RequestAdditionalTime(40000);
            stop.Set();
            if (thread != Thread.CurrentThread)
                thread.Join(35000);
        }
    }

    /// Runs the world until somebody stops it. true: on purpose.
    static bool Keep()
    {
        int wait = 2;
        while (!stop.WaitOne(0))
        {
            Try(delegate { Launcher.Refresh(); });
            string dir = Launcher.Installed();
            if (dir == null)
            {
                Launcher.Log("server: no build yet, trying again in a minute");
                if (stop.WaitOne(60000))
                    return true;
                continue;
            }
            DateTime from = DateTime.Now;
            int code = Run(dir);
            Launcher.Log("server: the world ended with " + code);
            if (code == 0)
                return true;
            // One that falls over at once is started less and less often.
            wait = code == Again || (DateTime.Now - from).TotalMinutes > 10 ? 2 : Math.Min(wait * 2, 300);
            if (stop.WaitOne(wait * 1000))
                return true;
        }
        return true;
    }

    static int Run(string dir)
    {
        string data = Path.Combine(home, "world");
        Directory.CreateDirectory(data);
        var info = new ProcessStartInfo(Path.Combine(dir, Launcher.GameExe), "--headless -- --server --world \"" + data + "\"");
        info.WorkingDirectory = dir;
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        string own = Path.Combine(home, "appdata");         // the service's account has a strange place of its own for this
        Directory.CreateDirectory(own);
        info.EnvironmentVariables["APPDATA"] = own;
        info.EnvironmentVariables["LOCALAPPDATA"] = own;
        world = Process.Start(info);
        Try(delegate { world.PriorityClass = ProcessPriorityClass.BelowNormal; });
        port = ConsolePort(Path.Combine(data, "server.cfg"));
        int build = Convert.ToInt32(Path.GetFileName(dir));
        Launcher.Log("server: build " + build + " runs");
        DateTime look = DateTime.Now.AddSeconds(LookEvery);
        bool told = false;
        while (!world.WaitForExit(500))
        {
            if (stop.WaitOne(0))
            {
                Try(delegate { Order("stop"); });
                if (!world.WaitForExit(20000))
                    world.Kill();
                world.WaitForExit();
                return 0;
            }
            if (told || DateTime.Now < look)
                continue;
            look = DateTime.Now.AddSeconds(LookEvery);
            Try(delegate
            {
                if (Launcher.Newest() <= build)
                    return;
                port = ConsolePort(Path.Combine(data, "server.cfg"));
                // Players on the old build can't come in to one on the new one, and the other way round: soon, but not at once.
                bool empty = Order("who").StartsWith("0 of");
                Order(empty ? "restart" : "restart 10");
                told = true;
                Launcher.Log("server: there is a new build, restarting " + (empty ? "now" : "in ten minutes"));
            });
        }
        return world.ExitCode;
    }

    static void Try(Action what)
    {
        try { what(); }
        catch (Exception e)
        {
            try { Launcher.Log("server: " + e.Message); } catch (Exception) { }
        }
    }

    // -------------------------------------------------------------------------------------------------- orders
    static int ConsolePort(string cfg)
    {
        if (File.Exists(cfg))
            foreach (string line in File.ReadAllLines(cfg))
                if (line.StartsWith("console_port="))
                    return int.Parse(line.Substring(13).Trim());
        return 27491;
    }

    /// One line to the world, and what it says. It listens to this PC only.
    static string Order(string line)
    {
        using (var c = new TcpClient())
        {
            c.Connect("127.0.0.1", port);
            c.ReceiveTimeout = 5000;
            var s = c.GetStream();
            byte[] b = Encoding.UTF8.GetBytes(line + "\n");
            s.Write(b, 0, b.Length);
            var all = new MemoryStream();
            var part = new byte[4096];
            string text = "";
            while (!text.EndsWith("\n.\n"))
            {
                int n = s.Read(part, 0, part.Length);
                if (n <= 0)
                    break;
                all.Write(part, 0, n);
                text = Encoding.UTF8.GetString(all.ToArray());
            }
            return text.EndsWith("\n.\n") ? text.Substring(0, text.Length - 3) : text;
        }
    }

    // --------------------------------------------------------------------------------------------------- by hand
    static void ByHand()
    {
        Application.EnableVisualStyles();
        if (There())
        {
            var mine = new FileInfo(Application.ExecutablePath);
            var its = new FileInfo(Program());
            if (mine.FullName != its.FullName && (!its.Exists || its.Length != mine.Length || !Same(mine.FullName, its.FullName))
                && MessageBox.Show("The server on this PC runs with another version of this program. Put this one in its place? The world restarts, which takes a moment.",
                    Title, MessageBoxButtons.YesNo) == DialogResult.Yes)
                Elevated("install");
            port = ConsolePort(Path.Combine(Path.Combine(home, "world"), "server.cfg"));
            Application.Run(new Desk());
            return;
        }
        if (MessageBox.Show("This puts the Rainshadow world on this PC. It starts with Windows, keeps itself up to date and stays out of the way of "
            + "everything else you run.\n\nIt lives in " + home + ". Other PCs in your home network can join it, nothing is opened to the internet. Open this program again to look after it, or to remove it.\n\nWindows will ask for permission.",
            Title, MessageBoxButtons.OKCancel, MessageBoxIcon.Information) == DialogResult.OK)
        {
            if (Elevated("install"))
                MessageBox.Show("Done. The first start downloads the game and builds the map, give it a few minutes.\n\nIn the game: MULTIPLAYER, JOIN, 127.0.0.1", Title);
        }
    }

    /// This program again with an administrator's rights. false: it didn't work or they said no.
    internal static bool Elevated(string what)
    {
        var info = new ProcessStartInfo(Application.ExecutablePath, what);
        info.Verb = "runas";
        info.UseShellExecute = true;
        try
        {
            var p = Process.Start(info);
            p.WaitForExit();
            return p.ExitCode == 0;
        }
        catch (System.ComponentModel.Win32Exception) { return false; }
    }

    internal static string Ask(string line)
    {
        try { return Order(line).Replace("\n", Environment.NewLine); }
        catch (Exception e) { return "The world doesn't answer (" + e.Message + ")"; }
    }

    static void Tool(string exe, string args, bool must)
    {
        var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, exe), args);
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.RedirectStandardOutput = true;
        using (var p = Process.Start(info))
        {
            string said = p.StandardOutput.ReadToEnd();
            p.WaitForExit();
            if (must && p.ExitCode != 0)
                throw new Exception(exe + " " + args + "\n" + said);
        }
    }

    static bool There()
    {
        foreach (ServiceController c in ServiceController.GetServices())
            if (c.ServiceName == Name)
                return true;
        return false;
    }

    static string Program()
    {
        return Path.Combine(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), Name), Name + ".exe");
    }

    static bool Same(string a, string b)
    {
        byte[] x = File.ReadAllBytes(a), y = File.ReadAllBytes(b);
        if (x.Length != y.Length)
            return false;
        for (int i = 0; i < x.Length; i++)
            if (x[i] != y[i])
                return false;
        return true;
    }

    static void StopIt()
    {
        Tool("sc.exe", "stop " + Name, false);
        for (int i = 0; i < 45; i++)
        {
            using (var c = new ServiceController(Name))
                if (c.Status == ServiceControllerStatus.Stopped)
                    return;
            Thread.Sleep(1000);
        }
        throw new Exception("The server doesn't stop. Try again in a minute.");
    }

    /// Runs as LocalService, which may write to this folder and to nothing else that matters. Nobody but administrators can
    /// change the program Windows starts.
    static void Install()
    {
        Directory.CreateDirectory(home);
        Tool("icacls.exe", "\"" + home + "\" /inheritance:r /grant *S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F *S-1-5-19:(OI)(CI)M *S-1-5-32-545:(OI)(CI)RX", true);
        string exe = Program();
        Directory.CreateDirectory(Path.GetDirectoryName(exe));
        bool there = There();
        if (there)
            StopIt();
        if (!string.Equals(exe, Application.ExecutablePath, StringComparison.OrdinalIgnoreCase))
            File.Copy(Application.ExecutablePath, exe, true);
        if (!there)
            Tool("sc.exe", "create " + Name + " binPath= \"\\\"" + exe + "\\\" service\" start= delayed-auto obj= \"NT AUTHORITY\\LocalService\" DisplayName= \"" + Title + "\"", true);
        Tool("sc.exe", "failure " + Name + " reset= 3600 actions= restart/5000/restart/30000/restart/60000", true);
        Tool("netsh.exe", Rule("delete", ""), false);
        Tool("netsh.exe", Rule("add", " dir=in action=allow protocol=UDP localport=27490 profile=private"), false);
        Tool("sc.exe", "start " + Name, true);
    }

    /// The world itself stays: it is in home, and only they should throw it away.
    static void Remove()
    {
        StopIt();
        Tool("sc.exe", "delete " + Name, true);
        Tool("netsh.exe", Rule("delete", ""), false);
    }

    /// Home networks only: from outside, players are to come through Steam, which never shows them this PC's address.
    static string Rule(string what, string rest)
    {
        return "advfirewall firewall " + what + " rule name=\"" + Title + "\"" + rest;
    }

    static internal string Home { get { return home; } }
}

/// The window one gets once it runs: what the world says about itself, and a line for orders.
class Desk : Form
{
    readonly TextBox said = new TextBox(), line = new TextBox();

    public Desk()
    {
        Text = "Rainshadow world server";
        ClientSize = new System.Drawing.Size(760, 460);
        StartPosition = FormStartPosition.CenterScreen;
        try { Icon = System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }
        said.Multiline = true;
        said.ReadOnly = true;
        said.ScrollBars = ScrollBars.Vertical;
        said.Dock = DockStyle.Fill;
        said.Font = new System.Drawing.Font("Consolas", 9);
        line.Dock = DockStyle.Bottom;
        line.Font = said.Font;
        line.KeyDown += delegate(object o, KeyEventArgs e)
        {
            if (e.KeyCode != Keys.Enter || line.Text.Trim() == "")
                return;
            e.SuppressKeyPress = true;
            Say("> " + line.Text, Server.Ask(line.Text.Trim()));
            line.Text = "";
        };
        var bar = new FlowLayoutPanel();
        bar.Dock = DockStyle.Top;
        bar.Height = 34;
        Add(bar, "How is it", delegate { Say("stats", Server.Ask("stats")); });
        Add(bar, "Who is there", delegate { Say("who", Server.Ask("who")); });
        Add(bar, "Restart in 10 minutes", delegate { Say("restart 10", Server.Ask("restart 10")); });
        Add(bar, "Settings", delegate
        {
            var info = new ProcessStartInfo("notepad.exe", "\"" + System.IO.Path.Combine(System.IO.Path.Combine(Server.Home, "world"), "server.cfg") + "\"");
            info.Verb = "runas";                // the folder is the service's: writing in it takes an administrator
            try { Process.Start(info); } catch (System.ComponentModel.Win32Exception) { }
        });
        Add(bar, "Its folder", delegate { Process.Start(Server.Home); });
        Add(bar, "Remove the server", delegate
        {
            if (MessageBox.Show("The server stops and no longer starts with Windows. The world stays in its folder.", Text, MessageBoxButtons.OKCancel) == DialogResult.OK && Server.Elevated("remove"))
                Close();
        });
        Controls.Add(said);
        Controls.Add(bar);
        Controls.Add(line);
        Shown += delegate { line.Focus(); Say("stats", Server.Ask("stats")); };
    }

    void Add(Control bar, string text, EventHandler what)
    {
        var b = new Button();
        b.Text = text;
        b.AutoSize = true;
        b.Click += what;
        bar.Controls.Add(b);
    }

    void Say(string asked, string answer)
    {
        said.AppendText(asked + Environment.NewLine + answer + Environment.NewLine + Environment.NewLine);
    }
}
