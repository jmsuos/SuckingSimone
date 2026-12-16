using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Management;
using System.Text;
using System.Text.RegularExpressions;
using Microsoft.Win32;

namespace SuckingSimone
{
    // ======================================================================
    //  Programma's
    // ======================================================================
    internal sealed class InstalledProgram
    {
        public bool Store;
        public string Name, Publisher, Version, Date, Uninstall, Modify, Key, Package, Location;
        public long Size = -1;
        public string Type => Store ? "Store-app" : "Bureaublad";   // vertaald bij weergave
    }

    internal static class Programs
    {
        public static List<InstalledProgram> Get(bool includeStore)
        {
            var list = new List<InstalledProgram>();
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (string root in RegistryScanner.UninstallRoots)
            {
                using (var rk = Reg.Open(root))
                {
                    if (rk == null) continue;
                    foreach (string n in rk.GetSubKeyNames())
                    {
                        try
                        {
                            using (var sk = rk.OpenSubKey(n))
                            {
                                if (sk == null) continue;
                                string dn = Reg.GetString(sk, "DisplayName");
                                bool skip = dn.Length == 0
                                    || (sk.GetValue("SystemComponent") is int sc && sc == 1)
                                    || Reg.GetString(sk, "ParentKeyName").Length > 0
                                    || Regex.IsMatch(Reg.GetString(sk, "ReleaseType"), "Update|Hotfix", RegexOptions.IgnoreCase);
                                if (skip) continue;
                                string ver = Reg.GetString(sk, "DisplayVersion");
                                if (!seen.Add(dn + "|" + ver)) continue;
                                long size = -1;
                                object es = sk.GetValue("EstimatedSize");
                                if (es is int i && i > 0) size = (long)i * 1024;
                                string date = Reg.GetString(sk, "InstallDate");
                                var m = Regex.Match(date, @"^(\d{4})(\d{2})(\d{2})$");
                                if (m.Success) date = $"{m.Groups[3].Value}-{m.Groups[2].Value}-{m.Groups[1].Value}";
                                list.Add(new InstalledProgram
                                {
                                    Name = dn, Publisher = Reg.GetString(sk, "Publisher"), Version = ver, Size = size, Date = date,
                                    Uninstall = Reg.GetString(sk, "UninstallString"), Modify = Reg.GetString(sk, "ModifyPath"),
                                    Key = root + "\\" + n, Location = Reg.GetString(sk, "InstallLocation"),
                                });
                            }
                        }
                        catch { }
                    }
                }
            }

            if (includeStore)
            {
                var r = Util.RunPowerShellHidden(
                    "Get-AppxPackage -PackageTypeFilter Main | Where-Object { -not $_.NonRemovable -and $_.SignatureKind -ne 'System' } | " +
                    "ForEach-Object { ($_.Name, $_.Publisher, [string]$_.Version, $_.PackageFullName, $_.InstallLocation) -join \"`t\" }");
                foreach (string line in r.Output.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
                {
                    string[] f = line.Split('\t');
                    if (f.Length < 5) continue;
                    list.Add(new InstalledProgram
                    {
                        Store = true, Name = f[0], Publisher = Regex.Replace(f[1], "^CN=([^,]+).*", "$1"), Version = f[2],
                        Date = "", Package = f[3], Location = f[4],
                    });
                }
            }
            return list.OrderBy(p => p.Name, StringComparer.CurrentCultureIgnoreCase).ToList();
        }

        public static void RemoveStoreApp(InstalledProgram p)
        {
            var r = Util.RunPowerShellHidden("Remove-AppxPackage -Package " + Util.PsQuote(p.Package) + " -ErrorAction Stop");
            if (r.ExitCode != 0)
                throw new Exception(string.IsNullOrWhiteSpace(r.Error) ? L.T("Remove-AppxPackage is mislukt.") : r.Error.Trim());
        }

        /// <summary>Start de verwijderopdracht van een bureaubladprogramma; geeft het proces terug om op te wachten.</summary>
        public static Process StartUninstall(InstalledProgram p)
        {
            string us = p.Uninstall;
            if (Regex.IsMatch(us, @"msiexec(\.exe)?\s+/I\s*\{", RegexOptions.IgnoreCase))
                us = Regex.Replace(us, @"/I\s*\{", "/X{", RegexOptions.IgnoreCase);
            return Process.Start(new ProcessStartInfo("cmd.exe", "/c \"" + us + "\"") { UseShellExecute = true });
        }

        public static string ModifyCommand(InstalledProgram p)
        {
            if (!string.IsNullOrEmpty(p.Modify)) return p.Modify;
            var m = Regex.Match(p.Uninstall ?? "", @"msiexec.*(\{[0-9A-F\-]{36}\})", RegexOptions.IgnoreCase);
            return m.Success ? "msiexec.exe /I" + m.Groups[1].Value : null;
        }
    }

    // ======================================================================
    //  Software-updates (winget)
    // ======================================================================
    internal sealed class WingetUpgrade
    {
        public string Name, Id, Version, Available, Source;
    }

