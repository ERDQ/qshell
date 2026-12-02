import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// MatugenService - scheme type and the palette matugen wrote for the current wallpaper.
// One instance, rootWindow.matugen.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // matugen --type value: scheme-tonal-spot | scheme-vibrant | scheme-expressive | scheme-content | scheme-fidelity |
    //                       scheme-fruit-salad | scheme-rainbow | scheme-neutral | scheme-monochrome | scheme-smart
    property string matugenScheme: "scheme-tonal-spot"

    // Also render the templates of ~/.config/matugen/config.toml (only if that file exists)
    property bool matugenTemplates: true

    // Flat palette of the current wallpaper: { primary: "#a9c7ff", on_primary: ..., surface: ..., ... }
    property var matugenColors: ({})

    function mgColor(name, fallback) {
        var v = matugenColors[name];
        return (typeof v === "string" && /^#[0-9A-Fa-f]{6}$/.test(v)) ? v : fallback;
    }

    FileView {
        id: matugenFile
        path: Quickshell.env("HOME") + "/.cache/qs_matugen.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var j = JSON.parse(text());
                if (j && typeof j === "object") mod.matugenColors = j;
            } catch (e) {}
        }
    }

    // Runs matugen again on the wallpaper that is shown right now (after the scheme type or the template option changed)
    function rerunMatugen() {
        var p = mod.host.wallpaperImage !== "" ? mod.host.wallpaperImage : mod.host.currentWallpaper;
        if (p === "" || p.charAt(0) !== "/") return;
        mod.host.wallpaper.applyWallpaperProc.running = false;
        mod.host.wallpaper.applyWallpaperProc.targetFolder = p;
        mod.host.wallpaper.applyWallpaperProc.running = true;
    }

    function setMatugenScheme(id) {
        if (id === matugenScheme) return;
        matugenScheme = id;
        mod.host.saveSettings();
        rerunMatugen();
    }

    function setMatugenTemplates(on) {
        matugenTemplates = on;
        mod.host.saveSettings();
        if (on) rerunMatugen();
    }
}
