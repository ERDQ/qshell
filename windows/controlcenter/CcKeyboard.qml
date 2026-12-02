import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications

// ---------------------------------------------------------------------
// CcKeyboard    (was CcKeyboard.qml)
// Keyboard navigation for the control center.
//
//   Arrow keys        move the focus to the nearest button / tile / tab in that direction
//   Tab / Shift+Tab   next / previous item (also leaves a text field)
//   Enter, Space      press the focused item          Shift+Enter: its secondary action (tiles: the right click)
//   Left / Right      on a slider: change the value (volume / brightness, -/+5)
//   [ and ]  or  PageUp / PageDown  or  Ctrl+Left / Ctrl+Right   previous / next tab
//   1 - 7             jump to a tab                   Home / End: first / last item
//   Esc               close (closes the notification detail first)
//
// The focused item is shown by making it a little BIGGER than the others (quick springy scale-up, no frame).
// The mouse does the same: the item under the pointer grows (and shrinks back when the pointer leaves it), and the arrow keys
// continue from there. An item never grows over its neighbours: the growth is limited to the gap between them.
//
// The focusable items are found automatically: every visible, enabled MouseArea with a pointing-hand cursor. Sliders mark
// themselves with `kbStep(delta)`, tabs with `kbTab` / `kbTabId`, tiles may provide `kbAlt()`.
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub
    required property Item scopeItem        // the control center body (all items are collected below it)
    required property Item detailItem       // the notification detail overlay: while it is open only its buttons are reachable

    anchors.fill: parent
    z: 1000

    property Item target: null              // the focused item (a MouseArea) or null
    property bool ringShown: false
    property bool hoverSel: false           // the focus comes from the mouse pointer (it is dropped again when the pointer leaves)

    // ---------- collecting ----------
    function collect(root) {
        var out = [];
        function walk(it) {
            if (!it || !it.visible || it.opacity < 0.05) return;
            if (it.cursorShape !== undefined && it.cursorShape === Qt.PointingHandCursor && it.enabled !== false && it.width > 8 && it.height > 8 && inView(it))
                out.push(it);
            var kids = (it.contentItem !== undefined && it.contentItem && it.contentItem.children !== undefined) ? it.contentItem.children : it.children;
            if (kids) for (var i = 0; i < kids.length; i++) walk(kids[i]);
        }
        walk(root);
        return out;
    }
    function root() { return rootWindow.notifDetail !== null ? detailItem : scopeItem; }
    function targets() {
        var list = collect(root());
        var res = [];
        for (var i = 0; i < list.length; i++) {
            var p = list[i].mapToItem(self, list[i].width / 2, list[i].height / 2);
            res.push({ item: list[i], cx: p.x, cy: p.y });
        }
        return res;
    }
    function valid(it) { return it !== null && it !== undefined && it.visible && it.enabled !== false && it.width > 0; }
    // an item scrolled out of a clipping parent (list, flickable) cannot be reached by the arrow keys
    function inView(it) {
        for (var p = it.parent; p && p !== scopeItem; p = p.parent) {
            if (p.clip === true) {
                var r = it.mapToItem(p, 0, 0);
                var vx = Math.min(r.x + it.width, p.width) - Math.max(r.x, 0);
                var vy = Math.min(r.y + it.height, p.height) - Math.max(r.y, 0);
                if (vx < it.width * 0.5 || vy < it.height * 0.5) return false;
            }
        }
        return true;
    }

    // ---------- focus look: the focused item grows a little ----------
    // The thing that grows is the visual of the MouseArea (its parent: the tile / button / tab), not the invisible MouseArea itself.
    // Items at the edge of the panel / of a clipping list would spill out when they grow around their centre, so they grow
    // towards the inside instead (transformOrigin is moved to the edge) and, if there is still not enough room, grow less.
    property Item cur: null           // item that is grown now
    property Item old: null           // item that is shrinking back
    property real curT: 0             // 0..1 grow progress of `cur`
    property real oldT: 0
    property real curGain: 0.06
    property real oldGain: 0.06
    property real curZ: 0
    property real oldZ: 0
    property int curOrigin0: Item.Center     // original transformOrigin of `cur` (restored afterwards)
    property int oldOrigin0: Item.Center
    onCurTChanged: { if (cur) cur.scale = 1 + curGain * curT; }
    onOldTChanged: { if (old) old.scale = 1 + oldGain * oldT; }

    NumberAnimation { id: growAnim; target: self; property: "curT"; from: 0; to: 1; duration: rootWindow.ui(130); easing.type: Easing.OutBack; easing.overshoot: 2.4 }
    NumberAnimation { id: shrinkAnim; target: self; property: "oldT"; to: 0; duration: rootWindow.ui(100); easing.type: Easing.OutCubic
        onFinished: { if (self.old) { self.old.scale = 1; self.old.z = self.oldZ; self.old.transformOrigin = self.oldOrigin0; self.old = null; } } }

    function visualOf(mouseArea) { return (mouseArea && mouseArea.parent && mouseArea.parent !== scopeItem) ? mouseArea.parent : mouseArea; }
    // wide items grow by about 12 px, small ones by up to 9 %
    function gainFor(it) { return Math.max(0.025, Math.min(0.09, 12 / Math.max(1, it.width))); }

    // free space between the item and the nearest clipping edge (clipping parents, the control center body, the detail overlay)
    function roomAround(v) {
        var m = { l: 1e6, r: 1e6, t: 1e6, b: 1e6 };
        for (var p = v.parent; p; p = p.parent) {
            var bound = (p === scopeItem || p === detailItem);
            if (p.clip === true || bound) {
                var r = v.mapToItem(p, 0, 0);
                m.l = Math.min(m.l, r.x);
                m.t = Math.min(m.t, r.y);
                m.r = Math.min(m.r, p.width - (r.x + v.width));
                m.b = Math.min(m.b, p.height - (r.y + v.height));
            }
            if (bound) break;
        }
        return m;
    }
    // best anchor point (0 = start edge, 0.5 = centre, 1 = end edge) on one axis and the largest gain that fits there
    function axisPlan(size, lo, hi, want) {
        lo = Math.max(0, lo); hi = Math.max(0, hi);
        var opts = [0.5, 0, 1], bestF = 0.5, bestG = -1;
        for (var i = 0; i < 3; i++) {
            var f = opts[i], g = want;
            if (f > 0) g = Math.min(g, lo / (f * size));
            if (f < 1) g = Math.min(g, hi / ((1 - f) * size));
            if (g > bestG + 1e-6) { bestG = g; bestF = f; }
        }
        return { f: bestF, g: bestG };
    }
    function originEnum(fx, fy) {
        if (fy === 0) return fx === 0 ? Item.TopLeft : (fx === 1 ? Item.TopRight : Item.Top);
        if (fy === 1) return fx === 0 ? Item.BottomLeft : (fx === 1 ? Item.BottomRight : Item.Bottom);
        return fx === 0 ? Item.Left : (fx === 1 ? Item.Right : Item.Center);
    }
    // Shrinks the room (m) by the neighbouring buttons: on each side the nearest other button that lies beside the item
    // (not one that is inside it, like a close icon in a row) limits how far the item may grow in that direction.
    function neighbourRoom(v, m) {
        var rv = v.mapToItem(self, 0, 0);
        var vl = rv.x, vt = rv.y, vr = rv.x + v.width, vb = rv.y + v.height;
        var list = targets();
        for (var i = 0; i < list.length; i++) {
            var o = visualOf(list[i].item);
            if (!o || o === v) continue;
            var ro = o.mapToItem(self, 0, 0);
            var ol = ro.x, ot = ro.y, orr = ro.x + o.width, ob = ro.y + o.height;
            var ovY = Math.min(vb, ob) - Math.max(vt, ot);
            var ovX = Math.min(vr, orr) - Math.max(vl, ol);
            if (ovY > Math.min(v.height, o.height) * 0.3) {
                if (orr <= vl + 0.5) m.l = Math.min(m.l, Math.max(0, vl - orr));
                else if (ol >= vr - 0.5) m.r = Math.min(m.r, Math.max(0, ol - vr));
            }
            if (ovX > Math.min(v.width, o.width) * 0.3) {
                if (ob <= vt + 0.5) m.t = Math.min(m.t, Math.max(0, vt - ob));
                else if (ot >= vb - 0.5) m.b = Math.min(m.b, Math.max(0, ot - vb));
            }
        }
        return m;
    }
    function planFor(v) {
        var want = gainFor(v);
        var m = roomAround(v);                                   // room inside the panel / clipping lists only
        var px = axisPlan(Math.max(1, v.width), m.l, m.r, want);
        var py = axisPlan(Math.max(1, v.height), m.t, m.b, want);
        var gPanel = Math.max(0, Math.min(px.g, py.g));
        var n = neighbourRoom(v, { l: m.l, r: m.r, t: m.t, b: m.b });   // ... and the gaps to the neighbouring buttons
        var qx = axisPlan(Math.max(1, v.width), n.l, n.r, want);
        var qy = axisPlan(Math.max(1, v.height), n.t, n.b, want);
        // buttons that sit very close to each other still get a small (2 %) grow so that something is visible
        var g = Math.max(Math.max(0, Math.min(qx.g, qy.g)), Math.min(gPanel, 0.02));
        return { gain: g, origin: originEnum(qx.f, qy.f) };
    }

    function setVisual(v) {
        if (v === cur) return;
        shrinkAnim.stop();
        if (old) { old.scale = 1; old.z = oldZ; old.transformOrigin = oldOrigin0; old = null; }   // a previous item that was still shrinking: finish it
        if (cur) { old = cur; oldGain = curGain; oldZ = curZ; oldOrigin0 = curOrigin0; oldT = curT; shrinkAnim.restart(); }
        growAnim.stop();
        cur = v;
        curT = 0;
        if (v) {
            var pl = planFor(v);
            curGain = pl.gain;
            curOrigin0 = v.transformOrigin;
            v.transformOrigin = pl.origin;
            curZ = v.z; v.z = curZ + 20;
            growAnim.restart();
        }
    }
    function resetVisual() {
        growAnim.stop(); shrinkAnim.stop();
        if (cur) { cur.scale = 1; cur.z = curZ; cur.transformOrigin = curOrigin0; cur = null; }
        if (old) { old.scale = 1; old.z = oldZ; old.transformOrigin = oldOrigin0; old = null; }
    }

    function refreshRing() {          // keeps the grown item in sync: drops it when the item is gone, scrolls it into view
        if (!valid(target)) { target = null; ringShown = false; setVisual(null); return; }
        setVisual(visualOf(target));
        ensureVisible(target);
    }
    // scroll the surrounding list / flickable so that the item is fully visible
    function ensureVisible(it) {
        var f = it.parent;
        while (f && !(f.contentY !== undefined && f.contentHeight !== undefined && f.flickableDirection !== Flickable.HorizontalFlick)) f = f.parent;
        if (!f || f === scopeItem) return;
        var p = it.mapToItem(f.contentItem, 0, 0);
        if (p.y < f.contentY) f.contentY = Math.max(0, p.y - 6);
        else if (p.y + it.height > f.contentY + f.height) f.contentY = Math.min(Math.max(0, f.contentHeight - f.height), p.y + it.height - f.height + 6);
    }
    function select(it, fromMouse) { hoverSel = (fromMouse === true); target = it; ringShown = true; refreshRing(); }

    Timer {   // layouts move (lists, tab changes): keep following the item, drop it when it is gone
        interval: 100; repeat: true; running: self.ringShown && rootWindow.ccVisible
        onTriggered: self.refreshRing()
    }
    Connections { target: rootWindow; function onCcVisibleChanged() { if (!rootWindow.ccVisible) { self.target = null; self.ringShown = false; self.resetVisual(); } } }
    Component.onDestruction: resetVisual()

    // The item that has the KEYBOARD focus (not the one under the mouse): the tabs draw a ring around it (see windows/controlcenter/CcTopStrip.qml)
    Binding { target: rootWindow; property: "ccFocusItem"; value: (self.target !== null && !self.hoverSel) ? self.target : null }

    // ---------- mouse ----------
    // The item under the pointer is focused like with the keyboard (so it grows). A passive HoverHandler: the MouseAreas below
    // keep working as before (clicks, their own hover colors, wheel, dragging sliders).
    property var hoverCache: []
    property real hoverCacheAt: 0
    function hoverTargets() {
        var now = Date.now();
        if (now - hoverCacheAt > 120) { hoverCache = collect(root()); hoverCacheAt = now; }   // pages / lists change: refresh now and then
        return hoverCache;
    }
    function hoverAt(x, y) {
        if (!rootWindow.ccVisible) return;
        var list = hoverTargets();
        var best = null, bestArea = 1e12;
        for (var i = 0; i < list.length; i++) {
            var it = list[i];
            if (!valid(it) || !it.visible) continue;
            // Test in the item's OWN coordinates (mapFromItem includes the grow transform): the pointer is "on" an item as long as it
            // is over what you see. Testing against the resting rectangle made an item that had grown under the pointer at its
            // edge lose the pointer, shrink, get it back, grow ... forever.
            var q = it.mapFromItem(self, x, y);
            if (q.x >= 0 && q.x <= it.width && q.y >= 0 && q.y <= it.height) {
                var a = it.width * it.height;
                if (it === target) a *= 0.999;                          // the item that already has the focus wins ties (hysteresis)
                if (a < bestArea) { best = it; bestArea = a; }       // the smallest one: a close icon inside a row wins over the row
            }
        }
        if (best) { if (best !== target) select(best, true); else hoverSel = true; }
        else hoverLeave();
    }
    function hoverLeave() {
        if (hoverSel && target) { hoverSel = false; target = null; ringShown = false; setVisual(null); }
    }
    HoverHandler {
        id: pointerHover
        enabled: rootWindow.ccVisible
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onPointChanged: self.hoverAt(point.position.x, point.position.y)
        onHoveredChanged: { if (!hovered) self.hoverLeave(); }
    }
    // the cache must not outlive a page change (hover would use items of the page that is gone)
    Connections { target: rootWindow; function onCcPageChanged() { self.hoverCacheAt = 0; } }

    // ---------- movement ----------
    function readingOrder(a, b) { return Math.abs(a.cy - b.cy) > 10 ? a.cy - b.cy : a.cx - b.cx; }
    function pickFirst(list) {
        var body = list.filter(function(t) { return !t.item.kbTab; });       // start in the page, not on the tabs
        var l = (body.length > 0 ? body : list).slice().sort(readingOrder);
        return l.length ? l[0].item : null;
    }
    function cycle(step) {
        var list = targets().sort(readingOrder);
        if (list.length === 0) return;
        var idx = -1;
        for (var i = 0; i < list.length; i++) if (list[i].item === target) idx = i;
        if (idx < 0) { select(pickFirst(list)); return; }
        select(list[(idx + step + list.length) % list.length].item);
    }
    function move(dx, dy) {
        var list = targets();
        if (list.length === 0) return;
        var cur = null;
        for (var i = 0; i < list.length; i++) if (list[i].item === target) cur = list[i];
        if (!cur) { select(pickFirst(list)); return; }
        var best = null, bestCost = 1e9;
        for (var j = 0; j < list.length; j++) {
            var t = list[j];
            if (t.item === cur.item) continue;
            var ox = t.cx - cur.cx, oy = t.cy - cur.cy;
            var along = dx !== 0 ? ox * dx : oy * dy;
            var across = dx !== 0 ? Math.abs(oy) : Math.abs(ox);
            if (along < 4) continue;
            var cost = along + 2.5 * across;
            if (cost < bestCost) { bestCost = cost; best = t; }
        }
        if (best) select(best.item);
    }
    function edge(last) {
        var list = targets().sort(readingOrder);
        if (list.length) select(last ? list[list.length - 1].item : list[0].item);
    }
    // previous / next / n-th tab
    function tabs() { return collect(scopeItem).filter(function(it) { return it.kbTab === true; }).sort(function(a, b) {
        var pa = a.mapToItem(self, 0, 0), pb = b.mapToItem(self, 0, 0); return pa.x - pb.x; }); }
    function tabStep(d) {
        var t = tabs(); if (t.length === 0) return;
        var idx = 0;
        for (var i = 0; i < t.length; i++) if (t[i].kbTabId === rootWindow.ccTab) idx = i;
        t[(idx + d + t.length) % t.length].clicked(null);
        if (ringShown && target && target.kbTab) Qt.callLater(function() { self.select(self.tabs().filter(function(x) { return x.kbTabId === rootWindow.ccTab; })[0] || null); });
    }
    function tabJump(n) { var t = tabs(); if (n >= 0 && n < t.length) t[n].clicked(null); }

    function activate(alt) {
        if (!valid(target)) return;
        if (alt && typeof target.kbAlt === "function") target.kbAlt();
        else if (typeof target.kbStep === "function") return;               // sliders are changed with Left / Right
        else target.clicked(null);
    }

    function handleKey(event) {
        if (!rootWindow.ccVisible) return;
        var k = event.key, mod = event.modifiers;
        var fi = self.Window.activeFocusItem;
        var typing = fi && fi !== scopeItem && fi.cursorPosition !== undefined;   // a text field has the keyboard
        var ctrl = (mod & Qt.ControlModifier) !== 0, shift = (mod & Qt.ShiftModifier) !== 0;

        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            scopeItem.forceActiveFocus();
            cycle((k === Qt.Key_Backtab || shift) ? -1 : 1);
            event.accepted = true; return;
        }
        if (k === Qt.Key_PageDown || (ctrl && k === Qt.Key_Right)) { tabStep(1); event.accepted = true; return; }
        if (k === Qt.Key_PageUp || (ctrl && k === Qt.Key_Left)) { tabStep(-1); event.accepted = true; return; }
        if (typing) return;                                                       // let the text field have everything else
        if (k === Qt.Key_BracketRight) { tabStep(1); event.accepted = true; return; }
        if (k === Qt.Key_BracketLeft) { tabStep(-1); event.accepted = true; return; }
        if (k >= Qt.Key_1 && k <= Qt.Key_9 && mod === Qt.NoModifier) { tabJump(k - Qt.Key_1); event.accepted = true; return; }
        if (k === Qt.Key_Up) { move(0, -1); event.accepted = true; return; }
        if (k === Qt.Key_Down) { move(0, 1); event.accepted = true; return; }
        if (k === Qt.Key_Left || k === Qt.Key_Right) {
            var dir = k === Qt.Key_Right ? 1 : -1;
            if (ringShown && valid(target) && typeof target.kbStep === "function") target.kbStep(dir * (shift ? 1 : 5));
            else move(dir, 0);
            event.accepted = true; return;
        }
        if (k === Qt.Key_Home) { edge(false); event.accepted = true; return; }
        if (k === Qt.Key_End) { edge(true); event.accepted = true; return; }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (!ringShown) { cycle(1); }
            else activate(shift);
            event.accepted = true; return;
        }
    }
}
