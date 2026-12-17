using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Windows.Forms;

namespace SuckingSimone.UI
{
    /// <summary>Tekenhulpjes voor de zelfgetekende besturingselementen op het overzicht.</summary>
    internal static class Draw
    {
        public static readonly Color Ink = Color.FromArgb(52, 20, 38);
        public static readonly Color Muted = Color.FromArgb(128, 98, 114);
        public static readonly Color Good = Color.FromArgb(28, 158, 112);
        public static readonly Color Warn = Color.FromArgb(232, 120, 20);
        public static readonly Color Grape = Color.FromArgb(124, 58, 237);
        public static readonly Color Sky = Color.FromArgb(14, 140, 220);

        private static string iconFamily;

        /// <summary>Windows 11 heeft Segoe Fluent Icons, Windows 10 Segoe MDL2 Assets; de tekencodes zijn gelijk.</summary>
        public static Font IconFont(float size)
        {
            if (iconFamily == null)
            {
                iconFamily = "Segoe MDL2 Assets";
                using (var f = new Font("Segoe Fluent Icons", 10f))
                    if (f.Name == "Segoe Fluent Icons") iconFamily = f.Name;
            }
            return new Font(iconFamily, size);
        }

        public static GraphicsPath Round(RectangleF r, float radius)
        {
            var p = new GraphicsPath();
            float d = Math.Min(radius * 2, Math.Min(r.Width, r.Height));
            if (d <= 0) { p.AddRectangle(r); return p; }
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }

        public static void Smooth(Graphics g)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        }

        /// <summary>Zachte schaduw onder een afgeronde rechthoek.</summary>
        public static void Shadow(Graphics g, RectangleF r, float radius, int strength, float dy)
        {
            for (int i = 0; i < 6; i++)
            {
                var rr = RectangleF.Inflate(r, i, i);
                rr.Offset(0, dy);
                using (var p = Round(rr, radius + i))
                using (var b = new SolidBrush(Color.FromArgb(strength, Theme.PinkDark)))
                    g.FillPath(b, p);
            }
        }

        /// <summary>Vierpuntige twinkelster, zoals in het logo.</summary>
        public static void Sparkle(Graphics g, PointF c, float size, Color color)
        {
            if (size < 0.5f) return;
            float w = size * 0.22f;
            var pts = new[]
            {
                new PointF(c.X, c.Y - size), new PointF(c.X + w, c.Y - w), new PointF(c.X + size, c.Y), new PointF(c.X + w, c.Y + w),
                new PointF(c.X, c.Y + size), new PointF(c.X - w, c.Y + w), new PointF(c.X - size, c.Y), new PointF(c.X - w, c.Y - w),
            };
            using (var b = new SolidBrush(color)) g.FillPolygon(b, pts);
        }

