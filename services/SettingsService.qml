import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// SettingsService - the settings file (~/.config/qs-shell/config, key=value lines, mode 600). One instance, created by core/CoreState.qml.
//
// NEW SETTING: declare the property on the shell, then add ONE line to `table` below. That line both saves and loads it.
//   flag / flagOn   on / off          (flag: only "1" is on, flagOn: everything but "0" is on)
//   int_ / intz     number in a range (int_: 0 or garbage gives the default, intz: only garbage does)
//   text            free text         (line breaks are removed when saving)
//   check           text that is only accepted when the test passes
//   (a setting that lives in a service is written as an entry: host.<service>.<name>)
//   entry           anything else: entry(key, function() { return textToSave }, function(v) { apply v })
//                   no save function = old key that is only read; a save function that returns null = leave the line out
// The lines are written in the order of the table.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    signal loaded()

    function entry(key, save, load) { return { key: key, save: save, load: load }; }
    // a property name may point into a service: "server.srvTarget" = host.server.srvTarget
    function at(prop) { var i = prop.indexOf("."); return i < 0 ? { o: host, n: prop } : { o: host[prop.slice(0, i)], n: prop.slice(i + 1) }; }
    function flag(key, prop) { return entry(key, function() { return at(prop).o[at(prop).n] ? "1" : "0"; }, function(v) { at(prop).o[at(prop).n] = (v === "1"); }); }
    function flagOn(key, prop) { return entry(key, function() { return at(prop).o[at(prop).n] ? "1" : "0"; }, function(v) { at(prop).o[at(prop).n] = (v !== "0"); }); }
    function clamp(n, min, max) { return Math.max(min, Math.min(max, n)); }
    function int_(key, prop, min, max, def) { return entry(key, function() { return at(prop).o[at(prop).n]; }, function(v) { at(prop).o[at(prop).n] = clamp(parseInt(v) || def, min, max); }); }
    function intz(key, prop, min, max, def) { return entry(key, function() { return at(prop).o[at(prop).n]; }, function(v) { at(prop).o[at(prop).n] = clamp(isNaN(parseInt(v)) ? def : parseInt(v), min, max); }); }
    function text(key, prop) { return entry(key, function() { return String(at(prop).o[at(prop).n]).replace(/[\r\n]/g, ""); }, function(v) { at(prop).o[at(prop).n] = v; }); }
    function check(key, prop, ok) { return entry(key, function() { return at(prop).o[at(prop).n]; }, function(v) { if (ok(v)) at(prop).o[at(prop).n] = v; }); }
    function color(key, prop) { return entry(key, function() { return at(prop).o[at(prop).n]; }, function(v) { if (/^#[0-9A-Fa-f]{6}$/.test(v)) at(prop).o[at(prop).n] = v.toLowerCase(); }); }

    readonly property var table: [
        color("bg", "bgHex"),
        flag("autohide", "autoHideIsland"),
        flag("hoveronly", "islandHoverOnly"),
        flag("servermode", "serverMode"),
        flag("kbenabled", "aula.kbEnabled"),   // aula
        intz("kbcolormode", "aula.kbColorMode", 0, 2, 2),   // aula
        color("kbcolor", "aula.kbManualHex"),   // aula
        entry("kbmode", function() { return host.aula.kbMode; },   // aula
              function(v) { var km = parseInt(v); if (host.aula.kbMode < 0 && host.aula.kbModeName(km) !== "") host.aula.kbMode = km; }),   // aula-rgb's state file wins when it exists   // aula
        text("navuser", "navidromeUser"),
        // only written while there is no keyring (see CoreState.qml > SECRETS)
        entry("navpass", function() { return host.secretToolOk ? null : host.navidromePass.replace(/[\r\n]/g, ""); },
              function(v) { host.navidromePass = v; }),
        text("songdl", "songDlServer"),
        flagOn("fontgtk", "fonts.fontFollowGtk"),
        entry("fontcustom", function() { return host.fonts.fontCustom.replace(/\n/g, " "); }, function(v) { host.fonts.fontCustom = v; }),
        flag("blur", "blurEnabled"),
        flag("shadow", "shadowEnabled"),
        entry("uiscale", function() { return host.uiScale; }, function(v) { host.uiScale = clamp(parseFloat(v) || 1.0, 0.8, 2.0); }),
        int_("glass", "glassOpacity", 30, 95, 72),
        intz("shadowlevel", "shadowLevel", 0, 100, 60),
        int_("shadowsize", "shadowSize", 8, 40, 24),
        check("wpdir", "wallpaperDir", function(v) { return v.charAt(0) === "/"; }),   // last folder chosen in the wallpaper picker
        flag("bgauto", "bgAuto"),
        int_("bglight", "bgLight", 4, 40, 10),
        intz("bgtint", "bgTint", 0, 100, 45),
        entry("brightness", function() { return host.backlight.softBrightness; }, function(v) { host.backlight.softBrightness = clamp(parseInt(v) || 100, 20, 100); }),
        flag("night", "tiles.nightLight"),
        entry("dnd", function() { return host.notifications.dnd ? "1" : "0"; }, function(v) { host.notifications.dnd = (v === "1"); }),
        entry("anim2", function() { return host.animToString(); }, function(v) { host.animFromString(v); }),
        flag("bordersync", "borderSync"),
        int_("fontsize", "fontSizePct", 70, 150, 100),
        int_("fontspacing", "fontSpacing10", -10, 30, 0),
        int_("wpradius", "wpRadius", 0, 60, 0),
        flag("accentauto", "accentAuto"),
        color("accent", "accentHex"),
        entry("theme", function() { return host.themeName; }, function(v) { host.themeName = v; }),
        entry("widgets", function() { return host.widgets.widgetsToString(); }, function(v) { host.widgets.widgetsFromString(v); }),
        entry("hiddenw", function() { return host.widgets.hiddenToString(); }, function(v) { host.widgets.hiddenFromString(v); }),
        text("srvtarget", "server.srvTarget"),
        int_("pillw", "pillWidth", 60, 260, 100),
        int_("pillh", "pillHeight", 26, 64, 34),
        int_("trackms", "songSlide.trackAnimMs", 150, 1200, 420),
        flag("trackfade", "songSlide.trackAnimFade"),
        text("navurl", "navidromeServer"),
        entry("searchurl", function() { return host.searchUrl.replace(/[\r\n]/g, ""); }, function(v) { if (v !== "") host.searchUrl = v; }),
        entry("lockon", function() { return host.screenLock.lockEnabled ? "1" : "0"; }, function(v) { host.screenLock.lockEnabled = (v === "1"); }),
        entry("lockmin", function() { return host.screenLock.lockMinutes; }, function(v) { host.screenLock.lockMinutes = clamp(parseInt(v) || 5, 1, 60); }),
        entry("lockws", function() { return host.screenLock.lockEmptyWs ? "1" : "0"; }, function(v) { host.screenLock.lockEmptyWs = (v === "1"); }),
        entry("lockspeed", function() { return host.screenLock.lockAnimPct; }, function(v) { host.screenLock.lockAnimPct = clamp(parseInt(v) || 100, 40, 300); }),
        entry("wptrans", function() { return host.wallpaper.wpTransition; }, function(v) { if (host.wallpaper.wpTransitionTypes.indexOf(v) >= 0) host.wallpaper.wpTransition = v; }),
        entry("wpfollow", function() { return host.wallpaper.wpFollowAnim ? "1" : "0"; }, function(v) { host.wallpaper.wpFollowAnim = (v !== "0"); }),
        entry("wpspeed", function() { return host.wallpaper.wpSpeedPct; }, function(v) { host.wallpaper.wpSpeedPct = clamp(parseInt(v) || 100, 25, 400); }),
        entry("lockfont", function() { return host.screenLock.lockFont.replace(/[\r\n]/g, " "); }, function(v) { host.screenLock.lockFont = v; }),
        entry("lockfontw", function() { return host.screenLock.lockFontWeight; }, function(v) { host.screenLock.lockFontWeight = clamp(parseInt(v) || 700, 100, 900); }),
        entry("lockblur", function() { return host.screenLock.lockBlur; }, function(v) { host.screenLock.lockBlur = clamp(parseInt(v) || 0, 0, 100); }),
        entry("lockglow", function() { return host.screenLock.lockGlow; }, function(v) { host.screenLock.lockGlow = clamp(parseInt(v) || 0, 0, 100); }),
        entry("lockfetch", function() { return host.fetch.lockFetchOn ? "1" : "0"; }, function(v) { host.fetch.lockFetchOn = (v !== "0"); }),
        entry("lockhidewin", function() { return host.screenLock.lockHideWindows ? "1" : "0"; }, function(v) { host.screenLock.lockHideWindows = (v !== "0"); }),
        entry("lockfetchsize", function() { return host.fetch.lockFetchSizePct; }, function(v) { host.fetch.lockFetchSizePct = clamp(parseInt(v) || 100, 40, 250); }),
        entry("fetchsize", function() { return host.fetch.fetchSizePct; }, function(v) { host.fetch.fetchSizePct = clamp(parseInt(v) || 100, 40, 250); }),
        entry("fetchwsize", function() { return host.fetch.fetchWidgetSizePct; }, function(v) { host.fetch.fetchWidgetSizePct = clamp(parseInt(v) || 100, 40, 250); }),
        entry("fetchcolcc", function() { return host.fetch.fetchColCc; }, function(v) { if (host.fetch.fetchColorValid(v)) host.fetch.fetchColCc = v; }),
        entry("fetchcollock", function() { return host.fetch.fetchColLock; }, function(v) { if (host.fetch.fetchColorValid(v)) host.fetch.fetchColLock = v; }),
        entry("fetchcolwidget", function() { return host.fetch.fetchColWidget; }, function(v) { if (host.fetch.fetchColorValid(v)) host.fetch.fetchColWidget = v; }),
        entry("videobackend", function() { return host.wallpaper.videoBackend; }, function(v) { if (host.wallpaper.videoBackendValid(v)) host.wallpaper.videoBackend = v; }),
        entry("fetchfpscc", function() { return host.fetch.fetchFpsCc; }, function(v) { if (host.fetch.fetchFpsValid(v)) host.fetch.fetchFpsCc = parseInt(v); }),
        entry("fetchfpslock", function() { return host.fetch.fetchFpsLock; }, function(v) { if (host.fetch.fetchFpsValid(v)) host.fetch.fetchFpsLock = parseInt(v); }),
        entry("fetchfpswidget2", function() { return host.fetch.fetchFpsWidget; }, function(v) { if (host.fetch.fetchFpsValid(v)) host.fetch.fetchFpsWidget = parseInt(v); }),
        entry("fetchshadecc", function() { return host.fetch.fetchShadeCc; }, function(v) { if (host.fetch.fetchShadeValid(v)) host.fetch.fetchShadeCc = v; }),
        entry("fetchshadelock", function() { return host.fetch.fetchShadeLock; }, function(v) { if (host.fetch.fetchShadeValid(v)) host.fetch.fetchShadeLock = v; }),
        entry("fetchshadewidget", function() { return host.fetch.fetchShadeWidget; }, function(v) { if (host.fetch.fetchShadeValid(v)) host.fetch.fetchShadeWidget = v; }),
        entry("lockmedia", function() { return host.screenLock.lockMediaGuard ? "1" : "0"; }, function(v) { host.screenLock.lockMediaGuard = (v === "1"); }),
        int_("clipcount", "clipboard.clipLauncherCount", 1, 30, 8),
        check("mgscheme", "matugen.matugenScheme", function(v) { return /^scheme-[a-z-]+$/.test(v); }),
        flag("mgtemplates", "matugen.matugenTemplates"),
        entry("lang", function() { return host.langChoice; }, function(v) { if (/^(auto|en|tr)$/.test(v)) host.langChoice = v; }),
        flagOn("showbt", "showBtTab"),
        flag("laptop", "laptop.enabled"),
        entry("showwifi", function() { return host.showWifiTab ? "1" : "0"; }, function(v) { host.showWifiTab = (v === "1"); }),
        // old keys, only read
        entry("kbsync", null, function(v) { if (v === "0") host.aula.kbColorMode = 0; }),   // old setting: sync off   // aula
        entry("anim", null, function(v) { host.animFromStringLegacy(v); })
    ]

    function serialize() {
        var out = [];
        for (var i = 0; i < table.length; i++) {
            if (!table[i].save) continue;
            var v = table[i].save();
            if (v !== null) out.push(table[i].key + "=" + v);
        }
        return out.join("\n");
    }

    function apply(content) {
        var byKey = {};
        for (var i = 0; i < table.length; i++) byKey["=" + table[i].key] = table[i];
        var lines = content.trim().split("\n");
        for (var j = 0; j < lines.length; j++) {
            var idx = lines[j].indexOf("=");
            if (idx < 0) continue;
            var e = byKey["=" + lines[j].substring(0, idx).trim()];
            if (e) e.load(lines[j].substring(idx + 1).trim());
        }
    }

    // Writes are debounced and never dropped: if the previous write is still running, wait for it.
    function save() { saveDebounce.restart(); }

    Timer {
        id: saveDebounce
        interval: 200
        repeat: false
        onTriggered: {
            if (writeProc.running) { restart(); return; }
            if (mod.host.secretToolOk && mod.host.navidromePass !== mod.host.secretSaved) mod.host.secretStore(mod.host.navidromePass);
            writeProc.data = mod.serialize();
            writeProc.running = true;
        }
    }

    Process {
        id: writeProc
        property string data: ""
        // ONE config file: ~/.config/qs-shell/config (mode 600, directory mode 700). Passwords are NOT written here when the keyring is used.
        command: ["bash", "-c", "umask 077; mkdir -p \"$QS_CFG_DIR\" && chmod 700 \"$QS_CFG_DIR\"; printf '%s\\n' \"$SETTINGS_DATA\" > \"$QS_CFG_FILE.tmp\" && mv -f \"$QS_CFG_FILE.tmp\" \"$QS_CFG_FILE\"; chmod 600 \"$QS_CFG_FILE\""]
        environment: ({"SETTINGS_DATA": data, "QS_CFG_DIR": mod.host.settingsDir, "QS_CFG_FILE": mod.host.settingsPath})
    }

    Process {
        id: readProc
        running: true
        // first start after the update: move the old ~/.cache/qs_settings into ~/.config/qs-shell/config (moved, not copied: no second copy of old data stays)
        command: ["bash", "-c", "umask 077; mkdir -p \"$QS_CFG_DIR\" && chmod 700 \"$QS_CFG_DIR\"; old=\"$HOME/.cache/qs_settings\"; if [ ! -f \"$QS_CFG_FILE\" ] && [ -f \"$old\" ]; then mv -f \"$old\" \"$QS_CFG_FILE\"; fi; cat \"$QS_CFG_FILE\" 2>/dev/null || true"]
        environment: ({"QS_CFG_DIR": mod.host.settingsDir, "QS_CFG_FILE": mod.host.settingsPath})
        stdout: StdioCollector {
            onStreamFinished: { mod.apply(this.text); mod.loaded(); }
        }
    }
}
