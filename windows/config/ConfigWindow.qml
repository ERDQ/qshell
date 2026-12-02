import QtQuick
import Quickshell

// =========================================================================
//  ConfigWindow.qml - the Configuration window (FloatingWindow, loaded only while it is open).
//  Every page and shared control is a file of its own in this folder (Cfg*.qml).
// =========================================================================
// =====================================================================
//  [35] CONFIG WINDOW
//       A normal-looking app window living inside shell.qml. Open it by typing "config" in the launcher.
//       Holds every appearance setting that used to be the Configuration tab of the control center.
//       It has a fixed size on purpose: tiling compositors (Hyprland) float such windows automatically.
//       Remove minimumSize / maximumSize if you would rather resize it (then add a float window rule).
// =====================================================================
LazyLoader {
    id: vroot
    required property var rootWindow
    active: rootWindow.configVisible

    FloatingWindow {
        id: cfgWin
        QtObject {
            id: hubObj
            property alias ccContent: ccContent
            property alias cfgHead: cfgHead
            property alias cfgPagesArea: cfgPagesArea
            property alias cfgSide: cfgSide
            property var cfgStrip: null
            property var fxSliderComp: null
        }
        visible: true
        title: "Config"
        color: rootWindow.themeBg
        implicitWidth: 980
        implicitHeight: 600
        minimumSize: Qt.size(980, 600)
        maximumSize: Qt.size(980, 600)
        onVisibleChanged: { if (!visible) rootWindow.configVisible = false; }

        Item {
            id: ccContent
            anchors.fill: parent
            focus: true
            Component.onCompleted: forceActiveFocus()
            Keys.onEscapePressed: rootWindow.configVisible = false

            readonly property string curLabel: {
                var t = rootWindow.cfgSubTabsShown;
                for (var i = 0; i < t.length; i++) if (t[i].id === rootWindow.cfgSub) return t[i].label;
                return "";
            }

            // ---------------- sidebar ----------------
            CfgSidebar {
                id: cfgSide
                rootWindow: vroot.rootWindow
                hub: hubObj
            }

            // ---------------- header ----------------
            CfgHeader {
                id: cfgHead
                rootWindow: vroot.rootWindow
                hub: hubObj
            }

            // ---------------- pages ----------------
            CfgPages {
                id: cfgPagesArea
                rootWindow: vroot.rootWindow
                hub: hubObj
            }
        }
    }

}
