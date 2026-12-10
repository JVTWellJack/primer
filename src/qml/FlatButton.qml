import QtQuick
import QtQuick.Controls

// The app's button: primary (accent), secondary (outlined), ghost, danger.
AbstractButton {
    id: control

    property string kind: "secondary"
    property string glyph: ""
    property bool compact: false
    property string shortcutHint: ""

    readonly property color foreground: kind === "primary" ? theme.accentForeground
                                       : kind === "danger" ? theme.red
                                       : kind === "ghost" ? (hovered ? theme.textStrong : theme.text)
                                       : theme.textStrong

    implicitHeight: compact ? 28 : 36
    implicitWidth: content.implicitWidth + (text === "" ? (compact ? 14 : 18) : (compact ? 20 : 32))
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : 0.4

    // Icon-only buttons take their name from the tooltip, so a screen reader
    // says "Settings" rather than nothing.
    Accessible.role: Accessible.Button
    Accessible.name: text !== "" ? text : ToolTip.text
    Accessible.description: shortcutHint !== "" ? qsTr("Shortcut %1").arg(shortcutHint) : ""
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    background: Rectangle {
        radius: Math.max(6, theme.radius)
        color: control.kind === "primary"
               ? (control.down ? Qt.darker(theme.accent, 1.15) : control.hovered ? Qt.lighter(theme.accent, 1.07) : theme.accent)
               : control.kind === "ghost"
                 ? (control.down ? Qt.alpha(theme.text, 0.12) : control.hovered ? Qt.alpha(theme.text, 0.07) : "transparent")
                 : control.kind === "danger"
                   ? (control.hovered ? Qt.tint(theme.background, Qt.alpha(theme.red, 0.18)) : Qt.tint(theme.background, Qt.alpha(theme.red, 0.08)))
                   : (control.down ? Qt.tint(theme.background, Qt.alpha(theme.text, 0.14)) : control.hovered ? Qt.tint(theme.background, Qt.alpha(theme.text, 0.1)) : Qt.tint(theme.background, Qt.alpha(theme.text, 0.06)))
        border.width: control.kind === "secondary" || control.kind === "danger" ? 1 : 0
        border.color: control.kind === "danger" ? Qt.alpha(theme.red, 0.45) : Qt.alpha(theme.border, 0.9)
        Behavior on color { ColorAnimation { duration: 100 } }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 2
            border.color: Qt.alpha(theme.accent, 0.7)
            visible: control.visualFocus
        }
    }

    contentItem: Item {
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 7
            Icon {
                visible: control.glyph !== ""
                glyph: control.glyph
                size: control.compact ? 11 : 12
                color: control.foreground
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                textFormat: Text.PlainText
                visible: control.text !== ""
                text: control.text
                color: control.foreground
                font.pixelSize: control.compact ? 12 : 13
                font.weight: control.kind === "primary" ? Font.DemiBold : Font.Medium
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    ToolTip.visible: hovered && (shortcutHint !== "" || (text === "" && ToolTip.text !== ""))
    ToolTip.delay: 500
    ToolTip.text: shortcutHint
}
