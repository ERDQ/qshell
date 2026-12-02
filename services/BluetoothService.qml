import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// BluetoothService - device list and connect / disconnect (control center > Bluetooth)
// One instance, rootWindow.bluetooth
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Bluetooth devices (Bluetooth tab in the control center) ----
    property var devices: []            // [{ mac, name, connected, icon, battery }]

    property string busyMac: ""         // device that is connecting / disconnecting right now

    property bool listLoaded: false

    Process {
        id: listProc
        command: ["bash", "-c", Data.btListScript]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                var arr = [];
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i].trim();
                    if (l === "") continue;
                    var p = l.split("|");
                    var n = p.length;
                    if (n < 5) continue;
                    // fields are read from the end so a '|' inside a device name cannot break anything
                    arr.push({ mac: p[0], name: p.slice(1, n - 3).join("|"), connected: p[n - 3] === "yes",
                               icon: p[n - 2], battery: p[n - 1] !== "" ? parseInt(p[n - 1]) : -1 });
                }
                arr.sort(function(a, b) { return (b.connected - a.connected) || a.name.localeCompare(b.name); });
                mod.devices = arr;
                mod.listLoaded = true;
            }
        }
    }

    Process {
        id: actProc
        property string mac: ""
        property string action: ""        // connect | disconnect
        environment: ({ "BT_MAC": mac, "BT_ACT": action })
        command: mac === "" ? [] : ["bash", "-c", "timeout 20 bluetoothctl \"$BT_ACT\" \"$BT_MAC\" >/dev/null 2>&1"]
        onRunningChanged: {
            if (!running && mod.busyMac !== "") {
                mod.busyMac = "";
                mod.refresh();
                mod.host.statusRefreshTimer.restart();     // updates the Bluetooth tile subtitle too
            }
        }
    }

    function refresh() {
        if (!listProc.running) listProc.running = true;
    }

    function toggle(d) {
        if (busyMac !== "" || actProc.running) return;
        if (!/^[0-9A-Fa-f:]{17}$/.test(d.mac)) return;
        if (!mod.host.btOn) { mod.host.toggleBluetooth(); return; }     // controller is off: first click powers it on
        busyMac = d.mac;
        actProc.mac = d.mac;
        actProc.action = d.connected ? "disconnect" : "connect";
        Qt.callLater(function() { actProc.running = true; });
    }

    function iconFor(t) {
        t = String(t || "");
        if (t.indexOf("headset") >= 0 || t.indexOf("headphone") >= 0) return mod.host.glyph(0xF02CB);
        if (t.indexOf("keyboard") >= 0) return mod.host.glyph(0xF030C);
        if (t.indexOf("mouse") >= 0) return mod.host.glyph(0xF037D);
        if (t.indexOf("audio-card") >= 0 || t.indexOf("speaker") >= 0) return mod.host.glyph(0xF04C3);
        if (t.indexOf("phone") >= 0) return mod.host.glyph(0xF011C);
        if (t.indexOf("gaming") >= 0 || t.indexOf("joystick") >= 0) return mod.host.glyph(0xF0297);
        return mod.host.glyph(0xF00AF);
    }

    Timer {
        interval: 4000
        repeat: true
        running: mod.host.ccVisible && mod.host.ccPage === "bt"
        onTriggered: mod.refresh()
    }
}