        public static Color Mix(Color a, Color b, float t)
            => Color.FromArgb((int)(a.R + (b.R - a.R) * t), (int)(a.G + (b.G - a.G) * t), (int)(a.B + (b.B - a.B) * t));
    }

    /// <summary>Basis voor zelfgetekende besturingselementen: dubbel gebufferd en met doorzichtige achtergrond.</summary>
    internal abstract class PaintedControl : Control
    {
        protected PaintedControl()
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
        }
    }

    /// <summary>De kop van het overzicht: verloop in de logokleuren, het logo, glimmende sterretjes en een golf onderaan.</summary>
    internal sealed class HeroPanel : PaintedControl
    {
        public const int Wave = 34;
        public int TextLeft => LogoBox.Right + 28;
        public Rectangle LogoBox => new Rectangle(28, 14, Height - Wave - 22, Height - Wave - 22);

        public string Title = "", Tagline = "", Status = "";
        public string[] Chips = new string[0];

        private readonly Image logo;
        private Bitmap logoCache;
        private readonly Timer timer = new Timer { Interval = 60 };
        private float phase;

        private static readonly PointF[] Stars =
        {
            new PointF(0.62f, 0.16f), new PointF(0.78f, 0.30f), new PointF(0.93f, 0.12f), new PointF(0.86f, 0.58f),
            new PointF(0.70f, 0.66f), new PointF(0.97f, 0.42f), new PointF(0.55f, 0.05f), new PointF(0.75f, 0.06f),
        };

        public HeroPanel(Image logo)
        {
            this.logo = logo;
            BackColor = Theme.PinkLight;
            timer.Tick += (s, e) =>
            {
                phase += 0.09f;
                foreach (var r in StarRects()) Invalidate(r);
            };
            VisibleChanged += (s, e) => timer.Enabled = Visible;
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) { timer.Dispose(); logoCache?.Dispose(); }
            base.Dispose(disposing);
        }

        private float StarSize(int i) => 5 + (i % 3) * 3.5f;

        private System.Collections.Generic.IEnumerable<Rectangle> StarRects()
        {
            for (int i = 0; i < Stars.Length; i++)
            {
                var c = StarCenter(i);
                int s = (int)Math.Ceiling(StarSize(i) * 1.4f) + 2;
                yield return new Rectangle((int)c.X - s, (int)c.Y - s, s * 2, s * 2);
            }
        }

        private PointF StarCenter(int i) => new PointF(Stars[i].X * Width, 10 + Stars[i].Y * (Height - Wave - 20));

        protected override void OnResize(EventArgs e)
        {
            logoCache?.Dispose();
            logoCache = null;
            base.OnResize(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Draw.Smooth(g);
            int h = Height - Wave;

            // Verloop met een golvende onderrand
            using (var path = new GraphicsPath())
            {
                path.AddLine(0, 0, Width, 0);
                path.AddLine(Width, 0, Width, h);
                path.AddBezier(Width, h, Width * 0.72f, h + Wave * 1.25f, Width * 0.38f, h - Wave * 0.6f, 0, h + Wave * 0.7f);
                path.CloseFigure();
                using (var b = new LinearGradientBrush(new Rectangle(0, 0, Math.Max(1, Width), Height), Color.Black, Color.Black, 12f))
                {
                    b.InterpolationColors = new ColorBlend
                    {
                        Colors = new[] { Color.FromArgb(118, 10, 66), Theme.PinkDark, Theme.Pink, Color.FromArgb(255, 112, 166) },
                        Positions = new[] { 0f, 0.25f, 0.65f, 1f },
                    };
                    g.FillPath(b, path);
                }

                // Zachte bellen (zuigkracht!) rechts in beeld
                g.SetClip(path);
                using (var bub = new SolidBrush(Color.FromArgb(22, Color.White)))
                {
                    g.FillEllipse(bub, Width - 260, -120, 380, 380);
                    g.FillEllipse(bub, Width - 430, 90, 180, 180);
                    g.FillEllipse(bub, Width * 0.45f, -60, 120, 120);
                }
                using (var ring = new Pen(Color.FromArgb(30, Color.White), 2f))
                    g.DrawEllipse(ring, Width - 340, -40, 300, 300);
                g.ResetClip();
            }

            // Logo met een witte gloed erachter
            var lb = LogoBox;
            using (var glowPath = new GraphicsPath())
            {
                var gr = RectangleF.Inflate(lb, 18, 18);
                glowPath.AddEllipse(gr);
                using (var pb = new PathGradientBrush(glowPath)
                {
                    CenterColor = Color.FromArgb(120, Color.White), SurroundColors = new[] { Color.FromArgb(0, Color.White) },
                })
                    g.FillPath(pb, glowPath);
            }
            if (logo != null && lb.Width > 0)
            {
                if (logoCache == null)
                {
                    logoCache = new Bitmap(lb.Width, lb.Height);
                    using (var lg = Graphics.FromImage(logoCache))
                    {
                        Draw.Smooth(lg);
                        float k = Math.Min((float)lb.Width / logo.Width, (float)lb.Height / logo.Height);
                        float w = logo.Width * k, hh = logo.Height * k;
                        lg.DrawImage(logo, (lb.Width - w) / 2, (lb.Height - hh) / 2, w, hh);
                    }
                }
                g.DrawImageUnscaled(logoCache, lb.X, lb.Y);
            }

            // Sterretjes die zacht twinkelen
            for (int i = 0; i < Stars.Length; i++)
            {
                float t = (float)(0.5 + 0.5 * Math.Sin(phase + i * 1.7));
                Draw.Sparkle(g, StarCenter(i), StarSize(i) * (0.55f + 0.85f * t), Color.FromArgb((int)(70 + 170 * t), Color.White));
            }

            // Tekst
            int x = TextLeft;
            using (var fTitle = new Font("Segoe UI", 30f, FontStyle.Bold))
            using (var fTag = new Font("Segoe UI Semilight", 13f))
            using (var shadow = new SolidBrush(Color.FromArgb(60, 60, 0, 30)))
            using (var white = new SolidBrush(Color.White))
            {
                g.DrawString(Title, fTitle, shadow, x + 2, 26 + 3);
                g.DrawString(Title, fTitle, white, x, 26);
                // Kleinere tekst via GDI (ClearType): GDI+ maakt die op dit verloop korrelig
                TextRenderer.DrawText(g, Tagline, fTag, new Point(x + 4, 84), Color.White, CrispText);
            }

            // Systeeminfo als pilletjes
            int cx = x + 4, cy = 122;
            using (var fChip = new Font("Segoe UI", 9f))
            using (var fill = new SolidBrush(Color.FromArgb(40, Color.White)))
            using (var edge = new Pen(Color.FromArgb(70, Color.White)))
            {
                foreach (var c in Chips)
                {
                    if (string.IsNullOrEmpty(c)) continue;
                    var sz = TextRenderer.MeasureText(g, c, fChip, Size.Empty, CrispText);
                    var r = new Rectangle(cx, cy, sz.Width + 20, 24);
                    if (r.Right > Width - 20) break;
                    using (var p = Draw.Round(r, 12)) { g.FillPath(fill, p); g.DrawPath(edge, p); }
                    TextRenderer.DrawText(g, c, fChip, r, Color.White, CrispText | TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
                    cx = r.Right + 8;
                }
            }

            if (!string.IsNullOrEmpty(Status))
            {
                using (var f = new Font("Segoe UI", 9f))
                    TextRenderer.DrawText(g, Status, f, new Point(x + 4, 216), Color.White, CrispText);
            }
        }

        private const TextFormatFlags CrispText = TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine;
    }

    /// <summary>Afgeronde knop. Primary: wit met roze tekst; anders een doorzichtige knop met witte rand.</summary>
    internal sealed class PillButton : PaintedControl
    {
        public bool Primary;
        public string Glyph;
        private bool hover, down;

        public PillButton(string text, string glyph, bool primary)
        {
            Text = text;
            Glyph = glyph;
            Primary = primary;
            BackColor = Color.Transparent;
            Cursor = Cursors.Hand;
            TabStop = true;
            Height = 46;
            using (var f = new Font("Segoe UI Semibold", 11f))
                Width = TextRenderer.MeasureText(text, f).Width + (glyph != null ? 76 : 48);
        }

        protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { hover = down = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }
        protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
        protected override void OnGotFocus(EventArgs e) { Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Invalidate(); base.OnLostFocus(e); }
        protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }

        protected override void OnKeyUp(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Space || e.KeyCode == Keys.Enter) OnClick(EventArgs.Empty);
            base.OnKeyUp(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Draw.Smooth(g);
            var r = new RectangleF(3, 2, Width - 6, Height - 8);
            if (down) r.Offset(0, 1);
            int a = Enabled ? 255 : 110;

            if (Primary)
            {
                if (Enabled && !down)
                    using (var p = Draw.Round(new RectangleF(r.X + 2, r.Y + 4, r.Width - 4, r.Height), r.Height / 2))
                    using (var b = new SolidBrush(Color.FromArgb(hover ? 70 : 45, 70, 0, 35)))
                        g.FillPath(b, p);
                using (var p = Draw.Round(r, r.Height / 2))
                using (var b = new SolidBrush(Color.FromArgb(a, hover && Enabled ? Color.FromArgb(255, 244, 249) : Color.White)))
                    g.FillPath(b, p);
            }
            else
            {
                using (var p = Draw.Round(r, r.Height / 2))
                {
                    using (var b = new SolidBrush(Color.FromArgb(hover && Enabled ? 60 : 25, Color.White))) g.FillPath(b, p);
                    using (var pen = new Pen(Color.FromArgb(Enabled ? 200 : 90, Color.White), 1.6f)) g.DrawPath(pen, p);
                }
            }

            Color fg = Primary ? Color.FromArgb(a, Theme.Pink) : Color.FromArgb(Enabled ? 255 : 130, Color.White);
            using (var f = new Font("Segoe UI Semibold", 11f))
            using (var fi = Draw.IconFont(13f))
            using (var b = new SolidBrush(fg))
            {
                var ts = g.MeasureString(Text, f);
                float total = ts.Width + (Glyph != null ? 26 : 0);
                float x = r.X + (r.Width - total) / 2;
                if (Glyph != null)
                {
                    var gs = g.MeasureString(Glyph, fi);
                    g.DrawString(Glyph, fi, b, x - 2, r.Y + (r.Height - gs.Height) / 2 + 1);
                    x += 26;
                }
                g.DrawString(Text, f, b, x, r.Y + (r.Height - ts.Height) / 2);
            }

            if (Focused && ShowFocusCues)
                using (var p = Draw.Round(RectangleF.Inflate(r, -3, -3), r.Height / 2 - 3))
                using (var pen = new Pen(Color.FromArgb(120, Primary ? Theme.Pink : Color.White)) { DashStyle = DashStyle.Dot })
                    g.DrawPath(pen, p);
        }
    }

    internal enum CardState { Neutral, Good, Warn }

    /// <summary>Witte kaart met icoon, titel, grote waarde, toelichting en eventueel een voortgangsbalk.</summary>
    internal sealed class StatCard : PaintedControl
    {
        public string Glyph, Title, Value = "—", Detail = "";
        public Color Accent = Theme.Pink;
        public CardState State;
        public float Progress = -1;   // 0..1, of -1 voor geen balk
        public bool Clickable;
        private bool hover;

        public StatCard(string glyph, string title, Color accent)
        {
            Glyph = glyph;
            Title = title;
            Accent = accent;
            BackColor = Theme.PinkLight;
            Size = new Size(260, 136);
            Margin = new Padding(0);
        }

        public void Set(string value, string detail, CardState state = CardState.Neutral, float progress = -1)
        {
            Value = value;
            Detail = detail;
            State = state;
            Progress = progress;
            Invalidate();
        }

        protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); base.OnMouseLeave(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Draw.Smooth(g);
            bool lift = hover && Clickable;
            var r = new RectangleF(10, lift ? 6 : 8, Width - 20, Height - 20);

            Draw.Shadow(g, r, 16, lift ? 9 : 6, lift ? 5 : 3);
            using (var p = Draw.Round(r, 16))
            {
                using (var b = new SolidBrush(Color.White)) g.FillPath(b, p);
                if (lift) using (var pen = new Pen(Color.FromArgb(90, Accent), 1.5f)) g.DrawPath(pen, p);
            }

            // Icoon in een getinte cirkel
            var ic = new RectangleF(r.X + 16, r.Y + 16, 42, 42);
            using (var b = new LinearGradientBrush(ic, Draw.Mix(Accent, Color.White, 0.80f), Draw.Mix(Accent, Color.White, 0.90f), 45f))
                g.FillEllipse(b, ic);
            using (var fi = Draw.IconFont(16f))
            using (var b = new SolidBrush(Accent))
            {
                var gs = g.MeasureString(Glyph, fi);
                g.DrawString(Glyph, fi, b, ic.X + (ic.Width - gs.Width) / 2 + 1, ic.Y + (ic.Height - gs.Height) / 2 + 1);
            }

            // Statusbolletje rechtsboven
            if (State != CardState.Neutral)
            {
                Color sc = State == CardState.Good ? Draw.Good : Draw.Warn;
                var dot = new RectangleF(r.Right - 26, r.Y + 18, 10, 10);
                using (var halo = new SolidBrush(Color.FromArgb(50, sc))) g.FillEllipse(halo, RectangleF.Inflate(dot, 4, 4));
                using (var b = new SolidBrush(sc)) g.FillEllipse(b, dot);
            }

            float tx = ic.Right + 14;
            float tw = r.Right - tx - 30;
            using (var fT = new Font("Segoe UI", 9.5f))
            using (var fV = new Font("Segoe UI Semibold", 19f))
            using (var fD = new Font("Segoe UI", 8.75f))
            using (var muted = new SolidBrush(Draw.Muted))
            using (var ink = new SolidBrush(State == CardState.Warn ? Draw.Mix(Draw.Warn, Draw.Ink, 0.25f) : Draw.Ink))
            using (var sf = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap })
            {
                g.DrawString(Title, fT, muted, new RectangleF(tx, ic.Y - 2, tw + 20, 20), sf);
                g.DrawString(Value, fV, ink, new RectangleF(tx - 2, ic.Y + 14, r.Right - tx - 10, 36), sf);
                float dy = Progress >= 0 ? r.Bottom - 40 : r.Bottom - 30;
                g.DrawString(Detail, fD, muted, new RectangleF(r.X + 16, dy, r.Width - 32, 18), sf);
            }

            if (Progress >= 0)
            {
                var track = new RectangleF(r.X + 16, r.Bottom - 18, r.Width - 32, 7);
                using (var p = Draw.Round(track, 3.5f))
                using (var b = new SolidBrush(Draw.Mix(Accent, Color.White, 0.86f)))
                    g.FillPath(b, p);
                float w = Math.Max(7, track.Width * Math.Min(1f, Progress));
                var fill = new RectangleF(track.X, track.Y, w, track.Height);
                Color c1 = State == CardState.Warn ? Draw.Warn : Accent;
                using (var p = Draw.Round(fill, 3.5f))
                using (var b = new LinearGradientBrush(new RectangleF(track.X - 1, track.Y, track.Width + 2, track.Height), Draw.Mix(c1, Color.White, 0.3f), c1, 0f))
                    g.FillPath(b, p);
            }
        }
    }
}
