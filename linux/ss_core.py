#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Sucking Simone voor Linux - kernlogica (zonder GUI)

Dit bestand bevat alle logica: wat er opgeschoond wordt, hoe pakketten,
updates, opstartitems enz. worden uitgelezen. De GUI (suckingsimone.py)
gebruikt deze functies.

Systeemonderdelen (apt-cache, logboeken, ...) worden opgeschoond door dit
bestand met beheerdersrechten te starten via pkexec:
    pkexec python3 ss_core.py --root-clean '<json>'
In die modus worden UITSLUITEND de vooraf gedefinieerde systeemonderdelen
uitgevoerd; er worden geen paden of opdrachten van buitenaf geaccepteerd.
"""

import ast
import glob
import json
import os
import pwd
import re
import shlex
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from urllib.parse import quote, unquote, urlparse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ss_i18n  # noqa: E402
from ss_i18n import T  # noqa: E402

APP_ID = 'suckingsimone'
HERE = os.path.dirname(os.path.abspath(__file__))
ENV_C = dict(os.environ, LC_ALL='C', LANG='C', LANGUAGE='C')


# =====================================================================
#  Algemene hulpfuncties
# =====================================================================
def home():
    return os.path.expanduser('~')


def data_dir():
    d = os.path.join(os.environ.get('XDG_DATA_HOME') or os.path.join(home(), '.local', 'share'), APP_ID)
    os.makedirs(os.path.join(d, 'back-ups'), exist_ok=True)
    return d


def config_dir():
    d = os.path.join(os.environ.get('XDG_CONFIG_HOME') or os.path.join(home(), '.config'), APP_ID)
    os.makedirs(d, exist_ok=True)
    return d


def backup_root():
    return os.path.join(data_dir(), 'back-ups')


def log(text):
    try:
        with open(os.path.join(data_dir(), 'logboek.txt'), 'a', encoding='utf-8') as f:
            f.write(time.strftime('%Y-%m-%d %H:%M:%S') + '  ' + text + '\n')
    except OSError:
        pass


def fmt_size(b):
    if b is None or b < 0:
        return '-'
    for unit, f in (('TB', 1 << 40), ('GB', 1 << 30), ('MB', 1 << 20), ('KB', 1 << 10)):
        if b >= f:
            val = b / f
            txt = ('%.2f' % val) if unit in ('TB', 'GB') else ('%.1f' % val) if unit == 'MB' else ('%.0f' % val)
            return (txt if ss_i18n.LANG == 'en' else txt.replace('.', ',')) + ' ' + unit
    return '%d B' % b


def parse_human_size(s):
    """'1.2 GB' / '512,0 kB' -> bytes (voor sorteren)."""
    m = re.match(r'\s*([\d.,]+)\s*([kKMGT]?i?B)?', s or '')
    if not m:
        return 0
    num = float(m.group(1).replace(',', '.'))
    unit = (m.group(2) or 'B').upper().replace('I', '')
    mult = {'B': 1, 'KB': 1 << 10, 'MB': 1 << 20, 'GB': 1 << 30, 'TB': 1 << 40}.get(unit, 1)
    return int(num * mult)


def run(cmd, timeout=120, root_env=False):
    """Voert een opdracht uit (Engelse uitvoer) en geeft (returncode, stdout) terug."""
    try:
        p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                           env=ENV_C, timeout=timeout, text=True, errors='replace')
        return p.returncode, p.stdout
    except (OSError, subprocess.SubprocessError):
        return -1, ''


def have(cmd):
    return shutil.which(cmd) is not None


def has_magic(p):
    return any(c in p for c in '*?[')


def expand(pattern):
    """Breidt een patroon uit. 'map/*' = inhoud van map (incl. verborgen bestanden)."""
    p = os.path.expandvars(os.path.expanduser(pattern))
    if p.endswith('/*'):
        base = p[:-2]
        parents = glob.glob(base) if has_magic(base) else [base]
        out = []
        for par in parents:
            try:
                out.extend(os.path.join(par, n) for n in os.listdir(par))
            except OSError:
                pass
        return out
    if has_magic(p):
        return glob.glob(p)
    return [p] if os.path.lexists(p) else []


def is_excluded(path, exclusions):
    for e in exclusions or ():
        e = e.rstrip('/')
        if e and (path == e or path.startswith(e + '/')):
            return True
    return False


def human_name(path):
    return path.replace(home(), '~', 1) if path.startswith(home()) else path


# =====================================================================
#  OPSCHONEN - definitie van onderdelen
# =====================================================================
class Item:
    def __init__(self, cat, name, paths=(), default=True, procs=(), age=0, age_opt=False,
                 root=False, action=None, measure=None, warn=None, owner_only=False, gui=None):
        self.key = '%s|%s' % (cat, name)
        self.cat, self.name, self.paths = cat, name, list(paths)
        self.default, self.procs = default, list(procs)
        self.age, self.age_opt = age, age_opt          # age_opt: alleen als de optie 'ouder dan 24 uur' aan staat
        self.root, self.action, self.measure = root, action, measure
        self.warn, self.owner_only, self.gui = warn, owner_only, gui


def any_exists(paths):
    for p in paths:
        x = os.path.expandvars(os.path.expanduser(p))
        probe = x[:-2] if x.endswith('/*') else os.path.dirname(x)
        if probe and (glob.glob(probe) if has_magic(probe) else os.path.exists(probe)):
            return True
    return False


def join_rel(roots, rels):
    return [r.rstrip('/') + '/' + x for r in roots for x in rels]


# ---- speciale acties voor systeemonderdelen ----
def act_apt_clean(it, opts):
    run(['apt-get', 'clean'], timeout=600)


def measure_autoremove(it, opts):
    rc, out = run(['apt-get', '-s', 'autoremove'], timeout=120)
    n = len([l for l in out.splitlines() if l.startswith('Remv ')])
    return {'bytes': -1, 'files': n, 'failed': 0, 'status': T('%d pakket(ten) worden verwijderd') % n}


def act_autoremove(it, opts):
    run(['apt-get', 'autoremove', '--purge', '-y'], timeout=1800)


def act_journal(it, opts):
    run(['journalctl', '--vacuum-time=14d'], timeout=600)


def act_dns(it, opts):
    if have('resolvectl'):
        run(['resolvectl', 'flush-caches'])
    elif have('systemd-resolve'):
        run(['systemd-resolve', '--flush-caches'])


def disabled_snaps():
    rc, out = run(['snap', 'list', '--all'])
    res = []
    for l in out.splitlines()[1:]:
        parts = l.split()
        if len(parts) >= 3 and 'disabled' in l.split(None, 5)[-1]:
            res.append((parts[0], parts[2]))
    return res


def measure_snaps(it, opts):
    tot, n = 0, 0
    for name, rev in disabled_snaps():
        n += 1
        try:
            tot += os.path.getsize('/var/lib/snapd/snaps/%s_%s.snap' % (name, rev))
        except OSError:
            pass
    return {'bytes': tot, 'files': n, 'failed': 0, 'status': T('Wordt opgeschoond')}


def act_snaps(it, opts):
    for name, rev in disabled_snaps():
        run(['snap', 'remove', name, '--revision=' + rev], timeout=600)


def act_flatpak_unused(it, opts):
    run(['flatpak', 'uninstall', '--unused', '-y', '--noninteractive'], timeout=1800)


def build_items(h=None):
    """Bouwt de lijst met opschoononderdelen. h = persoonlijke map."""
    h = h or home()
    items = []

    def add(*a, detect=False, **kw):
        it = Item(*a, **kw)
        if detect and not any_exists(it.paths):
            return
        items.append(it)

    hp = lambda p: p.replace('~', h, 1) if p.startswith('~') else p

    # ---- Systeem (beheerdersrechten) ----
    S = 'Systeem'
    add(S, 'APT-pakketcache', ['/var/cache/apt/archives/*.deb', '/var/cache/apt/archives/partial/*'], root=True, action=act_apt_clean)
    add(S, 'Overbodige pakketten (autoremove)', [], default=False, root=True, action=act_autoremove, measure=measure_autoremove,
        warn='Hiermee worden pakketten verwijderd die niet meer nodig zijn (zoals oude kernels en losse afhankelijkheden). Controleer zo nodig eerst met "Analyseren" hoeveel het er zijn.')
    add(S, 'Systeemlogboek (journal, ouder dan 14 dagen)', ['/var/log/journal/*/*@*.journal', '/var/log/journal/*/*.journal~'], root=True, age=24 * 14, action=act_journal)
    add(S, 'Oude logbestanden', ['/var/log/*.gz', '/var/log/*/*.gz', '/var/log/*.[0-9]', '/var/log/*/*.[0-9]', '/var/log/*.old'], root=True)
    add(S, 'Crashrapporten', ['/var/crash/*'], root=True)
    add(S, 'Tijdelijke systeembestanden (/var/tmp, ouder dan 7 dagen)', ['/var/tmp/*'], default=False, root=True, age=24 * 7)
    add(S, 'DNS-cache', [], root=True, action=act_dns)
    if have('snap'):
        add(S, 'Oude Snap-versies', [], root=True, action=act_snaps, measure=measure_snaps)
    if have('flatpak'):
        add(S, 'Ongebruikte Flatpak-onderdelen', [], action=act_flatpak_unused)

    # ---- Gebruiker ----
    U = 'Gebruiker'
    add(U, 'Prullenbak legen', [hp('~/.local/share/Trash/files/*'), hp('~/.local/share/Trash/info/*'), hp('~/.local/share/Trash/expunged/*')])
    add(U, 'Miniaturencache', [hp('~/.cache/thumbnails/*')])
    add(U, 'Tijdelijke bestanden (eigen bestanden in /tmp)', ['/tmp/*'], age=24, age_opt=True, owner_only=True)
    add(U, 'Oude sessiefoutlogs', [hp('~/.xsession-errors.old'), hp('~/.cache/*.log.old')])
    add(U, 'Recent gebruikte bestanden', [hp('~/.local/share/recently-used.xbel')], default=False)
    add(U, 'Klembord', [], default=False, gui='clipboard')
    add(U, 'Volledige gebruikerscache (~/.cache)', [hp('~/.cache/*')], default=False,
        warn='Dit leegt de complete cache van al je programma\'s. Dat is veilig, maar programma\'s kunnen de eerste keer daarna trager starten. Sluit eerst je programma\'s.')

    # ---- Browsers (Chromium-familie) ----
    chromium = [
        ('Google Chrome',  ['~/.config/google-chrome'],               ['~/.cache/google-chrome'],               ['chrome'],   False),
        ('Chromium',       ['~/.config/chromium', '~/snap/chromium/common/chromium'], ['~/.cache/chromium', '~/snap/chromium/common/.cache/chromium'], ['chromium'], False),
        ('Microsoft Edge', ['~/.config/microsoft-edge'],              ['~/.cache/microsoft-edge'],              ['msedge'],   False),
        ('Brave',          ['~/.config/BraveSoftware/Brave-Browser'], ['~/.cache/BraveSoftware/Brave-Browser'], ['brave'],    False),
        ('Vivaldi',        ['~/.config/vivaldi'],                     ['~/.cache/vivaldi'],                     ['vivaldi'],  False),
        ('Opera',          ['~/.config/opera'],                       ['~/.cache/opera'],                       ['opera'],    True),
    ]
    msg_cookies = 'Door cookies te verwijderen word je op (bijna) alle websites uitgelogd.'
    msg_session = 'Je open tabbladen worden bij de volgende start niet meer hersteld.'
    for name, cfgs, caches, procs, single in chromium:
        cfgs = [hp(c) for c in cfgs]; caches = [hp(c) for c in caches]
        if not any(os.path.isdir(c) for c in cfgs + caches):
            continue
        if single:
            proots = cfgs + caches
        else:
            proots = [c + '/*' for c in cfgs + caches]
        add(name, 'Internetcache', join_rel(proots, ['Cache/*', 'Code Cache/*', 'GPUCache/*', 'Service Worker/CacheStorage/*',
                                                     'Service Worker/ScriptCache/*', 'DawnCache/*', 'DawnGraphiteCache/*', 'DawnWebGPUCache/*']), procs=procs)
        add(name, 'Geschiedenis en downloadlijst', join_rel(proots, ['History', 'History-journal', 'Visited Links', 'Top Sites', 'Top Sites-journal', 'Shortcuts', 'Shortcuts-journal']), default=False, procs=procs)
        add(name, 'Cookies', join_rel(proots, ['Cookies', 'Cookies-journal', 'Network/Cookies', 'Network/Cookies-journal']), default=False, procs=procs, warn=msg_cookies)
        add(name, 'Sessie (open tabbladen)', join_rel(proots, ['Sessions/*', 'Current Session', 'Current Tabs', 'Last Session', 'Last Tabs']), default=False, procs=procs, warn=msg_session)

    # ---- Firefox (deb, snap, flatpak) ----
    ff_prof = [hp('~/.mozilla/firefox/*'), hp('~/snap/firefox/common/.mozilla/firefox/*'), hp('~/.var/app/org.mozilla.firefox/.mozilla/firefox/*')]
    ff_cache = [hp('~/.cache/mozilla/firefox/*'), hp('~/snap/firefox/common/.cache/mozilla/firefox/*'), hp('~/.var/app/org.mozilla.firefox/cache/mozilla/firefox/*')]
    if any(glob.glob(p) for p in ff_prof + ff_cache):
        F = 'Mozilla Firefox'
        add(F, 'Internetcache', join_rel(ff_cache + ff_prof, ['cache2/*', 'startupCache/*', 'thumbnails/*', 'shader-cache/*']), procs=['firefox'])
        add(F, 'Cookies', join_rel(ff_prof, ['cookies.sqlite', 'cookies.sqlite-wal', 'cookies.sqlite-shm']), default=False, procs=['firefox'], warn=msg_cookies)
        add(F, 'Formuliergeschiedenis', join_rel(ff_prof, ['formhistory.sqlite']), default=False, procs=['firefox'])
        add(F, 'Sessie (open tabbladen)', join_rel(ff_prof, ['sessionstore.jsonlz4', 'sessionstore-backups/*']), default=False, procs=['firefox'], warn=msg_session)

    # ---- Toepassingen (alleen als aanwezig) ----
    A = 'Toepassingen'
    add(A, 'Thunderbird (cache)', [hp('~/.cache/thunderbird/*/cache2/*')], procs=['thunderbird'], detect=True)
    add(A, 'Spotify (cache)', [hp('~/.cache/spotify/*'), hp('~/snap/spotify/common/.cache/spotify/*')], procs=['spotify'], detect=True)
    add(A, 'Discord (cache)', [hp('~/.config/discord/Cache/*'), hp('~/.config/discord/Code Cache/*'), hp('~/.config/discord/GPUCache/*')], procs=['discord', 'Discord'], detect=True)
    add(A, 'Visual Studio Code (cache)', [hp('~/.config/Code/Cache/*'), hp('~/.config/Code/CachedData/*'), hp('~/.config/Code/Code Cache/*'), hp('~/.config/Code/GPUCache/*'), hp('~/.config/Code/logs/*')], procs=['code'], detect=True)
    add(A, 'Steam (webcache)', [hp('~/.local/share/Steam/config/htmlcache/*'), hp('~/.steam/steam/appcache/httpcache/*')], procs=['steam', 'steamwebhelper'], detect=True)
    add(A, 'pip (Python-cache)', [hp('~/.cache/pip/*')], detect=True)
    add(A, 'npm (Node-cache)', [hp('~/.npm/_cacache/*')], detect=True)
    add(A, 'Yarn (cache)', [hp('~/.cache/yarn/*')], detect=True)
    add(A, 'Flatpak-apps (cache)', [hp('~/.var/app/*/cache/*')], default=False, detect=True)
    return items


# =====================================================================
#  OPSCHONEN - engine
# =====================================================================
def collect(it, opts):
    """Verzamelt de bestanden van een onderdeel: (bestanden [(pad, grootte)], mappen)."""
    excl = opts.get('exclusions') or []
    hours = it.age if (it.age and (not it.age_opt or opts.get('age_filter', True))) else 0
    if it.age_opt and not hours:
        hours = 1   # ook zonder leeftijdsfilter: nooit bestanden van het afgelopen uur (die zijn vaak nog in gebruik)
    cut = time.time() - hours * 3600 if hours else None
    uid = os.getuid()
    files, dirs, seen = [], [], set()

    def ok(path, st):
        if not (stat.S_ISREG(st.st_mode) or stat.S_ISLNK(st.st_mode)):
            return False
        if cut and st.st_mtime > cut:
            return False
        if it.owner_only and st.st_uid != uid:
            return False
        if excl and is_excluded(path, excl):
            return False
        return path not in seen

    for pat in it.paths:
        for t in expand(pat):
            if is_excluded(t, excl):
                continue
            try:
                st = os.lstat(t)
            except OSError:
                continue
            if stat.S_ISDIR(st.st_mode):
                if it.owner_only and st.st_uid != uid:
                    continue
                dirs.append(t)
                for root, dn, fn in os.walk(t):
                    for n in fn + [d for d in dn if os.path.islink(os.path.join(root, d))]:
                        fp = os.path.join(root, n)
                        try:
                            s2 = os.lstat(fp)
                        except OSError:
                            continue
                        if ok(fp, s2):
                            seen.add(fp)
                            files.append((fp, s2.st_size if stat.S_ISREG(s2.st_mode) else 0))
            elif ok(t, st):
                seen.add(t)
                files.append((t, st.st_size if stat.S_ISREG(st.st_mode) else 0))
    return files, dirs


def secure_overwrite(path, size):
    try:
        with open(path, 'r+b', buffering=0) as f:
            buf = b'\0' * 65536
            left = size
            while left > 0:
                n = min(left, 65536)
                f.write(buf[:n])
                left -= n
            os.fsync(f.fileno())
    except OSError:
        pass


def remove_empty_dirs(d):
    for root, dn, fn in os.walk(d, topdown=False):
        for n in dn:
            p = os.path.join(root, n)
            if not os.path.islink(p):
                try:
                    os.rmdir(p)
                except OSError:
                    pass
    try:
        os.rmdir(d)
    except OSError:
        pass


def analyze_item(it, opts):
    if it.measure:
        return it.measure(it, opts)
    if not it.paths:
        return {'bytes': -1, 'files': None, 'failed': 0, 'status': T('Wordt uitgevoerd')}
    files, _ = collect(it, opts)
    return {'bytes': sum(s for _, s in files), 'files': len(files), 'failed': 0, 'status': T('Wordt opgeschoond')}


def remove_files(it, opts):
    files, dirs = collect(it, opts)
    b = n = fail = 0
    for p, s in files:
        try:
            if opts.get('secure') and s > 0 and not os.path.islink(p):
                secure_overwrite(p, s)
            os.remove(p)
            b += s
            n += 1
        except OSError:
            fail += 1
    for d in dirs:
        remove_empty_dirs(d)
    st = (T('%d overgeslagen (in gebruik/geen rechten)') % fail) if fail else T('Opgeschoond')
    return {'bytes': b, 'files': n, 'failed': fail, 'status': st}


def clean_item(it, opts):
    try:
        if it.action:
            pre = analyze_item(it, opts) if (it.paths or it.measure) else None
            it.action(it, opts)
            if pre and pre.get('bytes', -1) >= 0 and it.paths:
                post = analyze_item(it, opts)
                return {'bytes': max(0, pre['bytes'] - post['bytes']), 'files': max(0, (pre['files'] or 0) - (post['files'] or 0)),
                        'failed': 0, 'status': T('Uitgevoerd')}
            if pre:
                return dict(pre, status=T('Uitgevoerd'))
            return {'bytes': -1, 'files': None, 'failed': 0, 'status': T('Uitgevoerd')}
        return remove_files(it, opts)
    except Exception as e:  # noqa
        return {'bytes': -1, 'files': None, 'failed': 1, 'status': T('Fout: %s') % e}


def run_root_clean(keys, opts):
    """Start de systeemonderdelen met pkexec. Geeft {key: resultaat} of {'_error': tekst} terug."""
    if not have('pkexec'):
        return {'_error': T('pkexec ontbreekt; installeer het pakket "policykit-1" of "pkexec".')}
    arg = json.dumps({'keys': keys, 'lang': ss_i18n.LANG, 'opts': {'secure': bool(opts.get('secure')), 'exclusions': list(opts.get('exclusions') or [])}})
    try:
        p = subprocess.run(['pkexec', sys.executable, os.path.abspath(__file__), '--root-clean', arg],
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=7200)
    except (OSError, subprocess.SubprocessError) as e:
        return {'_error': str(e)}
    if p.returncode in (126, 127):
        return {'_error': T('Geen toestemming gekregen (wachtwoord geannuleerd).')}
    res = {}
    for line in p.stdout.splitlines():
        try:
            d = json.loads(line)
            res[d['key']] = d['result']
        except (ValueError, KeyError):
            pass
    if not res and p.returncode != 0:
        res['_error'] = (p.stderr or T('Onbekende fout')).strip()[-300:]
    return res


def root_clean_main(arg):
    """Draait als root. Voert alleen vooraf gedefinieerde systeemonderdelen uit."""
    data = json.loads(arg)
    ss_i18n.set_lang(data.get('lang', 'nl'))
    opts = {'secure': bool(data.get('opts', {}).get('secure')), 'exclusions': [str(x) for x in data.get('opts', {}).get('exclusions', [])],
            'age_filter': True}
    items = {i.key: i for i in build_items('/root') if i.root}
    for k in data.get('keys', []):
        it = items.get(k)
        if not it:
            continue
        r = clean_item(it, opts)
        print(json.dumps({'key': k, 'result': r}), flush=True)


# ---- lopende programma's ----
def running_procs(names):
    """Geeft [(pid, comm, gezochte naam)] van eigen processen waarvan de naam overeenkomt."""
    wanted = [n.lower() for n in names]
    uid = os.getuid()
    res = []
    for pid in os.listdir('/proc'):
        if not pid.isdigit():
            continue
        try:
            if os.stat('/proc/' + pid).st_uid != uid:
                continue
            with open('/proc/%s/comm' % pid) as f:
                comm = f.read().strip().lower()
        except OSError:
            continue
        for n in wanted:
            if comm == n or comm.startswith(n + '-'):
                res.append((int(pid), comm, n))
                break
    return res


# =====================================================================
#  RESTANTEN (de Linux-tegenhanger van "Register")
# =====================================================================
def _desktop_entry(path):
    d = {}
    sec = None
    try:
        with open(path, encoding='utf-8', errors='replace') as f:
            for line in f:
                s = line.strip()
                if s.startswith('['):
                    sec = s
                    continue
                if sec in ('[Desktop Entry]', '[Nemo Action]') and '=' in s and not s.startswith('#'):
                    k, v = s.split('=', 1)
                    d.setdefault(k.strip(), v.strip())
    except OSError:
        pass
    return d


def desktop_name(d):
    lang = (os.environ.get('LANG') or 'nl').split('.')[0]
    for k in ('Name[%s]' % lang, 'Name[%s]' % lang.split('_')[0], 'Name'):
        if d.get(k):
            return d[k].lstrip('_')
    return ''


def _prog_exists(cmd):
    if not cmd:
        return True
    if '/' in cmd:
        return os.path.exists(cmd)
    extra = ':/snap/bin:/usr/games:/usr/local/games:' + os.path.join(home(), '.local', 'bin')
    return shutil.which(cmd, path=(os.environ.get('PATH', '') + extra)) is not None


def desktop_target_missing(path):
    """Geeft het ontbrekende programma terug, of None als alles klopt."""
    d = _desktop_entry(path)
    if d.get('Type', 'Application') != 'Application':
        return None
    te = d.get('TryExec')
    if te and not _prog_exists(os.path.expanduser(te)):
        return te
    ex = d.get('Exec')
    if not ex:
        return None
    try:
        toks = shlex.split(ex)
    except ValueError:
        return None
    toks = [t for t in toks if not re.match(r'^%[a-zA-Z]$', t)]
    while toks and (toks[0] == 'env' or re.match(r'^[A-Za-z_][A-Za-z0-9_]*=', toks[0])):
        toks.pop(0)
    if not toks:
        return None
    cmd = toks[0]
    if cmd in ('sh', 'bash', 'dash', 'zsh'):
        return None
    if not _prog_exists(cmd):
        return cmd
    if os.path.basename(cmd) == 'flatpak' and 'run' in toks:
        rest = [t for t in toks[toks.index('run') + 1:] if not t.startswith('-')]
        if rest:
            app = rest[0]
            if not (os.path.isdir(os.path.join(home(), '.local/share/flatpak/app', app)) or os.path.isdir('/var/lib/flatpak/app/' + app)):
                return 'flatpak-app ' + app
    return None


def desktop_dir():
    rc, out = run(['xdg-user-dir', 'DESKTOP']) if have('xdg-user-dir') else (1, '')
    d = out.strip() if rc == 0 and out.strip() else os.path.join(home(), 'Desktop')
    return d if d != home() else os.path.join(home(), 'Desktop')


def issue(cat, problem, data, location, kind, target):
    return {'cat': cat, 'problem': problem, 'data': data, 'location': location, 'kind': kind, 'target': target}


def scan_dpkg_rc():
    rc, out = run(['dpkg-query', '-W', '-f=${db:Status-Abbrev}\t${binary:Package}\n'])
    res = []
    for l in out.splitlines():
        if l.startswith('rc'):
            pkg = l.split('\t', 1)[-1].strip()
            res.append(issue(T('Pakketten'), T('Configuratieresten van verwijderd pakket'), pkg, 'dpkg', 'dpkg_rc', pkg))
    return res


def _scan_desktop_dir(d, cat, label):
    res = []
    for p in sorted(glob.glob(os.path.join(d, '*.desktop'))):
        miss = desktop_target_missing(p)
        if miss:
            res.append(issue(cat, T('%s verwijst naar ontbrekend programma') % label, miss, human_name(p), 'move', p))
    return res


def scan_menu_desktop():
    return _scan_desktop_dir(os.path.join(home(), '.local/share/applications'), T('Menu'), T('Menu-item'))


def scan_desktop_shortcuts():
    return _scan_desktop_dir(desktop_dir(), T('Bureaublad'), T('Snelkoppeling'))


def scan_autostart_broken():
    return _scan_desktop_dir(os.path.join(home(), '.config/autostart'), T('Opstarten'), T('Opstartitem'))


XBEL_NS = {'bookmark': 'http://www.freedesktop.org/standards/desktop-bookmarks',
           'mime': 'http://www.freedesktop.org/standards/shared-mime-info'}


def scan_recent():
    path = os.path.join(home(), '.local/share/recently-used.xbel')
    res = []
    try:
        root = ET.parse(path).getroot()
    except (OSError, ET.ParseError):
        return res
    for bm in root.findall('bookmark'):
        href = bm.get('href', '')
        if href.startswith('file://'):
            fp = unquote(urlparse(href).path)
            if not os.path.exists(fp):
                res.append(issue(T('Recente bestanden'), T('Bestand bestaat niet meer'), human_name(fp), '~/.local/share/recently-used.xbel', 'recent', href))
    return res


SKIP_LINKS = {'lock', '.parentlock', 'SingletonLock', 'SingletonCookie', 'SingletonSocket'}


def scan_broken_symlinks(max_depth=6):
    res = []
    h = home()
    base_depth = h.rstrip('/').count('/')
    for root, dn, fn in os.walk(h):
        depth = root.count('/') - base_depth
        dn[:] = [d for d in dn if not d.startswith('.') and depth < max_depth and not os.path.islink(os.path.join(root, d)) and d != 'snap']
        try:
            entries = os.listdir(root)
        except OSError:
            continue
        for n in entries:
            p = os.path.join(root, n)
            if n in SKIP_LINKS or not os.path.islink(p):
                continue
            if not os.path.exists(p):
                res.append(issue(T('Koppelingen'), T('Kapotte symbolische koppeling'), os.readlink(p), human_name(p), 'move', p))
    return res


RESIDUE_CHECKS = [
    ('Configuratieresten van verwijderde pakketten', scan_dpkg_rc, True),
    ('Kapotte menu-items', scan_menu_desktop, True),
    ('Kapotte bureaubladsnelkoppelingen', scan_desktop_shortcuts, True),
    ('Kapotte opstartitems', scan_autostart_broken, True),
    ('Recente bestanden die niet meer bestaan', scan_recent, True),
    ('Kapotte symbolische koppelingen (persoonlijke map)', scan_broken_symlinks, False),
]


def new_backup_dir(prefix):
    d = os.path.join(backup_root(), '%s-%s' % (prefix, time.strftime('%Y%m%d-%H%M%S')))
    os.makedirs(d, exist_ok=True)
    return d


def _write_manifest(bdir, entries):
    mf = os.path.join(bdir, 'manifest.json')
    old = []
    if os.path.exists(mf):
        try:
            old = json.load(open(mf, encoding='utf-8'))
        except ValueError:
            old = []
    with open(mf, 'w', encoding='utf-8') as f:
        json.dump(old + entries, f, indent=1)


def move_to_backup(paths, bdir):
    entries, ok, fail = [], 0, 0
    for i, p in enumerate(paths):
        stored = '%04d_%s' % (i, os.path.basename(p))
        try:
            shutil.move(p, os.path.join(bdir, stored))
            entries.append({'orig': p, 'stored': stored, 'kind': 'move'})
            ok += 1
        except OSError:
            fail += 1
    _write_manifest(bdir, entries)
    return ok, fail


def fix_recent(hrefs, bdir):
    path = os.path.join(home(), '.local/share/recently-used.xbel')
    try:
        shutil.copy2(path, os.path.join(bdir, 'recently-used.xbel'))
        _write_manifest(bdir, [{'orig': path, 'stored': 'recently-used.xbel', 'kind': 'copy'}])
        for p, u in XBEL_NS.items():
            ET.register_namespace(p, u)
        tree = ET.parse(path)
        root = tree.getroot()
        n = 0
        for bm in list(root.findall('bookmark')):
            if bm.get('href') in hrefs:
                root.remove(bm)
                n += 1
        tree.write(path, encoding='UTF-8', xml_declaration=True)
        return n, 0
    except (OSError, ET.ParseError):
        return 0, len(hrefs)


def fix_residues(issues, bdir):
    ok = fail = 0
    moves = [i['target'] for i in issues if i['kind'] == 'move']
    if moves:
        a, b = move_to_backup(moves, bdir); ok += a; fail += b
    recents = set(i['target'] for i in issues if i['kind'] == 'recent')
    if recents:
        a, b = fix_recent(recents, bdir); ok += a; fail += b
    pkgs = [i['target'] for i in issues if i['kind'] == 'dpkg_rc']
    if pkgs:
        rc, out = run(['pkexec', sys.executable, os.path.abspath(__file__), '--purge-rc',
                       json.dumps({'pkgs': pkgs, 'backup': bdir, 'uid': os.getuid(), 'gid': os.getgid()})], timeout=1800)
        if rc == 0:
            ok += len(pkgs)
        else:
            fail += len(pkgs)
    log(T('Restanten: %d opgelost, %d mislukt. Back-up: %s') % (ok, fail, bdir))
    return ok, fail


def purge_rc_main(arg):
    """Draait als root: maakt een kopie van de configuratiebestanden en verwijdert ze daarna met dpkg --purge."""
    data = json.loads(arg)
    pkgs = [p for p in data.get('pkgs', []) if re.match(r'^[a-z0-9][a-z0-9.+\-]*(:[a-z0-9]+)?$', p)]
    bdir = data.get('backup', '')
    uid, gid = int(data.get('uid', 0)), int(data.get('gid', 0))
    # het rc-filter opnieuw controleren: alleen pakketten die echt in de status 'rc' staan
    rc, out = run(['dpkg-query', '-W', '-f=${db:Status-Abbrev}\t${binary:Package}\n'])
    rcset = set(l.split('\t', 1)[-1].strip() for l in out.splitlines() if l.startswith('rc'))
    pkgs = [p for p in pkgs if p in rcset]
    if bdir and os.path.isdir(bdir) and os.stat(bdir).st_uid == uid:
        dest = os.path.join(bdir, 'dpkg-config')
        for p in pkgs:
            rc, cf = run(['dpkg-query', '-W', '-f=${Conffiles}\n', p])
            for line in cf.splitlines():
                parts = line.split()
                if parts and parts[0].startswith('/') and os.path.isfile(parts[0]):
                    tgt = os.path.join(dest, p, parts[0].lstrip('/'))
                    os.makedirs(os.path.dirname(tgt), exist_ok=True)
                    shutil.copy2(parts[0], tgt)
        for root, dn, fn in os.walk(dest):
            for n in dn + fn:
                try:
                    os.lchown(os.path.join(root, n), uid, gid)
                except OSError:
                    pass
        try:
            os.lchown(dest, uid, gid)
        except OSError:
            pass
    if pkgs:
        rc, out = run(['dpkg', '--purge'] + pkgs, timeout=1800)
        sys.exit(0 if rc == 0 else 1)


def restore_backup(bdir):
    mf = os.path.join(bdir, 'manifest.json')
    try:
        entries = json.load(open(mf, encoding='utf-8'))
    except (OSError, ValueError):
        return 0, 0
    ok = fail = 0
    for e in entries:
        src = os.path.join(bdir, e['stored'])
        try:
            os.makedirs(os.path.dirname(e['orig']), exist_ok=True)
            if e['kind'] == 'move':
                if os.path.lexists(e['orig']):
                    fail += 1
                    continue
                shutil.move(src, e['orig'])
            else:
                shutil.copy2(src, e['orig'])
            ok += 1
        except OSError:
            fail += 1
    log(T('Back-up teruggezet: %s (%d ok, %d mislukt)') % (bdir, ok, fail))
    return ok, fail


# =====================================================================
#  PROGRAMMA'S
# =====================================================================
def list_programs(show_all=False):
    progs = []
    rc, man = run(['apt-mark', 'showmanual'])
    manual = set(man.split())
    rc, out = run(['dpkg-query', '-W', '-f=${binary:Package}\t${Version}\t${Installed-Size}\t${binary:Summary}\t${db:Status-Abbrev}\n'])
    for l in out.splitlines():
        parts = l.split('\t')
        if len(parts) < 5 or not parts[4].startswith('ii'):
            continue
        pkg, ver, size, summ = parts[0], parts[1], parts[2], parts[3]
        base = pkg.split(':')[0]
        if not show_all and base not in manual:
            continue
        date, ts = '', 0
        for lf in ('/var/lib/dpkg/info/%s.list' % pkg, '/var/lib/dpkg/info/%s.list' % base):
            try:
                ts = os.path.getmtime(lf)
                date = time.strftime('%d-%m-%Y', time.localtime(ts))
                break
            except OSError:
                pass
        if not date:
            for lf in glob.glob('/var/lib/dpkg/info/%s:*.list' % base):
                ts = os.path.getmtime(lf); date = time.strftime('%d-%m-%Y', time.localtime(ts)); break
        progs.append({'type': 'APT', 'name': base, 'id': pkg, 'desc': summ, 'version': ver,
                      'size': int(size) * 1024 if size.isdigit() else -1, 'date': date, 'ts': ts})
    if have('flatpak'):
        rc, out = run(['flatpak', 'list', '--app', '--columns=name,application,version,size,installation'])
        for l in out.splitlines():
            parts = l.split('\t')
            if len(parts) >= 5:
                progs.append({'type': 'Flatpak', 'name': parts[0], 'id': parts[1], 'desc': parts[1], 'version': parts[2],
                              'size': parse_human_size(parts[3]), 'date': '', 'ts': 0, 'installation': parts[4]})
    if have('snap'):
        rc, out = run(['snap', 'list'])
        for l in out.splitlines()[1:]:
            parts = l.split()
            if len(parts) >= 4:
                notes = parts[5] if len(parts) > 5 else ''
                if not show_all and any(x in notes for x in ('base', 'core', 'snapd')):
                    continue
                f = '/var/lib/snapd/snaps/%s_%s.snap' % (parts[0], parts[2])
                size = os.path.getsize(f) if os.path.exists(f) else -1
                progs.append({'type': 'Snap', 'name': parts[0], 'id': parts[0], 'desc': T('Uitgever: ') + parts[4] if len(parts) > 4 else '',
                              'version': parts[1], 'size': size, 'date': '', 'ts': 0})
    progs.sort(key=lambda p: p['name'].lower())
    return progs


def program_commands(p, action):
    q = shlex.quote(p['id'])
    if p['type'] == 'APT':
        return {'remove': 'sudo apt-get remove %s' % q, 'purge': 'sudo apt-get purge %s' % q,
                'reinstall': 'sudo apt-get install --reinstall %s' % q}[action]
    if p['type'] == 'Flatpak':
        inst = '--system' if p.get('installation') == 'system' else '--user'
        return {'remove': 'flatpak uninstall %s %s' % (inst, q), 'purge': 'flatpak uninstall %s --delete-data %s' % (inst, q),
                'reinstall': 'flatpak update %s %s' % (inst, q)}[action]
    return {'remove': 'sudo snap remove %s' % q, 'purge': 'sudo snap remove --purge %s' % q,
            'reinstall': 'sudo snap refresh %s' % q}[action]


# =====================================================================
#  UPDATES
# =====================================================================
def list_updates():
    res = []
    rc, out = run(['apt', 'list', '--upgradable'])
    for l in out.splitlines():
        m = re.match(r'^([^/\s]+)/(\S+)\s+(\S+)\s+\S+\s+\[upgradable from: ([^\]]+)\]', l)
        if m:
            res.append({'src': 'APT', 'name': m.group(1), 'id': m.group(1), 'old': m.group(4), 'new': m.group(3)})
    if have('flatpak'):
        rc, cur = run(['flatpak', 'list', '--app', '--columns=application,version'])
        curv = dict(l.split('\t')[:2] for l in cur.splitlines() if '\t' in l)
        rc, out = run(['flatpak', 'remote-ls', '--updates', '--columns=name,application,version'], timeout=180)
        for l in out.splitlines():
            parts = l.split('\t')
            if len(parts) >= 3:
                res.append({'src': 'Flatpak', 'name': parts[0], 'id': parts[1], 'old': curv.get(parts[1], ''), 'new': parts[2]})
    if have('snap'):
        rc, cur = run(['snap', 'list'])
        curv = {l.split()[0]: l.split()[1] for l in cur.splitlines()[1:] if len(l.split()) > 1}
        rc, out = run(['snap', 'refresh', '--list'], timeout=180)
        for l in out.splitlines()[1:]:
            parts = l.split()
            if len(parts) >= 2 and not out.startswith('All snaps'):
                res.append({'src': 'Snap', 'name': parts[0], 'id': parts[0], 'old': curv.get(parts[0], ''), 'new': parts[1]})
    return res


def update_script(updates=None):
    """Bash-opdrachten om (geselecteerde of alle) updates te installeren."""
    lines = []
    if updates is None:
        lines.append('sudo apt-get update && sudo apt-get upgrade -y')
        if have('flatpak'):
            lines.append('flatpak update -y')
        if have('snap'):
            lines.append('sudo snap refresh')
        return lines
    apt = [u['id'] for u in updates if u['src'] == 'APT']
    fp = [u['id'] for u in updates if u['src'] == 'Flatpak']
    sn = [u['id'] for u in updates if u['src'] == 'Snap']
    if apt:
        lines.append('sudo apt-get install --only-upgrade -y ' + ' '.join(shlex.quote(x) for x in apt))
    if fp:
        lines.append('flatpak update -y ' + ' '.join(shlex.quote(x) for x in fp))
    if sn:
        lines.append('sudo snap refresh ' + ' '.join(shlex.quote(x) for x in sn))
    return lines


# =====================================================================
#  STUURPROGRAMMA'S
# =====================================================================
def list_drivers():
    res = []
    rc, out = run(['lspci', '-k']) if have('lspci') else (1, '')
    cur = None
    for l in out.splitlines():
        m = re.match(r'^(\S+)\s+([^:]+):\s+(.*)$', l)
        if m and not l.startswith('\t'):
            cur = {'device': m.group(3), 'class': m.group(2), 'driver': '', 'modules': '', 'bus': 'PCI'}
            res.append(cur)
        elif cur and 'Kernel driver in use:' in l:
            cur['driver'] = l.split(':', 1)[1].strip()
        elif cur and 'Kernel modules:' in l:
            cur['modules'] = l.split(':', 1)[1].strip()
    if have('lsusb'):
        rc, out = run(['lsusb'])
        for l in out.splitlines():
            m = re.match(r'^Bus \d+ Device \d+: ID \S+\s*(.*)$', l)
            if m and m.group(1) and 'root hub' not in m.group(1):
                res.append({'device': m.group(1), 'class': 'USB-apparaat', 'driver': '', 'modules': '', 'bus': 'USB'})
    return res


# =====================================================================
#  OPSTARTEN
# =====================================================================
def _current_desktops():
    return [d for d in (os.environ.get('XDG_CURRENT_DESKTOP') or '').split(':') if d]


def set_desktop_key(path, key, value):
    with open(path, encoding='utf-8', errors='replace') as f:
        lines = f.read().splitlines()
    out, in_main, done, seen_main = [], False, False, False
    for l in lines:
        s = l.strip()
        if s.startswith('['):
            if in_main and not done:
                out.append('%s=%s' % (key, value)); done = True
            in_main = (s == '[Desktop Entry]')
            seen_main = seen_main or in_main
            out.append(l)
            continue
        if in_main and '=' in s and s.split('=', 1)[0].strip() == key:
            if not done:
                out.append('%s=%s' % (key, value)); done = True
            continue
        out.append(l)
    if not done:
        if not seen_main:
            out.insert(0, '[Desktop Entry]')
            out.insert(1, '%s=%s' % (key, value))
        else:
            out.append('%s=%s' % (key, value))
    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out) + '\n')


def startup_entries():
    res = []
    udir = os.path.join(home(), '.config/autostart')
    user = {os.path.basename(p): p for p in glob.glob(os.path.join(udir, '*.desktop'))}
    system = {}
    for sd in ['/etc/xdg/autostart'] + [os.path.join(d, 'autostart') for d in (os.environ.get('XDG_CONFIG_DIRS') or '').split(':') if d and d != '/etc/xdg']:
        for p in glob.glob(os.path.join(sd, '*.desktop')):
            system.setdefault(os.path.basename(p), p)
    desks = _current_desktops()
    for fn in sorted(set(user) | set(system)):
        up, sp = user.get(fn), system.get(fn)
        d = _desktop_entry(sp) if sp else {}
        if up:
            d.update(_desktop_entry(up))
        if d.get('NoDisplay', '').lower() == 'true' and not up:
            continue
        osi = [x for x in d.get('OnlyShowIn', '').split(';') if x]
        nsi = [x for x in d.get('NotShowIn', '').split(';') if x]
        if desks and osi and not any(x in osi for x in desks):
            continue
        if desks and any(x in nsi for x in desks):
            continue
        hidden = d.get('Hidden', '').lower() == 'true'
        if hidden and sp and up:
            # door de gebruiker 'verwijderd' systeemitem: niet meer tonen
            continue
        enabled = not hidden and d.get('X-GNOME-Autostart-enabled', 'true').lower() != 'false'
        loc = T('Autostart (gebruiker)') if up and not sp else (T('Autostart (systeem, aangepast)') if up else T('Autostart (systeem)'))
        res.append({'kind': 'autostart', 'name': desktop_name(d) or fn, 'command': d.get('Exec', ''), 'location': loc,
                    'enabled': enabled, 'file': fn, 'user_path': up, 'sys_path': sp})
    if have('systemctl'):
        rc, out = run(['systemctl', '--user', 'list-unit-files', '--type=service', '--no-legend', '--no-pager'])
        for l in out.splitlines():
            parts = l.split()
            if len(parts) >= 2 and parts[1] in ('enabled', 'disabled') and '@' not in parts[0]:
                res.append({'kind': 'systemd', 'name': parts[0], 'command': 'systemctl --user', 'location': T('Gebruikersservice (systemd)'),
                            'enabled': parts[1] == 'enabled', 'file': parts[0], 'user_path': None, 'sys_path': None})
    return res


def _ensure_user_copy(e):
    if e['user_path']:
        return e['user_path']
    udir = os.path.join(home(), '.config/autostart')
    os.makedirs(udir, exist_ok=True)
    dst = os.path.join(udir, e['file'])
    shutil.copy2(e['sys_path'], dst)
    e['user_path'] = dst
    return dst


def startup_set_enabled(e, on):
    if e['kind'] == 'systemd':
        rc, _ = run(['systemctl', '--user', 'enable' if on else 'disable', e['file']])
        return rc == 0
    p = _ensure_user_copy(e)
    set_desktop_key(p, 'X-GNOME-Autostart-enabled', 'true' if on else 'false')
    if on:
        set_desktop_key(p, 'Hidden', 'false')
    log(T('Opstartitem %s: %s') % (T('ingeschakeld') if on else T('uitgeschakeld'), e['name']))
    return True


def startup_delete(e):
    if e['kind'] == 'systemd':
        return False
    if e['sys_path']:
        p = _ensure_user_copy(e)
        set_desktop_key(p, 'Hidden', 'true')
    else:
        bdir = new_backup_dir('opstarten')
        move_to_backup([e['user_path']], bdir)
    log(T('Opstartitem verwijderd: %s') % e['name'])
    return True


# =====================================================================
#  CONTEXTMENU (Nemo-acties)
# =====================================================================
def nemo_disabled():
    if not have('gsettings'):
        return None
    rc, out = run(['gsettings', 'get', 'org.nemo.plugins', 'disabled-actions'])
    if rc != 0:
        return None
    s = out.strip()
    if s.startswith('@as'):
        s = s[3:].strip()
    try:
        return list(ast.literal_eval(s))
    except (ValueError, SyntaxError):
        return []


def nemo_actions():
    dis = nemo_disabled()
    if dis is None:
        return None
    res = []
    for d, label in (('/usr/share/nemo/actions', T('Systeem')), (os.path.join(home(), '.local/share/nemo/actions'), T('Gebruiker'))):
        for p in sorted(glob.glob(os.path.join(d, '*.nemo_action'))):
            e = _desktop_entry(p)
            fn = os.path.basename(p)
            res.append({'file': fn, 'name': (e.get('Name') or fn).lstrip('_'), 'where': label, 'desc': (e.get('Comment') or '').lstrip('_'),
                        'exec': e.get('Exec', ''), 'enabled': fn not in dis, 'path': p})
    return res


def nemo_set_enabled(files, on):
    dis = nemo_disabled() or []
    for f in files:
        if on and f in dis:
            dis.remove(f)
        elif not on and f not in dis:
            dis.append(f)
    rc, _ = run(['gsettings', 'set', 'org.nemo.plugins', 'disabled-actions', str(dis)])
    log(T('Nemo-acties %s: %s') % (T('ingeschakeld') if on else T('uitgeschakeld'), ', '.join(files)))
    return rc == 0


# =====================================================================
#  BROWSER-EXTENSIES
# =====================================================================
CHROMIUM_CFG = [('Google Chrome', '~/.config/google-chrome', 'chrome', False), ('Chromium', '~/.config/chromium', 'chromium', False),
                ('Chromium (snap)', '~/snap/chromium/common/chromium', 'chromium', False), ('Microsoft Edge', '~/.config/microsoft-edge', 'msedge', False),
                ('Brave', '~/.config/BraveSoftware/Brave-Browser', 'brave', False), ('Vivaldi', '~/.config/vivaldi', 'vivaldi', False),
                ('Opera', '~/.config/opera', 'opera', True)]
FIREFOX_PROFILES = ['~/.mozilla/firefox', '~/snap/firefox/common/.mozilla/firefox', '~/.var/app/org.mozilla.firefox/.mozilla/firefox']


def _ext_name(verdir, mf):
    name = str(mf.get('name', ''))
    m = re.match(r'^__MSG_(.+)__$', name)
    if m:
        key = m.group(1).lower()
        for loc in ('nl', mf.get('default_locale') or 'en', 'en', 'en_US'):
            p = os.path.join(verdir, '_locales', loc, 'messages.json')
            try:
                msgs = json.load(open(p, encoding='utf-8-sig'))
            except (OSError, ValueError):
                continue
            for k, v in msgs.items():
                if k.lower() == key and isinstance(v, dict) and v.get('message'):
                    return v['message']
    return name


def list_extensions():
    res = []
    for bname, cfg, proc, single in CHROMIUM_CFG:
        base = os.path.expanduser(cfg)
        if not os.path.isdir(base):
            continue
        profiles = [base] if single else [p for p in glob.glob(os.path.join(base, '*')) if os.path.isdir(os.path.join(p, 'Extensions'))]
        for prof in profiles:
            for ext in glob.glob(os.path.join(prof, 'Extensions', '*')):
                vers = sorted(glob.glob(os.path.join(ext, '*')), reverse=True)
                for v in vers:
                    try:
                        mf = json.load(open(os.path.join(v, 'manifest.json'), encoding='utf-8-sig'))
                    except (OSError, ValueError):
                        continue
                    res.append({'browser': bname, 'profile': os.path.basename(prof), 'name': _ext_name(v, mf), 'version': str(mf.get('version', '')),
                                'id': os.path.basename(ext), 'path': ext, 'profile_dir': prof, 'proc': proc, 'kind': 'chromium'})
                    break
    for fdir in FIREFOX_PROFILES:
        for prof in glob.glob(os.path.join(os.path.expanduser(fdir), '*')):
            try:
                data = json.load(open(os.path.join(prof, 'extensions.json'), encoding='utf-8'))
            except (OSError, ValueError):
                continue
            for a in data.get('addons', []):
                if a.get('type') != 'extension' or a.get('location') != 'app-profile':
                    continue
                name = (a.get('defaultLocale') or {}).get('name') or a.get('id', '')
                res.append({'browser': 'Mozilla Firefox', 'profile': os.path.basename(prof), 'name': name, 'version': str(a.get('version', '')),
                            'id': a.get('id', ''), 'path': a.get('path') or '', 'profile_dir': prof, 'proc': 'firefox', 'kind': 'firefox'})
    return res


def remove_extension(e):
    p = e['path']
    if not p or not os.path.exists(p):
        raise OSError(T('Pad niet gevonden'))
    if not os.path.realpath(p).startswith(os.path.realpath(e['profile_dir']) + '/'):
        raise OSError(T('Onverwacht pad, niet verwijderd'))
    if os.path.isdir(p):
        shutil.rmtree(p)
    else:
        os.remove(p)
    if e['kind'] == 'chromium':
        for sub in ('Local Extension Settings', 'Sync Extension Settings', 'Managed Extension Settings'):
            sp = os.path.join(e['profile_dir'], sub, e['id'])
            if os.path.isdir(sp):
                shutil.rmtree(sp, ignore_errors=True)
    log(T('Extensie verwijderd: %s - %s') % (e['browser'], e['name']))


# =====================================================================
#  SCHIJFANALYSE / DUBBELE BESTANDEN
# =====================================================================
SKIP_ROOTS = {'/proc', '/sys', '/dev', '/run', '/snap'}

EXT_CAT = {}
for _c, _exts in [('Afbeeldingen', 'jpg jpeg png gif bmp tif tiff webp heic heif raw cr2 cr3 nef arw dng psd svg ico xcf'),
                  ('Muziek', 'mp3 wav flac aac ogg wma m4a opus aiff mid'),
                  ('Video', 'mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp vob'),
                  ('Documenten', 'pdf doc docx xls xlsx ppt pptx txt rtf odt ods odp csv md epub'),
                  ('Archieven', 'zip rar 7z tar gz tgz bz2 xz zst iso img vhd vhdx qcow2 deb rpm appimage snap flatpak'),
                  ('E-mail', 'pst ost eml msg mbox'),
                  ("Programma's", 'so bin run exe dll msi jar')]:
    for _e in _exts.split():
        EXT_CAT['.' + _e] = _c


def category_of(name):
    return EXT_CAT.get(os.path.splitext(name)[1].lower(), 'Overig')


def walk_files(root, cancel, progress=None, one_fs=True):
    """Generator: (pad, naam, stat) van alle gewone bestanden onder root."""
    try:
        dev = os.lstat(root).st_dev
    except OSError:
        return
    stack, n = [root], 0
    while stack:
        if cancel is not None and cancel.is_set():
            return
        d = stack.pop()
        try:
            it = os.scandir(d)
        except OSError:
            continue
        with it:
            for e in it:
                try:
                    if e.is_symlink():
                        continue
                    if e.is_dir(follow_symlinks=False):
                        if e.path in SKIP_ROOTS:
                            continue
                        if one_fs and e.stat(follow_symlinks=False).st_dev != dev:
                            continue
                        stack.append(e.path)
                    elif e.is_file(follow_symlinks=False):
                        st = e.stat(follow_symlinks=False)
                        n += 1
                        if progress and n % 500 == 0:
                            progress(n, d)
                        yield e.path, e.name, st
                except OSError:
                    continue


class DirNode:
    """Een map in de schijfanalyse, met de totalen van alles eronder."""
    __slots__ = ('name', 'path', 'parent', 'children', 'size', 'own_size', 'files', 'dirs', 'own_files', 'mtime', 'denied')

    def __init__(self, name, path, parent=None):
        self.name, self.path, self.parent = name, path, parent
        self.children = []
        self.size = self.own_size = self.files = self.dirs = self.own_files = 0
        self.mtime = 0.0
        self.denied = False

    def pct_of_parent(self):
        p = self.parent
        return 100.0 if p is None or p.size <= 0 else 100.0 * self.size / p.size

    def subtract(self, size, files, dirs):
        """Haalt een stuk weg (na verwijderen) en werkt de totalen naar boven toe bij."""
        n = self
        while n is not None:
            n.size -= size
            n.files -= files
            n.dirs -= dirs
            n = n.parent

    def find(self, path):
        """Zoekt de DirNode van een map onder deze map (of None)."""
        root = self.path.rstrip('/') or '/'
        if path != root and not path.startswith(root.rstrip('/') + '/'):
            return None
        cur = self
        for part in [p for p in path[len(root):].split('/') if p]:
            cur = next((c for c in cur.children if c.name == part), None)
            if cur is None:
                return None
        return cur


BIG_FILE_MIN = 1 << 20


def scan_tree(root, cancel=None, progress=None, one_fs=True):
    """
    Scant een map naar een boom van DirNodes (zoals TreeSize). Symlinks worden overgeslagen en
    hardlinks maar een keer geteld. Geeft (wortel, {extensie: [aantal, bytes]}, [(grootte, pad, mtime)]).
    """
    root = os.path.abspath(root)
    try:
        dev = os.lstat(root).st_dev
    except OSError:
        return DirNode(root, root), {}, []
    top = DirNode(os.path.basename(root.rstrip('/')) or root, root)
    order, stack = [], [top]
    exts, big, seen_inodes = {}, [], set()
    n = total = 0
    while stack:
        if cancel is not None and cancel.is_set():
            break
        node = stack.pop()
        order.append(node)
        try:
            it = os.scandir(node.path)
        except OSError:
            node.denied = True
            continue
        with it:
            for e in it:
                try:
                    if e.is_symlink():
                        continue
                    if e.is_dir(follow_symlinks=False):
                        if e.path in SKIP_ROOTS:
                            continue
                        if one_fs and e.stat(follow_symlinks=False).st_dev != dev:
                            continue
                        child = DirNode(e.name, e.path, node)
                        node.children.append(child)
                        stack.append(child)
                    elif e.is_file(follow_symlinks=False):
                        st = e.stat(follow_symlinks=False)
                        if st.st_nlink > 1:
                            key = (st.st_dev, st.st_ino)
                            if key in seen_inodes:
                                continue
                            seen_inodes.add(key)
                        size = st.st_size
                        node.own_size += size
                        node.own_files += 1
                        if st.st_mtime > node.mtime:
                            node.mtime = st.st_mtime
                        ext = os.path.splitext(e.name)[1].lower()
                        s = exts.get(ext)
                        if s is None:
                            exts[ext] = s = [0, 0]
                        s[0] += 1
                        s[1] += size
                        if size >= BIG_FILE_MIN:
                            big.append((size, e.path, st.st_mtime))
                        n += 1
                        total += size
                        if progress and n % 2000 == 0:
                            progress(n, total, node.path)
                except OSError:
                    continue
    # Totalen van onder naar boven: in omgekeerde volgorde komt elk kind voor zijn ouder
    for node in reversed(order):
        node.size = node.own_size + sum(c.size for c in node.children)
        node.files = node.own_files + sum(c.files for c in node.children)
        node.dirs = len(node.children) + sum(c.dirs for c in node.children)
        node.mtime = max([node.mtime] + [c.mtime for c in node.children])
        node.children.sort(key=lambda c: -c.size)
    big.sort(reverse=True)
    return top, exts, big


def disk_usage(path):
    """(totaal, gebruikt, vrij) van het bestandssysteem waar path op staat, of None."""
    try:
        u = shutil.disk_usage(path)
        return u.total, u.used, u.free
    except OSError:
        return None


def text_bar(pct, width=12):
    """Tekstbalkje van blokjes, bijv. '██████▍' voor 64%."""
    if not pct or pct <= 0:
        return ''
    units = min(pct, 100) / 100.0 * width * 8
    full, part = int(units // 8), int(round(units % 8))
    if part == 8:
        full, part = full + 1, 0
    s = '█' * full
    if part and full < width:
        s += '▏▎▍▌▋▊▉'[part - 1]
    return s or '▏'


def open_path(path):
    """Opent een map of bestand met het standaardprogramma."""
    try:
        subprocess.Popen(['xdg-open', path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def show_in_fm(path):
    """Toont een bestand geselecteerd in de bestandsbeheerder (Nemo/Nautilus/Caja/Thunar)."""
    uri = 'file://' + quote(os.path.abspath(path))
    if have('gdbus'):
        rc, _ = run(['gdbus', 'call', '--session', '--dest', 'org.freedesktop.FileManager1', '--object-path',
                     '/org/freedesktop/FileManager1', '--method', 'org.freedesktop.FileManager1.ShowItems', "['%s']" % uri.replace("'", "%27"), ''], timeout=10)
        if rc == 0:
            return
    open_path(path if os.path.isdir(path) else os.path.dirname(path))


def trash(path):
    """Verplaatst een bestand naar de prullenbak (gio), met terugval op ~/.local/share/Trash."""
    if have('gio'):
        rc, _ = run(['gio', 'trash', path])
        if rc == 0:
            return True
    tdir = os.path.join(home(), '.local/share/Trash')
    os.makedirs(os.path.join(tdir, 'files'), exist_ok=True)
    os.makedirs(os.path.join(tdir, 'info'), exist_ok=True)
    base = os.path.basename(path)
    name, i = base, 1
    while os.path.exists(os.path.join(tdir, 'files', name)):
        name = '%s.%d' % (base, i); i += 1
    with open(os.path.join(tdir, 'info', name + '.trashinfo'), 'w') as f:
        f.write('[Trash Info]\nPath=%s\nDeletionDate=%s\n' % (path, time.strftime('%Y-%m-%dT%H:%M:%S')))
    shutil.move(path, os.path.join(tdir, 'files', name))
    return True


# =====================================================================
#  SYSTEEMHERSTEL (Timeshift)
# =====================================================================
def parse_timeshift_list(text):
    res = []
    lines = text.splitlines()
    hdr = None
    for i, l in enumerate(lines):
        if re.match(r'^\s*Num\s+Name', l):
            hdr = l
            start = i + 1
            break
    if hdr is None:
        return res
    i_name, i_tags = hdr.index('Name'), hdr.index('Tags')
    i_desc = hdr.index('Description') if 'Description' in hdr else None
    for l in lines[start:]:
        if not l.strip() or set(l.strip()) <= set('-'):
            continue
        m = re.search(r'(\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2})', l)
        if not m:
            continue
        num = l[:i_name].replace('>', '').strip()
        tags = l[i_tags:i_desc].strip() if i_desc else l[i_tags:].strip()
        desc = l[i_desc:].strip() if i_desc and len(l) > i_desc else ''
        name = m.group(1)
        try:
            when = time.strftime('%d-%m-%Y %H:%M', time.strptime(name, '%Y-%m-%d_%H-%M-%S'))
        except ValueError:
            when = name
        tagmap = {'O': T('Handmatig'), 'B': T('Bij opstarten'), 'H': T('Elk uur'), 'D': T('Dagelijks'), 'W': T('Wekelijks'), 'M': T('Maandelijks')}
        tagtxt = ', '.join(tagmap.get(t, t) for t in tags.split() if t) if tags else ''
        res.append({'num': num, 'name': name, 'when': when, 'tags': tagtxt, 'desc': desc})
    return res


def timeshift_list():
    if not have('timeshift'):
        return None, T('Timeshift is niet geïnstalleerd.')
    try:
        p = subprocess.run(['pkexec', 'timeshift', '--list', '--scripted'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           text=True, env=ENV_C, timeout=300)
    except (OSError, subprocess.SubprocessError) as e:
        return None, str(e)
    if p.returncode in (126, 127):
        return None, T('Geen toestemming gekregen.')
    return parse_timeshift_list(p.stdout), p.stdout


def timeshift_create(comment):
    try:
        p = subprocess.run(['pkexec', 'timeshift', '--create', '--comments', comment, '--scripted'],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=ENV_C, timeout=7200)
        ok = p.returncode == 0
        log(T('Timeshift-momentopname %s: %s') % (T('gemaakt') if ok else T('mislukt'), comment))
        return ok, p.stdout[-600:]
    except (OSError, subprocess.SubprocessError) as e:
        return False, str(e)


def timeshift_delete(names):
    cmd = 'for s in "$@"; do timeshift --delete --snapshot "$s" --scripted || exit 1; done'
    try:
        p = subprocess.run(['pkexec', 'bash', '-c', cmd, 'bash'] + list(names), stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                           text=True, env=ENV_C, timeout=3600)
        log(T('Timeshift-momentopnamen verwijderd: %s') % ', '.join(names))
        return p.returncode == 0, p.stdout[-600:]
    except (OSError, subprocess.SubprocessError) as e:
        return False, str(e)


# =====================================================================
#  SCHIJVEN (wissen / vrije ruimte)
# =====================================================================
REAL_FS = {'ext2', 'ext3', 'ext4', 'btrfs', 'xfs', 'f2fs', 'vfat', 'exfat', 'ntfs', 'ntfs3', 'fuseblk', 'jfs', 'reiserfs'}


def list_mounts():
    res, seen = [], set()
    try:
        lines = open('/proc/mounts').read().splitlines()
    except OSError:
        return res
    for l in lines:
        parts = l.split()
        if len(parts) < 3 or parts[2] not in REAL_FS:
            continue
        mnt = parts[1].replace('\\040', ' ')
        if mnt in seen or mnt.startswith('/snap') or mnt.startswith('/boot/efi'):
            continue
        seen.add(mnt)
        try:
            st = os.statvfs(mnt)
        except OSError:
            continue
        res.append({'mount': mnt, 'device': parts[0], 'fs': parts[2], 'total': st.f_blocks * st.f_frsize, 'free': st.f_bavail * st.f_frsize})
    return res


def list_disks():
    """Fysieke schijven met de vraag of ze veilig volledig gewist kunnen worden (niets gekoppeld)."""
    rc, out = run(['lsblk', '-J', '-b', '-o', 'NAME,PATH,SIZE,TYPE,MOUNTPOINT,MODEL,TRAN,RM'])
    try:
        devs = json.loads(out).get('blockdevices', [])
    except ValueError:
        return []

    def mounted(d):
        if d.get('mountpoint'):
            return True
        return any(mounted(c) for c in d.get('children', []) or [])

    res = []
    for d in devs:
        if d.get('type') != 'disk' or str(d.get('name', '')).startswith(('loop', 'zram', 'sr')):
            continue
        res.append({'path': d.get('path') or '/dev/' + d['name'], 'name': d['name'], 'size': int(d.get('size') or 0),
                    'model': (d.get('model') or '').strip(), 'tran': d.get('tran') or '', 'removable': str(d.get('rm')) in ('1', 'True', 'true'),
                    'in_use': mounted(d)})
    return res


def wipe_free_script(mount, passes):
    tgt = shlex.quote(os.path.join(mount, '.suckingsimone-wipe.tmp'))
    lines = [T('echo "Vrije ruimte op %s wordt overschreven (%d doorgang(en)). Dit kan lang duren..."') % (mount.replace('"', ''), passes)]
    for i in range(passes):
        src = '/dev/zero' if i % 2 == 0 else '/dev/urandom'
        lines.append(T('echo; echo "Doorgang %d van %d (%s)"') % (i + 1, passes, T('nullen') if src == '/dev/zero' else T('willekeurig')))
        lines.append('sudo dd if=%s of=%s bs=4M status=progress conv=fsync || true' % (src, tgt))
        lines.append(T('echo "(De melding \'No space left on device\' is hier normaal: de schijf is dan vol geschreven.)"'))
        lines.append('sudo sync; sudo rm -f %s' % tgt)
    lines.append(T('echo; echo "Klaar."'))
    return lines


def wipe_disk_script(dev, passes):
    q = shlex.quote(dev)
    return [T('echo "ALLE GEGEVENS OP %s WORDEN VERNIETIGD (%d doorgang(en))."') % (dev, passes),
            'sudo shred -v -n %d -z %s' % (int(passes), q), T('echo; echo "Klaar."')]


# =====================================================================
#  TERMINAL
# =====================================================================
def terminal_command(script_path):
    cands = [('gnome-terminal', ['gnome-terminal', '--wait', '--', 'bash', script_path]),
             ('xfce4-terminal', ['xfce4-terminal', '--disable-server', '-x', 'bash', script_path]),
             ('mate-terminal', ['mate-terminal', '-x', 'bash', script_path]),
             ('konsole', ['konsole', '--nofork', '-e', 'bash', script_path]),
             ('tilix', ['tilix', '-e', 'bash ' + shlex.quote(script_path)]),
             ('xterm', ['xterm', '-e', 'bash', script_path]),
             ('x-terminal-emulator', ['x-terminal-emulator', '-e', 'bash ' + shlex.quote(script_path)])]
    for name, cmd in cands:
        if have(name):
            return cmd
    return None


def run_in_terminal(lines, title='Sucking Simone'):
    """Voert bash-regels zichtbaar uit in een terminalvenster en wacht tot dat gesloten is."""
    fd, path = tempfile.mkstemp(prefix='suckingsimone-', suffix='.sh')
    with os.fdopen(fd, 'w') as f:
        f.write('#!/bin/bash\n')
        f.write('printf "\\033]0;%s\\007"\n' % title.replace('"', ''))
        for l in lines:
            f.write(l + '\n')
        f.write(T('echo\nread -rp "Druk op Enter om dit venster te sluiten..." _\n'))
    os.chmod(path, 0o700)
    cmd = terminal_command(path)
    if not cmd:
        os.remove(path)
        return False
    try:
        subprocess.run(cmd)
        # sommige terminals geven direct terug; wacht dan tot het script klaar is
        time.sleep(1)
    finally:
        try:
            os.remove(path)
        except OSError:
            pass
    return True


# =====================================================================
#  SYSTEEMINFORMATIE
# =====================================================================
def system_info():
    distro = 'Linux'
    try:
        for l in open('/etc/os-release'):
            if l.startswith('PRETTY_NAME='):
                distro = l.split('=', 1)[1].strip().strip('"')
    except OSError:
        pass
    cpu = ''
    try:
        for l in open('/proc/cpuinfo'):
            if l.startswith('model name'):
                cpu = l.split(':', 1)[1].strip()
                break
    except OSError:
        pass
    mem = 0
    try:
        for l in open('/proc/meminfo'):
            if l.startswith('MemTotal:'):
                mem = int(l.split()[1]) * 1024
    except OSError:
        pass
    desk = os.environ.get('XDG_CURRENT_DESKTOP', '').replace('X-', '')
    return T('%s (kernel %s%s)\n%s\n%s werkgeheugen') % (distro, os.uname().release, (', ' + desk) if desk else '', cpu, fmt_size(mem))


# =====================================================================
#  Root-ingangen
# =====================================================================
if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] == '--root-clean' and os.geteuid() == 0:
        root_clean_main(sys.argv[2])
    elif len(sys.argv) >= 3 and sys.argv[1] == '--purge-rc' and os.geteuid() == 0:
        purge_rc_main(sys.argv[2])
    else:
        print(T('Start de grafische versie met: python3 suckingsimone.py'))
