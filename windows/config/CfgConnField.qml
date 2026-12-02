import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgConnField - one text field of Config > Connections (optKey = the name given to rootWindow.connValue / setConnectionOption).    (was CfgConnField.qml)
// ---------------------------------------------------------------------
Column {
    id: self
    required property var rootWindow
    property string label: ""
    property string placeholder: ""
    property string optKey: ""
    property bool secret: false          // password field: shows dots

    width: 400
    spacing: 6

    Text {
        text: I18n.tr(self.label)
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    Rectangle {
        width: parent.width
        height: 36
        radius: rootWindow.radiusM
        color: rootWindow.themeAltBg
        border.width: 1
        border.color: inp.activeFocus ? rootWindow.themeAccent : "transparent"
        TextInput {
            id: inp
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            verticalAlignment: TextInput.AlignVCenter
            color: rootWindow.themeFg
            font.pixelSize: rootWindow.fsBody
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            echoMode: self.secret ? TextInput.Password : TextInput.Normal
            selectByMouse: true
            clip: true
            Component.onCompleted: text = rootWindow.connValue(self.optKey)
            onEditingFinished: rootWindow.setConnectionOption(self.optKey, text)   // Enter or leaving the field
            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                text: self.placeholder
                color: rootWindow.themeMuted
                font.pixelSize: rootWindow.fsBody
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                visible: inp.text === ""
            }
        }
    }
}
