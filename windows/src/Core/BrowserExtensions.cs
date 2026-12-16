using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

namespace SuckingSimone
{
    internal sealed class BrowserExtension
    {
        public string Browser, Profile, Name, Version, Id, Path, ProfileDir, Proc;
        public bool Chromium;
    }

    /// <summary>Extensies in Chromium-browsers en Firefox.</summary>
    internal static class BrowserExtensions
    {
        private static Dictionary<string, object> ReadJson(string file)
        {
            var ser = new JavaScriptSerializer { MaxJsonLength = int.MaxValue, RecursionLimit = 256 };
            return ser.DeserializeObject(File.ReadAllText(file, Encoding.UTF8)) as Dictionary<string, object>;
        }

        private static string Str(Dictionary<string, object> d, string key)
            => d != null && d.TryGetValue(key, out object v) && v != null ? v.ToString() : "";

        private static string ResolveName(string verDir, Dictionary<string, object> manifest)
        {
            string name = Str(manifest, "name");
            var m = Regex.Match(name, "^__MSG_(.+)__$");
            if (!m.Success) return name;
            string key = m.Groups[1].Value;
            string loc = Str(manifest, "default_locale");
            if (loc.Length == 0) loc = "en";
            foreach (string l in new[] { "nl", loc, "en", "en_US" })
            {
                string mf = System.IO.Path.Combine(verDir, "_locales", l, "messages.json");
                if (!File.Exists(mf)) continue;
                try
                {
                    var j = ReadJson(mf);
                    if (j == null) continue;
                    // sleutels in messages.json zijn hoofdletterongevoelig
                    var hit = j.FirstOrDefault(kv => string.Equals(kv.Key, key, StringComparison.OrdinalIgnoreCase));
                    string msg = Str(hit.Value as Dictionary<string, object>, "message");
                    if (msg.Length > 0) return msg;
                }
                catch { }
            }
            return name;
        }

        public static List<BrowserExtension> GetAll()
        {
            var list = new List<BrowserExtension>();
            foreach (var b in Cleaner.ChromiumBrowsers)
            {
                string bas = Util.Expand(b.Dir);
                if (!Directory.Exists(bas)) continue;
                IEnumerable<DirectoryInfo> profiles;
                try
                {
                    profiles = b.Single
                        ? new[] { new DirectoryInfo(bas) }
                        : new DirectoryInfo(bas).GetDirectories().Where(d => Directory.Exists(System.IO.Path.Combine(d.FullName, "Extensions"))).ToArray();
                }
                catch { continue; }

                foreach (var pr in profiles)
                {
                    string extRoot = System.IO.Path.Combine(pr.FullName, "Extensions");
                    DirectoryInfo[] exts;
                    try { exts = new DirectoryInfo(extRoot).GetDirectories(); } catch { continue; }
                    foreach (var ext in exts)
                    {
                        try
                        {
                            var ver = ext.GetDirectories().OrderByDescending(d => d.Name, StringComparer.CurrentCultureIgnoreCase).FirstOrDefault();
                            if (ver == null) continue;
                            string mfPath = System.IO.Path.Combine(ver.FullName, "manifest.json");
                            if (!File.Exists(mfPath)) continue;
                            var mf = ReadJson(mfPath);
                            list.Add(new BrowserExtension
                            {
                                Browser = b.Name, Profile = pr.Name, Name = ResolveName(ver.FullName, mf), Version = Str(mf, "version"),
                                Id = ext.Name, Path = ext.FullName, ProfileDir = pr.FullName, Proc = b.Proc, Chromium = true,
                            });
                        }
                        catch { }
                    }
                }
            }

            string ffBase = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"Mozilla\Firefox\Profiles");
            DirectoryInfo[] ffProfiles;
            try { ffProfiles = new DirectoryInfo(ffBase).GetDirectories(); } catch { ffProfiles = new DirectoryInfo[0]; }
            foreach (var pr in ffProfiles)
            {
                string ej = System.IO.Path.Combine(pr.FullName, "extensions.json");
                if (!File.Exists(ej)) continue;
                try
                {
                    var j = ReadJson(ej);
                    if (j == null || !j.TryGetValue("addons", out object addons) || !(addons is IEnumerable arr)) continue;
                    foreach (var o in arr)
                    {
                        if (!(o is Dictionary<string, object> a)) continue;
                        if (Str(a, "type") != "extension" || Str(a, "location") != "app-profile") continue;
                        string nm = Str(a.TryGetValue("defaultLocale", out object dl) ? dl as Dictionary<string, object> : null, "name");
                        if (nm.Length == 0) nm = Str(a, "id");
                        list.Add(new BrowserExtension
                        {
                            Browser = "Mozilla Firefox", Profile = pr.Name, Name = nm, Version = Str(a, "version"),
                            Id = Str(a, "id"), Path = Str(a, "path"), ProfileDir = pr.FullName, Proc = "firefox", Chromium = false,
                        });
                    }
                }
                catch { }
            }
            return list;
        }

        public static void Remove(BrowserExtension e)
        {
            if (string.IsNullOrEmpty(e.Path)) throw new InvalidOperationException(L.T("Onbekende locatie van de extensie."));
            Util.DeleteTree(e.Path);
            if (!e.Chromium) return;
            foreach (string sub in new[] { "Local Extension Settings", "Sync Extension Settings", "Managed Extension Settings" })
            {
                string p = System.IO.Path.Combine(e.ProfileDir, sub, e.Id);
                try { if (Directory.Exists(p)) Util.DeleteTree(p); } catch { }
            }
        }
    }
}
