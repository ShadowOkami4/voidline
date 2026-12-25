# Plan: rl-wallpaper-engine, a Rust renderer for Wallpaper Engine scenes

"rl" stands for Rust Linux.

Status: steps 0, 1, 2, 2b, 3 and 4 built and measured (`engine/`,
GPL-3.0-or-later), see the "result" sections below.
Written 2026-12-23.

## Why

Voidline draws Wallpaper Engine scenes with linux-wallpaperengine (C++,
`linux-wallpaperengine-git r643`) plus Voidline's patched library
(`installer/wallpaperengine-audio.sh`). What that costs today, from
`shell/services/EngineRenderer.qml` and its notes:

| Today | Cause |
|---|---|
| about 230 MB for one screen, about 100 MB more per extra screen | one renderer process per screen (needed, because full-screen effects only worked on the first screen of a shared renderer); each loads the scene, its textures and shaders again |
| slow growth, seen from 230 MB to 1.7 GB | textures and buffers not freed; Voidline measures once a minute and starts a fresh renderer past +700 MB |
| twice the memory for a moment when a setting changes | the scene's settings, fps, particles and placement are read only at start, so a second renderer takes over |
| libraries for a browser mapped even for scenes | CEF (web wallpapers), nss, at-spi, cups come with the program |
| sound analysis, scripts, HDR, hidden layers only with Voidline's patch | stock: 8-bit audio up to 5.5 kHz, scripts only on a few values, 8-bit buffers |
| no mouse | Voidline starts it with `--disable-mouse` |

Video wallpapers do not need it (Qt Multimedia in the shell already plays
them), and neither do Voidline's own live wallpapers (QML).

### A heavy scene, measured (2026-12-23)

Workshop 2726523501, "Custom Computer Room", on three screens (1920×1080,
2560×1440, 1920×1080), RTX 3070 with 8 GB, 32 GB RAM without swap. It made
the desktop unusable; what happened and why:

| Seen | Cause in linux-wallpaperengine | rl-wallpaper-engine instead |
|---|---|---|
| 3.3–5.6 GB **per screen**, about 0.6 GB of it the program's own heap, 4.1 GB "shared" memory | 69 textures, nearly all 4096×4096: 220 MB in the package, about 1.6 GB as plain RGBA, 2.1 GB with mipmaps, all uploaded uncompressed. In the package: 27 PNG, 4 JPEG, 27 one-channel masks (R8), 5 MP4, only 2 DXT5. On a full card the NVIDIA driver keeps what does not fit in system RAM | turn each texture once into a GPU format (BC7 for colour, BC4 for the masks: a quarter and an eighth of RGBA) and keep that in a cache on disk, so later starts load it as it is; no CPU copy after upload; textures far larger than the screen they are drawn on are shrunk |
| the same scene three times over | one process per screen, nothing shared | one process, one copy of every texture, shader and video for all screens |
| 5 video textures, each its own mpv | every `.tex` holding an MP4 gets a player with its own decoder and buffers | hardware decoding (VA-API/NVDEC) into one texture per video, shared by all screens; a video not visible (covered, off screen) is paused |
| the graphics card's memory full; then Quickshell could not create an OpenGL context and aborted ("Failed to initialize graphics backend for OpenGL") | no budget: the renderer takes what the scene asks for | a memory budget per card (asked from the driver): past it, textures are scaled down and videos drop to a lower size before anything fails; the shell is told |
| renderers crashed at start (SIGSEGV in `MPV::GLPlayer::render`, "Failed to make egl current") | the video player and the scene share one GL context across threads | one GL (or Vulkan) context per process, videos decoded into textures by the render thread |
| `Cannot parse parameter metadata for u_userSpeed` (another scene, 2114826643) and the scene stops | a shader's parameter comment is read as strict JSON | tolerant parsing (Wallpaper Engine writes loose JSON: numbers like `.5`, trailing commas); a bad parameter gets its default, the scene still runs |
| after the crash, five renderers for three screens (21 GB) | not the renderer's fault: Quickshell restarted in the same process, so the "end with the shell" signal never came (fixed in Voidline, see below) | one renderer owned by the shell's socket: no client for some seconds, it ends by itself |
| a renderer holding 5.5 GB that drew nothing (4 MB on the card) | stuck after a failed context; it never ended on TERM | a watchdog in the renderer: no frame for some seconds, it ends; and the shell kills what does not end |

Voidline guards the current renderer meanwhile (`EngineRenderer.qml`):
renderers note themselves and the next start of the shell ends those
left over; one that does not end on TERM is killed after 5 seconds; with
less than 2 GB RAM or 400 MB on the card left, the renderer started last
stops and its screen shows the preview.

What this means for the goal: the "usual scene" target of 60–120 MB does
not cover scenes like this one. A fair target for it: about 600–900 MB
for all three screens together (compressed textures, about 1.5 GB → 350
MB on the card; one set of videos), which step 0 has to confirm on this
scene too. It belongs in the test set of step 0 next to a light one.

## Goal

One small program, `rl-wallpaper-engine`, that draws scenes on every screen
from one process, shares what screens have in common, and takes its orders
from the shell over a socket like voidlined:

- memory: aim for 60–120 MB for a usual scene on all three screens (today
  about 430 MB, growing). This is an estimate; step 0 measures it before
  anything else is built;
- no restarts: settings, volume, fps, placement and pause change in the
  running scene;
- the features Voidline patched in, from the start: full sound spectrum,
  SceneScript on every value, HDR bloom, hidden parents, glass frames;
- what is missing today: mouse and parallax (the shell passes the cursor),
  correct effects on every screen, scenes that switch without a gap.

Web wallpapers (a whole browser) stay with linux-wallpaperengine. A scene
the new engine cannot draw yet also falls back to it, per background. The
scan in voidlined marks which ones it can draw.

## How

**Drawing.** OpenGL 3.3 / GLES 3 through `glow` on EGL, one
`wlr-layer-shell` background surface per screen (`smithay-client-toolkit`).
One GL context with shared textures. Each screen has its own framebuffers
only. Not wgpu at first: Wallpaper Engine's shaders are a GLSL dialect, and
translating them to GLSL works (linux-wallpaperengine does it). Going
through naga to SPIR-V would need far more fixing per shader. wgpu stays an
option later.

**Files.** `scene.pkg` (PKGV container), `.tex` (TEXV/TEXI/TEXB: DXT1/3/5,
RGBA8, R8, RG88, LZ4-compressed, mipmaps, sprite sheets), `scene.json`,
`materials/`, `effects/`, `models/`, `particles/`, `.mdl` (puppet warp),
shaders with combos and includes. DXT textures go to the GPU compressed
(S3TC), and the decoded copy in RAM is dropped after upload. Most of the
memory saving comes from that and from one texture cache for all screens
(by path, counted, freed when the last scene using it ends).

