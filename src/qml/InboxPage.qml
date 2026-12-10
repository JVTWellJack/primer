import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// Everything captured that isn't a subject yet: being built, ready to
// accept, failed, or sensitive and waiting to be written up by hand.
ScrollView {
    id: page
    contentWidth: availableWidth
    clip: true
    readonly property var items: { backend.revision; return backend.inbox() }
    readonly property var steps: [qsTr("Writing the five tiers and tests"), qsTr("Searching for videos, docs and articles"), qsTr("Checking links")]

    ColumnLayout {
        width: Math.min(page.availableWidth - 80, 900)
        x: Math.max(40, (page.availableWidth - width) / 2)
        y: 36
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            PageHeader {
                title: qsTr("Inbox")
                subtitle: qsTr("Terms you've captured. %1 builds each into a draft subject for you to accept.").arg(ai.name)
            }
            FlatButton { kind: "primary"; glyph: ""; text: qsTr("Capture"); shortcutHint: "C"; onClicked: capture.open() }
        }

        Panel {
            visible: !ai.ready
            Layout.fillWidth: true
            Layout.preferredHeight: keyRow.implicitHeight + 28
            color: Style.wash(theme, theme.orange, 0.08)
            border.color: Qt.alpha(theme.orange, 0.5)
            RowLayout {
                id: keyRow
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12
                IconWell { glyph: ""; tint: theme.orange; size: 32 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { text: qsTr("Choose an AI model to start building"); color: theme.textStrong; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.text; font.pixelSize: 13; text: qsTr("Captures wait here until you set up an AI model in Settings: a Claude API key, your Claude plan through Claude Code, or a local model.") }
                }
                FlatButton { text: qsTr("Add key"); onClicked: settings.open() }
            }
        }

        // ---- empty ----
        ColumnLayout {
            visible: page.items.length === 0
            Layout.fillWidth: true
            Layout.topMargin: 60
            spacing: 12
            IconWell { Layout.alignment: Qt.AlignHCenter; glyph: ""; size: 72 }
            Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("Inbox zero"); color: theme.textStrong; font.pixelSize: 20; font.weight: Font.Bold }
            Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("Press C whenever you hear something new."); color: theme.textMuted; font.pixelSize: 13 }
        }

        Repeater {
            model: page.items
            Panel {
                id: item
                readonly property var c: modelData
                readonly property string phase: c.status === "ready" ? "ready" : c.status === "building" ? "building"
                                              : c.status === "failed" ? "failed" : c.sensitive ? "sensitive" : "waiting"
                readonly property color tint: phase === "ready" ? theme.green : phase === "building" ? theme.accent
                                            : phase === "failed" ? theme.red : phase === "sensitive" ? theme.orange : theme.textMuted
                readonly property int stepIndex: Math.max(0, page.steps.findIndex(s => (c.step || "").indexOf(s.split(" ")[0]) === 0))
                Layout.fillWidth: true
                implicitHeight: body.implicitHeight + 36
                border.color: phase === "ready" ? Qt.alpha(theme.green, 0.5) : phase === "failed" ? Qt.alpha(theme.red, 0.5) : Qt.alpha(theme.border, 0.7)

                RowLayout {
                    id: body
                    x: 18; y: 18
                    width: parent.width - 36
                    spacing: 16

                    IconWell {
                        Layout.alignment: Qt.AlignTop
                        size: 42
                        tint: item.tint
                        glyph: item.phase === "ready" ? (item.c.subject_id ? "" : "") : item.phase === "building" ? ""
                             : item.phase === "failed" ? "" : item.phase === "sensitive" ? "" : ""
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                text: item.phase === "ready" && item.c.subject_title ? item.c.subject_title : item.c.text
                                color: theme.textStrong; font.pixelSize: 16; font.weight: Font.DemiBold
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            Tag {
                                text: item.phase === "ready" ? qsTr("Ready") : item.phase === "building" ? qsTr("Building")
                                    : item.phase === "failed" ? qsTr("Didn't build") : item.phase === "sensitive" ? qsTr("Sensitive") : qsTr("Waiting")
                                tint: item.tint
                            }
                        }
                        Text {
                            visible: text !== ""
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            color: theme.text
                            font.pixelSize: 13
                            lineHeight: 1.25
                            text: item.phase === "ready" ? (item.c.subject_one_liner || "") : ""
                        }
                        Text {
                            visible: item.c.context !== "" || (item.phase === "ready" && item.c.subject_title !== item.c.text)
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            color: theme.textMuted
                            font.pixelSize: 12
                            text: [item.phase === "ready" && item.c.subject_title !== item.c.text ? qsTr("You captured \"%1\"").arg(item.c.text) : "",
                                   item.c.context].filter(x => x).join("  ·  ")
                        }

                        // Live build progress.
                        ColumnLayout {
                            visible: item.phase === "building"
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Repeater {
                                    model: 3
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 4; radius: 2
                                        color: index < item.stepIndex ? theme.accent : index === item.stepIndex ? Qt.alpha(theme.accent, 0.5) : Qt.alpha(theme.text, 0.1)
                                        SequentialAnimation on opacity {
                                            running: index === item.stepIndex && item.phase === "building"
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.45; duration: 650 }
                                            NumberAnimation { to: 1; duration: 650 }
                                        }
                                    }
                                }
                            }
                            Text { text: (item.c.step || page.steps[0]) + "…"; color: theme.textMuted; font.pixelSize: 12 }
                        }

                        Text {
                            visible: item.c.error !== ""
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: item.c.error
                            color: item.phase === "failed" ? theme.red : theme.orange
                            font.pixelSize: 12
                        }
                        Text {
                            visible: item.phase === "sensitive"
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: qsTr("Sensitive captures never go to the AI model. Write it up yourself as a blank subject, or capture it again without the sensitive detail.")
                            color: theme.textMuted
                            font.pixelSize: 12
                        }
                        Text {
                            visible: !!item.c.existing
                            text: qsTr("You already have a subject for this.")
                            color: theme.cyan
                            font.pixelSize: 12
                        }

                        RowLayout {
                            visible: item.phase !== "building"
                            Layout.topMargin: 4
                            spacing: 6
                            FlatButton {
                                visible: item.phase === "ready"
                                kind: "primary"; compact: true; glyph: ""; text: qsTr("Start learning")
                                onClicked: { const id = item.c.subject_id; backend.acceptDraft(item.c.id); root.show("subject", id) }
                            }
                            FlatButton {
                                visible: item.phase === "ready"
                                compact: true; glyph: ""; text: qsTr("Preview")
                                onClicked: root.show("subject", item.c.subject_id)
                            }
                            FlatButton {
                                visible: item.phase === "waiting" || item.phase === "failed"
                                kind: "primary"; compact: true; glyph: ""; text: item.phase === "failed" ? qsTr("Try again") : qsTr("Build now")
                                enabled: ai.ready
                                onClicked: backend.build(item.c.id)
                            }
                            FlatButton {
                                visible: !!item.c.existing
                                compact: true; glyph: ""; text: qsTr("Add as a note there")
                                onClicked: backend.mergeInto(item.c.id, item.c.existing)
                            }
                            FlatButton {
                                visible: item.phase === "sensitive"
                                kind: "primary"; compact: true; glyph: ""; text: qsTr("Write it up myself")
                                onClicked: { const id = backend.createBlank(item.c.id); if (id) root.show("subject", id) }
                            }
                            Item { Layout.fillWidth: true }
                            FlatButton {
                                kind: "ghost"; compact: true; glyph: ""; text: qsTr("Discard")
                                onClicked: backend.discardCapture(item.c.id)
                            }
                        }
                    }
                }
            }
        }
        Item { Layout.preferredHeight: 24 }
    }
}
