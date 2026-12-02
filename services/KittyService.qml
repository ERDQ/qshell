import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// KittyService - recolours kitty terminals from the accent colour.
// One instance, rootWindow.kitty.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property alias kittyDebounce: kittyDebounce

    // How much of the accent's brightness the kitty background keeps (100 = the accent itself, lower = darker)
    property int kittyDimPct: 60

    // Highest brightness (0-255, perceived luma) the kitty background may have; very bright accents (white, yellow) are pulled down to it
    property int kittyMaxLum: 110

    property string kittyLastKey: ""

    // themeAccent animates for 600 ms (it changes every frame): wait until it has settled, then send once
    Timer { id: kittyDebounce; interval: 350; repeat: false; onTriggered: mod.syncKittyColors() }

    function syncKittyColors() {
        var hex = mod.host.themeAccent.toString();
        var key = hex + "|" + kittyDimPct + "|" + kittyMaxLum;
        if (key === kittyLastKey) return;                 // nothing new to send
        if (kittyThemeProc.running) { kittyThemeProc.again = true; return; }
        kittyLastKey = key;
        kittyThemeProc.hexColor = hex;
        kittyThemeProc.running = true;
    }

    onKittyDimPctChanged: kittyDebounce.restart()

    onKittyMaxLumChanged: kittyDebounce.restart()

    Process {
        id: kittyThemeProc
        property string hexColor: ""
        property bool again: false
        command: ["bash", Data.script("kitty-colors.sh")]
        environment: ({"HEX_COLOR": hexColor, "DIM": String(mod.kittyDimPct), "MAXLUM": String(mod.kittyMaxLum)})
        onRunningChanged: { if (!running && again) { again = false; mod.syncKittyColors(); } }
    }
}
