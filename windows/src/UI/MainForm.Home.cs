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
        // Pictogrammen uit Segoe Fluent Icons / Segoe MDL2 Assets
        private const string GlyphSearch = "", GlyphDelete = "", GlyphPower = "", GlyphSync = "",
                             GlyphHistory = "", GlyphDrive = "";

        private HeroPanel hero;
        private PillButton btnHomeClean, btnHealth;
        private StatCard cardJunk, cardStartup, cardUpdates, cardRestore;
        private FlowLayoutPanel homeBody, cardsFlow, drivesFlow;
        private Label lblHealthHint;

        private TabPage BuildHomeTab()
        {
            var tab = Theme.Tab(L.T("Overzicht"));
            tab.Padding = new Padding(0);

            hero = new HeroPanel(Theme.Logo())
            {
                Dock = DockStyle.Top, Height = 282,
                Title = App.Name,
                Tagline = L.T("Zuigt al je rommel weg. Geen account, geen licentie, geen reclame."),
                Status = L.T("Nog niet gecontroleerd"),
            };
            btnHealth = new PillButton(L.T("Snelle controle uitvoeren"), GlyphSearch, true);
            btnHomeClean = new PillButton(L.T("Rommel opschonen"), GlyphDelete, false) { Enabled = false };
            Theme.Add(hero, btnHealth, btnHomeClean);
            hero.Resize += (s, e) => LayoutHero();
            LayoutHero();

            homeBody = new FlowLayoutPanel
            {
                Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true,
                Padding = new Padding(22, 0, 22, 16), BackColor = Theme.PinkLight,
            };
            lblHealthHint = new Label
            {
                AutoSize = true, ForeColor = Draw.Muted, Font = new Font("Segoe UI", 9.5f), Margin = new Padding(10, 0, 3, 4),
                Text = L.T("Klik op \"Snelle controle uitvoeren\" voor een overzicht van rommel, opstartprogramma's, updates en schijfruimte."),
            };
            cardsFlow = new FlowLayoutPanel { AutoSize = true, WrapContents = true, Margin = new Padding(0), BackColor = Theme.PinkLight };
            drivesFlow = new FlowLayoutPanel { AutoSize = true, WrapContents = true, Margin = new Padding(0), BackColor = Theme.PinkLight };

            cardJunk = HomeCard(GlyphDelete, L.T("Rommel"), Theme.Pink, () => tabs.SelectedTab = tabClean);
            cardStartup = HomeCard(GlyphPower, L.T("Opstartprogramma's"), Draw.Grape, () => OpenTool(L.T("Opstarten")));
            cardUpdates = HomeCard(GlyphSync, L.T("Software-updates"), Draw.Sky, () => OpenTool(L.T("Software-updates")));
            cardRestore = HomeCard(GlyphHistory, L.T("Laatste herstelpunt"), Draw.Good, () => OpenTool(L.T("Systeemherstel")));
            Theme.Add(cardsFlow, cardJunk, cardStartup, cardUpdates, cardRestore);

            Theme.Add(homeBody, SectionTitle(L.T("Gezondheid van je pc")), lblHealthHint, cardsFlow, SectionTitle(L.T("Opslag")), drivesFlow);
            homeBody.Resize += (s, e) => LayoutCards();

            Theme.Add(tab, homeBody, hero);
            homeBody.BringToFront();
            FillHomeDrives();

            btnHealth.Click += async (s, e) => await RunBusy(HealthCheck);
            btnHomeClean.Click += async (s, e) =>
            {
                tabs.SelectedTab = tabClean;
                await RunBusy(async () => await CleanRun(false, false));
            };
            return tab;
        }

        private static Label SectionTitle(string text) => new Label
        {
            Text = text, AutoSize = true, ForeColor = Theme.PinkDark, Font = new Font("Segoe UI Semibold", 14f),
            Margin = new Padding(8, 6, 3, 2),
        };

        private StatCard HomeCard(string glyph, string title, Color accent, Action open)
        {
            var c = new StatCard(glyph, title, accent) { Clickable = true, Cursor = Cursors.Hand };
            c.Set("—", L.T("Nog niet gecontroleerd"));
            c.Click += (s, e) => { if (!busy) open(); };
            return c;
        }

        private void OpenTool(string name)
        {
            var sub = toolTabs.TabPages.Cast<TabPage>().FirstOrDefault(t => t.Text == name);
            tabs.SelectedTab = tabTools;
            if (sub != null) toolTabs.SelectedTab = sub;
        }

        private void LayoutHero()
        {
            int x = hero.TextLeft;
            btnHealth.Location = new Point(x, 160);
            btnHomeClean.Location = new Point(btnHealth.Right + 10, 160);
        }

        /// <summary>Verdeelt de kaarten gelijkmatig over de beschikbare breedte.</summary>
        private void LayoutCards()
        {
            int avail = homeBody.ClientSize.Width - homeBody.Padding.Horizontal - SystemInformation.VerticalScrollBarWidth;
            if (avail < 200) return;
            int per = Math.Max(1, Math.Min(4, avail / 250));
            int w = avail / per;
            homeBody.SuspendLayout();
            foreach (var flow in new[] { cardsFlow, drivesFlow })
            {
                flow.MaximumSize = new Size(avail, 0);
                foreach (Control c in flow.Controls) c.Width = w;
            }
            lblHealthHint.MaximumSize = new Size(avail - 20, 0);
            homeBody.ResumeLayout();
        }

        private async Task LoadSystemSummary()
        {
            string s = await Task.Run(() => SystemInfo.Summary());
            if (IsDisposed) return;
            hero.Chips = s.Split('\n').Select(x => x.Trim()).Where(x => x.Length > 0).ToArray();
            hero.Invalidate();
        }

        private void SetHeroStatus(string text)
        {
            hero.Status = text;
            hero.Invalidate(new Rectangle(0, 210, hero.Width, 30));
        }

        /// <summary>Een kaart per vaste schijf, met een balk voor het gebruikte deel.</summary>
        private void FillHomeDrives()
        {
            drivesFlow.SuspendLayout();
            foreach (Control c in drivesFlow.Controls.Cast<Control>().ToList()) c.Dispose();
            foreach (var d in DriveInfo.GetDrives())
            {
                try
                {
                    if (!d.IsReady || d.DriveType != DriveType.Fixed) continue;
                    double tot = d.TotalSize;
                    if (tot <= 0) tot = 1;
                    int pct = (int)Math.Round(100.0 * d.AvailableFreeSpace / tot);
                    string name = L.F("Station {0}", d.Name.TrimEnd('\\'));
                    if (!string.IsNullOrWhiteSpace(d.VolumeLabel)) name += "  ·  " + d.VolumeLabel;
                    var card = new StatCard(GlyphDrive, name, Theme.Pink);
                    bool low = pct < 10;
                    card.Set(Util.FormatSize(d.AvailableFreeSpace),
                        low ? L.F("Weinig ruimte! Vrij van {1} ({0}%)", pct, Util.FormatSize(d.TotalSize))
                            : L.F("vrij van {1} ({0}%)", pct, Util.FormatSize(d.TotalSize)),
                        low ? CardState.Warn : CardState.Good, (float)(1 - d.AvailableFreeSpace / tot));
                    drivesFlow.Controls.Add(card);
                }
                catch { }
            }
            drivesFlow.ResumeLayout();
            LayoutCards();
        }

        private async Task HealthCheck()
        {
            btnHealth.Enabled = btnHomeClean.Enabled = false;
            SetHeroStatus(L.T("Controle bezig..."));
            foreach (var c in new[] { cardJunk, cardStartup, cardUpdates, cardRestore }) c.Set("…", L.T("Controle bezig..."));
            try
            {
                SetStatus(L.T("Rommel meten..."));
                long junk = await CleanRun(true, true);
                cardJunk.Set(Util.FormatSize(junk), L.T("in de geselecteerde onderdelen"), junk > 0 ? CardState.Warn : CardState.Good);

                SetStatus(L.T("Opstartprogramma's tellen..."));
                var st = await Task.Run(() => StartupManager.GetEntries());
                int on = st.Count(x => x.Enabled && x.Kind != StartupKind.Task);
                int tasks = st.Count(x => x.Kind == StartupKind.Task && x.Enabled);
                cardStartup.Set(L.F("{0} ingeschakeld", on), L.F("plus {0} geplande taken van derden", tasks), on > 10 ? CardState.Warn : CardState.Good);

                FillHomeDrives();

                var rp = await Task.Run(() => RestorePoints.List());
                if (rp.Count > 0)
                {
                    var last = rp.Max(r => r.Time);
                    int days = (int)(DateTime.Now - last).TotalDays;
                    cardRestore.Set(last.ToString("dd-MM-yyyy"),
                        days == 0 ? L.F("vandaag om {0}", last.ToString("HH:mm")) : L.F("{0} dagen geleden", days),
                        days > 30 ? CardState.Warn : CardState.Good);
                }
                else cardRestore.Set(L.T("Geen"), L.T("geen herstelpunt gevonden"), CardState.Warn);

                SetStatus(L.T("Software-updates zoeken (winget)..."));
                var u = await Task.Run(() => Winget.GetUpgrades());
                if (u == null) cardUpdates.Set("—", L.T("winget niet beschikbaar"));
                else
                {
                    cardUpdates.Set(L.F("{0} beschikbaar", u.Count), u.Count == 0 ? L.T("alles is bijgewerkt") : L.T("klik om bij te werken"),
                        u.Count > 0 ? CardState.Warn : CardState.Good);
                    FillUpdates(u);
                }

                btnHomeClean.Enabled = junk > 0;
                SetHeroStatus(L.F("Laatst gecontroleerd om {0}", DateTime.Now.ToString("HH:mm")));
                SetStatus(L.T("Snelle controle voltooid"));
            }
            catch
            {
                SetHeroStatus(L.T("Nog niet gecontroleerd"));
                throw;
            }
            finally
            {
                btnHealth.Enabled = true;
            }
        }
    }
}
