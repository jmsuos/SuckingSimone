#if DEBUG
using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    // Alleen in de Debug-build: opent elk tabblad en slaat een schermafbeelding op (SuckingSimone.exe --tour <map>).
    internal sealed partial class MainForm
    {
        public string TourDir;

        [DllImport("user32.dll")]
        private static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);

        private async Task RunTour()
        {
            Directory.CreateDirectory(TourDir);
            await Task.Delay(1500);
            foreach (TabPage main in tabs.TabPages)
            {
                tabs.SelectedTab = main;
                if (main == tabTools)
                {
                    foreach (TabPage sub in toolTabs.TabPages)
                    {
                        toolTabs.SelectedTab = sub;
                        await SaveTabShot(sub.Text);
                    }
                }
                else await SaveTabShot(main.Text);
            }
            Close();
        }

        private async Task SaveTabShot(string name)
        {
            await Task.Delay(800);
            for (int i = 0; i < 120 && busy; i++) await Task.Delay(500);
            await Task.Delay(500);
            using (var bmp = new Bitmap(Width, Height))
            {
                using (var g = Graphics.FromImage(bmp))
                {
                    IntPtr hdc = g.GetHdc();
                    PrintWindow(Handle, hdc, 2);   // 2 = PW_RENDERFULLCONTENT: alleen dit venster, ongeacht wat erboven ligt
                    g.ReleaseHdc(hdc);
                }
                bmp.Save(Path.Combine(TourDir, Regex.Replace(name, "[^A-Za-z-]", "") + ".png"), ImageFormat.Png);
            }
        }
    }
}
#endif
