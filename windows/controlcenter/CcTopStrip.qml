import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// =========================================================================
//  COMPONENTS OF THIS FILE (inline components, declared below)
// =========================================================================
// ---------------------------------------------------------------------
// CcTopStrip    (was CcTopStrip.qml)
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    required property var hub

    // the body moves from the bottom; the strip cancels that and comes from the top instead
    transform: Translate { y: hub.islandBar.fxY(hub.islandBar.pCc, 0, -0.55) - hub.islandBar.fxY(hub.islandBar.pCc, 1, 1) }
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: 28

    // smooth tab scrolling: wheel steps pile up on the running animation's target
    function scrollTo(x) {
        var maxX = Math.max(0, ccTabFlick.contentWidth - ccTabFlick.width);
        tabScrollAnim.stop();
        tabScrollAnim.to = Math.max(0, Math.min(maxX, x));
        tabScrollAnim.start();
    }
    function scrollBy(dx) {
        var base = tabScrollAnim.running ? tabScrollAnim.to : ccTabFlick.contentX;
        scrollTo(base + dx);
    }
    NumberAnimation {
        id: tabScrollAnim
        target: ccTabFlick
        property: "contentX"
        duration: rootWindow.ui(240)
        easing.type: Easing.OutCubic
    }

    // scrollable (wheel / drag) in case the tabs ever get wider than the panel
    Flickable {
        id: ccTabFlick
        anchors.fill: parent
        contentWidth: ccTabRow.width + 4
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        onMovementStarted: tabScrollAnim.stop()
    Row {
        id: ccTabRow
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Repeater {
            model: rootWindow.ccTabsShown
            delegate: Rectangle {
                property bool active: rootWindow.ccTab === modelData.id
                // keyboard focus (arrow keys / Tab): a ring, so you can see which tab is selected even when it is also the open one
                property bool kbFocus: rootWindow.ccFocusItem === tabMouse
                height: 28
                width: tabLabel.implicitWidth + 16
                radius: 10
                color: active ? rootWindow.themeAccent : ((kbFocus || tabMouse.containsMouse) ? rootWindow.themeSurfaceHi : "transparent")
                border.width: kbFocus ? 2 : 0
                border.color: active ? rootWindow.themeOnAccent : rootWindow.themeAccent
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Text {
                    id: tabLabel
                    anchors.centerIn: parent
                    text: I18n.tr(modelData.label)
                    color: parent.active ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: 12
                    font.bold: parent.active
                }
                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    property bool kbTab: true                 // for keyboard navigation (windows/controlcenter/CcKeyboard.qml)
                    property string kbTabId: modelData.id
                    onClicked: {
                        rootWindow.ccTab = modelData.id; rootWindow.notifDetail = null; rootWindow.notifDetailFromToast = false;
                        var l = parent.x, r = parent.x + parent.width;
                        if (l < ccTabFlick.contentX) self.scrollTo(l - 8);
                        else if (r > ccTabFlick.contentX + ccTabFlick.width) self.scrollTo(r - ccTabFlick.width + 8);
                    }
                }
            }
        }
    }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => {
            var d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
            self.scrollBy(-d * 0.8);
            wheel.accepted = true;
        }
    }
}
