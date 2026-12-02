import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgFetchShade    (was CfgFetchShade.qml)
//   Default  = no flag is sent: fetch uses its own config (~/.config/fetch/config, shading_mode=) or its ascii ramp
//   ASCII    = characters  . , - ~ : ; = ! * # $ @   (fetch --shading-mode ascii)
//   Blocks   = sub cell blocks, 2x2 per character, smoother edges  (fetch --shading-mode blocks)
//   Sextants = sub cell blocks, 2x3 per character, finest look. Needs a font that has the "Symbols for Legacy Computing" glyphs
// `value` holds the choice ("default", "ascii", "blocks" or "sextants"); picked(v) is sent when it changes.
// ---------------------------------------------------------------------
Column {
    id: self
    required property var rootWindow
    property string label: ""
    property string value: "default"
    signal picked(string v)

    width: 340
    spacing: 6

    Text {
        text: I18n.tr(self.label)
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: [ { id: "default", n: "Default" }, { id: "ascii", n: "ASCII" }, { id: "blocks", n: "Blocks" }, { id: "sextants", n: "Sextants" } ]
            delegate: Rectangle {
                id: chip
                required property var modelData
                property bool on: self.value === modelData.id
                width: chipText.implicitWidth + 22
                height: 28
                radius: rootWindow.radiusM
                color: on ? rootWindow.themeAccent : (chipMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                opacity: (rootWindow.fetch.fetchShadeOk || modelData.id === "default") ? 1 : 0.45
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: chip.modelData.n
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
                    onClicked: self.picked(chip.modelData.id)
                }
            }
        }
    }
    Text {
        visible: !rootWindow.fetch.fetchShadeOk && rootWindow.fetch.fetchBinChecked
        width: parent.width
        wrapMode: Text.WordWrap
        text: rootWindow.fetch.fetchBinPath === "" ? I18n.tr("fetch was not found.") : I18n.tr("This fetch version has no --shading-mode: update fetch to use it (the choice is kept, it just has no effect yet).")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall - 1
    }
}
