import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// An on/off setting with a label and an optional explanation. Space or a
// click toggles it; screen readers hear it as a checkbox.
AbstractButton {
    id: control
    property bool on: false
    property string description: ""
    signal flipped(bool value)

    checkable: true
    checked: on
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    implicitHeight: Math.max(36, layout.implicitHeight + 12)
    padding: 0

    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.description: description
    Accessible.checkable: true
    Accessible.checked: on

    onClicked: flipped(!on)
    HoverHandler { cursorShape: Qt.PointingHandCursor }

    background: Rectangle {
        radius: Math.max(6, theme.radius)
        color: control.hovered ? Qt.alpha(theme.text, 0.05) : "transparent"
        border.width: control.visualFocus ? 2 : 0
        border.color: theme.accent
    }
    contentItem: RowLayout {
        id: layout
        spacing: 12
        Rectangle {
            Layout.leftMargin: 8
            Layout.alignment: control.description ? Qt.AlignTop : Qt.AlignVCenter
            Layout.topMargin: control.description ? 2 : 0
            width: 36; height: 20; radius: 10
            color: control.on ? theme.accent : Qt.alpha(theme.text, 0.14)
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                width: 16; height: 16; radius: 8
                y: 2
                x: control.on ? parent.width - width - 2 : 2
                color: control.on ? theme.accentForeground : theme.textStrong
                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            Text { textFormat: Text.PlainText; text: control.text; color: theme.textStrong; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
            Text {
                textFormat: Text.PlainText
                visible: control.description !== ""
                text: control.description
                color: theme.textMuted
                font.pixelSize: 11
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
    }
}
