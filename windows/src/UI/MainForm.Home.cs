using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    internal sealed partial class MainForm
    {
        private Label lblHomeOS, lblHealth;
        private Button btnHomeClean;

        private TabPage BuildHomeTab()
        {
            var tab = Theme.Tab(L.T("Overzicht"));
            var panel = new FlowLayoutPanel
            {
                Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true, Padding = new Padding(20),
            };
            var title = Theme.Label(App.Name);
            title.Font = Theme.FontTitle;
            title.ForeColor = Theme.PinkDark;
            var sub = Theme.Label(L.T("Zuigt al je rommel weg. Geen account, geen licentie, geen reclame."));
            sub.ForeColor = Theme.Pink;
            sub.Font = Theme.FontMid;
            lblHomeOS = Theme.Label("");

            var btns = new FlowLayoutPanel { AutoSize = true, Margin = new Padding(0, 16, 0, 8) };
            var btnHealth = Theme.Button(L.T("Snelle controle uitvoeren"), 200);
            btnHomeClean = Theme.Button(L.T("Rommel opschonen"), 160);
            btnHomeClean.Enabled = false;
            Theme.Add(btns, btnHealth, btnHomeClean);

            lblHealth = Theme.Label(L.T("Klik op \"Snelle controle uitvoeren\" voor een overzicht van rommel, opstartprogramma's, updates en schijfruimte."));
            lblHealth.Font = Theme.FontMid;
            lblHealth.MaximumSize = new Size(620, 0);
            Theme.Add(panel, title, sub, lblHomeOS, btns, lblHealth);

            var logo = new PictureBox
            {
                Dock = DockStyle.Left, Width = 440, SizeMode = PictureBoxSizeMode.Zoom, BackColor = Color.Transparent,
                Padding = new Padding(10), Image = Theme.Logo(),
            };
            Theme.Add(tab, panel, logo);
            panel.BringToFront();

            btnHealth.Click += async (s, e) => await RunBusy(HealthCheck);
            btnHomeClean.Click += async (s, e) =>
            {
                tabs.SelectedTab = tabClean;
                await RunBusy(async () => await CleanRun(false, false));
            };
            return tab;
        }

        private async Task LoadSystemSummary()
        {
            string s = await Task.Run(() => SystemInfo.Summary());
            if (!IsDisposed) lblHomeOS.Text = s;
        }

        private async Task HealthCheck()
        {
            var lines = new List<string>();
            SetStatus(L.T("Rommel meten..."));
            long junk = await CleanRun(true, true);
            lines.Add(L.F("Rommel (geselecteerde onderdelen):   {0}", Util.FormatSize(junk)));

            SetStatus(L.T("Opstartprogramma's tellen..."));
            var st = await Task.Run(() => StartupManager.GetEntries());
            int on = st.Count(x => x.Enabled && x.Kind != StartupKind.Task);
            int tasks = st.Count(x => x.Kind == StartupKind.Task && x.Enabled);
            lines.Add(L.F("Opstartprogramma's ingeschakeld:   {0}  (plus {1} geplande taken van derden)", on, tasks));

            foreach (var d in DriveInfo.GetDrives())
            {
                try
                {
                    if (!d.IsReady || d.DriveType != DriveType.Fixed) continue;
                    double tot = d.TotalSize;
                    if (tot <= 0) tot = 1;
                    int pct = (int)Math.Round(100.0 * d.AvailableFreeSpace / tot);
                    string warn = pct < 10 ? L.T("  <- weinig ruimte!") : "";
                    lines.Add(L.F("Station {0}  {1} vrij van {2} ({3}%){4}", d.Name, Util.FormatSize(d.AvailableFreeSpace), Util.FormatSize(d.TotalSize), pct, warn));
                }
                catch { }
            }

            var rp = await Task.Run(() => RestorePoints.List());
            lines.Add(rp.Count > 0
                ? L.F("Laatste herstelpunt:   {0}", rp.Max(r => r.Time).ToString("dd-MM-yyyy HH:mm"))
                : L.T("Laatste herstelpunt:   geen gevonden"));

            SetStatus(L.T("Software-updates zoeken (winget)..."));
            var u = await Task.Run(() => Winget.GetUpgrades());
            if (u == null) lines.Add(L.T("Software-updates:   winget niet beschikbaar"));
            else
            {
                lines.Add(L.F("Software-updates beschikbaar:   {0}", u.Count));
                FillUpdates(u);
            }

            lblHealth.Text = string.Join("\n", lines);
            btnHomeClean.Enabled = junk > 0;
            SetStatus(L.T("Snelle controle voltooid"));
        }
    }
}
