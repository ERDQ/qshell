import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// WidgetService - desktop widgets: position, temporary "movable" mode, shown / hidden.
// One instance, rootWindow.widgets.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Desktop widgets: offset from the screen center + temporary "movable" edit mode ----
    // Movable is NOT saved: after a restart every widget is fixed again (movable = temporary full-screen window).
    property var widgetCfg: ({
        day:   { dx: 0, dy: -188, movable: false },
        clock: { dx: 0, dy: 0,    movable: false }
    })

    // true while any of the CPU / RAM / GPU desktop widgets is shown (keeps the statistics polling alive)
    readonly property bool sysWidgetsOn: !widgetHidden("cpu") || !widgetHidden("ram") || !widgetHidden("gpu")

    function wcfg(id) {
        var c = widgetCfg[id];
        if (c) return c;
        var d = mod.host.widgetDefaults[id] || { dx: 0, dy: 0 };
        return { dx: d.dx, dy: d.dy, movable: false };
    }

    function _wclone() {
        var o = {};
        for (var k in widgetCfg) o[k] = widgetCfg[k];
        return o;
    }

    function setWidgetPos(id, dx, dy, persist) {
        var o = _wclone();
        var c = wcfg(id);
        o[id] = { dx: dx, dy: dy, movable: c.movable };
        widgetCfg = o;
        if (persist) mod.host.saveSettings();
    }

    function setWidgetMovable(id, on) {
        var o = _wclone();
        var c = wcfg(id);
        o[id] = { dx: c.dx, dy: c.dy, movable: on };
        widgetCfg = o;
    }

    function resetWidget(id) {
        var d = mod.host.widgetDefaults[id] || { dx: 0, dy: 0 };
        setWidgetPos(id, d.dx, d.dy, true);
    }

    // Widgets hidden from the desktop (toggle in Configuration > Widgets, or right click > Hide)
    // (the fetch widget is hidden until it is switched on in Configuration > Widgets: "fetchseen" marks that the user has been through
    //  this, so a settings file from before the widget existed does not suddenly show it)
    property var hiddenWidgets: ({ fetch: true, fetchseen: true })

    // The widget windows are created only for widgets that are not hidden (a hidden DesktopWidget still keeps its window, its bindings and its
    // timers alive). The window itself hides at once (DesktopWidget.visible); the object is destroyed a moment later, never inside the click
    // handler that hid it. Start value = the default hidden set; the settings file updates it right after it is read.
    property var hiddenWidgetsLive: ({ fetch: true, fetchseen: true })
    onHiddenWidgetsChanged: hiddenLiveTimer.restart()
    Timer { id: hiddenLiveTimer; interval: 60; repeat: false; onTriggered: mod.hiddenWidgetsLive = mod.hiddenWidgets }
    function widgetKept(id) {
        if (id === "music" && !mod.host.serverMode) return false;
        return hiddenWidgetsLive[id] !== true;
    }

    function widgetHidden(id) {
        if (id === "music" && !mod.host.serverMode) return true;        // the Navidrome widget only exists in server mode
        return hiddenWidgets[id] === true;
    }

    function setWidgetHidden(id, on) {
        var o = {};
        for (var k in hiddenWidgets) o[k] = hiddenWidgets[k];
        if (on) o[id] = true; else delete o[id];
        hiddenWidgets = o;
        mod.host.saveSettings();
    }

    function hiddenToString() {
        var a = [];
        for (var k in hiddenWidgets) if (hiddenWidgets[k]) a.push(k);
        return a.join(",");
    }

    function hiddenFromString(v) {
        var o = {};
        var p = v.split(",");
        for (var i = 0; i < p.length; i++) if (p[i] !== "") o[p[i]] = true;
        if (!o.fetchseen) { o.fetch = true; o.fetchseen = true; }
        hiddenWidgets = o;
    }

    function widgetsToString() {
        var parts = [];
        for (var k in widgetCfg) parts.push(k + ":" + Math.round(widgetCfg[k].dx) + ":" + Math.round(widgetCfg[k].dy));
        return parts.join(",");
    }

    function widgetsFromString(s) {
        var o = _wclone();
        var items = s.split(",");
        for (var i = 0; i < items.length; i++) {
            var p = items[i].split(":");
            if (p.length < 3) continue;
            var dx = parseInt(p[1]);
            var dy = parseInt(p[2]);
            if (isNaN(dx) || isNaN(dy)) continue;
            o[p[0]] = { dx: dx, dy: dy, movable: false };
        }
        widgetCfg = o;
    }
}
