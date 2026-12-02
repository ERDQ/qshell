import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgFont    (was CfgFont.qml)
// ---------------------------------------------------------------------
Row {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.cfgStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    anchors.right: parent.right
    height: hub.cfgPagesArea.height - 12
    spacing: 16
    visible: rootWindow.cfgSub === "font"

    // ---- left: size + letter spacing (the font itself follows the GTK setting) ----
    Column {
        id: fontLeft
        width: 340
        spacing: 12

        Text {
            text: I18n.tr("FONT")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            font.bold: true
        }
        CfgToggleRow {
            rootWindow: self.rootWindow
            width: fontLeft.width
            label: "Follow the GTK font"
            checked: rootWindow.fontFollowGtk
            onToggled: { rootWindow.fontFollowGtk = !rootWindow.fontFollowGtk; rootWindow.saveSettings(); }
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: rootWindow.fontFollowGtk ? I18n.tr("The font follows your GTK font setting: ") + rootWindow.uiFont
                                           : I18n.tr("Own font (name of an installed font, then Enter). Using: ") + rootWindow.uiFont
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Rectangle {
            visible: !rootWindow.fontFollowGtk
            width: parent.width
            height: visible ? 36 : 0
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            border.width: 1
            border.color: fontIn.activeFocus ? rootWindow.themeAccent : "transparent"
            TextInput {
                id: fontIn
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                color: rootWindow.themeFg
                font.pixelSize: rootWindow.fsBody
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                selectByMouse: true
                clip: true
                Component.onCompleted: text = rootWindow.fontCustom
                onEditingFinished: { rootWindow.fontCustom = text.trim(); rootWindow.saveSettings(); }
            }
        }
        Text {
            visible: !rootWindow.fontFollowGtk
            width: parent.width
            height: visible ? implicitHeight : 0
            wrapMode: Text.WordWrap
            readonly property string found: rootWindow.screenLock.lockFontResolve(rootWindow.fontCustom)
            readonly property var near: rootWindow.screenLock.lockFontMatches(rootWindow.fontCustom)
            text: found !== "" ? (I18n.tr("Installed: ") + found)
                : (I18n.tr("Not installed - using the GTK font instead.") + (near.length > 0 ? "  " + I18n.tr("Did you mean: ") + near.join(", ") : ""))
            color: found !== "" ? rootWindow.themeMuted : rootWindow.themeAccent
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Repeater {
            model: rootWindow.fontModel
            delegate: hub.fxSliderComp
        }
    }

    // ---- right: preview ----
    Rectangle {
        width: 340
        height: parent.height
        radius: rootWindow.radiusM
        color: rootWindow.themeAltBg

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 8

            Text {
                width: parent.width
                text: rootWindow.uiFont
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                elide: Text.ElideRight
            }
            Text {
                text: "Aa Bb Cc Dd Ee Ff Gg Hh"
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 26
                font.bold: true
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: I18n.tr("Pack my box with five dozen liquor jugs.")
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 16
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: I18n.tr("The quick brown fox jumps over the lazy dog. 0123456789")
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: I18n.tr("Small text: notifications, clock and labels look like this.")
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: I18n.tr("Icons stay in a separate font (JetBrainsMono Nerd Font).")
                color: rootWindow.themeMuted
                opacity: 0.7
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall - 1
            }
        }

    }
}
