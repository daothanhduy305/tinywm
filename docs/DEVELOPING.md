# Developing tinywm

tinywm is a scrolling window manager for macOS. Windows sit in columns on a strip that slides
under the screen, and workspaces stack vertically, as in niri.

## Targets

| Target | Role |
|---|---|
| `WindowCore` | Geometry types, the `WindowSystem` protocol, clocks, shortcut types and motion constants. No AppKit. |
| `StripModel` | Pure model of columns, stacks, workspaces, displays and the overview. |
| `StripEngine` | Engine that drives the strip: commands, config, rules, gestures and motion phases. |
| `WindowKit` | macOS access: Accessibility, screen capture, hotkeys, trackpad input. |
| `tinywm` | The menu-bar app that wires the above together. |
| `StripTests` | Unit tests for the model and engine. |

## The app target

- `TinyWMApp` in `main.swift` starts the app. It shows the menu, opens Preferences on About the first time or while Accessibility is missing, then waits for that access.
- `Runtime` holds everything that needs that access. The app builds it once, when access is granted.
- `WindowLifecycle` handles what the system reports about windows: arrivals, moves, focus, hides, removals and screen locks.
  A new native tab takes the place of the tab it hides, with the same column, width and overview name.
  A new tab that shows before the old one hides is found in its tab bar, and takes the old tab's place.
  A hidden tab the app lists as a new window stays off the strip until it shows.
  Swapping tabs does not show the minimap.
  A focused window that closes stays on the strip for half a second. Ghostty closes a tab's
  window before it shows the next tab, and that tab then takes the column and keeps focus.
- `WindowTracker` asks the window server about each window several times a second. Most apps
  send no destroyed notification on close, and none when they switch tabs. A window gone from
  the window server is removed. A window that stops being shown makes its app's windows be
  read again, so the tab that replaced it is found. A slower sweep of each app's window list catches the rest.
- `ShortcutCommands` turns each shortcut into its action.
- `StatusMenu` shows the menu-bar menu and reports what the user chooses.

## Build and test

```sh
swift build
swift test
```

Overview matching tests use the pure `OverviewKeys` filter in StripTests.
Tests must not open overview panels or read screen captures or desktop wallpaper. Those can trigger privacy prompts.

If `swift test` reports that the plugin for module `TestingMacros` is not found, pass the
path of the command line tools plugins:

