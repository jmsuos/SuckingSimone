using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    internal sealed partial class MainForm
    {
        private TabPage tabClean;
        private TreeView treeClean;
        private ListView lvClean;
        private Label lblCleanSum;

        private TabPage BuildCleanTab()
        {
            tabClean = Theme.Tab(L.T("Opschonen"));
            var split = Theme.Split(330);
            treeClean = new TreeView { CheckBoxes = true, Dock = DockStyle.Fill, HideSelection = false };
            lvClean = Theme.ListView(new[] { L.T("Onderdeel"), L.T("Bestanden"), L.T("Grootte"), L.T("Resultaat") }, new[] { 330, 90, 110, 260 });
            var bar = Theme.Bar(DockStyle.Bottom);
            var btnAnalyze = Theme.Button(L.T("Analyseren"), 120);
            var btnClean = Theme.Button(L.T("Opschonen"), 120);
            var btnDefaults = Theme.Button(L.T("Standaardselectie"), 130);
            lblCleanSum = Theme.Label("");
            Theme.Add(bar, btnAnalyze, btnClean, btnDefaults, lblCleanSum);
            split.Panel1.Controls.Add(treeClean);
            split.Panel2.Controls.Add(lvClean);
            Theme.Add(tabClean, split, bar);
            split.BringToFront();

            treeClean.AfterCheck += OnCleanTreeCheck;
            btnAnalyze.Click += async (s, e) => await RunBusy(async () => await CleanRun(true, false));
            btnClean.Click += async (s, e) => await RunBusy(async () => await CleanRun(false, false));
            btnDefaults.Click += (s, e) => InitCleanTree(true);
            return tabClean;
        }

        private void InitCleanTree(bool useDefaults)
        {
            treeClean.BeginUpdate();
            treeClean.Nodes.Clear();
            var selected = App.Opt.Selected;
            foreach (var cat in Cleaner.Items.Select(i => i.Cat).Distinct())
            {
                var cn = treeClean.Nodes.Add(L.T(cat));
                foreach (var it in Cleaner.Items.Where(i => i.Cat == cat))
                {
                    var n = cn.Nodes.Add(L.T(it.Name));
                    n.Tag = it;
                    n.Checked = !useDefaults && selected != null ? selected.Contains(it.Key) : it.Default;
                }
                cn.Checked = cn.Nodes.Cast<TreeNode>().All(x => x.Checked);
                cn.Expand();
            }
            treeClean.EndUpdate();
            if (treeClean.Nodes.Count > 0) treeClean.Nodes[0].EnsureVisible();
        }

        private void OnCleanTreeCheck(object sender, TreeViewEventArgs e)
        {
            if (e.Action == TreeViewAction.Unknown) return;     // wijziging vanuit de code zelf
            var n = e.Node;
            if (n.Nodes.Count > 0)
            {
                foreach (TreeNode c in n.Nodes) c.Checked = n.Checked;
                return;
            }
            if (n.Checked && n.Tag is CleanItem it && !string.IsNullOrEmpty(it.Warn))
            {
                if (Dialogs.Show(L.T(it.Warn), MessageBoxButtons.OKCancel, MessageBoxIcon.Warning) == DialogResult.Cancel)
                {
                    n.Checked = false;
                    return;
                }
            }
            var p = n.Parent;
            if (p != null) p.Checked = p.Nodes.Cast<TreeNode>().All(x => x.Checked);
        }

        private List<CleanItem> CheckedCleanItems()
        {
            var list = new List<CleanItem>();
            foreach (TreeNode cn in treeClean.Nodes)
                foreach (TreeNode n in cn.Nodes)
                    if (n.Checked && n.Tag is CleanItem it) list.Add(it);
            return list;
        }

        /// <summary>Analyseert of schoont de aangevinkte onderdelen op. Geeft het aantal (vrij te maken) bytes terug.</summary>
        private async Task<long> CleanRun(bool analyze, bool quiet)
        {
            var items = CheckedCleanItems();
            if (items.Count == 0)
            {
                if (!quiet) Dialogs.Info(L.T("Vink eerst een of meer onderdelen aan."));
                return 0;
            }
            if (!analyze)
            {
                if (!quiet && !Dialogs.Confirm(L.F("Weet je zeker dat je {0} onderdelen wilt opschonen?\nVerwijderde bestanden komen niet in de prullenbak.", items.Count)))
                    return 0;
                items = await ResolveRunningApps(items, i => i.Proc);
                if (items == null) return 0;
            }

            lvClean.Items.Clear();
            long totB = 0;
            long totF = 0;
            int totFail = 0, idx = 0;
            foreach (var it in items)
            {
                idx++;
                SetProgress(idx, items.Count);
                SetStatus($"{(analyze ? L.T("Analyseren") : L.T("Opschonen"))}: {L.T(it.Cat)} - {L.T(it.Name)}");
                CleanOutcome o = !analyze && it.ActionOnUiThread
                    ? Cleaner.Process(it, false)
                    : await Task.Run(() => Cleaner.Process(it, analyze));
                if (o.Bytes > 0) totB += o.Bytes;
                if (o.Files >= 0) totF += o.Files;
                totFail += o.Failed;
                lvClean.Items.Add(Theme.Item(o.Bytes, $"{L.T(it.Cat)} - {L.T(it.Name)}", o.Files >= 0 ? o.Files.ToString("N0") : "-",
                    Util.FormatSize(o.Bytes), o.Result));
            }
            SetProgress(0, 0);

            string msg;
            if (analyze)
            {
                msg = L.F("Analyse voltooid: {0} kan worden vrijgemaakt ({1:N0} bestanden).", Util.FormatSize(totB), totF);
            }
            else
            {
                msg = L.F("Opschonen voltooid: {0} vrijgemaakt ({1:N0} bestanden verwijderd", Util.FormatSize(totB), totF);
                if (totFail > 0) msg += L.F(", {0} in gebruik en overgeslagen", totFail);
                msg += ")";
                App.Log(msg);
            }
            lblCleanSum.Text = msg;
            SetStatus(msg);
            return totB;
        }
    }
}
