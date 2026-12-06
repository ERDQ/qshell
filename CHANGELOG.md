# Changelog

Newest first.

## 2026-12-06

- **Game Mode:** while a program started with `gamemoderun` has a window on a visible workspace, Hyprland's blur, shadows and
  animations, hyprglass, hyprslide and the shell's own animations, island shadow and glass are switched off; switch workspace and they
  come back. The values are remembered and put back exactly, `hyprland.lua` is not touched. Also a control center tile (works without a
  game) and the `GAMEMODE` FIFO command.
- **Glass:** `install.sh --glass` now installs the qshell fork of hyprglass ([ERDQ/hyprglass](https://github.com/ERDQ/hyprglass)):
  upstream plus only the island's region AA patch (smooth capsule edge, no stair steps, no black pill). An installed upstream
  hyprglass is replaced only after asking. **The patch was written with AI (Claude).**

## 2026-12-03

- **Glass instead of blur:** the shell no longer uses any compositor blur. The island's glass is the hyprglass plugin's `glass` preset
  (`hypr/qs-hyprglass.lua`); the island's background-effect region only says where it goes. The lock screen no longer blurs the windows
  behind it (the veil still darkens them). Config > Effects: "Blur" is now "Glass". `install.sh --glass` builds hyprglass with hyprpm and
  loads the rules from `hyprland.lua`.
- **Installer:** installs only what is missing; optional programs are a separate question (`--optional`); a Hyprland from the AUR is
  recognised and left alone; greets with a `qshell` banner.
- **Laptop support (optional):** battery, low battery warnings, power profile tile; `install.sh --laptop`.
- **NVIDIA:** one running `nvidia-smi -l 2` instead of a new process every 2 seconds.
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
