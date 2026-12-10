import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The learning record: every study session, test attempt and tier passed,
// kept permanently and exportable for RPL or CPD.
ScrollView {
    id: page
    contentWidth: availableWidth
    clip: true
    readonly property var totals: { backend.revision; return backend.totals() }
    readonly property var rows: { backend.revision; return backend.record().slice().reverse() }

    ColumnLayout {
        width: Math.min(page.availableWidth - 80, 1000)
        x: Math.max(40, (page.availableWidth - width) / 2)
        y: 36
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            PageHeader {
                title: qsTr("Learning record")
                subtitle: qsTr("Kept permanently, even for archived subjects. Export it as evidence for RPL or CPD.")
            }
            FlatButton { glyph: ""; text: qsTr("Export CSV"); onClicked: backend.exportRecord("csv") }
            FlatButton { kind: "primary"; glyph: ""; text: qsTr("Export PDF"); onClicked: backend.exportRecord("pdf") }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: [
                    [qsTr("Hours studied"), (page.totals.minutes / 60).toLocaleString(Qt.locale(), 'f', 1)],
                    [qsTr("Sessions"), String(page.totals.sessions)],
                    [qsTr("Tiers passed"), String(page.totals.tiersPassed)],
                    [qsTr("Test attempts"), String(page.totals.attempts)],
                    [qsTr("Active subjects"), String(page.totals.subjects)]
                ]
                Panel {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 86
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 6
                        Text { text: modelData[0]; color: theme.textMuted; font.pixelSize: 12 }
                        Text { text: modelData[1]; color: theme.textStrong; font.pixelSize: 26; font.weight: Font.Bold }
                    }
                }
            }
        }

        Text { visible: page.rows.length === 0; text: qsTr("Nothing yet. Focus sessions and tests appear here."); color: theme.textMuted; font.pixelSize: 13 }

        Caption { text: qsTr("Activity"); visible: page.rows.length > 0; Layout.topMargin: 6 }
        Panel {
            visible: page.rows.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: activity.implicitHeight
            clip: true
            Column {
                id: activity
                width: parent.width
                Repeater {
                    model: page.rows
                    Rectangle {
                        width: activity.width
                        height: 44
                        color: index % 2 ? Qt.alpha(theme.text, 0.025) : "transparent"
                        Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Qt.alpha(theme.border, 0.5); visible: index > 0 }
                      RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12
                        Text { text: Qt.formatDateTime(new Date(modelData.at), "d MMM yyyy  HH:mm"); color: theme.textMuted; font.pixelSize: 12; font.family: theme.monoFont; Layout.preferredWidth: 150 }
                        Icon {
                            glyph: modelData.kind === "Study session" ? "" : modelData.kind === "Test passed" ? "" : ""
                            color: modelData.kind === "Test passed" ? theme.green : theme.textMuted
                            size: 12
                            Layout.preferredWidth: 16
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            color: theme.text
                            font.pixelSize: 13
                            text: {
                                const subject = modelData.subject || qsTr("General study")
                                const tier = modelData.tierName ? " · " + modelData.tierName : ""
                                if (modelData.kind === "Study session")
                                    return qsTr("%1 min on %2").arg(modelData.minutes).arg(subject) + tier + (modelData.detail ? "  —  " + modelData.detail : "")
                                return (modelData.kind === "Test passed" ? qsTr("Passed %1 test").arg(subject) : qsTr("Attempted %1 test").arg(subject)) + tier + " · " + Math.round(modelData.score) + "%"
                            }
                        }
                    }
                  }
                }
            }
        }
        Item { Layout.preferredHeight: 24 }
    }
}