```sh
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

## Run

```sh
swift run tinywm
```

tinywm needs the Accessibility permission. A binary started with `swift run` uses the grant
of the terminal that launched it, so grant access to that terminal.

Live window pictures need the Screen Recording permission. Without it, windows move at once
while live pictures are on.

## Cover mode

By default moving windows show as live pictures through ScreenCaptureKit. Turn off **Show live
window pictures** in Preferences to show cards with the app's icon and the window's title
instead. The choice is stored in UserDefaults under `liveWindowPictures` and applies
from the next motion.

- `ScreenCaptureSnapshots.inert` stops every capture and drops every picture. No capture runs,
  and nothing asks for the Screen Recording permission.
- Every overlay shows a cover instead of a picture: a card in the app's icon colour, blended at
  0.72 over the window background colour, with the icon and the window's title in the middle.
  An app without an icon gets a plain card with the title.
- Covers move with the same springs as pictures and fade the same way. Landing does not wait
  for a fresh picture of a resized window, since a cover fits any size.
- The desktop behind the pictures comes from the desktop picture's file.

`WindowCore/Cover.swift` holds the colour blend, the icon's average colour and what a cover
shows, covered by `CoverTests`. `tinywm/Covers.swift` reads icons and titles, and
`WindowPictures` picks a picture or a cover for `PictureMotion`, the overview and the drag.

## Build tinywm.app

```sh
scripts/bundle-tinywm.sh            # builds build/tinywm.app
scripts/bundle-tinywm.sh --install  # also copies it to ~/Applications (quit tinywm first)
```

The bundle runs without a terminal, appears by name in System Settings → Privacy & Security,
and stores its settings under its bundle ID (`dev.tinywm`; override with `TINYWM_BUNDLE_ID`).

macOS ties permission grants to the app's signature. Without a signing identity the script signs
ad hoc, and the signature changes on every build, so macOS may ask for permissions again. To keep
them across rebuilds, create a code-signing certificate once:

1. Open Keychain Access → Certificate Assistant → Create a Certificate.
2. Name it, for example `tinywm dev`. Set Identity Type to Self Signed Root and Certificate
   Type to Code Signing.
3. Build with `TINYWM_SIGN_IDENTITY="tinywm dev" scripts/bundle-tinywm.sh --install`.

## Releases

Releases are free: signed with the self-signed identity from `scripts/make-signing-identity.sh`,
not notarized. Every release must use the same identity, or users lose their Accessibility grant.

Pushing a tag like `v0.2.0` runs `.github/workflows/release.yml`. It tests, builds with
`scripts/release-free.sh`, publishes the GitHub release, and rewrites `Casks/tinywm.rb` in
`daothanhduy305/homebrew-tinywm`. It needs these repository secrets:

- `SIGNING_P12`: `base64 -i tinywm.p12`, the identity exported from Keychain Access.
- `SIGNING_P12_PASSWORD`: the password chosen at export.
- `TAP_TOKEN`: a token that can push to the tap repo.

`scripts/release-free.sh 0.2.0` builds the same zip locally. `scripts/release.sh` is the notarized
route and needs a paid Apple Developer ID.

## Preferences

Choose **Preferences…** (⌘,) in the menu-bar menu. The sidebar has General, Overview,
Key bindings, Gestures, Rules and About. About shows the version, the permissions and the macOS settings that get in the way. Changes write to the config file and apply at once. Your comments and
other lines stay. Hand edits also appear in Preferences. Reset a binding to restore its default.
To change a binding, click it and press the key, with or without the meta key. The button
lights up while it waits. Esc cancels and Delete unbinds.
If another app or macOS takes the shortcut, click the keyboard icon and type it instead.
Leave out the meta key. Type `shift+option+h` or `esc`, then press Return or click **Set**.
You can also edit `~/.config/tinywm/config` yourself.
Launch at login uses the macOS login item.
tinywm's own windows (Preferences) float and appear on the overview's shelf.

`ConfigEdit.swift` in StripEngine edits text without macOS types. It keeps trailing comments,
uses the last active setting, and removes earlier active duplicates. Repeating rules and commands
use file line numbers. `ConfigFile.write` reads fresh text, writes through symlinks, and reloads.
The app watches the file before Accessibility is granted. Runtime and Preferences both observe it.
SwiftUI stays in the tinywm target, hosted by an NSWindow.

## tinywm configuration

tinywm reads `~/.config/tinywm/config` (or `$XDG_CONFIG_HOME/tinywm/config`). The file is
optional: without it, or for any line you leave out, the defaults below apply. Preferences
creates it from a commented template on the first change. The file reloads by itself when you
save it. When a newer tinywm brings a setting or binding the file does not mention, at launch it
adds it at the end,
commented, showing the default. A line that cannot be read is
skipped, and **Config Errors** in the menu lists it with its line number.

```
# comments and blank lines are ignored
meta = right-command            # or control-option
gap = 8
default-width = 0.333
width-presets = 0.333, 0.5, 0.667
focus-border = on               # marks the focused window, tiled or floating
focus-border-color = 16fffa # hex rrggbb or rrggbbaa (aa is opacity); no #, which starts a comment
swipe = on          # trackpad swipes on or off
swipe-fingers = 3   # 3 or 4
pinch-overview = on # pinch opens the overview; spread closes it
pinch-fingers = 5   # 4 or 5, thumb included
center-focus = off              # on: scrolling to a window centres it, unless that would show space past the strip's ends; a swipe settles on a centred column
overview-as-mission-control = off # on: ⌘Tab opens the overview instead of the macOS app switcher
overview-switch-on-release = on  # off: the overview stays open on the previous window; ⌘Tab again confirms
overview-moves-pointer = off     # on: picking a window in the overview moves the pointer to its centre
overview-on-control-up = off     # on: ⌃↑ opens the overview instead of Mission Control
overview-on-control-down = off   # on: ⌃↓ opens the overview for the focused app
overview-floating = vertical      # vertical, horizontal or off: the shelf of floating windows in the overview
focus-crosses-displays = off    # on: focus and move continue past the strip's ends onto the next display
bind focus-left = n             # the meta key is implied
bind move-left = shift+n
unbind focus-left-arrow         # removes a default binding
```

- Keys: letters, digits, `left right up down pageup pagedown esc tab return space`, and
  `= - [ ] , . / ; ' \ `` ` `` (also spelled `equal minus leftbracket rightbracket comma period slash
  semicolon quote backslash grave`).
- Extra modifiers: `shift`, `option` and `control`, joined with `+` (`shift+option+left`,
  `control+h`). With `meta = control-option` the extra modifier is `command` instead of
  `option`, and `control` is not available, since ⌃ is already part of the meta key.
  You can write `alt` or `opt` for `option`, `cmd` for `command` and `ctrl` for `control`.
  You can use spaces around `+` in `bind` lines and Preferences, but the key in a `run` or `send` line must have no spaces.
- If two lines put actions on one key, the later line wins and the clash is reported. A line
  that takes the key of a shipped default unbinds that default without a report.
- Action names are listed in the table below and in the template.

### Your own shortcuts

`run` ties a key to a shell command, and `send` ties it to another key combination. The key
follows the binding rules above, so it can take a default's key.

```
run shift+return = open -na Ghostty   # /bin/sh -c, with Homebrew on the PATH
send d = cmd+space                    # press ⌘Space, for a launcher
```

- `send` modifiers are `cmd`, `shift`, `option` and `ctrl`. The right ⌘ that is still held is
  left out, so the app sees exactly the combination written.
- tinywm marks the keys it sends, so its own event tap lets them through.
- A `#` starts a comment, also inside a command.

