import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgConnections    (was CfgConnections.qml)
// Config > Connections: server mode and the addresses the shell talks to (nothing personal is written in the code).
// ---------------------------------------------------------------------
Column {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.cfgStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    width: 420
    spacing: 14
    visible: rootWindow.cfgSub === "conn"

    Text {
        text: I18n.tr("CONNECTIONS")
        color: rootWindow.themeAccent
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
        font.bold: true
    }

    // Server mode: off (default) = the shell works on its own: the island shows what any MPRIS player plays (playerctl), there is
    // no Navidrome tab / player / desktop widget and no Server tab. On = the Navidrome client, the Server tab (podman over ssh) and the
    // fields below.
    CfgToggleRow {
        rootWindow: self.rootWindow
        width: 400
        label: "Server mode (Navidrome player + Server tab)"
        checked: rootWindow.serverMode
        onToggled: { rootWindow.serverMode = !rootWindow.serverMode; rootWindow.saveSettings(); }
    }
    Text {
        width: 400
        wrapMode: Text.WordWrap
        text: rootWindow.serverMode
              ? I18n.tr("On: the island plays from your Navidrome server, and the control center has the Navidrome and Server tabs.")
              : I18n.tr("Off: the island shows whatever your media player plays (playerctl). The Navidrome and Server tabs are hidden.")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }

    CfgConnField {
        visible: rootWindow.serverMode
        rootWindow: self.rootWindow
        label: "Navidrome server address"
        placeholder: "http://host:4533"
        optKey: "navidrome"
    }
    CfgConnField {
        visible: rootWindow.serverMode
        rootWindow: self.rootWindow
        label: "Navidrome user"
        placeholder: "user name"
        optKey: "navuser"
    }
    CfgConnField {
        visible: rootWindow.serverMode
        rootWindow: self.rootWindow
        label: rootWindow.secretToolOk ? "Navidrome password (stored in the system keyring)" : I18n.tr("Navidrome password (no keyring found: stored as plain text in ") + rootWindow.settingsPath + ")"
        placeholder: "password"
        optKey: "navpass"
        secret: true
    }
    CfgConnField {
        visible: rootWindow.serverMode
        rootWindow: self.rootWindow
        label: "Song download service address (your app.py, optional)"
        placeholder: "http://host:5005"
        optKey: "songdl"
    }
    CfgConnField {
        visible: rootWindow.serverMode
        rootWindow: self.rootWindow
        label: "Server (Server tab: ssh target)"
        placeholder: "user@host, ssh alias or local"
        optKey: "ssh"
    }
    CfgConnField {
        rootWindow: self.rootWindow
        label: "Web search address (the query is appended)"
        placeholder: "https://duckduckgo.com/?q="
        optKey: "search"
    }

    Text {
        width: 400
        wrapMode: Text.WordWrap
        text: I18n.tr("Press Enter or click outside a field to apply. An empty server field turns the server monitoring off. The ssh target needs key based login (no password prompt).")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
}
