import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgGeneral    (was CfgGeneral.qml)
// Config > General: interface language, optional control center tabs (Wi-Fi, Bluetooth) and where the settings are kept.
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
    visible: rootWindow.cfgSub === "general"
    onVisibleChanged: if (visible) rootWindow.deps.check()

    // ---------------- language ----------------
    Text {
        text: I18n.tr("LANGUAGE")
        color: rootWindow.themeAccent
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
        font.bold: true
    }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: [ { id: "auto", n: "Auto" }, { id: "en", n: "English" }, { id: "tr", n: "Türkçe" } ]
            delegate: Rectangle {
                id: chip
                required property var modelData
                property bool on: rootWindow.langChoice === modelData.id
                width: chipText.implicitWidth + 26
                height: 30
                radius: rootWindow.radiusM
                color: on ? rootWindow.themeAccent : (chipMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: chip.modelData.id === "auto" ? I18n.tr("Auto") : chip.modelData.n
                    color: chip.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                    font.bold: chip.on
                }
                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.langChoice = chip.modelData.id; rootWindow.saveSettings(); }
                }
            }
        }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: I18n.tr("Auto follows the system locale (LANG). Active language: ") + (I18n.lang === "tr" ? "Türkçe" : "English")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }

    // ---------------- optional tabs ----------------
    Text {
        text: I18n.tr("CONTROL CENTER TABS")
        color: rootWindow.themeAccent
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
        font.bold: true
    }
    CfgToggleRow {
        rootWindow: self.rootWindow
        width: self.width
        label: "Wi-Fi tab (needs NetworkManager)"
        checked: rootWindow.showWifiTab
        onToggled: { rootWindow.showWifiTab = !rootWindow.showWifiTab; rootWindow.saveSettings(); }
    }
    CfgToggleRow {
        rootWindow: self.rootWindow
        width: self.width
        label: "Bluetooth tab (needs bluetoothctl)"
        checked: rootWindow.showBtTab
        onToggled: { rootWindow.showBtTab = !rootWindow.showBtTab; rootWindow.saveSettings(); }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: I18n.tr("The Wi-Fi and Bluetooth tiles on the General tab stay either way: these switches only add or remove the full tabs.")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }

    // ---------------- missing programs (shown only when something is missing) ----------------
    Text {
        visible: rootWindow.deps.missing.length > 0
        text: I18n.tr("Missing programs")
        color: "#F9E2AF"
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
        font.bold: true
    }
    Text {
        visible: rootWindow.deps.missing.length > 0
        width: parent.width
        wrapMode: Text.WordWrap
        text: rootWindow.deps.summary
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }

    // ---------------- where things are kept ----------------
    Text {
        text: I18n.tr("SETTINGS FILE")
        color: rootWindow.themeAccent
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
        font.bold: true
    }
    Text {
        width: parent.width
        wrapMode: Text.WrapAnywhere
        text: rootWindow.settingsPath
        color: rootWindow.themeFg
        font.family: "monospace"
        font.pixelSize: rootWindow.fsSmall
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: I18n.tr("Everything you change in this window is saved in this one file (readable only by you). The Navidrome password is kept in the system keyring when libsecret (secret-tool) is available.")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
}
