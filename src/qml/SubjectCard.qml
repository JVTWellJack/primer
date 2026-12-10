import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// A subject in a list: area icon, title, one line and tier progress.
Panel {
    id: card
    property var subject: ({})
    readonly property color tint: Style.tint(theme, subject.domain || "Other")
    implicitHeight: col.implicitHeight + 32
    hovered: area.containsMouse
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: (subject.title || "") + ", " + qsTr("tier %1").arg(subject.tierName || "")
    Keys.onReturnPressed: root.show("subject", subject.id)
    Keys.onEnterPressed: root.show("subject", subject.id)
    border.color: activeFocus ? theme.accent : Qt.alpha(theme.border, 0.7)

    RowLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14
        IconWell { Layout.alignment: Qt.AlignTop; glyph: Style.glyph(card.subject.domain || "Other"); tint: card.tint; size: 38 }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { text: card.subject.title || ""; color: theme.textStrong; font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                Icon { visible: !!card.subject.sensitive; glyph: ""; size: 11; color: theme.orange }
            }
            Text {
                visible: text !== ""
                text: card.subject.one_liner || ""
                color: theme.textMuted
                font.pixelSize: 12
                lineHeight: 1.15
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            RowLayout {
                Layout.topMargin: 4
                spacing: 10
                TierBar { tier: card.subject.tier || 1; segmentWidth: 16 }
                Text {
                    text: card.subject.complete ? qsTr("Complete") : qsTr("%1 · tier %2 of 5").arg(card.subject.tierName || "").arg(card.subject.tier || 1)
                    color: card.subject.complete ? theme.green : theme.text
                    font.pixelSize: 11
                }
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.show("subject", card.subject.id)
    }
}
