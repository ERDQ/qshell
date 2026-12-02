import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications

// ---------------------------------------------------------------------
// RollingClock - the clock text with the same digit animation as the clock in the island pill (IslandWindow.qml > IslandClock):    (was RollingClock.qml)
// when a digit changes, the old one rolls up and out while the new one comes in from below.
// Used by the lock screen (once as the small pill-sized clock, once as the big one).
// ---------------------------------------------------------------------
Item {
    id: self
    required property var rootWindow
    property string text: "00:00"
    property int px: 16
    property string family: rootWindow.uiFont
    property int weight: Font.Medium
    property color textColor: rootWindow.themeAccent
    property real letterSpacing: rootWindow.fontSpacing
    property int rollMs: rootWindow.ui(300)

    // Tabular digits: every digit sits in a cell as wide as the widest digit, so the clock keeps ONE constant width.
    // (Before, the width changed with every digit - "1" is narrow in rounded fonts - and the big clock's layer texture
    // followed that width; resizing it while the last digit rolled in could drop the new digit.)
    property bool tabular: true

    // Text.QtRendering draws glyphs from a small distance-field texture; scaled up to a BIG clock that gives faceted curves and
    // rounded-off corners (the "lumpy" lock clock). nativeText draws the real font outlines at the exact size instead: crisp.
    // (Off by default: the small pill clock looks better with the smooth sub-pixel movement of the distance-field renderer.)
    property bool nativeText: false
    readonly property int textRender: nativeText ? Text.NativeRendering : Text.QtRendering

    // one line high; everything that rolls outside of it is clipped (like in the pill)
    Text {
        id: probe
        visible: false
        text: "0"
        font.family: self.family; font.weight: self.weight; font.pixelSize: self.px; font.letterSpacing: self.letterSpacing
    }

    // widest digit of the font
    property real digitW: 0
    Repeater {
        id: digitProbes
        model: 10
        delegate: Text {
            required property int index
            visible: false
            text: String(index)
            font.family: self.family; font.weight: self.weight; font.pixelSize: self.px; font.letterSpacing: self.letterSpacing
            onImplicitWidthChanged: self.recalcDigitW()
        }
        onItemAdded: self.recalcDigitW()
    }
    function recalcDigitW() {
        var m = 0;
        for (var i = 0; i < digitProbes.count; i++) {
            var t = digitProbes.itemAt(i);
            if (t && t.implicitWidth > m) m = t.implicitWidth;
        }
        digitW = m;
    }

    height: Math.ceil(probe.implicitHeight)
    width: row.width
    clip: true

    Row {
        id: row
        Repeater {
            model: self.text.length
            delegate: Item {
                id: ch
                required property int index
                readonly property string cur: self.text.charAt(index)
                readonly property bool isDigit: cur >= "0" && cur <= "9"
                property string shown: ""
                property string old: ""
                property real roll: 1
                readonly property real dist: self.height / 2 + self.px
                // a digit: the widest-digit cell; anything else (":"): its own width
                width: (self.tabular && isDigit && self.digitW > 0) ? self.digitW : chNew.implicitWidth
                height: self.height
                onCurChanged: {
                    if (shown === "" || cur === shown) return;
                    old = shown;
                    shown = cur;
                    rollAnim.restart();
                }
                Component.onCompleted: shown = cur
                NumberAnimation {
                    id: rollAnim; target: ch; property: "roll"; from: 0; to: 1; duration: self.rollMs; easing.type: Easing.OutCubic
                    onStopped: ch.roll = 1          // never leave a digit parked below the clip
                }

                Text {
                    visible: ch.roll < 1
                    text: ch.old
                    renderType: self.textRender
                    x: self.nativeText ? Math.round((ch.width - implicitWidth) / 2) : (ch.width - implicitWidth) / 2
                    y: self.nativeText ? Math.round((ch.height - height) / 2 - ch.dist * ch.roll) : (ch.height - height) / 2 - ch.dist * ch.roll
                    color: self.textColor
                    font.family: self.family; font.letterSpacing: self.letterSpacing
                    font.weight: self.weight
                    font.pixelSize: self.px
                }
                Text {
                    id: chNew
                    text: ch.shown
                    renderType: self.textRender
                    x: self.nativeText ? Math.round((ch.width - implicitWidth) / 2) : (ch.width - implicitWidth) / 2
                    y: self.nativeText ? Math.round((ch.height - height) / 2 + ch.dist * (1 - ch.roll)) : (ch.height - height) / 2 + ch.dist * (1 - ch.roll)
                    color: self.textColor
                    font.family: self.family; font.letterSpacing: self.letterSpacing
                    font.weight: self.weight
                    font.pixelSize: self.px
                }
            }
        }
    }
}
