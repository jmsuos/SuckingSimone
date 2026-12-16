using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    // Extra: Programma's verwijderen, Software-updates, Stuurprogramma's, Opstarten, Contextmenu, Browser-extensies
    internal sealed partial class MainForm
    {
        // ==================================================================
        //  Programma's verwijderen
        // ==================================================================
        private ListView lvProg;
        private TextBox txtProgSearch;
        private CheckBox chkStore;
        private List<InstalledProgram> progList = new List<InstalledProgram>();

        private TabPage BuildProgramsTab()
        {
            var tab = Theme.Tab(L.T("Programma's verwijderen"));
            lvProg = Theme.ListView(new[] { L.T("Naam"), L.T("Uitgever"), L.T("Versie"), L.T("Grootte"), L.T("Geinstalleerd"), L.T("Soort") }, new[] { 330, 200, 110, 90, 100, 90 });
            var bar = Theme.Bar();
            txtProgSearch = Theme.TextBox(220);
            chkStore = new CheckBox { Text = L.T("Store-apps tonen"), AutoSize = true, Margin = new Padding(8, 8, 3, 0) };
            var btnUn = Theme.Button(L.T("Verwijderen"), 110);
            var btnMod = Theme.Button(L.T("Wijzigen/Repareren"), 140);
            var btnEntry = Theme.Button(L.T("Vermelding wissen"), 130);
            var btnFolder = Theme.Button(L.T("Map openen"), 100);
            var btnRefresh = Theme.Button(L.T("Vernieuwen"), 100);
            Theme.Add(bar, Theme.Label(L.T("Zoeken:")), txtProgSearch, chkStore, btnUn, btnMod, btnEntry, btnFolder, btnRefresh);
            Theme.Add(tab, lvProg, bar);
            lvProg.BringToFront();
            lazyLoaders[tab] = UpdatePrograms;

            txtProgSearch.TextChanged += (s, e) => ShowPrograms();
            chkStore.CheckedChanged += async (s, e) => await RunBusy(UpdatePrograms);
            btnRefresh.Click += async (s, e) => await RunBusy(UpdatePrograms);
            lvProg.DoubleClick += (s, e) => btnUn.PerformClick();
            btnUn.Click += async (s, e) => await RunBusy(UninstallSelected);
            btnMod.Click += (s, e) =>
            {
                if (!(SelectedTags<InstalledProgram>(lvProg).FirstOrDefault() is InstalledProgram p)) return;
                string cmd = Programs.ModifyCommand(p);
                if (cmd == null) { Dialogs.Info(L.T("Dit programma biedt geen wijzig- of reparatieoptie.")); return; }
                Util.Launch("cmd.exe", "/c \"" + cmd + "\"");
            };
            btnEntry.Click += async (s, e) => await RunBusy(async () =>
            {
                if (!(SelectedTags<InstalledProgram>(lvProg).FirstOrDefault() is InstalledProgram p)) return;
                if (p.Key == null) { Dialogs.Info(L.T("Alleen beschikbaar voor bureaubladprogramma's.")); return; }
                if (!Dialogs.Confirm(L.F("Alleen de vermelding van '{0}' uit de lijst wissen?\nHet programma zelf wordt niet verwijderd. Er wordt een back-up gemaakt.", p.Name))) return;
                string bk = await Task.Run(() => Reg.Backup(new[] { p.Key }));
                Reg.DeleteKeyTree(p.Key);
                App.Log(L.F("Programmavermelding gewist: {0} (back-up {1})", p.Name, bk));
                await UpdatePrograms();
            });
            btnFolder.Click += (s, e) =>
            {
                if (!(SelectedTags<InstalledProgram>(lvProg).FirstOrDefault() is InstalledProgram p)) return;
                if (!string.IsNullOrEmpty(p.Location) && Util.PathExists(p.Location)) Util.OpenInExplorer(p.Location);
                else Dialogs.Info(L.T("Installatiemap onbekend."));
            };
            return tab;
        }

        private void ShowPrograms()
        {
            string f = txtProgSearch.Text.Trim();
            lvProg.BeginUpdate();
            lvProg.Items.Clear();
            foreach (var p in progList)
            {
                if (f.Length > 0 && p.Name.IndexOf(f, StringComparison.CurrentCultureIgnoreCase) < 0
                                 && (p.Publisher ?? "").IndexOf(f, StringComparison.CurrentCultureIgnoreCase) < 0) continue;
                lvProg.Items.Add(Theme.Item(p, p.Name, p.Publisher, p.Version, Util.FormatSize(p.Size), p.Date, L.T(p.Type)));
            }
            lvProg.EndUpdate();
            SetStatus(L.F("{0} programma's", lvProg.Items.Count));
        }

        private async Task UpdatePrograms()
        {
            SetStatus(L.T("Programma's ophalen..."));
            bool store = chkStore.Checked;
            progList = await Task.Run(() => Programs.Get(store));
            ShowPrograms();
        }

        private async Task UninstallSelected()
        {
            if (!(SelectedTags<InstalledProgram>(lvProg).FirstOrDefault() is InstalledProgram p)) return;
            if (!Dialogs.Confirm(L.F("Wil je '{0}' verwijderen?", p.Name))) return;
            try
            {
                SetStatus(L.F("Bezig met verwijderen van {0}...", p.Name));
                if (p.Store)
                {
                    await Task.Run(() => Programs.RemoveStoreApp(p));
                }
                else
                {
                    if (string.IsNullOrEmpty(p.Uninstall))
                    {
                        Dialogs.Warn(L.T("Dit programma heeft geen verwijderopdracht. Gebruik eventueel \"Vermelding wissen\"."));
                        return;
                    }
                    using (var proc = Programs.StartUninstall(p)) await Util.WaitForExitAsync(proc);
                }
                App.Log(L.F("Programma verwijderd: {0}", p.Name));
            }
            catch (Exception ex) { Dialogs.Warn(L.F("Verwijderen mislukt: {0}", ex.Message)); }
            await UpdatePrograms();
        }

        // ==================================================================
        //  Software-updates (winget)
        // ==================================================================
        private ListView lvUpd;

        private TabPage BuildUpdatesTab()
        {
            var tab = Theme.Tab(L.T("Software-updates"));
            lvUpd = Theme.ListView(new[] { L.T("Naam"), "Id", L.T("Huidige versie"), L.T("Nieuwe versie"), L.T("Bron") }, new[] { 300, 260, 130, 130, 80 }, true);
            var bar = Theme.Bar();
            var btnCheck = Theme.Button(L.T("Controleren op updates"), 170);
            var btnSel = Theme.Button(L.T("Geselecteerde bijwerken"), 170);
            var btnAll = Theme.Button(L.T("Alles bijwerken"), 130);
            Theme.Add(bar, btnCheck, btnSel, btnAll, Theme.Label(L.T("Werkt via winget (ingebouwd in Windows 10/11).")));
            Theme.Add(tab, lvUpd, bar);
            lvUpd.BringToFront();

            btnCheck.Click += async (s, e) => await RunBusy(async () => await UpdateUpdateList());
            btnSel.Click += async (s, e) => await RunBusy(async () =>
            {
                var sel = SelectedTags<WingetUpgrade>(lvUpd, true);
                if (sel.Count == 0) { Dialogs.Info(L.T("Vink eerst een of meer programma's aan.")); return; }
                if (Winget.Path() == null) { Dialogs.Warn(L.T("winget is niet gevonden.")); return; }
                SetStatus(L.T("Updates worden geinstalleerd (zie het aparte venster)..."));
                using (var p = Winget.StartUpgrade(sel.Select(x => x.Id))) await Util.WaitForExitAsync(p);
                App.Log(L.F("Software bijgewerkt: {0}", string.Join(", ", sel.Select(x => x.Id))));
                await UpdateUpdateList();
            });
            btnAll.Click += async (s, e) => await RunBusy(async () =>
            {
                if (Winget.Path() == null) { Dialogs.Warn(L.T("winget is niet gevonden.")); return; }
                if (!Dialogs.Confirm(L.T("Alle beschikbare updates installeren?"))) return;
                SetStatus(L.T("Alle updates worden geinstalleerd (zie het aparte venster)..."));
                using (var p = Winget.StartUpgradeAll()) await Util.WaitForExitAsync(p);
                App.Log(L.T("Alle software bijgewerkt via winget"));
                await UpdateUpdateList();
            });
            return tab;
        }

        private void FillUpdates(List<WingetUpgrade> list)
        {
            lvUpd.BeginUpdate();
            lvUpd.Items.Clear();
            foreach (var x in list)
            {
                var li = Theme.Item(x, x.Name, x.Id, x.Version, x.Available, x.Source);
                li.Checked = true;
                lvUpd.Items.Add(li);
            }
            lvUpd.EndUpdate();
        }

        private async Task<int> UpdateUpdateList()
        {
            SetStatus(L.T("Zoeken naar software-updates (winget)..."));
            lvUpd.Items.Clear();
            var u = await Task.Run(() => Winget.GetUpgrades());
            if (u == null)
            {
                SetStatus(L.T("winget niet gevonden"));
                Dialogs.Warn(L.T("winget is niet gevonden.\nInstalleer 'App Installer' (App-installatieprogramma) via de Microsoft Store."));
                return -1;
            }
            FillUpdates(u);
            SetStatus(L.F("{0} updates beschikbaar", u.Count));
            return u.Count;
        }

        // ==================================================================
        //  Stuurprogramma's
        // ==================================================================
        private TabPage BuildDriversTab()
        {
            var tab = Theme.Tab(L.T("Stuurprogramma's"));
            var lv = Theme.ListView(new[] { L.T("Apparaat"), L.T("Fabrikant"), L.T("Versie"), L.T("Datum"), L.T("Klasse") }, new[] { 340, 200, 140, 100, 130 });
            var bar = Theme.Bar();
            var btnLoad = Theme.Button(L.T("Lijst laden"), 100);
            var btnWU = Theme.Button(L.T("Driver-updates zoeken (Windows Update)"), 260);
            var btnBackup = Theme.Button(L.T("Back-up van stuurprogramma's..."), 210);
            var btnMgr = Theme.Button(L.T("Apparaatbeheer"), 120);
            Theme.Add(bar, btnLoad, btnWU, btnBackup, btnMgr);
            Theme.Add(tab, lv, bar);
            lv.BringToFront();

            btnLoad.Click += async (s, e) => await RunBusy(async () =>
            {
                SetStatus(L.T("Stuurprogramma's ophalen..."));
                List<DriverInfo> list;
                try { list = await Task.Run(() => SystemInfo.Drivers()); }
                catch { list = new List<DriverInfo>(); }
                lv.BeginUpdate();
                lv.Items.Clear();
                foreach (var d in list) lv.Items.Add(Theme.Item(d, d.Device, d.Manufacturer, d.Version, d.Date, d.Class));
                lv.EndUpdate();
                SetStatus(L.F("{0} stuurprogramma's", lv.Items.Count));
            });
            btnWU.Click += (s, e) => Util.Launch("ms-settings:windowsupdate-optionalupdates");
            btnMgr.Click += (s, e) => Util.Launch("devmgmt.msc");
            btnBackup.Click += async (s, e) => await RunBusy(async () =>
            {
                string dest;
                using (var dlg = new FolderBrowserDialog { Description = L.T("Kies een (lege) map voor de back-up van alle stuurprogramma's van derden") })
                {
                    if (dlg.ShowDialog(this) != DialogResult.OK) return;
                    dest = dlg.SelectedPath;
                }
                SetStatus(L.T("Stuurprogramma's exporteren (zie het aparte venster)..."));
                using (var p = Util.StartPowerShellWindow(
                    "Write-Host " + Util.PsQuote(L.T("Stuurprogramma's exporteren...")) + "; Export-WindowsDriver -Online -Destination " + Util.PsQuote(dest) +
                    " | Out-Null; Write-Host " + Util.PsQuote(L.T("Klaar.")) + "; Start-Sleep 4"))
                    await Util.WaitForExitAsync(p);
                SetStatus(L.T("Gereed"));
                Util.OpenInExplorer(dest);
            });
            return tab;
        }

        // ==================================================================
        //  Opstarten
        // ==================================================================
        private ListView lvStart;

        private TabPage BuildStartupTab()
        {
            var tab = Theme.Tab(L.T("Opstarten"));
            lvStart = Theme.ListView(new[] { "Status", L.T("Naam"), L.T("Locatie"), L.T("Opdracht") }, new[] { 90, 230, 220, 520 });
            var bar = Theme.Bar();
            var btnOn = Theme.Button(L.T("Inschakelen"), 100);
            var btnOff = Theme.Button(L.T("Uitschakelen"), 100);
            var btnDel = Theme.Button(L.T("Verwijderen"), 100);
            var btnLoc = Theme.Button(L.T("Locatie openen"), 120);
            var btnRef = Theme.Button(L.T("Vernieuwen"), 100);
            Theme.Add(bar, btnOn, btnOff, btnDel, btnLoc, btnRef);
            Theme.Add(tab, lvStart, bar);
            lvStart.BringToFront();
            lazyLoaders[tab] = UpdateStartup;

            btnOn.Click += async (s, e) => await RunBusy(() => SetStartupEnabled(true));
            btnOff.Click += async (s, e) => await RunBusy(() => SetStartupEnabled(false));
            btnRef.Click += async (s, e) => await RunBusy(UpdateStartup);
            btnDel.Click += async (s, e) => await RunBusy(async () =>
            {
                var sel = SelectedTags<StartupEntry>(lvStart);
                if (sel.Count == 0) return;
                if (!Dialogs.Confirm(L.F("{0} opstartitem(s) definitief verwijderen?\nTip: uitschakelen is omkeerbaar, verwijderen niet.", sel.Count))) return;
                foreach (var en in sel)
                {
                    try
                    {
                        StartupManager.Delete(en);
                        App.Log(L.F("Opstartitem verwijderd: {0}", en.Name));
                    }
                    catch (Exception ex) { Dialogs.Warn(L.F("Kon '{0}' niet verwijderen: {1}", en.Name, ex.Message)); }
                }
                await UpdateStartup();
            });
            btnLoc.Click += (s, e) =>
            {
                if (!(SelectedTags<StartupEntry>(lvStart).FirstOrDefault() is StartupEntry en)) return;
                switch (en.Kind)
                {
                    case StartupKind.Run: Util.OpenRegeditAt(en.Key); break;
                    case StartupKind.Folder: Util.OpenInExplorer(en.Path); break;
                    case StartupKind.Task: Util.Launch("taskschd.msc"); break;
                }
            };
            return tab;
        }

        private async Task UpdateStartup()
        {
            SetStatus(L.T("Opstartitems ophalen..."));
            var list = await Task.Run(() => StartupManager.GetEntries());
            lvStart.BeginUpdate();
            lvStart.Items.Clear();
            foreach (var en in list)
            {
                var li = Theme.Item(en, en.Enabled ? L.T("Aan") : L.T("Uit"), en.Name, en.Location, en.Command);
                if (!en.Enabled) li.ForeColor = Color.Gray;
                lvStart.Items.Add(li);
            }
            lvStart.EndUpdate();
            SetStatus(L.F("{0} opstartitems", list.Count));
        }

        private async Task SetStartupEnabled(bool on)
        {
            foreach (var en in SelectedTags<StartupEntry>(lvStart))
            {
                try
                {
                    StartupManager.SetEnabled(en, on);
                    App.Log(L.F("Opstartitem {0}: {1}", on ? L.T("ingeschakeld") : L.T("uitgeschakeld"), en.Name));
                }
                catch (Exception ex) { Dialogs.Warn(L.F("Kon '{0}' niet wijzigen: {1}", en.Name, ex.Message)); }
            }
            await UpdateStartup();
        }

        // ==================================================================
        //  Contextmenu
        // ==================================================================
        private ListView lvCtx;

        private TabPage BuildContextTab()
        {
            var tab = Theme.Tab(L.T("Contextmenu"));
            lvCtx = Theme.ListView(new[] { "Status", L.T("Naam"), L.T("Waar"), L.T("Omschrijving"), L.T("Bestand") }, new[] { 70, 220, 140, 230, 400 });
            var bar = Theme.Bar();
            var btnOn = Theme.Button(L.T("Inschakelen"), 100);
            var btnOff = Theme.Button(L.T("Uitschakelen"), 100);
            var btnRef = Theme.Button(L.T("Vernieuwen"), 100);
            Theme.Add(bar, btnOn, btnOff, btnRef, Theme.Label(L.T("Uitbreidingen in het klassieke rechtermuisknopmenu van Verkenner.")));
            Theme.Add(tab, lvCtx, bar);
            lvCtx.BringToFront();
            lazyLoaders[tab] = () => { UpdateContext(); return Task.CompletedTask; };

            btnOn.Click += (s, e) => SetContextEnabled(true);
            btnOff.Click += (s, e) => SetContextEnabled(false);
            btnRef.Click += (s, e) => UpdateContext();
            return tab;
        }

        private void UpdateContext()
        {
            lvCtx.BeginUpdate();
            lvCtx.Items.Clear();
            foreach (var en in ShellMenu.GetEntries())
            {
                var li = Theme.Item(en, en.Enabled ? L.T("Aan") : L.T("Uit"), en.Name, L.T(en.Where), en.Desc, en.File);
                if (!en.Enabled) li.ForeColor = Color.Gray;
                lvCtx.Items.Add(li);
            }
            lvCtx.EndUpdate();
        }

        private void SetContextEnabled(bool on)
        {
            foreach (var en in SelectedTags<ContextEntry>(lvCtx))
            {
                if (!en.Toggleable) { Dialogs.Info(L.F("'{0}' kan niet worden in- of uitgeschakeld.", en.Name)); continue; }
                try
                {
                    string v = ShellMenu.SetEnabled(en, on);
                    App.Log(L.F("Contextmenu {0}: {1}", en.Name, v));
                }
                catch (Exception ex) { Dialogs.Warn(L.F("Kon '{0}' niet wijzigen: {1}", en.Name, ex.Message)); }
            }
            UpdateContext();
        }

        // ==================================================================
        //  Browser-extensies
        // ==================================================================
        private ListView lvExt;

        private TabPage BuildExtensionsTab()
        {
            var tab = Theme.Tab(L.T("Browser-extensies"));
            lvExt = Theme.ListView(new[] { "Browser", L.T("Profiel"), L.T("Naam"), L.T("Versie"), "Id" }, new[] { 130, 120, 330, 90, 300 });
            var bar = Theme.Bar();
            var btnRef = Theme.Button(L.T("Vernieuwen"), 100);
            var btnDel = Theme.Button(L.T("Verwijderen"), 100);
            var btnDir = Theme.Button(L.T("Map openen"), 100);
            Theme.Add(bar, btnRef, btnDel, btnDir, Theme.Label(L.T("Sluit de browser voordat je extensies verwijdert.")));
            Theme.Add(tab, lvExt, bar);
            lvExt.BringToFront();
            lazyLoaders[tab] = UpdateExtensions;

            btnRef.Click += async (s, e) => await RunBusy(UpdateExtensions);
            btnDir.Click += (s, e) =>
            {
                if (SelectedTags<BrowserExtension>(lvExt).FirstOrDefault() is BrowserExtension x) Util.OpenInExplorer(x.Path);
            };
            btnDel.Click += async (s, e) => await RunBusy(async () =>
            {
                var sel = SelectedTags<BrowserExtension>(lvExt);
                if (sel.Count == 0) return;
                if (!Dialogs.Confirm(L.F("{0} extensie(s) verwijderen?", sel.Count))) return;
                sel = await ResolveRunningApps(sel, x => new[] { x.Proc });
                if (sel == null) return;
                foreach (var x in sel)
                {
                    try
                    {
                        await Task.Run(() => BrowserExtensions.Remove(x));
                        App.Log(L.F("Extensie verwijderd: {0} - {1}", x.Browser, x.Name));
                    }
                    catch (Exception ex) { Dialogs.Warn(L.F("Kon '{0}' niet verwijderen: {1}", x.Name, ex.Message)); }
                }
                await UpdateExtensions();
            });
            return tab;
        }

        private async Task UpdateExtensions()
        {
            var list = await Task.Run(() => BrowserExtensions.GetAll());
            lvExt.BeginUpdate();
            lvExt.Items.Clear();
            foreach (var x in list) lvExt.Items.Add(Theme.Item(x, x.Browser, x.Profile, x.Name, x.Version, x.Id));
            lvExt.EndUpdate();
            SetStatus(L.F("{0} extensies gevonden", lvExt.Items.Count));
        }
    }
}
