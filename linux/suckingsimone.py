#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Sucking Simone voor Linux (Mint / Ubuntu)
Een open, bloatware-vrij alternatief voor CCleaner.
Geen account, geen licentie, geen telemetrie, geen reclame, geen achtergronddienst.

Starten:  python3 suckingsimone.py   (als gewone gebruiker, NIET met sudo)
Voor systeemonderdelen vraagt het programma zelf om je wachtwoord (pkexec).
"""

import hashlib
import os
import signal
import sys
import threading
import time
import traceback

import gi
gi.require_version('Gtk', '3.0')
gi.require_version('Gdk', '3.0')
gi.require_version('GdkPixbuf', '2.0')
gi.require_version('Pango', '1.0')
from gi.repository import Gdk, GdkPixbuf, GLib, GObject, Gtk, Pango  # noqa: E402
import cairo  # noqa: E402  (python3-gi-cairo)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ss_core as core  # noqa: E402
import ss_i18n  # noqa: E402
from ss_i18n import T  # noqa: E402

APP = 'Sucking Simone'
VERSION = '1.0'
HERE = os.path.dirname(os.path.abspath(__file__))
LOGO = os.path.join(HERE, 'SuckingSimone.png')
SETTINGS = os.path.join(core.config_dir(), 'instellingen.json')

CSS = b"""
.ss-page, window.ss-win { background-color: #FDECF4; }
.ss-page label { color: #3a1a2a; }
notebook.ss-nb > header { background-color: #FDECF4; border: none; }
notebook.ss-nb > header tab { padding: 6px 14px; color: #9C0F4F; }
notebook.ss-nb > header tab label { color: #9C0F4F; }
notebook.ss-nb > header tab:checked { background-color: #E3166F; }
notebook.ss-nb > header tab:checked label { color: #ffffff; }
notebook.ss-nb > stack { background-color: #FDECF4; }
button.ss { background-image: none; background-color: #E3166F; border: none; border-radius: 3px;
            box-shadow: none; text-shadow: none; padding: 5px 14px; }
button.ss label { color: #ffffff; }
button.ss:hover { background-color: #9C0F4F; }
button.ss:disabled { background-color: #F3A9C9; }
.ss-status { background-color: #E3166F; padding: 4px 8px; }
.ss-status label { color: #ffffff; }
.ss-hint { color: #806272; }
.ss-page label.ss-hero-title { font-family: "Ubuntu", "Noto Sans", "DejaVu Sans", sans-serif; font-size: 40px; font-weight: 800;
            color: #ffffff; text-shadow: 0 3px 4px rgba(60, 0, 30, 0.30); }
.ss-page label.ss-hero-tag { color: rgba(255, 255, 255, 0.93); font-size: 17px; font-weight: 300; }
.ss-page label.ss-hero-status { color: rgba(255, 255, 255, 0.88); font-size: 12px; }
.ss-page label.ss-chip { color: #ffffff; font-size: 12px; background-color: rgba(255, 255, 255, 0.16);
            border: 1px solid rgba(255, 255, 255, 0.30); border-radius: 12px; padding: 3px 10px; }
button.ss-pill, button.ss-ghost { background-image: none; border-radius: 23px; text-shadow: none; padding: 9px 22px;
            transition: all 150ms ease-out; }
button.ss-pill { background-color: #ffffff; border: none; box-shadow: 0 3px 8px rgba(70, 0, 35, 0.28); }
button.ss-pill:hover { background-color: #FFF4F9; box-shadow: 0 5px 14px rgba(70, 0, 35, 0.36); }
.ss-page button.ss-pill label, button.ss-pill image { color: #E3166F; font-size: 15px; font-weight: 600; }
button.ss-ghost { background-color: rgba(255, 255, 255, 0.10); border: 1.5px solid rgba(255, 255, 255, 0.80); box-shadow: none; }
button.ss-ghost:hover { background-color: rgba(255, 255, 255, 0.24); }
.ss-page button.ss-ghost label, button.ss-ghost image { color: #ffffff; font-size: 15px; font-weight: 600; }
button.ss-pill:disabled, button.ss-ghost:disabled { opacity: 0.45; box-shadow: none; }
button.ss-pill box, button.ss-ghost box { border-spacing: 8px; }
.ss-page label.ss-section { color: #9C0F4F; font-size: 19px; font-weight: 600; }
flowbox flowboxchild, flowbox flowboxchild:hover, flowbox flowboxchild:focus { padding: 0; background: none; border: none; outline: none; }
button.ss-card { background-image: none; background-color: #ffffff; border: 1.5px solid transparent; border-radius: 16px;
            padding: 14px 16px; margin: 8px; box-shadow: 0 3px 10px rgba(156, 15, 79, 0.14); text-shadow: none;
            transition: box-shadow 150ms ease-out, border-color 150ms ease-out; }
button.ss-card:hover { background-color: #ffffff; border-color: rgba(227, 22, 111, 0.35); box-shadow: 0 6px 18px rgba(156, 15, 79, 0.24); }
button.ss-card:active { box-shadow: 0 2px 6px rgba(156, 15, 79, 0.18); }
.ss-page .ss-card label.ss-card-title { color: #806272; font-size: 12.5px; }
.ss-page .ss-card label.ss-card-value { color: #341426; font-size: 25px; font-weight: 600; }
.ss-page .ss-card label.ss-val-warn { color: #B8641A; }
.ss-page .ss-card label.ss-card-detail { color: #806272; font-size: 11.5px; }
.ss-page .ss-card label.ss-dot { font-size: 11px; }
.ss-page .ss-card label.ss-dot-good { color: #1C9E70; text-shadow: 0 0 4px rgba(28, 158, 112, 0.5); }
.ss-page .ss-card label.ss-dot-warn { color: #E87814; text-shadow: 0 0 4px rgba(232, 120, 20, 0.5); }
.ss-card box.ss-icon { border-radius: 21px; min-width: 42px; min-height: 42px; }
.ss-icon.ss-acc-pink { background-color: #FCE1ED; }
.ss-icon.ss-acc-pink image { color: #E3166F; }
.ss-icon.ss-acc-grape { background-color: #EEE6FD; }
.ss-icon.ss-acc-grape image { color: #7C3AED; }
.ss-icon.ss-acc-sky { background-color: #DCEEFB; }
.ss-icon.ss-acc-sky image { color: #0E8CDC; }
.ss-icon.ss-acc-green { background-color: #DDF3EB; }
.ss-icon.ss-acc-green image { color: #1C9E70; }
.ss-card progressbar trough { min-height: 7px; border-radius: 4px; background-color: #FCE3EE; border: none; }
.ss-card progressbar progress { min-height: 7px; border-radius: 4px; border: none;
            background-image: linear-gradient(to right, #F0609C, #E3166F); }
.ss-card progressbar.ss-bar-warn progress { background-image: linear-gradient(to right, #F4A65E, #E87814); }
progressbar trough { background-color: #F8C8DE; min-height: 10px; border: none; }
progressbar progress { background-color: #ffffff; min-height: 10px; border: none; }
progressbar.ss-usage progress { background-color: #E3166F; }
treeview.view:selected { background-color: #E3166F; color: #ffffff; }
"""


def spawn(cmd):
    """Start een los programma zonder te wachten."""
    try:
        import subprocess
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError:
        pass


# =====================================================================
#  Lijstweergave (vervangt de Windows ListView)
# =====================================================================
class LV:
    """TreeView met kolommen (titel, breedte, 's'=tekst | 'n'=getal), optioneel selectievakjes en groepen."""

    def __init__(self, cols, check=False, tree=False, on_toggle=None, on_activate=None):
        self.cols, self.check, self.tree, self.on_toggle = cols, check, tree, on_toggle
        n = len(cols)
        self.off = 1 if check else 0
        self.S = self.off + n          # sorteerkolommen
        self.FG = self.S + n           # tekstkleur
        self.OBJ = self.FG + 1         # Python-object
        types = ([bool] if check else []) + [str] * n + [(float if c[2] == 'n' else str) for c in cols] + [str, GObject.TYPE_PYOBJECT]
        self.store = Gtk.TreeStore(*types) if tree else Gtk.ListStore(*types)
        self.view = Gtk.TreeView(model=self.store)
        self.view.get_selection().set_mode(Gtk.SelectionMode.MULTIPLE)
        self.view.set_enable_search(True)
        if check:
            r = Gtk.CellRendererToggle()
            r.connect('toggled', self._toggled)
            self.view.append_column(Gtk.TreeViewColumn('', r, active=0))
        for i, (title, width, kind) in enumerate(cols):
            r = Gtk.CellRendererText()
            r.set_property('ellipsize', Pango.EllipsizeMode.END)
            if kind == 'n':
                r.set_property('xalign', 1.0)
            c = Gtk.TreeViewColumn(title, r, text=self.off + i, foreground=self.FG)
            c.set_resizable(True)
            c.set_sizing(Gtk.TreeViewColumnSizing.FIXED)
            c.set_fixed_width(width)
            c.set_sort_column_id(self.S + i)
            if i == n - 1:
                c.set_expand(True)
            self.view.append_column(c)
        if on_activate:
            self.view.connect('row-activated', lambda *a: on_activate())
        self.widget = Gtk.ScrolledWindow()
        self.widget.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        self.widget.set_shadow_type(Gtk.ShadowType.IN)
        self.widget.set_hexpand(True)
        self.widget.set_vexpand(True)
        self.widget.add(self.view)

    def add(self, values, obj=None, checked=False, nums=None, parent=None, fg=None):
        disp = ['' if v is None else str(v) for v in values]
        row = ([bool(checked)] if self.check else []) + disp
        for i, c in enumerate(self.cols):
            row.append(float((nums or {}).get(i, 0) or 0) if c[2] == 'n' else disp[i].lower())
        row += [fg, obj]
        return self.store.append(parent, row) if self.tree else self.store.append(row)

    def _toggled(self, renderer, path):
        it = self.store.get_iter(path)
        new = not self.store[it][0]
        obj = self.store[it][self.OBJ]
        if self.on_toggle and obj is not None and new and not self.on_toggle(obj, new):
            return
        self.store[it][0] = new
        if self.tree:
            ch = self.store.iter_children(it)
            while ch is not None:
                self.store[ch][0] = new
                ch = self.store.iter_next(ch)
            par = self.store.iter_parent(it)
            if par is not None:
                self.store[par][0] = all(r[0] for r in self.store[par].iterchildren())

    def _walk(self, it=None):
        it = self.store.get_iter_first() if it is None else it
        while it is not None:
            yield it
            if self.tree and self.store.iter_has_child(it):
                yield from self._walk(self.store.iter_children(it))
            it = self.store.iter_next(it)

    def rows(self):
        return [(it, self.store[it][self.OBJ]) for it in self._walk()]

    def objects(self):
        return [o for _, o in self.rows() if o is not None]

    def checked(self):
        return [self.store[it][self.OBJ] for it in self._walk() if self.store[it][0] and self.store[it][self.OBJ] is not None]

    def selected(self):
        model, paths = self.view.get_selection().get_selected_rows()
        res = []
        for p in paths:
            o = model[p][self.OBJ]
            if o is not None:
                res.append(o)
        return res

    def first(self):
        s = self.selected()
        return s[0] if s else None

    def set_all(self, value):
        for it in self._walk():
            self.store[it][0] = value

    def remove_objects(self, objs):
        ids = set(id(o) for o in objs)
        for it, o in reversed(self.rows()):
            if o is not None and id(o) in ids:
                self.store.remove(it)

    def clear(self):
        self.store.clear()

    def count(self):
        return len(self.objects())

    def freeze(self):
        self.view.set_model(None)

    def thaw(self):
        self.view.set_model(self.store)


# =====================================================================
#  Hoofdvenster
# =====================================================================
def cairo_linear(x0, y0, x1, y1):
    return cairo.LinearGradient(x0, y0, x1, y1)


def cairo_radial(cx0, cy0, r0, cx1, cy1, r1):
    return cairo.RadialGradient(cx0, cy0, r0, cx1, cy1, r1)


class HomeCard:
    """Witte kaart op het overzicht: icoon in een getinte cirkel, titel, grote waarde, toelichting en eventueel een balk."""

    def __init__(self, icon, title, accent, on_click=None):
        self.widget = Gtk.Button()
        self.widget.get_style_context().add_class('ss-card')
        self.widget.set_size_request(250, -1)
        self.widget.set_can_focus(on_click is not None)
        if on_click:
            self.widget.connect('clicked', lambda *_: on_click())

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.widget.add(box)
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=14)
        box.pack_start(row, False, False, 0)

        ic = Gtk.Box()
        ic.set_size_request(42, 42)
        ic.set_valign(Gtk.Align.START)
        for c in ('ss-icon', 'ss-acc-' + accent):
            ic.get_style_context().add_class(c)
        img = Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.LARGE_TOOLBAR)
        img.set_pixel_size(20)
        img.set_halign(Gtk.Align.CENTER)  # geen hexpand/vexpand: dat zou de hele kaart (en de rij) laten uitrekken
        img.set_valign(Gtk.Align.CENTER)
        ic.pack_start(img, True, True, 0)
        row.pack_start(ic, False, False, 0)

        tv = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.lbl_title = self._label(title, 'ss-card-title')
        self.lbl_value = self._label('—', 'ss-card-value')
        tv.pack_start(self.lbl_title, False, False, 0)
        tv.pack_start(self.lbl_value, False, False, 0)
        row.pack_start(tv, True, True, 0)

        self.lbl_dot = self._label('', 'ss-dot')
        self.lbl_dot.set_valign(Gtk.Align.START)
        row.pack_end(self.lbl_dot, False, False, 0)

        self.lbl_detail = self._label('', 'ss-card-detail')
        self.lbl_detail.set_margin_top(6)
        box.pack_start(self.lbl_detail, False, False, 0)

        self.bar = Gtk.ProgressBar()
        self.bar.get_style_context().add_class('ss-acc-' + accent)
        self.bar.set_no_show_all(True)
        self.bar.set_margin_top(2)
        box.pack_start(self.bar, False, False, 0)

    @staticmethod
    def _label(text, css):
        l = Gtk.Label(label=text, xalign=0)
        l.set_ellipsize(Pango.EllipsizeMode.END)
        l.get_style_context().add_class(css)
        return l

    def set_info(self, value, detail, state=None, progress=None):
        """state: None, 'good' of 'warn'; progress: 0..1 of None voor geen balk."""
        self.lbl_value.set_text(value)
        self.lbl_detail.set_text(detail)
        self.widget.set_tooltip_text(detail)
        for w, prefix in ((self.lbl_value, 'ss-val-'), (self.lbl_dot, 'ss-dot-'), (self.bar, 'ss-bar-')):
            sc = w.get_style_context()
            for s in ('good', 'warn'):
                sc.remove_class(prefix + s)
            if state:
                sc.add_class(prefix + state)
        self.lbl_dot.set_text('●' if state else '')
        if progress is None:
            self.bar.hide()
        else:
            self.bar.set_fraction(min(1.0, max(0.0, progress)))
            self.bar.show()


class App:
    def __init__(self):
        self.busy = False
        self.cancel = threading.Event()
        self.opt = {'age_filter': True, 'secure': False, 'snapshot_before_fix': False, 'auto_close': False,
                    'exclusions': [], 'selected': None, 'lang': 'auto'}
        self.load_settings()
        ss_i18n.set_lang(ss_i18n.resolve(self.opt.get('lang', 'auto')))
        self.items = core.build_items()
        self.loaded = set()

        prov = Gtk.CssProvider()
        try:
            prov.load_from_data(CSS)
        except GLib.Error as e:  # een onbekende CSS-eigenschap in een oudere GTK mag het starten niet tegenhouden
            print('CSS:', e, file=sys.stderr)
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), prov, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

        self.win = Gtk.Window(title=T('%s %s - zuigt je pc schoon') % (APP, VERSION))
        self.win.get_style_context().add_class('ss-win')
        self.win.set_default_size(1180, 760)
        self.win.set_position(Gtk.WindowPosition.CENTER)
        if os.path.exists(LOGO):
            try:
                self.win.set_icon_from_file(LOGO)
                Gtk.Window.set_default_icon_from_file(LOGO)
            except GLib.Error:
                pass
        self.win.connect('delete-event', self.on_close)

        outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.win.add(outer)
        self.nb = self.notebook()
        outer.pack_start(self.nb, True, True, 0)

        # statusbalk
        sb = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        sb.get_style_context().add_class('ss-status')
        self.lbl_status = Gtk.Label(label=T('Gereed'), xalign=0)
        self.lbl_status.set_ellipsize(Pango.EllipsizeMode.END)
        self.pb = Gtk.ProgressBar()
        self.pb.set_size_request(220, -1)
        self.pb.set_valign(Gtk.Align.CENTER)
        self.pb.set_no_show_all(True)
        sb.pack_start(self.lbl_status, True, True, 0)
        sb.pack_end(self.pb, False, False, 0)
        outer.pack_end(sb, False, False, 0)

        self.build_home()
        self.build_clean()
        self.build_residue()
        self.build_extra()
        self.build_options()
        self.nb.connect('switch-page', self.on_main_switch)
        self.win.show_all()

    # -----------------------------------------------------------------
    #  Hulpfuncties voor de interface
    # -----------------------------------------------------------------
    def notebook(self):
        nb = Gtk.Notebook()
        nb.get_style_context().add_class('ss-nb')
        nb.set_scrollable(True)
        return nb

    def page(self, nb, title, spacing=6):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=spacing)
        box.set_border_width(8)
        box.get_style_context().add_class('ss-page')
        nb.append_page(box, Gtk.Label(label=title))
        return box

    def bar(self):
        return Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)

    def btn(self, text, cb, width=None):
        b = Gtk.Button(label=text)
        b.get_style_context().add_class('ss')
        if width:
            b.set_size_request(width, -1)
        b.connect('clicked', lambda *_: cb())
        return b

    def lbl(self, text='', css=None, wrap=False):
        l = Gtk.Label(label=text, xalign=0)
        if css:
            l.get_style_context().add_class(css)
        if wrap:
            l.set_line_wrap(True)
            l.set_max_width_chars(90)
        return l

    def check(self, text, active):
        c = Gtk.CheckButton(label=text)
        c.set_active(bool(active))
        return c

    def entry(self, text='', width=30):
        e = Gtk.Entry()
        e.set_text(text)
        e.set_width_chars(width)
        return e

    def pack(self, box, widgets, expand=False):
        for w in widgets:
            box.pack_start(w, expand, expand, 0)

    # ---- meldingen ----
    def _dialog(self, text, mtype, buttons):
        d = Gtk.MessageDialog(transient_for=self.win, modal=True, message_type=mtype, buttons=buttons, text=APP)
        d.format_secondary_text(text)
        r = d.run()
        d.destroy()
        return r

    def info(self, text):
        self._dialog(text, Gtk.MessageType.INFO, Gtk.ButtonsType.OK)

    def warn(self, text):
        self._dialog(text, Gtk.MessageType.WARNING, Gtk.ButtonsType.OK)

    def confirm(self, text):
        return self._dialog(text, Gtk.MessageType.QUESTION, Gtk.ButtonsType.YES_NO) == Gtk.ResponseType.YES

    def ok_cancel(self, text):
        return self._dialog(text, Gtk.MessageType.WARNING, Gtk.ButtonsType.OK_CANCEL) == Gtk.ResponseType.OK

    def ask_text(self, text, default=''):
        d = Gtk.Dialog(title=APP, transient_for=self.win, modal=True)
        d.add_buttons(T('Annuleren'), Gtk.ResponseType.CANCEL, 'OK', Gtk.ResponseType.OK)
        d.set_default_response(Gtk.ResponseType.OK)
        box = d.get_content_area()
        box.set_spacing(8)
        box.set_border_width(10)
        box.pack_start(self.lbl(text, wrap=True), False, False, 0)
        e = self.entry(default, 40)
        e.set_activates_default(True)
        box.pack_start(e, False, False, 0)
        d.show_all()
        r = d.run()
        val = e.get_text()
        d.destroy()
        return val if r == Gtk.ResponseType.OK else None

    def choose(self, folder=True, start=None):
        action = Gtk.FileChooserAction.SELECT_FOLDER if folder else Gtk.FileChooserAction.OPEN
        d = Gtk.FileChooserDialog(title=T('Kies een map') if folder else T('Kies een bestand'), transient_for=self.win, action=action)
        d.add_buttons(T('Annuleren'), Gtk.ResponseType.CANCEL, T('Kiezen'), Gtk.ResponseType.OK)
        if start and os.path.isdir(start):
            d.set_current_folder(start)
        r = d.run()
        p = d.get_filename()
        d.destroy()
        return p if r == Gtk.ResponseType.OK else None

    # ---- status en achtergrondtaken ----
    def status(self, text):
        GLib.idle_add(self.lbl_status.set_text, text)

    def progress(self, i, n):
        def upd():
            if n <= 0:
                self.pb.hide()
            else:
                self.pb.show()
                self.pb.set_fraction(min(1.0, max(0.0, i / float(n))))
            return False
        GLib.idle_add(upd)

    def bg(self, work, done=None):
        if self.busy:
            self.info(T('Er loopt al een taak. Wacht tot die klaar is (of klik op Stoppen).'))
            return
        self.busy = True
        self.cancel.clear()
        gw = self.win.get_window()
        if gw:
            gw.set_cursor(Gdk.Cursor.new_from_name(gw.get_display(), 'progress'))

        def finish(res, err):
            self.busy = False
            self.progress(0, 0)
            if gw:
                gw.set_cursor(None)
            if err:
                self.warn(T('Er ging iets mis:\n%s') % err)
            elif done:
                done(res)
            return False

        def runner():
            try:
                res, err = work(), None
            except Exception as e:  # noqa
                traceback.print_exc()
                res, err = None, e
            GLib.idle_add(finish, res, err)

        threading.Thread(target=runner, daemon=True).start()

    def terminal(self, lines, done=None, title=APP):
        if not core.terminal_command('/tmp/x'):
            self.warn(T('Geen terminalprogramma gevonden (bijvoorbeeld gnome-terminal of xterm).'))
            return
        self.status(T('Bezig in het terminalvenster...'))
        self.bg(lambda: core.run_in_terminal(lines, title), lambda r: (self.status(T('Gereed')), done and done()))

    # ---- instellingen ----
    def load_settings(self):
        try:
            import json
            with open(SETTINGS, encoding='utf-8') as f:
                self.opt.update(json.load(f))
        except (OSError, ValueError):
            pass

    def save_settings(self):
        import json
        try:
            with open(SETTINGS, 'w', encoding='utf-8') as f:
                json.dump(self.opt, f, indent=1)
        except OSError:
            pass

    def on_close(self, *a):
        self.cancel.set()
        self.sync_options()
        self.opt['selected'] = [i.key for i in self.tree_clean.checked()]
        self.save_settings()
        Gtk.main_quit()
        return False

    def on_main_switch(self, nb, page, num):
        if nb.get_tab_label_text(page) == T('Extra') and 'programs' not in self.loaded:
            self.loaded.update(('programs', T("Programma's verwijderen")))
            GLib.idle_add(self.refresh_programs)

    # =================================================================
    #  Tab: Overzicht
    # =================================================================
    HERO_H = 282
    HERO_WAVE = 34
    HERO_LOGO = 224
    STARS = ((0.62, 0.16), (0.78, 0.30), (0.93, 0.12), (0.86, 0.58), (0.70, 0.66), (0.97, 0.42), (0.55, 0.05), (0.75, 0.06))

    def build_home(self):
        pg = self.page(self.nb, T('Overzicht'), 0)
        pg.set_border_width(0)
        self.hero_phase = 0.0

        # --- kop: getekende achtergrond met widgets erbovenop ---
        ov = Gtk.Overlay()
        self.hero = Gtk.DrawingArea()
        self.hero.set_size_request(-1, self.HERO_H)
        self.hero.connect('draw', self.draw_hero)
        ov.add(self.hero)
        top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=28)
        top.set_margin_start(28)
        top.set_margin_top(14)
        top.set_valign(Gtk.Align.START)
        top.set_halign(Gtk.Align.START)
        ov.add_overlay(top)
        if os.path.exists(LOGO):
            try:
                pix = GdkPixbuf.Pixbuf.new_from_file_at_scale(LOGO, self.HERO_LOGO, self.HERO_LOGO, True)
                logo = Gtk.Image.new_from_pixbuf(pix)
                logo.set_size_request(self.HERO_LOGO, self.HERO_LOGO)
                top.pack_start(logo, False, False, 0)
            except GLib.Error:
                pass
        txt = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        txt.set_margin_top(8)
        top.pack_start(txt, False, False, 0)
        txt.pack_start(self.lbl(APP, 'ss-hero-title'), False, False, 0)
        txt.pack_start(self.lbl(T('Zuigt al je rommel weg. Geen account, geen licentie, geen reclame.'), 'ss-hero-tag'), False, False, 0)
        chips = self.bar()
        chips.set_margin_top(12)
        for c in core.system_info().split('\n'):
            if c.strip():
                chips.pack_start(self.lbl(c.strip(), 'ss-chip'), False, False, 0)
        txt.pack_start(chips, False, False, 0)
        bb = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        bb.set_margin_top(16)
        self.btn_health = self.pill(T('Snelle controle uitvoeren'), 'system-search-symbolic', 'ss-pill', self.health_check)
        self.btn_home_clean = self.pill(T('Rommel opschonen'), 'user-trash-symbolic', 'ss-ghost', self.home_clean)
        self.btn_home_clean.set_sensitive(False)
        self.pack(bb, [self.btn_health, self.btn_home_clean])
        txt.pack_start(bb, False, False, 0)
        self.lbl_hero_status = self.lbl(T('Nog niet gecontroleerd'), 'ss-hero-status')
        self.lbl_hero_status.set_margin_top(12)
        txt.pack_start(self.lbl_hero_status, False, False, 0)
        pg.pack_start(ov, False, False, 0)
        GLib.timeout_add(60, self.hero_tick)

        # --- kaarten ---
        sw = Gtk.ScrolledWindow()
        sw.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        body.get_style_context().add_class('ss-page')
        body.set_margin_start(22)
        body.set_margin_end(22)
        body.set_margin_bottom(16)
        sw.add(body)
        pg.pack_start(sw, True, True, 0)

        body.pack_start(self.section(T('Gezondheid van je pc')), False, False, 0)
        hint = self.lbl(T('Klik op "Snelle controle uitvoeren" voor een overzicht van rommel, opstartprogramma\'s, updates en schijfruimte.'), 'ss-hint', wrap=True)
        hint.set_margin_start(10)
        hint.set_margin_bottom(4)
        body.pack_start(hint, False, False, 0)
        flow = self.card_flow()
        self.card_junk = self.card('user-trash-symbolic', T('Rommel'), 'pink', lambda: self.nb.set_current_page(1))
        self.card_startup = self.card('system-run-symbolic', T("Opstartprogramma's"), 'grape', lambda: self.open_extra(T('Opstarten')))
        self.card_updates = self.card('software-update-available-symbolic', T('Software-updates'), 'sky',
                                      lambda: self.open_extra(T('Software-updates')))
        self.card_restore = self.card('document-open-recent-symbolic', T('Systeemherstel (Timeshift)'), 'green',
                                      lambda: self.open_extra(T('Systeemherstel')))
        for c in (self.card_junk, self.card_startup, self.card_updates, self.card_restore):
            c.set_info('—', T('Nog niet gecontroleerd'))
            flow.add(c.widget)
        body.pack_start(flow, False, False, 0)

        body.pack_start(self.section(T('Opslag')), False, False, 0)
        self.drive_flow = self.card_flow()
        body.pack_start(self.drive_flow, False, False, 0)
        self.fill_home_drives()

    def pill(self, text, icon, css, cb):
        b = Gtk.Button(label=text)
        b.set_image(Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.BUTTON))
        b.set_always_show_image(True)
        b.get_style_context().add_class(css)
        b.connect('clicked', lambda *_: cb())
        return b

    def section(self, text):
        l = self.lbl(text, 'ss-section')
        l.set_margin_start(8)
        l.set_margin_top(6)
        l.set_margin_bottom(2)
        return l

    def card_flow(self):
        f = Gtk.FlowBox()
        f.set_selection_mode(Gtk.SelectionMode.NONE)
        f.set_homogeneous(True)
        f.set_min_children_per_line(1)
        f.set_max_children_per_line(4)
        f.set_valign(Gtk.Align.START)
        return f

    def card(self, icon, title, accent, on_click=None):
        return HomeCard(icon, title, accent, (lambda: (not self.busy) and on_click()) if on_click else None)

    def open_extra(self, name):
        for i in range(self.nb.get_n_pages()):
            if self.nb.get_tab_label_text(self.nb.get_nth_page(i)) == T('Extra'):
                self.nb.set_current_page(i)
        for i in range(self.nb_extra.get_n_pages()):
            if self.nb_extra.get_tab_label_text(self.nb_extra.get_nth_page(i)) == name:
                self.nb_extra.set_current_page(i)

    def home_mounts(self):
        """De koppelpunten die er voor de gebruiker toe doen: / en de schijf met de thuismap."""
        res, seen, h = [], set(), core.home()
        for m in core.list_mounts():
            if m['mount'] == '/' or m['mount'] == h or h.startswith(m['mount'] + '/'):
                if m['mount'] not in seen:
                    seen.add(m['mount'])
                    res.append(m)
        return res

    def fill_home_drives(self):
        for ch in self.drive_flow.get_children():
            ch.destroy()
        for m in self.home_mounts():
            total = m['total'] or 1
            pct = int(round(100.0 * m['free'] / total))
            low = pct < 10
            c = self.card('drive-harddisk-symbolic', T('Station %s') % m['mount'], 'pink', lambda: self.open_extra(T('Schijfanalyse')))
            detail = (T('Weinig ruimte! Vrij van %s (%d%%)') if low else T('vrij van %s (%d%%)')) % (core.fmt_size(m['total']), pct)
            c.set_info(core.fmt_size(m['free']), detail, 'warn' if low else 'good', 1.0 - m['free'] / float(total))
            self.drive_flow.add(c.widget)
        self.drive_flow.show_all()

    # ---- getekende kop ----
    def hero_tick(self):
        if self.nb.get_current_page() == 0 and self.hero.get_mapped():
            self.hero_phase += 0.09
            w, h = self.hero.get_allocated_width(), self.HERO_H - self.HERO_WAVE - 20
            for i, (sx, sy) in enumerate(self.STARS):
                s = int((5 + (i % 3) * 3.5) * 1.4) + 3
                self.hero.queue_draw_area(int(sx * w) - s, int(10 + sy * h) - s, s * 2, s * 2)
        return True

    def draw_hero(self, wdg, cr):
        import math
        w = wdg.get_allocated_width()
        H, wave = self.HERO_H, self.HERO_WAVE
        h = H - wave
        # achtergrond van de pagina onder de golf
        cr.set_source_rgb(0xFD / 255.0, 0xEC / 255.0, 0xF4 / 255.0)
        cr.paint()

        # verloop met golvende onderrand
        cr.move_to(0, 0)
        cr.line_to(w, 0)
        cr.line_to(w, h)
        cr.curve_to(w * 0.72, h + wave * 1.25, w * 0.38, h - wave * 0.6, 0, h + wave * 0.7)
        cr.close_path()
        cr.save()
        cr.clip_preserve()
        ang = math.radians(12)
        g = cairo_linear(0, 0, w * math.cos(ang), w * math.sin(ang))
        for pos, (r, gg, b) in ((0.0, (118, 10, 66)), (0.25, (156, 15, 79)), (0.65, (227, 22, 111)), (1.0, (255, 112, 166))):
            g.add_color_stop_rgb(pos, r / 255.0, gg / 255.0, b / 255.0)
        cr.set_source(g)
        cr.fill()

        # zachte bellen rechts
        cr.set_source_rgba(1, 1, 1, 22 / 255.0)
        for cx, cy, r in ((w - 70, 70, 190), (w - 340, 180, 90), (w * 0.45 + 60, 0, 60)):
            cr.arc(cx, cy, r, 0, 2 * math.pi)
            cr.fill()
        cr.set_source_rgba(1, 1, 1, 30 / 255.0)
        cr.set_line_width(2)
        cr.arc(w - 190, 110, 150, 0, 2 * math.pi)
        cr.stroke()
        cr.restore()

        # witte gloed achter het logo
        L = self.HERO_LOGO
        cx, cy = 28 + L / 2.0, 14 + L / 2.0
        rg = cairo_radial(cx, cy, 0, cx, cy, L / 2.0 + 18)
        rg.add_color_stop_rgba(0, 1, 1, 1, 120 / 255.0)
        rg.add_color_stop_rgba(1, 1, 1, 1, 0)
        cr.set_source(rg)
        cr.arc(cx, cy, L / 2.0 + 18, 0, 2 * math.pi)
        cr.fill()

        # twinkelende sterretjes
        hh = h - 20
        for i, (sx, sy) in enumerate(self.STARS):
            t = 0.5 + 0.5 * math.sin(self.hero_phase + i * 1.7)
            size = (5 + (i % 3) * 3.5) * (0.55 + 0.85 * t)
            x, y = sx * w, 10 + sy * hh
            k = size * 0.22
            cr.move_to(x, y - size)
            for px, py in ((x + k, y - k), (x + size, y), (x + k, y + k), (x, y + size), (x - k, y + k), (x - size, y), (x - k, y - k)):
                cr.line_to(px, py)
            cr.close_path()
            cr.set_source_rgba(1, 1, 1, (70 + 170 * t) / 255.0)
            cr.fill()
        return False

    def health_check(self):
        if self.busy:
            self.info(T('Er loopt al een taak. Wacht tot die klaar is (of klik op Stoppen).'))
            return
        self.lbl_hero_status.set_text(T('Controle bezig...'))
        for c in (self.card_junk, self.card_startup, self.card_updates, self.card_restore):
            c.set_info('…', T('Controle bezig...'))

        def after_junk(total):
            self.card_junk.set_info(core.fmt_size(total), T('in de geselecteerde onderdelen'), 'warn' if total > 0 else 'good')

            def work():
                self.status(T("Opstartprogramma's tellen..."))
                st = core.startup_entries()
                a = len([e for e in st if e['enabled'] and e['kind'] == 'autostart'])
                s = len([e for e in st if e['enabled'] and e['kind'] == 'systemd'])
                self.status(T('Software-updates zoeken...'))
                ups = core.list_updates()
                return a, s, core.have('timeshift'), ups

            def done(res):
                a, s, ts, ups = res
                self.card_startup.set_info(T('%d ingeschakeld') % a, T('plus %d gebruikersservices') % s, 'warn' if a > 10 else 'good')
                if ts:
                    self.card_restore.set_info(T('Geïnstalleerd'), T('momentopnamen via Extra → Systeemherstel'), 'good')
                else:
                    self.card_restore.set_info(T('Niet geïnstalleerd'), 'sudo apt install timeshift', 'warn')
                self.card_updates.set_info(T('%d beschikbaar') % len(ups), T('klik om bij te werken') if ups else T('alles is bijgewerkt'),
                                           'warn' if ups else 'good')
                self.fill_updates(ups)
                self.fill_home_drives()
                self.btn_home_clean.set_sensitive(total > 0)
                self.lbl_hero_status.set_text(T('Laatst gecontroleerd om %s') % time.strftime('%H:%M'))
                self.status(T('Snelle controle voltooid'))
            self.bg(work, done)
        self.clean_run(analyze=True, quiet=True, done_cb=after_junk)

    def home_clean(self):
        self.nb.set_current_page(1)
        self.clean_run(analyze=False)

    # =================================================================
    #  Tab: Opschonen
    # =================================================================
    def build_clean(self):
        pg = self.page(self.nb, T('Opschonen'))
        paned = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        paned.set_position(340)
        self.tree_clean = LV([(T('Onderdeel'), 300, 's')], check=True, tree=True, on_toggle=self.on_clean_toggle)
        self.tree_clean.view.set_headers_visible(False)
        self.lv_clean = LV([(T('Onderdeel'), 330, 's'), (T('Bestanden'), 90, 'n'), (T('Grootte'), 110, 'n'), (T('Resultaat'), 260, 's')])
        paned.pack1(self.tree_clean.widget, False, False)
        paned.pack2(self.lv_clean.widget, True, False)
        pg.pack_start(paned, True, True, 0)
        b = self.bar()
        self.lbl_clean = self.lbl('')
        self.pack(b, [self.btn(T('Analyseren'), lambda: self.clean_run(True), 120), self.btn(T('Opschonen'), lambda: self.clean_run(False), 120),
                      self.btn(T('Standaardselectie'), lambda: self.fill_clean_tree(True), 140), self.lbl_clean])
        pg.pack_start(b, False, False, 0)
        self.fill_clean_tree()

    def fill_clean_tree(self, defaults=False):
        t = self.tree_clean
        t.clear()
        cats = []
        for it in self.items:
            if it.cat not in cats:
                cats.append(it.cat)
        sel = None if defaults else self.opt.get('selected')
        for c in cats:
            kids = [i for i in self.items if i.cat == c]
            states = [(i.key in sel) if sel is not None else i.default for i in kids]
            parent = t.add([T(c)], None, checked=all(states))
            for i, s in zip(kids, states):
                t.add([T(i.name)], i, checked=s, parent=parent)
        t.view.expand_all()

    def on_clean_toggle(self, item, new):
        if new and item.warn:
            return self.ok_cancel(T(item.warn))
        return True

    def resolve_running(self, items):
        procs = sorted(set(p for i in items for p in i.procs))
        if not procs:
            return items
        running = core.running_procs(procs)
        if not running:
            return items
        names = ', '.join(sorted(set(r[1] for r in running)))
        if self.opt.get('auto_close'):
            r = Gtk.ResponseType.YES
        else:
            d = Gtk.MessageDialog(transient_for=self.win, modal=True, message_type=Gtk.MessageType.WARNING, buttons=Gtk.ButtonsType.NONE, text=APP)
            d.format_secondary_text(T("De volgende programma's zijn nog geopend: %s\n\nWil je ze sluiten zodat ze ook opgeschoond kunnen worden?") % names)
            d.add_buttons(T('Annuleren'), Gtk.ResponseType.CANCEL, T('Overslaan'), Gtk.ResponseType.NO, T('Sluiten en opschonen'), Gtk.ResponseType.YES)
            r = d.run()
            d.destroy()
        if r == Gtk.ResponseType.YES:
            for pid, comm, n in running:
                try:
                    os.kill(pid, signal.SIGTERM)
                except OSError:
                    pass
            time.sleep(2)
            return items
        if r == Gtk.ResponseType.NO:
            hit = set(r_[2] for r_ in running)
            return [i for i in items if not (set(p.lower() for p in i.procs) & hit)]
        return None

    def clean_run(self, analyze, quiet=False, done_cb=None):
        items = self.tree_clean.checked()
        if not items:
            if not quiet:
                self.info(T('Vink eerst een of meer onderdelen aan.'))
            elif done_cb:
                done_cb(0)
            return
        if not analyze:
            if not quiet and not self.confirm(T('Weet je zeker dat je %d onderdelen wilt opschonen?\nVerwijderde bestanden komen niet in de prullenbak.') % len(items)):
                return
            items = self.resolve_running(items)
            if items is None:
                return
            for it in items:
                if it.gui == 'clipboard':
                    for sel in (Gdk.SELECTION_CLIPBOARD, Gdk.SELECTION_PRIMARY):
                        Gtk.Clipboard.get(sel).set_text('', -1)
        self.sync_options()
        opts = {'age_filter': self.opt['age_filter'], 'secure': self.opt['secure'], 'exclusions': list(self.opt['exclusions'])}
        self.lv_clean.clear()

        def work():
            res = []
            user = [i for i in items if not i.root]
            root = [i for i in items if i.root]
            total = len(items)
            for k, it in enumerate(user):
                self.progress(k + 1, total)
                self.status('%s: %s - %s' % (T('Analyseren') if analyze else T('Opschonen'), T(it.cat), T(it.name)))
                if it.gui:
                    r = {'bytes': -1, 'files': None, 'failed': 0, 'status': T('Wordt opgeschoond') if analyze else T('Uitgevoerd')}
                else:
                    r = core.analyze_item(it, opts) if analyze else core.clean_item(it, opts)
                res.append((it, r))
            if root:
                if analyze:
                    for k, it in enumerate(root):
                        self.progress(len(user) + k + 1, total)
                        self.status(T('Analyseren: %s - %s') % (T(it.cat), T(it.name)))
                        res.append((it, core.analyze_item(it, opts)))
                else:
                    self.status(T('Systeemonderdelen opschonen (wachtwoord nodig)...'))
                    rr = core.run_root_clean([i.key for i in root], opts)
                    for it in root:
                        r = rr.get(it.key) or {'bytes': -1, 'files': None, 'failed': 0, 'status': T('Niet uitgevoerd: ') + rr.get('_error', T('onbekend'))}
                        res.append((it, r))
            order = {i.key: n for n, i in enumerate(items)}
            res.sort(key=lambda x: order[x[0].key])
            return res

        def done(res):
            tb = tf = tfail = 0
            for it, r in res:
                b, f = r.get('bytes', -1), r.get('files')
                if b and b > 0:
                    tb += b
                if isinstance(f, int):
                    tf += f
                tfail += r.get('failed', 0) or 0
                self.lv_clean.add(['%s - %s' % (T(it.cat), T(it.name)), '-' if f is None else f, core.fmt_size(b), r.get('status', '')],
                                  it, nums={1: f or 0, 2: max(b or 0, 0)})
            if analyze:
                msg = T('Analyse voltooid: %s kan worden vrijgemaakt (%d bestanden).') % (core.fmt_size(tb), tf)
            else:
                msg = T('Opschonen voltooid: %s vrijgemaakt (%d bestanden verwijderd%s)') % (core.fmt_size(tb), tf, (T(', %d overgeslagen') % tfail) if tfail else '')
                core.log(msg)
            self.lbl_clean.set_text(msg)
            self.status(msg)
            if done_cb:
                done_cb(tb)
        self.bg(work, done)

    # =================================================================
    #  Tab: Restanten (de Linux-tegenhanger van "Register")
    # =================================================================
    def build_residue(self):
        pg = self.page(self.nb, T('Restanten'))
        paned = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        paned.set_position(300)
        left = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        left.set_border_width(4)
        self.res_checks = []
        for name, fn, default in core.RESIDUE_CHECKS:
            c = self.check(T(name), default)
            self.res_checks.append((c, fn))
            left.pack_start(c, False, False, 0)
        hint = self.lbl(T('Voor elke reparatie wordt eerst een back-up gemaakt in:\n%s') % core.human_name(core.backup_root()), 'ss-hint', wrap=True)
        hint.set_max_width_chars(36)
        left.pack_end(hint, False, False, 0)
        paned.pack1(left, False, False)
        self.lv_res = LV([(T('Probleem'), 330, 's'), (T('Gegevens'), 260, 's'), (T('Locatie'), 380, 's')], check=True)
        paned.pack2(self.lv_res.widget, True, False)
        pg.pack_start(paned, True, True, 0)
        b = self.bar()
        self.lbl_res = self.lbl('')
        self.pack(b, [self.btn(T('Zoeken naar problemen'), self.res_scan, 180), self.btn(T('Geselecteerde oplossen'), self.res_fix, 180),
                      self.btn(T('Alles (de)selecteren'), self.res_toggle_all, 150), self.btn(T('Locatie openen'), self.res_open, 130),
                      self.btn(T('Back-up terugzetten...'), self.res_restore, 170), self.lbl_res])
        pg.pack_start(b, False, False, 0)

    def res_scan(self):
        fns = [fn for c, fn in self.res_checks if c.get_active()]

        def work():
            out = []
            for k, fn in enumerate(fns):
                self.progress(k + 1, len(fns))
                self.status(T('Controleren: %s') % fn.__name__)
                out += fn()
            return out

        def done(issues):
            self.lv_res.clear()
            for i in issues:
                self.lv_res.add(['[%s] %s' % (i['cat'], i['problem']), i['data'], i['location']], i, checked=True)
            self.lbl_res.set_text(T('%d problemen gevonden') % len(issues))
            self.status(self.lbl_res.get_text())
        self.lv_res.clear()
        self.bg(work, done)

    def res_toggle_all(self):
        objs = self.lv_res.objects()
        self.lv_res.set_all(len(self.lv_res.checked()) < len(objs))

    def res_open(self):
        i = self.lv_res.first()
        if i and i['kind'] in ('move', 'recent'):
            t = i['target'] if i['kind'] == 'move' else os.path.join(core.home(), '.local/share/recently-used.xbel')
            core.show_in_fm(t)

    def res_fix(self):
        sel = self.lv_res.checked()
        if not sel:
            self.info(T('Er zijn geen problemen geselecteerd.'))
            return
        if not self.confirm(T('%d problemen oplossen?\nEr wordt eerst een back-up gemaakt.') % len(sel)):
            return
        snap = self.opt.get('snapshot_before_fix') and core.have('timeshift')

        def work():
            if snap:
                self.status(T('Timeshift-momentopname maken...'))
                core.timeshift_create(T('Sucking Simone - voor het opruimen van restanten'))
            bdir = core.new_backup_dir('restanten')
            self.status(T('Problemen oplossen...'))
            ok, fail = core.fix_residues(sel, bdir)
            return ok, fail, bdir

        def done(r):
            ok, fail, bdir = r
            self.info(T('%d problemen opgelost, %d mislukt.\n\nBack-up opgeslagen in:\n%s') % (ok, fail, core.human_name(bdir)))
            self.res_scan()
        self.bg(work, done)

    def res_restore(self):
        d = self.choose(True, core.backup_root())
        if not d:
            return
        if not os.path.exists(os.path.join(d, 'manifest.json')):
            self.warn(T('Deze map is geen back-up van Sucking Simone (manifest.json ontbreekt).'))
            return
        ok, fail = core.restore_backup(d)
        msg = T('%d onderdelen teruggezet, %d mislukt.') % (ok, fail)
        if os.path.isdir(os.path.join(d, 'dpkg-config')):
            msg += T('\n\nDe kopieën van pakketconfiguratie staan in de submap "dpkg-config"; die kun je zo nodig handmatig terugzetten.')
        self.info(msg)

    # =================================================================
    #  Tab: Extra
    # =================================================================
    def build_extra(self):
        outer = self.page(self.nb, T('Extra'), 0)
        outer.set_border_width(2)
        self.nb_extra = self.notebook()
        outer.pack_start(self.nb_extra, True, True, 0)
        self.build_programs()
        self.build_updates()
        self.build_drivers()
        self.build_startup()
        self.build_context()
        self.build_extensions()
        self.build_disk()
        self.build_dupes()
        self.build_restore()
        self.build_wipe()
        self.nb_extra.connect('switch-page', self.on_extra_switch)

    def on_extra_switch(self, nb, page, num):
        t = nb.get_tab_label_text(page)
        if t in self.loaded:
            return
        self.loaded.add(t)
        loaders = {T("Programma's verwijderen"): self.refresh_programs, T('Opstarten'): self.refresh_startup, T('Contextmenu'): self.refresh_context,
                   T('Browser-extensies'): self.refresh_extensions, T('Schijf wissen'): self.refresh_wipe}
        if t in loaders:
            GLib.idle_add(loaders[t])
        if t == T("Programma's verwijderen"):
            self.loaded.add('programs')

    # ---- Programma's verwijderen ----
    def build_programs(self):
        pg = self.page(self.nb_extra, T("Programma's verwijderen"))
        b = self.bar()
        self.ent_prog = self.entry('', 22)
        self.ent_prog.connect('changed', lambda *_: self.show_programs())
        self.chk_allpkgs = self.check(T('Alle pakketten tonen'), False)
        self.chk_allpkgs.connect('toggled', lambda *_: self.refresh_programs())
        self.pack(b, [self.lbl(T('Zoeken:')), self.ent_prog, self.chk_allpkgs,
                      self.btn(T('Verwijderen'), lambda: self.prog_action('remove'), 110),
                      self.btn(T('Volledig verwijderen'), lambda: self.prog_action('purge'), 160),
                      self.btn(T('Opnieuw installeren'), lambda: self.prog_action('reinstall'), 160),
                      self.btn(T('Map openen'), self.prog_folder, 100), self.btn(T('Vernieuwen'), self.refresh_programs, 100)])
        pg.pack_start(b, False, False, 0)
        self.lv_prog = LV([(T('Naam'), 260, 's'), (T('Omschrijving'), 330, 's'), (T('Versie'), 150, 's'), (T('Grootte'), 90, 'n'),
                           (T('Geïnstalleerd'), 110, 'n'), (T('Soort'), 80, 's')], on_activate=lambda: self.prog_action('remove'))
        pg.pack_start(self.lv_prog.widget, True, True, 0)
        self.programs = []

    def refresh_programs(self):
        all_ = self.chk_allpkgs.get_active()
        self.status(T("Programma's ophalen..."))

        def done(progs):
            self.programs = progs
            self.show_programs()
        self.bg(lambda: core.list_programs(all_), done)
        return False

    def show_programs(self):
        f = self.ent_prog.get_text().strip().lower()
        lv = self.lv_prog
        lv.freeze()
        lv.clear()
        n = 0
        for p in self.programs:
            if f and f not in p['name'].lower() and f not in p['desc'].lower():
                continue
            lv.add([p['name'], p['desc'], p['version'], core.fmt_size(p['size']), p['date'], p['type']], p, nums={3: p['size'], 4: p['ts']})
            n += 1
        lv.thaw()
        self.status(T("%d programma's") % n)

    def prog_action(self, action):
        p = self.lv_prog.first()
        if not p:
            return
        words = {'remove': T('verwijderen'), 'purge': T('volledig verwijderen (inclusief instellingen)'), 'reinstall': T('opnieuw installeren')}
        if not self.confirm(T("Wil je '%(name)s' %(action)s?") % {'name': p['name'], 'action': words[action]}):
            return
        core.log(T('Programma %s: %s') % (action, p['name']))
        self.terminal([core.program_commands(p, action)], done=self.refresh_programs)

    def prog_folder(self):
        p = self.lv_prog.first()
        if not p:
            return
        cands = {'Flatpak': [os.path.join(core.home(), '.var/app', p['id'])], 'Snap': [os.path.join(core.home(), 'snap', p['id']), '/snap/' + p['id']],
                 'APT': ['/usr/share/doc/' + p['name'], '/usr/share/' + p['name'], '/opt/' + p['name']]}[p['type']]
        for c in cands:
            if os.path.isdir(c):
                core.open_path(c)
                return
        self.info(T('Geen map gevonden voor dit programma.'))

    # ---- Software-updates ----
    def build_updates(self):
        pg = self.page(self.nb_extra, T('Software-updates'))
        b = self.bar()
        btns = [self.btn(T('Controleren op updates'), self.refresh_updates, 180),
                self.btn(T('Pakketbronnen vernieuwen'), lambda: self.terminal(['sudo apt-get update'], self.refresh_updates), 190),
                self.btn(T('Geselecteerde bijwerken'), self.update_selected, 180), self.btn(T('Alles bijwerken'), self.update_all, 130)]
        if core.have('mintupdate'):
            btns.append(self.btn(T('Updatebeheer openen'), lambda: spawn(['mintupdate']), 170))
        self.pack(b, btns + [self.lbl(T('APT, Flatpak en Snap'))])
        pg.pack_start(b, False, False, 0)
        self.lv_upd = LV([(T('Naam'), 280, 's'), ('Id', 260, 's'), (T('Huidige versie'), 170, 's'), (T('Nieuwe versie'), 170, 's'), (T('Bron'), 80, 's')], check=True)
        pg.pack_start(self.lv_upd.widget, True, True, 0)

    def fill_updates(self, ups):
        self.lv_upd.clear()
        for u in ups:
            self.lv_upd.add([u['name'], u['id'], u['old'], u['new'], u['src']], u, checked=True)

    def refresh_updates(self):
        self.status(T('Zoeken naar updates...'))

        def done(ups):
            self.fill_updates(ups)
            self.status(T('%d updates beschikbaar') % len(ups))
        self.bg(core.list_updates, done)

    def update_selected(self):
        sel = self.lv_upd.checked()
        if not sel:
            self.info(T("Vink eerst een of meer programma's aan."))
            return
        core.log(T('Updates: ') + ', '.join(u['id'] for u in sel))
        self.terminal(core.update_script(sel), self.refresh_updates)

    def update_all(self):
        if self.confirm(T('Alle beschikbare updates installeren?')):
            core.log(T('Alle updates installeren'))
            self.terminal(core.update_script(None), self.refresh_updates)

    # ---- Stuurprogramma's ----
    def build_drivers(self):
        pg = self.page(self.nb_extra, T("Stuurprogramma's"))
        b = self.bar()
        btns = [self.btn(T('Lijst laden'), self.refresh_drivers, 100)]
        if core.have('driver-manager'):
            btns.append(self.btn(T('Stuurprogrammabeheer'), lambda: spawn(['driver-manager']), 180))
        elif core.have('software-properties-gtk'):
            btns.append(self.btn(T('Extra stuurprogramma\'s'), lambda: spawn(['software-properties-gtk', '--open-tab=4']), 180))
        btns.append(self.btn(T('Firmware-updates (fwupd)'), lambda: self.terminal(['fwupdmgr refresh --force', 'fwupdmgr get-updates', 'fwupdmgr update']), 190))
        if core.have('inxi'):
            btns.append(self.btn(T('Hardware-overzicht'), lambda: self.terminal(['inxi -Fxxz']), 160))
        self.pack(b, btns)
        pg.pack_start(b, False, False, 0)
        self.lv_drv = LV([(T('Apparaat'), 420, 's'), (T('Soort'), 200, 's'), (T('Stuurprogramma'), 150, 's'), ('Modules', 200, 's'), ('Bus', 60, 's')])
        pg.pack_start(self.lv_drv.widget, True, True, 0)

    def refresh_drivers(self):
        def done(drv):
            self.lv_drv.clear()
            for d in drv:
                self.lv_drv.add([d['device'], d['class'], d['driver'] or '-', d['modules'], d['bus']], d)
            self.status(T("%d apparaten") % len(drv))
        self.bg(core.list_drivers, done)

    # ---- Opstarten ----
    def build_startup(self):
        pg = self.page(self.nb_extra, T('Opstarten'))
        b = self.bar()
        self.pack(b, [self.btn(T('Inschakelen'), lambda: self.startup_toggle(True), 110), self.btn(T('Uitschakelen'), lambda: self.startup_toggle(False), 110),
                      self.btn(T('Verwijderen'), self.startup_delete, 110), self.btn(T('Locatie openen'), self.startup_open, 130),
                      self.btn(T('Vernieuwen'), self.refresh_startup, 100)])
        pg.pack_start(b, False, False, 0)
        self.lv_start = LV([('Status', 70, 's'), (T('Naam'), 240, 's'), (T('Locatie'), 230, 's'), (T('Opdracht'), 500, 's')])
        pg.pack_start(self.lv_start.widget, True, True, 0)

    def refresh_startup(self):
        self.lv_start.clear()
        for e in core.startup_entries():
            self.lv_start.add([T('Aan') if e['enabled'] else T('Uit'), e['name'], e['location'], e['command']], e, fg=None if e['enabled'] else '#999999')
        return False

    def startup_toggle(self, on):
        for e in self.lv_start.selected():
            try:
                if not core.startup_set_enabled(e, on):
                    self.warn(T("Kon '%s' niet wijzigen.") % e['name'])
            except OSError as ex:
                self.warn(T("Kon '%s' niet wijzigen: %s") % (e['name'], ex))
        self.refresh_startup()

    def startup_delete(self):
        sel = self.lv_start.selected()
        if not sel or not self.confirm(T('%d opstartitem(s) verwijderen?\nTip: uitschakelen is makkelijker terug te draaien.') % len(sel)):
            return
        for e in sel:
            if e['kind'] == 'systemd':
                self.info(T("'%s' is een service; die kun je alleen uitschakelen.") % e['name'])
                continue
            try:
                core.startup_delete(e)
            except OSError as ex:
                self.warn(T("Kon '%s' niet verwijderen: %s") % (e['name'], ex))
        self.refresh_startup()

    def startup_open(self):
        e = self.lv_start.first()
        if not e:
            return
        p = e['user_path'] or e['sys_path']
        if p:
            core.show_in_fm(p)
        else:
            self.info(T('Dit is een systemd-gebruikersservice. Bekijk hem met: systemctl --user status %s') % e['file'])

    # ---- Contextmenu (Nemo-acties) ----
    def build_context(self):
        pg = self.page(self.nb_extra, T('Contextmenu'))
        b = self.bar()
        self.pack(b, [self.btn(T('Inschakelen'), lambda: self.context_toggle(True), 110), self.btn(T('Uitschakelen'), lambda: self.context_toggle(False), 110),
                      self.btn(T('Vernieuwen'), self.refresh_context, 100), self.lbl(T('Acties in het rechtermuisknopmenu van Nemo (bestandsbeheer).'))])
        pg.pack_start(b, False, False, 0)
        self.lv_ctx = LV([('Status', 70, 's'), (T('Naam'), 240, 's'), (T('Waar'), 100, 's'), (T('Omschrijving'), 330, 's'), (T('Opdracht'), 400, 's')])
        pg.pack_start(self.lv_ctx.widget, True, True, 0)

    def refresh_context(self):
        self.lv_ctx.clear()
        acts = core.nemo_actions()
        if acts is None:
            self.status(T('Nemo (bestandsbeheer van Linux Mint) is niet gevonden.'))
            return False
        for a in acts:
            self.lv_ctx.add([T('Aan') if a['enabled'] else T('Uit'), a['name'], a['where'], a['desc'], a['exec']], a, fg=None if a['enabled'] else '#999999')
        return False

    def context_toggle(self, on):
        sel = self.lv_ctx.selected()
        if sel:
            core.nemo_set_enabled([a['file'] for a in sel], on)
            self.refresh_context()

    # ---- Browser-extensies ----
    def build_extensions(self):
        pg = self.page(self.nb_extra, T('Browser-extensies'))
        b = self.bar()
        self.pack(b, [self.btn(T('Vernieuwen'), self.refresh_extensions, 100), self.btn(T('Verwijderen'), self.ext_delete, 110),
                      self.btn(T('Map openen'), self.ext_open, 100), self.lbl(T('Sluit de browser voordat je extensies verwijdert.'))])
        pg.pack_start(b, False, False, 0)
        self.lv_ext = LV([('Browser', 140, 's'), (T('Profiel'), 140, 's'), (T('Naam'), 330, 's'), (T('Versie'), 100, 's'), ('Id', 300, 's')])
        pg.pack_start(self.lv_ext.widget, True, True, 0)

    def refresh_extensions(self):
        def done(exts):
            self.lv_ext.clear()
            for e in exts:
                self.lv_ext.add([e['browser'], e['profile'], e['name'], e['version'], e['id']], e)
            self.status(T('%d extensies gevonden') % len(exts))
        self.bg(core.list_extensions, done)
        return False

    def ext_open(self):
        e = self.lv_ext.first()
        if e and e['path']:
            core.show_in_fm(e['path'])

    def ext_delete(self):
        sel = self.lv_ext.selected()
        if not sel or not self.confirm(T('%d extensie(s) verwijderen?') % len(sel)):
            return

        class _P:
            def __init__(s, procs): s.procs = procs
        wrapped = [(_P([e['proc']]), e) for e in sel]
        keep = self.resolve_running([w for w, _ in wrapped])
        if keep is None:
            return
        for w, e in wrapped:
            if w not in keep:
                continue
            try:
                core.remove_extension(e)
            except OSError as ex:
                self.warn(T("Kon '%s' niet verwijderen: %s") % (e['name'], ex))
        self.refresh_extensions()

    # ---- Schijfanalyse ----
    def build_disk(self):
        pg = self.page(self.nb_extra, T('Schijfanalyse'))
        b = self.bar()
        self.cmb_disk = Gtk.ComboBoxText()
        self.disk_choices = []
        self.ent_disk = self.entry(core.home(), 30)
        self.pack(b, [self.lbl(T('Schijf:')), self.cmb_disk, self.lbl(T('Map:')), self.ent_disk,
                      self.btn(T('Bladeren...'), lambda: (self._browse(self.ent_disk), self.disk_usage_update()), 100),
                      self.btn(T('Analyseren'), self.disk_run, 110), self.btn(T('Stoppen'), self.cancel.set, 90)])
        pg.pack_start(b, False, False, 0)

        u = self.bar()
        self.pb_disk = Gtk.ProgressBar()
        self.pb_disk.get_style_context().add_class('ss-usage')
        self.pb_disk.set_size_request(260, -1)
        self.pb_disk.set_valign(Gtk.Align.CENTER)
        self.lbl_usage = self.lbl('')
        self.pack(u, [self.pb_disk, self.lbl_usage])
        pg.pack_start(u, False, False, 0)

        inner = self.notebook()
        pg.pack_start(inner, True, True, 0)

        # --- Weergave 1: mappenboom ---
        tp = self.page(inner, T('Mappen'))
        paned = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        paned.set_position(420)
        self.tree_store = Gtk.TreeStore(str, str, str, GObject.TYPE_PYOBJECT)
        self.tree_view = Gtk.TreeView(model=self.tree_store)
        self.tree_view.set_enable_search(True)
        self.tree_view.set_search_column(0)
        for i, (title, xalign, expand) in enumerate([(T('Map'), 0.0, True), (T('Grootte'), 1.0, False), ('%', 1.0, False)]):
            r = Gtk.CellRendererText()
            r.set_property('xalign', xalign)
            if i == 0:
                r.set_property('ellipsize', Pango.EllipsizeMode.END)
            c = Gtk.TreeViewColumn(title, r, text=i)
            c.set_resizable(True)
            c.set_expand(expand)
            self.tree_view.append_column(c)
        self.tree_view.connect('test-expand-row', lambda v, it, path: self._tree_fill(it))
        self.tree_view.get_selection().connect('changed', lambda *_: self.dir_show_items(self._tree_selected()))
        self.tree_view.connect('focus-in-event', lambda *_: setattr(self, 'disk_focus', 'tree'))
        sw = Gtk.ScrolledWindow()
        sw.set_shadow_type(Gtk.ShadowType.IN)
        sw.add(self.tree_view)
        self.lv_dir = LV([(T('Naam'), 280, 's'), (T('Grootte'), 90, 'n'), (T('Aandeel'), 130, 'n'), ('%', 55, 'n'),
                          (T('Bestanden'), 80, 'n'), (T('Mappen'), 70, 'n'), (T('Gewijzigd'), 130, 'n')], on_activate=self.dir_activate)
        self.lv_dir.view.connect('focus-in-event', lambda *_: setattr(self, 'disk_focus', 'list'))
        paned.pack1(sw, False, False)
        paned.pack2(self.lv_dir.widget, True, False)
        tp.pack_start(paned, True, True, 0)
        tb = self.bar()
        self.lbl_dir = self.lbl('')
        self.lbl_dir.set_ellipsize(Pango.EllipsizeMode.MIDDLE)
        self.pack(tb, [self.btn(T('Map omhoog'), self.dir_up, 120), self.btn(T('Tonen in bestandsbeheer'), self.dir_show, 190),
                       self.btn(T('Naar prullenbak'), self.dir_trash, 140)])
        tb.pack_start(self.lbl_dir, True, True, 0)
        tp.pack_start(tb, False, False, 0)

        # --- Weergave 2: soorten en grote bestanden ---
        sp = self.page(inner, T('Soorten en grote bestanden'))
        paned2 = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        paned2.set_position(360)
        self.lv_dcat = LV([(T('Categorie'), 130, 's'), (T('Bestanden'), 80, 'n'), (T('Grootte'), 90, 'n'), ('%', 50, 'n')])
        self.lv_dcat.view.get_selection().set_mode(Gtk.SelectionMode.SINGLE)
        self.lv_dcat.view.get_selection().connect('changed', lambda *_: self.disk_filter())
        self.lv_dfiles = LV([(T('Bestand'), 260, 's'), (T('Grootte'), 90, 'n'), (T('Gewijzigd'), 110, 'n'), (T('Map'), 420, 's')], on_activate=self.disk_show)
        paned2.pack1(self.lv_dcat.widget, False, False)
        paned2.pack2(self.lv_dfiles.widget, True, False)
        sp.pack_start(paned2, True, True, 0)
        sb = self.bar()
        self.pack(sb, [self.btn(T('Tonen in bestandsbeheer'), self.disk_show, 190), self.btn(T('Naar prullenbak'), self.disk_trash, 140)])
        sp.pack_start(sb, False, False, 0)

        self.disk_big = []
        self.disk_root = None
        self.disk_focus = 'tree'
        self.disk_fill_choices()
        self.cmb_disk.connect('changed', self._disk_choice_changed)
        self.ent_disk.connect('activate', lambda *_: self.disk_usage_update())

    # ---- schijven en gebruik ----
    def disk_fill_choices(self):
        self.cmb_disk.remove_all()
        self.disk_choices = [core.home()]
        self.cmb_disk.append_text(T('Persoonlijke map (%s)') % core.home())
        for m in core.list_mounts():
            self.disk_choices.append(m['mount'])
            self.cmb_disk.append_text(T('%s  (%s, %s vrij van %s)') % (m['mount'], os.path.basename(m['device']), core.fmt_size(m['free']), core.fmt_size(m['total'])))
        self.cmb_disk.set_active(0)
        self.disk_usage_update()

    def _disk_choice_changed(self, cmb):
        i = cmb.get_active()
        if 0 <= i < len(self.disk_choices):
            self.ent_disk.set_text(self.disk_choices[i])
        self.disk_usage_update()

    def disk_usage_update(self):
        u = core.disk_usage(self.ent_disk.get_text().strip() or '/')
        if not u:
            self.lbl_usage.set_text('')
            self.pb_disk.set_fraction(0)
            return
        total, used, free = u
        pct = 100.0 * used / total if total else 0
        self.pb_disk.set_fraction(pct / 100.0)
        self.lbl_usage.set_text(T('%s gebruikt van %s (%d%%), %s vrij') % (core.fmt_size(used), core.fmt_size(total), round(pct), core.fmt_size(free)))

    def _browse(self, entry):
        p = self.choose(True, entry.get_text())
        if p:
            entry.set_text(p)

    # ---- scannen ----
    def disk_run(self):
        root = os.path.abspath(self.ent_disk.get_text().strip())
        if not os.path.isdir(root):
            self.warn(T('Deze map bestaat niet.'))
            return
        self.disk_usage_update()
        u = core.disk_usage(root)
        expected = u[1] if u and os.path.ismount(root) else 0

        def prog(n, total, d):
            self.status(T('Schijfanalyse... %d bestanden, %s (%s)') % (n, core.fmt_size(total), core.human_name(d)))
            if expected:
                self.progress(min(total, expected), expected)

        def work():
            return core.scan_tree(root, self.cancel, prog)

        def done(r):
            top, exts, big = r
            self.disk_root = top
            self.disk_big = big[:5000]
            # mappenboom
            self.tree_store.clear()
            it = self._tree_add(None, top)
            self.tree_view.expand_row(self.tree_store.get_path(it), False)
            self.tree_view.get_selection().select_iter(it)
            # soorten
            cats = {}
            for ext, (cnt, size) in exts.items():
                c = core.EXT_CAT.get(ext, 'Overig')
                s = cats.setdefault(c, [0, 0])
                s[0] += cnt
                s[1] += size
            total, n = top.size, top.files
            lv = self.lv_dcat
            lv.clear()
            lv.add([T('Alles'), n, core.fmt_size(total), 100], 'Alles', nums={1: n, 2: total, 3: 100})
            for c, (cnt, size) in sorted(cats.items(), key=lambda kv: -kv[1][1]):
                pct = round(100.0 * size / total, 1) if total else 0
                lv.add([T(c), cnt, core.fmt_size(size), self._pct(pct)], c, nums={1: cnt, 2: size, 3: pct})
            self.disk_filter('Alles')
            denied = self._count_denied(top)
            msg = (T('Analyse gestopt: %d bestanden, %s') if self.cancel.is_set() else T('Analyse klaar: %d bestanden, %s')) % (n, core.fmt_size(total))
            if denied:
                msg += T(' (%d mappen niet toegankelijk)') % denied
            self.status(msg)
            self.tree_view.grab_focus()
        self.tree_store.clear()
        self.lv_dir.clear()
        self.lv_dcat.clear()
        self.lv_dfiles.clear()
        self.lbl_dir.set_text('')
        self.bg(work, done)

    @staticmethod
    def _pct(p):
        s = '%.1f' % p
        return s if ss_i18n.LANG == 'en' else s.replace('.', ',')

    @staticmethod
    def _count_denied(top):
        n, stack = 0, [top]
        while stack:
            x = stack.pop()
            n += x.denied
            stack.extend(x.children)
        return n

    # ---- mappenboom ----
    def _tree_row(self, node):
        name = node.path if node.parent is None else node.name
        return [name, core.fmt_size(node.size), '' if node.parent is None else self._pct(node.pct_of_parent()), node]

    def _tree_add(self, parent_it, node):
        it = self.tree_store.append(parent_it, self._tree_row(node))
        if node.children:
            self.tree_store.append(it, ['...', '', '', None])
        return it

    def _tree_fill(self, it):
        """Vult de kinderen van een rij pas bij het uitklappen (een hele schijf heeft er tienduizenden)."""
        child = self.tree_store.iter_children(it)
        if child is None or self.tree_store[child][3] is not None:
            return False
        node = self.tree_store[it][3]
        self.tree_store.remove(child)
        for c in node.children:
            self._tree_add(it, c)
        return False

    def _tree_selected(self):
        model, it = self.tree_view.get_selection().get_selected()
        return model[it][3] if it is not None else None

    def _tree_iter_of(self, node):
        """Zoekt (en klapt waar nodig uit) de rij van een DirNode."""
        if node is None:
            return None
        chain = []
        x = node
        while x is not None:
            chain.append(x)
            x = x.parent
        chain.reverse()
        it = self.tree_store.get_iter_first()
        if it is None or self.tree_store[it][3] is not chain[0]:
            return None
        for want in chain[1:]:
            self._tree_fill(it)
            c = self.tree_store.iter_children(it)
            while c is not None and self.tree_store[c][3] is not want:
                c = self.tree_store.iter_next(c)
            if c is None:
                return None
            it = c
        return it

    def dir_select(self, node):
        it = self._tree_iter_of(node)
        if it is None:
            return
        path = self.tree_store.get_path(it)
        if path.get_depth() > 1:
            parent = path.copy()
            parent.up()
            self.tree_view.expand_to_path(parent)
        self.tree_view.get_selection().select_iter(it)
        self.tree_view.scroll_to_cell(path, None, False, 0, 0)

    def dir_show_items(self, node):
        lv = self.lv_dir
        lv.freeze()
        lv.clear()
        if node is None:
            lv.thaw()
            self.lbl_dir.set_text('')
            return
        files = []
        try:
            with os.scandir(node.path) as it:
                for e in it:
                    try:
                        if e.is_file(follow_symlinks=False):
                            st = e.stat(follow_symlinks=False)
                            files.append((st.st_size, e.path, st.st_mtime))
                    except OSError:
                        pass
        except OSError:
            pass
        files.sort(reverse=True)
        basis = max(1, node.size)
        biggest = max(1, node.children[0].size if node.children else 0, files[0][0] if files else 0)

        def row(obj, name, size, nfiles, ndirs, mtime, fg=None):
            pct = 100.0 * size / basis
            lv.add([name, core.fmt_size(size), core.text_bar(100.0 * size / biggest), self._pct(pct),
                    '' if nfiles is None else nfiles, '' if ndirs is None else ndirs,
                    time.strftime('%d-%m-%Y %H:%M', time.localtime(mtime)) if mtime else ''],
                   obj, nums={1: size, 2: size, 3: size, 4: nfiles or 0, 5: ndirs or 0, 6: mtime}, fg=fg)

        for c in node.children:
            row(c, c.name + '/', c.size, c.files, c.dirs, c.mtime, '#888888' if c.denied else None)
        limit = 1000
        for size, path, mtime in files[:limit]:
            row(('file', path, size), os.path.basename(path), size, None, None, mtime)
        if len(files) > limit:
            rest = files[limit:]
            row(None, T('... nog %d kleinere bestanden') % len(rest), sum(f[0] for f in rest), len(rest), None, 0, '#888888')
        lv.thaw()
        self.lbl_dir.set_text(T('%s: %s in %d bestanden en %d mappen') % (node.path, core.fmt_size(node.size), node.files, node.dirs))

    def dir_activate(self):
        o = self.lv_dir.first()
        if isinstance(o, core.DirNode):
            self.dir_select(o)
        elif isinstance(o, tuple):
            core.show_in_fm(o[1])

    def dir_up(self):
        node = self._tree_selected()
        if node is not None and node.parent is not None:
            self.dir_select(node.parent)

    def _dir_targets(self):
        if self.disk_focus == 'list':
            return [o for o in self.lv_dir.selected() if isinstance(o, (core.DirNode, tuple))]
        node = self._tree_selected()
        return [node] if node is not None and node.parent is not None else []

    def dir_show(self):
        t = self._dir_targets() if self.disk_focus == 'list' else [self._tree_selected()]
        if t and t[0] is not None:
            core.show_in_fm(t[0].path if isinstance(t[0], core.DirNode) else t[0][1])

    def dir_trash(self):
        targets = self._dir_targets()
        if not targets:
            return
        size = sum(t.size if isinstance(t, core.DirNode) else t[2] for t in targets)
        what = (targets[0].path if isinstance(targets[0], core.DirNode) else targets[0][1]) if len(targets) == 1 else T('%d onderdelen') % len(targets)
        if not self.confirm(T('%s (%s) naar de prullenbak verplaatsen?') % (what, core.fmt_size(size))):
            return
        current = self._tree_selected()
        done = 0
        for t in targets:
            if isinstance(t, core.DirNode):
                try:
                    core.trash(t.path)
                except Exception:  # noqa: gio/shutil kunnen van alles melden; we kijken hieronder of het gelukt is
                    pass
                if os.path.exists(t.path):
                    continue
                it = self._tree_iter_of(t)
                t.parent.children.remove(t)
                t.parent.subtract(t.size, t.files, t.dirs + 1)
                prefix = t.path + '/'
                self.disk_big = [b for b in self.disk_big if not b[1].startswith(prefix)]
                if current is t:
                    current = t.parent
                if it is not None:
                    self.tree_store.remove(it)
                done += 1
            else:
                try:
                    core.trash(t[1])
                except Exception:  # noqa
                    pass
                if os.path.exists(t[1]):
                    continue
                self._forget_file(t[1], t[2])
                done += 1
        core.log(T('Schijfanalyse: %d onderdelen naar prullenbak (%s)') % (done, core.fmt_size(size)))
        self._tree_refresh()
        self.dir_select(current)
        self.dir_show_items(current)
        self.disk_usage_update()

    def _forget_file(self, path, size=None):
        """Haalt een verwijderd bestand uit de boomtotalen en uit de lijst met grote bestanden."""
        for b in self.disk_big:
            if b[1] == path:
                size = b[0] if size is None else size
                self.disk_big.remove(b)
                break
        if size is None or self.disk_root is None:
            return
        node = self.disk_root.find(os.path.dirname(path))
        if node is not None:
            node.own_size -= size
            node.own_files -= 1
            node.subtract(size, 1, 0)

    def _tree_refresh(self):
        def walk(it):
            while it is not None:
                node = self.tree_store[it][3]
                if node is not None:
                    row = self._tree_row(node)
                    self.tree_store[it][1] = row[1]
                    self.tree_store[it][2] = row[2]
                    walk(self.tree_store.iter_children(it))
                it = self.tree_store.iter_next(it)
        walk(self.tree_store.get_iter_first())

    # ---- soorten en grote bestanden ----
    def disk_filter(self, cat=None):
        cat = cat or self.lv_dcat.first() or 'Alles'
        lv = self.lv_dfiles
        lv.freeze()
        lv.clear()
        n = 0
        for size, path, mtime in self.disk_big:
            name = os.path.basename(path)
            if cat != 'Alles' and core.category_of(name) != cat:
                continue
            lv.add([name, core.fmt_size(size), time.strftime('%d-%m-%Y', time.localtime(mtime)), core.human_name(os.path.dirname(path))], path,
                   nums={1: size, 2: mtime})
            n += 1
            if n >= 1500:
                break
        lv.thaw()

    def disk_show(self):
        p = self.lv_dfiles.first()
        if p:
            core.show_in_fm(p)

    def disk_trash(self):
        sel = self.lv_dfiles.selected()
        if not sel or not self.confirm(T('%d bestand(en) naar de prullenbak verplaatsen?') % len(sel)):
            return
        gone = []
        for p in sel:
            try:
                core.trash(p)
                gone.append(p)
            except OSError:
                pass
        self.lv_dfiles.remove_objects(gone)
        for p in gone:
            self._forget_file(p)
        self._tree_refresh()
        self.dir_show_items(self._tree_selected())

    # ---- Dubbele bestanden ----
    def build_dupes(self):
        pg = self.page(self.nb_extra, T('Dubbele bestanden'))
        b1 = self.bar()
        self.ent_dup = self.entry(core.home(), 30)
        self.spin_dup = Gtk.SpinButton.new_with_range(0, 10000000, 10)
        self.spin_dup.set_value(100)
        self.pack(b1, [self.lbl(T('Map:')), self.ent_dup, self.btn(T('Bladeren...'), lambda: self._browse(self.ent_dup), 100),
                       self.lbl(T('Min. KB:')), self.spin_dup])
        b2 = self.bar()
        self.chk_dn, self.chk_ds = self.check(T('Naam'), False), self.check(T('Grootte'), True)
        self.chk_dd, self.chk_dh = self.check(T('Datum'), False), self.check(T('Inhoud'), True)
        self.chk_dhid = self.check(T('Verborgen bestanden overslaan'), True)
        self.pack(b2, [self.lbl(T('Vergelijk op:')), self.chk_dn, self.chk_ds, self.chk_dd, self.chk_dh, self.chk_dhid,
                       self.btn(T('Zoeken'), self.dup_run, 90), self.btn(T('Stoppen'), self.cancel.set, 90)])
        pg.pack_start(b1, False, False, 0)
        pg.pack_start(b2, False, False, 0)
        self.lv_dup = LV([(T('Bestand'), 260, 's'), (T('Map'), 520, 's'), (T('Grootte'), 100, 'n'), (T('Gewijzigd'), 140, 'n')], check=True, tree=True,
                         on_activate=self.dup_show)
        pg.pack_start(self.lv_dup.widget, True, True, 0)
        b3 = self.bar()
        self.lbl_dup = self.lbl('')
        self.pack(b3, [self.btn(T('Alles behalve de eerste selecteren'), self.dup_mark, 250), self.btn(T('Selectie wissen'), lambda: self.lv_dup.set_all(False), 130),
                       self.btn(T('Geselecteerde naar prullenbak'), self.dup_trash, 220), self.btn(T('Tonen in bestandsbeheer'), self.dup_show, 190), self.lbl_dup])
        pg.pack_start(b3, False, False, 0)

    def dup_run(self):
        root = self.ent_dup.get_text().strip()
        if not os.path.isdir(root):
            self.warn(T('Deze map bestaat niet.'))
            return
        by_name, by_size, by_date, by_hash = self.chk_dn.get_active(), self.chk_ds.get_active(), self.chk_dd.get_active(), self.chk_dh.get_active()
        if not (by_name or by_size or by_date or by_hash):
            self.info(T('Kies minstens één vergelijkingscriterium.'))
            return
        minsize = int(self.spin_dup.get_value()) * 1024
        skip_hidden = self.chk_dhid.get_active()

        def work():
            groups = {}
            for path, name, st in core.walk_files(root, self.cancel, lambda k, d: self.status(T('Bestanden verzamelen... %d (%s)') % (k, d))):
                if st.st_size < max(minsize, 1):
                    continue
                if skip_hidden and ('/.' in path[len(root):] or name.startswith('.')):
                    continue
                key = ((st.st_size if (by_size or by_hash) else None), (name.lower() if by_name else None), (int(st.st_mtime) if by_date else None))
                groups.setdefault(key, []).append((path, st))
            cand = [g for g in groups.values() if len(g) > 1]
            if by_hash and not self.cancel.is_set():
                final = []
                for k, g in enumerate(cand):
                    if self.cancel.is_set():
                        break
                    self.progress(k + 1, len(cand))
                    self.status(T('Inhoud vergelijken: groep %d van %d') % (k + 1, len(cand)))
                    hashes = {}
                    for path, st in g:
                        try:
                            h = hashlib.sha256()
                            with open(path, 'rb') as f:
                                for chunk in iter(lambda: f.read(1 << 20), b''):
                                    h.update(chunk)
                            hashes.setdefault(h.hexdigest(), []).append((path, st))
                        except OSError:
                            continue
                    final += [x for x in hashes.values() if len(x) > 1]
                cand = final
            cand.sort(key=lambda g: -g[0][1].st_size * len(g))
            return cand

        def done(groups):
            lv = self.lv_dup
            lv.freeze()
            lv.clear()
            waste = 0
            for n, g in enumerate(groups[:3000], 1):
                size = g[0][1].st_size
                waste += size * (len(g) - 1)
                par = lv.add([T('Groep %d: %d x %s') % (n, len(g), core.fmt_size(size)), '', '', ''], None)
                for path, st in g:
                    lv.add([os.path.basename(path), core.human_name(os.path.dirname(path)), core.fmt_size(st.st_size),
                            time.strftime('%d-%m-%Y %H:%M', time.localtime(st.st_mtime))], path, parent=par, nums={2: st.st_size, 3: st.st_mtime})
            lv.thaw()
            lv.view.expand_all()
            self.lbl_dup.set_text(T('%d groepen met dubbele bestanden, %s te winnen') % (len(groups), core.fmt_size(waste)))
            self.status(self.lbl_dup.get_text())
        self.lv_dup.clear()
        self.bg(work, done)

    def dup_mark(self):
        st = self.lv_dup.store
        it = st.get_iter_first()
        while it is not None:
            ch, first = st.iter_children(it), True
            while ch is not None:
                st[ch][0] = not first
                first = False
                ch = st.iter_next(ch)
            st[it][0] = False
            it = st.iter_next(it)

    def dup_show(self):
        p = self.lv_dup.first()
        if p:
            core.show_in_fm(p)

    def dup_trash(self):
        sel = self.lv_dup.checked()
        if not sel:
            self.info(T('Vink eerst de bestanden aan die weg mogen.'))
            return
        st = self.lv_dup.store
        it = st.get_iter_first()
        while it is not None:
            kids = list(st[it].iterchildren())
            if kids and all(k[0] for k in kids):
                if not self.confirm(T("In '%s' zijn ALLE exemplaren geselecteerd. Toch doorgaan?") % st[it][self.lv_dup.off]):
                    return
                break
            it = st.iter_next(it)
        if not self.confirm(T('%d bestand(en) naar de prullenbak verplaatsen?') % len(sel)):
            return
        gone = []
        for p in sel:
            try:
                core.trash(p)
                gone.append(p)
            except OSError:
                pass
        self.lv_dup.remove_objects(gone)
        core.log(T('Dubbele bestanden: %d naar prullenbak') % len(gone))

    # ---- Systeemherstel (Timeshift) ----
    def build_restore(self):
        pg = self.page(self.nb_extra, T('Systeemherstel'))
        b = self.bar()
        self.pack(b, [self.btn(T('Vernieuwen'), self.refresh_restore, 100), self.btn(T('Momentopname maken'), self.restore_create, 170),
                      self.btn(T('Verwijderen'), self.restore_delete, 110), self.btn(T('Timeshift openen'), lambda: spawn(['timeshift-launcher']), 140),
                      self.lbl(T('Werkt via Timeshift. Je wordt om je wachtwoord gevraagd.'), 'ss-hint')])
        pg.pack_start(b, False, False, 0)
        self.lv_rest = LV([(T('Datum en tijd'), 160, 's'), (T('Omschrijving'), 420, 's'), (T('Soort'), 200, 's'), (T('Naam'), 200, 's')])
        pg.pack_start(self.lv_rest.widget, True, True, 0)
        self.snapshots = []

    def refresh_restore(self):
        if not core.have('timeshift'):
            self.warn(T('Timeshift is niet geïnstalleerd. Installeer het met: sudo apt install timeshift'))
            return

        def done(r):
            snaps, raw = r
            if snaps is None:
                self.warn(raw)
                return
            self.snapshots = snaps
            self.lv_rest.clear()
            for s in sorted(snaps, key=lambda x: x['name'], reverse=True):
                self.lv_rest.add([s['when'], s['desc'], s['tags'], s['name']], s)
            self.status(T('%d momentopnamen') % len(snaps) if snaps else T('Geen momentopnamen gevonden (is Timeshift al ingesteld?)'))
        self.bg(core.timeshift_list, done)

    def restore_create(self):
        if not core.have('timeshift'):
            self.warn(T('Timeshift is niet geïnstalleerd. Installeer het met: sudo apt install timeshift'))
            return
        d = self.ask_text(T('Omschrijving van de momentopname:'), T('Handmatige momentopname (Sucking Simone)'))
        if not d:
            return
        self.status(T('Momentopname maken (dit kan even duren)...'))

        def done(r):
            ok, out = r
            if not ok:
                self.warn(T('Momentopname maken is mislukt:\n%s') % out)
            self.refresh_restore()
        self.bg(lambda: core.timeshift_create(d), done)

    def restore_delete(self):
        sel = self.lv_rest.selected()
        if not sel:
            return
        newest = max(s['name'] for s in self.snapshots)
        if any(s['name'] == newest for s in sel):
            self.warn(T('De meest recente momentopname kan niet worden verwijderd (veiligheidsmaatregel).'))
            return
        if not self.confirm(T('%d momentopname(n) verwijderen?') % len(sel)):
            return

        def done(r):
            ok, out = r
            if not ok:
                self.warn(T('Verwijderen is (deels) mislukt:\n%s') % out)
            self.refresh_restore()
        self.bg(lambda: core.timeshift_delete([s['name'] for s in sel]), done)

    # ---- Schijf wissen ----
    def build_wipe(self):
        pg = self.page(self.nb_extra, T('Schijf wissen'), 10)
        pg.set_border_width(14)
        pg.pack_start(self.lbl(T('Overschrijf vrije ruimte zodat eerder verwijderde bestanden niet meer te herstellen zijn, of wis een complete schijf '
                               'die niet in gebruik is.\nLet op: bij SSD\'s is "Vrije ruimte" minder zinvol; TRIM regelt dit meestal al. '
                               'Hele schijf wissen is ONOMKEERBAAR.'), wrap=True), False, False, 0)
        self.rb_free = Gtk.RadioButton.new_with_label(None, T('Alleen vrije ruimte (bestaande bestanden blijven intact)'))
        self.rb_full = Gtk.RadioButton.new_with_label_from_widget(self.rb_free, T('Hele schijf (alleen schijven waarvan niets gekoppeld is)'))
        self.rb_free.connect('toggled', lambda *_: self.refresh_wipe())
        pg.pack_start(self.rb_free, False, False, 0)
        pg.pack_start(self.rb_full, False, False, 0)
        row = self.bar()
        self.cmb_wipe = Gtk.ComboBoxText()
        self.cmb_wipe.set_size_request(460, -1)
        self.pack(row, [self.lbl(T('Station:')), self.cmb_wipe])
        pg.pack_start(row, False, False, 0)
        row2 = self.bar()
        self.spin_pass = Gtk.SpinButton.new_with_range(1, 7, 1)
        self.spin_pass.set_value(1)
        self.pack(row2, [self.lbl(T('Aantal doorgangen:')), self.spin_pass])
        pg.pack_start(row2, False, False, 0)
        row3 = self.bar()
        self.pack(row3, [self.btn(T('Wissen starten'), self.wipe_start, 160), self.btn(T('Stations vernieuwen'), self.refresh_wipe, 160)])
        pg.pack_start(row3, False, False, 0)
        self.wipe_targets = []

    def refresh_wipe(self):
        self.cmb_wipe.remove_all()
        if self.rb_free.get_active():
            self.wipe_targets = [('free', m) for m in core.list_mounts()]
            for _, m in self.wipe_targets:
                self.cmb_wipe.append_text(T('%s  (%s, %s) - %s vrij van %s') % (m['mount'], m['device'], m['fs'], core.fmt_size(m['free']), core.fmt_size(m['total'])))
        else:
            self.wipe_targets = [('full', d) for d in core.list_disks()]
            for _, d in self.wipe_targets:
                self.cmb_wipe.append_text('%s  %s %s - %s%s' % (d['path'], d['model'], d['tran'], core.fmt_size(d['size']),
                                                               T('  [IN GEBRUIK]') if d['in_use'] else ''))
        if self.wipe_targets:
            self.cmb_wipe.set_active(0)
        return False

    def wipe_start(self):
        i = self.cmb_wipe.get_active()
        if i < 0 or i >= len(self.wipe_targets):
            return
        kind, t = self.wipe_targets[i]
        n = int(self.spin_pass.get_value())
        if kind == 'free':
            if not self.confirm(T('Vrije ruimte op %s overschrijven (%d doorgang(en))?\nDit kan lang duren. Bestaande bestanden blijven intact.') % (t['mount'], n)):
                return
            core.log(T('Vrije ruimte wissen: %s') % t['mount'])
            self.terminal(core.wipe_free_script(t['mount'], n), title=T('Vrije ruimte wissen'))
        else:
            if t['in_use']:
                self.warn(T('Deze schijf is in gebruik (er is iets van gekoppeld). Ontkoppel eerst alle partities.'))
                return
            typed = self.ask_text(T('ALLE GEGEVENS op %s (%s, %s) worden onherroepelijk vernietigd.\n\nTyp de schijfnaam (%s) ter bevestiging:') %
                                  (t['path'], t['model'] or T('onbekend model'), core.fmt_size(t['size']), t['name']))
            if (typed or '').strip() != t['name']:
                self.info(T('Geannuleerd.'))
                return
            core.log(T('Hele schijf wissen: %s (%d doorgangen)') % (t['path'], n))
            self.terminal(core.wipe_disk_script(t['path'], n), title=T('Schijf wissen'))

    # =================================================================
    #  Tab: Opties
    # =================================================================
    def build_options(self):
        pg = self.page(self.nb, T('Opties'), 8)
        pg.set_border_width(14)
        self.chk_age = self.check(T('Tijdelijke bestanden alleen verwijderen als ze ouder zijn dan 24 uur (aanbevolen)'), self.opt['age_filter'])
        self.chk_secure = self.check(T('Veilig verwijderen: bestanden eerst overschrijven met nullen (trager)'), self.opt['secure'])
        self.chk_snap = self.check(T('Timeshift-momentopname maken voordat restanten worden opgeruimd'), self.opt['snapshot_before_fix'])
        self.chk_auto = self.check(T('Geopende browsers/apps automatisch sluiten bij opschonen (zonder te vragen)'), self.opt['auto_close'])
        for c in (self.chk_age, self.chk_secure, self.chk_snap, self.chk_auto):
            c.connect('toggled', lambda *_: self.sync_options())
            pg.pack_start(c, False, False, 0)
        lr = self.bar()
        lr.set_margin_top(10)
        self.cmb_lang = Gtk.ComboBoxText()
        self.lang_codes = ['auto', 'nl', 'en']
        for name in (T('Automatisch (systeemtaal)'), 'Nederlands', 'English'):
            self.cmb_lang.append_text(name)
        cur = self.opt.get('lang', 'auto')
        self.cmb_lang.set_active(self.lang_codes.index(cur) if cur in self.lang_codes else 0)
        self.cmb_lang.connect('changed', lambda *_: self.on_lang_changed())
        self.btn_restart = self.btn(T('Nu herstarten'), self.restart, 140)
        self.btn_restart.set_no_show_all(True)
        self.pack(lr, [self.lbl(T('Taal / Language:')), self.cmb_lang, self.btn_restart])
        pg.pack_start(lr, False, False, 0)
        l = self.lbl(T('Uitsluitingen (deze mappen/bestanden worden nooit opgeschoond):'))
        l.set_margin_top(14)
        pg.pack_start(l, False, False, 0)
        self.lv_excl = LV([(T('Pad'), 640, 's')])
        self.lv_excl.view.set_headers_visible(False)
        self.lv_excl.widget.set_size_request(660, 170)
        self.lv_excl.widget.set_hexpand(False)
        self.lv_excl.widget.set_vexpand(False)
        for e in self.opt['exclusions']:
            self.lv_excl.add([e], e)
        pg.pack_start(self.lv_excl.widget, False, False, 0)
        b = self.bar()
        self.pack(b, [self.btn(T('Map toevoegen...'), lambda: self.excl_add(True), 140), self.btn(T('Bestand toevoegen...'), lambda: self.excl_add(False), 150),
                      self.btn(T('Verwijderen'), self.excl_remove, 110)])
        pg.pack_start(b, False, False, 0)
        b2 = self.bar()
        b2.set_margin_top(14)
        logf = os.path.join(core.data_dir(), 'logboek.txt')
        self.pack(b2, [self.btn(T('Logboek openen'), lambda: (core.log(T('Logboek geopend')) if not os.path.exists(logf) else None, core.open_path(logf)), 140),
                       self.btn(T('Back-upmap openen'), lambda: core.open_path(core.backup_root()), 150)])
        pg.pack_start(b2, False, False, 0)
        about = self.lbl(T('%s %s - geen account, geen licentie, geen telemetrie, geen advertenties.\nInstellingen: %s') %
                         (APP, VERSION, core.human_name(SETTINGS)), 'ss-hint')
        about.set_margin_top(14)
        pg.pack_start(about, False, False, 0)

    def on_lang_changed(self):
        i = self.cmb_lang.get_active()
        if 0 <= i < len(self.lang_codes):
            self.opt['lang'] = self.lang_codes[i]
            self.save_settings()
            self.btn_restart.show()
            self.status(T('De nieuwe taal wordt gebruikt na een herstart.'))

    def restart(self):
        if self.busy and not self.confirm(T('Er loopt nog een taak. Toch herstarten?')):
            return
        self.on_close()
        os.execv(sys.executable, [sys.executable, os.path.abspath(__file__)])

    def excl_add(self, folder):
        p = self.choose(folder, core.home())
        if p:
            self.lv_excl.add([p], p)
            self.sync_options()

    def excl_remove(self):
        self.lv_excl.remove_objects(self.lv_excl.selected())
        self.sync_options()

    def sync_options(self):
        if not hasattr(self, 'chk_age'):
            return
        self.opt['age_filter'] = self.chk_age.get_active()
        self.opt['secure'] = self.chk_secure.get_active()
        self.opt['snapshot_before_fix'] = self.chk_snap.get_active()
        self.opt['auto_close'] = self.chk_auto.get_active()
        self.opt['exclusions'] = self.lv_excl.objects()


def main():
    ss_i18n.set_lang(ss_i18n.detect())
    if os.geteuid() == 0:
        print(T('Start Sucking Simone als gewone gebruiker (zonder sudo). Voor systeemonderdelen wordt zelf om je wachtwoord gevraagd.'))
        d = Gtk.MessageDialog(message_type=Gtk.MessageType.WARNING, buttons=Gtk.ButtonsType.OK, text=APP)
        d.format_secondary_text(T('Start Sucking Simone als gewone gebruiker, dus niet met sudo.\n'
                                'Voor systeemonderdelen vraagt het programma zelf om je wachtwoord.'))
        d.run()
        sys.exit(1)
    GLib.set_prgname('suckingsimone')
    GLib.set_application_name(APP)
    App()
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    Gtk.main()


if __name__ == '__main__':
    main()