**Shaders.** A preprocessor for Wallpaper Engine's dialect: combos,
`#include`, `require`, and the uniforms it expects (`g_Time`,
`g_Texture0..7`, `g_ModelViewProjectionMatrix`, the audio spectrum,
parallax, the pointer). Effects run as framebuffer passes with ping-pong
buffers, float buffers for HDR.

**Particles.** On the CPU at first: emitters, initializers, operators,
sprite and rope renderers, drawn instanced. On the GPU only if needed.

**SceneScript.** JavaScript through `rquickjs` (QuickJS, about 1 MB).
The engine API as far as scenes use it: `thisLayer`, `thisScene`,
`engine.registerAudioBuffers`, `engine.frametime`, `input.cursorWorldPosition`,
`shared`, `localStorage`, `setInterval` / `setTimeout`,
`createScriptProperties`, `Vec2` / `Vec3`, `WEMath`, `WEColor`. Scripts on
every value, as in Voidline's patch.

**Sound.** One PipeWire stream for all screens (`pipewire-rs`) on the
default output's monitor. An FFT (`realfft`) into 64 bands from 40 Hz to
16 kHz in 20 ms pieces, as in Voidline's patch. A scene's own sounds play
through PipeWire, so the shell keeps setting their volume as it does now.

**Video in scenes.** GStreamer with VA-API, decoded frames imported as
dmabuf (no copy through RAM). Pure video wallpapers stay in the shell.

**Talking to the shell.** A socket, one JSON object per line: show scene X
on screen Y, set property, volume, fps, pause and resume (instead of
SIGSTOP), cursor position, glass on or off. Glass frames go to the same
files in `$XDG_RUNTIME_DIR/voidline/engine` as now, so `EngineGlass`
stays as it is. `EngineRenderer.qml` keeps its fallback to
linux-wallpaperengine.

**Memory by design.** Everything a scene loads belongs to the scene and is
dropped when it ends. A paused screen can free its framebuffers. The
engine measures itself and reports to the shell, which already watches
for growth.

## Steps

Each step ends with something that runs. Step 0 decides whether to go on.

0. **Trial.** Layer-shell surfaces on all three screens, one GL context,
   `scene.pkg` and `.tex` read, image layers drawn with their textures.
   Measure memory against linux-wallpaperengine on the same scenes. Go on
   only if a still scene on three screens stays under about 80 MB.
   **Done**, see below.
1. **Materials and effects.** Shader preprocessor, effect passes, blending
   modes, the user's properties with their conditions, live property
   changes. A comparison harness draws every scene on this computer and
   compares it with the scene's preview.
   **Done**, see below. 3D cameras moved to step 2b, keyframe animations
   to step 3.
2. **Particles.** **Done**, see below.
2b. **3D scenes.** Perspective cameras, `.mdl` models, lights (7 of the 37
   scenes here have models, 2 have lights), and the particles that live in
   those scenes' 3D space. Also the scene-wide bloom. **Done**, see below.
3. **SceneScript, keyframe animations and sound.** **Done**, see below.
4. **Video layers and scene sounds.** **Done**, see below.
5. **Puppet warp, text layers, mouse and parallax.** Also what scripts
   need from these: layers made by scripts (`thisScene.createLayer`),
   cursor events, and the playing song (media events, its cover).
6. **Into the shell.** `EngineRenderer.qml` starts rl-wallpaper-engine for
   every Wallpaper Engine scene, one process for all screens that show the
   same scene with the same settings. No fallback to linux-wallpaperengine
   (decided 2026-12-24): what rl-wallpaper-engine cannot show yet shows the
   scene's preview with a short error code. Installed by `install.sh`,
   shipped in the package. Renderer side done, see below.

## Step 0: result (2026-12-23)

`engine/` builds `rl-wallpaper-engine` (1.6 MB). What it does: one
layer-shell surface per screen (background layer, no input), one EGL /
OpenGL 3.3 context for all, `scene.pkg` mapped, `.tex` read (all container
versions, LZ4, PNG/JPEG inside, sprite frames), `scene.json` with the
user's properties and conditions, parents (position, scale, angle and
visibility), image and solid layers in order with their blending. Not yet:
effects, particles, scripts, sound, video textures, puppet warp, text.
`--snapshot FILE` saves what was drawn, to compare.

What makes it small:

- hidden layers are never read (also when only a parent is hidden);
- each texture exists once for all screens, sized to the largest size it
  is drawn at (a 4096-pixel picture shown at 1920 is stored at 1920);
- compressed on the card (BC1/BC3 colour, BC4/BC5 masks; the package's own
  DXT kept as it is), no copy kept in memory;
