import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// ---------------------------------------------------------------------
// NotificationService - notifications, toasts, do not disturb
// One instance, rootWindow.notifications
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Notification server (conflicts with dunst/mako/swaync if running, so stop them) ----
    NotificationServer {
        id: server
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: false
        imageSupported: false
        onNotification: (n) => {
            // urgency: 0 = low, 1 = normal, 2 = critical
            console.log("[notification]", n.appName, "|", n.summary);
            mod.nativeMs = Date.now();
            try {
                mod.push(n.appName, n.summary, n.body, n.urgency === 2);
            } catch (e) {
                console.log("[notification] error:", e);
            }
        }
    }

    // Fallback: if the Quickshell server doesn't signal, capture notifications from D-Bus (busctl).
    // If the native server works, the fallback is disabled so the same notification isn't added twice.
    property real nativeMs: 0

    property var monQueue: []

    Process {
        id: monitorProc
        running: mod.nativeMs === 0
        command: ["busctl", "--user", "monitor", "--json=short", "org.freedesktop.Notifications"]
        stdout: SplitParser {
            onRead: (line) => {
                if (line.indexOf("\"Notify\"") < 0) return;
                try {
                    var o = JSON.parse(line);
                    if (o.member !== "Notify" || o.type !== "method_call") return;
                    var d = o.payload.data;
                    var crit = !!(d[6] && d[6].urgency && d[6].urgency.data === 2);
                    mod.monQueue.push({ app: d[0], summary: d[3], body: d[4], crit: crit });
                    monTimer.restart();
                } catch (e) {
                    console.log("[notification-fallback] parse error:", e);
                }
            }
        }
    }

    Timer {
        id: monTimer
        interval: 400
        repeat: false
        onTriggered: {
            var q = mod.monQueue;
            mod.monQueue = [];
            if (Date.now() - mod.nativeMs < 2500) return;
            for (var i = 0; i < q.length; i++) {
                console.log("[notification-fallback]", q[i].app, "|", q[i].summary);
                mod.push(q[i].app, q[i].summary, q[i].body, q[i].crit);
            }
        }
    }

    property var history: []

    property int unread: 0

    property int seq: 0

    // Stack of active toasts, newest first (max maxToasts). The newest one is shown inside the island,
    // older ones hang below it as small cards. Every toast has its own countdown (ttl in ms).
    property var toasts: []

    property bool hovered: false

    readonly property int maxToasts: 4

    readonly property bool hasToast: toasts.length > 0

    // Last shown toast stays cached so the text doesn't vanish while the island is still shrinking back
    property var last: ({ id: -1, app: "", summary: "", body: "", full: "", time: "", crit: false })

    readonly property var current: toasts.length > 0 ? toasts[0] : last

    onToastsChanged: {
        if (toasts.length > 0) last = toasts[0];
        else hovered = false;
    }

    property bool dnd: false

    // toasts that arrived while the lock screen was up; shown by flushHeld() (see services/LockService.qml > lockHoldsToasts)
    property var pending: []

    // Notifications that only report something the shell itself just did ("Font changed", "Folder selected", ...): they are shown
    // as a toast but NOT added to the control center's notification list (and do not count as unread). Applies to the shell's own
    // notifications and to notify-send -a <app> from its scripts. Critical ones (errors) are still kept.
    readonly property var noHistoryApps: ["quickshell", "wallpaper", "theme", "command", "kill"]

    function push(app, summary, body, crit) {
        var d = new Date();
        var skipHistory = crit !== true && noHistoryApps.indexOf(String(app || "").toLowerCase()) >= 0;
        var item = {
            id: ++seq,
            app: app || "Notification",
            summary: summary || "",
            body: (body || "").replace(/\n/g, " "),
            full: body || "",
            time: mod.host.pad(d.getHours()) + ":" + mod.host.pad(d.getMinutes()),
            crit: crit === true
        };
        if (!skipHistory) {
            var arr = history.slice();
            arr.unshift(item);
            if (arr.length > 40) arr.length = 40;
            history = arr;
            if (!mod.host.ccVisible) unread++;
        }
        if (!dnd || item.crit) {
            var t = { id: item.id, app: item.app, summary: item.summary, body: item.body, full: item.full,
                      time: item.time, crit: item.crit, ttl: item.crit ? 8000 : 5000 };
            if (mod.host.screenLock.lockHoldsToasts) {
                // the lock screen is up / opening / closing: wait (see flushHeld below)
                var pq = pending.slice();
                pq.push(t);
                if (pq.length > maxToasts) pq.splice(0, pq.length - maxToasts);
                pending = pq;
            } else {
                var st = toasts.slice();
                st.unshift(t);
                if (st.length > maxToasts) st.length = maxToasts;
                toasts = st;
            }
        }
    }

    function remove(id) {
        history = history.filter(function(n) { return n.id !== id; });
    }

    function clear() {
        history = [];
        unread = 0;
    }

    function dismiss(id) {
        toasts = toasts.filter(function(t) { return t.id !== id; });
        hovered = false;
    }

    // Each toast counts down on its own; hovering any toast pauses all of them.
    Timer {
        id: toastTick
        interval: 250
        repeat: true
        running: mod.toasts.length > 0 && !mod.hovered
        onTriggered: {
            var keep = [];
            for (var i = 0; i < mod.toasts.length; i++) {
                var t = mod.toasts[i];
                t.ttl -= 250;
                if (t.ttl > 0) keep.push(t);
            }
            if (keep.length !== mod.toasts.length) mod.toasts = keep;
        }
    }

    function flushHeld() {
        var p = pending;
        if (p.length === 0) return;
        if (mod.host.screenLock.lockActive || mod.host.screenLock.lockUiUp) return;                  // locked again in the meantime: keep waiting
        var st = toasts.slice();
        for (var i = 0; i < p.length; i++) st.unshift(p[i]); // p is oldest .. newest, the stack is newest first
        if (st.length > maxToasts) st.length = maxToasts;
        toasts = st;                                     // first the toasts, then the queue: the pill never has a gap
        pending = [];
    }
}
