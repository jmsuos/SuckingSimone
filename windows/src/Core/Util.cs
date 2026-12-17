using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using Microsoft.VisualBasic.FileIO;
using Microsoft.Win32;

namespace SuckingSimone
{
    /// <summary>Algemene hulpfuncties: grootte, paden, uitsluitingen, Verkenner/Regedit.</summary>
    internal static class Util
    {
        private const double KB = 1024d, MB = KB * 1024, GB = MB * 1024, TB = GB * 1024;

        public static string FormatSize(double bytes)
        {
            var c = CultureInfo.CurrentCulture;
            if (bytes < 0) return "-";
            if (bytes >= TB) return (bytes / TB).ToString("N2", c) + " TB";
            if (bytes >= GB) return (bytes / GB).ToString("N2", c) + " GB";
            if (bytes >= MB) return (bytes / MB).ToString("N1", c) + " MB";
            if (bytes >= KB) return (bytes / KB).ToString("N0", c) + " KB";
            return bytes.ToString("N0", c) + " B";
        }

        public static string Windir => Environment.GetFolderPath(Environment.SpecialFolder.Windows);

        public static string Expand(string p) => Environment.ExpandEnvironmentVariables(p ?? "");

        public static bool PathExists(string p)
        {
            try { return File.Exists(p) || Directory.Exists(p); } catch { return false; }
        }

        public static bool IsExcluded(string path)
        {
            foreach (string e in App.Opt.Exclusions)
                if (!string.IsNullOrEmpty(e) && path.StartsWith(e, StringComparison.OrdinalIgnoreCase)) return true;
            return false;
        }

        public static void OpenInExplorer(string path)
        {
            if (string.IsNullOrEmpty(path)) return;
            try
            {
                if (File.Exists(path)) Process.Start("explorer.exe", "/select,\"" + path + "\"");
                else if (Directory.Exists(path)) Process.Start("explorer.exe", "\"" + path + "\"");
            }
            catch { }
        }