- decoding on up to four threads with at most two pictures waiting, a plain
  averaging filter for shrinking, and a fixed malloc threshold, so freed
  pictures go back to the system (with the `image` crate's resize and
  glibc's default, 140 MB more stayed behind);
- a still scene is drawn when a screen asks, not in a loop: 0 % CPU.

Measured on this computer (three screens, NVIDIA RTX 3070):

| | linux-wallpaperengine | rl-wallpaper-engine |
|---|---|---|
| "Custom Computer Room" (2726523501) | 3.3–5.6 GB per screen, ~4 GB of it textures in the card's spill; desktop crashed | 224 MB in all: 16 MB own, 181 MB driver libraries (shared, from the disk), 25 MB shared; 16 MB of textures on the card; 451 MB at the peak while loading; 0.7 s to load |
| "Purple Minimalist" (2273185883) | about 230 MB for one screen, +100 MB per extra screen (Voidline's notes) | 199 MB in all: 29 MB own, 162 MB driver libraries |
| empty scene (the driver alone) | – | 180 MB: 15 MB own, 160 MB driver libraries |

So the 80 MB goal holds for what the engine itself takes (16–29 MB), not
for the process as `ps` shows it: NVIDIA's GL driver maps about 160 MB of
libraries into every program that draws, Quickshell included. These are
the same pages on disk for every program, so they cost little, but they
count in RSS. The fair comparison is the drop from 3–5 GB per screen to
16 MB of own memory and 16 MB of textures for all three.

The picture matches the scene's preview where the drawn layers go (layer
order, placement, colours, orientation). Layers that only make sense with
their effects show their raw texture: in this scene the monitors show
noise until the "perspective" effect puts it on the screen. Effects will
add framebuffers and shaders, so memory will grow; step 1 measures again.

Decision: go on with step 1.

## Step 1: result (2026-12-23)

Every layer is now drawn by its material's own shader, with its effects.

- **Shaders** (`engine/src/shader.rs`): `#include` (placed before `main`,
  or where it was if the shader calls into it earlier), `#require
  LightingV1`, the `[COMBO]` switches and the settings in uniform comments,
  the HLSL words (`mul`, `lerp`, `frac`, `saturate`, `CAST2`, …), `max` and
  `min` with a scalar on either side, names tested in `#if` that nothing
  defines (0, as in C), whole parts of decimals in `#if`, a stray `#endif`,
  `common.h` for workshop shaders that use it without including it. What
  the driver still refuses is mended from its own messages and compiled
  again: a vector used where a narrower one is meant, `int`/`uint`/`bool`
  mixed, `%` on decimals (HLSL's `fmod`), several declarations in one line.
- **Effects** (`engine/src/effects.rs`, `render.rs`): `effect.json` passes
  with their materials, the scene's overrides per pass, named buffers at
  their scale, `bind`, `copy`. A layer with effects is drawn into a buffer
  the size it has on screen (not the size of its picture), the passes go
  from buffer to buffer, the result onto the screen. Buffers come from a
  pool and go back after each layer.
- **Blend modes** (`colorBlendMode`, 1–32): such layers go through a buffer
  and a blending pass that reads the screen, as in Wallpaper Engine.
- **Compose layers** read the screen under them; without effects they are
  left out (they would put back what is there).
- **Settings**: `usershadervalues` (shader values straight from the
  wallpaper's settings), conditions, and live changes: `set NAME=VALUE` on
  standard input builds the scene again while the old one stays on screen,
  then swaps. Six changes in a row: own memory stays at 17 MB.
- **Textures** repeat unless marked to clamp; videos are recognised in both
  container versions (before, old-style videos were read as pixels: noise).

### Measured

`engine/tools/compare.py` draws every scene on this computer offscreen
(nothing shown) and compares it with its preview. This computer has 37
scenes (and 11 videos, 4 web backgrounds, 8 without a type).
linux-wallpaperengine is not run for this: it took the desktop down with the
heavy scene, and the previews are what the authors meant.

| | |
|---|---|
| scenes drawn | 37 of 37 |
| shaders | 185, none failing (before the fixes above: 10 failing) |
| own memory, worst (960×540) | 56 MB, "Rainy Living Room" |
| buffers, worst (960×540) | 60 MB, "Devilgirl" (24 shaders, 6 effects on one layer) |
| load, worst | 0.4 s |

Live on DP-2 (1920×1080, 30 frames a second, CPU counted from the kernel
between second 4 and 14):

| | own memory | CPU |
|---|---|---|
| "Purple Minimalist" (2273185883, waves) | 16 MB | 0.5 % of one core |
| "Custom Computer Room" (2726523501, 15 layers, 17 shaders) | 49 MB | 1.6 % of one core |

Own memory grew from 16 to 49 MB on the heavy scene against step 0: the
driver keeps the compiled shaders. Still a hundredth of
linux-wallpaperengine's 3–5 GB per screen.

### What the pictures still lack

Counted over the 37 scenes; each is a later step:

| | scenes |
|---|---|
| particle systems | 17 (step 2) |
| text layers | 9 (step 5) |
| sounds | 7 (step 3) |
| 3D models | 7 (step 2b) |
| values set by scripts, shown as stored | 6 (step 3) |
| video textures | 4 (step 4) |
| lights | 2 (step 2b) |
| keyframe animations, shown still | 1 (step 3) |
| the playing song's cover | 1 (step 5, from the shell's media service) |

Where the picture differs from the preview for other reasons, it is the
preview: authors crop or zoom it, or show a moment of an animation.

### Debugging

`RLWE_LIST=1` lists the layers as drawn, `RLWE_LAYERS=n` draws the first n
only, `RLWE_SKIP=part,part` leaves out effects whose file contains a part,
`RLWE_SHADER_DUMP=1` prints the full source of a shader that fails.

Decision: go on with step 2 (particles: 17 of 37 scenes).

## Step 2: result (2026-12-23)

Particle systems are drawn (`engine/src/particles.rs`, `render.rs`). The
particles live on the computer; each frame their corners go to the card in
one buffer and one draw call per system, with the material's own particle
shader (`genericparticle`, `genericropeparticle`).

- **Emitters**: `sphererandom` (flat ring or 3D shell), `boxrandom`; rate,
  bursts (`instantaneous`), delay, duration, one-per-frame, signs, speeds,
  control points.
- **Initializers**: colour, size, alpha, lifetime, velocity, rotation,
  angular velocity (all random within a range, with exponents), turbulent
  velocity (curl noise).
- **Operators**: movement (gravity, drag), angular movement, alpha fade,
  size, alpha and colour change, turbulence, attraction to a control point,
  oscillating alpha, size and position.
- **Renderers**: sprites, sprite trails (stretched along their speed), ropes
  (all particles joined in order, smoothed), rope trails (each particle's
  recent path: the shooting stars).
- **Children**: static (a second system placed relative to the first),
  `eventfollow` (emitted at each parent particle and moving along with it:
  the glow on a shooting star), `eventspawn` and `eventdeath` (a burst where
  a parent particle starts or ends: rain splashes). linux-wallpaperengine
  reads children but does not draw them.
- **Sprite sheets** (animated particle textures): in sequence, once, or a
  random frame per particle.
- **Refraction**: particles that bend what lies behind them get a copy of
  the screen.
- The object's `instanceoverride` (count, rate, size, alpha, speed,
  lifetime, colour), its origin, angles and scale; perspective systems with
  an eye placed so that the plane z = 0 matches the flat view.
- A scene shown later than its start (a snapshot at `--time`, or the computer
  waking up) is simulated up to that moment, at most 20 seconds; `starttime`
  runs a system ahead before it appears.

Emitters, initializers and operators and their defaults follow
linux-wallpaperengine's `CParticle.cpp` (GPL-3.0); children, rope trails
and the catching up are this program's own.

Also fixed on the way: an `#include` inside an `#if` stays in place (it may
need what the `#if` defines first), and an object key set to `null`
(`"image": null` on particle objects) no longer counts.

### Measured

Offscreen over the 37 scenes at second 5: 37 drawn, 215 shaders, none
failing; mean similarity to the previews 0.497 → 0.504 (most particles are
small against a whole picture; "Shimmering Particles" 0.27 → 0.45, "Absolute
Solver" 0.61 → 0.66). Worst own memory unchanged (57 MB, "Rainy Living
Room"); the first run after new shaders shows up to 75 MB while the driver
compiles them, later runs take them from its cache.

Live on DP-2 (1920×1080), CPU counted from the kernel over 8–10 seconds:

| | own memory | CPU |
|---|---|---|
| "Deconstruction of Shooting Stars" (2585831674), 60 frames a second, same settings as the running linux-wallpaperengine | 30 MB | 1.6 % of one core |
| linux-wallpaperengine on the same screen, same scene | 377 MB | 1.7 % of one core |
| "Mount Fuji – Purple v2" (2460424382, 29 systems, ~700 particles), 30 frames a second | 18 MB | 1.4 % of one core |

A frame of "Mount Fuji" takes 0.45 ms of the processor: 0.33 ms drawing (of
which 0.04 ms moving particles) and 0.07 ms handing it to the compositor
(`RLWE_TIMING=1` prints this).

### What is still missing

| | |
|---|---|
| particles in 3D scenes ("Demon Core", "DNA Fragment", "Neon Sunset") | drawn, but too small without the scene's 3D camera (step 2b) |
| the scene-wide bloom ("Shimmering Particles" and others) | step 2b |
| the pointer (control points tied to it sit in the middle) | step 5 |
| sprite orientations other than facing the screen, `mapsequencearoundcontrolpoint`, `vortex` | when a scene here uses them |

`RLWE_PARTICLES=1` prints each system's particles every frame (count, the
first one's position, speed, size, alpha, age).

Decision: go on with step 2b (3D scenes) or step 3 (scripts, animations,
sound); both are about as common here (7 and 6 scenes). Step 2b came first.

## Step 2b: result (2026-12-23)

Built:

- **Models.** `.mdl` files of every version the default projects ship (4, 14,
  23, 26): meshes with their materials, positions, normals, tangents, one or
  two sets of texture coordinates (`engine/src/model.rs` describes the
  layout). linux-wallpaperengine reads none of this: it only reads the warp
  of 2D puppet layers (read here too since step 5e, `engine/src/puppet.rs`). One file here (an old two-part grid in "Audiophile",
  not a scene of this computer) has a layout not yet known and is reported.
- **Camera.** Eye, centre, up, field of view, near and far plane, and the
  camera's shots (`scripts/camera_00.json`) one after another, round and
  round, moving smoothly between their keys. A shot's keys are spread over
  its duration: "Demon Core" stores shots of 300 seconds with keys at 0 and
  40, "Arsenal" shots of 30 seconds with keys at 0 and 30, so the keys are
  taken as parts of the shot, not as seconds.
- **Depth and order.** 3D scenes are drawn into a picture of their own with
  a depth buffer (one per screen size). Solid meshes first, then the ones
  that let light through from the farthest to the nearest (otherwise the
  sun of "Neon Sunset" hides the mountains behind its clear corners).
  Models are solid unless their material says otherwise.
- **Light.** Up to four point lights (colour times strength, reach),
  ambient and sky light, passed as Wallpaper Engine's shaders expect them.
- **Reflections.** Floors that show `_rt_Reflection` ("Fantastic Car",
  "Arsenal") get the models mirrored in the plane y = 0, drawn at half the
  screen's size first.
- **Particles in 3D.** Drawn with the scene's camera, behind models.
- **Bloom.** With Wallpaper Engine's own shaders (threshold at a quarter of
  the size, blurred at an eighth, added), its strength and threshold from
  the scene; also in flat scenes that switch it on.
- **Model textures** get smaller copies of themselves (mipmaps), so they do
  not shimmer far away.

Found on the way and mended for all scenes:

- Shaders that take no matrix (`passthrough` without `TRANSFORM`, used by
  full-screen compose layers) were drawn at half the size in the middle of
  the screen ("Dino Run", "Neon Sunset"). Their corners are now moved
  before drawing.
- Layers that draw the screen so far as their picture ("copybackground",
  the sky of "Neon Sunset") are drawn instead of left out.
- The copy of the screen that layers read is kept per screen size, so
  screens of different sizes no longer make it anew every frame.

### Measured

`tools/compare.py --time 5` over all 37 scenes: 37 drawn, 297 shaders, none
failed. Mean similarity to the previews 0.543 (step 2: 0.504).

| scene | step 2 | step 2b |
|---|---|---|
| Arsenal | 0.372 | 0.545 |
| Demon Core | 0.306 | 0.466 |
| DNA Fragment | 0.373 | 0.498 |
| Fantastic Car | 0.324 | 0.408 |
| Neon Sunset | 0.349 | 0.534 |
| Retro | 0.153 | 0.448 |
| Ricepod | 0.384 | 0.517 |

"Dino Run" (0.682 → 0.642) and "3155025436" (0.636 → 0.597) lose a little:
the first had the half-size compose layer before and shows another moment
than its preview, the second now glows as its settings ask (threshold 0.25).
The similarity measure compares whole pictures and moves little with a
camera that sits elsewhere; the pictures themselves match their previews.

Live on DP-2 (1920×1080, 30 frames a second, beside the running
linux-wallpaperengine):

| scene | processor | own memory | a frame |
|---|---|---|---|
| Arsenal (6 meshes, 2 lights, reflection, bloom) | 0.8 % of one core | 18 MB | 0.17 ms drawing, 0.07 ms handing over |
| Neon Sunset (2 meshes, particles, compose layer, bloom) | 1.3 % of one core | 18 MB | 0.35 ms drawing, 0.06 ms handing over |

### What is still missing

| | |
|---|---|
| camera shake and fades (`camerashake`, `camerafade`) | "Devilgirl" has both on; parallax is done (below) |
| HDR bloom (`bloomhdr…`, `hdr`) | the plain bloom is used |
| skinned or animated models | none here |
| spot and directional lights | none here |

`RLWE_NO_BLOOM=1` leaves the glow out (for finding faults).

Decision: step 3 (SceneScript, keyframe animations, sound) next.

## Step 3: result (2026-12-24)

What scenes here use, counted first (41 scenes with the user's own
projects): scripts in 18 scenes (112 values, 49 different scripts),
keyframe animations in 2, shaders that read the sound in 8.

Built:

- **One object table.** Every object of `scene.json`, also hidden ones,
  with where it is, its scale, angles, colour, opacity, brightness,
  visibility and text. Layers are placed from it through their parents, at
  loading and again whenever something moved an object or a parent.
- **Keyframe animations** (`engine/src/anim.rs`). One curve per component
  (`c0`, `c1`, `c2`), Bézier between keys from their handles, straight where
  the handles are off. Loop, mirror and single, frames per second, length,
  starting paused, relative to the stored value.
- **SceneScript** (`engine/src/live.rs`, `engine/src/prelude.js`), through
  QuickJS (`rquickjs`). Scripts on any value: an object's own values,
  particle values (`instanceoverride`), whether an effect is on, shader
  values of effect passes, and the scene's `general` values (bloom). Each
  script runs in its own scope with `thisLayer`, `thisObject` (the value's
  layer, effect or effect pass), `thisScene`, `engine`, `input`,
  `localStorage`, `shared`, `console`, `createScriptProperties` with the
  settings the scene stores for it, and `import` of `WEMath`, `WEColor`
  and `WEVector`. `init`, `update` every frame, `applyUserProperties` with
  the wallpaper's settings, `destroy`. Layers by name or id, their values,
  their keyframes (play, stop, pause, seek), effects and their materials'
  values, particle systems' play and stop. `Vec2`, `Vec3`, `Vec4`,
  `setTimeout` / `setInterval`. `localStorage` is kept per scene in
  `~/.local/state/rl-wallpaper-engine/storage/`.
- **Safe to run.** Scripts run once per frame for the whole scene, however
  many screens show it. An error is logged (the first three per script)
  and does not stop the others; one that fails 50 times is no longer run.
  One that runs longer than a quarter second (a loop that never ends) is
  stopped at once and not run again. QuickJS may use at most 64 MB.
- **Layers scripts show.** Hidden layers are loaded when their own
  visibility is moved, or when a script that shows and hides layers names
  them ("Dino Run" switches dinosaurs and backgrounds this way). Others stay
  unloaded, as before.
- **Sound** (`engine/src/audio.rs`). One recording of the default output's
  monitor through PulseAudio's interface (PipeWire serves it;
  `libpulse-simple`, no PipeWire headers or clang needed to build), 44.1 kHz
  stereo in 20 ms pieces. Per ear 1024 samples, Hann window, FFT
  (`realfft`), 64 bands from 40 Hz to 16 kHz in decibels, as in Voidline's
  patch, now with left and right apart. 32 and 16 bands are pairs and fours
  of them. Up quickly, down slower, the same on every screen rate. Shaders
  get `g_AudioSpectrum16/32/64Left/Right`, scripts
  `engine.registerAudioBuffers` (left, right, average). Started only for
  scenes that listen, and not for snapshots.

