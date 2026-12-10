import QtQuick
import QtQuick.Layouts
import "Style.js" as Style

// Short-lived notices in the bottom-right corner. Errors stay longer.
Column {
    id: toasts
    spacing: 8
    width: 380

    function show(message, isError) {
        toastModel.append({ message: message, error: isError })
        if (toastModel.count > 4) toastModel.remove(0)
    }

    ListModel { id: toastModel }

    Repeater {
        model: toastModel
        Rectangle {
            id: toast
            width: toasts.width
            height: row.implicitHeight + 24
            radius: Math.max(10, theme.radius)
            color: Qt.tint(theme.surface, Qt.alpha(theme.text, 0.06))
            border.width: 1
            border.color: model.error ? Qt.alpha(theme.red, 0.6) : Qt.alpha(theme.border, 0.9)
            opacity: 0
            Component.onCompleted: opacity = 1
            Shadow { anchors.fill: parent; z: -1; radius: parent.radius; spread: 14; offsetY: 6; strength: 0.8 }
            // Announced by screen readers as soon as it appears.
            Accessible.role: Accessible.AlertMessage
            Accessible.name: model.message
            Behavior on opacity { NumberAnimation { duration: 160 } }

            RowLayout {
                id: row
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12
                IconWell {
                    glyph: model.error ? "" : ""
                    tint: model.error ? theme.red : theme.green
                    size: 26
                    Layout.alignment: Qt.AlignVCenter
                }
                Text {
                    textFormat: Text.PlainText
                    text: model.message
                    color: theme.textStrong
                    wrapMode: Text.Wrap
                    font.pixelSize: 13
                    Layout.fillWidth: true
                }
            }
            Timer {
                running: true
                interval: model.error ? 7000 : 3200
                onTriggered: toasts.removeAt(index)
            }
            MouseArea { anchors.fill: parent; onClicked: toasts.removeAt(index) }
        }
    }

    function removeAt(i) { if (i >= 0 && i < toastModel.count) toastModel.remove(i) }
}
