# Changelog

## Latest

- Missing programs are reported (notification + Config > General).
- Remaining English texts are translated to Turkish.
- The screensaver waits while anything other than Navidrome plays sound or video.
- The code is split into folders (`core/`, `data/`, `services/`, `modules/`, `windows/`, `widgets/`).
- New installer that downloads the config from GitHub and can leave out the Aula keyboard.

The older entries below use the old file names. Newest work first.

## Code layout (19 files)

- The 97 source files are now 19: the 18-file `Core` inheritance chain became `CoreState.qml` + `Core.qml` (parts keep their old names in banner comments), `Scripts` / `Presets` / `Strings`
  became the singleton `Data.qml`, `I18n` + `I18nTr` became `I18n.qml`, and the `Island*`, `Cc*`, `Cfg*`, `Desktop*`, picker and module files became inline components of
  `IslandWindow.qml`, `ControlCenter.qml`, `ConfigWindow.qml`, `Desktop.qml`, `Overlays.qml` and `Modules.qml`. `VideoWallpaper.qml` stays separate (lazy loading).
  `CHANGELOG.md` moved into this README and `gradtext.frag` into `install.sh`. No behaviour was changed.
- File names in the older entries below are the old ones (see the mapping under "Files").

The entries below are grouped by area (newest work first).

## Language, tabs, settings, secrets, shaders (latest)

- **Interface language** (Config > General): Auto / English / Türkçe. `I18n.qml` gives `I18n.tr("English text")` (the same idea as `qsTr`, which cannot load
  translations in Quickshell); `I18nTr.qml` holds the Turkish texts. Day and month names follow the language too. Untranslated texts stay English.
- **Wi-Fi tab** (new, optional) and **Bluetooth tab** (now optional): switches in Config > General. Wi-Fi: scan, connect, password prompt, forget (right click), power switch.
- **"Lock screen" is now called "Screensaver"** everywhere (menus, Config, README): it never had a password, so the new name says what it is.
  The FIFO commands are unchanged (`LOCK`, `UNLOCK`, `TOGGLE`); `SCREENSAVER` is an extra alias.
- **One settings file**: `~/.config/qs-shell/config` (was `~/.cache/qs_settings`, moved automatically on the first start; directory 700, file 600).
- **Navidrome password in the system keyring** (`secret-tool` / libsecret). Moved out of the file automatically; falls back to the file when no keyring works.
- **GLSL shader wallpapers with neowall**: `.glsl` / `.frag` in the picker, `w/shaders` in the launcher, speed / mouse / pause options in Config > Wallpaper.
  The shell uses its own neowall config file and never edits yours.
- awww is stopped when a shader or an mp4 becomes the wallpaper (and started again for the next image).
- Shader previews in the picker and wallpaper colours from shaders: neowall renders a single frame (`qs-shader.sh`), matugen / ImageMagick read the colours.

## Performance and memory

- **Window count without forking.** The auto-hide island used to start `bash` + 2x `hyprctl` + `jq` every 1.5 s (0.6 s when fast).
  It now asks Hyprland over the IPC socket the shell already has open (`refreshToplevels()` / `refreshMonitors()`) and counts in QML.
  If a Quickshell build does not provide that data, the old process path is used automatically.
- **cava only runs while it can be seen**: not while its widget is hidden, a fullscreen window is open, or the lock screen is up.
  Frame rate 30 -> 24, identical frames (silence) are skipped, and the per-bar height animation is gone.
- **fetch is cheaper**: colour conversions are cached, and the frame rate can be capped per place
  (Config > Extras: 5 / 10 / Full = 20 fps). The desktop widget defaults to 10 fps. fetch stops under the lock screen and under fullscreen windows.
- **Hidden desktop widgets are not created at all.** Before, a hidden widget kept its window, bindings and timers alive.
  The window hides at once; the object is destroyed 60 ms later (never inside the click handler that hid it).
