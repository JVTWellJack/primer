import QtQuick
import "Style.js" as Style

// A small pill for areas, synonyms, states and keys.
Rectangle {
    property alias text: label.text
    property color tint: theme.textMuted
    property bool mono: false
    property bool filled: true
    property string glyph: ""

    implicitWidth: row.implicitWidth + 16
    implicitHeight: 22
    radius: Math.min(11, Math.max(4, theme.radius))
    color: filled ? Style.wash(theme, tint, 0.15) : "transparent"
    border.width: filled ? 0 : 1
    border.color: Qt.alpha(tint, 0.5)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Icon { visible: parent.parent.glyph !== ""; glyph: parent.parent.glyph; size: 9; color: parent.parent.tint; anchors.verticalCenter: parent.verticalCenter }
        Text {
            id: label
            textFormat: Text.PlainText
            color: parent.parent.tint
            font.pixelSize: 11
            font.family: parent.parent.mono ? theme.monoFont : theme.uiFont
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