### Measured

`tools/compare.py --time 5` over all 37 scenes: 37 drawn, 297 shaders, none
failed. Mean similarity 0.547 (step 2b: 0.543). Only scenes with scripts
changed, all towards their previews:

| scene | step 2b | step 3 |
|---|---|---|
| Devilgirl (30 scripts on the sound) | 0.562 | 0.614 |
| Femme Soule (22 scripts, 7 keyframe animations) | 0.355 | 0.398 |
| Drunken Goddess (a script moves a layer) | 0.478 | 0.506 |

A snapshot at 5 seconds now shows 5 seconds of scripts: in "Dino Run" the
backgrounds move and the dinosaur walks. The runtime adds about half a
megabyte per scene (own memory 22.1 → 22.6 MB on average). The program
grew from 3.5 to 5.8 MB.

Live on DP-2 (1920×1080, 30 frames a second): "Devilgirl", 30 scripts,
listening: 3.9 % of one core, own memory 40 MB and not growing over 20
seconds, 1.1 ms drawing and 0.05 ms handing over a frame. With music
playing (a second run): 4.2 % of one core, the same memory, 1.2 ms a
frame; the bass moved between 0.13 and 0.49 with the beat, the middle
between 0.02 and 0.20, the treble between 0 and 0.23, left and right apart,
falling to 0 when the music stopped. The analysis is also checked by a
test (a 1 kHz tone on the left lands in its band and ear only).

