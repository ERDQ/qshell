import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CcNotifDetail    (was CcNotifDetail.qml)
// ---------------------------------------------------------------------
Rectangle {
    id: self
    required property var rootWindow
    required property var hub

    anchors.top: hub.ccStrip.bottom
    anchors.topMargin: 12
    anchors.left: parent.left
    anchors.right: parent.right
    height: 270
    radius: rootWindow.radiusM
    color: Qt.tint(rootWindow.themeBg, Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.10))
    visible: rootWindow.notifDetail !== null
    z: 20
    property var d: rootWindow.notifDetail || ({ id: -1, app: "", time: "", summary: "", full: "", crit: false })

    MouseArea { anchors.fill: parent }

    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.top: parent.top
        anchors.topMargin: 16
        width: 3
        height: 34
        radius: 2
        color: self.d.crit ? "#F38BA8" : rootWindow.themeAccent
    }
    Text {
        id: detailMeta
        anchors.left: parent.left
        anchors.leftMargin: 28
        anchors.top: parent.top
        anchors.topMargin: 14
        text: self.d.app + "   " + self.d.time
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    Text {
        id: detailTitle
        anchors.left: parent.left
        anchors.leftMargin: 28
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.top: detailMeta.bottom
        anchors.topMargin: 4
        text: self.d.summary
        color: rootWindow.themeAccent
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsTitle
        font.bold: true
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    Flickable {
        id: detailFlick
        anchors.top: detailTitle.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.leftMargin: 28
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.bottom: detailBtns.top
        anchors.bottomMargin: 10
        clip: true
        contentHeight: detailBody.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Text {
            id: detailBody
            width: detailFlick.width
            text: self.d.full !== "" ? self.d.full : I18n.tr("(no message)")
            color: rootWindow.themeFg
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsBody
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
    Row {
        id: detailBtns
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        spacing: 8
        Repeater {
            model: [{ id: "del", label: "Delete" }, { id: "close", label: "Close" }]
            delegate: Rectangle {
                width: 96
                height: 34
                radius: rootWindow.radiusM
                color: modelData.id === "close" ? (dbMouse.containsMouse ? Qt.lighter(rootWindow.themeAccent, 1.1) : rootWindow.themeAccent) : (dbMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: I18n.tr(modelData.label)
                    color: modelData.id === "close" ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall + 1
                    font.bold: modelData.id === "close"
                }
                MouseArea {
                    id: dbMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData.id === "del") rootWindow.notifications.remove(self.d.id);
                        rootWindow.closeNotifDetail();
                    }
                }
            }
        }
    }
}