    internal static class Winget
    {
        public static string Path()
        {
            string p = Util.FindOnPath("winget.exe");
            if (p != null) return p;
            p = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Microsoft\WindowsApps\winget.exe");
            return File.Exists(p) ? p : null;
        }

        private static string Column(string line, List<int> starts, int k)
        {
            int a = starts[k];
            if (a >= line.Length) return "";
            int b = k + 1 < starts.Count ? Math.Min(starts[k + 1], line.Length) : line.Length;
            return line.Substring(a, b - a).Trim();
        }

        /// <summary>Beschikbare updates, of null als winget niet gevonden is.</summary>
        public static List<WingetUpgrade> GetUpgrades()
        {
            string wg = Path();
            if (wg == null) return null;
            var r = Util.RunHidden(wg, "upgrade --include-unknown --accept-source-agreements --disable-interactivity", Encoding.UTF8);
            // Voortgangsbalken overschrijven de regel met \r; alleen het laatste stuk telt
            var lines = r.Output.Split('\n').Select(s =>
            {
                s = s.TrimEnd('\r');
                int ix = s.LastIndexOf('\r');
                return ix >= 0 ? s.Substring(ix + 1) : s;
            }).ToList();

            var res = new List<WingetUpgrade>();
            var sep = new Regex(@"^\s*-{10,}\s*$");
            for (int i = 1; i < lines.Count; i++)
            {
                if (!sep.IsMatch(lines[i])) continue;
                string hdr = lines[i - 1];
                var starts = Regex.Matches(hdr, @"\S+").Cast<Match>().Select(m => m.Index).ToList();
                if (starts.Count < 4) continue;
                for (int j = i + 1; j < lines.Count; j++)
                {
                    string l = lines[j];
                    if (l.Length < starts[3] || Regex.IsMatch(l, @"^\s*-{10,}")) break;
                    string id = Column(l, starts, 1);
                    string avail = Column(l, starts, 3);
                    if (id.Length == 0 || Regex.IsMatch(id, @"\s") || avail.Length == 0) continue;
                    res.Add(new WingetUpgrade
                    {
                        Name = Column(l, starts, 0), Id = id, Version = Column(l, starts, 2), Available = avail,
                        Source = starts.Count >= 5 ? Column(l, starts, 4) : "",
                    });
                }
            }
            return res;
        }

        public static Process StartUpgrade(IEnumerable<string> ids)
        {
            string wg = Util.PsQuote(Path());
            string list = string.Join(",", ids.Select(Util.PsQuote));
            string cmd = $"$ids = @({list}); foreach($i in $ids){{ Write-Host ('==> ' + $i) -ForegroundColor Cyan; & {wg} upgrade --id $i -e --accept-source-agreements --accept-package-agreements --silent }}; " +
                         "Write-Host ''; Write-Host " + Util.PsQuote(L.T("Klaar. Dit venster sluit over 5 seconden.")) + "; Start-Sleep 5";
            return Util.StartPowerShellWindow(cmd);
        }

        public static Process StartUpgradeAll()
        {
            string cmd = $"& {Util.PsQuote(Path())} upgrade --all --include-unknown --accept-source-agreements --accept-package-agreements --silent; " +
                         "Write-Host ''; Write-Host " + Util.PsQuote(L.T("Klaar. Dit venster sluit over 5 seconden.")) + "; Start-Sleep 5";
            return Util.StartPowerShellWindow(cmd);
        }
    }

    // ======================================================================
    //  Systeemherstel
    // ======================================================================
    internal sealed class RestorePoint
    {
        public int Seq;
        public DateTime Time;
        public string Desc, Type;
    }

    internal static class RestorePoints
    {
        private static readonly Dictionary<int, string> Types = new Dictionary<int, string>
        {
            [0] = "Programma-installatie", [1] = "Programma verwijderd", [7] = "Systeemcontrolepunt",
            [10] = "Stuurprogramma", [12] = "Instellingen gewijzigd", [13] = "Geannuleerd",
        };

        public static List<RestorePoint> List()
        {
            var list = new List<RestorePoint>();
            try
            {
                var scope = new ManagementScope(@"\\.\root\default");
                using (var s = new ManagementObjectSearcher(scope, new ObjectQuery("SELECT * FROM SystemRestore")))
                {
                    foreach (ManagementObject r in s.Get())
                    {
                        using (r)
                        {
                            int type = Convert.ToInt32(r["RestorePointType"]);
                            list.Add(new RestorePoint
                            {
                                Seq = Convert.ToInt32(r["SequenceNumber"]),
                                Time = ManagementDateTimeConverter.ToDateTime((string)r["CreationTime"]),
                                Desc = r["Description"]?.ToString() ?? "",
                                Type = Types.TryGetValue(type, out string t) ? L.T(t) : type.ToString(),
                            });
                        }
                    }
                }
            }
            catch { }
            return list;
        }

