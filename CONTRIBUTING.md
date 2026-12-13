# Contributing

Thanks for helping. Bug reports, ideas, translations and code are all welcome.

## Reporting a bug

Use the bug report form on GitHub. The most useful things to include:

- Voidline version (Settings → About, or the `VERSION` file),
- Hyprland or Niri, and its version,
- the style you use (Voidline, Windows, macOS),
- what you did, what you expected and what happened,
- the end of the log: `qs log -c voidline -t 50`.

[docs/troubleshooting.md](docs/troubleshooting.md) covers the common problems.

## Working on the shell

See the [shared design prompt for Codex and Claude](docs/design-prompt.md)
for UI patterns and a review checklist.

Install once from your clone. The installer copies the shell, so only edits
in the running configuration trigger automatic reloads. For a single-file
iteration, copy just the file you changed. For example:

```bash
./install.sh
cp shell/settings/WidgetsPage.qml "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline/settings/"
```

For a batch of related files, pause watching before copying, then resume and
request one soft reload. Run these in the desktop session.

```bash
qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell pauseReload
# Copy the related files here.
qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell resumeReload
qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell reload
```

The pause expires after two minutes. Reload requests return `busy` during
the pause or while locked. Check `qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" log` for error details.
Set `VOIDLINE_HOT_RELOAD=0` at launch to disable watching, or
`QS_NO_RELOAD_POPUP=1` to silence reload notices. Full installs and scale
changes still restart the process. A reload can reset transient editor state.

Two rules keep Voidline portable (see "How it is put together" in the README):

1. Only `shell/compositor/` talks to a window manager.
2. A style only changes geometry (`core/Style.qml`) and the bar arrangement
   (`bar/Bar.qml`). Colours, widgets and panels are shared.

And a few conventions:

- **No polling loops.** State comes from Quickshell services and compositor
  events. A `Timer` is fine while a page or panel is open, not in the
  background.
- **Every text through `Lang.t()`**, written in plain English. Add the German
  line to `shell/core/lang/de.js` if you can; otherwise say so in the pull
  request. See [docs/translating.md](docs/translating.md).
- **Optional tools stay optional.** If a feature needs a program, check for it
  and show a note in Settings when it is missing, instead of failing.
- **Never change a user's own config files** without a backup, and only the
  parts Voidline wrote. `--uninstall` must undo it.
- Comments say why, not what.

Test on the compositor you changed. If you can, check Hyprland and Niri, and
all three styles when you touch the bar or panels.

## Pull requests

Keep one change per pull request and fill in the template. Screenshots or a
short clip help for anything visible.
