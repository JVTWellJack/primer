import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A centred modal panel with a title, scrolling body and footer buttons.
Popup {
    id: sheet
    property string title
    property string subtitle
    default property alias body: bodyColumn.data
    property alias footer: footerRow.data
    property int preferredWidth: 620

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(preferredWidth, parent ? parent.width - 64 : preferredWidth)
    height: Math.min(layout.implicitHeight, parent ? parent.height - 64 : 600)
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.CloseOnEscape

    Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.55)
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: 180; easing.type: Easing.OutCubic }
        }
    }
    exit: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 110 }
            NumberAnimation { property: "scale"; from: 1; to: 0.98; duration: 110 }
        }
    }

    // A raised panel with a soft drop shadow.
    background: Rectangle {
        color: theme.background
        radius: Math.max(12, theme.radius)
        border.width: 1
        border.color: Qt.alpha(theme.border, 0.9)
        Shadow { anchors.fill: parent; z: -1; radius: parent.radius; spread: 28; offsetY: 16; strength: 0.9 }
    }

    contentItem: ColumnLayout {
        id: layout
        spacing: 0

        ColumnLayout {
            visible: sheet.title !== ""
            spacing: 4
            Layout.fillWidth: true
            Layout.margins: 24
            Layout.bottomMargin: 16
            Text {
                textFormat: Text.PlainText
                text: sheet.title
                color: theme.textStrong
                font.pixelSize: 19
                font.weight: Font.Bold
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                textFormat: Text.PlainText
                visible: sheet.subtitle !== ""
                text: sheet.subtitle
                color: theme.textMuted
                font.pixelSize: 13
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(theme.border, 0.7); visible: sheet.title !== "" }
        ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: bodyColumn.implicitHeight + 40
            contentWidth: availableWidth
            clip: true
            ColumnLayout {
                id: bodyColumn
                width: scroll.availableWidth - 48
                x: 24
                y: 20
                spacing: 16
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(theme.border, 0.7); visible: footerRow.children.length > 0 }
        RowLayout {
            id: footerRow
            visible: children.length > 0
            Layout.fillWidth: true
            Layout.margins: 16
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            spacing: 8
        }
    }
}
