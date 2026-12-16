using System.Collections.Generic;
using System.Text.RegularExpressions;
using Microsoft.Win32;

namespace SuckingSimone
{
    internal sealed class ContextEntry
    {
        public string Name, Where, Desc, File, Key, Default;
        public bool Enabled, Toggleable;
    }

    /// <summary>Shell-uitbreidingen in het klassieke rechtermuisknopmenu. Uitschakelen = '-' voor de CLSID zetten.</summary>
    internal static class ShellMenu
    {
        private static readonly string[][] Roots =
        {
            new[] { @"*\shellex\ContextMenuHandlers",                    "Bestanden" },
            new[] { @"AllFilesystemObjects\shellex\ContextMenuHandlers", "Bestanden en mappen" },
            new[] { @"Directory\shellex\ContextMenuHandlers",            "Mappen" },
            new[] { @"Directory\Background\shellex\ContextMenuHandlers", "Mapachtergrond" },
            new[] { @"Folder\shellex\ContextMenuHandlers",               "Map (Folder)" },
            new[] { @"Drive\shellex\ContextMenuHandlers",                "Stations" },
        };

        private static readonly Regex Clsid = new Regex(@"\{[0-9A-Fa-f\-]{36}\}");
        private static readonly Regex ClsidOnly = new Regex(@"^\{[0-9A-Fa-f\-]{36}\}$");

        public static List<ContextEntry> GetEntries()
        {
            var list = new List<ContextEntry>();
            var cr = Registry.ClassesRoot;
            foreach (var r in Roots)
            {
                RegistryKey rk = null;
                try { rk = cr.OpenSubKey(r[0]); } catch { }
                if (rk == null) continue;
                using (rk)
                {
                    foreach (string n in rk.GetSubKeyNames())
                    {
                        try
                        {
                            string def;
                            using (var sk = rk.OpenSubKey(n)) { if (sk == null) continue; def = Reg.GetString(sk, ""); }
                            var m = Clsid.Match(def);
                            string clsid = m.Success ? m.Value : (ClsidOnly.IsMatch(n) ? n : "");
                            string desc = "", file = "";
                            if (clsid.Length > 0)
                            {
                                using (var ck = cr.OpenSubKey(@"CLSID\" + clsid))
                                {
                                    if (ck != null)
                                    {
                                        desc = Reg.GetString(ck, "");
                                        using (var ik = ck.OpenSubKey("InprocServer32")) if (ik != null) file = Reg.GetString(ik, "");
                                    }
                                }
                            }
                            list.Add(new ContextEntry
                            {
                                Name = n, Where = r[1], Desc = desc, File = file, Enabled = !def.StartsWith("-"),
                                Toggleable = m.Success, Key = r[0] + "\\" + n, Default = def,
                            });
                        }
                        catch { }
                    }
                }
            }
            return list;
        }

        public static string SetEnabled(ContextEntry e, bool on)
        {
            using (var k = Registry.ClassesRoot.OpenSubKey(e.Key, true))
            {
                string v = e.Default.TrimStart('-');
                if (!on) v = "-" + v;
                k.SetValue("", v);
                return v;
            }
        }
    }
}
