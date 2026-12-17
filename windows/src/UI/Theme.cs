using System;
using System.Collections;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    /// <summary>Kleuren, lettertypen en kant-en-klare besturingselementen in de huisstijl van het logo.</summary>
    internal static class Theme
    {
        public static readonly Font FontUI = new Font("Segoe UI", 9f);
        public static readonly Font FontMid = new Font("Segoe UI", 11f);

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
            lv.ColumnClick += (s, e) => ListSorter.OnColumnClick(lv, e.Column);
            return lv;
        }

        /// <summary>Kleine iconen voor de schijfanalyse: 0 = map, 1 = bestand.</summary>
        public static ImageList DiskIcons()
        {
            var il = new ImageList { ImageSize = new Size(16, 16), ColorDepth = ColorDepth.Depth32Bit };
            var folder = new Bitmap(16, 16);
            using (var g = Graphics.FromImage(folder))
            using (var dark = new SolidBrush(PinkDark))
            using (var fill = new SolidBrush(Pink))
            {
                g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
                g.FillRectangle(dark, 1, 3, 6, 3);
                g.FillRectangle(fill, 1, 5, 14, 9);
            }
            var file = new Bitmap(16, 16);
            using (var g = Graphics.FromImage(file))
            using (var pen = new Pen(Color.Gray))
            {
                g.FillPolygon(Brushes.White, new[] { new Point(3, 1), new Point(10, 1), new Point(13, 4), new Point(13, 14), new Point(3, 14) });
                g.DrawPolygon(pen, new[] { new Point(3, 1), new Point(10, 1), new Point(13, 4), new Point(13, 14), new Point(3, 14) });
                g.DrawLine(pen, 10, 1, 10, 4);
                g.DrawLine(pen, 10, 4, 13, 4);
            }
            il.Images.Add(folder);
            il.Images.Add(file);
            return il;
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

    /// <summary>
    /// Sorteert een ListView op de aangeklikte kolom. Herkent groottes ("1,2 GB"), datums ("dd-MM-yyyy [HH:mm]")
    /// en getallen; de rest gaat op natuurlijke volgorde. Nog eens klikken draait de volgorde om.
    /// </summary>
    internal sealed class ListSorter : IComparer
    {
        public int Column { get; }
        public bool Descending { get; }

        private ListSorter(int column, bool descending) { Column = column; Descending = descending; }

        public static void OnColumnClick(ListView lv, int column)
        {
            var old = lv.ListViewItemSorter as ListSorter;
            bool desc = old != null && old.Column == column && !old.Descending;
            lv.ListViewItemSorter = new ListSorter(column, desc);   // sorteert meteen, en ook bij later toevoegen
            SetArrow(lv, column, desc);
        }

        public int Compare(object x, object y)
        {
            var a = (ListViewItem)x;
            var b = (ListViewItem)y;
            int r = CompareCell(a, b, Column);
            if (r == 0 && Column != 0) r = CompareCell(a, b, 0);
            return Descending ? -r : r;
        }

        private static int CompareCell(ListViewItem a, ListViewItem b, int col)
        {
            // Een sorteerwaarde in SubItem.Tag (bijv. exacte bytes of een percentage) gaat voor de getoonde tekst
            object ta = col < a.SubItems.Count ? a.SubItems[col].Tag : null;
            object tb = col < b.SubItems.Count ? b.SubItems[col].Tag : null;
            if (ta is IComparable ca && tb != null && ta.GetType() == tb.GetType()) return ca.CompareTo(tb);
            return CompareText(Cell(a, col), Cell(b, col));
        }

        private static string Cell(ListViewItem li, int col)
            => col < li.SubItems.Count ? li.SubItems[col].Text ?? "" : "";

        private static int CompareText(string a, string b)
        {
            bool ea = IsEmpty(a), eb = IsEmpty(b);
            if (ea || eb) return ea == eb ? 0 : (ea ? 1 : -1);   // lege cellen achteraan
            if (TryValue(a, out double va, out int ka) && TryValue(b, out double vb, out int kb) && ka == kb)
                return va.CompareTo(vb);
            return NativeMethods.StrCmpLogicalW(a, b);
        }

        private static bool IsEmpty(string s) => string.IsNullOrWhiteSpace(s) || s.Trim() == "-";

        private static readonly Regex SizeRx = new Regex(@"^(\d[\d.,   ]*)\s*(B|KB|MB|GB|TB)$", RegexOptions.IgnoreCase);
        private static readonly Regex DateRx = new Regex(@"^(\d{1,2})-(\d{1,2})-(\d{4})(?:\s+(\d{1,2}):(\d{2}))?$");

        /// <summary>Zet tekst om naar een vergelijkbare waarde; kind: 1 = grootte/getal, 2 = datum.</summary>
        private static bool TryValue(string s, out double value, out int kind)
        {
            s = s.Trim().TrimEnd('%').Trim();
            var c = CultureInfo.CurrentCulture;
            kind = 1;

            var m = SizeRx.Match(s);
            if (m.Success && double.TryParse(m.Groups[1].Value, NumberStyles.Number, c, out value))
            {
                switch (m.Groups[2].Value.ToUpperInvariant())
                {
                    case "KB": value *= 1024d; break;
                    case "MB": value *= 1024d * 1024; break;
                    case "GB": value *= 1024d * 1024 * 1024; break;
                    case "TB": value *= 1024d * 1024 * 1024 * 1024; break;
                }
                return true;
            }

            m = DateRx.Match(s);
            if (m.Success)
            {
                kind = 2;
                try
                {
                    int h = m.Groups[4].Success ? int.Parse(m.Groups[4].Value) : 0;
                    int min = m.Groups[5].Success ? int.Parse(m.Groups[5].Value) : 0;
                    value = new DateTime(int.Parse(m.Groups[3].Value), int.Parse(m.Groups[2].Value), int.Parse(m.Groups[1].Value), h, min, 0).Ticks;
                    return true;
                }
                catch (ArgumentOutOfRangeException) { }
            }

            // Alleen hele getallen, eventueel met correcte duizendtallen ("1.234"): zo blijven versies als "1.2.3" tekst
            kind = 1;
            value = 0;
            string g = Regex.Escape(c.NumberFormat.NumberGroupSeparator);
            if (!Regex.IsMatch(s, $@"^-?(\d+|\d{{1,3}}({g}\d{{3}})+)$")) return false;
            return double.TryParse(s, NumberStyles.Number, c, out value);
        }

        private static void SetArrow(ListView lv, int column, bool desc)
        {
            if (!lv.IsHandleCreated) return;
            IntPtr header = NativeMethods.SendMessage(lv.Handle, NativeMethods.LVM_GETHEADER, IntPtr.Zero, IntPtr.Zero);
            if (header == IntPtr.Zero) return;
            for (int i = 0; i < lv.Columns.Count; i++)
            {
                var item = new NativeMethods.HDITEM { mask = NativeMethods.HDI_FORMAT };
                NativeMethods.SendMessage(header, NativeMethods.HDM_GETITEMW, (IntPtr)i, ref item);
                item.fmt &= ~(NativeMethods.HDF_SORTUP | NativeMethods.HDF_SORTDOWN);
                if (i == column) item.fmt |= desc ? NativeMethods.HDF_SORTDOWN : NativeMethods.HDF_SORTUP;
                NativeMethods.SendMessage(header, NativeMethods.HDM_SETITEMW, (IntPtr)i, ref item);
            }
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
