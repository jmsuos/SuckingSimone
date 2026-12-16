using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    internal sealed partial class MainForm
    {
        private CheckBox chkAge, chkSecure, chkRP, chkAuto;
        private ListBox lbExcl;

        private TabPage BuildOptionsTab()
        {
            var tab = Theme.Tab(L.T("Opties"));
            var panel = new FlowLayoutPanel
            {
                Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false, Padding = new Padding(12), AutoScroll = true,
            };
            var o = App.Opt;
            chkAge = Theme.Check(L.T("Tijdelijke Windows-bestanden alleen verwijderen als ze ouder zijn dan 24 uur (aanbevolen)"), o.AgeFilter);
            chkSecure = Theme.Check(L.T("Veilig verwijderen: bestanden eerst overschrijven met nullen (trager)"), o.Secure);
            chkRP = Theme.Check(L.T("Systeemherstelpunt maken voordat registerproblemen worden opgelost"), o.RestorePointBeforeReg);
            chkAuto = Theme.Check(L.T("Geopende browsers/apps automatisch sluiten bij opschonen (zonder te vragen)"), o.AutoClose);

            var lblExcl = Theme.Label(L.T("Uitsluitingen (deze mappen/bestanden worden nooit opgeschoond):"));
            lblExcl.Margin = new Padding(3, 18, 3, 3);
            lbExcl = new ListBox { Width = 640, Height = 160 };
            foreach (string e in o.Exclusions) lbExcl.Items.Add(e);

            var pnlExcl = new FlowLayoutPanel { AutoSize = true };
            var btnAddDir = Theme.Button(L.T("Map toevoegen..."), 130);
            var btnAddFile = Theme.Button(L.T("Bestand toevoegen..."), 140);
            var btnRem = Theme.Button(L.T("Verwijderen"), 100);
            Theme.Add(pnlExcl, btnAddDir, btnAddFile, btnRem);

            var pnlMisc = new FlowLayoutPanel { AutoSize = true, Margin = new Padding(0, 18, 0, 0) };
            var btnLog = Theme.Button(L.T("Logboek openen"), 130);
            var btnBk = Theme.Button(L.T("Back-upmap openen"), 140);
            Theme.Add(pnlMisc, btnLog, btnBk);

            var about = Theme.Label(L.F("Sucking Simone {0} - geen account, geen licentie, geen telemetrie, geen advertenties.\nInstellingen: {1}", App.Version, App.SettingsFile));
            about.ForeColor = Color.DimGray;
            about.Margin = new Padding(3, 18, 3, 3);
            // Taal / Language
            var pnlLang = new FlowLayoutPanel { AutoSize = true, Margin = new Padding(0, 12, 0, 0) };
            var cmbLang = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 230, Margin = new Padding(3, 5, 3, 0) };
            string[] langCodes = { "auto", "nl", "en" };
            cmbLang.Items.AddRange(new object[] { L.T("Automatisch (systeemtaal)"), "Nederlands", "English" });
            cmbLang.SelectedIndex = Math.Max(0, Array.IndexOf(langCodes, o.Lang));
            var btnRestart = Theme.Button(L.T("Nu herstarten"), 130);
            btnRestart.Visible = false;
            Theme.Add(pnlLang, Theme.Label(L.T("Taal / Language:")), cmbLang, btnRestart);
            cmbLang.SelectedIndexChanged += (s, e) =>
            {
                o.Lang = langCodes[cmbLang.SelectedIndex];
                o.Save(App.SettingsFile);
                btnRestart.Visible = true;
                SetStatus(L.T("De nieuwe taal wordt gebruikt na een herstart."));
            };
            btnRestart.Click += (s, e) => RestartApp();

            Theme.Add(panel, chkAge, chkSecure, chkRP, chkAuto, pnlLang, lblExcl, lbExcl, pnlExcl, pnlMisc, about);
            tab.Controls.Add(panel);

            foreach (var c in new[] { chkAge, chkSecure, chkRP, chkAuto }) c.CheckedChanged += (s, e) => SyncOptions();
            btnAddDir.Click += (s, e) =>
            {
                using (var dlg = new FolderBrowserDialog())
                    if (dlg.ShowDialog(this) == DialogResult.OK) { lbExcl.Items.Add(dlg.SelectedPath); SyncOptions(); }
            };
            btnAddFile.Click += (s, e) =>
            {
                using (var dlg = new OpenFileDialog())
                    if (dlg.ShowDialog(this) == DialogResult.OK) { lbExcl.Items.Add(dlg.FileName); SyncOptions(); }
            };
            btnRem.Click += (s, e) =>
            {
                if (lbExcl.SelectedIndex >= 0) { lbExcl.Items.RemoveAt(lbExcl.SelectedIndex); SyncOptions(); }
            };
            btnLog.Click += (s, e) =>
            {
                if (!File.Exists(App.LogFile)) App.Log(L.T("Logboek aangemaakt"));
                Util.Launch("notepad.exe", "\"" + App.LogFile + "\"");
            };
            btnBk.Click += (s, e) => Util.OpenInExplorer(App.BackupDir);
            return tab;
        }

        /// <summary>Instellingen bewaren en het programma opnieuw starten (al met beheerdersrechten, dus zonder UAC-melding).</summary>
        private void RestartApp()
        {
            if (busy && !Dialogs.Confirm(L.T("Er loopt nog een taak. Toch afsluiten?"))) return;
            busy = false;    // OnClosing hoeft niet nog eens te vragen
            try { Process.Start(new ProcessStartInfo(Application.ExecutablePath) { UseShellExecute = true }); }
            catch { return; }
            Close();
        }

        private void SyncOptions()
        {
            var o = App.Opt;
            o.AgeFilter = chkAge.Checked;
            o.Secure = chkSecure.Checked;
            o.RestorePointBeforeReg = chkRP.Checked;
            o.AutoClose = chkAuto.Checked;
            o.Exclusions = lbExcl.Items.Cast<object>().Select(x => x.ToString()).ToList();
        }
    }
}
