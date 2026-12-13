"""One frozen image per output. Map GTK logical pointer positions to source pixels."""
import math
import subprocess
import sys


def pixel(x, y, width, height, image):
    def index(pos, length, pixels):
        return min(pixels - 1, max(0, math.floor(pos * pixels / max(1, length))))
    return index(x, width, image.get_width()), index(y, height, image.get_height())


def run():
    # Load layer-shell before GTK so its Wayland hooks are installed.
    import ctypes
    ctypes.CDLL("libgtk4-layer-shell.so.0", mode=ctypes.RTLD_GLOBAL)
    import gi
    gi.require_version("Gtk4LayerShell", "1.0")
    gi.require_version("Gtk", "4.0")
    gi.require_version("Gdk", "4.0")
    from gi.repository import Gtk4LayerShell as Layer
    from gi.repository import Gdk, Gtk, GLib
    import cairo
    from io import BytesIO

    Gtk.init()
    if not Layer.is_supported():
        return 2
    loop = GLib.MainLoop()
    windows = []
    captures = []
    for monitor in Gdk.Display.get_default().get_monitors():
        name = monitor.get_connector()
        if not name:
            return 2
        data = subprocess.check_output(["grim", "-o", name, "-t", "png", "-"], timeout=8)
        captures.append((monitor, cairo.ImageSurface.create_from_png(BytesIO(data))))
    if not captures:
        return 2

    def overlay(monitor, image):
        window = Gtk.Window()
        windows.append(window)
        Layer.init_for_window(window)
        Layer.set_namespace(window, "voidline-colour")
        Layer.set_monitor(window, monitor)
        Layer.set_layer(window, Layer.Layer.OVERLAY)
        Layer.set_exclusive_zone(window, -1)
        Layer.set_keyboard_mode(window, Layer.KeyboardMode.EXCLUSIVE)
        for edge in (Layer.Edge.TOP, Layer.Edge.BOTTOM, Layer.Edge.LEFT, Layer.Edge.RIGHT):
            Layer.set_anchor(window, edge, True)
        canvas = Gtk.DrawingArea()
        canvas.set_cursor_from_name("crosshair")
        window.set_child(canvas)
        point = None

        def sample(x, y):
            i, j = pixel(x, y, canvas.get_width(), canvas.get_height(), image)
            offset = j * image.get_stride() + i * 4
            rgb = int.from_bytes(image.get_data()[offset:offset+4], sys.byteorder) & 0xffffff
            return i, j, f"#{rgb:06X}"

        def draw(widget, ctx, width, height):
            ctx.save()
            ctx.scale(width / image.get_width(), height / image.get_height())
            ctx.set_source_surface(image)
            ctx.get_source().set_filter(cairo.FILTER_NEAREST)
            ctx.paint()
            ctx.restore()
            if point is None:
                return
            x, y = point
            i, j, value = sample(x, y)
            # A 13 x 13 source patch with the selected pixel in the middle.
            left = max(0, int(x + 24 if x + 168 < width else x - 164))
            top = max(0, int(y + 24 if y + 200 < height else y - 196))
            ctx.translate(left, top)
            ctx.set_source_rgb(.075, .07, .10)
            ctx.rectangle(0, 0, 140, 166)
            ctx.fill()
            ctx.save()
            ctx.rectangle(5, 5, 130, 130)
            ctx.clip()
            ctx.translate(65, 65)
            ctx.scale(10, 10)
            ctx.set_source_surface(image, -i, -j)
            ctx.get_source().set_filter(cairo.FILTER_NEAREST)
            ctx.paint()
            ctx.restore()
            for colour, stroke in [(0, 3), (1, 1)]:
                ctx.set_source_rgb(colour, colour, colour)
                ctx.set_line_width(stroke)
                ctx.rectangle(64.5, 64.5, 11, 11)
                for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
                    ctx.move_to(70 + 7*dx, 70 + 7*dy)
                    ctx.line_to(70 + 26*dx, 70 + 26*dy)
                ctx.stroke()
            ctx.select_font_face("monospace", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
            ctx.set_font_size(18)
            ctx.move_to(30, 157)
            ctx.show_text(value)

        def move(controller, x=None, y=None):
            nonlocal point
            point = None if x is None else (x, y)
            canvas.queue_draw()

        def click(gesture, count, x, y):
            if gesture.get_current_button() == 1:
                value = sample(x, y)[2]
                if subprocess.run(["wl-copy"], input=value.encode(), stdout=subprocess.DEVNULL).returncode == 0:
                    print(value, flush=True)
            loop.quit()

        def key(controller, keyval, code, mods):
            if keyval == Gdk.KEY_Escape:
                loop.quit()
                return True
            return False

        canvas.set_draw_func(draw)
        motion = Gtk.EventControllerMotion()
        motion.connect("enter", move)
        motion.connect("motion", move)
        motion.connect("leave", move)
        canvas.add_controller(motion)
        gesture = Gtk.GestureClick()
        gesture.set_button(0)
        gesture.connect("pressed", click)
        canvas.add_controller(gesture)
        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", key)
        window.add_controller(keys)
        window.connect("close-request", lambda *_: loop.quit())
        window.present()

    for monitor, image in captures:
        overlay(monitor, image)
    Gdk.Display.get_default().get_monitors().connect("items-changed", lambda *_: loop.quit())
    GLib.timeout_add_seconds(120, loop.quit)
    loop.run()
    for window in windows:
        window.destroy()
    return 0


if __name__ == "__main__":
    try:
        sys.exit(run())
    except (ImportError, ValueError, OSError, subprocess.SubprocessError) as error:
        print(error, file=sys.stderr)
        sys.exit(2)
