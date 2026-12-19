#!/usr/bin/env python3
"""
Bouwt een .deb-pakket van Sucking Simone voor Linux (Mint, Ubuntu, Debian).
Werkt op elk systeem met Python 3, ook zonder dpkg (dus ook op Windows).

    python3 bouw-deb.py [versie]          ->  ../dist/suckingsimone_<versie>_all.deb

Indeling na installatie:
    /usr/share/suckingsimone/            het programma (alleen root kan hier schrijven,
                                         dus de root-helper die pkexec start is veilig)
    /usr/bin/suckingsimone               starter
    /usr/share/applications/suckingsimone.desktop
    /usr/share/pixmaps/suckingsimone.png
"""
import gzip
import hashlib
import io
import os
import subprocess
import sys
import tarfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
VERSION = sys.argv[1] if len(sys.argv) > 1 else '1.1'
MTIME = int(time.time())
APP_FILES = ['suckingsimone.py', 'ss_core.py', 'ss_i18n.py', 'SuckingSimone.png']
EXECUTABLE = {'suckingsimone.py', 'ss_core.py'}


def maintainer():
    try:
        name = subprocess.check_output(['git', 'config', 'user.name'], cwd=ROOT, text=True).strip()
        mail = subprocess.check_output(['git', 'config', 'user.email'], cwd=ROOT, text=True).strip()
        if name and mail:
            return '%s <%s>' % (name, mail)
    except Exception:
        pass
    return 'Sucking Simone <noreply@example.invalid>'


def text(s):
    return s.replace('\r\n', '\n').encode('utf-8')


def read(name):
    data = open(os.path.join(HERE, name), 'rb').read()
    return data if name.endswith('.png') else data.replace(b'\r\n', b'\n')


LAUNCHER = text('#!/bin/sh\n# Start Sucking Simone als gewone gebruiker (vraagt zelf om je wachtwoord waar nodig)\n'
                'exec python3 /usr/share/suckingsimone/suckingsimone.py "$@"\n')

DESKTOP = text('''[Desktop Entry]
Type=Application
Name=Sucking Simone
Comment=Sucks away all your junk - a bloat-free system cleaner
Comment[nl]=Zuigt al je rommel weg - opschonen zonder poespas
Exec=suckingsimone
Icon=suckingsimone
Terminal=false
Categories=System;Utility;
Keywords=opschonen;cleaner;cache;rommel;
StartupWMClass=suckingsimone
''')

# pkexec start ss_core.py als root; Python laat dan __pycache__ achter die niet bij het pakket hoort
PRERM = text('''#!/bin/sh
set -e
rm -rf /usr/share/suckingsimone/__pycache__
exit 0
''')

POSTINST = text('''#!/bin/sh
set -e
if [ "$1" = "configure" ] && command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
exit 0
''')


def data_files():
    """(pad, inhoud, modus)"""
    files = [('usr/bin/suckingsimone', LAUNCHER, 0o755),
             ('usr/share/applications/suckingsimone.desktop', DESKTOP, 0o644),
             ('usr/share/pixmaps/suckingsimone.png', read('SuckingSimone.png'), 0o644),
             ('usr/share/doc/suckingsimone/LEESMIJ.md', read('LEESMIJ.md'), 0o644),
             ('usr/share/doc/suckingsimone/copyright', read(os.path.join('..', 'LICENSE')), 0o644)]
    for f in APP_FILES:
        files.append(('usr/share/suckingsimone/' + f, read(f), 0o755 if f in EXECUTABLE else 0o644))
    return files


def make_tar(entries, dirs):
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode='wb', mtime=MTIME) as gz:
        with tarfile.open(fileobj=gz, mode='w', format=tarfile.GNU_FORMAT) as tar:
            def info(name, mode, kind=tarfile.REGTYPE, size=0):
                ti = tarfile.TarInfo('./' + name if name else '.')
                ti.type, ti.mode, ti.size, ti.mtime = kind, mode, size, MTIME
                ti.uid = ti.gid = 0
                ti.uname = ti.gname = 'root'
                return ti
            tar.addfile(info('', 0o755, tarfile.DIRTYPE))
            for d in dirs:
                tar.addfile(info(d, 0o755, tarfile.DIRTYPE))
            for name, data, mode in entries:
                tar.addfile(info(name, mode, size=len(data)), io.BytesIO(data))
    return buf.getvalue()


def all_dirs(paths):
    out = set()
    for p in paths:
        parts = p.split('/')[:-1]
        for i in range(1, len(parts) + 1):
            out.add('/'.join(parts[:i]))
    return sorted(out)


def ar_member(name, data):
    hdr = '%-16s%-12d%-6d%-6d%-8s%-10d`\n' % (name, MTIME, 0, 0, '100644', len(data))
    assert len(hdr) == 60
    return hdr.encode('ascii') + data + (b'\n' if len(data) % 2 else b'')


def main():
    files = data_files()
    installed_kb = sum((len(d) + 1023) // 1024 for _, d, _ in files)
    control = text('''Package: suckingsimone
Version: %s
Section: utils
Priority: optional
Architecture: all
Depends: python3 (>= 3.8), python3-gi, python3-gi-cairo, gir1.2-gtk-3.0, pkexec | policykit-1
Suggests: timeshift, flatpak, fwupd
Installed-Size: %d
Maintainer: %s
Description: open, bloat-free system cleaner (alternative to CCleaner)
 Sucking Simone cleans caches, browsers and leftovers of removed packages,
 manages startup items, updates (APT, Flatpak, Snap), browser extensions,
 Timeshift snapshots, and finds large and duplicate files.
 No account, no license, no telemetry, no ads. Dutch and English.
''' % (VERSION, installed_kb, maintainer()))
    md5 = text(''.join('%s  %s\n' % (hashlib.md5(d).hexdigest(), n) for n, d, _ in files))

    control_tar = make_tar([('control', control, 0o644), ('md5sums', md5, 0o644),
                            ('postinst', POSTINST, 0o755), ('prerm', PRERM, 0o755)], [])
    data_tar = make_tar(files, all_dirs(n for n, _, _ in files))

    out_dir = os.path.join(ROOT, 'dist')
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, 'suckingsimone_%s_all.deb' % VERSION)
    with open(out, 'wb') as f:
        f.write(b'!<arch>\n')
        f.write(ar_member('debian-binary', b'2.0\n'))
        f.write(ar_member('control.tar.gz', control_tar))
        f.write(ar_member('data.tar.gz', data_tar))
    print(out)


if __name__ == '__main__':
    main()
