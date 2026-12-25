# Voidline design prompt for Codex and Claude

Use the following brief when implementing or reviewing Voidline desktop UI.

## Your task

Work in the current Voidline checkout. Read the user request, inspect the
running desktop when available, and trace the existing component, settings
model and service before editing. Find the closest working example in the
same surface. Keep changes within the requested interaction. If the task
concerns a widget's editor, preserve the surrounding gallery and desktop map.

Voidline is a Quickshell desktop for Hyprland and Niri. Its visual language
is Material 3 Expressive. The Voidline style joins the frame, bar and panels.
The Windows style uses a bottom taskbar. The macOS style pairs a menu bar
with a dock. Share components, typography, colour roles and behaviour across
the three. Read `shell/core/Style.qml` and `shell/bar/Bar.qml` for geometry.
Keep compositor-specific actions in `shell/compositor/`.

## Visual decisions

- Start with `shell/core/Theme.qml`. Use surface roles to separate the page,
  grouped rows and controls. Pair primary and container fills with their
  corresponding ink roles. Reserve muted ink for secondary information.
  Keep selected, disabled, warning and error states legible in both themes.
- Use `Label` and the theme text scale. Current sizes are 11 and 12 for small
  labels, 14 for body copy, 16 for row titles, 24 for headlines and 44 for
  display text. Large clocks may use heavier display numerals. Use tabular
  figures for changing numbers. Let the title carry the action and use a
  short description only when it explains a consequence.
- Use `MIcon` and `Blob` from `shell/widgets/`. A shaped tonal icon can identify
  a setting or status. Give selected controls a clear fill and a second cue
  such as a check or change of shape. Use theme corner tokens and reserve
  pill shapes for controls that benefit from them.
- Follow the existing `Spring`, `Fade` and `Tint` patterns and the motion
  settings. Avoid permanent animation on static content. Stop expensive
  effects, sampling and preview work when hidden. Keep actions usable with
  reduced motion, disabled blur and static wallpaper.

## Settings and editors

Compare `shell/settings/InterfacePage.qml`, `SegGroup.qml` and `SegItem.qml`.
Use the shared components so the following dimensions track the theme.

- Use a vertical layout with about 24 logical pixels between major sections.
  A group owns its small primary-coloured heading and the 2-pixel row gaps.
  Outer corners are generous, internal corners tight.
- Standard rows use an 18-pixel horizontal inset, 14-pixel vertical padding,
  a 42-pixel icon field and a 22-pixel symbol. Align the title and supporting
  text as one column. Centre the trailing control vertically. Put expanded
  content in `SegItem.extra` so it participates in layout.
- Use `Toggle` for a boolean. Clicking a simple toggle row should change it
  exactly once. Use `Choice` for short alternatives and `Dropdown` when the
  translated labels would crowd the row. Preserve secondary click targets.
- In the widget editor, show a live preview, identity and actions first,
  then variants, functional options and appearance. At small widths stack
  the preview above actions and reduce the variant column count. Let colour
  swatches wrap and keep the custom picker beside its owning setting.

## Widgets and transient surfaces

- Register kinds and defaults in `shell/services/Widgets.qml`. Use
  `WidgetView.qml` for the same rendering in previews and on the desktop.
  Reuse `WidgetCard` and `Widgets.palette`. Respect bare backgrounds, custom
  accents, scaling, alignment and the user's existing positions.
- Glass cards publish a glass context (`widgetGlass`, `widgetBackdrop`,
  `widgetLive`, `widgetTint`; `Theme.glassContext`). Inside one, build from
  the shared controls and they follow: a filled `Pressable` or `IconBtn`
  becomes a `GlassSlab` tinted with its colour (it bends more when hovered and
  gives in when pressed), `Toggle`, `ExpSlider`, `Blob` and `Well` turn
  see-through. Draw a moving or selected highlight as a `GlassSlab`, put
  `Theme.ink` on glass instead of an "on accent" colour, and pass `live` to
  anything that animates on its own.
- Left/right alignment changes content placement. Preserve reading order
  for times, percentages, date grids and low-to-high scales. Check long city
  names, unavailable data, no battery, zero values and muted audio.
- For transient feedback, follow `shell/panels/Osd.qml` and
  `ReloadNotice.qml`. Use the focused output and a short localized message.
  Passive overlays should never intercept input or reserve desktop space.
  Keep technical details in logs and private content off the lock screen.

## Before handing back

1. Keep English strings in `Lang.t()` and add German entries to
   `shell/core/lang/de.js`. Check the longer translation at narrow widths.
2. Verify keyboard focus, accessible labels, mouse and touchpad interaction,
   selected states, resizing, fractional scaling and scrolling. Check a
   small Settings window (820 × 520) and the standard 1080 × 760 size.
3. Use the Qt 6 tools matching the target system. Follow the reload steps
   in [CONTRIBUTING.md](../CONTRIBUTING.md). Check the running shell log and
   compare screenshots before and after the change. Preserve unrelated edits.
4. Report what changed, where to find it, which styles and compositors were
   tested, any remaining limitations and whether the test desktop was updated.
   Clearly identify previews that use sample data.