- **mp4 wallpapers can be played by `mpvpaper`** (see Wallpaper). This is what keeps the shell small: Qt Multimedia + ffmpeg
  grew the shell by several hundred MB that were never given back.

## Optional parts (loaded only when switched on)

Four parts are separate files and are not loaded at all while their switch is off (no process, no timer, no objects).
They are created with an `Instantiator` whose `active` follows the switch.

| Part | Switch | File(s) |
|---|---|---|
| Aula F75 Max keyboard RGB | Config > Extras | `ModKeyboard.qml` |
| Server monitor (ssh / podman watcher) | Config > Connections > Server mode | `ModServerMonitor.qml` |
| Navidrome player | Server mode | `Navidrome.qml` (+ `NavidromeTab.qml`, `NavidromeWidget.qml`) |
| Song download | Server mode | `SongDownload.qml` (+ `SongDownloadTab.qml`) |

- State that the UI reads (`kbEnabled`, `srvState`, `kbBattery`, ...) stays on the root object; only the engine moved into the module.
  Everything that reads `navidrome` / `songDl` checks for null; the control center tabs and the desktop widget are created together with them.
- **Server mode** (default OFF): while off, the island shows what is playing through `playerctl` (title, artist, cover; left click play/pause,
  right click next) and there are no Navidrome / Server tabs, no Navidrome widget and no server monitoring.
- **Aula F75 Max keyboard RGB** (default OFF, needs `~/.local/bin/aula-rgb` and the 2.4G dongle): with it off nothing runs and its pages,
  the Auto-page section and the Bluetooth battery badge are not shown.
- Fixed while moving the server monitor: the "server is down" notification had a body of `NaN` and the "server is back" one read an
  undefined variable. The notification texts are now plain English.

## Wallpaper

- **Video player** (Config > Wallpaper): *Auto* (mpvpaper if installed, else built-in), *Built-in* (Qt Multimedia) or *mpvpaper*.
  `mpvpaper` (optional, AUR: `mpvpaper`) decodes on the GPU, pauses by itself while the wallpaper is covered, and all of its memory goes back
  to the system when you switch to an image. If it dies right after start the shell falls back to the built-in player and says so.
  The shell stops older `mpvpaper` processes before it starts one (`pkill -x mpvpaper`).
- The built-in player is paused while a fullscreen window or the lock screen covers it and resumes afterwards. `WallpaperWindow.qml` now only
  exists while an mp4 is applied **and** the built-in player is used.
- **The picker lists only the chosen folder** (images and mp4). `~/Downloads` is no longer mixed in automatically; type `w/down` in the launcher to
  choose it like any other folder. Steam workshop wallpapers stay separate (`w/live`).
- **awww** draws image wallpapers (a ~2.5 MB daemon, started automatically; `swww` is tried if `awww` is missing). Transition: `grow`.
  The last wallpaper is restored silently when the shell starts. Config > Wallpaper > "Follow the shell's animation speed": turn it off to use a
  separate "Wallpaper transition speed" slider (25% - 400%).

## Theme (matugen)

- Applying a wallpaper runs `matugen image ... --prefer saturation --json hex`. The palette goes to `~/.cache/qs_matugen.json`, the accent
  (primary) to `~/.cache/qs_theme_accent`. (matugen 4.x refuses to produce colours without `--prefer` when there is no terminal.)
- Config > Extras: scheme type (Tonal Spot, Vibrant, Expressive ...), palette preview, "Re-extract from wallpaper", and an option to run the
  templates of `~/.config/matugen/config.toml` (kitty, gtk, ...) on every wallpaper change.

## Lock screen (no hyprlock)

- `LockScreen.qml` + `Core17LockClipboard.qml`. hyprlock is not called anywhere.
- **Idle**: Quickshell's `IdleMonitor` (ext-idle-notify), **hypridle is not needed**. 1-60 min in Config > Extras (default 5). It does not lock while a
  fullscreen window is open or while another player is playing (checked with `playerctl -a`, Navidrome excluded; it waits 30 s and asks again;
  can be turned off in Config > Extras).
