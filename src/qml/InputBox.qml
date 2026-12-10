import QtQuick

// A single-line text input in the app's style.
Rectangle {
    id: root
    property alias text: input.text
    property alias input: input
    property string placeholder
    property bool mono: false
    property bool invalid: false
    signal accepted()
    signal editingFinished()

    implicitHeight: 36
    implicitWidth: 200
    radius: Math.max(6, theme.radius)
    color: input.activeFocus ? theme.background : Qt.tint(theme.background, Qt.alpha(theme.text, 0.045))
    border.width: 1
    border.color: invalid ? theme.red : input.activeFocus ? theme.accent : Qt.alpha(theme.border, 0.9)
    Behavior on border.color { ColorAnimation { duration: 120 } }

    // A soft focus ring outside the border.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: parent.radius + 3
        color: "transparent"
        border.width: 3
        border.color: Qt.alpha(root.invalid ? theme.red : theme.accent, 0.22)
        visible: input.activeFocus
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        verticalAlignment: TextInput.AlignVCenter
        color: theme.textStrong
        selectionColor: theme.selection
        selectedTextColor: theme.textStrong
        selectByMouse: true
        font.pixelSize: 13
        font.family: root.mono ? theme.monoFont : theme.uiFont
        clip: true
        onAccepted: root.accepted()
        onEditingFinished: root.editingFinished()
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: root.Accessible.name !== "" ? root.Accessible.name : root.placeholder
    }
    Text {
        textFormat: Text.PlainText
        visible: input.text === ""
        text: root.placeholder
        color: theme.textMuted
        font.pixelSize: 13
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
    }
}