### Rules

Rules say how tinywm treats particular apps or windows. Each line names an app by bundle ID or
app name (case-insensitive, exact match), optionally followed by a colon and a window title
substring in quotes. Several patterns can share a line, separated by commas.

Patterns can be looser than an exact name:

| Pattern | Matches |
| --- | --- |
| `Slack` | The app named Slack, or the bundle ID `slack`, ignoring case. |
| `com.jetbrains.*` | Any bundle ID or name that fits, with `*` standing for any run of characters. |
| `/^micro/` | A regular expression, found anywhere in the bundle ID or the name, ignoring case. |
| `Brave Browser: "/meet\.google/"` | A regular expression for the window title. A plain title is a substring. |

A comma inside slashes or quotes does not split the line.

| Kind | Effect |
| --- | --- |
| `float` | Matching windows open floating, off the strip. Meta + T tiles one. |
| `ignore` | The app is not managed at all; its windows return to where they were. Takes no title. |
| `no-focus` | New windows join without taking focus or scrolling the strip. If the app takes focus on its own, focus goes back to the window that had it. |
| `open-on` | New windows open on a display, a workspace, or both, as in niri's `open-on-output` and `open-on-workspace`. |

```
float    = com.apple.calculator, System Settings
float    = Brave Browser: "Picture in Picture"
ignore   = com.apple.finder
no-focus = Slack, com.spotify.client
open-on  = /^microcube/ -> workspace 2
open-on  = Slack, Pulse -> display LS37D80xU workspace 1
```

An `open-on` line has the patterns, then `->`, then `display <name>`, `workspace <n>`, or both.

- `display <name>` matches the start of the display's name, ignoring case, such as `Built-in`.
  If no connected display matches, the window opens where it would without the rule.
- `workspace <n>` counts from 1 at the top workspace. A number past the last workspace means a
  new workspace below it, since empty workspaces between others close.
- The rule applies to windows that open while tinywm runs, not to windows already open.
- The window does not switch your view. It takes focus only when it opens on the display and
  workspace you are on. If the app brings its window to the front itself, tinywm follows it.
- When several `open-on` lines match a window, the first one wins.

- Each kind may appear on any number of lines; the effective set is the union of all of them.
- Rules win over tinywm's own guess about which windows can be tiled.
- Rules apply as soon as the file reloads. Newly ignored apps are released, apps no longer
  ignored are tiled, and a float rule also floats matching windows that are already tiled.
- A `no-focus` app that comes to the front without a click or key press in the last 0.4
  seconds is treated as acting on its own. Clicks, Cmd-Tab and tinywm's own focus keys still work.

## tinywm shortcuts

The meta key is right ⌘ by default; set `meta = control-option` for ⌃⌥. Vim letters and arrow
keys both work out of the box.

