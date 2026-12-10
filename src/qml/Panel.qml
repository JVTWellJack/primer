import QtQuick

// A card: the building block of every page. A faint wash of the text colour
// lifts it off the page on light and dark themes alike.
Rectangle {
    property bool hovered: false
    // Dark themes lift cards with a little of the text colour; light themes
    // with white, so cards read as paper on a grey desk.
    readonly property color restColor: theme.dark ? Qt.tint(theme.background, Qt.alpha(theme.text, 0.035)) : Qt.tint(theme.background, Qt.alpha("white", 0.55))
    readonly property color hoverColor: theme.dark ? Qt.tint(theme.background, Qt.alpha(theme.text, 0.07)) : Qt.tint(theme.background, Qt.alpha("white", 0.9))
    color: hovered ? hoverColor : restColor
    border.width: 1
    border.color: Qt.alpha(theme.border, theme.dark ? 0.7 : 1)
    radius: Math.max(6, theme.radius)
    Behavior on color { ColorAnimation { duration: 110 } }
}
