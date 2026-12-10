import QtQuick
import QtQuick.Controls
import "Style.js" as Style

// One entry in the sidebar, with an optional count pill.
AbstractButton {
    id: control
    property string glyph
    property bool current: false
    property string badge: ""
    property bool badgeStrong: false     // accent pill for things waiting on you
    property string hint: ""

    implicitHeight: 36
    hoverEnabled: true
    focusPolicy: Qt.TabFocus

    Accessible.role: Accessible.PageTab
    Accessible.name: badge !== "" ? text + ", " + badge : text
    Accessible.description: hint
    Accessible.selected: current
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    background: Rectangle {
        radius: Math.max(6, theme.radius)
        color: control.current ? Style.wash(theme, theme.accent, 0.13)
             : control.hovered ? Qt.tint(theme.surface, Qt.alpha(theme.text, 0.06)) : "transparent"
        border.width: control.visualFocus ? 2 : 0
        border.color: theme.accent
        Behavior on color { ColorAnimation { duration: 110 } }
    }
    contentItem: Item {
        Icon {
            id: icon
            glyph: control.glyph
            size: 14
            width: 18
            color: control.current ? theme.accent : control.hovered ? theme.text : theme.textMuted
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            textFormat: Text.PlainText
            text: control.text
            color: control.current ? theme.textStrong : theme.text
            font.pixelSize: 13
            font.weight: control.current ? Font.DemiBold : Font.Normal
            anchors.left: icon.right
            anchors.leftMargin: 11
            anchors.right: pill.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
        }
        Rectangle {
            id: pill
            visible: control.badge !== ""
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(20, count.implicitWidth + 12)
            height: 18
            radius: 9
            color: control.badgeStrong ? theme.accent : Qt.tint(theme.surface, Qt.alpha(theme.text, 0.1))
            Text {
                id: count
                anchors.centerIn: parent
                text: control.badge
                color: control.badgeStrong ? theme.accentForeground : theme.text
                font.pixelSize: 10
                font.weight: Font.Bold
            }
        }
    }
    ToolTip.visible: hovered && hint !== ""
    ToolTip.delay: 700
    ToolTip.text: hint
}
