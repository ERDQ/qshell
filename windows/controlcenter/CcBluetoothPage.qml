import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcBluetoothPage    (was CcBluetoothPage.qml)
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
    visible: rootWindow.ccPage === "bt"

    Item {
        id: btHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 26

        Text {
            id: btTitle
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("BLUETOOTH")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            font.letterSpacing: (2) + rootWindow.fontSpacing
        }
        Text {
            anchors.left: btTitle.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: rootWindow.kbBatShown ? kbBatChip.left : btPair.left   // aula-or: anchors.right: btPair.left
            anchors.rightMargin: 8
            elide: Text.ElideRight
            text: I18n.tr("Paired devices  ·  click to connect / disconnect")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Rectangle {
            id: btPower
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 54
            height: 22
            radius: 11
            color: rootWindow.btOn ? rootWindow.themeAccent : rootWindow.themeAltBg
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: rootWindow.btOn ? I18n.tr("On") : I18n.tr("Off")
                color: rootWindow.btOn ? rootWindow.themeOnAccent : rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
                font.bold: true
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.toggleBluetooth()
            }
        }
        Rectangle {
            id: btPair
            anchors.right: btPower.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 84
            height: 22
            radius: 11
            color: btPairMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: I18n.tr("Pair new")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
            }
            MouseArea {
                id: btPairMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.tileAlt("bt")      // opens blueman-manager
            }
        }
        // >>> aula
        // Aula F75 Max battery (from aula-rgb --battery)
        Rectangle {
            id: kbBatChip
            visible: rootWindow.kbBatShown
            anchors.right: btPair.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: kbBatText.implicitWidth + 20
            height: 22
            radius: 11
            color: rootWindow.themeAltBg
            Text {
                id: kbBatText
                anchors.centerIn: parent
                text: "KB " + rootWindow.kbBattery + "%"
                color: rootWindow.kbBattery <= 20 ? "#F38BA8" : rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
                font.bold: true
            }
        }
        // <<< aula
    }

    Text {
        anchors.centerIn: btGrid
        visible: rootWindow.bluetooth.devices.length === 0
        horizontalAlignment: Text.AlignHCenter
        text: !rootWindow.bluetooth.listLoaded ? I18n.tr("Loading…") : (rootWindow.btOn ? I18n.tr("No paired devices") : I18n.tr("Bluetooth is off"))
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
    }

    GridView {
        id: btGrid
        anchors.top: btHeader.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / 2)
        cellHeight: 56
        model: rootWindow.bluetooth.devices

        delegate: Item {
            id: btCell
            width: btGrid.cellWidth
            height: btGrid.cellHeight
            property bool on: modelData.connected
            property bool busy: rootWindow.bluetooth.busyMac === modelData.mac

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: rootWindow.radiusM
                opacity: rootWindow.btOn ? 1.0 : 0.5
                color: btCell.on ? rootWindow.themeAccent : (btMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

                Text {
                    id: btIco
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: rootWindow.bluetooth.iconFor(modelData.icon)
                    color: btCell.on ? rootWindow.themeOnAccent : rootWindow.themeAccent
                    font.family: rootWindow.iconFont
                    font.pixelSize: 22
                }
                Column {
                    anchors.left: btIco.right
                    anchors.leftMargin: 12
                    anchors.right: btAct.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        width: parent.width
                        text: modelData.name
                        elide: Text.ElideRight
                        color: btCell.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsBody
                        font.bold: true
                    }
                    Text {
                        width: parent.width
                        text: btCell.busy ? (btCell.on ? I18n.tr("Disconnecting…") : I18n.tr("Connecting…"))
                                          : (btCell.on ? I18n.tr("Connected") + (modelData.battery >= 0 ? "  ·  " + modelData.battery + "%" : "") : I18n.tr("Paired"))
                        elide: Text.ElideRight
                        color: btCell.on ? rootWindow.themeOnAccent : rootWindow.themeMuted
                        opacity: btCell.on ? 0.75 : 1.0
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                    }
                }
                Text {
                    id: btAct
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: btCell.busy ? "…" : (btCell.on ? I18n.tr("Disconnect") : I18n.tr("Connect"))
                    color: btCell.on ? rootWindow.themeOnAccent : rootWindow.themeAccent
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                    font.bold: true
                }
                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rootWindow.bluetooth.toggle(modelData)
                }
            }
        }
    }
}
