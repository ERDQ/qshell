import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// SongDownloadTab    (was SongDownloadTab.qml)
// "Song Download" tab of the control center. All state lives in modules/SongDownload.qml (dl).
// ---------------------------------------------------------------------
Item {
    id: tab
    property var host
    property var dl
    signal releaseFocus()

    height: 270

    readonly property bool running: dl.status === "running"
    readonly property color okColor: "#A6E3A1"
    readonly property color errColor: "#F38BA8"

    onVisibleChanged: if (visible) dl.refresh()

    // ---------------- left: target folder ----------------
    Column {
        id: leftCol
        anchors.left: parent.left
        anchors.top: parent.top
        width: 230
        spacing: 8

        Text {
            text: I18n.tr("Target folder")
            color: host.themeAccent
            font.family: host.uiFont
            font.pixelSize: host.fsBody
            font.bold: true
        }

        Rectangle {
            width: parent.width
            height: 176
            radius: host.radiusM
            color: host.themeAltBg
            clip: true

            ListView {
                id: folderList
                anchors.fill: parent
                anchors.margins: 4
                spacing: 2
                clip: true
                model: [""].concat(tab.dl.folders)
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool picked: tab.dl.folder === modelData
                    width: folderList.width
                    height: 28
                    radius: 8
                    color: picked ? host.themeSurfaceHi : (rowMouse.containsMouse ? host.themeAltBg : "transparent")
                    border.width: 1
                    border.color: picked ? host.themeAccent : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData === "" ? I18n.tr("Main folder") : modelData
                        elide: Text.ElideRight
                        color: parent.picked ? host.themeAccent : host.themeFg
                        font.family: host.uiFont
                        font.pixelSize: host.fsBody
                        font.bold: parent.picked
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tab.dl.folder = modelData
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 32
            radius: host.radiusM
            color: host.themeAltBg
            border.width: 1
            border.color: newFolderInput.activeFocus ? host.themeAccent : "transparent"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: newFolderInput.forceActiveFocus()
            }
            TextInput {
                id: newFolderInput
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                color: host.themeFg
                font.pixelSize: host.fsBody
                font.family: host.uiFont
                selectByMouse: true
                clip: true
                Keys.onReturnPressed: { tab.dl.createFolder(text); text = ""; tab.releaseFocus(); }
                Keys.onEscapePressed: { text = ""; tab.releaseFocus(); }
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.tr("new folder + Enter")
                    color: host.themeMuted
                    font.pixelSize: host.fsBody
                    font.family: host.uiFont
                    visible: newFolderInput.text === ""
                }
            }
        }
    }

    // ---------------- right: link, button, log ----------------
    Item {
        anchors.left: leftCol.right
        anchors.leftMargin: 16
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        Item {
            id: headRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 16
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Download with cover")
                color: host.themeAccent
                font.family: host.uiFont
                font.pixelSize: host.fsBody
                font.bold: true
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: tab.dl.status === "running" ? "downloading..." : (tab.dl.status === "done" ? "done" : (tab.dl.status === "error" ? "failed" : ""))
                color: tab.dl.status === "error" ? tab.errColor : (tab.dl.status === "done" ? tab.okColor : host.themeMuted)
                font.family: host.uiFont
                font.pixelSize: host.fsSmall
            }
        }

        Rectangle {
            id: urlBox
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: headRow.bottom
            anchors.topMargin: 8
            height: 32
            radius: host.radiusM
            color: host.themeAltBg
            border.width: 1
            border.color: urlInput.activeFocus ? host.themeAccent : "transparent"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: urlInput.forceActiveFocus()
            }
            TextInput {
                id: urlInput
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                color: host.themeFg
                font.pixelSize: host.fsBody
                font.family: host.uiFont
                selectByMouse: true
                clip: true
                Keys.onReturnPressed: { tab.dl.start(text); tab.releaseFocus(); }
                Keys.onEscapePressed: tab.releaseFocus()
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.tr("YouTube video or playlist link (Ctrl+V)")
                    color: host.themeMuted
                    font.pixelSize: host.fsBody
                    font.family: host.uiFont
                    visible: urlInput.text === ""
                }
            }
        }

        Rectangle {
            id: dlButton
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: urlBox.bottom
            anchors.topMargin: 8
            height: 32
            radius: host.radiusM
            opacity: tab.running ? 0.5 : 1
            color: dlMouse.containsMouse && !tab.running ? Qt.lighter(host.themeAccent, 1.15) : host.themeAccent
            Behavior on color { ColorAnimation { duration: host.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: tab.running ? I18n.tr("Downloading...") : I18n.tr("Download") + "  \u2192  " + (tab.dl.folder === "" ? I18n.tr("Main folder") : tab.dl.folder)
                color: host.themeOnAccent
                font.family: host.uiFont
                font.pixelSize: host.fsBody
                font.bold: true
                elide: Text.ElideRight
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
            }
            MouseArea {
                id: dlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { tab.dl.start(urlInput.text); tab.releaseFocus(); }
            }
        }

        Text {
            id: warnLine
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: dlButton.bottom
            anchors.topMargin: 6
            visible: text !== ""
            height: visible ? implicitHeight : 0
            text: tab.dl.error !== "" ? tab.dl.error : tab.dl.warning
            color: tab.errColor
            elide: Text.ElideRight
            font.family: host.uiFont
            font.pixelSize: host.fsSmall
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: warnLine.bottom
            anchors.topMargin: 6
            anchors.bottom: parent.bottom
            radius: host.radiusM
            color: host.themeAltBg
            clip: true

            Flickable {
                id: logFlick
                anchors.fill: parent
                anchors.margins: 8
                contentWidth: width
                contentHeight: logText.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    id: logText
                    width: logFlick.width
                    wrapMode: Text.WrapAnywhere
                    text: tab.dl.log !== "" ? tab.dl.log : I18n.tr("Pick a folder, paste a link, press Enter.")
                    color: tab.dl.log !== "" ? host.themeFg : host.themeMuted
                    font.family: host.uiFont
                    font.pixelSize: host.fsSmall
                }
            }

            Connections {
                target: tab.dl
                function onLogChanged() {
                    Qt.callLater(function() {
                        logFlick.contentY = Math.max(0, logFlick.contentHeight - logFlick.height);
                    });
                }
            }
        }
    }
}
