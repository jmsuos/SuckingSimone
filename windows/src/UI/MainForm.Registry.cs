using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    internal sealed partial class MainForm
    {
        private CheckedListBox clbReg;
        private ListView lvReg;
        private Label lblRegSum;

        private TabPage BuildRegistryTab()
        {
            var tab = Theme.Tab(L.T("Register"));
            var split = Theme.Split(270);
            clbReg = new CheckedListBox { Dock = DockStyle.Fill, CheckOnClick = true, IntegralHeight = false };
            foreach (var c in RegistryScanner.Checks) clbReg.Items.Add(L.T(c.Name), c.Default);
            lvReg = Theme.ListView(new[] { L.T("Probleem"), L.T("Gegevens"), L.T("Registersleutel"), L.T("Waarde") }, new[] { 300, 260, 380, 160 }, true);

            var bar = Theme.Bar(DockStyle.Bottom);
            var btnScan = Theme.Button(L.T("Zoeken naar problemen"), 170);
            var btnFix = Theme.Button(L.T("Geselecteerde oplossen"), 170);
            var btnAll = Theme.Button(L.T("Alles (de)selecteren"), 140);
            var btnRestore = Theme.Button(L.T("Back-up terugzetten..."), 160);
            var btnOpen = Theme.Button(L.T("Openen in Regedit"), 140);
            lblRegSum = Theme.Label("");
            Theme.Add(bar, btnScan, btnFix, btnAll, btnOpen, btnRestore, lblRegSum);

            var info = Theme.Label(L.F("Voor elke reparatie wordt automatisch een .reg-back-up gemaakt in:\n{0}", App.BackupDir), false);
            info.Dock = DockStyle.Bottom;
            info.Height = 50;
            info.ForeColor = Color.DimGray;
            Theme.Add(split.Panel1, clbReg, info);
            clbReg.BringToFront();
            split.Panel2.Controls.Add(lvReg);
            Theme.Add(tab, split, bar);
            split.BringToFront();

            btnScan.Click += async (s, e) => await RunBusy(RegScan);
            btnAll.Click += (s, e) =>
            {
                bool state = lvReg.CheckedItems.Count < lvReg.Items.Count;
                lvReg.BeginUpdate();
                foreach (ListViewItem i in lvReg.Items) i.Checked = state;
                lvReg.EndUpdate();
            };
            btnFix.Click += async (s, e) => await RunBusy(RegFix);
            btnOpen.Click += (s, e) =>
            {
                if (lvReg.SelectedItems.Count > 0 && lvReg.SelectedItems[0].Tag is RegIssue ri) Util.OpenRegeditAt(ri.Key);
            };
            btnRestore.Click += async (s, e) => await RunBusy(RegRestore);
            return tab;
        }

        private async Task RegScan()
        {
            lvReg.Items.Clear();
            var checks = clbReg.CheckedIndices.Cast<int>().Select(ix => RegistryScanner.Checks[ix]).ToList();
            var found = new List<RegIssue>();
            int i = 0;
            foreach (var c in checks)
            {
                i++;
                SetProgress(i, checks.Count);
                SetStatus(L.F("Register controleren: {0}", L.T(c.Name)));
                await Task.Run(() => c.Run(found));
            }
            lvReg.BeginUpdate();
            foreach (var it in found)
            {
                var li = Theme.Item(it, $"[{L.T(it.Cat)}] {it.Problem}", it.Data, it.Key, it.Value);
                li.Checked = true;
                lvReg.Items.Add(li);
            }
            lvReg.EndUpdate();
            SetProgress(0, 0);
            lblRegSum.Text = L.F("{0} problemen gevonden", found.Count);
            SetStatus(lblRegSum.Text);
        }

        private async Task RegFix()
        {
            var sel = SelectedTags<RegIssue>(lvReg, true);
            if (sel.Count == 0) { Dialogs.Info(L.T("Er zijn geen problemen geselecteerd.")); return; }
            if (!Dialogs.Confirm(L.F("{0} registerproblemen oplossen?\nEr wordt eerst een back-up gemaakt.", sel.Count))) return;
            if (App.Opt.RestorePointBeforeReg) await CreateRestorePoint(L.T("Sucking Simone - voor registeropschoning"));
            SetStatus(L.T("Back-up van het register maken..."));
            var r = await Task.Run(() => RegistryScanner.Repair(sel));
            Dialogs.Info(L.F("{0} problemen opgelost, {1} mislukt.\n\nBack-up opgeslagen als:\n{2}", r.Ok, r.Fail, r.Backup));
            await RegScan();
        }

        private async Task RegRestore()
        {
            string file;
            using (var dlg = new OpenFileDialog { InitialDirectory = App.BackupDir, Filter = L.T("Registerbestanden (*.reg)|*.reg") })
            {
                if (dlg.ShowDialog(this) != DialogResult.OK) return;
                file = dlg.FileName;
            }
            SetStatus(L.T("Back-up terugzetten..."));
            var r = await Task.Run(() => Util.RunHidden("reg.exe", $"import \"{file}\""));
            if (r.ExitCode == 0)
            {
                App.Log(L.F("Register-back-up teruggezet: {0}", file));
                SetStatus(L.T("Back-up teruggezet"));
                Dialogs.Info(L.T("De back-up is teruggezet."));
            }
            else
            {
                SetStatus(L.T("Terugzetten mislukt"));
                Dialogs.Warn(L.T("Terugzetten is (deels) mislukt."));
            }
        }

        /// <summary>Maakt een herstelpunt en meldt het als dat niet lukt. Geeft true bij succes.</summary>
        private async Task<bool> CreateRestorePoint(string desc)
        {
            SetStatus(L.T("Herstelpunt maken (dit kan even duren)..."));
            string err = await Task.Run(() => RestorePoints.Create(desc));
            SetStatus(L.T("Gereed"));
            if (err != null)
            {
                Dialogs.Warn(L.F("Kon geen herstelpunt maken:\n{0}\n\nControleer of Systeembescherming aan staat voor het systeemstation.", err));
                return false;
            }
            return true;
        }
    }
}
