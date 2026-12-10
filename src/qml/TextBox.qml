import QtQuick

// A multi-line text input that grows with its content.
Rectangle {
    id: root
    property alias text: edit.text
    property alias edit: edit
    property string placeholder
    property int minimumHeight: 76
    signal edited()

    implicitWidth: 300
    implicitHeight: Math.max(minimumHeight, edit.contentHeight + 24)
    radius: Math.max(6, theme.radius)
    color: edit.activeFocus ? theme.background : Qt.tint(theme.background, Qt.alpha(theme.text, 0.045))
    border.width: 1
    border.color: edit.activeFocus ? theme.accent : Qt.alpha(theme.border, 0.9)
    Behavior on border.color { ColorAnimation { duration: 120 } }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: parent.radius + 3
        color: "transparent"
        border.width: 3
        border.color: Qt.alpha(theme.accent, 0.22)
        visible: edit.activeFocus
    }

    TextEdit {
        id: edit
        anchors.fill: parent
        anchors.margins: 12
        wrapMode: TextEdit.Wrap
        color: theme.textStrong
        selectionColor: theme.selection
        selectedTextColor: theme.textStrong
        selectByMouse: true
        font.pixelSize: 14
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.multiLine: true
        Accessible.name: root.Accessible.name !== "" ? root.Accessible.name : root.placeholder
        onTextChanged: if (activeFocus) root.edited()
        Keys.onTabPressed: nextItemInFocusChain().forceActiveFocus()
        // Escape hands the keyboard back to the page so its shortcuts work.
        Keys.onEscapePressed: root.forceActiveFocus()
    }
    Text {
        textFormat: Text.PlainText
        visible: edit.text === "" && !edit.activeFocus
        text: root.placeholder
        color: theme.textMuted
        font.pixelSize: 13
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 12
        anchors.rightMargin: 12
        wrapMode: Text.Wrap
    }
}
