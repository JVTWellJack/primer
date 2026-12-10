import QtQuick

// A soft drop shadow drawn as stacked translucent outlines. It needs no
// shader effect, so it looks the same on every GPU and in offscreen renders.
Item {
    id: shadow
    property real radius: 12
    property int spread: 16          // how far the shadow reaches
    property int offsetY: 8
    property real strength: 0.5
    Repeater {
        model: shadow.spread
        Rectangle {
            x: -index
            y: -index + shadow.offsetY * (index + 1) / shadow.spread
            width: shadow.width + 2 * index
            height: shadow.height + 2 * index
            radius: shadow.radius + index
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, shadow.strength * Math.pow(1 - index / shadow.spread, 2) / 6)
        }
    }
}
