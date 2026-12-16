using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    /// <summary>
    /// Hoofdvenster. De tabbladen staan elk in een eigen bestand (MainForm.*.cs).
    /// Zwaar werk draait op de achtergrond, zodat het venster blijft reageren.
    /// </summary>
    internal sealed partial class MainForm : Form
    {
        private readonly ToolStripStatusLabel lblStatus;
        private readonly ToolStripProgressBar pbStatus;
        private readonly TabControl tabs;
        private readonly TabControl toolTabs;
        private readonly TabPage tabTools;

        private bool busy;
        private volatile bool cancelWalk;
        private readonly HashSet<TabPage> loaded = new HashSet<TabPage>();
        private readonly Dictionary<TabPage, Func<Task>> lazyLoaders = new Dictionary<TabPage, Func<Task>>();

        public MainForm()
        {
            Text = L.F("{0} {1} - zuigt je pc schoon", App.Name, App.Version);
            BackColor = Theme.PinkLight;
            Size = new Size(1180, 760);
            MinimumSize = new Size(940, 600);
            StartPosition = FormStartPosition.CenterScreen;
            Font = Theme.FontUI;
            Icon = Theme.AppIcon() ?? Icon;

            var statusStrip = new StatusStrip { BackColor = Theme.Pink };
            lblStatus = new ToolStripStatusLabel(L.T("Gereed")) { Spring = true, TextAlign = ContentAlignment.MiddleLeft, ForeColor = Color.White };
            pbStatus = new ToolStripProgressBar { Width = 220, Visible = false };
            statusStrip.Items.AddRange(new ToolStripItem[] { lblStatus, pbStatus });

            tabs = new TabControl { Dock = DockStyle.Fill, Padding = new Point(14, 6) };

            tabTools = Theme.Tab(L.T("Extra"));
            toolTabs = new TabControl { Dock = DockStyle.Fill, Multiline = true, Padding = new Point(10, 5) };
            tabTools.Controls.Add(toolTabs);

            tabs.TabPages.Add(BuildHomeTab());
            tabs.TabPages.Add(BuildCleanTab());
            tabs.TabPages.Add(BuildRegistryTab());
            tabs.TabPages.Add(tabTools);
            tabs.TabPages.Add(BuildOptionsTab());

            toolTabs.TabPages.Add(BuildProgramsTab());
            toolTabs.TabPages.Add(BuildUpdatesTab());
            toolTabs.TabPages.Add(BuildDriversTab());
            toolTabs.TabPages.Add(BuildStartupTab());
            toolTabs.TabPages.Add(BuildContextTab());
            toolTabs.TabPages.Add(BuildExtensionsTab());
            toolTabs.TabPages.Add(BuildDiskTab());
            toolTabs.TabPages.Add(BuildDuplicatesTab());
            toolTabs.TabPages.Add(BuildRestoreTab());
            toolTabs.TabPages.Add(BuildWipeTab());

            Controls.Add(tabs);
            Controls.Add(statusStrip);
            tabs.BringToFront();

            // Gegevens pas laden wanneer een sub-tab voor het eerst wordt geopend
            toolTabs.SelectedIndexChanged += async (s, e) => await LoadTabOnce(toolTabs.SelectedTab);
            tabs.SelectedIndexChanged += async (s, e) =>
            {
                if (tabs.SelectedTab == tabTools) await LoadTabOnce(toolTabs.SelectedTab);
            };

            InitCleanTree(false);
            Shown += async (s, e) =>
            {
#if DEBUG
                if (TourDir != null) { var tour = RunTour(); }
#endif
                await LoadSystemSummary();
            };
            FormClosing += OnClosing;
        }

        private async Task LoadTabOnce(TabPage page)
        {
            if (page == null || loaded.Contains(page) || busy) return;
            if (!lazyLoaders.TryGetValue(page, out var loader)) return;
            loaded.Add(page);
            await RunBusy(loader);
        }

        // ------------------------------------------------------------------
        //  Status, voortgang en "bezig"
        // ------------------------------------------------------------------
        public void SetStatus(string text)
        {
            if (IsDisposed) return;
            if (InvokeRequired) { try { BeginInvoke(new Action(() => SetStatus(text))); } catch { } return; }
            lblStatus.Text = text;
        }

        public void SetProgress(int value, int max)
        {
            if (IsDisposed) return;
            if (InvokeRequired) { try { BeginInvoke(new Action(() => SetProgress(value, max))); } catch { } return; }
            if (max <= 0) { pbStatus.Value = 0; pbStatus.Visible = false; return; }
            pbStatus.Visible = true;
            pbStatus.Maximum = max;
            pbStatus.Value = Math.Min(Math.Max(value, 0), max);
        }

        /// <summary>Voert een taak uit terwijl de rest van de knoppen even wacht.</summary>
        private async Task RunBusy(Func<Task> work)
        {
            if (busy)
            {
                Dialogs.Info(L.T("Er loopt nog een taak. Wacht tot die klaar is, of klik op Stoppen."));
                return;
            }
            busy = true;
            Cursor = Cursors.AppStarting;
            try { await work(); }
            catch (Exception ex)
            {
                SetStatus(L.T("Fout: ") + ex.Message);
                Dialogs.Warn(L.F("Er ging iets mis:\n{0}", ex.Message));
            }
            finally
            {
                busy = false;
                if (!IsDisposed) Cursor = Cursors.Default;
                SetProgress(0, 0);
            }
        }

        private static List<T> SelectedTags<T>(ListView lv, bool useChecks = false)
        {
            var src = useChecks ? lv.CheckedItems.Cast<ListViewItem>() : lv.SelectedItems.Cast<ListViewItem>();
            return src.Select(i => i.Tag).OfType<T>().ToList();
        }

        /// <summary>
        /// Controleert of programma's die bij de onderdelen horen nog draaien en vraagt wat er moet gebeuren.
        /// Geeft null terug bij Annuleren, anders de onderdelen die verwerkt mogen worden.
        /// </summary>
        private async Task<List<T>> ResolveRunningApps<T>(List<T> items, Func<T, IEnumerable<string>> procs)
        {
            var names = items.SelectMany(procs).Where(n => !string.IsNullOrEmpty(n)).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
            if (names.Count == 0) return items;
            var running = names.SelectMany(n => { try { return Process.GetProcessesByName(n); } catch { return new Process[0]; } }).ToList();
            try
            {
                if (running.Count == 0) return items;
                var runSet = new HashSet<string>(running.Select(p => p.ProcessName), StringComparer.OrdinalIgnoreCase);
                string list = string.Join(", ", runSet);

                DialogResult ans = App.Opt.AutoClose
                    ? DialogResult.Yes
                    : Dialogs.Show(L.F("De volgende programma's zijn nog geopend: {0}\n\nJa = nu sluiten en daarna opschonen\nNee = deze onderdelen overslaan\nAnnuleren = stoppen", list),
                        MessageBoxButtons.YesNoCancel, MessageBoxIcon.Warning);
                if (ans == DialogResult.Cancel) return null;
                if (ans == DialogResult.Yes)
                {
                    foreach (var p in running) { try { p.Kill(); } catch { } }
                    await Task.Delay(1500);
                    return items;
                }
                return items.Where(i => !procs(i).Any(p => runSet.Contains(p))).ToList();
            }
            finally
            {
                foreach (var p in running) p.Dispose();
            }
        }

        private void OnClosing(object sender, FormClosingEventArgs e)
        {
            if (busy && e.CloseReason == CloseReason.UserClosing &&
                !Dialogs.Confirm(L.T("Er loopt nog een taak. Toch afsluiten?")))
            {
                e.Cancel = true;
                return;
            }
            cancelWalk = true;
            SyncOptions();
            App.Opt.Selected = CheckedCleanItems().Select(i => i.Key).ToList();
            App.Opt.Save(App.SettingsFile);
        }
    }
}
