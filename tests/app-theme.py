"""Exercise the actual writer with private GTK files and a local GSettings stub."""
from pathlib import Path
import tempfile
import os
import subprocess
import sys

writer = Path(__file__).resolve().parents[1] / "shell/app-theme.py"
css = '/* Written by Voidline (Settings > Apps & startup). Changes are overwritten. */\n/* original */'
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)
    env = dict(os.environ, HOME=tmp, PATH=tmp, XDG_CONFIG_HOME=tmp, XDG_STATE_HOME=str(path/'state'))
    fake = path/'gsettings'
    fake.write_text("""#!/bin/sh
f="$HOME/$3"; [ "$3" = color-scheme ] && f="$HOME/scheme"
if [ "$1" = set ]; then printf '%s' "$4" > "$f"
elif [ -f "$f" ]; then /usr/bin/cat "$f"; else echo "''"; fi
""")
    fake.chmod(0o700)
    scheme = path/'scheme'
    scheme.write_text("'default'")
    theme = path/'gtk-theme'
    theme.write_text("'Adwaita'")
    live = path/'.local/share/themes/Voidline/gtk-3.0/gtk.css'
    def apply(mode='dark', palette='on', gtk4='on', content=css):
        subprocess.run([sys.executable, writer, mode, palette, gtk4, content, content],
                       env=env, check=True)
    gtk3 = path/'gtk-3.0'
    gtk4 = path/'gtk-4.0'
    gtk3.mkdir()
    gtk4.mkdir()
    ini = gtk3/'settings.ini'
    original = b'[Settings]\r\ngtk-application-prefer-dark-theme = 0\r\ngtk-font-name=Inter 11\r\n'
    ini.write_bytes(original)
    main = gtk4/'gtk.css'
    main.write_text('/* user */')
    apply()
    backup = path/'state/voidline/theme-backup'
    assert (backup/'gtk-3.0/settings.ini').read_bytes() == original
    assert (backup/'gtk-4.0/gtk.css').read_text() == '/* user */'
    assert scheme.read_text() == "'prefer-dark'"
    assert 'dark-theme=1' in ini.read_text()
    apply(gtk4='off')
    assert main.read_text() == '/* user */' and not (gtk4/'voidline.css').exists()
    # GTK 3 colours live in the Voidline theme, switched on.
    assert not (gtk3/'voidline.css').exists() and live.read_text().startswith(css.split('\n')[0])
    assert 'gtk-contained-dark.css' in live.read_text() and theme.read_text().strip("'") == 'Voidline'
    apply(gtk4='off', content=css+' recoloured')
    assert theme.read_text().strip("'") == 'Voidline-reload' and 'recoloured' in live.read_text()
    apply(gtk4='off', content=css+' recoloured')
    assert theme.read_text().strip("'") == 'Voidline-reload'
    apply(content=css+' changed')
    main.write_text(main.read_text()+' edited')
    apply('off','off')
    assert ini.read_bytes() == original and scheme.read_text() == "'default'"
    assert theme.read_text().strip("'") == 'Adwaita' and not live.exists()
    assert main.read_text() == '/* user */ edited'
    assert not (gtk3/'gtk.css').exists()
    assert (backup/'gtk-4.0/gtk.css').read_text() == '/* user */'
    ini.unlink()
    apply()
    apply('off','off')
    assert not ini.exists()
    apply()
    ini.write_text('[Settings]\ngtk-application-prefer-dark-theme=false\n')
    scheme.write_text("'prefer-light'")
    sheet = gtk4/'voidline.css'
    sheet.write_text('/* independent */')
    apply('off','off')
    assert 'false' in ini.read_text() and scheme.read_text() == "'prefer-light'"
    assert sheet.read_text() == '/* independent */'
    external = path/'untouched'
    external.write_text('user')
    (gtk3/'gtk.css').symlink_to(external)
    apply()
    assert external.read_text() == 'user' and not (gtk3/'voidline.css').exists()
    print('Theme snapshot, per-toolkit opt-out, restoration and ownership checks passed')
