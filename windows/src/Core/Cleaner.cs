using System;
using System.Collections.Generic;
using System.Diagnostics.Eventing.Reader;
using System.IO;
using System.Linq;
using System.Security.Principal;
using System.ServiceProcess;
using System.Windows.Forms;

namespace SuckingSimone
{
    internal sealed class CleanItem
    {
        public string Cat;
        public string Name;
        public string[] Paths = new string[0];
        public bool Default = true;
        public string[] Proc = new string[0];
        public bool Age;                        // leeftijdsfilter (24 uur) toepassen
        public Action<CleanItem> Action;        // eigen actie in plaats van bestanden verwijderen
        public bool ActionOnUiThread;           // actie moet op de UI-thread (klembord, prullenbak)
        public string Warn;
        public string[] Services = new string[0];

        public string Key => Cat + "|" + Name;
    }

    internal sealed class FileSet
    {
        public List<FileInfo> Files = new List<FileInfo>();
        public List<string> Dirs = new List<string>();
        public long Bytes;
    }

    internal sealed class CleanOutcome
    {
        public long Bytes = -1;      // -1 = onbekend
        public int Files = -1;       // -1 = onbekend ("-")
        public int Failed;
        public string Result = "";
    }

    internal sealed class ChromiumBrowser
    {
        public string Name, Dir, Proc;
        public bool Single;
        public ChromiumBrowser(string n, string d, string p, bool single) { Name = n; Dir = d; Proc = p; Single = single; }
    }

    /// <summary>Definitie van alle opschoon-onderdelen en de engine die ze meet en verwijdert.</summary>
    internal static class Cleaner
    {
        public static readonly ChromiumBrowser[] ChromiumBrowsers =
        {
            new ChromiumBrowser("Google Chrome",  @"%LOCALAPPDATA%\Google\Chrome\User Data",              "chrome",  false),
            new ChromiumBrowser("Microsoft Edge", @"%LOCALAPPDATA%\Microsoft\Edge\User Data",             "msedge",  false),
            new ChromiumBrowser("Brave",          @"%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data", "brave",   false),
            new ChromiumBrowser("Vivaldi",        @"%LOCALAPPDATA%\Vivaldi\User Data",                    "vivaldi", false),
            new ChromiumBrowser("Opera",          @"%APPDATA%\Opera Software\Opera Stable",                "opera",   true),
            new ChromiumBrowser("Opera GX",       @"%APPDATA%\Opera Software\Opera GX Stable",             "opera",   true),
        };

        public static List<CleanItem> Items { get; } = Build();

