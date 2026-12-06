# Quickshell config for Hyprland

A Quickshell shell for Hyprland: a Dynamic-Island style bar, its own screensaver, desktop widgets and a configuration window.
Interface in English or Türkçe.

> The screensaver is a clock overlay, **not** a security lock: it has no password.

![Desktop: the island pill, date, clock and system gauges](docs/desktop.png)

| Launcher (in the island) | Screensaver |
|---|---|
| ![Launcher listing control center tabs](docs/launcher.png) | ![Screensaver clock](docs/screensaver.png) |
| **Control center** | **Timer** |
| ![Control center](docs/control-center.png) | ![Timer](docs/timer.png) |
| **Themes** | **Animation** |
| ![Themes](docs/config-themes.png) | ![Animation settings](docs/config-animations.png) |

The screenshots come from a virtual screen with a generated wallpaper. Some tabs are switched off by default (Wi-Fi, Navidrome, Server, the keyboard pages),
so they do not appear in them; they are turned on in Config.

## Features

- **Island:** clock, media, notifications, volume / brightness indicator; fixed, auto-hide or hidden mode.
- **Laptop support (optional):** battery in the island, low battery warnings, a power profile tile.
- **Game Mode:** effects and animations off while a `gamemoderun` game is on screen, or by hand from its tile.
- **Control center:** quick tiles, notification history, Bluetooth, optional Wi-Fi, timer, phrases, `fetch` logo.
- **Launcher:** applications, calculator, web search, files, shell commands, clipboard history, force-kill.
- **Wallpapers:** images, mp4 and GLSL shaders, with colors taken from the wallpaper (matugen).
- **Screensaver:** large clock, blurred wallpaper; waits while sound or video is playing.
- **Desktop widgets:** date, clock, visualizer, CPU / RAM / GPU, logo.
- **Looks:** theme presets, fonts, effects and animation speeds, all in the Config window.
- **Optional:** Navidrome player, server monitor, Aula F75 Max keyboard RGB.
- **Missing programs** are reported by a notification and listed in Config > General.

## Contents

