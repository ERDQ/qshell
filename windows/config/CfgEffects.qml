import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgEffects    (was CfgEffects.qml)
// ---------------------------------------------------------------------
Row {
    id: self
    required property var rootWindow
    required property var hub

    Component.onCompleted: { hub.fxSliderComp = fxSliderComp; }
    anchors.top: hub.cfgStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    anchors.right: parent.right
    height: hub.cfgPagesArea.height - 12
    spacing: 16
    visible: rootWindow.cfgSub === "fx"

    // shared slider row (same look as the Animation tab)
    Component {
        id: fxSliderComp
        Item {
            id: fRow
            width: 340
            height: 38
            opacity: rootWindow.fxActive(modelData.key) ? 1.0 : 0.45
            Behavior on opacity { NumberAnimation { duration: rootWindow.ui(150) } }
            property real v: rootWindow.fxGet(modelData.key)

            Text {
                anchors.left: parent.left
                anchors.top: parent.top
                text: I18n.tr(modelData.label)
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
            Text {
                anchors.right: parent.right
                anchors.top: parent.top
                text: rootWindow.fxText(modelData.key)
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
                font.bold: true
            }
            Rectangle {
                id: fTrack
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                height: 8
                radius: 4
                color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.18)
                Rectangle {
                    width: parent.width * (fRow.v - modelData.min) / (modelData.max - modelData.min)
                    height: parent.height
                    radius: 4
                    color: rootWindow.themeAccent
                }
            }
            MouseArea {
                anchors.fill: fTrack
                anchors.topMargin: -8
                anchors.bottomMargin: -6
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function setFromPos(mx) {
                    var f = Math.max(0, Math.min(1, mx / fTrack.width));
                    var raw = modelData.min + f * (modelData.max - modelData.min);
                    var snapped = Math.round(raw / modelData.step) * modelData.step;
                    rootWindow.fxSet(modelData.key, Math.max(modelData.min, Math.min(modelData.max, snapped)));
                }
                onPressed: (mouse) => setFromPos(mouse.x)
                onPositionChanged: (mouse) => { if (pressed) setFromPos(mouse.x); }
            }
        }
    }

    // ---- left: blur ----
    Column {
        width: 340
        spacing: 8

        Item {
            width: 340
            height: 26
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("BLUR")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont
                font.pixelSize: rootWindow.fsBody
                font.bold: true
                font.letterSpacing: (2) + rootWindow.fontSpacing
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 54
                height: 22
                radius: 11
                color: rootWindow.blurEnabled ? rootWindow.themeAccent : rootWindow.themeAltBg
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: rootWindow.blurEnabled ? I18n.tr("On") : I18n.tr("Off")
                    color: rootWindow.blurEnabled ? rootWindow.themeOnAccent : rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 11
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.blurEnabled = !rootWindow.blurEnabled; rootWindow.saveSettings(); }
                }
            }
        }

        Repeater {
            model: rootWindow.fxBlurModel
            delegate: fxSliderComp
        }

        Text {
            width: 340
            wrapMode: Text.Wrap
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
            text: I18n.tr("Lower opacity lets more of the blurred background show through. Blur must be turned on for this to have an effect.")
        }
    }

    // ---- right: shadow ----
    Column {
        width: 340
        spacing: 8

        Item {
            width: 340
            height: 26
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("SHADOW")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont
                font.pixelSize: rootWindow.fsBody
                font.bold: true
                font.letterSpacing: (2) + rootWindow.fontSpacing
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 54
                height: 22
                radius: 11
                color: rootWindow.shadowEnabled ? rootWindow.themeAccent : rootWindow.themeAltBg
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    anchors.centerIn: parent
                    text: rootWindow.shadowEnabled ? I18n.tr("On") : I18n.tr("Off")
                    color: rootWindow.shadowEnabled ? rootWindow.themeOnAccent : rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 11
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.shadowEnabled = !rootWindow.shadowEnabled; rootWindow.saveSettings(); }
                }
            }
        }

        Repeater {
            model: rootWindow.fxShadowModel
            delegate: fxSliderComp
        }

        // live preview
        Rectangle {
            width: 340
            height: 104
            radius: rootWindow.radiusM
            color: rootWindow.themeAltBg
            Item {
                id: fxPreview
                anchors.centerIn: parent
                width: 150
                height: 34
                Repeater {
                    model: (rootWindow.shadowEnabled && rootWindow.shadowLevel > 0) ? rootWindow.shadowRings : 0
                    delegate: Rectangle {
                        required property int index
                        property real step: rootWindow.shadowSize / rootWindow.shadowRings
                        property real m: (index + 1) * step
                        anchors.fill: parent
                        anchors.margins: -m
                        radius: 17 + m
                        antialiasing: true
                        color: "transparent"
                        border.width: m + 1          // starts 1 px behind the edge (same as widgets/ShadowRings.qml)
                        border.color: Qt.rgba(0, 0, 0, rootWindow.shadowAlpha(index))
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 17
                    color: rootWindow.themeBg
                    Text {
                        anchors.centerIn: parent
                        text: I18n.tr("Preview")
                        color: rootWindow.themeFg
                        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                        font.pixelSize: rootWindow.fsSmall
                    }
                }
            }
        }
    }
}
