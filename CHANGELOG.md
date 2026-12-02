# Changelog

Newest first.

## 2026-12-03

- **Code:** the two big core files went from about 1800 lines each to under 1000. Every job (launcher, volume, quick tiles, clipboard, widgets,
  server, fonts, effects and so on) is now one file in `services/`. Long shell scripts moved out of the QML into `scripts/`, and the screensaver
  shader source into `shaders/gradtext.frag`.
- **Safety:** the command FIFOs and temporary files live in `$XDG_RUNTIME_DIR/qs-shell/` and only you can read or write them. The old
  `/tmp/qs_fifo`, `/tmp/qs_lock_fifo` and `/tmp/qs_clip_fifo` paths still work as links.
- **Tests:** a behaviour test runs the shell on a virtual screen; GitHub runs it and the static checks on every push.
- Screenshots of the desktop, launcher and screensaver in the README.

## 2026-12-02

- Missing programs are reported (notification and Config > General).
- Remaining English texts are translated to Turkish.
- The screensaver waits while anything other than Navidrome plays sound or video.
- Fixed: unplugging a monitor could stop the panels on the other monitors from opening.
- Fixed: the installer did not install Hyprland.
- The code is split into folders (`core/`, `data/`, `services/`, `modules/`, `windows/`, `widgets/`).
- New installer that downloads the config from GitHub and can leave out the Aula keyboard.

## Earlier (before the first published version)

- Interface in English or Türkçe; optional Wi-Fi tab; the Bluetooth tab can be switched off.
- Settings in one private file (`~/.config/qs-shell/config`); the Navidrome password goes to the system keyring.
- GLSL shader wallpapers with neowall, mp4 wallpapers with mpvpaper, images with awww.
- Own screensaver instead of hyprlock, with its own command FIFO.
- `fetch` tab, screensaver logo and desktop widget; clipboard history and `kill/` in the launcher.
- Island modes (fixed, auto-hide, hidden), GTK font following, matugen colours.
- Optional parts (Aula keyboard, server monitor, Navidrome, song download) run only while switched on.
- Lower memory use after long sessions.
