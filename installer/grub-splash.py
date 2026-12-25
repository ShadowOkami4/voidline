"""Add splash to the stock linux-zen entries, preserving all other GRUB bytes."""

import re
import sys
from pathlib import Path

source, destination = map(Path, sys.argv[1:])
config = source.read_bytes()
section = re.search(
    rb"^### BEGIN /etc/grub\.d/10_linux ###\n(.*?)^### END /etc/grub\.d/10_linux ###$",
    config,
    re.MULTILINE | re.DOTALL,
)
if section is None:
    sys.exit("Cannot identify the generated Arch Linux section in grub.cfg.")

body = section[1]
if not re.search(
    rb"^[ \t]*initrd(?:efi)?\b[^\n]*[ \t]/(?:boot/)?initramfs-linux-zen\.img(?:[ \t]|$)",
    body,
    re.MULTILINE,
):
    sys.exit("GRUB does not reference the expected separate linux-zen initramfs.")


def add_splash(match):
    line = match[0]
    options = line.split()[2:]
    if {b"splash", b"single", b"recovery", b"nomodeset"}.intersection(options):
        return line
    return line + b" splash"


updated, matches = re.subn(
    rb"^[ \t]*linux(?:efi)?[ \t]+/(?:boot/)?vmlinuz-linux-zen[ \t]+[^\n]+$",
    add_splash,
    body,
    flags=re.MULTILINE,
)
if not matches or not re.search(rb"^[ \t]*linux.*[ \t]splash(?:[ \t]|$)", updated, re.MULTILINE):
    sys.exit("Cannot find a normal linux-zen GRUB boot entry for Plymouth.")

destination.write_bytes(config[:section.start(1)] + updated + config[section.end(1):])
