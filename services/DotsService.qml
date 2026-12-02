import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// DotsService - the workspace dots on the desktop: a vanished workspace's dot fades out, a new one grows in.
// One instance, rootWindow.dots.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property alias wsModel: wsModel

    // ---- Desktop dots: a vanished workspace's dot slowly fades, a new one grows in ----
    ListModel { id: wsModel }

    Timer {
        id: wsCleanupTimer
        interval: mod.host.dotMs + 80
        repeat: false
        onTriggered: {
            for (var i = wsModel.count - 1; i >= 0; i--)
                if (!wsModel.get(i).alive) wsModel.remove(i);
        }
    }

    function syncWorkspaces() {
        var ids = mod.host.workspaceIds;
        var anyDead = false;
        for (var i = 0; i < wsModel.count; i++) {
            var al = ids.indexOf(wsModel.get(i).wsId) >= 0;
            if (wsModel.get(i).alive !== al) wsModel.setProperty(i, "alive", al);
            if (!al) anyDead = true;
        }
        for (var j = 0; j < ids.length; j++) {
            var found = false;
            for (var k = 0; k < wsModel.count; k++) {
                if (wsModel.get(k).wsId === ids[j]) { found = true; break; }
            }
            if (!found) {
                var pos = 0;
                while (pos < wsModel.count && wsModel.get(pos).wsId < ids[j]) pos++;
                wsModel.insert(pos, { wsId: ids[j], alive: true });
            }
        }
        if (anyDead) wsCleanupTimer.restart();
    }

    Connections { target: mod.host; function onWorkspaceIdsChanged() { mod.syncWorkspaces(); } }

    Timer { running: true; interval: 400; repeat: false; onTriggered: mod.syncWorkspaces() }
}
