import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgAnimations    (was CfgAnimations.qml)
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
    visible: rootWindow.cfgSub === "anim"

    // ---- left: presets, Hyprland sync, preview ----
    Column {
        id: animLeft
        width: 340
        spacing: 10

        Text {
            text: I18n.tr("Presets")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Grid {
            columns: 3
            spacing: 8
            Repeater {
                model: rootWindow.animCards
                delegate: Rectangle {
                    id: presetCard
                    property bool on: rootWindow.animCardActive(index)
                    width: Math.floor((animLeft.width - 16) / 3)
                    height: 38
                    radius: rootWindow.radiusM
                    color: on ? rootWindow.themeAccent : (presetMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                    border.width: on ? 0 : 1
                    border.color: rootWindow.themeBorder
                    clip: true
                    Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }

                    // The preview only starts once the mouse has rested on the card for a moment, so quickly
                    // sweeping over the cards never queues up bouncy animations. Leaving always plays one short,
                    // fixed "back to normal" animation (never the preset's own bounce).
                    Timer {
                        id: hoverIntent
                        interval: 90
                        repeat: false
                        onTriggered: { dotOut.stop(); dotIn.restart(); }
                    }
                    NumberAnimation {
                        id: dotIn
                        target: previewDot
                        property: "scale"
                        to: 1.5
                        duration: Math.max(60, Math.min(600, modelData.morph))
                        easing.type: Easing.OutBack
                        easing.overshoot: Math.min(2.5, Math.max(0, modelData.over / 10))
                    }
                    NumberAnimation {
                        id: dotOut
                        target: previewDot
                        property: "scale"
                        to: 1.0
                        duration: 110
                        easing.type: Easing.OutCubic
                    }
                    Connections {
                        target: presetMouse
                        function onContainsMouseChanged() {
                            if (presetMouse.containsMouse) {
                                hoverIntent.restart();
                            } else {
                                hoverIntent.stop();
                                dotIn.stop();
                                dotOut.restart();
                            }
                        }
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        Rectangle {
                            id: previewDot
                            width: 12
                            height: 12
                            radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: presetCard.on ? rootWindow.themeOnAccent : rootWindow.themeAccent
                        }

                        Column {
                            spacing: 0
                            width: presetCard.width - 8 - 12 - 7 - 6
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: I18n.tr(modelData.name)
                                color: presetCard.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                font.pixelSize: rootWindow.fsSmall
                                font.bold: true
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: modelData.morph + "ms"
                                color: presetCard.on ? Qt.rgba(rootWindow.themeOnAccent.r, rootWindow.themeOnAccent.g, rootWindow.themeOnAccent.b, 0.72) : rootWindow.themeMuted
                                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                                font.pixelSize: 9
                            }
                        }
                    }

                    MouseArea {
                        id: presetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rootWindow.applyAnimPreset(index)
                    }
                }
            }
        }

        // ---- follow the workspace animation of hyprland.lua ----
        Rectangle {
            width: parent.width
            height: 44
            radius: rootWindow.radiusM
            property bool on: rootWindow.hyprAnimSync
            color: on ? rootWindow.themeAccent : (hyprSyncMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Column {
                anchors.centerIn: parent
                width: parent.width - 20
                spacing: 2
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: I18n.tr("Follow Hyprland workspace animation: ") + (parent.parent.on ? I18n.tr("On") : I18n.tr("Off"))
                    color: parent.parent.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                    font.bold: parent.parent.on
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: !rootWindow.hyprLoaded ? I18n.tr("workspaces animation not found in hyprland.lua")
                          : (rootWindow.hyprWsEnabled
                             ? (I18n.tr("speed") + " " + rootWindow.hyprWsSpeed + "  \u00B7  " + (rootWindow.hyprWsCurve !== "" ? rootWindow.hyprWsCurve : I18n.tr("default curve")) + (rootWindow.hyprWsStyle !== "" ? "  \u00B7  " + rootWindow.hyprWsStyle : ""))
                             : I18n.tr("animations are off in hyprland.lua"))
                    color: parent.parent.on ? Qt.rgba(rootWindow.themeOnAccent.r, rootWindow.themeOnAccent.g, rootWindow.themeOnAccent.b, 0.72) : rootWindow.themeMuted
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 9
                }
            }
            MouseArea {
                id: hyprSyncMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.setHyprAnimSync(!rootWindow.hyprAnimSync)
            }
        }

        Rectangle {
            width: parent.width
            height: 34
            radius: rootWindow.radiusM
            color: previewMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
            Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
            Text {
                anchors.centerIn: parent
                text: I18n.tr("Preview (closes and reopens the panel)")
                color: rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsSmall
            }
            MouseArea {
                id: previewMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.previewAnim()
            }
        }
    }

    // ---- right: detailed settings ----
    Column {
        id: animRight
        width: 340
        spacing: 6
        Repeater {
            model: rootWindow.animSliderModel
            delegate: Item {
                id: aRow
                width: animRight.width
                height: 38
                property int v: rootWindow.animGet(modelData.key)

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
                    text: rootWindow.animText(modelData.key)
                    color: rootWindow.themeAccent
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                    font.bold: true
                }
                Rectangle {
                    id: aTrack
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: 8
                    radius: 4
                    color: Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.18)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, (aRow.v - modelData.min) / (modelData.max - modelData.min)))
                        height: parent.height
                        radius: 4
                        color: rootWindow.themeAccent
                    }
                }
                MouseArea {
                    anchors.fill: aTrack
                    anchors.topMargin: -8
                    anchors.bottomMargin: -6
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    function setFromPos(mx) {
                        var f = Math.max(0, Math.min(1, mx / aTrack.width));
                        var raw = modelData.min + f * (modelData.max - modelData.min);
                        var snapped = Math.round(raw / modelData.step) * modelData.step;
                        rootWindow.animSet(modelData.key, Math.max(modelData.min, Math.min(modelData.max, snapped)));
                    }
                    onPressed: (mouse) => setFromPos(mouse.x)
                    onPositionChanged: (mouse) => { if (pressed) setFromPos(mouse.x); }
                }
            }
        }

        // lock screen animation speed (not part of the presets)
        Repeater {
            model: rootWindow.lockAnimModel
            delegate: hub.fxSliderComp
        }
    }
}
