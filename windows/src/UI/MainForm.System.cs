using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    // Extra: Systeemherstel en Schijf wissen
    internal sealed partial class MainForm
    {
        // ==================================================================
        //  Systeemherstel
        // ==================================================================
        private ListView lvRest;
        private List<RestorePoint> restoreList = new List<RestorePoint>();

        private TabPage BuildRestoreTab()
        {
            var tab = Theme.Tab(L.T("Systeemherstel"));
            lvRest = Theme.ListView(new[] { L.T("Datum en tijd"), L.T("Omschrijving"), L.T("Soort"), L.T("Nr.") }, new[] { 160, 420, 180, 60 });
            var bar = Theme.Bar();
            var btnRef = Theme.Button(L.T("Vernieuwen"), 100);
            var btnNew = Theme.Button(L.T("Herstelpunt maken"), 140);
            var btnDel = Theme.Button(L.T("Verwijderen"), 100);
            var btnOpen = Theme.Button(L.T("Systeemherstel openen"), 160);
            var btnCfg = Theme.Button(L.T("Systeembescherming..."), 160);
            Theme.Add(bar, btnRef, btnNew, btnDel, btnOpen, btnCfg);
            Theme.Add(tab, lvRest, bar);
            lvRest.BringToFront();
            lazyLoaders[tab] = UpdateRestore;

            btnRef.Click += async (s, e) => await RunBusy(UpdateRestore);
            btnNew.Click += async (s, e) => await RunBusy(async () =>
            {
                string d = Dialogs.Input(L.T("Omschrijving van het herstelpunt:"), L.T("Handmatig herstelpunt (Sucking Simone)"));
                if (string.IsNullOrWhiteSpace(d)) return;
                await CreateRestorePoint(d);
                await UpdateRestore();
            });
            btnDel.Click += async (s, e) => await RunBusy(async () =>
            {
                var sel = SelectedTags<RestorePoint>(lvRest);
                if (sel.Count == 0) return;
                int newest = restoreList.Count > 0 ? restoreList.Max(r => r.Seq) : -1;
                if (sel.Any(r => r.Seq == newest))
                {
                    Dialogs.Warn(L.T("Het meest recente herstelpunt kan niet worden verwijderd (veiligheidsmaatregel)."));
                    return;
                }
                if (!Dialogs.Confirm(L.F("{0} herstelpunt(en) verwijderen?", sel.Count))) return;
                int fail = await Task.Run(() => RestorePoints.Delete(sel));
                if (fail > 0) Dialogs.Warn(L.F("{0} herstelpunt(en) konden niet aan een schaduwkopie worden gekoppeld en zijn niet verwijderd.", fail));
                await UpdateRestore();
            });
            btnOpen.Click += (s, e) => Util.Launch("rstrui.exe");
            btnCfg.Click += (s, e) => Util.Launch("SystemPropertiesProtection.exe");
            return tab;
        }

        private async Task UpdateRestore()
        {
            restoreList = await Task.Run(() => RestorePoints.List());
            lvRest.BeginUpdate();
            lvRest.Items.Clear();
            foreach (var r in restoreList.OrderByDescending(r => r.Time))
                lvRest.Items.Add(Theme.Item(r, r.Time.ToString("dd-MM-yyyy HH:mm"), r.Desc, r.Type, r.Seq.ToString()));
            lvRest.EndUpdate();
            SetStatus(lvRest.Items.Count == 0
                ? L.T("Geen herstelpunten gevonden (of Systeembescherming staat uit).")
                : L.F("{0} herstelpunten", lvRest.Items.Count));
        }

        // ==================================================================
        //  Schijf wissen
        // ==================================================================
        private ComboBox cmbWipe;
        private List<DriveInfo> wipeDrives = new List<DriveInfo>();

        private TabPage BuildWipeTab()
        {
            var tab = Theme.Tab(L.T("Schijf wissen"));
            var panel = new FlowLayoutPanel
            {
                Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false, Padding = new Padding(12),
            };
            var info = Theme.Label(L.T("Overschrijf vrije ruimte zodat eerder verwijderde bestanden niet meer te herstellen zijn, of wis een complete (niet-systeem) schijf.\n") +
                                   L.T("Let op: bij SSD's is 'Vrije ruimte' minder zinvol; TRIM regelt dit meestal al. Hele schijf wissen is ONOMKEERBAAR."));
            info.MaximumSize = new Size(860, 0);
            cmbWipe = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 360 };
            var rbFree = new RadioButton { Text = L.T("Alleen vrije ruimte (cipher /w, 3 doorgangen: 0x00, 0xFF, willekeurig)"), AutoSize = true, Checked = true };
            var rbFull = new RadioButton { Text = L.T("Hele schijf (volledig formatteren met nullen, kies aantal doorgangen)"), AutoSize = true };
            var pnlPass = new FlowLayoutPanel { AutoSize = true };
            var numPass = new NumericUpDown { Minimum = 1, Maximum = 7, Value = 1, Width = 60 };
            Theme.Add(pnlPass, Theme.Label(L.T("Doorgangen (hele schijf):")), numPass);
            var btnWipe = Theme.Button(L.T("Wissen starten"), 160);
            var btnRef = Theme.Button(L.T("Stations vernieuwen"), 160);
            var pnlBtns = new FlowLayoutPanel { AutoSize = true };
            Theme.Add(pnlBtns, btnWipe, btnRef);
            Theme.Add(panel, info, Theme.Label(L.T("Station:")), cmbWipe, rbFree, rbFull, pnlPass, pnlBtns);
            tab.Controls.Add(panel);
            lazyLoaders[tab] = () => { UpdateWipeDrives(); return Task.CompletedTask; };

            btnRef.Click += (s, e) => UpdateWipeDrives();
            btnWipe.Click += (s, e) =>
            {
                if (cmbWipe.SelectedIndex < 0) return;
                var d = wipeDrives[cmbWipe.SelectedIndex];
                string letter = d.Name.Substring(0, 1).ToUpperInvariant();
                if (rbFree.Checked)
                {
                    if (!Dialogs.Confirm(L.F("Vrije ruimte op {0} overschrijven? Dit kan lang duren. Bestaande bestanden blijven intact.", d.Name))) return;
                    Util.Launch("cmd.exe", $"/k cipher /w:{letter}:\\");
                    App.Log(L.F("Vrije ruimte wissen gestart op {0}", d.Name));
                    return;
                }
                string sys = Path.GetPathRoot(Environment.SystemDirectory).Substring(0, 1).ToUpperInvariant();
                if (letter == sys) { Dialogs.Warn(L.T("Het Windows-station kan niet volledig worden gewist.")); return; }
                string typed = Dialogs.Input(L.F("ALLE GEGEVENS op station {0}: worden onherroepelijk vernietigd.\n\nTyp de stationsletter ({0}) ter bevestiging:", letter));
                if (!string.Equals(typed.Trim(), letter, StringComparison.OrdinalIgnoreCase)) { Dialogs.Info(L.T("Geannuleerd.")); return; }
                int n = (int)numPass.Value;
                string pass = Util.PsQuote(L.F("Doorgang {0} van {1} - station {2}: wordt volledig overschreven...", "{0}", n, letter));
                string cmd = $"for($i=1;$i -le {n};$i++){{ Write-Host ({pass} -f $i); " +
                             $"Format-Volume -DriveLetter {letter} -FileSystem NTFS -Full -Force -NewFileSystemLabel 'Gewist' | Out-Null }}; " +
                             $"Write-Host {Util.PsQuote(L.T("Klaar."))}; Read-Host {Util.PsQuote(L.T("Druk op Enter om te sluiten"))}";
                Util.StartPowerShellWindow(cmd)?.Dispose();
                App.Log(L.F("Hele schijf wissen gestart op {0}: ({1} doorgangen)", letter, n));
            };
            return tab;
        }

        private void UpdateWipeDrives()
        {
            cmbWipe.Items.Clear();
            wipeDrives = DriveInfo.GetDrives().Where(d =>
            {
                try { return d.IsReady && (d.DriveType == DriveType.Fixed || d.DriveType == DriveType.Removable); }
                catch { return false; }
            }).ToList();
            foreach (var d in wipeDrives)
            {
                string lbl = string.IsNullOrEmpty(d.VolumeLabel) ? L.T("Lokaal station") : d.VolumeLabel;
                cmbWipe.Items.Add(L.F("{0} {1} - {2} vrij van {3}", d.Name, lbl, Util.FormatSize(d.AvailableFreeSpace), Util.FormatSize(d.TotalSize)));
            }
            if (cmbWipe.Items.Count > 0) cmbWipe.SelectedIndex = 0;
        }
    }
}
