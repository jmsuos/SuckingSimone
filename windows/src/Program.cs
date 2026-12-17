using System;
using System.Diagnostics;
using System.Security.Principal;
using System.Windows.Forms;
using SuckingSimone.UI;

namespace SuckingSimone
{
    internal static class Program
    {
        [STAThread]
        private static int Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

#if DEBUG
            // Alleen in de Debug-build: taal geforceerd via SS_LANG (nl/en), zonder de instellingen te wijzigen
            string forced = Environment.GetEnvironmentVariable("SS_LANG");
            void ForceLang() { if (!string.IsNullOrEmpty(forced)) L.Init(forced); }

            // Alleen in de Debug-build: alle lees-functies doorlopen zonder iets te wijzigen.
            if (args.Length >= 2 && args[0] == "--selftest")
            {
                App.Init();
                ForceLang();
                return SelfTest.Run(args[1]);
            }
            if (args.Length >= 2 && args[0] == "--tour")
            {
                App.Init();
                ForceLang();
                Application.Run(new MainForm { TourDir = args[1] });
                return 0;
            }
            if (args.Length >= 3 && args[0] == "--disktest")
            {
                App.Init();
                ForceLang();
                var form = new MainForm();
                form.Shown += async (s, e) => await form.RunDiskTest(args[1], args[2]);
                Application.Run(form);
                return 0;
            }
#else
            // Het manifest vraagt al om beheerdersrechten. Dit vangt alleen een vreemde start af.
            if (!IsAdmin())
            {
                try
                {
                    Process.Start(new ProcessStartInfo(Application.ExecutablePath) { UseShellExecute = true, Verb = "runas" });
                }
                catch
                {
                    L.Init(Settings.Load(System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"SuckingSimone\instellingen.json")).Lang);
                    MessageBox.Show(L.T("Sucking Simone heeft beheerdersrechten nodig om systeembestanden en het register op te schonen."),
                        App.Name, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
                return 1;
            }
#endif

            App.Init();
            Application.Run(new MainForm());
            return 0;
        }

        internal static bool IsAdmin()
        {
            using (var id = WindowsIdentity.GetCurrent())
                return new WindowsPrincipal(id).IsInRole(WindowsBuiltInRole.Administrator);
        }
    }
}
