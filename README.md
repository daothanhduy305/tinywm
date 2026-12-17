<p align="center">
  <img src="docs/icon.png" width="128" alt="tinywm icon">
</p>

<h1 align="center">tinywm</h1>

<p align="center"><b>Your windows, on an endless strip.</b><br>
A scrolling window manager for macOS. No more resizing, overlapping or hunting for windows.</p>

<p align="center"><a href="https://github.com/daothanhduy305/tinywm/releases/latest"><b>Download the latest release</b></a></p>

---

Every new window opens **next to the one you're using**, on the display you're using, and
nothing else changes size.
The strip simply runs past the edge of your screen. Scroll it with one key or a swipe, and
**every window is exactly where you left it**.

tinywm is inspired by [niri](https://github.com/YaLTeR/niri), the scrolling window manager for
Linux, and brings its way of working to macOS.

<p align="center"><img src="docs/demo.gif" alt="tinywm scrolling a strip of windows, changing widths, switching workspaces and opening the overview"></p>
<p align="center"><a href="docs/demo.mp4">▶ Watch the demo with sound</a></p>

## Why you'll like it

- **Nothing jumps around.** Opening a window never squeezes the others. Your layout stays put.
- **Silky motion.** Windows glide into place with a spring, smooth even on 120 Hz screens.
- **One key does it all.** Hold **right ⌘** and use H J K L or the arrows. Your normal ⌘ shortcuts keep working.
- **Workspaces that stack.** Keep projects apart, one strip each. Flick up or down to switch.
- **See everything at once.** Press **right ⌘ + Esc** for an overview of every window, then pick one.
- **Swipe with your fingers.** Drag the strip with three fingers on the trackpad.
- **Every display gets its own strip.** Move windows between monitors with one key.
- **Your rules.** Keep calculators floating, ignore apps entirely, stop chatty apps from stealing focus, or open an app on a chosen display and workspace.
- **Plain-text config.** One small file, reloaded the moment you save it.

## Install

tinywm needs macOS 14 Sonoma or later on a Mac with Apple silicon.

With [Homebrew](https://brew.sh):
```sh
brew install --cask daothanhduy305/tinywm/tinywm
```
Update with `brew upgrade --cask tinywm`. Your permissions and settings stay.

Or download it yourself:

1. Download `tinywm.zip` from the [latest release](https://github.com/daothanhduy305/tinywm/releases/latest).
2. Open the zip and drag **tinywm** into your **Applications** folder.
3. Open **tinywm**. It is signed but not notarized by Apple, so macOS blocks it the first time.
   Open System Settings → Privacy & Security and click **Open Anyway**. The Homebrew cask skips
   this step by clearing the download's quarantine flag.

To update, quit tinywm and replace the app with the new one. Your permissions and settings stay.

**Build it yourself instead** (needs Xcode or the Command Line Tools):
```sh
git clone https://github.com/daothanhduy305/tinywm.git
cd tinywm
scripts/bundle-tinywm.sh --install
```
This puts the app in `~/Applications`.

## Get started

When tinywm first opens, Preferences opens on **About** and lists the permissions:

- **Accessibility** is required. tinywm uses it to move and resize windows.
- **Screen Recording** is optional. It is only for live window pictures while windows move.

About also checks the macOS settings that get in the way: Stage Manager, tiling at screen
edges, click wallpaper to reveal desktop and other window managers. It opens again at launch
while Accessibility is missing. Trackpad clashes are on the Gestures page.

## Preferences

Choose **Preferences…** (⌘,) in the menu-bar menu. The sidebar has General, Overview,
Key bindings, Gestures, Rules and About. Changes write to the config file and apply at once. Your comments and
other lines stay. Hand edits also appear in Preferences. Reset a binding to restore its default.
Click a binding and press the keys to record it. Esc cancels and Delete unbinds.
If another app or macOS takes the shortcut, click the keyboard icon and type it instead.
Leave out the meta key. Type `shift+option+h` or `esc`, then press Return or click **Set**.
You can also edit `~/.config/tinywm/config` yourself.
Launch at login uses the macOS login item.

## Default keys
(All of these are configurable)

Hold **right ⌘** (the "meta" key) and press:

| Key | Does |
|---|---|
| H J K L or ← ↓ ↑ → | Move between windows |
| ⇧ + the same | Move the window itself |
| U / I, ⌥↓ / ⌥↑ or Page Down / Page Up | Workspace below / above (⇧ takes the window along) |
| . / , | Next / previous display (⇧ takes the window along) |
| W A S D | The display above, left, below or right (⇧ takes the window along) |
| R / E | Cycle width: ⅓, ½, ⅔, forward / back |
| F / C | Full width / centre the window |
| = / − | Wider / narrower |
| [ / ] | Stack the window into its neighbour · ⇧] pops it out |
| T | Float or tile the window · ⇧T sets half width |
| V | Focus the floating windows, then the strip again |
| 1 – 9 | Jump to a column |
| Esc | Overview: type to search, pick a window with the arrows or Tab, then Return. At the end, Tab and ⇧Tab move to the next display with a window or match, wrapping round after the last display. Arrows at an edge reach the nearest display that way with a match, even one only partly that way. Esc clears the search, then closes it. |
| Q | Close the window |

**Drag with the mouse.** Hold the meta key and drag any window, anywhere inside it. The other
windows make room, and a slot shows exactly where it will land: between two columns, above or
below a window in a stack, or on another display. Let go to drop it there, or press Esc to
cancel. A floating window simply moves.

Prefer ⌃⌥ over right ⌘, or different keys? Choose them in Preferences or edit the config.

## Make it yours

Open `~/.config/tinywm/config` in any editor. A few lines go a long way:

```
default-width = 0.5            # new windows take half the screen
bind focus-left = n            # remap any key

float    = com.apple.calculator, System Settings
ignore   = com.apple.finder
no-focus = Slack                # never steals focus

send space = cmd+space          # meta+Space opens your launcher
run shift+return = open -na Ghostty
focus-crosses-displays = on     # past the last column, focus moves to the next display
open-on  = Mail -> workspace 2  # an app always opens on a chosen display or workspace
```

There is more: `meta = control-option` picks ⌃⌥ as the meta key, `gap` sets the space between
windows, `width-presets` sets the widths R cycles through, `swipe-fingers = 4` switches swipes
to four fingers, and `unbind` removes a default key. The config file that tinywm creates lists
every option with a short explanation, and adds new ones, commented, when tinywm gains them.

## Good to know

- tinywm only asks for what it needs: Accessibility to move windows, and Screen Recording
  for live window pictures. Nothing leaves your Mac.
- By default, moving windows show as live pictures, which need Screen Recording. To record
  nothing, turn off **Show live window pictures** in Preferences.
  Moving windows then show as cards with the app's icon and the window's title.
- **Open at Login** is in Preferences. It works from the installed
  app, not from `swift run`.
- Quitting tinywm puts every window back where it was.
- tinywm always saves your layout and restores it after a restart, as long as the apps keep their
  windows open. After a reboot it matches reopened windows by app and title, as far as it can.
- macOS can't hide single windows, so windows on other workspaces wait just off screen.
- Floating windows (meta+T, `float` rules, fixed-size windows) keep their own frame and show
  in the overview. Meta+V focuses them one after another and then returns to the strip.

## Known limitations

- **Full-screen apps** (the green button) live in their own macOS Space, outside tinywm's strip.
- **Some windows refuse to resize**, like fixed-size dialogs and a few apps. tinywm floats them.
  A window that won't take its column's width, such as 1Password refusing a narrow one or
  System Settings a wide one, gets a column as wide as the window. A new width or screen asks again.
- **Password fields pause the meta key.** macOS blocks keyboard shortcuts from other apps while
  you type a password. Use ⌃⌥ instead if you need tinywm there.
- **Trackpad swipes clash with macOS gestures** that use the same number of fingers. Preferences
  (Gestures) and the menu bar icon warn you and link to Trackpad settings.
- **Floating windows are not kept on top.** macOS keeps the active app's windows above every
  other app's, and raising another app's window can make that app take the keyboard. Meta+V
  brings a floating window up by focusing it, and the overview shows all of them.
- **macOS Spaces** aren't tracked separately. Use tinywm's own workspaces instead, and keep to
  one macOS Space per display.
- **Built for Apple silicon** and tested on macOS 14 and later. Intel Macs are untested.

## For developers

See [docs/DEVELOPING.md](docs/DEVELOPING.md) for the architecture, tests and how to build the app.

## License

Copyright (C) 2026 BB.

tinywm is free software under the [GNU General Public License v3.0](LICENSE). You may use,
change and share it. If you share a changed version, you must share its source under the same
license. For a license without these terms, contact bodidev@gmail.com.
