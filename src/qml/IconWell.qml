import QtQuick
import "Style.js" as Style

// An icon in a softly tinted rounded square.
Rectangle {
    property string glyph
    property color tint: theme.accent
    property int size: 34
    width: size
    height: size
    radius: Math.min(size / 3, Math.max(6, theme.radius))
    color: Style.wash(theme, tint, 0.16)
    Icon { anchors.centerIn: parent; glyph: parent.glyph; color: parent.tint; size: Math.round(parent.size * 0.42) }
}