### What is still missing

| | |
|---|---|
| layers made by scripts (`createLayer`; "Dino Run" coins, a clock) | done in step 5d |
| cursor events and position (`cursorMove`, `input.cursorWorldPosition`) | step 5 with the mouse; the position is the scene's middle |
| media events (`mediaPlaybackChanged`, the song's title and cover) | done in step 5f (MPRIS) |
| text layers (scripts already compute clocks and dates) | step 5 |
| scene sounds (`play()` on sound layers) | done in step 4 |
| puppet animation layers (bones) | done in step 5e |

`RLWE_SOUND_LOG=1` prints the sound levels every two seconds,
`RLWE_NO_SOUND=1` leaves the recording out.

Decision: step 4 (video layers and scene sounds) next.

## Step 4: result (2026-12-24)

Built (`engine/src/media.rs`, through GStreamer):

- **Video textures.** The MP4 inside a `.tex` is read straight from the
  mapped package (no copy in memory). GStreamer picks the decoder: here
  NVDEC on the graphics card for H.264 and H.265. Frames come as NV12, are
  uploaded in place (brightness and colour planes) and turned into colour on
  the card (BT.709 or BT.601, limited or full range) into a picture of the
  size the video is seen at. Shaders read it like any texture. A video
  plays round and round without a gap; only the newest frame is shown (a
  60 fps video drawn at 30 skips every other). Snapshots seek to the drawn
  time, so the same picture comes every time.
- **Scene sounds.** Sound objects (also hidden ones, scripts may start
  them) decoded the same way and mixed into one stream named
  "rl-wallpaper-engine", so the shell finds one stream per wallpaper and
  sets its volume as it does now. Modes as in Wallpaper Engine: loop (the
  files in turn), random (a random file, then a pause of mintime..maxtime),
  single (once); `startsilent` waits for a script. The volume follows the
  user's property.
- **Scripts.** Sound layers: `play()` (from the start), `stop()`,
  `pause()` (play() goes on from there), `isPlaying()`, `volume`.
  Video layers: `getVideoTexture()` with `play`, `pause`, `stop`,
  `isPlaying`, `getCurrentTime`, `setCurrentTime`, `duration`, `rate`,
  seen from `init` on.
- `--volume 0-100`, `--silent`, the command `volume N` on standard input
  (no reload), `--video-decoder hardware|software`.
- All decoders share one CUDA context: the "Studio" scene with three
  videos took 484 MB of own memory with one context each, 325 MB shared.

### Measured

`tools/compare.py --time 5`, all 37 scenes: all drawn, 297 shaders, 0
failed, mean similarity 0.547 → 0.557. "Sleeping ginger cat" (a video
only) 0.339 → 0.632, "Wallpaper Engine Studio" 0.476 → 0.494; the two
rooms whose videos are small screens stayed within 0.005. 21 tests pass
(play modes of a decoded tone, the movie inside a `.tex`, video control
from scripts).

Live on DP-3 at 30 fps:

| scene | processor (one core) | own memory | draw |
|---|---|---|---|
| Devilgirl (scripts, listens, no video) | 4.2 % | 40 MB | 1.2 ms |
| ginger cat (1080p60 video, rain sound) | 8.5 % | 240 MB, steady after 26 s | 1.4 ms |
| Studio (3 videos, one 3840×2160) | 11.4 % | 325 MB, steady | 1.2 ms |

Decoding the cat's video alone in `gst-launch-1.0` takes 5.9 % and 142 MB
(10 MB without the decoder): most of the memory is the NVIDIA driver's
CUDA part that NVDEC needs, growing with the video's size (228 MB for the
4K one). Keeping the decoded frames on the card (`cudadownload`) changed
nothing (229 MB). The way round it is decoding on the processor:
`--video-decoder software` takes the hardware decoders out of the race and
needs `gst-libav` (not installed here; without it the video is left out
with that hint). Copying each frame into a buffer of its own was dropped
(11.4 % → 8.5 % for the cat).

### What is still missing

| | |
|---|---|
| a video's own sound track | not played, as in Wallpaper Engine scenes |
| decoding into GL textures directly (no copy through memory) | would save the copy, not the CUDA memory; later if needed |
| software decoding | built; measured once gst-libav was installed, see below |

Decision: step 5 (puppet warp, text layers, mouse and parallax) next.

Software decoding, measured afterwards with gst-libav (`gst-launch-1.0`,
own memory, one core): the cat's 1080p60 video 72 MB and 22.5 % with one
thread (174 MB with all threads), against 142 MB and 5.9 % on NVDEC; the
4K video 225 MB and 14.6 %, against 228 MB and 4.5 %. Hardware stays the
default; software decoders are given one thread.

## Step 5a: the mouse (2026-12-24)