| Shortcut | Action | Config name |
| --- | --- | --- |
| Meta + H / J / K / L | Focus left, down, up, right | `focus-left` `focus-down` `focus-up` `focus-right` |
| Meta + arrows | The same | `focus-left-arrow` and so on |
| Meta + ⇧ + H / J / K / L, or arrows | Move the column or window | `move-left` `move-left-arrow` and so on |
| Meta + U / I | Workspace below / above | `workspace-down` `workspace-up` |
| Meta + ⇧ + U / I | Move the window to the workspace below / above, keeping its width | `workspace-move-down` `workspace-move-up` |
| Meta + ⌥ + ↓ / ↑, or Page Down / Page Up | Workspace below / above | `workspace-down-arrow`, `workspace-down-page` and so on |
| Meta + ⇧ + ⌥ + ↓ / ↑, or ⇧ + Page Down / Page Up | Move the window to that workspace | `workspace-move-down-arrow`, `workspace-move-down-page` and so on |
| Meta + 1 to 9 | Focus a column | `focus-column-1` to `focus-column-9` |
| Meta + R / E | Cycle the column width wider / narrower | `width-cycle` `width-cycle-back` |
| Meta + F | Full width | `width-full` |
| Meta + ⇧ + T | Half width | `width-half` |
| Meta + C | Center the column | `center` |
| Meta + = / - | Wider / narrower | `wider` `narrower` |
| Meta + ] / [ | Stack into the right / left column | `stack-right` `stack-left` |
| Meta + ⇧ + ] | Pop out of the stack | `pop-out` |
| Meta + T | Float or tile the window | `float` |
| Meta + V | Focus the floating windows one after another, then the strip again | `float-focus` |
| Meta + . / , | Focus the next / previous display | `display-next` `display-previous` |
| Meta + ⇧ + . / , | Move the window to the next / previous display | `display-move-next` `display-move-previous` |
| Meta + W / A / S / D | Focus the display above, left, below or right | `display-up` `display-left` `display-down` `display-right` |
| Meta + ⇧ + W / A / S / D | Move the window to that display | `display-move-up` and so on |
| Meta + Esc | Overview | `overview` |
| Meta + Q | Close the window | `close-window` |
| Meta + left drag | Move the window with the mouse | none |

A size HUD shows the new size when a width shortcut resizes a window.

