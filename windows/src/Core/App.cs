using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Web.Script.Serialization;

namespace SuckingSimone
{
    /// <summary>Paden, instellingen en logboek. Alles staat in %APPDATA%\SuckingSimone.</summary>
    internal static class App
    {
        public const string Name = "Sucking Simone";
        public const string Version = "1.1.3";

        public static string DataDir { get; private set; }
        public static string BackupDir { get; private set; }
        public static string LogFile { get; private set; }
        public static string SettingsFile { get; private set; }
        public static Settings Opt { get; private set; } = new Settings();

        public static void Init()
        {
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            DataDir = Path.Combine(appData, "SuckingSimone");

            // Oude instellingen (van toen het programma nog "Schoonmaker" heette) meenemen
            string oldDir = Path.Combine(appData, "Schoonmaker");
            if (Directory.Exists(oldDir) && !Directory.Exists(DataDir))
            {
                try { CopyDirectory(oldDir, DataDir); } catch { }
            }

            BackupDir = Path.Combine(DataDir, "Back-ups");
            LogFile = Path.Combine(DataDir, "logboek.txt");
            SettingsFile = Path.Combine(DataDir, "instellingen.json");
            try { Directory.CreateDirectory(BackupDir); } catch { }
            Opt = Settings.Load(SettingsFile);
            L.Init(Opt.Lang);
        }

        public static void Log(string text)
        {
            try
            {
                File.AppendAllText(LogFile, $"{DateTime.Now:yyyy-MM-dd HH:mm:ss}  {text}\r\n", new UTF8Encoding(false));
            }
            catch { }
        }

        private static void CopyDirectory(string src, string dst)
        {
            Directory.CreateDirectory(dst);
            foreach (string f in Directory.GetFiles(src))
                File.Copy(f, Path.Combine(dst, Path.GetFileName(f)), true);
            foreach (string d in Directory.GetDirectories(src))
                CopyDirectory(d, Path.Combine(dst, Path.GetFileName(d)));
        }
    }

    internal sealed class Settings
    {
        public bool AgeFilter = true;              // Windows-tijdelijke bestanden alleen ouder dan 24 uur
        public bool Secure;                        // bestanden overschrijven voor verwijderen
        public bool RestorePointBeforeReg;         // herstelpunt maken voor registeropschoning
        public bool AutoClose;                     // browsers/apps automatisch sluiten
        public List<string> Exclusions = new List<string>();   // mappen/bestanden die nooit worden opgeschoond
        public List<string> Selected;              // aangevinkte onderdelen (null = standaard)
        public string Lang = "auto";               // auto / nl / en

        public static Settings Load(string file)
        {
            var s = new Settings();
            try
            {
                if (File.Exists(file))
                {
                    var ser = new JavaScriptSerializer();
                    if (ser.DeserializeObject(File.ReadAllText(file, Encoding.UTF8)) is Dictionary<string, object> d)
                    {
                        s.AgeFilter = GetBool(d, "AgeFilter", true);
                        s.Secure = GetBool(d, "Secure", false);
                        s.RestorePointBeforeReg = GetBool(d, "RestorePointBeforeReg", false);
                        s.AutoClose = GetBool(d, "AutoClose", false);
                        s.Exclusions = GetList(d, "Exclusions") ?? new List<string>();
                        s.Selected = GetList(d, "Selected");
                        if (d.TryGetValue("Lang", out object lg) && lg is string ls) s.Lang = ls;
                    }
                }
            }
            catch { }
            s.Exclusions.RemoveAll(string.IsNullOrWhiteSpace);
            return s;
        }

        public void Save(string file)
        {
            try
            {
                var d = new Dictionary<string, object>
                {
                    ["AgeFilter"] = AgeFilter,
                    ["Secure"] = Secure,
                    ["RestorePointBeforeReg"] = RestorePointBeforeReg,
                    ["AutoClose"] = AutoClose,
                    ["Exclusions"] = Exclusions.ToArray(),
                    ["Selected"] = Selected?.ToArray(),
                    ["Lang"] = Lang,
                };
                File.WriteAllText(file, new JavaScriptSerializer().Serialize(d), new UTF8Encoding(false));
            }
            catch { }
        }

        private static bool GetBool(Dictionary<string, object> d, string key, bool def)
            => d.TryGetValue(key, out object v) && v is bool b ? b : def;

        private static List<string> GetList(Dictionary<string, object> d, string key)
        {
            if (!d.TryGetValue(key, out object v) || v == null) return null;
            if (v is string one) return new List<string> { one };
            if (v is object[] arr) return arr.Where(x => x != null).Select(x => x.ToString()).ToList();
            if (v is System.Collections.ArrayList al) return al.Cast<object>().Where(x => x != null).Select(x => x.ToString()).ToList();
            return null;
        }
    }
}
