#!/usr/bin/env python3
"""Game controller buttons for the game screen, one word per line on stdout:
a b x y lb rb start back left right up down.

Reads every /dev/input/js* (the kernel joystick interface; systemd gives the
logged-in user access to game controllers) and looks for new ones every two
seconds, so a controller plugged in later works too. Xbox layout, which is
what xpad, xone, hid-playstation and Steam's virtual pad report. Only read,
never grabbed: the game and Steam still get every press.
"""
import glob
import os
import select
import struct
import sys
import time

EVENT = struct.Struct("IhBB")   # time, value, type, number
BUTTON, AXIS, INIT = 0x01, 0x02, 0x80
NAMES = {0: "a", 1: "b", 2: "x", 3: "y", 4: "lb", 5: "rb", 6: "back", 7: "start"}
DEAD = 20000


def say(word):
    sys.stdout.write(word + "\n")
    sys.stdout.flush()


def main():
    pads = {}        # fd -> path
    held = {}        # (fd, axis) -> direction already sent
    last_scan = 0.0
    while True:
        now = time.monotonic()
        if now - last_scan > 2:
            last_scan = now
            known = set(pads.values())
            for path in glob.glob("/dev/input/js*"):
                if path in known:
                    continue
                try:
                    pads[os.open(path, os.O_RDONLY | os.O_NONBLOCK)] = path
                except OSError:
                    pass
        if not pads:
            time.sleep(2)
            continue
        ready, _, _ = select.select(list(pads), [], [], 2)
        for fd in ready:
            try:
                data = os.read(fd, EVENT.size * 32)
            except OSError:
                os.close(fd)
                pads.pop(fd, None)
                continue
            for i in range(0, len(data) - EVENT.size + 1, EVENT.size):
                _, value, kind, number = EVENT.unpack_from(data, i)
                if kind & INIT:
                    continue
                if kind == BUTTON and value == 1 and number in NAMES:
                    say(NAMES[number])
                elif kind == AXIS and number in (0, 1, 6, 7):
                    horizontal = number in (0, 6)
                    d = ("left" if horizontal else "up") if value < -DEAD else ("right" if horizontal else "down") if value > DEAD else ""
                    if d and held.get((fd, number)) != d:
                        say(d)
                    held[(fd, number)] = d


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