[Install](#install) · [Requirements](#requirements) · [Settings](#settings) · [Optional parts](#optional-parts) · [Wallpapers](#wallpapers) ·
[Keybinds](#keybinds-through-fifos) · [Troubleshooting](#troubleshooting) · [Files](#files) · [Changelog](CHANGELOG.md)

## Install

```sh
curl -fsSLO https://raw.githubusercontent.com/ERDQ/qshell/main/install.sh
less install.sh                                 # it is worth reading a script before you run it
bash install.sh                                 # asks before each step, downloads, installs and starts the shell
```

| Option | Does |
|---|---|
| `--check` | only lists what is missing |
| `--yes` / `--dry-run` | no questions / only show what would be done |
| `--optional` / `--no-optional` | also install the missing optional programs / only what is required (asked when neither is given) |
| `--no-deps` / `--no-copy` | only copy the config / only install packages |
| `--no-fetch` | do not build `fetch` (the 3D logo) |
| `--aula` / `--no-aula` | you have / do not have an Aula F75 Max keyboard (without it every trace of it is left out) |
| `--laptop` / `--no-laptop` | laptop support (upower, power-profiles-daemon) on / off; asked when neither is given, `--yes` alone leaves it alone |
| `--glass` / `--no-glass` | the island's glass: builds the [qshell fork of hyprglass](https://github.com/ERDQ/hyprglass) with `hyprpm` and loads `qs-hyprglass.lua` from `hyprland.lua`; asked when neither is given, `--yes` alone turns it on |
| `--repo <url>` | git repository to download from |
| `--local` | install the files next to the script instead of downloading |
| `--no-start` | do not start the shell at the end |

Only missing packages are installed; something that is already there (for example `hyprland-git` or `quickshell-git` from the AUR) is left alone.
On Arch (and Arch based distros) everything is automatic. On Debian / Fedora / openSUSE the packages that exist are installed and the rest
(quickshell, awww, matugen) is listed with where to get it. Then start the shell with `quickshell`, or add `exec-once = quickshell` to your Hyprland config.

## Requirements

- **Required:** Quickshell (Qt 6.5+), Hyprland, playerctl, wireplumber (`wpctl`), libpulse (`pactl`), brightnessctl, NetworkManager, bluez, matugen, awww,
  wl-clipboard, libnotify, python3, curl.
- **Optional:** mpv (Navidrome), cava (visualizer), kitty, jq, ffmpeg, blueman, mpvpaper, neowall, ImageMagick, libsecret (`secret-tool`),
  [fetch](https://github.com/areofyl/fetch) + fastfetch (3D logo).
- **Font:** the icons need the **JetBrainsMono Nerd Font**. Install it yourself, the installer does not.
- **Screensaver shader:** the source is `shaders/gradtext.frag`. The installer bakes it into `gradtext.frag.qsb` with `qsb` (Qt Shader Baker, found
  automatically). A ready-made `.qsb` is included for installs without `qsb`; GitHub checks that the source still compiles.

## Settings

Everything is in the control center (the island) > Config. Nothing personal is written in the code.
The Config sidebar groups the tabs (Appearance, Shell, System, Hardware) and has a search box: type a word (`blur`, `wifi`, `klavye` ...), Enter opens the first match, Esc clears it.

- **Saved settings:** one file, `~/.config/qs-shell/config` (mode 600). The old `~/.cache/qs_settings` is moved there on the first start.
- **Passwords:** the Navidrome password is stored in the system keyring through `secret-tool` (`libsecret` on Arch / Fedora, `libsecret-tools` on Debian / openSUSE; a keyring
  such as gnome-keyring, KWallet or KeePassXC must be running). An old plain-text password is moved into the keyring on the first start. Without `secret-tool`
  (or with a locked keyring) it stays in the config file as plain text, and Config > Connections says so.
- **Language** (Config > General): Auto (follows `LANG`), English or Türkçe. `I18n.tr("English text")` works like `qsTr` (real `qsTr()` needs compiled `.qm` files, which Quickshell cannot
  load); the Turkish `table` is at the end of `data/I18n.qml`. A text without a translation stays English. To add a language: put its code in `I18n.supported` and its table next to `table`.
- **Wi-Fi and Bluetooth tabs** (Config > General): optional tabs in the control center. Bluetooth is on by default, Wi-Fi is off. Wi-Fi uses `nmcli`: scan, connect,
  password prompt for new secured networks, right click = forget a saved network.
- **Memory after long sessions:** Qt frees memory lazily and glibc keeps freed memory around, so the shell can grow after hours of music / browsing. The shell runs the garbage collector
  while nothing is open (`Core.qml`, "memory housekeeping": a few seconds after a panel closes, or on demand with `echo MEM_TRIM > $XDG_RUNTIME_DIR/qs-shell/fifo`). If it still grows, start it with glibc's allocator limited: `MALLOC_ARENA_MAX=2 MALLOC_TRIM_THRESHOLD_=131072 quickshell`
  (in Hyprland: `exec-once = env MALLOC_ARENA_MAX=2 MALLOC_TRIM_THRESHOLD_=131072 quickshell`).
- **fetch shading** (Config > Extras): one choice for how fetch shades the 3D logo in the control center, the screensaver and the desktop widget: Default (fetch's own config), ASCII, Blocks (2x2)
  or Sextants (2x3). Needs a fetch version with `--shading-mode` (the shell checks); Sextants also need a font with the "Symbols for Legacy Computing" glyphs.

## Optional parts

These live in `modules/`. Each one is created only while its switch is on: while it is off there is no object, no process and no timer.

| Part | Switch | Where |
|---|---|---|
| Aula F75 Max keyboard RGB | Config > Extras (off by default) | `modules/ModKeyboard.qml` |
| Laptop: battery, power profile | Config > Extras or `install.sh --laptop` (off by default) | `modules/ModLaptop.qml` |

**Glass (hyprglass):** the shell uses no compositor blur. The island's glass is the [hyprglass](https://github.com/hyprnux/hyprglass) Hyprland plugin
with its `glass` preset. The installer uses the qshell fork, [ERDQ/hyprglass](https://github.com/ERDQ/hyprglass): upstream plus only the
region AA patch the island needs (smooth capsule edge, no stair steps). **That patch was written with AI (Claude)**; with stock hyprglass
the island works too, its edge is just stair-stepped. An installed upstream hyprglass is replaced only after asking. The island only tells hyprglass where the glass goes (a background-effect region: the pill and the notification cards,
never the shadow); hyprglass draws its glass there instead of Hyprland's blur (`manage_blur`). The rules are in `hypr/qs-hyprglass.lua`, which
`install.sh --glass` copies to `~/.config/hypr/` and loads with `require("qs-hyprglass")`. Hyprland has to load the plugin at start: something
in `hyprland.lua` must run `hyprpm reload` (the installer tells you if nothing does). Switch: Config > Effects > Glass. hyprglass also puts
glass on windows by default; see its README to change that.
| Server monitor (ssh / podman watcher) | Config > Connections > Server mode | `modules/ModServerMonitor.qml` |
| Navidrome player | Server mode | `modules/Navidrome.qml` (+ `NavidromeTab.qml`, `NavidromeWidget` in `Desktop.qml`) |
| Song download | Server mode | `modules/SongDownload.qml` (+ `SongDownloadTab.qml`) |

The parts are created with an `Instantiator` whose `active:` follows the switch. What the rest of the shell reads (`kbEnabled`, `srvState`, ...) stays on the root object.

**Server mode** (Config > Connections) is off by default. Off: the island shows what any media player plays (playerctl), and there is no Navidrome or Server tab.
On: the Navidrome client, the song download service and the Server tab (podman over ssh), with the addresses typed in Config > Connections.

**Aula F75 Max keyboard RGB**: only if you own that keyboard. `install.sh` puts the included `aula-rgb` tool (plain Python, no dependencies) in `~/.local/bin`; the dongle also
needs a udev rule (`./install.sh --aula`, needs sudo; `--no-aula` installs the config without any keyboard code). The switch adds two Keyboard pages to Config, the keyboard colour section in Auto and the keyboard battery in the Bluetooth page.

## Wallpapers

- **Images** are drawn by `awww` (a tiny daemon), not by Quickshell.
- **mp4**: with `mpvpaper` installed (AUR: `mpvpaper`) the video is played by that program in its own process: GPU decoding, it pauses while the wallpaper is covered, and its
  memory goes back to the system when you switch to an image. Without it the shell uses Qt Multimedia, which grows the shell by several hundred MB that only a restart frees.
  Choose in Config > Wallpaper > Video player. The shell stops older `mpvpaper` processes before it starts its own (`pkill -x mpvpaper`), so do not run your own next to it.
- **GLSL shaders**: with [`neowall`](https://github.com/1ay1/neowall) installed (AUR: `neowall-git`), `.glsl` / `.frag` files show up in the picker next to images and videos.
  Type `w/shaders` in the launcher to browse `~/.config/neowall/shaders`; any Shadertoy shader works.
  - The shell uses its **own** neowall config (`~/.config/qs-shell/neowall.vibe`, started with `neowall -c`); your `~/.config/neowall/config.vibe` is never touched.
  - neowall has no hot reload: changing the speed / mouse / pause options restarts it. Picking an image or a video stops it (`neowall kill`).
  - `awww` is stopped (`awww kill`) while a shader or an mp4 is the wallpaper, and starts again when you pick an image.
  - `qs-shader.sh` asks neowall to render one frame (`neowall render`, offscreen) of each shader: that frame is the picker card (cached in `~/.cache/qs-wp-thumbs`) and the picture the
    colours are taken from (matugen; ImageMagick picks a single accent colour without matugen). A neowall build without `render` shows plain cards and keeps the last palette.

## Keybinds through FIFOs

The FIFOs are in `$XDG_RUNTIME_DIR/qs-shell/` (readable and writable only by you). The old paths `/tmp/qs_fifo`, `/tmp/qs_lock_fifo` and
`/tmp/qs_clip_fifo` still work: they are links to the new ones.

```
echo MEDIA_TOGGLE > $XDG_RUNTIME_DIR/qs-shell/fifo        # play / pause  (also MEDIA_PAUSE, MEDIA_PLAY, MEDIA_STOP, MEDIA_NEXT, MEDIA_PREV)
echo TOGGLE > $XDG_RUNTIME_DIR/qs-shell/lock_fifo         # screensaver on / off (LOCK, UNLOCK and SCREENSAVER work too; the music commands work here while it runs)
echo MEDIA_NEXT_ALBUM > $XDG_RUNTIME_DIR/qs-shell/fifo    # next album (also MEDIA_PREV_ALBUM; built-in Navidrome player only)
echo ISLAND_MODE > $XDG_RUNTIME_DIR/qs-shell/fifo         # pill mode, one press = next mode: Fixed -> Auto-hide -> Hidden (hover) -> Fixed
echo TOGGLE_NAVI_SEARCH > $XDG_RUNTIME_DIR/qs-shell/fifo  # music search in the pill (launcher with "m/" typed): results while you type, Enter plays, same command again closes
echo MEM_TRIM > $XDG_RUNTIME_DIR/qs-shell/fifo            # free unused JS memory now (the shell also does this a few seconds after a panel closes)
```

## Long command notifications (optional)

Sends a notification when a command ran longer than 6 seconds. Add one line to your shell config:

```sh
source ~/.config/quickshell/scripts/qs-longcmd.sh      # ~/.bashrc or ~/.zshrc
source ~/.config/quickshell/scripts/qs-longcmd.fish    # ~/.config/fish/config.fish
```

Set `QS_LONGCMD_THRESHOLD` (seconds) and `QS_LONGCMD_IGNORE` (commands to skip) before the line to change the defaults.

## Troubleshooting

| Problem | Check |
|---|---|
| Icons are boxes | Install the JetBrainsMono Nerd Font. |
| A button or feature does nothing | Config > General lists missing programs; `./install.sh --check` does the same from a terminal. |
| The screensaver never starts | A program is keeping an audio stream running (`pactl list sink-inputs`), or turn off "Do not start the screensaver while sound or video is playing" in Config > Extras. |
| The screensaver clock is missing | Rebuild the shader: run `install.sh` again with `qsb` available. |
| Anything else | `quickshell log` shows the errors. |

## Files

| Path | What is in it |
|---|---|
| `shell.qml` | Entry point: creates the state object and every window (the order matters for layer-shell stacking). |
| `core/` | `CoreState.qml` and `Core.qml` (extends it): the shell object (`rootWindow`) with the shared state; each `services/` file is listed at their end. |
| `data/` | Singletons `Data` (scripts, presets, tables, labels) and `I18n` (`I18n.tr()` and the Turkish table). |
| `services/` | One job per file, reached as `rootWindow.<name>`: launcher, notifications, wallpaper, screensaver, volume, brightness, Wi-Fi, Bluetooth, clipboard, quick tiles, server, widgets, fonts, effects and so on. |
| `modules/` | Optional engines, one per file, created only while their switch is on. |
| `windows/` | `IslandWindow`, `Desktop` (desktop widgets), `Overlays` (wallpaper, pickers, screensaver), `VideoWallpaper` (loaded lazily). |
| `windows/controlcenter/` | The control center panel and one file per tab. |
| `windows/config/` | The Config window and one file per page / control. |
| `widgets/` | Visuals shared between windows. |
| `scripts/` | Shell scripts the shell runs (wallpaper, system numbers, Wi-Fi, Bluetooth, recorder, ...), `aula-rgb` and the shell-rc helpers. |
| `shaders/` | Screensaver shader: source and the ready-made baked file. |
| `hypr/` | `qs-hyprglass.lua`: the hyprglass layer rules for the island's glass (loaded from `hyprland.lua`). |
| `docs/` | Screenshots. |
| `tests/` | `check.sh`: syntax, translations, service members and the keyboard-free build. `behaviour.sh`: runs the shell in a private virtual compositor and checks what it does. GitHub runs both on every push. |
| `install.sh` | Installer. |

## Credits

Built on [Quickshell](https://quickshell.org). Uses [matugen](https://github.com/InioX/matugen) (colours), [awww](https://codeberg.org/LGFae/awww)
(wallpaper transitions), [areofyl/fetch](https://github.com/areofyl/fetch) (the 3D logo) and, optionally,
[mpvpaper](https://github.com/GhostNaN/mpvpaper) (mp4 wallpapers), [neowall](https://github.com/1ay1/neowall) (GLSL wallpapers). `aula-rgb` follows the protocol of
[VitalyArt/Aula-F75-Max-Driver](https://github.com/VitalyArt/Aula-F75-Max-Driver).

> **About the code:** this project was written entirely by AI, with Claude by Anthropic. The author directed the work and tested it on a real Hyprland setup (1080p and 4K).

## License

[MIT](LICENSE)
