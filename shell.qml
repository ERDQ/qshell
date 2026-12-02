import QtQuick
import Quickshell
import qs.core
import qs.windows
import qs.windows.config

// =========================================================================
//  shell.qml - entry point.
//
//  core/      the shell object: CoreState.qml (base) and Core.qml (extends it)
//  data/      singletons: Data.qml (scripts, presets, tables), I18n.qml (interface language)
//  services/  always-on services, one per file, reached as rootWindow.<service>.<name>
//  modules/   optional engines, created only while their switch is on
//  windows/   IslandWindow, Desktop, Overlays, VideoWallpaper
//    controlcenter/   the control center panel and one file per tab
//    config/          the Configuration window and one file per page / control
//  widgets/   visuals shared between windows (FetchView, RollingClock, ShadowRings)
//  scripts/   helper programs
//  shaders/   baked shaders
// =========================================================================

Core {
    id: shell

    // the order is the order the windows are created in (it decides how layer-shell windows of the same layer stack)
    Overlays.WallpaperWindow { rootWindow: shell }
    Overlays.WallpaperPicker { rootWindow: shell }
    IslandWindow { rootWindow: shell }
    ConfigWindow { rootWindow: shell }
    Overlays.ClipboardPicker { rootWindow: shell }
    Overlays.LockScreen { rootWindow: shell }
    Desktop.DesktopWidgetsInfo { rootWindow: shell }
    Desktop.DesktopWidgetsGauges { rootWindow: shell }
}
