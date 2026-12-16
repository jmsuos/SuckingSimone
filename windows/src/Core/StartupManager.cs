using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace SuckingSimone
{
    internal sealed class RunSource
    {
        public string Key, Approved, Label;
    }

    internal sealed class FolderSource
    {
        public string Path, Approved, Label;
    }

    internal enum StartupKind { Run, Folder, Task }

    internal sealed class StartupEntry
    {
        public StartupKind Kind;
        public string Name, Command, Location;
        public bool Enabled;
        public string Approved, ApprovedName;    // StartupApproved-sleutel en waardenaam (Run/Folder)
        public string Key;                       // Run-sleutel
        public string Path;                      // bestand in opstartmap
        public string TaskFolder, TaskName;      // Taakplanner
    }

    /// <summary>Opstartitems uit het register, de opstartmappen en de Taakplanner.</summary>
    internal static class StartupManager
    {
        private const string Approved = @"\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\";

        public static readonly RunSource[] RunSources =
        {
            new RunSource { Key = @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run",
                            Approved = "HKEY_CURRENT_USER" + Approved + "Run", Label = "Register (gebruiker)" },
            new RunSource { Key = @"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
                            Approved = "HKEY_LOCAL_MACHINE" + Approved + "Run", Label = "Register (alle gebruikers)" },
            new RunSource { Key = @"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run",
                            Approved = "HKEY_LOCAL_MACHINE" + Approved + "Run32", Label = "Register (32-bit)" },
        };

        public static readonly FolderSource[] FolderSources =
        {
            new FolderSource { Path = Environment.GetFolderPath(Environment.SpecialFolder.Startup),
                               Approved = "HKEY_CURRENT_USER" + Approved + "StartupFolder", Label = "Opstartmap (gebruiker)" },
            new FolderSource { Path = Environment.GetFolderPath(Environment.SpecialFolder.CommonStartup),
                               Approved = "HKEY_LOCAL_MACHINE" + Approved + "StartupFolder", Label = "Opstartmap (alle gebruikers)" },
        };

        // Zelfde mechanisme als Taakbeheer: eerste byte 2 = aan, 3 = uit (+ tijdstip)
        public static bool GetApprovedState(string approvedKey, string name)
        {
            using (var k = Reg.Open(approvedKey))
            {
                if (k == null) return true;
                if (k.GetValue(name) is byte[] v && v.Length > 0) return (v[0] & 1) == 0;
                return true;
            }
        }

        public static void SetApprovedState(string approvedKey, string name, bool enabled)
        {
            using (var k = Reg.Create(approvedKey))
            {
                var b = new byte[12];
                if (enabled) b[0] = 2;
                else
                {
                    b[0] = 3;
                    BitConverter.GetBytes(DateTime.Now.ToFileTime()).CopyTo(b, 4);
                }
                k.SetValue(name, b, RegistryValueKind.Binary);
            }
        }

        public static List<StartupEntry> GetEntries()
        {
            var list = new List<StartupEntry>();
            foreach (var s in RunSources)
            {
                using (var k = Reg.Open(s.Key))
                {
                    if (k == null) continue;
                    foreach (string n in k.GetValueNames())
                    {
                        if (string.IsNullOrEmpty(n)) continue;
                        list.Add(new StartupEntry
                        {
                            Kind = StartupKind.Run, Name = n, Command = Reg.GetString(k, n), Location = L.T(s.Label),
                            Enabled = GetApprovedState(s.Approved, n), Approved = s.Approved, ApprovedName = n, Key = s.Key,
                        });
                    }
                }
            }

            dynamic wsh = null;
            try { wsh = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell")); } catch { }
            try
            {
                foreach (var s in FolderSources)
                {
                    if (string.IsNullOrEmpty(s.Path) || !Directory.Exists(s.Path)) continue;
                    FileInfo[] files;
                    try { files = new DirectoryInfo(s.Path).GetFiles(); } catch { continue; }
                    foreach (var f in files)
                    {
                        if (f.Name.Equals("desktop.ini", StringComparison.OrdinalIgnoreCase)) continue;
                        string target = f.FullName;
                        if (wsh != null && f.Extension.Equals(".lnk", StringComparison.OrdinalIgnoreCase))
                        {
                            try
                            {
                                dynamic sc = wsh.CreateShortcut(f.FullName);
                                target = ((string)sc.TargetPath + " " + (string)sc.Arguments).Trim();
                                Marshal.FinalReleaseComObject(sc);
                            }
                            catch { }
                        }
                        list.Add(new StartupEntry
                        {
                            Kind = StartupKind.Folder, Name = System.IO.Path.GetFileNameWithoutExtension(f.Name), Command = target,
                            Location = L.T(s.Label), Enabled = GetApprovedState(s.Approved, f.Name), Approved = s.Approved,
                            ApprovedName = f.Name, Path = f.FullName,
                        });
                    }
                }
            }
            finally
            {
                if (wsh != null) try { Marshal.FinalReleaseComObject(wsh); } catch { }
            }

            try { AddTasks(list); } catch { }
            return list;
        }

        // ------------------------------------------------------------------
        //  Taakplanner (via COM, Schedule.Service)
        // ------------------------------------------------------------------
        private static dynamic Scheduler()
        {
            dynamic svc = Activator.CreateInstance(Type.GetTypeFromProgID("Schedule.Service"));
            svc.Connect();
            return svc;
        }

        private static void AddTasks(List<StartupEntry> list)
        {
            dynamic svc = Scheduler();
            WalkFolder(svc.GetFolder("\\"), list);
        }

        private static void WalkFolder(dynamic folder, List<StartupEntry> list)
        {
            string fpath = (string)folder.Path;
            string taskPath = fpath == "\\" ? "\\" : fpath + "\\";
            if (taskPath.StartsWith(@"\Microsoft\", StringComparison.OrdinalIgnoreCase)) return;

            dynamic tasks = folder.GetTasks(1);   // 1 = ook verborgen taken
            int count = tasks.Count;
            for (int i = 1; i <= count; i++)
            {
                try
                {
                    dynamic t = tasks[i];
                    var parts = new List<string>();
                    try
                    {
                        dynamic actions = t.Definition.Actions;
                        int ac = actions.Count;
                        for (int j = 1; j <= ac; j++)
                        {
                            dynamic a = actions[j];
                            if ((int)a.Type == 0)   // uitvoeren
                                parts.Add(((string)a.Path + " " + (string)(a.Arguments ?? "")).Trim());
                        }
                    }
                    catch { }
                    list.Add(new StartupEntry
                    {
                        Kind = StartupKind.Task, Name = (string)t.Name, Command = string.Join(" ; ", parts),
                        Location = L.F("Taakplanner {0}", taskPath), Enabled = (bool)t.Enabled, TaskFolder = fpath, TaskName = (string)t.Name,
                    });
                }
                catch { }
            }

            dynamic subs = folder.GetFolders(0);
            int sc = subs.Count;
            for (int i = 1; i <= sc; i++)
            {
                try { WalkFolder(subs[i], list); } catch { }
            }
        }

        public static void SetTaskEnabled(StartupEntry e, bool enabled)
        {
            dynamic svc = Scheduler();
            dynamic t = svc.GetFolder(e.TaskFolder).GetTask(e.TaskName);
            t.Enabled = enabled;
        }

        public static void DeleteTask(StartupEntry e)
        {
            dynamic svc = Scheduler();
            svc.GetFolder(e.TaskFolder).DeleteTask(e.TaskName, 0);
        }

        public static void SetEnabled(StartupEntry e, bool enabled)
        {
            if (e.Kind == StartupKind.Task) SetTaskEnabled(e, enabled);
            else SetApprovedState(e.Approved, e.ApprovedName, enabled);
        }

        public static void Delete(StartupEntry e)
        {
            switch (e.Kind)
            {
                case StartupKind.Run:
                    Reg.Backup(new[] { e.Key });
                    using (var k = Reg.Open(e.Key, true)) k?.DeleteValue(e.Name, false);
                    using (var a = Reg.Open(e.Approved, true)) a?.DeleteValue(e.ApprovedName, false);
                    break;
                case StartupKind.Folder:
                    Util.RecycleFile(e.Path);
                    break;
                case StartupKind.Task:
                    DeleteTask(e);
                    break;
            }
        }
    }
}
