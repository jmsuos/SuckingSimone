#if DEBUG
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;

namespace SuckingSimone
{
    /// <summary>
    /// Alleen in de Debug-build: roept alle lees-functies aan (niets wordt verwijderd of gewijzigd)
    /// en schrijft de uitkomst naar een tekstbestand. Gebruik: SuckingSimone.exe --selftest uitvoer.txt
    /// </summary>
    internal static class SelfTest
    {
        public static int Run(string outFile)
        {
            var sb = new StringBuilder();
            int failures = 0;
            void Step(string name, Func<string> f)
            {
                var sw = Stopwatch.StartNew();
                try { string r = f(); sb.AppendLine($"[OK]   {name} ({sw.ElapsedMilliseconds} ms): {r}"); }
                catch (Exception ex) { failures++; sb.AppendLine($"[FOUT] {name}: {ex}"); }
            }

            sb.AppendLine($"Beheerder: {Program.IsAdmin()}  64-bit: {Environment.Is64BitProcess}");
            Step("Instellingen", () => $"AgeFilter={App.Opt.AgeFilter}, uitsluitingen={App.Opt.Exclusions.Count}, selectie={(App.Opt.Selected == null ? "standaard" : App.Opt.Selected.Count.ToString())}");
            Step("FormatSize", () => string.Join(" | ", new double[] { -1, 512, 2048, 5e6, 3.2e9, 2e12 }.Select(Util.FormatSize)));
            Step("ExpandPath %TEMP%\\*", () => Util.ExpandPath(@"%TEMP%\*").Count + " items");
            Step("ExpandPath thumbcache", () => string.Join(", ", Util.ExpandPath(@"%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db").Select(Path.GetFileName).Take(5)));
            Step("GetExeFromCommand", () => string.Join(" | ",
                Util.GetExeFromCommand("\"C:\\Program Files\\X\\x.exe\" /arg"),
                Util.GetExeFromCommand("C:\\Windows\\system32\\rundll32.exe shell32.dll,Foo"),
                Util.GetExeFromCommand("notepad.exe %1")));
            Step("Kolomsortering", () =>
            {
                string Sorted(string[] vals, bool twice = false)
                {
                    using (var lv = UI.Theme.ListView(new[] { "A" }, new[] { 100 }))
                    {
                        var h = lv.Handle;
                        foreach (var v in vals) lv.Items.Add(v);
                        UI.ListSorter.OnColumnClick(lv, 0);
                        if (twice) UI.ListSorter.OnColumnClick(lv, 0);
                        return string.Join(", ", lv.Items.Cast<System.Windows.Forms.ListViewItem>().Select(i => i.Text));
                    }
                }
                string Check(string[] vals, string expected, bool twice = false)
                {
                    string got = Sorted(vals, twice);
                    if (got != expected) throw new Exception($"verwacht [{expected}], kreeg [{got}]");
                    return got;
                }
                return string.Join(" | ",
                    Check(new[] { Util.FormatSize(3.2e9), "-", Util.FormatSize(512), Util.FormatSize(5e6), Util.FormatSize(2048) },
                          string.Join(", ", Util.FormatSize(512), Util.FormatSize(2048), Util.FormatSize(5e6), Util.FormatSize(3.2e9), "-")),
                    Check(new[] { "01-02-2025", "31-12-2024", "15-06-2023 10:00" }, "15-06-2023 10:00, 31-12-2024, 01-02-2025"),
                    Check(new[] { "1.10.0", "1.9.2", "1.2" }, "1.2, 1.9.2, 1.10.0"),
                    Check(new[] { "9", (12345).ToString("N0"), "100" }, "9, 100, " + (12345).ToString("N0")),
                    Check(new[] { "bestand10", "Bestand2", "appel" }, "bestand10, Bestand2, appel", twice: true));
            });
            Step("Schijfboom %WINDIR%\\Web", () =>
            {
                string fonts = Path.Combine(Util.Windir, "Web");
                var sc = new DiskScanner(() => false);
                var root = sc.Scan(fonts);
                long walked = 0;
                Util.FileWalk(fonts, f => walked += f.Length, () => false, null);
                long sumChildren = root.OwnSize + root.Children.Sum(c => c.Size);
                if (root.Size != sumChildren) throw new Exception($"totaal {root.Size} <> som {sumChildren}");
                if (root.Size != walked) throw new Exception($"boom {root.Size} <> wandeling {walked}");
                if (sc.Extensions.Values.Sum(v => v[1]) != root.Size) throw new Exception("extensies tellen niet op");
                for (int i = 1; i < root.Children.Count; i++)
                    if (root.Children[i].Size > root.Children[i - 1].Size) throw new Exception("niet op grootte gesorteerd");
                return $"{Util.FormatSize(root.Size)}, {root.Files:N0} bestanden, {root.Dirs:N0} mappen, {sc.BigFiles.Count} groot";
            });
            Step("Balkje", () => string.Join(" | ", new[] { 0.0, 3, 50, 64, 100 }.Select(p => $"{p}%=[{Util.Bar(p)}]")));
            Step("FileExistsLoose", () => $"notepad.exe={Util.FileExistsLoose("notepad.exe")}, C:\\bestaat\\niet.exe={Util.FileExistsLoose(@"C:\bestaat\niet.exe")}");

            Step("Opschoon-onderdelen", () => Cleaner.Items.Count + " onderdelen in " + Cleaner.Items.Select(i => i.Cat).Distinct().Count() + " categorieen: " +
                                              string.Join(", ", Cleaner.Items.Select(i => i.Cat).Distinct()));
            foreach (var it in Cleaner.Items)
            {
                var item = it;
                Step($"Analyse {item.Cat} - {item.Name}", () =>
                {
                    var o = Cleaner.Process(item, true);
                    return $"{(o.Files >= 0 ? o.Files.ToString() : "-")} bestanden, {Util.FormatSize(o.Bytes)} ({o.Result})";
                });
            }

            foreach (var c in RegistryScanner.Checks)
            {
                var check = c;
                Step("Register " + check.Name, () =>
                {
                    var l = new System.Collections.Generic.List<RegIssue>();
                    check.Run(l);
                    return l.Count + " problemen" + (l.Count > 0 ? ", bv. " + l[0].Problem + " -> " + l[0].Data : "");
                });
            }

            Step("Programma's (zonder Store)", () => { var p = Programs.Get(false); return p.Count + ", bv. " + string.Join("; ", p.Take(3).Select(x => x.Name)); });
            Step("Programma's (met Store)", () => Programs.Get(true).Count(x => x.Store) + " Store-apps");
            Step("Opstartitems", () =>
            {
                var s = StartupManager.GetEntries();
                return $"{s.Count} (run={s.Count(x => x.Kind == StartupKind.Run)}, map={s.Count(x => x.Kind == StartupKind.Folder)}, taak={s.Count(x => x.Kind == StartupKind.Task)}), bv. " +
                       string.Join("; ", s.Take(4).Select(x => $"{x.Name} [{(x.Enabled ? "aan" : "uit")}] {x.Command}"));
            });
            Step("Contextmenu", () => { var c = ShellMenu.GetEntries(); return $"{c.Count}, schakelbaar={c.Count(x => x.Toggleable)}"; });
            Step("Browser-extensies", () => { var e = BrowserExtensions.GetAll(); return e.Count + ", bv. " + string.Join("; ", e.Take(4).Select(x => $"{x.Browser}: {x.Name}")); });
            Step("Herstelpunten", () => { var r = RestorePoints.List(); return r.Count + (r.Count > 0 ? ", laatste " + r.Max(x => x.Time) : ""); });
            Step("Stuurprogramma's", () => SystemInfo.Drivers().Count.ToString());
            Step("Systeeminfo", () => SystemInfo.Summary().Replace("\n", " | "));
            Step("winget", () =>
            {
                var u = Winget.GetUpgrades();
                return u == null ? "niet gevonden" : u.Count + " updates, bv. " + string.Join("; ", u.Take(3).Select(x => $"{x.Name} [{x.Id}] {x.Version} -> {x.Available}"));
            });
            Step("Schijfwandeling %WINDIR%\\Fonts", () => Util.FileWalk(Path.Combine(Util.Windir, "Fonts"), f => { }, () => false, null) + " bestanden");

            sb.AppendLine(failures == 0 ? "KLAAR: geen fouten" : $"KLAAR: {failures} fout(en)");
            File.WriteAllText(outFile, sb.ToString(), new UTF8Encoding(true));
            return failures == 0 ? 0 : 2;
        }
    }
}
#endif
