import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgFetchColor    (was CfgFetchColor.qml)
//   Default   = control center tab: fetch's own colours (what fastfetch / fetch's config give the logo); lock screen and desktop widget: the
//               accent colour (follows the wallpaper). The other choices paint the WHOLE logo in one colour.
//   Accent    = the accent colour: it follows the wallpaper while "Wallpaper accent" is on (control center tile), else the theme's accent
//   Primary / Secondary / Tertiary = the matugen colours of the wallpaper (the same ones the lock screen clock uses)
//   Text      = the theme's text colour
//   Custom    = a hex colour (#RRGGBB)
// `value` holds the choice ("auto", "accent", "primary", "secondary", "tertiary", "text" or "#rrggbb"); picked(v) is sent when it changes.
// ---------------------------------------------------------------------
Column {
    id: self
    required property var rootWindow
    property string label: ""
    property string value: "auto"
    signal picked(string v)

    width: 340
    spacing: 6

    readonly property bool isHex: /^#[0-9A-Fa-f]{6}$/.test(value)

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
            model: [ { id: "auto", n: "Default" }, { id: "accent", n: "Accent" }, { id: "primary", n: "Primary" },
                     { id: "secondary", n: "Secondary" }, { id: "tertiary", n: "Tertiary" }, { id: "text", n: "Text" }, { id: "custom", n: "Custom" } ]
            delegate: Rectangle {
                id: chip
                required property var modelData
                property bool on: modelData.id === "custom" ? self.isHex : self.value === modelData.id
                width: chipText.implicitWidth + 22
                height: 28
                radius: rootWindow.radiusM
                color: on ? rootWindow.themeAccent : (chipMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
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
                    onClicked: {
                        if (chip.modelData.id !== "custom") self.picked(chip.modelData.id);
                        else if (!self.isHex) self.picked(String(rootWindow.themeAccent).substring(0, 7));   // start from the accent
                    }
                }
            }
        }
    }
    // custom colour: a hex field with a swatch
    Rectangle {
        visible: self.isHex
        width: parent.width
        height: visible ? 36 : 0
        radius: rootWindow.radiusM
        color: rootWindow.themeAltBg
        border.width: 1
        border.color: hexIn.activeFocus ? rootWindow.themeAccent : "transparent"
        Rectangle {
            id: swatch
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18; radius: 9
            color: self.isHex ? self.value : "transparent"
        }
        TextInput {
            id: hexIn
            anchors.fill: parent
            anchors.leftMargin: 38
            anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            color: rootWindow.themeFg
            font.pixelSize: rootWindow.fsBody
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            selectByMouse: true
            clip: true
            maximumLength: 7
            text: self.isHex ? self.value : ""
            onEditingFinished: {
                var t = text.trim();
                if (/^[0-9A-Fa-f]{6}$/.test(t)) t = "#" + t;
                if (/^#[0-9A-Fa-f]{6}$/.test(t)) self.picked(t.toUpperCase());
                else text = self.value;
            }
        }
    }
}