        /// <summary>Maakt een herstelpunt. Geeft null bij succes, anders de foutmelding.</summary>
        public static string Create(string desc)
        {
            const string rk = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore";
            object prev = null;
            // Windows staat standaard maar één herstelpunt per 24 uur toe; tijdelijk uitzetten
            try
            {
                using (var k = Registry.LocalMachine.CreateSubKey(rk))
                {
                    prev = k.GetValue("SystemRestorePointCreationFrequency");
                    k.SetValue("SystemRestorePointCreationFrequency", 0, RegistryValueKind.DWord);
                }
            }
            catch { }

            string err = null;
            try
            {
                using (var mc = new ManagementClass(new ManagementScope(@"\\.\root\default"), new ManagementPath("SystemRestore"), null))
                {
                    // 12 = MODIFY_SETTINGS, 100 = BEGIN_SYSTEM_CHANGE (zoals Checkpoint-Computer)
                    object rv = mc.InvokeMethod("CreateRestorePoint", new object[] { desc, 12, 100 });
                    int code = Convert.ToInt32(rv);
                    if (code != 0) err = L.F("Foutcode {0} (0x{0:X}).", code);
                }
            }
            catch (Exception ex) { err = ex.Message; }

            try
            {
                using (var k = Registry.LocalMachine.CreateSubKey(rk))
                {
                    if (prev != null) k.SetValue("SystemRestorePointCreationFrequency", prev, RegistryValueKind.DWord);
                    else k.DeleteValue("SystemRestorePointCreationFrequency", false);
                }
            }
            catch { }

            if (err == null) App.Log(L.F("Herstelpunt gemaakt: {0}", desc));
            return err;
        }

        /// <summary>Verwijdert herstelpunten via de bijbehorende schaduwkopie. Geeft het aantal mislukte terug.</summary>
        public static int Delete(IEnumerable<RestorePoint> points)
        {
            var shadows = new List<Tuple<string, DateTime>>();
            try
            {
                using (var s = new ManagementObjectSearcher("SELECT ID, InstallDate FROM Win32_ShadowCopy"))
                {
                    foreach (ManagementObject o in s.Get())
                    {
                        using (o)
                        {
                            try { shadows.Add(Tuple.Create(o["ID"].ToString(), ManagementDateTimeConverter.ToDateTime(o["InstallDate"].ToString()))); }
                            catch { }
                        }
                    }
                }
            }
            catch { }

            int fail = 0;
            foreach (var r in points)
            {
                Tuple<string, DateTime> best = null;
                double bd = double.MaxValue;
                foreach (var s in shadows)
                {
                    double d = Math.Abs((s.Item2 - r.Time).TotalMinutes);
                    if (d < bd) { bd = d; best = s; }
                }
                if (best != null && bd <= 15)
                {
                    Util.RunHidden("vssadmin.exe", $"delete shadows /Shadow={best.Item1} /Quiet");
                    App.Log(L.F("Herstelpunt verwijderd: {0}", r.Desc));
                }
                else fail++;
            }
            return fail;
        }
    }

    // ======================================================================
    //  Stuurprogramma's en systeeminformatie
    // ======================================================================
    internal sealed class DriverInfo
    {
        public string Device, Manufacturer, Version, Date, Class;
    }

    internal static class SystemInfo
    {
        public static List<DriverInfo> Drivers()
        {
            var list = new List<DriverInfo>();
            using (var s = new ManagementObjectSearcher("SELECT DeviceName, Manufacturer, DriverVersion, DriverDate, DeviceClass FROM Win32_PnPSignedDriver"))
            {
                foreach (ManagementObject d in s.Get())
                {
                    using (d)
                    {
                        string name = d["DeviceName"]?.ToString();
                        if (string.IsNullOrEmpty(name)) continue;
                        string dt = "";
                        try { if (d["DriverDate"] != null) dt = ManagementDateTimeConverter.ToDateTime(d["DriverDate"].ToString()).ToString("dd-MM-yyyy"); } catch { }
                        list.Add(new DriverInfo
                        {
                            Device = name, Manufacturer = d["Manufacturer"]?.ToString() ?? "", Version = d["DriverVersion"]?.ToString() ?? "",
                            Date = dt, Class = d["DeviceClass"]?.ToString() ?? "",
                        });
                    }
                }
            }
            return list.OrderBy(x => x.Device, StringComparer.CurrentCultureIgnoreCase).ToList();
        }

        public static string Summary()
        {
            try
            {
                string caption = "", version = "", cpu = "";
                double mem = 0;
                using (var s = new ManagementObjectSearcher("SELECT Caption, Version, TotalVisibleMemorySize FROM Win32_OperatingSystem"))
                    foreach (ManagementObject o in s.Get())
                        using (o)
                        {
                            caption = o["Caption"]?.ToString();
                            version = o["Version"]?.ToString();
                            mem = Convert.ToDouble(o["TotalVisibleMemorySize"]) * 1024;
                        }
                using (var s = new ManagementObjectSearcher("SELECT Name FROM Win32_Processor"))
                    foreach (ManagementObject o in s.Get())
                        using (o) { if (cpu.Length == 0) cpu = o["Name"]?.ToString()?.Trim() ?? ""; }
                return $"{caption} ({version})\n{cpu}\n{Util.FormatSize(mem)} " + L.T("werkgeheugen");
            }
            catch { return ""; }
        }
    }
}
