using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using Microsoft.Win32;

namespace SuckingSimone
{
    internal sealed class RegIssue
    {
        public string Cat, Problem, Key, Value, Data;   // Value == null: hele sleutel verwijderen
    }

    internal sealed class RegCheck
    {
        public string Name;
        public bool Default;
        public Action<List<RegIssue>> Run;
    }

    internal sealed class RegRepairResult
    {
        public int Ok, Fail;
        public string Backup;
    }

    /// <summary>Zoekt naar ongeldige verwijzingen in het register en repareert ze (met back-up).</summary>
    internal static class RegistryScanner
    {
        public static readonly string[] UninstallRoots =
        {
            @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
            @"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
            @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall",
        };

        public static readonly RegCheck[] Checks =
        {
            new RegCheck { Name = "Gedeelde DLL's (SharedDLLs)",        Default = true,  Run = SharedDlls },
            new RegCheck { Name = "Toepassingspaden (App Paths)",       Default = true,  Run = AppPaths },
            new RegCheck { Name = "Programma-installaties (Uninstall)", Default = true,  Run = Uninstall },
            new RegCheck { Name = "Opstartvermeldingen (Run)",          Default = true,  Run = RunKeys },
            new RegCheck { Name = "MUI-cache",                          Default = true,  Run = MuiCache },
            new RegCheck { Name = "Installer-mappen",                   Default = true,  Run = InstallerFolders },
            new RegCheck { Name = "Lettertypen",                        Default = true,  Run = Fonts },
            new RegCheck { Name = "Windows-services (geavanceerd)",     Default = false, Run = Services },
        };

        private static void Add(List<RegIssue> l, string cat, string problem, string key, string value, string data)
            => l.Add(new RegIssue { Cat = cat, Problem = problem, Key = key, Value = value, Data = data });

