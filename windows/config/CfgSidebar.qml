import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgSidebar    (was CfgSidebar.qml)
// ---------------------------------------------------------------------
Rectangle {
    id: self
    required property var rootWindow
    required property var hub

    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: 210
    color: rootWindow.themeAltBg

    Item {
        id: cfgBrand
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 18
        anchors.topMargin: 20
        height: 44
        Rectangle {
            id: cfgBrandIcon
            width: 38
            height: 38
            radius: 12
            color: rootWindow.themeAccent
            anchors.verticalCenter: parent.verticalCenter
            Text {
                anchors.centerIn: parent
                text: rootWindow.glyph(0xF0493)
                color: rootWindow.themeOnAccent
                font.family: rootWindow.iconFont
                font.pixelSize: 20
            }
        }
        Column {
            anchors.left: cfgBrandIcon.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
            Text { text: I18n.tr("Config"); color: rootWindow.themeFg; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.bold: true; font.pixelSize: rootWindow.fsTitle + 2 }
            Text { text: I18n.tr("Shell settings"); color: rootWindow.themeMuted; font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing; font.pixelSize: rootWindow.fsSmall }
        }
    }

    // ---- search: type to filter the tabs (label + keywords), Enter opens the first match, Esc clears ----
    property string query: ""
    // rows of the list: group headings (only without a search) and the tabs
    readonly property var rows: {
        var out = [], tabs = rootWindow.cfgSubTabsShown, last = "";
        var words = query.toLowerCase().split(" ").filter(function(w) { return w !== ""; });
        for (var i = 0; i < tabs.length; i++) {
            var t = tabs[i];
            if (words.length > 0) {
                var hay = (String(t.label) + " " + String(t.aliases || "")).toLowerCase(), ok = true;
                for (var k = 0; k < words.length; k++) if (hay.indexOf(words[k]) < 0) { ok = false; break; }
                if (!ok) continue;
            } else if (t.group && t.group !== last) {
                out.push({ kind: "header", id: "", label: I18n.tr(t.group) });
                last = t.group;
            }
            out.push({ kind: "tab", id: t.id, label: t.label });
        }
        return out;
    }

    Rectangle {
        id: searchBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: cfgBrand.bottom
        anchors.topMargin: 16
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        height: 32
        radius: 10
        color: rootWindow.themeSurfaceHi
        border.width: searchInput.activeFocus ? 1 : 0
        border.color: rootWindow.themeAccent
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: rootWindow.glyph(0xF0349)
            color: rootWindow.themeMuted
            font.family: rootWindow.iconFont
            font.pixelSize: 14
        }
        TextInput {
            id: searchInput
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 34
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            color: rootWindow.themeFg
            selectionColor: rootWindow.themeAccent
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
            clip: true
            onTextChanged: self.query = text
            Keys.onEscapePressed: (event) => {
                if (text !== "") { text = ""; event.accepted = true; }
                else { focus = false; event.accepted = false; }
            }
            Keys.onReturnPressed: {
                for (var i = 0; i < self.rows.length; i++)
                    if (self.rows[i].kind === "tab") { rootWindow.cfgSub = self.rows[i].id; text = ""; focus = false; break; }
            }
            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: searchInput.text === "" && !searchInput.activeFocus
                text: I18n.tr("Search settings…")
                color: rootWindow.themeMuted
                font.family: rootWindow.uiFont
                font.pixelSize: rootWindow.fsBody
            }
        }
    }

    // the tab list scrolls with the mouse wheel when there are more tabs than the window is tall
    Flickable {
        id: navFlick
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: searchBox.bottom
        anchors.bottom: parent.bottom
        anchors.topMargin: 10
        anchors.bottomMargin: 12
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        contentWidth: width
        contentHeight: navCol.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
    Column {
        id: navCol
        width: navFlick.width
        spacing: 2
        Text {
            visible: self.rows.length === 0
            leftPadding: 8
            topPadding: 8
            text: I18n.tr("No setting found")
            color: rootWindow.themeMuted
            font.family: rootWindow.uiFont
            font.pixelSize: rootWindow.fsBody
        }
        Repeater {
            model: self.rows
            delegate: Rectangle {
                id: navItem
                required property var modelData
                readonly property bool isHeader: modelData.kind === "header"
                property bool active: !isHeader && rootWindow.cfgSub === modelData.id
                width: parent.width
                height: isHeader ? 30 : 36
                radius: 10
                color: isHeader ? "transparent" : (active ? rootWindow.themeSurfaceHi : (navMouse.containsMouse ? rootWindow.themeAltBg : "transparent"))
                Behavior on color { ColorAnimation { duration: rootWindow.ui(120) } }
                Rectangle {
                    visible: !navItem.isHeader
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: navItem.active ? 18 : 0
                    radius: 2
                    color: rootWindow.themeAccent
                    Behavior on height { NumberAnimation { duration: rootWindow.ui(120) } }
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: navItem.isHeader ? 8 : 20
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: navItem.isHeader ? 4 : 0
                    text: navItem.isHeader ? navItem.modelData.label : I18n.tr(navItem.modelData.label)
                    color: navItem.isHeader ? rootWindow.themeMuted : (navItem.active ? rootWindow.themeAccent : rootWindow.themeFg)
                    font.family: rootWindow.uiFont; font.letterSpacing: navItem.isHeader ? 1.5 : rootWindow.fontSpacing
                    font.pixelSize: navItem.isHeader ? rootWindow.fsSmall - 1 : rootWindow.fsBody
                    font.bold: navItem.active || navItem.isHeader
                }
                MouseArea {
                    id: navMouse
                    anchors.fill: parent
                    enabled: !navItem.isHeader
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.cfgSub = navItem.modelData.id; searchInput.focus = false; }
                }
            }
        }
    }
    }
}
