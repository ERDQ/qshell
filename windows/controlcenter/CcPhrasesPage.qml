import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcPhrasesPage    (was CcPhrasesPage.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    height: 270
    visible: rootWindow.ccPage === "phr"

    Column {
        anchors.fill: parent
        spacing: 10

        Item {
            width: parent.width
            height: 20
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Phrases") + (rootWindow.phrases.length > 0 ? "  " + rootWindow.phrases.length : "")
                color: rootWindow.themeAccent
                font.pixelSize: rootWindow.fsBody
                font.bold: true
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("One random phrase shows under Notifications each time you open the control center")
                color: rootWindow.themeMuted
                font.pixelSize: rootWindow.fsSmall
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            }
        }

        Row {
            width: parent.width
            height: 38
            spacing: 8

            Rectangle {
                width: parent.width - 8 - 84
                height: 38
                radius: rootWindow.radiusM
                color: rootWindow.themeAltBg
                border.width: phrInput.activeFocus ? 1 : 0
                border.color: rootWindow.themeAccent

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: phrInput.text === ""
                    text: I18n.tr("Type a word or sentence, press Enter")
                    color: rootWindow.themeMuted
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: phrInput.forceActiveFocus()
                }
                TextInput {
                    id: phrInput
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: rootWindow.themeFg
                    font.pixelSize: rootWindow.fsBody
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    maximumLength: 200
                    selectByMouse: true
                    clip: true

                    function submit() {
                        rootWindow.addPhrase(text);
                        text = "";
                    }
                    Keys.onReturnPressed: submit()
                    Keys.onEnterPressed: submit()
                    Keys.onEscapePressed: hub.ccContent.forceActiveFocus()
                }
            }
            Rectangle {
                width: 76
                height: 38
                radius: rootWindow.radiusM
                color: addMouse.containsMouse ? Qt.lighter(rootWindow.themeAccent, 1.15) : rootWindow.themeAccent
                opacity: phrInput.text.trim() !== "" ? 1.0 : 0.5
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: "Add"
                    color: rootWindow.themeOnAccent
                    font.pixelSize: rootWindow.fsBody
                    font.bold: true
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                }
                MouseArea {
                    id: addMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { phrInput.submit(); phrInput.forceActiveFocus(); }
                }
            }
        }

        Item {
            width: parent.width
            height: parent.height - 20 - 38 - 20
            Text {
                anchors.centerIn: parent
                visible: rootWindow.phrases.length === 0
                text: I18n.tr("No phrases yet")
                color: rootWindow.themeMuted
                font.pixelSize: rootWindow.fsBody
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            }
            ListView {
                anchors.fill: parent
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: rootWindow.phrases
                delegate: Rectangle {
                    width: self.width
                    height: 34
                    radius: rootWindow.radiusM
                    color: phrRowMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

                    MouseArea {
                        id: phrRowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 16
                        radius: 2
                        color: rootWindow.themeAccent
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 20
                        anchors.right: parent.right
                        anchors.rightMargin: 38
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData
                        color: rootWindow.themeFg
                        font.pixelSize: rootWindow.fsBody
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        elide: Text.ElideRight
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰅖"
                        color: phrDelMouse.containsMouse ? rootWindow.themeAccent : rootWindow.themeMuted
                        font.pixelSize: 14
                        font.family: rootWindow.iconFont
                        MouseArea {
                            id: phrDelMouse
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: rootWindow.removePhrase(index)
                        }
                    }
                }
            }
        }
    }
}