The overview opens on every display with windows, each with its focused window highlighted. It first
waits up to 150 ms for new pictures of the windows on screen, so they don't jump from an old
picture; pictures that arrive later fade in. In the active display's overview, the arrows and the
focus keys held with the meta key move the selection, Tab and ⇧Tab step through windows, Return or
Meta + Esc confirms, and Esc cancels. ⌃↓ also cancels. At either end, Tab and ⇧Tab move to the next
display with a window or search match, wrapping round after the last display.
A search bar at the top of every display holds one shared
query; the bar on the display with the keys is bright and takes typing as soon as the overview
opens, so plain letters type rather than move. Clicking another display's bar moves the keys there.
Search checks the app name and window title. For named windows, it checks only the custom name.
Windows that miss any typed word fade. The selection jumps to the first match.
Tab and the arrows then move among matches only, and the keys cross only to a
display with a match. The bar edits like any text field, with a caret, ⌥⌫, ⌘⌫, ⌥←/→ and paste, while
the plain arrows still move the selection. Esc clears the search before it cancels. The search
covers every display, and when the keys' display has no match, the keys move to one that does. At an
edge, the arrow and focus keys move on to the nearest display that way with a search match, even
one only partly that way, landing on its window at the edge they came in by.
The display the keys steer has the bright ring; the others' rings are faint.
When the active display has no windows, the next display's overview takes the keys. Pointing at a
window on any display highlights it, and a click focuses it and makes its display the active one.
Drag a tiled window picture to move it to a column or workspace on any display. The other pictures
move aside to open a gap. Empty rows above and below let you create a workspace. The picture shrinks
while dragged and grows into its new place. Right-click while dragging to cycle its column width;
the same size HUD shows the new size. When the pointer leaves a display,
its highlight goes back to its focused window, or to the one the keys chose. Each picture casts a
soft shadow and has a faint edge, so light windows stand out from the desktop. `overview-floating`
puts floating windows on a shelf. Its plate spans the available height or width and stays put while
the rows pan. `vertical`
(the default) stacks them down the right side as pictures of the same width, `horizontal` lines them
up along the bottom as pictures of the same height, and `off` shows them at their real place, above
the strip. Floats that open or restore mostly off-screen are centred on their display, keeping their size.
Fullscreen windows sit on the shelf too, after the floating ones; picking one switches to
its Space. While a fullscreen Space is in front, the desktop's windows keep their places.
A window that opens or closes in the background leaves focus on the fullscreen window.
The arrow keys move right into a vertical shelf and left out of it, or down into a
horizontal one. Each picture has its app name and window title under it. Right-click a picture and
choose Rename…, or press Meta + R, to name the selected window. `bind overview-rename = <key>`
moves that key; it works only in the overview, so it can share a key with any other action, and
`unbind overview-rename` leaves only the menu. Return saves. Esc cancels.
The label reads `Name (App)`. The minimap shows the name. Search matches only the custom name.
Clearing the name restores the title and lets you search by app and title again.
Picking a window does not show the minimap. With `overview-as-mission-control = on`
and `overview-switch-on-release = on` (the default), ⌘Tab opens with the previously focused window
selected. Its display takes the keys.
Hold ⌘ and press Tab or ⇧Tab to cycle. Release ⌘ to confirm, or press Esc to cancel.
A quick tap switches to the previous window, even if its pictures are still loading.
Picking tinywm's own window hands key focus from the overview to that window through AppKit.
Closed windows are skipped, so ⌘Tab falls back through the focus history.
With `overview-switch-on-release = off`, ⌘Tab opens on the previous window and the overview stays open. Return or ⌘Tab again confirms.
Holding Tab does not repeat. Releasing ⌘ does nothing, and ⇧⌘Tab keeps its normal behavior.
The right ⌘ key keeps its Meta bindings in right ⌘ mode. Meta + Esc still opens on the current window.
With `overview-on-control-up = on`, ⌃↑ opens on the current window and ⌃↑ again confirms.
If macOS App Exposé or Mission Control is showing, ⌃↑ sends Esc to close it instead.
The Dock's Accessibility notifications track that state, including after the Dock restarts.
tinywm also clears the state when it sends Esc, so a missed exit notification cannot keep it stuck.
With `overview-on-control-down = on`, ⌃↓ opens with only the focused app's windows in scope.
Other apps fade. Search narrows within the app, and Tab and the arrows move among its matches
on every display. Esc and ⌃↓ clear a typed search first, then close. The app scope stays until close.

An app with windows on several displays, such as a browser, may make another of its windows key
right after tinywm focuses one. Within a second and with no click or key press since, tinywm
focuses the window it asked for once more, so focus stays on the display you went to.
`StripEngine/FocusRequest.swift` decides this.

## Dragging windows

Hold the meta key and press the left button anywhere on a managed window. The click does not
reach the app. Once the pointer moves 5 points, the drag begins and the pointer turns into a
closed hand.

- The window's picture follows the pointer at full size, with a shadow. The display shows
  pictures, so no real window moves during the drag. Every screen dims, except for a hole
  around the dragged picture.
- A blurred grey slot shows exactly where the window will land and how big it will be. Each
  half of a column inserts a new column on its side, and so do the gaps and the strip's ends.
  Dropping into a stack is off for now.
- When a target holds for 0.15 seconds, the other pictures move aside as if the window were
  already there, so the slot sits in a real gap. The targets then follow the pictures on
  screen.
- With the pointer within 40 points of a display's left or right edge, the strip scrolls that
  way, faster closer to the edge, up to 1200 points a second. It stops at the strip's ends.
- A target stays until the pointer is 16 points past its zone, so it does not flicker.
- Any tiled display can take the window. Its own slot puts it back.
- On release the real windows take the frames their pictures already show, and the pictures
  fade. Released where no slot shows, or with Esc, the window goes back.
- A floating window's picture follows the pointer, and the window keeps its new place. Let go
  over another tiled display, it floats there. The same goes for one moved by its title bar.
- A press without a drag focuses the window, as the click would have.

The target logic lives in `StripModel/DropTarget.swift`. `dropHint` maps the pointer to a
target, and `DropTracker` adds the hysteresis. `dropLayout` gives the strip as it would be after
the drop, `baseTarget` turns a target found on that layout back into the strip's own indices,
and `edgeScrollSpeed` gives the scroll speed near an edge. `Strip.place` does the move. The
engine shows the layout with `previewDrop`, scrolls it with `dragScroll` and writes it with
`endDrag`. `StripEngine/WindowDrag.swift` runs the drag across displays. `MetaKey` reads the
mouse through its event tap, and `DragOverlay` draws the picture, the slot and the dim.
Shortcuts wait while a drag is under way. The stacking code stays in place behind
`DropStyle.stacking`, and its tests are disabled until it comes back.

