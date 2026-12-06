import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// EffectsService - hyprglass glass and shadow: the sliders of Config > Effects and the numbers the shadow rings use.
// One instance, rootWindow.effects.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    function fxGet(k) {
        switch (k) {
        case "glass": return mod.host.glassOpacity;
        case "shlevel": return mod.host.shadowLevel;
        case "shsize": return mod.host.shadowSize;
        case "bglight": return mod.host.bgLight;
        case "bgtint": return mod.host.bgTint;
        case "fsize": return mod.host.fontSizePct;
        case "fspace": return mod.host.fontSpacing10;
        case "pillw": return mod.host.pillWidth;
        case "pillh": return mod.host.pillHeight;
        case "trackms": return mod.host.songSlide.trackAnimMs;
        case "lockmin": return mod.host.screenLock.lockMinutes;
        case "lockspeed": return mod.host.screenLock.lockAnimPct;
        case "wpspeed": return mod.host.wallpaper.wpSpeedPct;
        case "lockblur": return mod.host.screenLock.lockBlur;
        case "lockglow": return mod.host.screenLock.lockGlow;
        case "fetchsize": return mod.host.fetch.fetchSizePct;
        case "fetchwsize": return mod.host.fetch.fetchWidgetSizePct;
        case "lockfetchsize": return mod.host.fetch.lockFetchSizePct;
        case "clipcount": return mod.host.clipboard.clipLauncherCount;
        }
        return 0;
    }

    function fxSet(k, v) {
        switch (k) {
        case "glass": mod.host.glassOpacity = v; break;
        case "shlevel": mod.host.shadowLevel = v; break;
        case "shsize": mod.host.shadowSize = v; break;
        case "bglight": mod.host.bgLight = v; mod.host.applyWallpaperColors(); break;
        case "bgtint": mod.host.bgTint = v; mod.host.applyWallpaperColors(); break;
        case "fsize": mod.host.fontSizePct = v; break;
        case "fspace": mod.host.fontSpacing10 = v; break;
        case "pillw": mod.host.pillWidth = v; break;
        case "pillh": mod.host.pillHeight = v; break;
        case "trackms": mod.host.songSlide.trackAnimMs = v; break;
        case "lockmin": mod.host.screenLock.lockMinutes = v; break;
        case "lockspeed": mod.host.screenLock.lockAnimPct = v; break;
        case "wpspeed": mod.host.wallpaper.wpSpeedPct = v; break;
        case "lockblur": mod.host.screenLock.lockBlur = v; break;
        case "lockglow": mod.host.screenLock.lockGlow = v; break;
        case "fetchsize": mod.host.fetch.fetchSizePct = v; break;
        case "fetchwsize": mod.host.fetch.fetchWidgetSizePct = v; break;
        case "lockfetchsize": mod.host.fetch.lockFetchSizePct = v; break;
        case "clipcount": mod.host.clipboard.clipLauncherCount = v; break;
        }
        fxSaveTimer.restart();
    }

    function fxText(k) {
        switch (k) {
        case "glass": return mod.host.glassOpacity + "%";
        case "shlevel": return mod.host.shadowLevel + "%";
        case "shsize": return mod.host.shadowSize + " px";
        case "bglight": return mod.host.bgLight + "%";
        case "bgtint": return mod.host.bgTint + "%";
        case "fsize": return mod.host.fontSizePct + "%";
        case "fspace": return (mod.host.fontSpacing10 / 10).toFixed(1) + " px";
        case "pillw": return mod.host.pillWidth + " px";
        case "pillh": return mod.host.pillHeight + " px";
        case "trackms": return mod.host.songSlide.trackAnimMs + " ms";
        case "lockmin": return mod.host.screenLock.lockMinutes + (mod.host.screenLock.lockMinutes === 1 ? " minute" : " minutes");
        case "lockspeed": return "%" + mod.host.screenLock.lockAnimPct;
        case "wpspeed": return "%" + mod.host.wallpaper.wpSpeedPct;
        case "lockblur": return mod.host.screenLock.lockBlur === 0 ? "off" : mod.host.screenLock.lockBlur + "%";
        case "lockglow": return mod.host.screenLock.lockGlow === 0 ? "off" : mod.host.screenLock.lockGlow + "%";
        case "fetchsize": return mod.host.fetch.fetchSizePct + "%";
        case "fetchwsize": return mod.host.fetch.fetchWidgetSizePct + "%";
        case "lockfetchsize": return mod.host.fetch.lockFetchSizePct + "%";
        case "clipcount": return String(mod.host.clipboard.clipLauncherCount);
        }
        return "";
    }

    function fxActive(k) {
        if (k === "glass") return mod.host.blurEnabled;
        if (k === "shlevel" || k === "shsize") return mod.host.shadowEnabled;
        if (k === "bglight" || k === "bgtint") return mod.host.bgAuto;
        if (k === "lockmin") return mod.host.screenLock.lockEnabled;
        if (k === "wpspeed") return !mod.host.wallpaper.wpFollowAnim;
        if (k === "lockfetchsize") return mod.host.fetch.lockFetchOn;
        return true;
    }

    // Alpha of shadow ring i (0 = next to the island); the falloff shape is the same for every size
    // One 1 px ring per pixel of shadow size (8..40 rings) so the gradient has no visible bands
    readonly property int shadowRings: Math.max(8, Math.min(40, Math.round(mod.host.shadowSize)))

    // Shadow profile: t = 0 at the island edge, 1 at the outer end of the shadow. A wide soft falloff plus a tight
    // contact core, faded to exactly 0 at the end, so there is no visible cut-off line.
    function shadowTarget(t) {
        if (t >= 1) return 0;
        var wide = Math.exp(-2.2 * t * t);
        var tight = Math.exp(-16 * t * t);
        var s = Math.max(0, Math.min(1, (t - 0.45) / 0.55));
        var win = 1 - s * s * (3 - 2 * s);
        return 0.5 * mod.host.shadowLevel / 100 * (0.62 * wide + 0.38 * tight) * win;
    }

    // The rings are stacked (ring i covers everything from the island edge out to (i + 1) steps), so there are no seams
    // between neighbouring rings. A ring's own alpha is what is still missing between the target of its band and the
    // target of the next band further out.
    function shadowAlpha(i) {
        var tHere = shadowTarget((i + 0.5) / shadowRings);
        var tNext = (i + 1 < shadowRings) ? shadowTarget((i + 1.5) / shadowRings) : 0;
        return Math.max(0, Math.min(0.95, 1 - (1 - tHere) / (1 - tNext)));
    }

    Timer { id: fxSaveTimer; interval: 400; repeat: false; onTriggered: mod.host.saveSettings() }   // save once dragging stops
}
