using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    // Extra: Schijfanalyse. Eén scan, twee weergaven: een mappenboom op grootte (zoals TreeSize)
    // en de verdeling naar soort bestand met de grootste bestanden.
    internal sealed partial class MainForm
    {
        private ListView lvDiskCat, lvDiskFiles, lvDirItems;
        private TreeView tvDirs;
        private ComboBox cmbDrive;
        private TextBox txtDiskPath;
        private Label lblUsage, lblDirInfo;
        private ProgressBar pbUsage;
        private List<BigFile> diskBig = new List<BigFile>();
        private DirNode diskRoot;
        private Control lastDirFocus;      // boom of lijst: waar werken de knoppen op
        private const int MaxFilesPerFolder = 1000;

        private sealed class DriveChoice
        {
            public string Root, Text;
            public override string ToString() => Text;
        }

        private TabPage BuildDiskTab()
        {
            var tab = Theme.Tab(L.T("Schijfanalyse"));

            // --- Bovenbalk: schijf of map kiezen ---
            var bar = Theme.Bar();
            cmbDrive = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 270, Margin = new Padding(3, 6, 3, 0) };
            txtDiskPath = Theme.TextBox(260, Path.GetPathRoot(Environment.SystemDirectory));
            var btnBrowse = Theme.Button(L.T("Bladeren..."), 90);
            var btnRun = Theme.Button(L.T("Analyseren"), 100);
            var btnStop = Theme.Button(L.T("Stoppen"), 80);
            Theme.Add(bar, Theme.Label(L.T("Schijf:")), cmbDrive, Theme.Label(L.T("Map:")), txtDiskPath, btnBrowse, btnRun, btnStop);

            var usage = Theme.Bar();
            usage.Height = 30;
            pbUsage = new ProgressBar { Width = 260, Height = 16, Margin = new Padding(6, 6, 6, 0), Maximum = 1000 };
            lblUsage = Theme.Label("");
            lblUsage.Margin = new Padding(3, 6, 3, 0);
            Theme.Add(usage, pbUsage, lblUsage);

            // --- Weergave 1: mappenboom ---
            var inner = new TabControl { Dock = DockStyle.Fill, Padding = new Point(10, 4) };
            var pgTree = Theme.Tab(L.T("Mappen"));
            var split = Theme.Split(400);
            tvDirs = new TreeView { Dock = DockStyle.Fill, HideSelection = false, ShowLines = true, ItemHeight = 20 };
            lvDirItems = Theme.ListView(new[] { L.T("Naam"), L.T("Grootte"), L.T("Aandeel"), "%", L.T("Bestanden"), L.T("Mappen"), L.T("Gewijzigd") },
                                        new[] { 280, 90, 150, 55, 80, 70, 120 });
            lvDirItems.SmallImageList = Theme.DiskIcons();
            foreach (int c in new[] { 1, 3, 4, 5 }) lvDirItems.Columns[c].TextAlign = HorizontalAlignment.Right;
            var treeBar = Theme.Bar(DockStyle.Bottom);
            var btnUp = Theme.Button(L.T("Map omhoog"), 110);
            var btnTreeShow = Theme.Button(L.T("Tonen in Verkenner"), 140);
            var btnTreeDel = Theme.Button(L.T("Naar prullenbak"), 150);
            lblDirInfo = Theme.Label("");
            Theme.Add(treeBar, btnUp, btnTreeShow, btnTreeDel, lblDirInfo);
            split.Panel1.Controls.Add(tvDirs);
            split.Panel2.Controls.Add(lvDirItems);
            Theme.Add(pgTree, split, treeBar);
            split.BringToFront();

            var menu = new ContextMenuStrip();
            menu.Items.Add(L.T("Tonen in Verkenner"), null, (s, e) => DirShowSelected());
            menu.Items.Add(L.T("Naar prullenbak"), null, (s, e) => DirRecycleSelected());
            tvDirs.ContextMenuStrip = menu;
            lvDirItems.ContextMenuStrip = menu;

            // --- Weergave 2: soorten en grote bestanden ---
            var pgTypes = Theme.Tab(L.T("Soorten en grote bestanden"));
            var split2 = Theme.Split(340);
            lvDiskCat = Theme.ListView(new[] { L.T("Categorie"), L.T("Bestanden"), L.T("Grootte"), "%" }, new[] { 130, 80, 80, 45 });
            lvDiskFiles = Theme.ListView(new[] { L.T("Bestand"), L.T("Grootte"), L.T("Gewijzigd"), L.T("Map") }, new[] { 260, 90, 120, 420 });
            split2.Panel1.Controls.Add(lvDiskCat);
            split2.Panel2.Controls.Add(lvDiskFiles);
            var typesBar = Theme.Bar(DockStyle.Bottom);
            var btnShow = Theme.Button(L.T("Tonen in Verkenner"), 140);
            var btnDel = Theme.Button(L.T("Naar prullenbak"), 150);
            Theme.Add(typesBar, btnShow, btnDel);
            Theme.Add(pgTypes, split2, typesBar);
            split2.BringToFront();

            inner.TabPages.Add(pgTree);
            inner.TabPages.Add(pgTypes);
            Theme.Add(tab, inner, usage, bar);
            inner.BringToFront();

            FillDiskDrives();

            // --- Gebeurtenissen ---
            cmbDrive.SelectedIndexChanged += (s, e) =>
            {
                if (cmbDrive.SelectedItem is DriveChoice d) txtDiskPath.Text = d.Root;
                UpdateUsage(txtDiskPath.Text);
            };
            txtDiskPath.Leave += (s, e) => UpdateUsage(txtDiskPath.Text);
            btnBrowse.Click += (s, e) => { BrowseInto(txtDiskPath); UpdateUsage(txtDiskPath.Text); };
            btnStop.Click += (s, e) => cancelWalk = true;
            btnRun.Click += async (s, e) => await RunBusy(() => DiskAnalyze(txtDiskPath.Text.Trim()));

            tvDirs.Enter += (s, e) => lastDirFocus = tvDirs;
            lvDirItems.Enter += (s, e) => lastDirFocus = lvDirItems;
            menu.Opening += (s, e) => lastDirFocus = menu.SourceControl;
            tvDirs.BeforeExpand += (s, e) => PopulateChildren(e.Node);
            tvDirs.AfterSelect += (s, e) => ShowDirItems(e.Node?.Tag as DirNode);
            tvDirs.NodeMouseClick += (s, e) => { if (e.Button == MouseButtons.Right) tvDirs.SelectedNode = e.Node; };
            lvDirItems.DoubleClick += (s, e) =>
            {
                if (lvDirItems.SelectedItems.Count == 0) return;
                object tag = lvDirItems.SelectedItems[0].Tag;
                if (tag is DirNode d) SelectDirNode(d);
                else if (tag is BigFile f) Util.OpenInExplorer(f.Path);
            };
            lvDirItems.KeyDown += (s, e) =>
            {
                if (e.KeyCode == Keys.Back) btnUp.PerformClick();
                else if (e.KeyCode == Keys.Delete) DirRecycleSelected();
            };
            btnUp.Click += (s, e) =>
            {
                var parent = tvDirs.SelectedNode?.Parent;
                if (parent != null) tvDirs.SelectedNode = parent;
            };
            btnTreeShow.Click += (s, e) => DirShowSelected();
            btnTreeDel.Click += (s, e) => DirRecycleSelected();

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
                    if (!File.Exists(p))
                    {
                        lvDiskFiles.Items.Remove(li);
                        ForgetFile(p);
                    }
                }
                ShowDirItems(tvDirs.SelectedNode?.Tag as DirNode);
            };
            return tab;
        }

        // ------------------------------------------------------------------
        //  Schijven en gebruik
        // ------------------------------------------------------------------
        private void FillDiskDrives()
        {
            cmbDrive.Items.Clear();
            string sys = Path.GetPathRoot(Environment.SystemDirectory);
            foreach (var d in DriveInfo.GetDrives())
            {
                try
                {
                    if (!d.IsReady || (d.DriveType != DriveType.Fixed && d.DriveType != DriveType.Removable)) continue;
                    string label = string.IsNullOrEmpty(d.VolumeLabel) ? L.T("Lokale schijf") : d.VolumeLabel;
                    var c = new DriveChoice
                    {
                        Root = d.RootDirectory.FullName,
                        Text = L.F("{0} {1}  ({2} vrij van {3})", d.Name.TrimEnd('\\'), label, Util.FormatSize(d.TotalFreeSpace), Util.FormatSize(d.TotalSize)),
                    };
                    cmbDrive.Items.Add(c);
                    if (string.Equals(c.Root, sys, StringComparison.OrdinalIgnoreCase)) cmbDrive.SelectedItem = c;
                }
                catch { }
            }
            if (cmbDrive.SelectedIndex < 0 && cmbDrive.Items.Count > 0) cmbDrive.SelectedIndex = 0;
            UpdateUsage(txtDiskPath.Text);
        }

        private static DriveInfo DriveOf(string path)
        {
            try
            {
                string root = Path.GetPathRoot(Path.GetFullPath(path));
                var d = new DriveInfo(root);
                return d.IsReady ? d : null;
            }
            catch { return null; }
        }

        private void UpdateUsage(string path)
        {
            var d = DriveOf(path);
            if (d == null) { lblUsage.Text = ""; pbUsage.Value = 0; return; }
            long used = d.TotalSize - d.TotalFreeSpace;
            double pct = d.TotalSize > 0 ? 100.0 * used / d.TotalSize : 0;
            pbUsage.Value = (int)Math.Round(pct * 10);
            lblUsage.Text = L.F("{0} {1} gebruikt van {2} ({3:0}%), {4} vrij", d.Name.TrimEnd('\\'), Util.FormatSize(used), Util.FormatSize(d.TotalSize), pct, Util.FormatSize(d.TotalFreeSpace));
        }

        private static bool IsDriveRoot(string path)
        {
            try
            {
                string full = Path.GetFullPath(path).TrimEnd('\\');
                return string.Equals(full, Path.GetPathRoot(full)?.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase);
            }
            catch { return false; }
        }

        // ------------------------------------------------------------------
        //  Scannen
        // ------------------------------------------------------------------
        private async Task DiskAnalyze(string root)
        {
            if (!Directory.Exists(root)) { Dialogs.Warn(L.T("Deze map bestaat niet.")); return; }
            root = Path.GetFullPath(root);
            UpdateUsage(root);
            tvDirs.Nodes.Clear();
            lvDirItems.Items.Clear();
            lvDiskCat.Items.Clear();
            lvDiskFiles.Items.Clear();
            lblDirInfo.Text = "";
            diskRoot = null;
            diskBig = new List<BigFile>();
            cancelWalk = false;

            // Bij een hele schijf weten we vooraf ongeveer hoeveel er te scannen is
            long expected = 0;
            var drive = DriveOf(root);
            if (drive != null && IsDriveRoot(root)) expected = drive.TotalSize - drive.TotalFreeSpace;

            var scanner = new DiskScanner(() => cancelWalk);
            var timer = new Timer { Interval = 300 };
            timer.Tick += (s, e) =>
            {
                SetStatus(L.F("Schijfanalyse... {0:N0} bestanden, {1} ({2})", scanner.FilesSeen, Util.FormatSize(scanner.BytesSeen), scanner.Current));
                if (expected > 0) SetProgress((int)Math.Min(1000, scanner.BytesSeen * 1000 / expected), 1000);
            };
            timer.Start();
            try { await Task.Run(() => scanner.Scan(root)); }
            finally { timer.Stop(); timer.Dispose(); }

            diskRoot = scanner.Root;
            diskBig = scanner.BigFiles;

            // Mappenboom
            tvDirs.BeginUpdate();
            var rootNode = MakeTreeNode(diskRoot);
            tvDirs.Nodes.Add(rootNode);
            rootNode.Expand();
            tvDirs.EndUpdate();
            tvDirs.SelectedNode = rootNode;

            // Soorten
            var cats = new Dictionary<string, long[]>();
            foreach (var kv in scanner.Extensions)
            {
                string c = CategoryOfExt(kv.Key);
                if (!cats.TryGetValue(c, out long[] st)) cats[c] = st = new long[2];
                st[0] += kv.Value[0];
                st[1] += kv.Value[1];
            }
            long total = diskRoot.Size;
            lvDiskCat.BeginUpdate();
            lvDiskCat.Items.Add(Theme.Item(L.T("Alles"), L.T("Alles"), diskRoot.Files.ToString("N0"), Util.FormatSize(total), "100"));
            foreach (var kv in cats.OrderByDescending(x => x.Value[1]))
            {
                double pct = total > 0 ? Math.Round(100.0 * kv.Value[1] / total, 1) : 0;
                lvDiskCat.Items.Add(Theme.Item(kv.Key, kv.Key, kv.Value[0].ToString("N0"), Util.FormatSize(kv.Value[1]), pct.ToString()));
            }
            lvDiskCat.EndUpdate();
            ShowDiskFiles(L.T("Alles"));

            string msg = L.F(cancelWalk ? "Analyse gestopt: {0:N0} bestanden, {1}" : "Analyse klaar: {0:N0} bestanden, {1}", diskRoot.Files, Util.FormatSize(total));
            if (scanner.DeniedDirs > 0) msg += L.F(" ({0:N0} mappen niet toegankelijk)", scanner.DeniedDirs);
            SetStatus(msg);
            tvDirs.Focus();
        }

        // ------------------------------------------------------------------
        //  Mappenboom
        // ------------------------------------------------------------------
        private static readonly object Dummy = new object();

        private static string NodeText(DirNode d)
            => d.Parent == null
                ? L.F("{0}   {1}", d.Path, Util.FormatSize(d.Size))
                : L.F("{0}   {1}  ({2:0.0}%)", d.Name, Util.FormatSize(d.Size), d.PercentOfParent);

        private static TreeNode MakeTreeNode(DirNode d)
        {
            var n = new TreeNode(NodeText(d)) { Tag = d };
            if (d.Denied) n.ForeColor = Color.Gray;
            if (d.Children.Count > 0) n.Nodes.Add(new TreeNode("...") { Tag = Dummy });
            return n;
        }

        private void PopulateChildren(TreeNode node)
        {
            if (node.Nodes.Count != 1 || node.Nodes[0].Tag != Dummy || !(node.Tag is DirNode d)) return;
            tvDirs.BeginUpdate();
            node.Nodes.Clear();
            node.Nodes.AddRange(d.Children.Select(MakeTreeNode).ToArray());
            tvDirs.EndUpdate();
        }

        private TreeNode FindTreeNode(DirNode target)
        {
            if (target == null || tvDirs.Nodes.Count == 0) return null;
            var chain = new Stack<DirNode>();
            for (var x = target; x != null; x = x.Parent) chain.Push(x);
            TreeNode cur = tvDirs.Nodes[0];
            if (cur.Tag != chain.Pop()) return null;
            while (chain.Count > 0)
            {
                var want = chain.Pop();
                PopulateChildren(cur);
                cur = cur.Nodes.Cast<TreeNode>().FirstOrDefault(n => n.Tag == want);
                if (cur == null) return null;
            }
            return cur;
        }

        private void SelectDirNode(DirNode d)
        {
            var n = FindTreeNode(d);
            if (n == null) return;
            n.Parent?.Expand();
            tvDirs.SelectedNode = n;
            n.EnsureVisible();
        }

        /// <summary>Rechts: de submappen en bestanden van de gekozen map, op grootte.</summary>
        private void ShowDirItems(DirNode d)
        {
            lvDirItems.BeginUpdate();
            lvDirItems.Items.Clear();
            if (d == null) { lvDirItems.EndUpdate(); lblDirInfo.Text = ""; return; }

            var files = new List<BigFile>();
            try
            {
                foreach (var f in new DirectoryInfo(d.Path).EnumerateFiles())
                    files.Add(new BigFile { Path = f.FullName, Size = f.Length, Modified = f.LastWriteTime });
            }
            catch { }
            files.Sort((a, b) => b.Size.CompareTo(a.Size));

            double basis = Math.Max(1, d.Size);
            // De balk loopt ten opzichte van het grootste onderdeel, zodat verschillen goed zichtbaar zijn
            barMax = Math.Max(1, Math.Max(d.Children.Count > 0 ? d.Children[0].Size : 0, files.Count > 0 ? files[0].Size : 0));
            foreach (var c in d.Children)
            {
                var li = DirItem(c, c.Name, c.Size, basis, c.Files, c.Dirs, c.Modified, 0);
                if (c.Denied) Gray(li);
                lvDirItems.Items.Add(li);
            }
            foreach (var f in files.Take(MaxFilesPerFolder))
                lvDirItems.Items.Add(DirItem(f, f.Name, f.Size, basis, -1, -1, f.Modified, 1));
            if (files.Count > MaxFilesPerFolder)
            {
                long rest = files.Skip(MaxFilesPerFolder).Sum(f => f.Size);
                var li = DirItem(null, L.F("... nog {0:N0} kleinere bestanden", files.Count - MaxFilesPerFolder), rest, basis, files.Count - MaxFilesPerFolder, -1, DateTime.MinValue, 1);
                Gray(li);
                lvDirItems.Items.Add(li);
            }
            lvDirItems.EndUpdate();
            lblDirInfo.Text = L.F("{0}: {1} in {2:N0} bestanden en {3:N0} mappen", d.Path, Util.FormatSize(d.Size), d.Files, d.Dirs);
        }

        private double barMax = 1;

        private static void Gray(ListViewItem li)
        {
            for (int i = 0; i < li.SubItems.Count; i++)
                if (i != 2) li.SubItems[i].ForeColor = Color.Gray;
        }

        private ListViewItem DirItem(object tag, string name, long size, double basis, long files, long dirs, DateTime modified, int icon)
        {
            double pct = 100.0 * size / basis;
            var li = Theme.Item(tag, name, Util.FormatSize(size), Util.Bar(100.0 * size / barMax, 12), pct.ToString("0.0"),
                files >= 0 ? files.ToString("N0") : "", dirs >= 0 ? dirs.ToString("N0") : "",
                modified > DateTime.MinValue ? modified.ToString("dd-MM-yyyy HH:mm") : "");
            li.ImageIndex = icon;
            li.UseItemStyleForSubItems = false;
            li.SubItems[2].ForeColor = Theme.Pink;
            li.SubItems[1].Tag = size;           // exact sorteren
            li.SubItems[2].Tag = size;           // de balk sorteert op grootte
            li.SubItems[3].Tag = size;
            li.SubItems[4].Tag = files;
            li.SubItems[5].Tag = dirs;
            return li;
        }

        private void DirShowSelected()
        {
            if (lastDirFocus == lvDirItems)
            {
                if (lvDirItems.SelectedItems.Count == 0) return;
                object tag = lvDirItems.SelectedItems[0].Tag;
                if (tag is DirNode d) Util.OpenInExplorer(d.Path);
                else if (tag is BigFile f) Util.OpenInExplorer(f.Path);
                return;
            }
            if (tvDirs.SelectedNode?.Tag is DirNode n) Util.OpenInExplorer(n.Path);
        }

        /// <summary>Verplaatst de gekozen mappen of bestanden naar de prullenbak en werkt de totalen bij.</summary>
        private void DirRecycleSelected()
        {
            var targets = new List<object>();
            bool fromList = lastDirFocus == lvDirItems;
            if (fromList) targets.AddRange(lvDirItems.SelectedItems.Cast<ListViewItem>().Select(i => i.Tag).Where(t => t is DirNode || t is BigFile));
            else if (tvDirs.SelectedNode?.Tag is DirNode n && n.Parent != null) targets.Add(n);
            if (targets.Count == 0) return;

            long size = targets.Sum(t => t is DirNode d ? d.Size : ((BigFile)t).Size);
            string what = targets.Count == 1
                ? (targets[0] is DirNode d1 ? d1.Path : ((BigFile)targets[0]).Path)
                : L.F("{0} onderdelen", targets.Count);
            if (!Dialogs.Confirm(L.F("{0} ({1}) naar de prullenbak verplaatsen?", what, Util.FormatSize(size)))) return;

            var current = tvDirs.SelectedNode?.Tag as DirNode;
            int done = 0;
            foreach (var t in targets)
            {
                if (t is DirNode d)
                {
                    try { Util.RecycleDirectory(d.Path); } catch { }
                    if (Directory.Exists(d.Path)) continue;
                    var tn = FindTreeNode(d);
                    d.Parent.Children.Remove(d);
                    d.Parent.Subtract(d.Size, d.Files, d.Dirs + 1);
                    diskBig.RemoveAll(b => b.Path.StartsWith(d.Path + "\\", StringComparison.OrdinalIgnoreCase));
                    if (current == d) current = d.Parent;
                    tn?.Remove();
                    done++;
                }
                else if (t is BigFile f)
                {
                    try { Util.RecycleFile(f.Path); } catch { }
                    if (File.Exists(f.Path)) continue;
                    ForgetFile(f.Path, f.Size);
                    done++;
                }
            }
            App.Log(L.F("Schijfanalyse: {0} onderdelen naar prullenbak ({1})", done, Util.FormatSize(size)));
            RefreshTreeTexts();
            SelectDirNode(current);
            ShowDirItems(current);
            UpdateUsage(txtDiskPath.Text);
        }

        /// <summary>Haalt een verwijderd bestand uit de totalen van de boom en uit de lijst met grote bestanden.</summary>
        private void ForgetFile(string path, long size = -1)
        {
            int i = diskBig.FindIndex(b => string.Equals(b.Path, path, StringComparison.OrdinalIgnoreCase));
            if (i >= 0) { if (size < 0) size = diskBig[i].Size; diskBig.RemoveAt(i); }
            if (size < 0 || diskRoot == null) return;
            var node = FindDirNode(Path.GetDirectoryName(path));
            if (node == null) return;
            node.OwnSize -= size;
            node.OwnFiles--;
            node.Subtract(size, 1, 0);
            RefreshTreeTexts();
        }

        private DirNode FindDirNode(string folder)
        {
            if (diskRoot == null || folder == null) return null;
            string rootPath = diskRoot.Path.TrimEnd('\\');
            if (!folder.StartsWith(rootPath, StringComparison.OrdinalIgnoreCase)) return null;
            var cur = diskRoot;
            foreach (string part in folder.Substring(rootPath.Length).Split(new[] { '\\' }, StringSplitOptions.RemoveEmptyEntries))
            {
                cur = cur.Children.FirstOrDefault(c => string.Equals(c.Name, part, StringComparison.OrdinalIgnoreCase));
                if (cur == null) return null;
            }
            return cur;
        }

        private void RefreshTreeTexts()
        {
            void Walk(TreeNodeCollection nodes)
            {
                foreach (TreeNode n in nodes)
                {
                    if (!(n.Tag is DirNode d)) continue;
                    string t = NodeText(d);
                    if (n.Text != t) n.Text = t;
                    if (n.IsExpanded) Walk(n.Nodes);
                }
            }
            tvDirs.BeginUpdate();
            Walk(tvDirs.Nodes);
            tvDirs.EndUpdate();
        }

        // ------------------------------------------------------------------
        //  Soorten en grote bestanden
        // ------------------------------------------------------------------
        private void ShowDiskFiles(string cat)
        {
            lvDiskFiles.BeginUpdate();
            lvDiskFiles.Items.Clear();
            int n = 0;
            foreach (var f in diskBig)
            {
                if (!string.IsNullOrEmpty(cat) && cat != L.T("Alles") && CategoryOfExt(f.Extension) != cat) continue;
                var li = Theme.Item(f.Path, f.Name, Util.FormatSize(f.Size), f.Modified.ToString("dd-MM-yyyy"), f.Folder);
                li.SubItems[1].Tag = f.Size;
                lvDiskFiles.Items.Add(li);
                if (++n >= 1500) break;
            }
            lvDiskFiles.EndUpdate();
        }