## Architecture

The code has three layers.

1. The model modules (`WindowCore`, `StripModel`) are pure. They hold no macOS types and are
   tested directly.
2. `StripEngine` owns the state, applies model changes to windows through the `WindowSystem`
   protocol, and runs the motion phases.
3. `WindowKit` and `tinywm` talk to macOS. They read and write windows through Accessibility,
   take window pictures with ScreenCaptureKit, and read gestures.

When a layout changes, pictures of the windows glide to their new places. The real windows
are written once, a moment after the pictures go up. The pictures fade after the windows land.
The focus ring does not travel with the windows. During a swipe it stays where it is;
when the strip lands it sits where the focused window lands and only resizes.
The ring fades with the movement when swiping or switching to or from an empty workspace.
A window moved by a command (move, stack, pop out, to another workspace or display) shrinks a little, slides over the other
pictures to its new place while they slide too, then grows back. A full-width one that keeps its place shrinks and
grows where it is while its neighbour passes behind it.

When focus comes from a floating or fullscreen window, or Meta + T tiles a float, the strip does not slide.
Its pictures start a little smaller at their new places and grow in.

macOS cannot hide a single window, so columns off the screen wait just past its edge with a
thin sliver showing. When a column partly on screen would spill onto a display beside it,
its window hides past the edge too. A card stands in for its part on screen.
`stripFrames` places the windows. The card shows the window's picture as it would sit on the
strip, so a column cut at the left edge shows its right part. The picture is retaken every
second while the card shows. Without a picture, as with live pictures off, the card is dark
with the app's icon and the window's title. Clicking the card focuses the window.
`blockedPeeks` gives the cards' frames, `StripEngine.peekStrip` the windows' frames on the
strip, and `PeekCards` draws them.
During motion a window with a picture needs no card: its picture moves to its place on the
strip and the overlay cuts it at the screen edge. For a dark card, the overlay draws the same
card over the pictures and under the focus ring, so
the ring passes over it. The window's picture moves to and from the card's spot. The card
springs with it over the picture's part on screen, fading in as the window slides behind it and
out as it comes back. The card's panel shows again under the pictures as they fade.

## Trackpad swipes

Pinch with your thumb and four fingers to open the overview, and spread them to close it.
Set `pinch-fingers = 4` to use your thumb and three fingers instead.
Turn off macOS's matching pinch, change `pinch-fingers`, or set `pinch-overview = off` to leave it to macOS.
Pinch works even with `swipe = off`.
Only fingers that move count, so a palm or thumb resting on the pad does not change the count.
A pinch also reopens the overview while it is still zooming closed. It picks up from where the pictures and labels are.

A swipe starts only when all its fingers move the same way. In a pinch they move toward each other,
so a pinch does not start a swipe even with `swipe-fingers` and `pinch-fingers` the same.
Once a swipe starts, the touch stays a swipe: a pinch with the same fingers is ignored until they lift.

A sideways swipe drags the strip under your fingers and settles on the nearest column.
A quick flick carries on and moves at least one column the way the fingers went.
An up or down swipe drags the workspaces under your fingers. Travel past 0.08 of the trackpad
changes workspace on release. A quick flick also changes workspace. A flick against the travel
springs back. A shorter, slow swipe springs back. The workspaces keep moving at the fingers' speed
after lift. Travel past one workspace moves with resistance. Past either end, the workspace
moves with resistance and springs back. When the main thread falls behind, contact frames waiting for it
are merged, so the strip jumps to the fingers instead of replaying old frames. While that many fingers are down, an event tap keeps the scroll
and gesture events macOS makes from them away from apps, so the app under the pointer does not
scroll or go back. Scrolls stay blocked until one begins in a new touch, so the scroll macOS
restarts as fingers lift, and its momentum, are blocked too. `SwipeShield` decides what to drop;
`ScrollTap` is the tap. macOS's own gestures run before any tap and cannot be stopped. If macOS
also uses that many fingers (switching Spaces, Mission Control or three-finger drag), both react
to every swipe, and the menu shows a warning that opens Trackpad settings. Turn the macOS
gesture off or move it to the other finger count, or set `swipe-fingers` to the count macOS does not use.

