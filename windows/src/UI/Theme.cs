using System;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    /// <summary>Kleuren, lettertypen en kant-en-klare besturingselementen in de huisstijl van het logo.</summary>
    internal static class Theme
    {
        public static readonly Font FontUI = new Font("Segoe UI", 9f);
        public static readonly Font FontMid = new Font("Segoe UI", 11f);
        public static readonly Font FontTitle = new Font("Segoe Script", 26f, FontStyle.Bold);

        // Kleuren uit het logo
        public static readonly Color Pink = Color.FromArgb(227, 22, 111);
        public static readonly Color PinkDark = Color.FromArgb(156, 15, 79);
        public static readonly Color PinkLight = Color.FromArgb(253, 236, 244);
        public static readonly Color PinkSoft = Color.FromArgb(248, 200, 222);

        public static Button Button(string text, int width = 150)
        {
            var b = new Button
            {
                Text = text, Width = width, Height = 30, FlatStyle = FlatStyle.Flat,
                BackColor = Pink, ForeColor = Color.White, Cursor = Cursors.Hand,
            };
            b.FlatAppearance.BorderSize = 0;
            b.FlatAppearance.MouseOverBackColor = PinkDark;
            b.FlatAppearance.MouseDownBackColor = PinkDark;
            return b;
        }

        public static Label Label(string text, bool auto = true)
            => new Label { Text = text, AutoSize = auto, Margin = new Padding(3, 8, 3, 0) };

        public static ListView ListView(string[] columns, int[] widths, bool check = false)
        {
            var lv = new ListView
            {
                View = View.Details, FullRowSelect = true, CheckBoxes = check, Dock = DockStyle.Fill, HideSelection = false,
            };
            for (int i = 0; i < columns.Length; i++) lv.Columns.Add(columns[i], widths[i]);
            return lv;
        }

        public static ListViewItem Item(object tag, params string[] cols)
        {
            var li = new ListViewItem(cols.Length > 0 ? cols[0] ?? "" : "");
            for (int i = 1; i < cols.Length; i++) li.SubItems.Add(cols[i] ?? "");
            li.Tag = tag;
            return li;
        }

        public static FlowLayoutPanel Bar(DockStyle dock = DockStyle.Top)
            => new FlowLayoutPanel { Dock = dock, Height = 40, Padding = new Padding(2, 4, 2, 0), WrapContents = false };

        public static TabPage Tab(string text)
            => new TabPage(text) { Padding = new Padding(6), UseVisualStyleBackColor = false, BackColor = PinkLight };

        public static CheckBox Check(string text, bool on)
            => new CheckBox { Text = text, Checked = on, AutoSize = true, Margin = new Padding(6, 8, 3, 0) };

        public static TextBox TextBox(int width, string text = "")
            => new TextBox { Width = width, Text = text, Margin = new Padding(3, 6, 3, 0) };

        public static SplitContainer Split(int distance)
        {
            // Eerst een ruime maat, anders weigert SplitterDistance waarden groter dan de standaardbreedte
            var s = new SplitContainer { Size = new Size(1100, 600), Dock = DockStyle.Fill, FixedPanel = FixedPanel.Panel1 };
            s.SplitterDistance = distance;
            return s;
        }

        public static void Add(Control parent, params Control[] ctls)
        {
            foreach (var c in ctls) parent.Controls.Add(c);
        }

        public static Stream Resource(string name) => Assembly.GetExecutingAssembly().GetManifestResourceStream(name);

        public static Icon AppIcon()
        {
            try { using (var s = Resource("SuckingSimone.ico")) return new Icon(s); } catch { return null; }
        }

        public static Image Logo()
        {
            try
            {
                using (var s = Resource("SuckingSimone.png"))
                {
                    var ms = new MemoryStream();
                    s.CopyTo(ms);
                    ms.Position = 0;
                    return Image.FromStream(ms);
                }
            }
            catch { return null; }
        }
    }

    internal static class Dialogs
    {
        private static IWin32Window Owner => Form.ActiveForm;

        public static void Info(string text)
            => MessageBox.Show(Owner, text, App.Name, MessageBoxButtons.OK, MessageBoxIcon.Information);

        public static void Warn(string text)
            => MessageBox.Show(Owner, text, App.Name, MessageBoxButtons.OK, MessageBoxIcon.Warning);

        public static bool Confirm(string text)
            => MessageBox.Show(Owner, text, App.Name, MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes;

        public static DialogResult Show(string text, MessageBoxButtons buttons, MessageBoxIcon icon)
            => MessageBox.Show(Owner, text, App.Name, buttons, icon);

        public static string Input(string prompt, string def = "")
            => Microsoft.VisualBasic.Interaction.InputBox(prompt, App.Name, def);
    }
}
