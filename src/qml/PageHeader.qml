import QtQuick
import QtQuick.Layouts

// A page title with an optional subtitle.
ColumnLayout {
    id: header
    property string title
    property string subtitle
    Layout.fillWidth: true
    spacing: 3

    Text { text: header.title; color: theme.textStrong; font.pixelSize: 26; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
    Text {
        visible: text !== ""
        text: header.subtitle
        color: theme.textMuted
        font.pixelSize: 13
        lineHeight: 1.15
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
}
