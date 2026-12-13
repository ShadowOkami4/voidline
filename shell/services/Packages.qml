pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Finding and installing apps. Uses what the system already has: pacman for
// the distribution's packages (asks for the password through the usual
// dialog) and Flatpak for Flathub, when it is installed. Nothing runs until
// you search or press a button.
Singleton {
    id: root

    property bool hasPacman: false
    property bool hasFlatpak: false
    // Steam and other 32-bit software live in pacman's "multilib" source,
    // which is switched off on a fresh Arch.
    property bool hasMultilib: false
    // An AUR helper, when one is installed: "paru" | "yay" | "".
    property string aurHelper: ""
    readonly property bool available: hasPacman || hasFlatpak

    // { source: "pacman" | "flatpak" | "aur", id, name, summary, version, repo, installed }
    // AUR results also carry votes, outOfDate and base (the package base).
    property var results: []
    property bool searching: false
    property string query: ""

    // What is being installed, removed or updated right now ("" = nothing),
    // the last line it printed, and how the last job ended.
    property string busy: ""
    property string busyKind: ""
    property string progress: ""
    property string lastDone: ""
    property bool lastOk: true
    property string problem: ""

    // How far the running job is. pacman shows no progress bars without a
    // terminal, so the download is measured from outside: what it will fetch
    // is listed first, then the finished files and the network are watched.
    // stage: "" | "lists" | "resolve" | "download" | "check" | "install" | "remove" | "hooks" | "build"
    property string stage: ""
    property int dlDone: 0          // bytes
    property int dlTotal: 0
    property int dlFiles: 0
    property int dlCount: 0
    property real rate: 0           // bytes per second
    property int stepsDone: 0
    property int stepsTotal: 0
    property string stepName: ""
    property int percent: -1        // what Flatpak and others print themselves
    property real dlAt: 0
    property int dlLast: 0

    // 0..1 for the bar, -1 when nothing can be said.
    readonly property real fraction: stage === "download" && dlTotal > 0 ? Math.min(1, dlDone / dlTotal)
        : ((stage === "install" || stage === "remove") && stepsTotal > 0 ? Math.min(1, stepsDone / stepsTotal)
        : (percent >= 0 ? percent / 100 : -1))

    function bytes(b) {
        const m = b / 1048576
        const fix = (v, d) => Number(v).toLocaleString(Lang.locale, "f", d)
        return m >= 1024 ? fix(m / 1024, 1) + " GB" : (m >= 10 ? fix(m, 0) + " MB" : fix(Math.max(m, 0.1), 1) + " MB")
    }
    function duration(sec) {
        return sec < 60 ? Lang.t("%1 s", Math.max(1, Math.round(sec))) : Lang.t("%1 min", Math.round(sec / 60))
    }
    // One line on what is happening, with numbers where there are some.
    readonly property string status: {
        switch (stage) {
        case "snapshot": return Lang.t("Saving a snapshot of the system first")
        case "lists": return Lang.t("Fetching the package lists")
        case "resolve": return Lang.t("Working out what is needed")
        case "download": {
            if (dlTotal <= 0) return Lang.t("Downloading")
            let s = Lang.t("Downloading %1 of %2", bytes(dlDone), bytes(dlTotal))
            if (dlCount > 1) s += "  ·  " + Lang.t("%1 of %2 packages", dlFiles, dlCount)
            if (rate > 1024) {
                s += "  ·  " + bytes(rate) + "/s"
                if (dlTotal > dlDone) s += "  ·  " + Lang.t("about %1 left", duration((dlTotal - dlDone) / rate))
            }
            return s
        }
        case "check": return Lang.t("Checking the packages")
        case "install": return stepsTotal > 0 ? Lang.t("Installing %1 of %2", Math.min(stepsDone, stepsTotal), stepsTotal) + (stepName ? ":  " + stepName : "")
            : Lang.t("Installing") + (stepName ? ":  " + stepName : "")
        case "remove": return Lang.t("Removing") + (stepName ? ":  " + stepName : "")
        case "hooks": return Lang.t("Setting up the system")
        case "build": return Lang.t("Building on this computer. This can take a while.")
        }
        return percent >= 0 ? percent + " %" : ""
    }

    // Packages the computer cannot do without; never offered for removal.
    readonly property var vital: /^(base|base-devel|linux.*|systemd.*|pacman|glibc|bash|coreutils|filesystem|sudo|polkit|grub|mkinitcpio|networkmanager|mesa|quickshell.*|hyprland|niri|pipewire.*|wireplumber|sddm|dbus.*|util-linux|shadow|gcc-libs)$/
    function removable(p) { return p.installed && (p.source === "flatpak" || !vital.test(p.id)) }

    Process {
        id: probe
        running: true
        command: ["sh", "-c", "command -v pacman >/dev/null && echo pacman; command -v flatpak >/dev/null && echo flatpak; pacman-conf --repo-list 2>/dev/null | grep -qx multilib && echo multilib; command -v paru >/dev/null && echo helper=paru || { command -v yay >/dev/null && echo helper=yay; }; true"]
        stdout: StdioCollector {
            onStreamFinished: { root.hasPacman = text.includes("pacman"); root.hasFlatpak = text.includes("flatpak"); root.hasMultilib = text.includes("multilib"); root.aurHelper = (text.match(/helper=(\w+)/) || ["", ""])[1] }
        }
    }

    // ---- search ------------------------------------------------------------------------
    function search(text) {
        const q = String(text).trim().slice(0, 60)
        query = q
        if (q.length < 2) { results = []; searching = false; return }
        if (find.running) { later.restart(); return }
        searching = true
        find.asked = q
        // The words go in as data, never as part of the command.
        find.command = ["sh", "-c", `
export LC_ALL=C
if command -v pacman >/dev/null; then echo "@@pacman"; pacman -Ss -- "$3" 2>/dev/null | head -n 600; fi
if command -v flatpak >/dev/null; then
    echo "@@installed"; flatpak list --app --columns=application 2>/dev/null
    fl=$(flatpak search --columns=application,name,description,version -- "$1" 2>/dev/null | head -n 40)
    echo "@@flatpak"; printf '%s\\n' "$fl"
    # The logo of each one found, from Flathub's app data.
    echo "@@icons"
    printf '%s\\n' "$fl" | cut -f1 | while read -r id; do
        [ -n "$id" ] || continue
        for d in "$HOME"/.local/share/flatpak/appstream/flathub/*/active/icons/128x128 /var/lib/flatpak/appstream/flathub/*/active/icons/128x128 \\
                 "$HOME"/.local/share/flatpak/appstream/flathub/*/active/icons/64x64 /var/lib/flatpak/appstream/flathub/*/active/icons/64x64; do
            [ -s "$d/$id.png" ] && { printf '%s\\t%s\\n' "$id" "$d/$id.png"; break; }
        done
    done
fi
if [ "$2" = aur ] && command -v pacman >/dev/null; then
    echo "@@foreign"; pacman -Qmq 2>/dev/null
    echo "@@aur"; curl -fsS --max-time 10 --get --data-urlencode "arg=$1" --data "v=5&type=search&by=name-desc" https://aur.archlinux.org/rpc/ 2>/dev/null; echo
fi
true`, "sh", q, Config.aurSearch ? "aur" : "", q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")]   // pacman searches with a regex
        find.running = true
    }
    Timer { id: later; interval: 300; onTriggered: root.search(root.query) }
    Process {
        id: find
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const q = find.asked.toLowerCase()
                const out = []
                const have = {}, logos = {}
                let part = ""
                let cur = null
                for (const line of text.split("\n")) {
                    if (line.startsWith("@@")) { part = line.slice(2); continue }
                    if (part === "pacman") {
                        const m = line.match(/^([\w.-]+)\/(\S+) (\S+)(.*)$/)
                        if (m) { cur = { source: "pacman", repo: m[1], id: m[2], name: m[2], version: m[3], installed: m[4].includes("[installed"), summary: "" }; out.push(cur) }
                        else if (cur && line.startsWith("    ")) cur.summary = line.trim()
                    } else if (part === "installed") {
                        if (line.trim().length > 0) have[line.trim()] = true
                    } else if (part === "foreign") {
                        if (line.trim().length > 0) have["aur:" + line.trim()] = true
                    } else if (part === "aur") {
                        if (line.trim().length === 0) continue
                        let data = null
                        try { data = JSON.parse(line) } catch (e) { continue }
                        const known = out.filter(p => p.source === "pacman").map(p => p.id)
                        // The best known ones first; the AUR answers in no useful order.
                        const found = (data.results || []).filter(r => /^[a-z0-9@._+-]+$/.test(r.Name) && !known.includes(r.Name))
                            .sort((a, b) => (b.Popularity || 0) - (a.Popularity || 0)).slice(0, 15)
                        for (const r of found)
                            out.push({ source: "aur", repo: "AUR", id: r.Name, base: r.PackageBase || r.Name, name: r.Name, summary: r.Description || "",
                                version: r.Version || "", votes: r.NumVotes || 0, outOfDate: !!r.OutOfDate, installed: !!have["aur:" + r.Name] })
                    } else if (part === "icons") {
                        const p = line.split("\t")
                        if (p.length === 2 && p[1].startsWith("/")) logos[p[0]] = p[1]
                    } else if (part === "flatpak") {
                        const p = line.split("\t")
                        if (p.length >= 3 && /^[A-Za-z0-9._-]+$/.test(p[0]) && p[0].includes("."))
                            out.push({ source: "flatpak", repo: "Flathub", id: p[0], name: p[1], summary: p[2], version: p[3] || "", installed: !!have[p[0]] })
                    }
                }
                // Best matches first: the name itself, then names that start
                // with the words, then the rest; helper packages go last.
                const rank = p => {
                    const n = p.name.toLowerCase()
                    let r = n === q ? 0 : (n.startsWith(q) ? 1 : (n.includes(q) ? 2 : 3))
                    if (p.source === "aur") r += 0.5
                    if (p.source !== "flatpak" && /^(lib|python-|perl-|haskell-|ruby-|lib32-|php-|r-|ttf-|otf-)|-(docs?|debug|headers|i18n-.*|l10n-.*)$/.test(n)) r += 3
                    return r
                }
                // Steam is not in the lists while multilib is off; offer it anyway,
                // installing switches the source on.
                if (root.hasPacman && !root.hasMultilib && q.length >= 3 && ("steam".startsWith(q) || q.includes("steam") || q === "valve") && !out.some(p => p.id === "steam"))
                    out.push({ source: "pacman", repo: "multilib", id: "steam", name: "steam", version: "", installed: false, needsMultilib: true,
                        summary: Lang.t("Valve's game store. Installing switches on the 32-bit package source and updates the system first.") })
                for (const p of out) if (p.source === "flatpak") p.logo = logos[p.id] || ""
                out.sort((a, b) => rank(a) - rank(b) || a.name.length - b.name.length || a.name.localeCompare(b.name))
                root.results = out.slice(0, 40)
                root.searching = false
                if (find.asked !== root.query) later.restart()
            }
        }
    }

    // ---- install, remove, update ---------------------------------------------------------
    // plan: "" | "install" | "update", with the packages for "install"; the
    // download is then measured (see "stage" above).
    function start(kind, label, command, plan, pkgs) {
        if (busy.length > 0) return
        busy = label
        busyKind = kind
        progress = ""
        problem = ""
        stage = ""; dlDone = 0; dlTotal = 0; dlFiles = 0; dlCount = 0; rate = 0
        stepsDone = 0; stepsTotal = 0; stepName = ""; percent = -1; dlAt = 0; dlLast = 0
        job.command = ["bash", "-c", runner, "runner", plan || "", (pkgs || []).join(" ")].concat(command)
        job.running = true
    }
    // Runs a job with its output line by line (progress written over itself
    // with \r becomes lines too) and, for pacman, watches the download.
    readonly property string runner: `
set -o pipefail
mode=$1; pkgs=$2; shift 2
export LC_ALL=C
t=$(mktemp -d); mon=""
trap '[ -n "$mon" ] && kill "$mon" 2>/dev/null; rm -rf "$t"' EXIT
if [ -n "$mode" ] && command -v pacman >/dev/null; then
    case $mode in
        install) pacman -Sp --needed --print-format '%s %l' -- $pkgs > "$t/plan" 2>/dev/null ;;
        update) if command -v checkupdates >/dev/null; then
                checkupdates >/dev/null 2>&1
                pacman -Sup --dbpath "\${CHECKUPDATES_DB:-\${TMPDIR:-/tmp}/checkup-db-$(id -u)}" --print-format '%s %l' > "$t/plan" 2>/dev/null
            fi ;;
    esac
    grep -E '^[0-9]+ [a-z]+://' "$t/plan" > "$t/p" 2>/dev/null
    count=$(wc -l < "$t/p" 2>/dev/null || echo 0)
    if [ "$count" -gt 0 ]; then
        echo "@@plan $count"
        cache=$(pacman-conf CacheDir 2>/dev/null | head -n 1); cache=\${cache%/}; [ -n "$cache" ] || cache=/var/cache/pacman/pkg
        while read -r size url; do f=\${url##*/}; [ -e "$cache/$f" ] || echo "$size $f"; done < "$t/p" > "$t/want"
        if [ -s "$t/want" ]; then
            (
                # pacman downloads into a folder only it can read; finished
                # files are counted exactly, the part in between by the network.
                rx() { awk 'NR > 2 { sub(/^ +/, ""); split($0, a, /: */); if (a[1] != "lo") { split(a[2], b, / +/); s += b[1] } } END { printf "%d\\n", s }' /proc/net/dev; }
                total=0; n=0
                while read -r size f; do total=$((total + size)); n=$((n + 1)); done < "$t/want"
                first=$(rx)
                while :; do
                    got=0; k=0
                    while read -r size f; do [ -e "$cache/$f" ] && { got=$((got + size)); k=$((k + 1)); }; done < "$t/want"
                    net=$(( $(rx) - first ))
                    [ "$k" -lt "$n" ] && [ "$net" -gt "$got" ] && got=$net
                    [ "$got" -gt "$total" ] && got=$total
                    echo "@@dl $got $total $k $n"
                    [ "$k" -ge "$n" ] && break
                    sleep 1
                done
            ) &
            mon=$!
        fi
    fi
fi
"$@" 2>&1 | stdbuf -oL tr '\\r' '\\n'
`
    // Keep selections independent of the current search and page lifetime.
    property var selectedApps: []
    property var installingApps: []
    property bool batchActive: false
    function sameApp(a, b) { return a.source === b.source && a.id === b.id }
    function marked(p) { return selectedApps.some(a => sameApp(a, p)) }
    function toggleApp(p) {
        if (busy || batchActive || p.installed) return
        selectedApps = marked(p) ? selectedApps.filter(a => !sameApp(a, p)) : selectedApps.concat([p])
    }
    function installSelected() {
        if (busy || !selectedApps.length) return
        const p = selectedApps[0]
        const group = p.source === "flatpak" || (p.source === "pacman" && p.id !== "steam")
            ? selectedApps.filter(a => a.source === p.source && (a.source !== "pacman" || a.id !== "steam"))
            : [p]
        install(p, group)
    }
    function install(p, batch) {
        if (busy) return
        const apps = batch || [p]
        const ids = apps.map(a => a.id)
        const valid = p.source === "flatpak" ? /^[A-Za-z0-9][A-Za-z0-9._-]*$/ : /^[a-z0-9@_+][a-z0-9@._+-]*$/
        if (!ids.every(id => valid.test(id)) || (p.source === "aur" && !valid.test(p.base || p.id))) {
            problem = Lang.t("Invalid package name.")
            return
        }
        installingApps = apps
        batchActive = !!batch
        const label = apps.length === 1 ? p.name : Lang.t("%1 apps", apps.length)
        // Steam needs the multilib source and the 32-bit graphics driver
        // that matches the one in use. pacman.conf is backed up first; the
        // system is updated in the same go, as a new source requires.
        if (p.source === "pacman" && p.id === "steam")
            start("install", p.name, ["pkexec", "sh", "-c", `
set -e
if ! pacman-conf --repo-list | grep -qx multilib; then
    cp -p /etc/pacman.conf /etc/pacman.conf.voidline-backup
    if grep -q '^#\\[multilib\\]' /etc/pacman.conf; then
        sed -i '/^#\\[multilib\\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
    else
        printf '\\n[multilib]\\nInclude = /etc/pacman.d/mirrorlist\\n' >> /etc/pacman.conf
    fi
fi
drivers=""
for d in vulkan-radeon vulkan-intel nvidia-utils vulkan-nouveau; do
    pacman -Qq "$d" >/dev/null 2>&1 && drivers="$drivers lib32-$d"
done
pacman -Syu --noconfirm --needed steam $drivers`], "install", ["steam"])
        else if (p.source === "pacman")
            start("install", label, ["pkexec", "pacman", "-S", "--noconfirm", "--needed", "--"].concat(ids), "install", ids)
        // From the AUR: through paru or yay when there is one (they ask for
        // the password the same way), otherwise built here by Voidline.
        else if (p.source === "aur" && /^[a-z0-9@._+-]+$/.test(p.id) && /^[a-z0-9@._+-]+$/.test(p.base || p.id)) {
            if (aurHelper === "paru")
                start("install", p.name, ["paru", "-S", "--noconfirm", "--skipreview", "--sudo", "pkexec", "--", p.id])
            else if (aurHelper === "yay")
                start("install", p.name, ["yay", "-S", "--noconfirm", "--answerdiff", "None", "--answerclean", "None", "--sudo", "pkexec", "--", p.id])
            else
                start("install", p.name, ["sh", "-c", `
# Builds an AUR package on this computer, as you, and installs it.
set -e
p="$1"; base="$2"
cache="\${XDG_CACHE_HOME:-$HOME/.cache}/voidline/aur"
dir="$cache/$base"
mkdir -p "$cache"; rm -rf "$dir"
echo "Downloading $base from the AUR"
git clone --quiet --depth 1 "https://aur.archlinux.org/$base.git" "$dir"
cd "$dir"
[ -f PKGBUILD ] || { echo "@@gone"; exit 3; }
# Every AUR package carries its .SRCINFO, so nothing of it runs yet.
[ -f .SRCINFO ] || makepkg --printsrcinfo > .SRCINFO
deps=$(awk -F' = ' '/^\\t(make|check)?depends(_[a-z0-9_]+)? = / { sub(/[<>=].*/, "", $2); print $2 }' .SRCINFO | sort -u)
need=""; aur=""
for d in $(pacman -T $deps 2>/dev/null || true); do
    d=\${d%%[<>=]*}
    if pacman -Sp --print-format %n "$d" >/dev/null 2>&1; then need="$need $d"; else aur="$aur $d"; fi
done
[ -z "$aur" ] || { echo "@@needsaur$aur"; exit 4; }
if [ -n "$need" ]; then echo "Installing what it needs:$need"; pkexec pacman -S --needed --noconfirm --asdeps $need; fi
echo "Building $p"
makepkg -f --noconfirm
files=""
for f in $(makepkg --packagelist); do
    case "$f" in *-debug-*) continue;; esac
    [ -f "$f" ] && files="$files $f"
done
[ -n "$files" ] || { echo "Nothing was built"; exit 5; }
echo "Installing $p"
pkexec pacman -U --noconfirm $files
`, "sh", p.id, p.base || p.id])
        }
        else if (p.source === "flatpak")
            start("install", label, ["sh", "-c", `
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo &&
flatpak install --user -y --noninteractive flathub "$@"`, "sh"].concat(ids))
    }
    // paru, the AUR helper most in use (AUR popularity), from its ready-built
    // package, so nothing has to be compiled. Voidline then installs and
    // updates AUR packages through it.
    function setupAurHelper() {
        if (aurHelper.length > 0) return
        install({ source: "aur", id: "paru-bin", base: "paru-bin", name: "paru" })
    }
    function remove(p) {
        if (!removable(p)) return
        if ((p.source === "pacman" || p.source === "aur") && /^[a-z0-9@._+-]+$/.test(p.id))
            start("remove", p.name, ["pkexec", "pacman", "-R", "--noconfirm", "--", p.id])
        else if (p.source === "flatpak" && /^[A-Za-z0-9._-]+$/.test(p.id))
            start("remove", p.name, ["flatpak", "uninstall", "-y", "--noninteractive", p.id])
    }
    // Brings every package up to date; also the cure when installing fails
    // because the package lists are old.
    // With Timeshift set up, a snapshot of the system comes first, in the
    // same password prompt; the update stops if it cannot be made. Only the
    // newest three of Voidline's own snapshots are kept.
    function updateAll() {
        const snap = Config.snapshotBeforeUpdate && Backup.ready
        start("update", Lang.t("System update"), ["sh", "-c", `
if command -v pacman >/dev/null; then
    if [ "$2" = snap ]; then
        echo "@@stage snapshot"
        pkexec sh -c 'sh -c "$1" sh "$2" || { echo "@@snapfail"; exit 5; }; exec pacman -Syu --noconfirm' sh "$3" "$4"
        r=$?; [ $r -eq 0 ] || exit $r
    else
        pkexec pacman -Syu --noconfirm || exit 1
    fi
fi
if command -v flatpak >/dev/null; then flatpak update -y --noninteractive; fi
case "$1" in
    paru) paru -Sua --noconfirm --skipreview --sudo pkexec;;
    yay) yay -Sua --noconfirm --answerdiff None --answerclean None --sudo pkexec;;
esac
true`, "sh", aurHelper, snap ? "snap" : "", Backup.script, Backup.updateNote], "update")
    }

    Process {
        id: job
        environment: ({ LC_ALL: "C" })
        stdout: SplitParser { onRead: line => root.note(line) }
        stderr: SplitParser { onRead: line => root.note(line) }
        onExited: code => {
            root.lastOk = code === 0
            root.lastDone = root.busy
            const kind = root.busyKind
            const needs = (root.seen.match(/@@needsaur ([^@]*)/) || ["", ""])[1].trim()
            if (code === 5 && root.seen.includes("@@snapfail")) root.problem = Lang.t("Not updated: the snapshot could not be made. Is there enough free space? You can switch the snapshot off below.")
            else if (code === 4 && needs.length > 0) root.problem = Lang.t("It needs other AUR packages first: %1. Install those, then this one.", needs.split(/\s+/).join(", "))
            else if (code === 3 && root.seen.includes("@@gone")) root.problem = Lang.t("This package is no longer in the AUR.")
            else if (code === 126 || code === 127) root.problem = Lang.t("Cancelled: the password was not given.")
            else if (code !== 0) root.problem = /404|failed retrieving|not found in sync db|could not find/i.test(root.progress + root.seen)
                ? Lang.t("That did not work: the package lists are old. Press \"Update everything\" and try again.")
                : (root.progress.length > 0 ? Lang.t("That did not work: ") + root.progress : Lang.t("That did not work."))
            else root.problem = ""
            root.busy = ""
            root.busyKind = ""
            root.seen = ""
            root.stage = ""
            root.percent = -1
            if (kind === "install") {
                const done = root.installingApps
                root.installingApps = []
                if (code === 0)
                    root.selectedApps = root.selectedApps.filter(a => !done.some(b => root.sameApp(a, b)))
                if (root.batchActive && code === 0 && root.selectedApps.length) {
                    // Let the Process finish exiting before starting the next source.
                    root.busy = root.selectedApps[0].name
                    root.busyKind = "install"
                    Qt.callLater(() => {
                        root.busy = ""
                        root.busyKind = ""
                        root.batchActive = false
                        root.installSelected()
                    })
                    return
                }
                root.batchActive = false
            }
            if (code === 0 && kind !== "update")
                Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", kind === "remove" ? "voidline-delete" : "voidline-download_done", root.lastDone, kind === "remove" ? Lang.t("Removed") : Lang.t("Installed. You find it in the launcher.")])
            probe.running = true
            if (root.query.length > 1) root.search(root.query)
            root.countUpdates()
        }
    }
    property string seen: ""
    function note(line) {
        const clean = String(line).replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/\r/g, "").trim()
        if (clean.length === 0) return
        let m
        if ((m = clean.match(/^@@plan (\d+)$/))) { stepsTotal = Number(m[1]); return }
        if (clean === "@@stage snapshot") { stage = "snapshot"; return }
        if ((m = clean.match(/^@@snapshot (\S+)$/))) { Config.lastSnapshot = m[1]; return }
        if ((m = clean.match(/^@@dl (\d+) (\d+) (\d+) (\d+)$/))) {
            const now = Date.now(), got = Number(m[1])
            if (dlAt > 0 && now > dlAt && got >= dlLast) {
                const r = (got - dlLast) * 1000 / (now - dlAt)
                rate = rate > 0 ? rate * 0.7 + r * 0.3 : r
            }
            dlAt = now; dlLast = got
            dlDone = got; dlTotal = Number(m[2]); dlFiles = Number(m[3]); dlCount = Number(m[4])
            if (stage === "" || stage === "resolve" || stage === "lists" || (stage === "download" && dlFiles >= dlCount)) stage = dlFiles >= dlCount ? "check" : "download"
            return
        }
        // pacman's own steps, as it writes them without a terminal.
        if ((m = clean.match(/^(installing|upgrading|reinstalling|downgrading) (\S+)\.\.\.$/))) { stage = "install"; stepsDone++; stepName = m[2] }
        else if ((m = clean.match(/^removing (\S+)\.\.\.$/))) { stage = "remove"; stepsDone++; stepName = m[1] }
        else if (/^:: Synchroni[sz]ing package databases/.test(clean)) stage = "lists"
        else if (stage === "snapshot" && /(\d{1,3}(\.\d+)?)\s?% complete/.test(clean)) percent = Math.round(Number(clean.match(/(\d{1,3}(\.\d+)?)\s?% complete/)[1]))
        else if (/^resolving dependencies|^looking for conflicting/.test(clean)) { if (stage !== "download") stage = "resolve" }
        else if (/^:: Retrieving packages/.test(clean)) { stage = "download" }
        else if (/^(checking keyring|checking package integrity|loading package files|checking for file conflicts|checking available disk space)/.test(clean)) stage = "check"
        else if (/^:: Running (pre|post)-transaction hooks/.test(clean)) stage = "hooks"
        else if (/^==> (Making package|Starting build|Starting prepare)/.test(clean)) stage = "build"
        else if (/^Installing (what it needs|\S+$)/.test(clean) && stage === "build") stage = ""
        if ((m = clean.match(/(\d{1,3})\s?%/)) && stage !== "install" && stage !== "download") percent = Math.min(100, Number(m[1]))
        progress = clean.slice(0, 140)
        seen = (seen + " " + clean).slice(-600)
    }

    // ---- how many updates wait ---------------------------------------------------------
    property int updates: -1        // -1 = not known
    // Looks a few minutes after starting and then twice a day; tells you once a day.
    Timer { interval: 5 * 60 * 1000; running: Config.updateNotify; onTriggered: root.countUpdates() }
    Timer { interval: 12 * 60 * 60 * 1000; running: Config.updateNotify; repeat: true; onTriggered: root.countUpdates() }
    onUpdatesChanged: {
        const today = new Date().toDateString()
        if (!Config.updateNotify || updates < 1 || Config.updateToldOn === today || busy.length > 0 || Shell.settingsOpen) return
        Config.updateToldOn = today
        Quickshell.execDetached(["sh", "-c", `
answer=$(timeout 3h notify-send -a Voidline -i voidline-system_update_alt --action=open="$3" "$1" "$2")
[ "$answer" = open ] && qs -p "$4" ipc call shell settingsPage install
true`, "sh", Lang.t("Updates are waiting"), Lang.t("%1 updates for your system.", updates), Lang.t("Show"), Quickshell.shellDir])
    }
    function countUpdates() { if (!count.running) count.running = true }
    Process {
        id: count
        command: ["sh", "-c", "command -v checkupdates >/dev/null || { echo none; exit 0; }; checkupdates 2>/dev/null | wc -l"]
        stdout: StdioCollector {
            onStreamFinished: root.updates = text.includes("none") ? -1 : (Number(text.trim()) || 0)
        }
    }
}
