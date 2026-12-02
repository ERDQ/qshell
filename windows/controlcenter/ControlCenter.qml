import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications

// =========================================================================
//  ControlCenter.qml - the control center inside the island (was IslandControlCenter.qml). This file is the panel itself,
//  the tabs / pages below it are inline components that used to be files of their own.
//  Components in this file:
//   CcTopStrip
//   CcSubStrip
//   CcMainPage
//   CcNotifDetail
//   CcSystemPage
//   CcWifiPage
//   CcBluetoothPage
//   CcPhrasesPage
//   CcStopwatchPage
//   CcServerPage
//   CcKeyboard
//   NavidromeTab
//   SongDownloadTab
// =========================================================================
// ControlCenter.qml - part of IslandWindow.qml
Item {
    id: self
    required property var rootWindow
    required property var hub

    Component.onCompleted: { hub.ccStrip = ccStrip; }
    // fixed size = the size of the open island (see the launcher)
    anchors.top: parent.top
    anchors.topMargin: 44
    anchors.horizontalCenter: parent.horizontalCenter
    width: 728 - 32
    height: (rootWindow.ccHasSub ? 406 : 370) - 44 - 16

    // Driven by the island state (see CONTENT CHOREOGRAPHY): the body glides in from the bottom edge, the top strip from the top edge.
    readonly property bool live: hub.islandBar.state === "cc"
    visible: live || hub.islandBar.pCc > 0
    enabled: live
    opacity: hub.islandBar.fxOp(hub.islandBar.pCc, 0)
    transform: Translate { y: hub.islandBar.fxY(hub.islandBar.pCc, 1, 1) }
    // clipping would cut the top strip in half while it travels; the island's own edge already clips everything
    clip: hub.islandBar.pCc >= 0.999

    onLiveChanged: {
        if (live) {
            Qt.callLater(function() { self.forceActiveFocus(); });
            rootWindow.updateCcProc.running = true;
            rootWindow.ccStatusProc.running = true;
        }
    }

    Keys.enabled: rootWindow.ccVisible
    Keys.onPressed: (event) => ccKb.handleKey(event)        // arrows / Tab / Enter ... (see windows/controlcenter/CcKeyboard.qml)
    Keys.onEscapePressed: {
        if (rootWindow.notifDetail !== null) rootWindow.closeNotifDetail();
        else rootWindow.ccVisible = false;
    }

    // ---- top strip: tabs + system info ----
    CcTopStrip {
        id: ccStrip
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // ---- Configuration sub tabs (all appearance settings live here) ----
    CcSubStrip {
        id: cfgStrip
        rootWindow: self.rootWindow
        hub: self.hub
    }

    CcMainPage {
        id: ccBody
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== SYSTEM TAB ===================
    CcSystemPage {
        id: ccSysTab
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== BLUETOOTH TAB ===================
    CcBluetoothPage {
        id: ccBtTab
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== WI-FI TAB (optional: Config > General) ===================
    CcWifiPage {
        id: ccWifiTab
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== NAVIDROME TAB ===================
    Repeater {
        model: (rootWindow.serverMode && rootWindow.navidrome) ? 1 : 0       // created only while Server mode is on (the object it shows exists only then)
        delegate: NavidromeTab {
            id: ccNdTab
            host: rootWindow
            player: rootWindow.navidrome
            anchors.top: cfgStrip.bottom
            anchors.topMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            visible: rootWindow.ccPage === "nd"
            onReleaseFocus: self.forceActiveFocus()
        }
    }

    // =================== SONG DOWNLOAD TAB ===================
    Repeater {
        model: (rootWindow.serverMode && rootWindow.songDl) ? 1 : 0       // created only while Server mode is on (the object it shows exists only then)
        delegate: SongDownloadTab {
            id: ccDlTab
            host: rootWindow
            dl: rootWindow.songDl
            anchors.top: cfgStrip.bottom
            anchors.topMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            visible: rootWindow.ccPage === "dl"
            onReleaseFocus: self.forceActiveFocus()
        }
    }

    // =================== PHRASES TAB ===================
    CcPhrasesPage {
        id: ccPhrTab
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== STOPWATCH TAB ===================
    CcStopwatchPage {
        id: ccSwTab
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== SERVER TAB ===================
    CcServerPage {
        id: ccServerTab
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // =================== NOTIFICATION DETAIL ===================
    CcNotifDetail {
        id: notifDetailPane
        rootWindow: self.rootWindow
        hub: self.hub
    }

    // keyboard navigation: focus ring + key handling
    CcKeyboard {
        id: ccKb
        rootWindow: self.rootWindow
        hub: self.hub
        scopeItem: self
        detailItem: notifDetailPane
    }

}
