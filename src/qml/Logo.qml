import QtQuick

// Primer's mark: four steps climbing up, the same as the app icon, drawn in
// the theme accent.
Rectangle {
    id: logo
    property int size: 30
    width: size
    height: size
    radius: Math.min(size * 0.22, Math.max(4, theme.radius))
    color: theme.accent

    Repeater {
        model: 4
        Rectangle {
            readonly property real step: logo.size / 64
            // Right-aligned and shortening upwards: steps climbing to the right.
            x: (50 - (36 - index * 8)) * step
            y: (44 - index * 10) * step
            width: (36 - index * 8) * step
            height: 6 * step
            radius: 2 * step
            color: theme.accentForeground
            opacity: 1 - index * 0.15
        }
    }
}