- **Locking**: switches to an empty workspace (`workspace empty`) and covers all screens. Click / touch / any key unlocks and goes back to the
  previous workspace. Input is ignored for the first 0.7 s so the key that locked does not unlock at once. If the control center is open it is closed first.
- **Manual**: Power menu > Lock, the lock button in the control center, or `echo LOCK > /tmp/qs_fifo` (`echo UNLOCK > /tmp/qs_fifo`).
- **Animation**: the clock grows out of the island pill to the middle of the screen (the wallpaper appears at the same time), the emptied pill slides up and
  hides; unlocking is the reverse. Font and colour cross-fade from the pill clock to the lock clock. There is no fake pill: the island's real pill is used
  (lock window on `Top`, island on `Overlay`; the island takes no input while locked). Rolling digits come from `RollingClock.qml`.
- **Look**: current wallpaper with a blur (Config > Extras, 0 = sharp, default 40%), a huge round clock whose digits glow from inside
  (a vertical gradient from matugen *tertiary* to *primary* cut to the digit shapes; glow setting 0 = off, default 60%) and a soft dark shadow.
  Video / Wallpaper Engine wallpapers show their picker preview image. Settings: `lockblur=`, `lockglow=`, `lockmedia=` in `~/.cache/qs_settings`.
- **Easing**: default `Easing.OutBack`; "Overshoot" in Config > Animations (0 = no bounce, like OutCubic). The presets' `over` value is really used now.
- **While locked**: volume / brightness indicators are skipped, notifications are held (they reach the control center list at once, the toast appears
  20 ms after the lock animation ends; at most 4 toasts, newest on top). The island pill does not close while a toast waits.
- **Commands while locked**: every command on `/tmp/qs_fifo` and `/tmp/qs_clip_fifo` is ignored (UNLOCK included). The lock has its own FIFO and it is
  the only one read while locked: `/tmp/qs_lock_fifo` (`LOCK` / `UNLOCK` / `TOGGLE`).

### Setup outside the shell
1. Remove the hyprlock lines from hypridle. If you keep hypridle for other things (screen off, sleep):
   ```
   general {
       lock_cmd = echo LOCK > /tmp/qs_fifo
       before_sleep_cmd = echo LOCK > /tmp/qs_fifo
   }
   ```
   and remove the 5-minute `listener { ... on-timeout = loginctl lock-session }` block (otherwise it triggers twice: harmless but pointless).
2. Change the Hyprland keybind that called hyprlock to `echo LOCK > /tmp/qs_fifo`.
3. Remove `exec-once = hyprlock` from the Hyprland start-up if you have it.

## fetch (areofyl/fetch)

- **Control center > fetch tab** (the old "System" tab with CPU / RAM / GPU gauges was replaced): fetch is a terminal program, so it runs in a fake
  terminal (`script`, util-linux); its frames are shown with ANSI colours mapped to the theme. Drag with the mouse to rotate the logo.
  It only runs while the tab is open. If fetch is missing the tab shows how to install it, with a "Build & install to ~/.local/bin" button
  (needs git, make, gcc; Arch: `yay -S fetch-git`). Install `fastfetch` for your own distro logo. fetch's settings: `~/.config/fetch/config`.
- **Lock screen**: only the logo (`fetch --no-info`) under the clock; it rises from the bottom of the screen with `OutBack` and sinks off screen on unlock.
  It only runs while the lock is up and can be turned off. Nothing is shown (and no error) if fetch is not installed.
