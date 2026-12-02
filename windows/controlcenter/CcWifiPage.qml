import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcWifiPage    (was CcWifiPage.qml)
// Click a network: connected = disconnect, saved or open = connect, secured and new = password field. Right click on a saved network = forget it.
// Backend: Core.qml > Core14SmallHelpers (nmcli). Needs NetworkManager.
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
    visible: rootWindow.ccPage === "wifi"

    // refresh the list while the tab is open (the scan itself runs when the tab opens and on the Rescan button)
    Timer {
        interval: 8000
        repeat: true
        running: self.visible && rootWindow.ccVisible
        onTriggered: rootWindow.wifi.refresh(false)
    }

    Item {
        id: wfHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 26

        Text {
            id: wfTitle
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "WI-FI"
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            font.letterSpacing: (2) + rootWindow.fontSpacing
        }
        Text {
            anchors.left: wfTitle.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: wfScan.left
            anchors.rightMargin: 8
            elide: Text.ElideRight
            text: rootWindow.wifi.error !== "" ? rootWindow.wifi.error : I18n.tr("Click to connect / disconnect  ·  right click: forget")
            color: rootWindow.wifi.error !== "" ? "#F38BA8" : rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Rectangle {
            id: wfPower
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 54
            height: 22
            radius: 11
            color: rootWindow.wifiOn ? rootWindow.themeAccent : rootWindow.themeAltBg
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: rootWindow.wifiOn ? I18n.tr("On") : I18n.tr("Off")
                color: rootWindow.wifiOn ? rootWindow.themeOnAccent : rootWindow.themeMuted
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
                font.bold: true
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { rootWindow.toggleWifi(); wfRefreshLater.restart(); }
            }
        }
        Rectangle {
            id: wfScan
            anchors.right: wfPower.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 84
            height: 22
            radius: 11
            color: wfScanMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: rootWindow.wifi.scanning ? I18n.tr("Scanning…") : I18n.tr("Rescan")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
            }
            MouseArea {
                id: wfScanMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.wifi.refresh(true)
            }
        }
        Timer { id: wfRefreshLater; interval: 2500; repeat: false; onTriggered: rootWindow.wifi.refresh(true) }
    }

    Text {
        anchors.centerIn: wfList
        visible: rootWindow.wifi.nets.length === 0
        horizontalAlignment: Text.AlignHCenter
        text: !rootWindow.hasWifi ? I18n.tr("No Wi-Fi adapter found")
            : !rootWindow.wifiOn ? I18n.tr("Wi-Fi is off")
            : !rootWindow.wifi.listLoaded ? I18n.tr("Loading…") : I18n.tr("No networks found")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsBody
    }

    ListView {
        id: wfList
        anchors.top: wfHeader.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: wfPass.visible ? wfPass.top : parent.bottom
        anchors.bottomMargin: wfPass.visible ? 8 : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: 4
        model: rootWindow.wifi.nets

        delegate: Rectangle {
            id: row
            required property var modelData
            property bool on: modelData.active
            property bool busy: rootWindow.wifi.busySsid === modelData.ssid
            width: wfList.width
            height: 42
            radius: rootWindow.radiusM
            opacity: rootWindow.wifiOn ? 1.0 : 0.5
            color: on ? rootWindow.themeAccent : (rowMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

            Text {
                id: sigIco
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: rootWindow.glyph(row.modelData.signal >= 75 ? 0xF0928 : (row.modelData.signal >= 50 ? 0xF0925 : (row.modelData.signal >= 25 ? 0xF0922 : 0xF091F)))
                color: row.on ? rootWindow.themeOnAccent : rootWindow.themeAccent
                font.family: rootWindow.iconFont
                font.pixelSize: 20
            }
            Column {
                anchors.left: sigIco.right
                anchors.leftMargin: 12
                anchors.right: act.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Text {
                    width: parent.width
                    text: row.modelData.ssid
                    elide: Text.ElideRight
                    color: row.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsBody
                    font.bold: true
                }
                Text {
                    width: parent.width
                    text: row.busy ? (row.on ? I18n.tr("Disconnecting…") : I18n.tr("Connecting…"))
                        : (row.on ? I18n.tr("Connected") : (row.modelData.saved ? I18n.tr("Saved") : (row.modelData.secure ? I18n.tr("Secured") : I18n.tr("Open"))))
                          + "  ·  " + row.modelData.signal + "%"
                    elide: Text.ElideRight
                    color: row.on ? rootWindow.themeOnAccent : rootWindow.themeMuted
                    opacity: row.on ? 0.75 : 1.0
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                }
            }
            Text {
                id: act
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: row.busy ? "…" : (row.on ? I18n.tr("Disconnect") : I18n.tr("Connect"))
                color: row.on ? rootWindow.themeOnAccent : rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                font.bold: true
            }
            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) rootWindow.wifi.forget(row.modelData);
                    else rootWindow.wifi.click(row.modelData);
                }
            }
        }
    }

    // password prompt for a secured network that has no saved profile yet
    Rectangle {
        id: wfPass
        visible: rootWindow.wifi.passFor !== ""
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 38
        radius: rootWindow.radiusM
        color: rootWindow.themeAltBg
        border.width: 1
        border.color: wfInput.activeFocus ? rootWindow.themeAccent : "transparent"
        onVisibleChanged: { if (visible) { wfInput.text = ""; wfInput.forceActiveFocus(); } }

        Text {
            id: wfPassLabel
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: rootWindow.wifi.passFor + ":"
            color: rootWindow.themeMuted
            elide: Text.ElideRight
            width: Math.min(implicitWidth, 150)
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        TextInput {
            id: wfInput
            anchors.left: wfPassLabel.right
            anchors.leftMargin: 8
            anchors.right: wfGo.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            echoMode: TextInput.Password
            color: rootWindow.themeFg
            selectByMouse: true
            clip: true
            font.pixelSize: rootWindow.fsBody
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            onAccepted: { rootWindow.wifi.connectWithPassword(rootWindow.wifi.passFor, text); text = ""; }
            Keys.onEscapePressed: { text = ""; rootWindow.wifi.passFor = ""; }
            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: wfInput.text === ""
                text: I18n.tr("Password, then Enter")
                color: rootWindow.themeMuted
                font.pixelSize: rootWindow.fsBody
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            }
        }
        Rectangle {
            id: wfGo
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 74
            height: 24
            radius: 12
            color: rootWindow.themeAccent
            Text {
                anchors.centerIn: parent
                text: I18n.tr("Connect")
                color: rootWindow.themeOnAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
                font.bold: true
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { rootWindow.wifi.connectWithPassword(rootWindow.wifi.passFor, wfInput.text); wfInput.text = ""; }
            }
        }
    }
}
