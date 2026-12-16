using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    // Extra: Schijfanalyse en Dubbele bestanden
    internal sealed partial class MainForm
    {
        private static readonly Dictionary<string, string> ExtCat = BuildExtCat();

        private static Dictionary<string, string> BuildExtCat()
        {
            var defs = new[]
            {
                new[] { L.T("Afbeeldingen"), "jpg jpeg png gif bmp tif tiff webp heic heif raw cr2 cr3 nef arw dng psd svg ico" },
                new[] { L.T("Muziek"),       "mp3 wav flac aac ogg wma m4a opus aiff mid" },
                new[] { "Video",        "mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp vob" },
                new[] { L.T("Documenten"),   "pdf doc docx xls xlsx ppt pptx txt rtf odt ods odp csv md epub one" },
                new[] { L.T("Archieven"),    "zip rar 7z tar gz tgz bz2 xz iso cab img vhd vhdx" },
                new[] { L.T("E-mail"),       "pst ost eml msg mbox" },
                new[] { L.T("Programma's"),  "exe dll msi msix appx sys" },
            };
            var d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (var c in defs)
                foreach (string e in c[1].Split(' ')) d["." + e] = c[0];
            return d;
        }

        private static string CategoryOf(FileInfo f) => ExtCat.TryGetValue(f.Extension, out string c) ? c : L.T("Overig");

        // ==================================================================
        //  Schijfanalyse
        // ==================================================================
        private ListView lvDiskCat, lvDiskFiles;
        private List<FileInfo> diskBig = new List<FileInfo>();

        private TabPage BuildDiskTab()
        {
            var tab = Theme.Tab(L.T("Schijfanalyse"));
            var bar = Theme.Bar();
            var txtPath = Theme.TextBox(300, Path.GetPathRoot(Environment.SystemDirectory));
            var btnBrowse = Theme.Button(L.T("Bladeren..."), 90);
            var btnRun = Theme.Button(L.T("Analyseren"), 100);
            var btnStop = Theme.Button(L.T("Stoppen"), 80);
            var btnShow = Theme.Button(L.T("Tonen in Verkenner"), 140);
            var btnDel = Theme.Button(L.T("Naar prullenbak"), 120);
            Theme.Add(bar, Theme.Label(L.T("Map:")), txtPath, btnBrowse, btnRun, btnStop, btnShow, btnDel);
            var split = Theme.Split(340);
            lvDiskCat = Theme.ListView(new[] { L.T("Categorie"), L.T("Bestanden"), L.T("Grootte"), "%" }, new[] { 130, 80, 80, 45 });
            lvDiskFiles = Theme.ListView(new[] { L.T("Bestand"), L.T("Grootte"), L.T("Gewijzigd"), L.T("Map") }, new[] { 260, 90, 120, 420 });
            split.Panel1.Controls.Add(lvDiskCat);
            split.Panel2.Controls.Add(lvDiskFiles);
            Theme.Add(tab, split, bar);
            split.BringToFront();

            btnBrowse.Click += (s, e) => BrowseInto(txtPath);
            btnStop.Click += (s, e) => cancelWalk = true;
            btnRun.Click += async (s, e) => await RunBusy(() => DiskAnalyze(txtPath.Text.Trim()));
            lvDiskCat.SelectedIndexChanged += (s, e) =>
            {
                if (lvDiskCat.SelectedItems.Count > 0) ShowDiskFiles(lvDiskCat.SelectedItems[0].Tag as string);
            };
            btnShow.Click += (s, e) =>
            {
                if (lvDiskFiles.SelectedItems.Count > 0) Util.OpenInExplorer(lvDiskFiles.SelectedItems[0].Tag as string);
            };
            lvDiskFiles.DoubleClick += (s, e) => btnShow.PerformClick();
            btnDel.Click += (s, e) =>
            {
                var sel = lvDiskFiles.SelectedItems.Cast<ListViewItem>().ToList();
                if (sel.Count == 0) return;
                if (!Dialogs.Confirm(L.F("{0} bestand(en) naar de prullenbak verplaatsen?", sel.Count))) return;
                foreach (var li in sel)
                {
                    string p = (string)li.Tag;
                    try { Util.RecycleFile(p); } catch { }
                    if (!File.Exists(p)) lvDiskFiles.Items.Remove(li);
                }
            };
            return tab;
        }

        private void BrowseInto(TextBox target)
        {
            using (var dlg = new FolderBrowserDialog())
            {
                if (Directory.Exists(target.Text)) dlg.SelectedPath = target.Text;
                if (dlg.ShowDialog(this) == DialogResult.OK) target.Text = dlg.SelectedPath;
            }
        }

        private async Task DiskAnalyze(string root)
        {
            if (!Directory.Exists(root)) { Dialogs.Warn(L.T("Deze map bestaat niet.")); return; }
            lvDiskCat.Items.Clear();
            lvDiskFiles.Items.Clear();
            cancelWalk = false;

            var stats = new Dictionary<string, long[]>();     // categorie -> { aantal, bytes }
            var big = new List<FileInfo>();
            long total = 0;
            long count = await Task.Run(() => Util.FileWalk(root, f =>
            {
                long len;
                try { len = f.Length; } catch { return; }
                string c = CategoryOf(f);
                if (!stats.TryGetValue(c, out long[] st)) stats[c] = st = new long[2];
                st[0]++;
                st[1] += len;
                total += len;
                if (len >= 1024 * 1024) big.Add(f);
            }, () => cancelWalk, (n, d) => SetStatus(L.F("{0}... {1:N0} bestanden ({2})", L.T("Schijfanalyse"), n, d))));

            diskBig = big.OrderByDescending(f => f.Length).ToList();
            lvDiskCat.BeginUpdate();
            lvDiskCat.Items.Add(Theme.Item(L.T("Alles"), L.T("Alles"), count.ToString("N0"), Util.FormatSize(total), "100"));
            foreach (var kv in stats.OrderByDescending(x => x.Value[1]))
            {
                double pct = total > 0 ? Math.Round(100.0 * kv.Value[1] / total, 1) : 0;
                lvDiskCat.Items.Add(Theme.Item(kv.Key, kv.Key, kv.Value[0].ToString("N0"), Util.FormatSize(kv.Value[1]), pct.ToString()));
            }
            lvDiskCat.EndUpdate();
            ShowDiskFiles(L.T("Alles"));
            SetStatus(L.F(cancelWalk ? "Analyse gestopt: {0:N0} bestanden, {1}" : "Analyse klaar: {0:N0} bestanden, {1}", count, Util.FormatSize(total)));
        }

        private void ShowDiskFiles(string cat)
        {
            lvDiskFiles.BeginUpdate();
            lvDiskFiles.Items.Clear();
            int n = 0;
            foreach (var f in diskBig)
            {
                if (!string.IsNullOrEmpty(cat) && cat != L.T("Alles") && CategoryOf(f) != cat) continue;
                lvDiskFiles.Items.Add(Theme.Item(f.FullName, f.Name, Util.FormatSize(f.Length), f.LastWriteTime.ToString("dd-MM-yyyy"), f.DirectoryName));
                if (++n >= 1500) break;
            }
            lvDiskFiles.EndUpdate();
        }

        // ==================================================================
        //  Dubbele bestanden
        // ==================================================================
        private ListView lvDup;

        private TabPage BuildDuplicatesTab()
        {
            var tab = Theme.Tab(L.T("Dubbele bestanden"));
            var bar = Theme.Bar();
            bar.WrapContents = true;
            bar.Height = 74;
            var txtPath = Theme.TextBox(260, Environment.GetFolderPath(Environment.SpecialFolder.UserProfile));
            var btnBrowse = Theme.Button(L.T("Bladeren..."), 90);
            var numMin = new NumericUpDown { Maximum = 10000000, Value = 100, Width = 80, Margin = new Padding(3, 6, 3, 0) };
            var chkName = Theme.Check(L.T("Naam"), false);
            var chkSize = Theme.Check(L.T("Grootte"), true);
            var chkDate = Theme.Check(L.T("Datum"), false);
            var chkHash = Theme.Check(L.T("Inhoud"), true);
            var chkHidden = Theme.Check(L.T("Verborgen/systeem overslaan"), true);
            var btnRun = Theme.Button(L.T("Zoeken"), 80);
            var btnStop = Theme.Button(L.T("Stoppen"), 80);
            Theme.Add(bar, Theme.Label(L.T("Map:")), txtPath, btnBrowse, Theme.Label("Min. KB:"), numMin, Theme.Label(L.T("Vergelijk op:")),
                chkName, chkSize, chkDate, chkHash, chkHidden, btnRun, btnStop);

            var bar2 = Theme.Bar(DockStyle.Bottom);
            var btnMark = Theme.Button(L.T("Alles behalve de eerste selecteren"), 230);
            var btnClear = Theme.Button(L.T("Selectie wissen"), 120);
            var btnDel = Theme.Button(L.T("Geselecteerde naar prullenbak"), 210);
            var btnShow = Theme.Button(L.T("Tonen in Verkenner"), 140);
            var lblDup = Theme.Label("");
            Theme.Add(bar2, btnMark, btnClear, btnDel, btnShow, lblDup);

            lvDup = Theme.ListView(new[] { L.T("Bestand"), L.T("Map"), L.T("Grootte"), L.T("Gewijzigd") }, new[] { 260, 520, 100, 130 }, true);
            lvDup.ShowGroups = true;
            Theme.Add(tab, lvDup, bar, bar2);
            lvDup.BringToFront();

            btnBrowse.Click += (s, e) => BrowseInto(txtPath);
            btnStop.Click += (s, e) => cancelWalk = true;
            btnRun.Click += async (s, e) => await RunBusy(async () =>
            {
                string root = txtPath.Text.Trim();
                if (!Directory.Exists(root)) { Dialogs.Warn(L.T("Deze map bestaat niet.")); return; }
                if (!(chkName.Checked || chkSize.Checked || chkDate.Checked || chkHash.Checked))
                {
                    Dialogs.Info(L.T("Kies minstens een vergelijkingscriterium."));
                    return;
                }
                var opt = new DupOptions
                {
                    Min = (long)numMin.Value * 1024, SkipHidden = chkHidden.Checked, Name = chkName.Checked,
                    Size = chkSize.Checked || chkHash.Checked, Date = chkDate.Checked, Hash = chkHash.Checked,
                };
                lblDup.Text = await FindDuplicates(root, opt);
                SetStatus(lblDup.Text);
            });
            btnMark.Click += (s, e) =>
            {
                lvDup.BeginUpdate();
                foreach (ListViewGroup g in lvDup.Groups)
                {
                    bool first = true;
                    foreach (ListViewItem li in g.Items) { li.Checked = !first; first = false; }
                }
                lvDup.EndUpdate();
            };
            btnClear.Click += (s, e) =>
            {
                lvDup.BeginUpdate();
                foreach (ListViewItem li in lvDup.Items) li.Checked = false;
                lvDup.EndUpdate();
            };
            btnShow.Click += (s, e) =>
            {
                if (lvDup.SelectedItems.Count > 0) Util.OpenInExplorer(lvDup.SelectedItems[0].Tag as string);
            };
            btnDel.Click += (s, e) => DeleteCheckedDuplicates();
            return tab;
        }

        private sealed class DupOptions
        {
            public long Min;
            public bool SkipHidden, Name, Size, Date, Hash;
        }

        private async Task<string> FindDuplicates(string root, DupOptions o)
        {
            lvDup.Items.Clear();
            lvDup.Groups.Clear();
            cancelWalk = false;

            var groups = await Task.Run(() =>
            {
                var byKey = new Dictionary<string, List<FileInfo>>();
                Util.FileWalk(root, f =>
                {
                    long len;
                    try { len = f.Length; } catch { return; }
                    if (len < o.Min || len == 0) return;
                    if (o.SkipHidden && (f.Attributes & (FileAttributes.Hidden | FileAttributes.System)) != 0) return;
                    string k = "";
                    if (o.Size) k += len + "|";
                    if (o.Name) k += f.Name.ToLowerInvariant() + "|";
                    if (o.Date) k += f.LastWriteTimeUtc.Ticks;
                    if (!byKey.TryGetValue(k, out var g)) byKey[k] = g = new List<FileInfo>();
                    g.Add(f);
                }, () => cancelWalk, (n, d) => SetStatus(L.F("{0}... {1:N0} bestanden ({2})", L.T("Bestanden verzamelen"), n, d)));

                var result = byKey.Values.Where(g => g.Count > 1).ToList();
                if (o.Hash && !cancelWalk)
                {
                    var final = new List<List<FileInfo>>();
                    int gi = 0;
                    using (var sha = SHA256.Create())
                    {
                        foreach (var g in result)
                        {
                            gi++;
                            SetProgress(gi, result.Count);
                            SetStatus(L.F("Inhoud vergelijken: groep {0} van {1}", gi, result.Count));
                            if (cancelWalk) break;
                            var byHash = new Dictionary<string, List<FileInfo>>();
                            foreach (var f in g)
                            {
                                string h;
                                try
                                {
                                    using (var fs = new FileStream(f.FullName, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete, 1 << 16))
                                        h = BitConverter.ToString(sha.ComputeHash(fs));
                                }
                                catch { continue; }
                                if (!byHash.TryGetValue(h, out var hg)) byHash[h] = hg = new List<FileInfo>();
                                hg.Add(f);
                            }
                            final.AddRange(byHash.Values.Where(hg => hg.Count > 1));
                        }
                    }
                    result = final;
                }
                return result.OrderByDescending(g => g[0].Length * g.Count).ToList();
            });
            SetProgress(0, 0);

            lvDup.BeginUpdate();
            int gn = 0;
            long waste = 0;
            foreach (var g in groups)
            {
                gn++;
                waste += g[0].Length * (g.Count - 1);
                if (gn > 3000) continue;      // lijst niet onbruikbaar groot maken; besparing wel meetellen
                var grp = new ListViewGroup(L.F("Groep {0}: {1} x {2}", gn, g.Count, Util.FormatSize(g[0].Length)));
                lvDup.Groups.Add(grp);
                foreach (var f in g)
                {
                    var li = Theme.Item(f.FullName, f.Name, f.DirectoryName, Util.FormatSize(f.Length), f.LastWriteTime.ToString("dd-MM-yyyy HH:mm"));
                    li.Group = grp;
                    lvDup.Items.Add(li);
                }
            }
            lvDup.EndUpdate();
            return L.F("{0} groepen met dubbele bestanden, {1} te winnen", groups.Count, Util.FormatSize(waste)) + (cancelWalk ? L.T(" (gestopt)") : "");
        }

        private void DeleteCheckedDuplicates()
        {
            var items = lvDup.CheckedItems.Cast<ListViewItem>().ToList();
            if (items.Count == 0) { Dialogs.Info(L.T("Vink eerst de bestanden aan die weg mogen.")); return; }
            foreach (ListViewGroup g in lvDup.Groups)
            {
                if (g.Items.Count > 0 && g.Items.Cast<ListViewItem>().All(li => li.Checked))
                {
                    if (!Dialogs.Confirm(L.F("In '{0}' zijn ALLE exemplaren geselecteerd. Toch doorgaan?", g.Header))) return;
                    break;
                }
            }
            if (!Dialogs.Confirm(L.F("{0} bestand(en) naar de prullenbak verplaatsen?", items.Count))) return;
            int done = 0;
            foreach (var li in items)
            {
                try
                {
                    Util.RecycleFile((string)li.Tag);
                    lvDup.Items.Remove(li);
                    done++;
                }
                catch { }
            }
            App.Log(L.F("Dubbele bestanden: {0} naar prullenbak", done));
        }
    }
}
