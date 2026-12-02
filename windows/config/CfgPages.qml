import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgPages    (was CfgPages.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    Component.onCompleted: { hub.cfgStrip = cfgStrip; }
    anchors.left: hub.cfgSide.right
    anchors.leftMargin: 28
    anchors.right: parent.right
    anchors.rightMargin: 28
    anchors.top: hub.cfgHead.bottom
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 24
    clip: true

    // the pages hang below this zero-height anchor; moving it (anchors.topMargin) scrolls the whole page
    Item { id: cfgStrip; anchors.top: parent.top; anchors.topMargin: -self.scrollOff; anchors.left: parent.left; anchors.right: parent.right; height: 0 }

    // ---- mouse wheel for every page ----
    // Only three pages (Themes, Colors, Extras right) have a Flickable of their own. The others are plain columns / rows that can be taller than the window,
    // so the wheel did nothing there. This scrolls the visible page instead; a page with its own Flickable still gets the wheel first.
    property real scrollOff: 0
    function pageBottom() {                       // lowest edge of what the visible page draws (unscrolled)
        var b = 0;
        for (var i = 0; i < self.children.length; i++) {
            var c = self.children[i];
            if (c === cfgStrip || c.visible !== true || c.childrenRect === undefined) continue;
            b = Math.max(b, c.y + self.scrollOff + Math.max(c.height, c.childrenRect.y + c.childrenRect.height));
        }
        return b;
    }
    function scrollBy(dy) {
        var max = Math.max(0, pageBottom() - self.height + 12);
        scrollOff = Math.max(0, Math.min(max, scrollOff + dy));
    }
    Connections { target: rootWindow; function onCfgSubChanged() { self.scrollOff = 0; } }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => self.scrollBy(-event.angleDelta.y / 2)
    }

// >>> aula
Item {
    id: ccKbModesTab
    anchors.top: cfgStrip.bottom
    anchors.topMargin: 10
    anchors.left: parent.left
    anchors.right: parent.right
    height: self.height - 12
    visible: rootWindow.cfgSub === "kbmodes"

    Item {
        id: kbmHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 26

        Text {
            id: kbmTitle
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.tr("LIGHTING MODE")
            color: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            font.bold: true
            font.letterSpacing: (2) + rootWindow.fontSpacing
        }
        Text {
            anchors.left: kbmTitle.right
            anchors.leftMargin: 12
            anchors.right: kbmBat.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: (rootWindow.kbModeName(rootWindow.kbMode) !== "" ? I18n.tr("Current: ") + rootWindow.kbModeName(rootWindow.kbMode)
                  : (rootWindow.kbMode >= 0 ? I18n.tr("Current mode ignores colors, pick another one") : I18n.tr("Pick an effect")))
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
            font.pixelSize: rootWindow.fsSmall
        }
        Rectangle {
            id: kbmBat
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: kbmBatText.implicitWidth + 20
            height: 22
            radius: 11
            color: rootWindow.themeAltBg
            Text {
                id: kbmBatText
                anchors.centerIn: parent
                text: I18n.tr("Battery  ") + (rootWindow.kbBattery >= 0 ? rootWindow.kbBattery + "%" : "\u2013")
                color: (rootWindow.kbBattery >= 0 && rootWindow.kbBattery <= 20) ? "#F38BA8" : rootWindow.themeAccent
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    Grid {
        anchors.top: kbmHeader.bottom
        anchors.topMargin: 8
        columns: 4
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: rootWindow.kbModeList
            delegate: Rectangle {
                id: kbmCard
                width: 168
                height: 40
                radius: rootWindow.radiusM
                property bool sel: rootWindow.kbMode === modelData.id
                color: sel ? rootWindow.themeAccent : (kbmMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                Behavior on color { ColorAnimation { duration: rootWindow.ui(150) } }
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.name
                    color: kbmCard.sel ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsBody
                    font.bold: kbmCard.sel
                }
                MouseArea {
                    id: kbmMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rootWindow.setKbMode(modelData.id)
                }
            }
        }
    }
}

// =================== KEYBOARD TAB: COLORS ===================
CfgKbColors {
    id: ccKbColorsTab
    rootWindow: self.rootWindow
    hub: self.hub
}
// <<< aula

CfgEffects {
    id: ccFxTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgColors {
    id: ccColorsTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgAuto {
    id: ccAutoTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgThemes {
    id: ccThemesTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgAnimations {
    id: ccAnimTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgFont {
    id: ccFontTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgWallpaper {
    id: ccWpTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgIsland {
    id: ccIslandTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgConnections {
    id: ccConnTab
    rootWindow: self.rootWindow
    hub: self.hub
}

CfgExtras {
    id: ccExtrasTab
    rootWindow: self.rootWindow
    hub: self.hub
}

Column {
    anchors.top: cfgStrip.bottom
    anchors.topMargin: 14
    anchors.left: parent.left
    anchors.right: parent.right
    spacing: 8
    visible: rootWindow.cfgSub === "widgets"

    Text {
        text: I18n.tr("DESKTOP WIDGETS")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont
        font.pixelSize: rootWindow.fsSmall
        font.letterSpacing: (3) + rootWindow.fontSpacing
    }
    Repeater {
        model: [
            { id: "day",   label: "Day name" },
            { id: "clock", label: "Clock" },
            { id: "cava",  label: "Audio visualizer" },
            { id: "music", label: "Navidrome player" },
            { id: "cpu",   label: "CPU" },
            { id: "ram",   label: "RAM" },
            { id: "gpu",   label: "GPU" },
            { id: "fetch", label: "fetch logo" }
        ]
        delegate: Rectangle {
            id: wRow
            required property var modelData
            readonly property bool shown: !rootWindow.widgetHidden(modelData.id)
            width: 340
            height: 34
            radius: rootWindow.radiusM
            color: wMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr(wRow.modelData.label)
                color: rootWindow.themeFg
                font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                font.pixelSize: rootWindow.fsBody
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 18
                radius: 9
                color: wRow.shown ? rootWindow.themeAccent : Qt.rgba(rootWindow.themeAccent.r, rootWindow.themeAccent.g, rootWindow.themeAccent.b, 0.2)
                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    y: 2
                    x: wRow.shown ? 20 : 2
                    color: wRow.shown ? rootWindow.themeOnAccent : rootWindow.themeFg
                    Behavior on x { NumberAnimation { duration: rootWindow.ui(120) } }
                }
            }
            MouseArea {
                id: wMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: rootWindow.setWidgetHidden(wRow.modelData.id, wRow.shown)
            }
        }
    }
}

CfgGeneral {
    id: ccGeneralTab
    rootWindow: self.rootWindow
    hub: self.hub
}
}