#if DEBUG
        /// <summary>Alleen in de Debug-build: analyseert een map en slaat schermafbeeldingen op (SuckingSimone.exe --disktest map pad).</summary>
        internal async Task RunDiskTest(string outDir, string path)
        {
            Directory.CreateDirectory(outDir);
            TourDir = outDir;
            tabs.SelectedTab = tabTools;
            Control p = tvDirs;
            while (p != null && !(p is TabPage tp && tp.Parent == toolTabs)) p = p.Parent;
            toolTabs.SelectedTab = (TabPage)p;
            var inner = (TabControl)tvDirs.Parent.Parent.Parent.Parent;   // boom > splitpaneel > split > pagina > tabbladen
            txtDiskPath.Text = path;
            await Task.Delay(500);
            await RunBusy(() => DiskAnalyze(path));
            if (tvDirs.Nodes.Count > 0 && tvDirs.Nodes[0].Nodes.Count > 0)
            {
                var biggest = tvDirs.Nodes[0].Nodes[0];
                biggest.Expand();
                tvDirs.SelectedNode = biggest;
            }
            await SaveTabShot("disk-tree");
            ListSorter.OnColumnClick(lvDirItems, 0);
            await SaveTabShot("disk-tree-sorted-name");
            inner.SelectedIndex = 1;
            await SaveTabShot("disk-types");
            Close();
        }
#endif
    }
}
