# Live wallpapers

A Voidline live wallpaper is a small folder with a QML scene. QML is drawn by
the same GPU renderer as the rest of the shell, so a live wallpaper needs no
browser engine and costs far less than an HTML wallpaper, while being just as
free-form: shapes, images, gradients, particles, text, shaders, anything Qt
Quick can draw.

```
~/.local/share/voidline/wallpapers/live/
  my-wallpaper/
    wallpaper.qml     the scene (required)
    wallpaper.json    name and options (optional)
    preview.png       still image for the picker and the colour palette (optional)
    ...               any other files your scene uses (images, more .qml)
```

The folder name is the wallpaper's id. Pick it in Settings → Wallpaper &
colours, or set `"wallpaper": "live:my-wallpaper"` in the config.

> A live wallpaper is a program that runs inside the shell with your user's
> permissions. Only install wallpapers from people you trust.

## wallpaper.qml

The root must be an `Item`; Voidline makes it fill the screen. Declare only the
parts of this contract you need:

| Member | Kind | Meaning |
| --- | --- | --- |
| `property var theme` | set by the shell | Current colours: `primary`, `secondary`, `tertiary`, `primaryContainer`, `tertiaryContainer`, `surface`, `ink` and `dark` (bool). Updates when the theme changes. |
| `property var options` | set by the shell | Values of the options from `wallpaper.json`, by key. Updates live while the user moves a slider. |
| `function advance(dt)` | called by the shell | Called for every frame Voidline wants drawn, with the seconds since the last call. Move your animation forward here. |

Drive all motion from `advance(dt)` rather than from your own `Timer`,
`NumberAnimation` or `FrameAnimation`. That is what lets Voidline cap the frame
rate, pause the wallpaper on battery and stop it completely while windows cover
the desktop. A wallpaper that animates on its own keeps using power when nobody
can see it.

Minimal example:

```qml
import QtQuick

Item {
    id: root
    property var theme: ({})
    property var options: ({})

    property real t: 0
    function advance(dt) { t += dt * (options.speed ?? 1) }

    Rectangle { anchors.fill: parent; color: theme.surface ?? "#101014" }

    Rectangle {
        width: 200; height: 200; radius: 60
        color: theme.primary ?? "#8E6BFF"
        x: root.width / 2 - 100 + Math.sin(root.t) * root.width * 0.3
        y: root.height / 2 - 100
        rotation: root.t * 40
    }
}
```

Tips for cheap wallpapers:

- Paint complex shapes once (a `Canvas` that never repaints, or an image) and
  then only change `x`, `y`, `rotation`, `scale` or `opacity`. Moving a painted
  item is nearly free; repainting a full-screen canvas every frame is not.
- Size things relative to `width` and `height` so the wallpaper works on any
  screen.
- Use repeatable pseudo-random numbers (see `drift/wallpaper.qml`) rather than
  `Math.random()` in bindings, or shapes jump whenever a binding re-evaluates.

## wallpaper.json

```json
{
    "name": "My wallpaper",
    "author": "You",
    "description": "One line shown in Settings.",
    "options": [
        { "key": "speed", "label": "Speed", "type": "slider", "min": 0.1, "max": 3, "step": 0.1, "default": 1 },
        { "key": "rings", "label": "Show rings", "type": "toggle", "default": true },
        { "key": "tint", "label": "Colour", "type": "choice", "default": "theme",
          "choices": [ { "value": "theme", "label": "Theme" }, { "value": "void", "label": "Void" } ] }
    ]
}
```

Every option gets a control in Settings automatically and arrives in
`options.<key>`. `default` is required and decides the value's type (number,
boolean or text). Option types: `slider` (`min`, `max`, `step`), `toggle`,
`choice` (`choices`).

## Performance settings

Under Settings → Wallpaper & colours, for whichever live wallpaper is in use:

| Setting | Config key | Default |
| --- | --- | --- |
| Smoothness | `liveFps` | 30 |
| Pause behind windows | `livePauseWhenCovered` | on |
| Pause on battery | `livePauseOnBattery` | on |

Behind windows means on that screen alone: its workspace in view holds a window
that is not floating (tiled, maximised or fullscreen). Floating windows leave
most of the desktop in sight and do not count. Desktop widgets follow the same
rule for their live effects, whatever this setting says.

Measured on a Ryzen 7 7840HS at 2560 x 1600, as a share of one CPU core for the
shell process: a still wallpaper 0%, a bundled live wallpaper about 7-8% at
30 fps and about 4% at 15 fps, and 0% while paused.

## Web wallpapers and heavy scenes

- **Web wallpapers** (for example Custom Particles) run in the browser inside
  linux-wallpaperengine (CEF). With a current glibc that browser stops at its
  start: it looks up glibc's functions behind itself and waits for itself
  forever. Voidline starts renderers of web wallpapers with the program's own
  `libcef.so` loaded first (`LD_PRELOAD`), which fixes it, and puts the
  program's folder (`/opt/linux-wallpaperengine`) behind its own library so
  the browser finds its data files.
- **Memory of big scenes.** Every screen runs its own renderer, and each loads
  the scene again. Scenes with many video textures (a room with a dozen
  videos) used a decoder with all cores and a read-ahead buffer for each.
  Voidline's library now gives each video two decoder threads and a short
  buffer. A renderer that takes over 2.5 GB is also stopped before its
  replacement starts, so the two never hold memory together (a short gap).
- **Changing a wallpaper's settings** (the sliders and switches of a scene)
  no longer starts a new renderer when Voidline's library is in use: the shell
  writes them to `$XDG_RUNTIME_DIR/voidline/engine/<screen>.props` and the
  running scene takes them over within a quarter of a second, with no reload
  and no second copy in memory. A restart still happens for the settings that
  are part of the command (sound, particles, frame rate, fit). Not every
  setting of every scene reacts live; some scenes read a value only once.

## The wallpaper on the lock screen

While locked, the wallpaper plays on the lock screen itself, and the
desktop's own copy rests so nothing is drawn twice:

- **Pictures, videos and live (QML) wallpapers** run inside the lock surface
  (silent). The desktop's video or live wallpaper is paused until unlocked.
- **Wallpaper Engine scenes** are drawn by another program, below the lock,
  and cannot be shown through it. With Voidline's build of the renderer the
  lock asks for copy mode 2 (`copy 2` in `<screen>.glass`): the renderer then
  writes a copy of the screen to `<screen>.ppm`, which the lock shows over the
  scene's picture. How often and how large is a setting (Settings → Lock
  screen: `lockFps`, 0 = every frame, the default; `lockSharp`, 0 = the
  screen's width, the default). The line in `<screen>.glass` is
  `copy 2 <fps> <width>`. The renderer keeps
  running only for that; it goes back to copy mode 0 when unlocked. Without
  the patched renderer the lock shows the scene's picture.
- The lock dims the picture (Theme surface at 72 %) so the clock and widgets
  stay readable.
