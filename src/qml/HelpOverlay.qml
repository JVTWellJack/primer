import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// ? shows every shortcut, grouped, as keycaps.
Sheet {
    id: help
    title: qsTr("Keyboard shortcuts")
    subtitle: qsTr("Primer is built to be driven from the keyboard.")
    preferredWidth: 720

    readonly property var groups: [
        { title: qsTr("Anywhere"), keys: [
            [["C"], qsTr("Capture a term")], [["Space"], qsTr("Start or pause the focus timer")],
            [["Ctrl", "1–5"], qsTr("Switch page")],
            [["Ctrl", ","], qsTr("Settings")], [["?"], qsTr("This help")], [["Q"], qsTr("Quit")] ] },
        { title: qsTr("Subjects"), keys: [
            [["/"], qsTr("Filter subjects")], [["←", "→"], qsTr("Previous or next tier")],
            [["T"], qsTr("Take the tier test")], [["Esc"], qsTr("Back to the list")] ] },
        { title: qsTr("Tests"), keys: [
            [["1–4"], qsTr("Choose an answer")], [["Enter"], qsTr("Next question")],
            [["Ctrl", "Enter"], qsTr("Next, from a written answer")] ] },
        { title: qsTr("Review"), keys: [
            [["Space"], qsTr("Show the answer, then rate it Good")], [["1", "2", "3", "4"], qsTr("Again, Hard, Good, Easy")] ] }
    ]

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 28
        rowSpacing: 20
        Repeater {
            model: help.groups
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                spacing: 9
                Caption { text: modelData.title }
                Repeater {
                    model: modelData.keys
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: modelData[1]; color: theme.text; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                        Repeater {
                            model: modelData[0]
                            Rectangle {
                                implicitWidth: Math.max(24, cap.implicitWidth + 14)
                                implicitHeight: 24
                                radius: 5
                                color: Qt.tint(theme.background, Qt.alpha(theme.text, 0.08))
                                border.width: 1
                                border.color: Qt.alpha(theme.border, 1)
                                Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 2; height: 2; radius: 1; color: Qt.alpha(theme.text, 0.1) }
                                Text { id: cap; anchors.centerIn: parent; text: modelData; color: theme.textStrong; font.pixelSize: 11; font.family: theme.monoFont; font.weight: Font.DemiBold }
                            }
                        }
                    }
                }
            }
        }
    }
    footer: [
        Text { text: qsTr("Capture from anywhere: bind primer capture to a key"); color: theme.textMuted; font.pixelSize: 11 },
        Item { Layout.fillWidth: true },
        FlatButton { kind: "primary"; text: qsTr("Close"); onClicked: help.close() }
    ]
}