Built (`engine/src/cursor.rs`):

- **Where the mouse is.** The wallpaper takes no input, so the position
  comes from Hyprland's socket (`j/cursorpos`, asked as often as frames are
  drawn, only while the scene follows the cursor), or from the shell on
  standard input (`cursor X Y` in layout pixels, for Niri; it stops the
  asking). Each screen turns it into its part of the scene (cut to fit and
  centred); a screen the cursor is not on keeps where it left it.
- **Shaders.** `g_PointerPosition` (and `…Last`) in the scene's 0..1, y up,
  as linux-wallpaperengine. `g_EffectTextureProjectionMatrix` is the
  layer's own place on the screen (texture space, y down) instead of the
  identity, so "iris follow cursor" turns eyes towards the cursor from
  where they are: about 9 pixels across a 1080p screen in "Devilgirl",
  against 1 with the identity. `g_ParallaxPosition` is the camera's
  parallax, or the cursor.
- **Camera parallax** (`cameraparallax`, 4 scenes here), as measured in
  Wallpaper Engine 2.9.74 on Windows (the formula of linux-wallpaperengine
  is not what it does): a layer is drawn at origin + (origin − scene
  centre − mouse × mouse influence) × `parallaxDepth` × amount, the mouse
  from the centre in scene units, eased over `cameraparallaxdelay`
  seconds (the delay was not measured). Layers away from the centre so
  sit further out even with the mouse still: without it the eyes of
  "Devilgirl" were 55 units too far down left in their sockets. A missing
  `parallaxDepth` counts as 1 1; a child moves with its topmost parent and
  its own depth does nothing. Seven measured places are a test. Particles
  and models do not move with it yet.
- **Particles.** Control points with flag 1 sit where the cursor is (in
  the object's own space), so mouse trails follow it ("Devilgirl").
- **Sound bands**, matched to Wallpaper Engine on Windows: the desktop
  sound of a Windows recording of "Devilgirl" was played into a silent
  virtual sink that the renderer listened to (`RLWE_AUDIO_SOURCE`), DP-3
  recorded, and the bar heights of both measured frame by frame. Windows'
  bars follow the sound with no easing (they match it at 0 frames' offset
  and fall off at one), and stand about half way. Now: no easing, 4.5 dB
  per octave above 250 Hz, −33 dB … −3 dB mapped straight to 0…1. Height
  quantiles 10/25/50/75/90 %, treble: Windows 0.23/0.37/0.52/0.70/0.86,
  ours 0.24/0.36/0.52/0.64/0.73; bass: 0.26/0.46/0.65/0.82/0.99 against
  0.26/0.42/0.65/0.81/0.88 (before: 0.48/0.63/0.81 and flat). The top
  tenth is still a little lower. `RLWE_FAKE_LEVEL=0.8` draws bars without
  sound.
- The recording also showed that the user's Windows settings for a scene
  (blur, lens distortion, darken … off) matter as much: with the scene's
  own defaults the bars are blurred and bent out of view. They live in
  Wallpaper Engine's `config.json` per profile, and reach the renderer
  through `--we-config PATH [--we-profile NAME] [--we-monitor KEY]`
  (`engine/src/weconfig.rs`, only read): profile `<name>/wproperties/<scene
  file on Windows>/<Monitor0 | group_N>`. The drive letter differs between
  profiles (B:, D:, F: here for the same library) and is left out: the
  scene matches from `steamapps/` on, else by its folder's name (workshop
  id, also of a prepared copy). The profile and key taken by default are
  those that show the scene now on Windows (`wallpaperconfig/
  selectedwallpapers`), with the scene's defaults if nothing is saved
  there. Another profile's settings are only taken if it is named (or the
  only one): then its last chosen monitor, `Monitor0` or the largest
  entry. `--set` still wins.
  In the renderer and not the shell: it is the one that knows the scene
  folder it draws, it works from the command line and for `compare.py`,
  and the shell does not start rl-wallpaper-engine yet; once it does, it
  only passes the file (and a profile, if the user picks one). 10 tests
  on configs shaped like the real one. "Devilgirl" with it takes profile
  ShadowOkami, Monitor0: blur 0, lensdistorsion false, derken 0,
  crtscreen 0.82, eyereaction 0.88 … and draws straight, sharp bars.