- **Desktop widget**: only the spinning logo, transparent background, hidden by default (Config > Widgets > "fetch logo"). Same right-click menu as the other widgets.
- **Config > Extras, for each of the three places** (control center tab / lock screen / desktop widget):
  - logo size (100% = automatic size),
  - **colour**: Default, Accent (follows the wallpaper), Primary / Secondary / Tertiary (matugen), Text or Custom hex. Anything but "Default" paints the
    whole logo in that colour (info text is not touched). On the lock screen and the widget "Default" means Accent; in the control center it means fetch's own colours,
  - **shading mode** (`fetch --shading-mode`): Default (fetch's own config), ASCII, Blocks (2x2) or Sextants (2x3). The shell checks that the installed
    fetch knows the flag; Sextants need a font with the "Symbols for Legacy Computing" glyphs,
  - **max fps**: 5 / 10 / Full (20). fetch draws 20 frames a second, so a cap between two of these steps would round down.
- Qt's StyledText merges real NBSP characters like spaces, so spaces are written as `&nbsp;`.

## Launcher

- `clipboard` (or `clip`): lists the last N copied texts, Enter copies one again; add a word (`clipboard http`) to filter. N = Config > Extras > CLIPBOARD
  (1-30, default 8), "Clear history" wipes it. Text only, kept in memory (reset when Quickshell restarts), at most `clipMax` (60) entries.
- `kill/ name`: force-kills a program (`killall -9`, then `pkill -9` if that fails). This command used to have a different name.
- `w/`: wallpaper folders (see Wallpaper), `> cmd`: run a shell command, `~`: file search.

## Control center and island

- Hovering a button / tab / row plays the same grow animation as keyboard focus and shrinks when the mouse leaves; moving on with the arrow keys continues from
  there (`CcKeyboard.qml`, a passive `HoverHandler`; click, wheel and slider drag work as before). A growing button no longer overlaps its neighbours.
- **Island modes**: the "Island" tile cycles Fixed -> Auto-hide -> **Hidden (hover)** -> Fixed. In Hidden mode the island does not come back by itself even on an
  empty desktop, only when the mouse reaches the top edge (notifications, volume indicator, menus and the lock screen still bring it). The window count is not queried in this mode.
- **Font** (Config > Font): "Follow the GTK font" (default on). Turn it off and type an installed font name + Enter; if it is not installed the GTK font is used.
- Extras page: the right column scrolls (it is taller than the page).

## Notifications

- The shell's own feedback (app = Quickshell, Wallpaper, Theme, Command, Kill; `notify-send -a <one of these>` as well) is shown as a toast but is not
  written to the control center list and does not raise the unread counter. Critical (error) ones are still stored. List: `notifNoHistoryApps` (`Core03SettingsFile.qml`).

## Media commands (FIFO)

On `/tmp/qs_fifo` and, while locked, on `/tmp/qs_lock_fifo`: `MEDIA_PAUSE` (Navidrome + all MPRIS players), `MEDIA_PLAY`, `MEDIA_TOGGLE`
(aliases `MEDIA_PLAYPAUSE`, `PLAYPAUSE`, `PLAY_PAUSE`, `MEDIA`), `MEDIA_STOP`, `MEDIA_NEXT`, `MEDIA_PREV`. Example: `echo MEDIA_PAUSE > /tmp/qs_fifo`.

## Privacy, install

- **No personal data in the code**: Navidrome address / user / password, the song download service address, the ssh target and the web search address
  are entered in Config > Connections. They live in `~/.cache/qs_settings` (mode 600, readable by the owner only; the Navidrome password is stored there **as plain text**).
  The web search default is DuckDuckGo.
- **`install.sh`** + `README.md`: installs the dependencies (fully automatic on Arch), builds fetch, puts the config in place. Options: `--check`, `--dry-run`, `--yes`.
  It puts `aula-rgb` into `~/.local/bin`, installs the udev rule with `--aula` (or when asked), compiles the lock screen shader with `qsb` (found in the standard Qt
  folders even when it is not in `PATH`; the prebuilt `gradtext.frag.qsb` is the last fallback). `mpvpaper` is listed as an optional dependency.