        // ------------------------------------------------------------------
        //  Onderdelen
        // ------------------------------------------------------------------
        private static List<CleanItem> Build()
        {
            var list = new List<CleanItem>();

            void Add(string cat, string name, string[] paths, bool def = true, string[] proc = null, bool age = false,
                     Action<CleanItem> action = null, bool onUi = false, string warn = null, string[] services = null, bool detect = false)
            {
                if (detect && !AnyPathExists(paths)) return;
                list.Add(new CleanItem
                {
                    Cat = cat, Name = name, Paths = paths ?? new string[0], Default = def, Proc = proc ?? new string[0],
                    Age = age, Action = action, ActionOnUiThread = onUi, Warn = warn, Services = services ?? new string[0],
                });
            }

            // ---- Windows ----
            const string W = "Windows";
            Add(W, "Tijdelijke bestanden (gebruiker)", new[] { @"%TEMP%\*" }, age: true);
            Add(W, "Tijdelijke bestanden (Windows)", new[] { @"%WINDIR%\Temp\*" }, age: true);

            string sid;
            using (var id = WindowsIdentity.GetCurrent()) sid = id.User?.Value ?? "";
            string[] rbPaths = DriveInfo.GetDrives()
                .Where(d => { try { return d.DriveType == DriveType.Fixed && d.IsReady; } catch { return false; } })
                .Select(d => d.RootDirectory.FullName + @"$Recycle.Bin\" + sid + @"\$*").ToArray();
            Add(W, "Prullenbak legen", rbPaths, onUi: true, action: _ =>
                NativeMethods.SHEmptyRecycleBin(IntPtr.Zero, null,
                    NativeMethods.SHERB_NOCONFIRMATION | NativeMethods.SHERB_NOPROGRESSUI | NativeMethods.SHERB_NOSOUND));

            Add(W, "Miniatuur- en pictogramcache", new[] {
                @"%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db",
                @"%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache_*.db" });
            Add(W, "Internetcache (INetCache)", new[] { @"%LOCALAPPDATA%\Microsoft\Windows\INetCache\*" });
            Add(W, "Windows-foutrapportage", new[] {
                @"%PROGRAMDATA%\Microsoft\Windows\WER\ReportArchive\*",
                @"%PROGRAMDATA%\Microsoft\Windows\WER\ReportQueue\*",
                @"%PROGRAMDATA%\Microsoft\Windows\WER\Temp\*",
                @"%LOCALAPPDATA%\Microsoft\Windows\WER\*" });
            Add(W, "Geheugendumps", new[] { @"%WINDIR%\MEMORY.DMP", @"%WINDIR%\Minidump\*", @"%LOCALAPPDATA%\CrashDumps\*" });
            Add(W, "DirectX/GPU-shadercache", new[] {
                @"%LOCALAPPDATA%\D3DSCache\*", @"%LOCALAPPDATA%\NVIDIA\DXCache\*", @"%LOCALAPPDATA%\NVIDIA\GLCache\*",
                @"%LOCALAPPDATA%\AMD\DxCache\*", @"%LOCALAPPDATA%\AMD\GLCache\*", @"%LOCALAPPDATA%\Intel\ShaderCache\*" });
            Add(W, "Windows-logbestanden", new[] {
                @"%WINDIR%\Logs\CBS\*.log", @"%WINDIR%\Logs\DISM\*.log", @"%WINDIR%\Logs\MoSetup\*.log",
                @"%WINDIR%\Panther\*.log", @"%WINDIR%\*.log", @"%WINDIR%\Debug\*.log" }, age: true);
            Add(W, "Windows Update-downloadcache", new[] { @"%WINDIR%\SoftwareDistribution\Download\*" }, def: false,
                services: new[] { "wuauserv", "bits" });
            Add(W, "Delivery Optimization-cache",
                new[] { @"%WINDIR%\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache\*" }, def: false,
                action: it =>
                {
                    var r = Util.RunPowerShellHidden(
                        "if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) { Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue; exit 0 } else { exit 3 }");
                    if (r.ExitCode != 0) RemoveItemFiles(it);
                });
            Add(W, "Prefetch-gegevens", new[] { @"%WINDIR%\Prefetch\*.pf" }, def: false,
                warn: "Windows bouwt Prefetch opnieuw op; de eerste starts van programma's kunnen daarna iets trager zijn.");
            Add(W, "Recente documenten", new[] { @"%APPDATA%\Microsoft\Windows\Recent\*.lnk" }, def: false);
            Add(W, "Jumplists (taakbalk)", new[] {
                @"%APPDATA%\Microsoft\Windows\Recent\AutomaticDestinations\*",
                @"%APPDATA%\Microsoft\Windows\Recent\CustomDestinations\*" }, def: false);
            Add(W, "DNS-cache", new string[0], action: _ =>
            {
                bool ok = false;
                try { ok = NativeMethods.DnsFlushResolverCache(); } catch { }
                if (!ok) Util.RunHidden("ipconfig.exe", "/flushdns");
            });
            Add(W, "Klembord", new string[0], def: false, onUi: true, action: _ => Clipboard.Clear());
            Add(W, "Windows-gebeurtenislogboeken", new string[0], def: false,
                warn: "Gebeurtenislogboeken zijn nuttig bij het oplossen van problemen. Weet je zeker dat je ze wilt wissen?",
                action: _ =>
                {
                    var sess = EventLogSession.GlobalSession;
                    foreach (string log in sess.GetLogNames())
                    {
                        try { sess.ClearLog(log); } catch { }
                    }
                });

            // ---- Browsers (Chromium) ----
            const string msgCookies = "Door cookies te verwijderen word je op (bijna) alle websites uitgelogd.";
            const string msgSession = "Je open tabbladen worden bij de volgende start niet meer hersteld.";
            foreach (var b in ChromiumBrowsers)
            {
                if (!Directory.Exists(Util.Expand(b.Dir))) continue;
                string[] roots = b.Single
                    ? new[] { b.Dir, b.Dir.Replace("%APPDATA%", "%LOCALAPPDATA%") }
                    : new[] { b.Dir + @"\*" };
                string[] proc = { b.Proc };
                Add(b.Name, "Internetcache", JoinRel(roots, @"Cache\*", @"Code Cache\*", @"GPUCache\*", @"Service Worker\CacheStorage\*",
                    @"Service Worker\ScriptCache\*", @"DawnCache\*", @"DawnGraphiteCache\*", @"DawnWebGPUCache\*"), proc: proc);
                Add(b.Name, "Geschiedenis en downloadlijst", JoinRel(roots, "History", "History-journal", "Visited Links", "Top Sites",
                    "Top Sites-journal", "Shortcuts", "Shortcuts-journal"), def: false, proc: proc);
                Add(b.Name, "Cookies", JoinRel(roots, @"Network\Cookies", @"Network\Cookies-journal", "Cookies", "Cookies-journal"),
                    def: false, proc: proc, warn: msgCookies);
                Add(b.Name, "Sessie (open tabbladen)", JoinRel(roots, @"Sessions\*", "Current Session", "Current Tabs", "Last Session", "Last Tabs"),
                    def: false, proc: proc, warn: msgSession);
            }

            // ---- Firefox ----
            string[] ffRoots = { @"%APPDATA%\Mozilla\Firefox\Profiles\*", @"%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*" };
            if (Directory.Exists(Util.Expand(@"%APPDATA%\Mozilla\Firefox\Profiles")))
            {
                const string F = "Mozilla Firefox";
                string[] ff = { "firefox" };
                Add(F, "Internetcache", JoinRel(ffRoots, @"cache2\*", @"startupCache\*", @"thumbnails\*", @"jumpListCache\*", @"shader-cache\*"), proc: ff);
                Add(F, "Cookies", JoinRel(ffRoots, "cookies.sqlite", "cookies.sqlite-wal", "cookies.sqlite-shm"), def: false, proc: ff, warn: msgCookies);
                Add(F, "Formuliergeschiedenis", JoinRel(ffRoots, "formhistory.sqlite"), def: false, proc: ff);
                Add(F, "Sessie (open tabbladen)", JoinRel(ffRoots, "sessionstore.jsonlz4", @"sessionstore-backups\*"), def: false, proc: ff, warn: msgSession);
            }

            // ---- Toepassingen (alleen als ze geinstalleerd zijn) ----
            const string A = "Toepassingen";
            Add(A, "Microsoft Teams (cache)", new[] {
                @"%APPDATA%\Microsoft\Teams\Cache\*", @"%APPDATA%\Microsoft\Teams\Code Cache\*", @"%APPDATA%\Microsoft\Teams\GPUCache\*",
                @"%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Cache\*",
                @"%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Code Cache\*" },
                proc: new[] { "ms-teams", "Teams" }, detect: true);
            Add(A, "Discord (cache)", new[] { @"%APPDATA%\discord\Cache\*", @"%APPDATA%\discord\Code Cache\*", @"%APPDATA%\discord\GPUCache\*" },
                proc: new[] { "Discord" }, detect: true);
            Add(A, "Spotify (cache)", new[] { @"%LOCALAPPDATA%\Spotify\Storage\*", @"%LOCALAPPDATA%\Spotify\Data\*" },
                proc: new[] { "Spotify" }, detect: true);
            Add(A, "Steam (webcache)", new[] { @"%LOCALAPPDATA%\Steam\htmlcache\*" }, proc: new[] { "steam", "steamwebhelper" }, detect: true);
            Add(A, "Visual Studio Code (cache)", new[] { @"%APPDATA%\Code\Cache\*", @"%APPDATA%\Code\CachedData\*", @"%APPDATA%\Code\Code Cache\*", @"%APPDATA%\Code\GPUCache\*" },
                proc: new[] { "Code" }, detect: true);
            Add(A, "Microsoft Office (documentcache)", new[] { @"%LOCALAPPDATA%\Microsoft\Office\16.0\OfficeFileCache\*" }, def: false,
                proc: new[] { "WINWORD", "EXCEL", "POWERPNT", "OUTLOOK" }, detect: true);
            Add(A, "Java (cache)", new[] { @"%USERPROFILE%\AppData\LocalLow\Sun\Java\Deployment\cache\*" }, detect: true);
            Add(A, "NVIDIA (installatieresten)", new[] { @"%PROGRAMDATA%\NVIDIA Corporation\Downloader\*", @"%PROGRAMDATA%\NVIDIA Corporation\NetService\*" }, detect: true);

            return list;
        }

        private static string[] JoinRel(string[] roots, params string[] rels)
            => roots.SelectMany(r => rels.Select(x => r + "\\" + x)).ToArray();

        private static bool AnyPathExists(string[] paths)
        {
            foreach (string p in paths ?? new string[0])
            {
                string x = Util.Expand(p);
                string probe = x.EndsWith(@"\*") ? x.Substring(0, x.Length - 2) : Path.GetDirectoryName(x);
                if (!string.IsNullOrEmpty(probe) && Util.ExpandPath(probe).Count > 0) return true;
            }
            return false;
        }

        // ------------------------------------------------------------------
        //  Engine
        // ------------------------------------------------------------------
        public static FileSet GetItemFiles(CleanItem item)
        {
            var r = new FileSet();
            DateTime? cut = null;
            if (item.Age && App.Opt.AgeFilter) cut = DateTime.Now.AddHours(-24);
            bool anyExcl = App.Opt.Exclusions.Count > 0;

            foreach (string p in item.Paths)
            {
                foreach (string t in Util.ExpandPath(p))
                {
                    if (Util.IsExcluded(t)) continue;
                    try
                    {
                        if (Directory.Exists(t))
                        {
                            var di = new DirectoryInfo(t);
                            if ((di.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                            r.Dirs.Add(t);
                            var stack = new Stack<DirectoryInfo>();
                            stack.Push(di);
                            while (stack.Count > 0)
                            {
                                var d = stack.Pop();
                                try
                                {
                                    foreach (var f in d.EnumerateFiles())
                                    {
                                        if (cut.HasValue && f.LastWriteTime > cut.Value) continue;
                                        if (anyExcl && Util.IsExcluded(f.FullName)) continue;
                                        r.Files.Add(f);
                                    }
                                }
                                catch { }
                                try
                                {
                                    foreach (var s in d.EnumerateDirectories())
                                        if ((s.Attributes & FileAttributes.ReparsePoint) == 0) stack.Push(s);
                                }
                                catch { }
                            }
                        }
                        else if (File.Exists(t))
                        {
                            var f = new FileInfo(t);
                            if (cut.HasValue && f.LastWriteTime > cut.Value) continue;
                            r.Files.Add(f);
                        }
                    }
                    catch { }
                }
            }
            foreach (var f in r.Files)
            {
                try { r.Bytes += f.Length; } catch { }
            }
            return r;
        }

        private static void SecureOverwrite(string path, long length)
        {
            try
            {
                using (var fs = new FileStream(path, FileMode.Open, FileAccess.Write, FileShare.None))
                {
                    var buf = new byte[65536];
                    long left = length;
                    while (left > 0)
                    {
                        int n = (int)Math.Min(left, buf.Length);
                        fs.Write(buf, 0, n);
                        left -= n;
                    }
                    fs.Flush(true);
                }
            }
            catch { }
        }

        private static void RemoveEmptyDirs(string dir)
        {
            var subs = new List<string>();
            var stack = new Stack<string>();
            stack.Push(dir);
            while (stack.Count > 0)
            {
                string d = stack.Pop();
                try
                {
                    foreach (var s in new DirectoryInfo(d).EnumerateDirectories())
                    {
                        if ((s.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                        subs.Add(s.FullName);
                        stack.Push(s.FullName);
                    }
                }
                catch { }
            }
            foreach (string s in subs.OrderByDescending(x => x.Length))
            {
                try { Directory.Delete(s, false); } catch { }
            }
            try { Directory.Delete(dir, false); } catch { }
        }

        public static CleanOutcome RemoveItemFiles(CleanItem item)
        {
            var r = GetItemFiles(item);
            var o = new CleanOutcome { Bytes = 0, Files = 0 };
            bool secure = App.Opt.Secure;
            foreach (var f in r.Files)
            {
                try
                {
                    long len = f.Length;
                    if ((f.Attributes & FileAttributes.ReadOnly) != 0) f.Attributes = FileAttributes.Normal;
                    if (secure) SecureOverwrite(f.FullName, len);
                    File.Delete(f.FullName);
                    if (!File.Exists(f.FullName)) { o.Bytes += len; o.Files++; }
                    else o.Failed++;
                }
                catch { o.Failed++; }
            }
            foreach (string d in r.Dirs) RemoveEmptyDirs(d);
            return o;
        }

        /// <summary>Eén onderdeel analyseren of opschonen. Draait op een achtergrond-thread, behalve als ActionOnUiThread.</summary>
        public static CleanOutcome Process(CleanItem it, bool analyze)
        {
            var o = new CleanOutcome();
            try
            {
                if (analyze)
                {
                    if (it.Paths.Length > 0)
                    {
                        var r = GetItemFiles(it);
                        o.Bytes = r.Bytes;
                        o.Files = r.Files.Count;
                    }
                    o.Result = L.T("Wordt opgeschoond");
                    return o;
                }

                foreach (string svc in it.Services) StopService(svc);
                try
                {
                    if (it.Action != null)
                    {
                        FileSet pre = it.Paths.Length > 0 ? GetItemFiles(it) : null;
                        it.Action(it);
                        if (pre != null)
                        {
                            var post = GetItemFiles(it);
                            o.Bytes = Math.Max(0, pre.Bytes - post.Bytes);
                            o.Files = Math.Max(0, pre.Files.Count - post.Files.Count);
                        }
                        o.Result = L.T("Uitgevoerd");
                    }
                    else
                    {
                        var r = RemoveItemFiles(it);
                        o.Bytes = r.Bytes;
                        o.Files = r.Files;
                        o.Failed = r.Failed;
                        o.Result = r.Failed > 0 ? L.F("{0} overgeslagen (in gebruik)", r.Failed) : L.T("Opgeschoond");
                    }
                }
                finally
                {
                    foreach (string svc in it.Services) StartService(svc);
                }
            }
            catch (Exception ex)
            {
                o.Result = L.T("Fout: ") + ex.Message;
            }
            return o;
        }

        private static void StopService(string name)
        {
            try
            {
                using (var sc = new ServiceController(name))
                {
                    if (sc.Status == ServiceControllerStatus.Stopped) return;
                    sc.Stop();
                    sc.WaitForStatus(ServiceControllerStatus.Stopped, TimeSpan.FromSeconds(20));
                }
            }
            catch { }
        }

        private static void StartService(string name)
        {
            try
            {
                using (var sc = new ServiceController(name))
                {
                    if (sc.Status == ServiceControllerStatus.Running) return;
                    sc.Start();
                }
            }
            catch { }
        }
    }
}