        public static void OpenRegeditAt(string key)
        {
            try
            {
                using (var k = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Applets\Regedit"))
                    k.SetValue("LastKey", "Computer\\" + key);
                Process.Start("regedit.exe", "-m");
            }
            catch { }
        }

        public static void Launch(string target, string args = null)
        {
            try { Process.Start(new ProcessStartInfo(target, args ?? "") { UseShellExecute = true }); } catch { }
        }

        public static void RecycleFile(string path)
            => FileSystem.DeleteFile(path, UIOption.OnlyErrorDialogs, RecycleOption.SendToRecycleBin);

        public static void RecycleDirectory(string path)
            => FileSystem.DeleteDirectory(path, UIOption.OnlyErrorDialogs, RecycleOption.SendToRecycleBin);

        /// <summary>Tekstbalkje van blokjes, bijv. "██████▍" voor 64% (breedte = aantal hele blokjes).</summary>
        public static string Bar(double percent, int width = 10)
        {
            if (double.IsNaN(percent) || percent <= 0) return "";
            double units = Math.Min(percent, 100) / 100.0 * width * 8;
            int full = (int)(units / 8), part = (int)Math.Round(units % 8);
            if (part == 8) { full++; part = 0; }
            string s = new string('█', full);
            if (part > 0 && full < width) s += "▏▎▍▌▋▊▉"[part - 1].ToString();
            return s.Length == 0 ? "▏" : s;
        }

        /// <summary>Map of bestand volledig verwijderen, ook als er alleen-lezen bestanden in staan.</summary>
        public static void DeleteTree(string path)
        {
            if (File.Exists(path))
            {
                File.SetAttributes(path, FileAttributes.Normal);
                File.Delete(path);
                return;
            }
            if (!Directory.Exists(path)) return;
            var di = new DirectoryInfo(path);
            if ((di.Attributes & FileAttributes.ReparsePoint) == 0)
            {
                foreach (var f in di.EnumerateFiles("*", System.IO.SearchOption.AllDirectories))
                {
                    try { if ((f.Attributes & FileAttributes.ReadOnly) != 0) f.Attributes = FileAttributes.Normal; } catch { }
                }
            }
            Directory.Delete(path, true);
        }

        // ------------------------------------------------------------------
        //  Jokertekens in paden (* en ?) uitvouwen, in elk deel van het pad
        // ------------------------------------------------------------------
        private static readonly Dictionary<string, Regex> WildcardCache = new Dictionary<string, Regex>();

        private static Regex WildcardRegex(string pattern)
        {
            lock (WildcardCache)
            {
                if (!WildcardCache.TryGetValue(pattern, out Regex rx))
                {
                    string r = "^" + Regex.Escape(pattern).Replace(@"\*", ".*").Replace(@"\?", ".") + "$";
                    rx = new Regex(r, RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
                    WildcardCache[pattern] = rx;
                }
                return rx;
            }
        }

        /// <summary>Geeft alle bestaande bestanden en mappen die bij een pad met jokertekens horen.</summary>
        public static List<string> ExpandPath(string pattern)
        {
            var none = new List<string>();
            string p = Expand(pattern);
            string root;
            try { root = Path.GetPathRoot(p); } catch { return none; }
            if (string.IsNullOrEmpty(root)) return none;

            string[] segs = p.Substring(root.Length).Split(new[] { '\\' }, StringSplitOptions.RemoveEmptyEntries);
            var current = new List<string> { root };
            for (int i = 0; i < segs.Length && current.Count > 0; i++)
            {
                bool last = i == segs.Length - 1;
                string seg = segs[i];
                bool wild = seg.IndexOfAny(new[] { '*', '?' }) >= 0;
                var next = new List<string>();
                foreach (string dir in current)
                {
                    if (!wild)
                    {
                        string c = Path.Combine(dir, seg);
                        if (last ? PathExists(c) : Directory.Exists(c)) next.Add(c);
                        continue;
                    }
                    Regex rx = WildcardRegex(seg);
                    try
                    {
                        IEnumerable<string> entries = last ? Directory.EnumerateFileSystemEntries(dir) : Directory.EnumerateDirectories(dir);
                        foreach (string e in entries)
                            if (rx.IsMatch(Path.GetFileName(e))) next.Add(e);
                    }
                    catch { }
                }
                current = next;
            }
            return current;
        }

        /// <summary>Snelle recursieve bestandswandeling (slaat junctions/symlinks over).</summary>
        public static long FileWalk(string root, Action<FileInfo> onFile, Func<bool> cancelled, Action<long, string> report)
        {
            var stack = new Stack<string>();
            stack.Push(root);
            long n = 0;
            while (stack.Count > 0 && !cancelled())
            {
                string d = stack.Pop();
                var di = new DirectoryInfo(d);
                try
                {
                    foreach (var f in di.EnumerateFiles())
                    {
                        onFile(f);
                        n++;
                        if (n % 400 == 0)
                        {
                            report?.Invoke(n, d);
                            if (cancelled()) break;
                        }
                    }
                }
                catch { }
                try
                {
                    foreach (var s in di.EnumerateDirectories())
                        if ((s.Attributes & FileAttributes.ReparsePoint) == 0) stack.Push(s.FullName);
                }
                catch { }
            }
            return n;
        }

        // ------------------------------------------------------------------
        //  Opdrachtregels en bestandscontrole (gebruikt door register en opstarten)
        // ------------------------------------------------------------------
        private static readonly Regex ExeInCommand = new Regex(@"^(.+?\.(exe|com|bat|cmd|dll|scr|cpl|msc|vbs|js|ps1|lnk))(\s|,|$)", RegexOptions.IgnoreCase);

        public static string GetExeFromCommand(string cmd)
        {
            if (string.IsNullOrWhiteSpace(cmd)) return null;
            string c = Expand(cmd.Trim());
            if (c.StartsWith("\""))
            {
                int end = c.IndexOf('"', 1);
                return end > 1 ? c.Substring(1, end - 1) : null;
            }
            var m = ExeInCommand.Match(c);
            if (m.Success) return m.Groups[1].Value;
            return Regex.Split(c, @"\s+")[0];
        }

        /// <summary>
        /// Bestaat dit bestand? Bij twijfel (netwerkpad, relatief pad, ongeldige tekens) wordt "ja" geantwoord,
        /// zodat er nooit iets ten onrechte als ontbrekend wordt gemeld.
        /// </summary>
        public static bool FileExistsLoose(string p)
        {
            if (string.IsNullOrWhiteSpace(p)) return true;
            p = Expand(p.Trim().Trim('"'));
            if (p.StartsWith(@"\\")) return true;                                  // netwerkpad: niet controleren
            if (p.IndexOfAny(Path.GetInvalidPathChars()) >= 0) return true;
            try
            {
                if (!Regex.IsMatch(p, @"^[A-Za-z]:\\"))
                {
                    if (p.Contains("\\")) return true;                             // relatief pad: onbekend, niet melden
                    if (PathExists(Path.Combine(Windir, "System32", p))) return true;
                    if (PathExists(Path.Combine(Windir, p))) return true;
                    return FindOnPath(p) != null;
                }
                if (PathExists(p)) return true;
                if (Regex.IsMatch(p, @"\\System32\\", RegexOptions.IgnoreCase))
                {
                    string alt = Regex.Replace(p, @"\\System32\\", @"\SysWOW64\", RegexOptions.IgnoreCase);
                    if (PathExists(alt)) return true;
                }
                return false;
            }
            catch { return true; }
        }

        public static string FindOnPath(string name)
        {
            string[] exts = (Environment.GetEnvironmentVariable("PATHEXT") ?? ".COM;.EXE;.BAT;.CMD")
                .Split(new[] { ';' }, StringSplitOptions.RemoveEmptyEntries);
            foreach (string dir in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(new[] { ';' }, StringSplitOptions.RemoveEmptyEntries))
            {
                try
                {
                    string d = Expand(dir.Trim().Trim('"'));
                    string c = Path.Combine(d, name);
                    if (File.Exists(c)) return c;
                    foreach (string e in exts)
                        if (File.Exists(c + e)) return c + e;
                }
                catch { }
            }
            return null;
        }

        // ------------------------------------------------------------------
        //  Processen
        // ------------------------------------------------------------------
        public sealed class RunResult
        {
            public int ExitCode = -1;
            public string Output = "";
            public string Error = "";
        }

        /// <summary>Start een programma onzichtbaar en wacht tot het klaar is.</summary>
        public static RunResult RunHidden(string exe, string args, Encoding outputEncoding = null, int timeoutMs = 10 * 60 * 1000)
        {
            var r = new RunResult();
            try
            {
                var psi = new ProcessStartInfo(exe, args)
                {
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true,
                    StandardOutputEncoding = outputEncoding ?? Encoding.Default,
                    StandardErrorEncoding = outputEncoding ?? Encoding.Default,
                };
                using (var p = Process.Start(psi))
                {
                    var err = p.StandardError.ReadToEndAsync();
                    r.Output = p.StandardOutput.ReadToEnd();
                    if (!p.WaitForExit(timeoutMs)) { try { p.Kill(); } catch { } }
                    r.Error = err.Result;
                    r.ExitCode = p.HasExited ? p.ExitCode : -1;
                }
            }
            catch (Exception ex) { r.Error = ex.Message; }
            return r;
        }

        public static string PowerShellExe => Path.Combine(Windir, @"System32\WindowsPowerShell\v1.0\powershell.exe");

        private static string Encode(string command) => Convert.ToBase64String(Encoding.Unicode.GetBytes(command));

        /// <summary>Voert een PowerShell-opdracht onzichtbaar uit (uitvoer als UTF-8).</summary>
        public static RunResult RunPowerShellHidden(string command)
        {
            string cmd = "[Console]::OutputEncoding = [Text.Encoding]::UTF8; $ProgressPreference = 'SilentlyContinue'; " + command;
            return RunHidden(PowerShellExe, "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand " + Encode(cmd), Encoding.UTF8);
        }

        /// <summary>Opent een zichtbaar PowerShell-venster met deze opdracht (voor lange taken met eigen voortgang).</summary>
        public static Process StartPowerShellWindow(string command)
        {
            return Process.Start(new ProcessStartInfo(PowerShellExe, "-NoProfile -ExecutionPolicy Bypass -EncodedCommand " + Encode(command))
            {
                UseShellExecute = true,
            });
        }

        public static Task WaitForExitAsync(Process p)
        {
            if (p == null) return Task.CompletedTask;
            return Task.Run(() => { try { p.WaitForExit(); } catch { } });
        }

        /// <summary>Tekst veilig tussen enkele aanhalingstekens zetten voor PowerShell.</summary>
        public static string PsQuote(string s) => "'" + (s ?? "").Replace("'", "''") + "'";
    }

    /// <summary>Hulpfuncties voor het register, met sleutels als volledige tekst (HKEY_...\pad).</summary>
    internal static class Reg
    {
        public static RegistryKey Base(string hive)
        {
            switch (hive.ToUpperInvariant())
            {
                case "HKEY_LOCAL_MACHINE": return Registry.LocalMachine;
                case "HKEY_CURRENT_USER": return Registry.CurrentUser;
                case "HKEY_CLASSES_ROOT": return Registry.ClassesRoot;
                case "HKEY_USERS": return Registry.Users;
            }
            return null;
        }

        public static RegistryKey Open(string full, bool write = false)
        {
            string[] parts = full.Split(new[] { '\\' }, 2);
            RegistryKey b = Base(parts[0]);
            if (b == null) return null;
            if (parts.Length < 2 || parts[1].Length == 0) return b;
            try { return b.OpenSubKey(parts[1], write); } catch { return null; }
        }

        public static RegistryKey Create(string full)
        {
            string[] parts = full.Split(new[] { '\\' }, 2);
            return Base(parts[0])?.CreateSubKey(parts[1]);
        }

        public static string GetString(RegistryKey k, string name)
        {
            try { return k.GetValue(name)?.ToString() ?? ""; } catch { return ""; }
        }

        /// <summary>Verwijdert een sleutel met alles eronder.</summary>
        public static bool DeleteKeyTree(string full)
        {
            int idx = full.LastIndexOf('\\');
            if (idx <= 0) return false;
            using (var pk = Open(full.Substring(0, idx), true))
            {
                if (pk == null) return false;
                pk.DeleteSubKeyTree(full.Substring(idx + 1), false);
                return true;
            }
        }

        /// <summary>Exporteert sleutels met reg.exe naar één .reg-bestand in de back-upmap.</summary>
        public static string Backup(IEnumerable<string> keys)
        {
            string backup = Path.Combine(App.BackupDir, $"register-{DateTime.Now:yyyyMMdd-HHmmss}.reg");
            var sb = new StringBuilder();
            sb.AppendLine("Windows Registry Editor Version 5.00");
            foreach (string k in keys.Distinct(StringComparer.OrdinalIgnoreCase))
            {
                string tmp = Path.GetTempFileName();
                try
                {
                    Util.RunHidden("reg.exe", $"export \"{k}\" \"{tmp}\" /y");
                    if (new FileInfo(tmp).Length > 0)
                        foreach (string l in File.ReadAllLines(tmp, Encoding.Unicode).Skip(1)) sb.AppendLine(l);
                }
                catch { }
                finally { try { File.Delete(tmp); } catch { } }
            }
            File.WriteAllText(backup, sb.ToString(), Encoding.Unicode);
            return backup;
        }
    }
}