tinywm lists the trackpads again after a wake or an unlock.

## Layout persistence

tinywm writes `~/Library/Application Support/tinywm/layout.json` about a second after the layout
changes and on quit. The file maps each display UUID to its workspaces: strips with columns
(width, stacked windows, focused window), scroll, floating windows and the active workspace.
Window IDs like `w3` change every run, so each window is stored as a descriptor: CGWindowID,
bundle ID, title, pid and the name given in the overview, if any. A name comes back with the window
its slot is matched to. After tinywm restarts the CGWindowID always finds it. After the app
relaunches the match goes by title, so a name can be lost, or land on a similar window of the same app.
The last 20 focused windows are saved the same way, so ⌘Tab keeps its history after a restart.

At startup `LayoutPersistence` holds the windows the first scan finds. After a short settle
time, `SavedLayout.plan` matches them to saved slots, each slot used once: first CGWindowID with
the same pid and app, then bundle ID with the exact title, then bundle ID with a similar title. Last, an app's
windows left over take its slots left over, in saved order, so a relaunched browser whose titles
all changed still gets its places.
Each display's workspaces are rebuilt and normalised, written once without motion, and windows
that no slot claimed join the usual way. When tinywm starts while the screen is locked, apps list
no windows, so the restore waits for the unlock and the next sweep.
When a logout, restart or shutdown begins, the layout is saved once and then held, so apps
quitting one by one do not empty it. Displays that are unplugged or switched off keep their
saved layout in the file. The layout is always saved and restored.

Each display setup keeps its own layout. A setup is the set of attached displays, by UUID; their
arrangement and resolution do not count, and turning tiling off for one is not a new setup. When
the setup changes, `StripDisplays.update` keeps the layout of the setup being left. If the new
setup was seen before, every display gets that setup's layout back. A closed window's place goes
to another open window of its app that the layout does not already place. Windows the layout does
not name stay on their display, or join the first display if theirs went away. A window keeps its
place in the other setups while it is fullscreen, on a display that is not tiled, or swapped for
another tab. Closing a tiled window leaves its app in that slot. In a setup not seen before,
windows of a display that went away move to the first display and go back when it returns. The file keeps these layouts
under `setups`, keyed by the sorted UUIDs joined with commas. At startup the current setup's layout
is restored, else each display's own; the other setups are matched against the same windows so a
later switch finds them.
The matching and rebuilding live in `StripModel/LayoutRestore.swift` and are covered by
`PersistenceTests`.

While the screen is locked, windows that go keep their slots until a few seconds after the unlock.
The hold then ends only after a fresh sweep of every app. After a wake apps answer slowly, and
windows come back as the sweep finds them, which can take longer than the wait.
An app that quits during the lock, as one updating itself does, keeps its windows' slots too. Its
new windows wait, and when the hold ends they take those slots, matched by app and title as a
restore matches them. Each window's app and title are noted as the lock begins, since a quitting
app blanks its titles. New windows no slot claims join the usual way.
If an app moves a window from another workspace back on screen, as some do when displays wake,
tinywm parks it again.

When a tiled window closes, its column width is kept for its app in the user defaults. The
app's next window opens at that width. Apps tinywm has not seen yet use `default-width`.

A column first asks its window for its share of the screen. If the window takes another width,
because its app has a minimum or maximum width, the column takes the window's width instead
(`checkFrame` in `StripEngine`). A window still off at a second read 0.3 s later is asked once more
after a short pause, since an app moving to another display ignores size changes for a moment;
only a window still off then counts as refusing. Nothing is saved per app; the fit
lasts until the column's share or the screen changes, and then the window is asked again.
Windows off the screen or trimmed beside another display never change their column's width.

Some apps, like ChatGPT, report a frame bigger than the window they draw. tinywm measures the
horizontal margins from the window server and requests a wider frame so the drawn window fills the slot’s width.

Heights work the same way for a window alone in its column. Some apps, such as Chromium-based
browsers on some displays, come back taller than asked. After the same second ask, tinywm keeps
the taller height and moves the window up so it stays on screen, giving up the gaps.
Snap-backs after a drag are checked too.