- **Scripts.** `input.cursorWorldPosition`, `cursorScreenPosition`,
  `cursorLeftDown`/`RightDown`; `cursorEnter`, `cursorLeave`,
  `cursorMove`, `cursorDown`, `cursorUp`, `cursorClick` for scripts whose
  layer is under the cursor (hit test on its picture, turned and scaled
  with its parents; scripts of the scene's own values always hear them),
  with `worldPosition`, `screenPosition` and `button`. `layer.size` now
  gives the picture's size.
- **Clicks** cannot be seen by a wallpaper: the shell sends
  `button left|right down|up` when the desktop is clicked.
- `--cursor X,Y` (0..1) for snapshots.

Measured: 24 tests (the cursor into the scene on a screen right of
another, events over a layer, the parallax places). All 37 scenes draw,
0 failed. "Devilgirl" at 2560×1440 now matches Windows' picture of the
eye. "Devilgirl" with `irisfollowcursor` on,
live on DP-3 with the mouse moving: 4.1 % of one core, 1.1 ms a frame,
memory steady.

Still missing from step 5: puppet warp (done in step 5e), layers made by
scripts (done in step 5d), media events (done in step 5f), parallax of particles and models (done in
step 5g), and the shell
sending clicks.

## Step 5b: text layers (2026-12-24)

- **A text object is an image layer whose picture is its text**
  (`engine/src/text.rs`), drawn with Wallpaper Engine's own `font` shader
  (coverage × the layer's colour), then through the object's effects like
  any picture: "Devilgirl"'s lines scroll and its shadow copies blur.
- **Size, measured** on "Devilgirl" (pointsize 32, padding 32, stored
  2067×197 for 12 CJK glyphs and 11 spaces): an em is pointsize × 300/72
  pixels, each advance is rounded to whole pixels, a line is ascent plus
  descent (each rounded), padding goes round it all. That gives exactly
  2067×197; it is a test. On screen the glyphs match Windows' picture.
- **Where it sits**: the box grows away from its origin as the text is
  aligned, left-aligned text starts at the origin, right-aligned ends
  there, centred is centred (the guide of "Solver" (3032028646) and the
  date bar of 3769399415 only fit that way).
- **Scripts** change text while the scene runs (clocks, dates, the
  playing song): the picture is drawn again when the text changes; a
  longer text makes picture and layer larger, never smaller than the size
  the scene stores. Before that, "24 DEC 2026" showed as "DEC 20" and a
  clock lost its seconds.
- Lines (`\n`), "limitwidth" (wrapping at spaces, else anywhere),
  "limitrows" with "…", left/centre/right and top/centre/bottom.
- **Fonts**: the scene's own file; `systemfont_…` and glyphs the font
  lacks come from fontconfig (`fc-match`), each file read once.
- `RLWE_TEXT_LOG=1` prints each text a script sets.

Measured: 39 tests. All 37 scenes draw, 0 failed. The 8 scenes with text
show it: "Devilgirl"'s three lines with shadows, clocks and dates in 6
others (three only when their own "show clock" setting is on, as on
Windows), the guide text of 3032028646.

## Step 5c: two-channel textures (2026-12-24)

"Devilgirl"'s jaw did not open to the music. Its teeth and face move with
the `shake` effect (`AUDIOPROCESSING` on), which shifts the picture along
a direction map: an RG88 texture whose red and green are the x and y of
the move. RG88 pictures were put on the card as grey and alpha (red, red,
red, green), so the shader read green as red, 127 everywhere, and nothing
moved.

- RG88 textures now go to the card as they are, as in Wallpaper Engine.
- Shaders that show an RG88 picture as grey and alpha (`genericparticle`,
  `genericropeparticle`, `fur4`, through `ConvertTexture0Format`) get
  `TEX0FORMAT=8` when their first texture is RG88, as Wallpaper Engine
  sets it.
- `RLWE_VALUE_LOG=<uniform>` prints the values of every pass that has
  that uniform.

Measured: 39 tests. Old against new over all scenes, offscreen at second 2:
the built-in projects and all particle scenes are unchanged to the pixel.
"Devilgirl"'s teeth part with the sound (with `RLWE_FAKE_LEVEL=1.2`), and
the shakes of 3416524255 now move. The other differences are clock digits.
Live on DP-3 with music and "Jaw Reaction" at 2 (as in the Windows
recording; the strength is squared, so 2 opens the jaw four times as
wide as the default 1): as wide as on Windows, by eye.

## Step 5d: layers made by scripts (2026-12-24)

`thisScene.createLayer`, `destroyLayer` and `sortLayer` now work. Of the
37 scenes, one uses them: the clock of 2696451767 makes its drop shadow
(off there by default).

- **Made when starting.** Scripts make most layers in `init`. Before the
  scene is built, its scripts run once without drawing (only for scenes
  whose scripts call `createLayer`); the layers they made are added to
  the scene's objects and built with it, as any other object. The
  scripts that then run with the scene get the same layer back when they
  make it again (by order).
- **Made while running.** The scene is built again with them (a note
  says so), the way changed settings rebuild it.
- **What they are.** A path (`"models/x.json"` an image,
  `"particles/x.json"`, `"x.mdl"`) or the keys of a scene object
  (`text`, `font`, `image`, `origin`, …). They start in the middle of
  the canvas unless they say where.
- **Destroyed** layers stay hidden. **Sorted** layers go before the
  layer at that index.
- Scripts now read what scene.json gives a layer (`font`, `pointsize`,
  `horizontalalign`, …), so the shadow gets the clock's font and size.
- A text layer's text starts as its stored value until a script sets it.

Measured: 40 tests (one new: made, destroyed, sorted, made again
without doubling). All 37 scenes draw, 0 failed, as before but for
clocks and wall-clock colours. 2696451767 with "Drop Shadow" on (a copy
of its scene file): the black shadow sits behind the clock in the same
font, size and slant.

## Step 5e: puppet warp (2026-12-24)

Puppet layers now show their figure put together and moving. Of the 37
scenes, one has a puppet: "Ellen Joe" (3429616795), a picture of the
figure's parts (2666 × 2666) with a mesh of 2516 points, 128 bones and
two animations. Before, the parts were drawn as the flat picture, spread
over the screen.

- **The file** (`engine/src/puppet.rs` describes it): the mesh (where each
  point sits in the figure put together, its place in the picture, four
  bones and their weights), the skeleton (`MDLS`: each bone's parent and
  where it rests on it) and the animations (`MDLA`: per bone and frame its
  place, angle and scale). Blocks after an animation's bones are not known
  yet; the next animation is found by its head.
- **Animation layers** of the object (`animationlayers`): each plays its
  animation at its rate, looping, mirrored or once; it moves the bones
  from rest towards it by its blend, or adds what it moves them by
  (`additive`). Its `visible` can be a user setting ("Character
  Animated").
- **Drawing.** Each frame the points are moved by their bones on the CPU
  (about 10,000 small sums) and drawn instead of the layer's quad, with
  the layer's own shader. Its effects (here water waves, sway, three
  shakes and the eyes) work on the figure as on any picture.

Measured: 43 tests (three new: a small puppet read, moved, blended,
hidden and looped; Ellen Joe's file read). All 37 scenes draw, 0 failed,
as before but for clocks and wall-clock colours.
Live on DP-3 for 60 seconds: 3–5 % of one core, own memory 19–21 MB,
steady; the figure whole and moving as on Windows (checked by eye).

## Step 5f: the playing song (2026-12-24)

Scenes now hear what the computer plays. Of the 37 scenes, one uses it:
3769399415 shows the song's title, artist and cover in a panel, colours
the cover's frame after it and hides the panel when nothing plays.

- **Where from.** Players say what they play over D-Bus (MPRIS: Spotify,
  browsers, mpv …), not the shell's media service as planned: the engine
  then needs nothing from the shell. A thread asks twice a second and
  follows the player that plays (the one it followed while it still does,
  else one paused). It starts only for scenes that use it.
- **Events** for scripts, as Wallpaper Engine has them:
  `mediaStatusChanged` (`enabled`), `mediaPlaybackChanged` (`state`:
  stopped, playing, paused), `mediaPropertiesChanged` (`title`, `artist`,
  `albumTitle`, `albumArtist`, `genres`, `contentType`),
  `mediaThumbnailChanged` (`hasThumbnail` and five colours as vectors) and
  `mediaTimelineChanged` (`position`, `duration` in seconds; each second
  while playing, and on a jump). All of it once at the start, then what
  changes.
- **The cover.** From a file, or fetched with curl from the web address
  the player gives (Spotify's covers); cut to a square, 512 × 512 on the
  card. Layers whose `usertextures` name `$mediaThumbnail` (or
  `$mediaPreviousThumbnail`, the one before) show it in that texture's
  place.
- **Its colours** are not measured against Wallpaper Engine: the most
  common colour of the cover (colours in boxes of 32 levels a channel),
  then the next ones that differ from it; text colour: the one of those
  that reads best on the first (contrast 4.5), else black or white
  (`highContrastColor`).
- `RLWE_FAKE_MEDIA="title;artist;cover file"` plays that instead,
  `"stopped"` nothing; `RLWE_NO_MEDIA=1` tells scripts nothing.

Measured: 46 tests (three new: the events reach scripts, a cover's
colours, a cover cut square). All 37 scenes draw, 0 failed, as before but
for clocks and 3769399415, which now shows Spotify's song ("DEMON'S SHOT",
Aiobahn +81) with its cover, and hides the panel when nothing plays.
Live on DP-3 for 60 seconds: 3–5 % of one core; title, artist and cover
shown and changing with the song (checked by eye).

**Memory over time.** Ten minutes of it grew the engine's own memory by
about 7 kB a second, with or without the song, the sound or scripts.
heaptrack (runs stopped at 25 and 85 seconds, compared) found it in
libwayland: events read but never handed out, about one closure per
frame. NVIDIA's EGL (driver 620.85, egl-wayland2 1.0.3 and egl-wayland
1.1.24 alike) with explicit sync puts the screens' buffers on libwayland's
default queue, which nothing reads (wayland-rs reads its own queues, EGL
its per-surface one), so each frame's `wl_buffer.release` stayed there.
Neither swap interval changes that. Implicit sync
(`__NV_DISABLE_EXPLICIT_SYNC=1`) avoids it but costs far more: Devilgirl
24 % of one core instead of 4 %. The engine now hands out what waits in
the default queue after each frame (`engine/src/eglqueue.rs`): EGL's own
handlers get it. Measured after, 2 minutes each with sound and settings:
the media scene 21.8 MB flat at 1 %, Devilgirl 72.0 MB flat at 4 %.
With Spotify playing, own memory grows about 1 MB at each new cover until
the cover and the one before are held; 100 covers decoded one after another
leave nothing behind (a test, `covers_do_not_pile_up`, run by hand).
linux-wallpaperengine on this computer grows alike (about 2 MB a minute
on two of its three screens).
`RLWE_JS_LOG=1` prints the scripts' memory every ten seconds.

## Step 5g: parallax of particles and models (2026-12-24)

The camera's parallax now moves particle objects and models in flat
scenes as it moves pictures: by (place − scene centre − mouse ×
influence) × depth × amount, the place and depth of the object or its
topmost parent. Of the scenes with parallax on, one has particles it
moves: "Devilgirl" (3347872194, amount 0.5), its stars and its mouse
trail. None has models.

- What follows the cursor (the mouse trail's control point) is given the
  cursor moved back by the same amount, so the trail stays under the
  cursor, as with Wallpaper Engine's moved camera.
- 3D scenes: none here has parallax on; not done.

Measured: 46 tests. All 37 scenes draw, 0 failed, and look as before
(the mouse in the middle: an object in the centre does not move), but
for clocks.
Devilgirl's stars ("starsperspective", off in this computer's profile,
so there it moves no particles; the white dots that drift left are part
of the background picture), on and seen at 1280 × 720 with the mouse at
the left and right edge: before, the stars stayed put (centre 405 and
406 px); now they move against the mouse (497 and 314 px, the near
ones most, as the system is perspective). The mouse trail's point stays
under the cursor (in the system's space −1912 instead of −1843 for the
cursor at the left edge, the system drawn 69 units to the right).

## Step 6a: what the shell needs from the renderer (2026-12-24)

Built in rl-wallpaper-engine, for `EngineRenderer.qml` and `EngineGlass.qml`
(the shell side is the shell session's work):

- **One process per scene**, any number of `--screen NAME`: textures,
  shaders, videos, scripts and sound once; each screen only its own
  buffers. "Devilgirl" on DP-3 and HDMI-A-1 from one process: own memory
  74 MB against 72 MB for DP-3 alone (a second process would load all of
  it again), 7.4 % of one core against about 5 %; the full-screen effects
  (CRT, glow, scrolling text) on both screens, which linux-wallpaperengine
  only drew on the first.
- **Error codes.** What cannot be shown ends with `voidline: error N text`
  on standard error and exit status 10 + N, before anything is drawn:
  1 not a scene (web, video, application), 2 the scene's files missing,
  3 scene.pkg broken, 4 the assets folder given does not exist, 5 no
  OpenGL 3.3 (EGL), 6 no Wayland or no layer shell, 7 none of the screens
  asked for, 9 anything else. The shell shows the code over the preview
  and adds its own from 20 on (memory, crashes, given up). Tested: a web
  and a video wallpaper (1), an empty folder (2), a broken package (3), a
  missing assets folder (4), an unknown screen (7).
- **"voidline: drawing"** on standard error once every screen has drawn,
  as Voidline's build of linux-wallpaperengine says it.
- **Commands on standard input**, one per line, besides `set NAME=VALUE`,
  `volume 0-100`, `cursor X Y`, `button left|right down|up`, `reload` and
  `quit`: `pause on|off` (nothing drawn, the scene's sounds silent; live:
  3 instead of 25 CPU ticks in 5 s; better than SIGSTOP, the compositor
  keeps getting answers), `fps N`, `scaling [SCREEN=]fill|fit|stretch`.
- **Placement** `--scaling [SCREEN=]fill|fit|stretch` (the shell's
  `fitFor`): fill as before (pixel for pixel the same); fit and stretch
  draw the scene into a picture of its own shape first and then place
  it, so effects that read the screen see all of it (drawn straight with
  another scale, "Devilgirl"'s effects broke apart). The cursor follows
  the placement. `--no-particles`, `--no-mouse`.
- **Settings file** `$VOIDLINE_PROPS` ("name<TAB>value" lines, as now):
  looked at four times a second, a change builds the scene again (the
  old one stays on screen until the new one is ready).
- **Glass** (`engine/src/glass.rs`): with `$VOIDLINE_FRAMES`, the same
  `<screen>.glass` files as Voidline's patch (size, copy 0|1|2, cards of
  liquid and frosted glass) are drawn over the scene each frame, and
  `<screen>.ppm` copies written (640 px ten times a second, or what copy
  2 asks), read back one capture later so the GPU never waits. Live on
  DP-3: both kinds of card, the copy 640×360.

**Own repository** (2026-12-24): https://github.com/ShadowOkami4/rl-wallpaper-engine
(public, GPL-3.0-or-later); development goes on there (this plan is its
`docs/plan.md`). `install.sh` clones it to `~/.cache/voidline/rl-wallpaper-engine`,
builds it and installs `~/.local/bin/rl-wallpaper-engine` (`RLWE_SRC=DIR`
builds a local checkout); the package builds it as a second source into
`/usr/bin`. Tested: a fresh clone and an update, both installed.

Known: a 16:9 scene on a square screen with fill looks much closer than
expected ("Devilgirl" at 720×720); it was so before, all screens here are
16:9.

## Risks

- **Shaders.** The biggest unknown. Wallpaper Engine's shaders use many
  small dialect quirks, and every scene can bring its own. The comparison
  harness from step 1 is what keeps this honest.
- **Licence.** linux-wallpaperengine is GPL-3.0. Porting its code makes the
  engine GPL-3.0 too. That is possible as a separate program next to the
  MIT shell, but it must be decided before step 0. The alternative is to
  write it only from the file formats, without looking at its code.
- **Wallpaper Engine's files** (assets, shaders) belong to its makers.
  The engine reads the user's own installed copy, as today, and never ships
  any of it.
- **Size of the work.** This is months, not days. Steps 0 and 1 show
  whether the memory goal holds. Steps 2 to 5 can each ship alone, because
  the per-background fallback keeps everything else working.
