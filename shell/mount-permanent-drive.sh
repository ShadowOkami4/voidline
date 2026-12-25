#!/bin/sh
# Add one validated filesystem to fstab and mount it without formatting or
# changing files. Called only through pkexec from Storage & drives.
set -eu

mode=${1:-mount}
if [ "$mode" = remove ]; then
    uuid=${2:-}
else
    mode=mount
    uuid=${1:-}
    slug=${2:-}
fi
case "$uuid" in
    ''|*[!A-Fa-f0-9-]*) echo "Invalid filesystem UUID." >&2; exit 2 ;;
esac
case "${PKEXEC_UID:-}" in
    ''|*[!0-9]*) echo "Could not identify the signed-in user." >&2; exit 2 ;;
esac

if [ "$mode" = remove ]; then
    if ! findmnt -rn --fstab -S "UUID=$uuid" >/dev/null 2>&1; then
        printf 'No startup mount entry was present. The current session is unchanged.\n'
        exit 0
    fi
    backup=$(mktemp /etc/fstab.voidline-backup.XXXXXX)
    cp -a /etc/fstab "$backup"
    temporary=$(mktemp /etc/fstab.voidline-edit.XXXXXX)
    awk -v key="UUID=$uuid" '!(tolower($1)==tolower(key) && $2 ~ /^\/mnt\/voidline\// && $4 ~ /x-voidline-managed/)' /etc/fstab > "$temporary"
    chmod --reference=/etc/fstab "$temporary"
    chown --reference=/etc/fstab "$temporary"
    mv -f "$temporary" /etc/fstab
    systemctl daemon-reload
    printf 'Removed the startup mount. The current session is unchanged.\n'
    exit 0
fi

if [ "$mode" != mount ]; then echo "Invalid operation." >&2; exit 2; fi
case "$slug" in
    ''|*[!A-Za-z0-9._-]*|.|..) echo "Invalid mount folder name." >&2; exit 2 ;;
esac

command -v blkid >/dev/null || { echo "blkid is required." >&2; exit 1; }
device=$(blkid -U "$uuid" 2>/dev/null || true)
[ -n "$device" ] && [ -b "$device" ] || { echo "That filesystem is no longer available." >&2; exit 1; }
actual_uuid=$(blkid -s UUID -o value "$device" 2>/dev/null || true)
[ "$(printf '%s' "$actual_uuid" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$uuid" | tr '[:upper:]' '[:lower:]')" ] || { echo "Filesystem UUID changed during the request." >&2; exit 1; }
fs=$(blkid -s TYPE -o value "$device" 2>/dev/null || true)
uid=$PKEXEC_UID
gid=$(id -g "$uid" 2>/dev/null || true)
case "$gid" in ''|*[!0-9]*) echo "Could not find the signed-in user's primary group." >&2; exit 1 ;; esac

pass=2
case "$fs" in
    ext2|ext3|ext4) opts="defaults,nofail,x-systemd.device-timeout=10s" ;;
    btrfs) pass=0; opts="defaults,nofail,x-systemd.device-timeout=10s" ;;
    xfs|f2fs) pass=0; opts="defaults,nofail,x-systemd.device-timeout=10s" ;;
    ntfs)
        pass=0
        if command -v mount.ntfs-3g >/dev/null 2>&1; then type=ntfs-3g; else type=ntfs3; fi
        fs=$type
        opts="defaults,uid=$uid,gid=$gid,umask=022,windows_names,nofail,x-systemd.device-timeout=10s"
        ;;
    ntfs3)
        pass=0
        opts="defaults,uid=$uid,gid=$gid,umask=022,windows_names,nofail,x-systemd.device-timeout=10s"
        ;;
    exfat|vfat)
        pass=0
        opts="defaults,uid=$uid,gid=$gid,umask=022,nofail,x-systemd.device-timeout=10s"
        ;;
    *) echo "Unsupported filesystem type: ${fs:-unknown}." >&2; exit 1 ;;
esac

root=/mnt/voidline
where=$root/$slug
[ ! -L /mnt ] || { echo "/mnt is a symbolic link. Choose a safe mount location." >&2; exit 1; }
[ ! -L "$root" ] || { echo "$root is a symbolic link." >&2; exit 1; }
mkdir -p "$root"
if [ -e "$where" ] && [ ! -d "$where" ]; then echo "The mount location already exists as a file." >&2; exit 1; fi
[ ! -L "$where" ] || { echo "The mount location is a symbolic link." >&2; exit 1; }
mkdir -p "$where"
if ! mountpoint -q "$where" && [ -n "$(find "$where" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
    echo "The mount folder is not empty. Choose another mount location." >&2
    exit 1
fi

existing_fstab=$(findmnt -rn --fstab -o UUID,TARGET 2>/dev/null | awk -v uuid="$uuid" 'tolower($1)==tolower(uuid) {print $2; exit}')
if [ -n "$existing_fstab" ] && [ "$existing_fstab" != "$where" ]; then
    echo "This drive already has a startup mount at $existing_fstab." >&2
    exit 1
fi
mounted_at=$(findmnt -rn -S "UUID=$uuid" -o TARGET 2>/dev/null | head -n 1 || true)
if [ -n "$existing_fstab" ]; then
    if [ -z "$mounted_at" ] && ! mountpoint -q "$where"; then mount "$where"; fi
    printf 'Already set to mount at startup: %s\n' "$where"
    exit 0
fi
if mountpoint -q "$where"; then
    mounted_source=$(findmnt -rn -T "$where" -o SOURCE | head -n 1)
    resolved=$(readlink -f "$mounted_source" 2>/dev/null || true)
    expected=$(readlink -f "$device" 2>/dev/null || true)
    [ -n "$resolved" ] && [ "$resolved" = "$expected" ] || { echo "The mount folder is already used by another filesystem." >&2; exit 1; }
fi

backup=$(mktemp /etc/fstab.voidline-backup.XXXXXX)
cp -a /etc/fstab "$backup"
printf 'UUID=%s\t%s\t%s\t%s\t0\t%s\n' "$uuid" "$where" "$fs" "$opts,x-voidline-managed" "$pass" >> /etc/fstab
systemctl daemon-reload
if [ -z "$mounted_at" ] && ! mountpoint -q "$where"; then
    if ! mount "$where"; then
        cp -a "$backup" /etc/fstab
        systemctl daemon-reload
        rmdir "$where" 2>/dev/null || true
        echo "The drive could not be mounted. The startup entry was rolled back." >&2
        exit 1
    fi
fi
if [ -n "$mounted_at" ] && [ "$mounted_at" != "$where" ]; then
    printf 'Startup mount saved at %s. This session remains mounted at %s.\n' "$where" "$mounted_at"
else
    printf 'Mounted at startup: %s\n' "$where"
fi
