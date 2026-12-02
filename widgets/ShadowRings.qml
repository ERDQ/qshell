import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications

// =========================================================================
//  COMPONENTS OF THIS FILE (inline components, declared below)
// =========================================================================
// ---------------------------------------------------------------------
// ShadowRings - soft drop shadow made of stacked rings around its parent (see shadowAlpha() in Core09).    (was ShadowRings.qml)
// Used behind the island, the notification cards and the Navidrome search panel, so every shadow looks the same.
// Put it as a child of the shape that casts the shadow with `z: -1` and `anchors.fill: parent`.
// Every ring starts 1 px BEHIND the edge of the shape (border.width = m + 1), so there is never a bright seam between shape and shadow.
// ---------------------------------------------------------------------
Item {
    id: self
    property var host: null
    property real cornerRadius: 0
    Repeater {
        model: (self.host && self.host.shadowEnabled && self.host.shadowLevel > 0) ? self.host.shadowRings : 0
        delegate: Rectangle {
            required property int index
            property real step: self.host.shadowSize / self.host.shadowRings
            property real m: (index + 1) * step
            anchors.fill: parent
            anchors.margins: -m
            radius: self.cornerRadius + m
            antialiasing: true
            color: "transparent"
            border.width: m + 1
            border.color: Qt.rgba(0, 0, 0, self.host.shadowAlpha(index))
        }
    }
}