        private static void SharedDlls(List<RegIssue> l)
        {
            foreach (string kp in new[] { @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\SharedDLLs",
                                          @"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\SharedDLLs" })
            {
                using (var k = Reg.Open(kp))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetValueNames())
                        if (!string.IsNullOrEmpty(n) && !Util.FileExistsLoose(n)) Add(l, "Gedeelde DLL's", L.T("Ontbrekend gedeeld bestand"), kp, n, n);
                }
            }
        }

        private static void AppPaths(List<RegIssue> l)
        {
            foreach (string kp in new[] { @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths",
                                          @"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths",
                                          @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\App Paths" })
            {
                using (var k = Reg.Open(kp))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetSubKeyNames())
                    {
                        try
                        {
                            string v;
                            using (var sk = k.OpenSubKey(n)) { if (sk == null) continue; v = Reg.GetString(sk, ""); }
                            string exe = Util.GetExeFromCommand(v);
                            if (!string.IsNullOrEmpty(exe) && !Util.FileExistsLoose(exe))
                                Add(l, "Toepassingspaden", L.T("Programma bestaat niet meer"), kp + "\\" + n, null, exe);
                        }
                        catch { }
                    }
                }
            }
        }

        private static void Uninstall(List<RegIssue> l)
        {
            foreach (string kp in UninstallRoots)
            {
                using (var k = Reg.Open(kp))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetSubKeyNames())
                    {
                        try
                        {
                            string dn, us;
                            using (var sk = k.OpenSubKey(n))
                            {
                                if (sk == null) continue;
                                dn = Reg.GetString(sk, "DisplayName");
                                us = Reg.GetString(sk, "UninstallString");
                            }
                            if (dn.Length == 0 || us.Length == 0 || us.IndexOf("msiexec", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                            string exe = Util.GetExeFromCommand(us);
                            if (!string.IsNullOrEmpty(exe) && !Util.FileExistsLoose(exe))
                                Add(l, "Programma-installaties", L.F("Verwijderprogramma ontbreekt: {0}", dn), kp + "\\" + n, null, exe);
                        }
                        catch { }
                    }
                }
            }
        }

        private static void RunKeys(List<RegIssue> l)
        {
            foreach (var s in StartupManager.RunSources)
            {
                using (var k = Reg.Open(s.Key))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetValueNames())
                    {
                        if (string.IsNullOrEmpty(n)) continue;
                        string exe = Util.GetExeFromCommand(Reg.GetString(k, n));
                        if (!string.IsNullOrEmpty(exe) && !Util.FileExistsLoose(exe))
                            Add(l, "Opstartvermeldingen", L.F("Opstartprogramma bestaat niet meer: {0}", n), s.Key, n, exe);
                    }
                }
            }
        }

        private static readonly Regex MuiRx = new Regex(@"^([A-Za-z]:\\.+?\.exe)\.(FriendlyAppName|ApplicationCompany)$", RegexOptions.IgnoreCase);

        private static void MuiCache(List<RegIssue> l)
        {
            const string kp = @"HKEY_CURRENT_USER\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache";
            using (var k = Reg.Open(kp))
            {
                if (k == null) return;
                foreach (string n in k.GetValueNames())
                {
                    var m = MuiRx.Match(n);
                    if (m.Success && !Util.FileExistsLoose(m.Groups[1].Value))
                        Add(l, "MUI-cache", L.T("Verwijst naar ontbrekend programma"), kp, n, m.Groups[1].Value);
                }
            }
        }

        private static void InstallerFolders(List<RegIssue> l)
        {
            const string kp = @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\Folders";
            using (var k = Reg.Open(kp))
            {
                if (k == null) return;
                foreach (string n in k.GetValueNames())
                {
                    if (!Regex.IsMatch(n, @"^[A-Za-z]:\\")) continue;
                    if (n.IndexOfAny(Path.GetInvalidPathChars()) >= 0) continue;
                    if (!Util.PathExists(n)) Add(l, "Installer-mappen", L.T("Map bestaat niet meer"), kp, n, n);
                }
            }
        }

        private static void Fonts(List<RegIssue> l)
        {
            string localFonts = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Microsoft\Windows\Fonts");
            string winFonts = Path.Combine(Util.Windir, "Fonts");
            foreach (string kp in new[] { @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts",
                                          @"HKEY_CURRENT_USER\Software\Microsoft\Windows NT\CurrentVersion\Fonts" })
            {
                using (var k = Reg.Open(kp))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetValueNames())
                    {
                        string d = Util.Expand(Reg.GetString(k, n));
                        if (d.Length == 0 || d.IndexOfAny(Path.GetInvalidPathChars()) >= 0) continue;
                        try
                        {
                            bool ok = Regex.IsMatch(d, @"^[A-Za-z]:\\")
                                ? Util.PathExists(d)
                                : Util.PathExists(Path.Combine(winFonts, d)) || Util.PathExists(Path.Combine(localFonts, d));
                            if (!ok) Add(l, "Lettertypen", L.F("Lettertypebestand ontbreekt: {0}", n), kp, n, d);
                        }
                        catch { }
                    }
                }
            }
        }

        private static void Services(List<RegIssue> l)
        {
            const string kp = @"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services";
            string windir = Util.Windir;
            using (var k = Reg.Open(kp))
            {
                if (k == null) return;
                foreach (string n in k.GetSubKeyNames())
                {
                    try
                    {
                        object type;
                        string img;
                        using (var sk = k.OpenSubKey(n))
                        {
                            if (sk == null) continue;
                            type = sk.GetValue("Type");
                            img = sk.GetValue("ImagePath", null, RegistryValueOptions.DoNotExpandEnvironmentNames)?.ToString();
                        }
                        if (string.IsNullOrEmpty(img) || !(type is int t) || (t != 16 && t != 32)) continue;
                        string p = Regex.Replace(img, @"^\\SystemRoot\\", _ => windir + "\\", RegexOptions.IgnoreCase);
                        p = Regex.Replace(p, @"^\\\?\?\\", _ => "", RegexOptions.IgnoreCase);
                        p = Regex.Replace(p, @"^system32\\", _ => windir + @"\System32\", RegexOptions.IgnoreCase);
                        string exe = Util.GetExeFromCommand(p);
                        if (!string.IsNullOrEmpty(exe) && !Util.FileExistsLoose(exe))
                            Add(l, "Windows-services", L.F("Service-bestand ontbreekt: {0}", n), kp + "\\" + n, null, exe);
                    }
                    catch { }
                }
            }
        }

        public static RegRepairResult Repair(IList<RegIssue> issues)
        {
            var res = new RegRepairResult { Backup = Reg.Backup(issues.Select(i => i.Key)) };
            foreach (var it in issues)
            {
                try
                {
                    if (it.Cat == "Windows-services")
                    {
                        string svc = it.Key.Substring(it.Key.LastIndexOf('\\') + 1);
                        if (Util.RunHidden("sc.exe", $"delete \"{svc}\"").ExitCode == 0) res.Ok++; else res.Fail++;
                        continue;
                    }
                    if (it.Value != null)
                    {
                        using (var k = Reg.Open(it.Key, true))
                        {
                            if (k == null) { res.Fail++; continue; }
                            k.DeleteValue(it.Value, false);
                            res.Ok++;
                        }
                    }
                    else if (Reg.DeleteKeyTree(it.Key)) res.Ok++;
                    else res.Fail++;
                }
                catch { res.Fail++; }
            }
            App.Log(L.F("Register: {0} problemen opgelost, {1} mislukt. Back-up: {2}", res.Ok, res.Fail, res.Backup));
            return res;
        }
    }
}
