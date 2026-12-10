import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// Flashcard review, one card at a time. Space shows the answer; 1-4 rate it
// and each button says when the card will come back.
Item {
    id: page
    property var cards: backend.dueCards()
    property int position: 0
    property bool revealed: false
    property int reviewed: 0
    property int total: cards.length
    readonly property var card: cards[position] || null
    readonly property var intervals: card && revealed ? backend.previewRatings(card.id) : ({})

    function reveal() { if (card) revealed = true }
    Component.onCompleted: if (root.pageArg === "revealed") reveal()
    function rate(r) {
        if (!card || !revealed) return
        backend.rateCard(card.id, r)
        reviewed += 1
        revealed = false
        if (position + 1 < cards.length) {
            position += 1
        } else {
            // Cards rated Again come back after ten minutes; pick up anything due now.
            cards = backend.dueCards()
            position = 0
            total = reviewed + cards.length
        }
    }
    function when(days) {
        return days === undefined ? "" : days < 1 ? qsTr("< 10 min") : days === 1 ? qsTr("1 day")
             : days < 30 ? qsTr("%1 days").arg(days) : days < 365 ? qsTr("%1 mo").arg(Math.round(days / 30)) : qsTr("%1 yr").arg((days / 365).toFixed(1))
    }

    Shortcut { sequence: "Space"; enabled: !root.sheetOpen; onActivated: page.revealed ? page.rate(3) : page.reveal() }
    Shortcut { sequence: "1"; enabled: !root.sheetOpen && !root.typing; onActivated: page.rate(1) }
    Shortcut { sequence: "2"; enabled: !root.sheetOpen && !root.typing; onActivated: page.rate(2) }
    Shortcut { sequence: "3"; enabled: !root.sheetOpen && !root.typing; onActivated: page.rate(3) }
    Shortcut { sequence: "4"; enabled: !root.sheetOpen && !root.typing; onActivated: page.rate(4) }

    ColumnLayout {
        width: Math.min(page.width - 80, 1000)
        x: Math.max(40, (page.width - width) / 2)
        y: 36
        height: page.height - 72
        spacing: 22

        RowLayout {
            Layout.fillWidth: true
            PageHeader {
                title: qsTr("Review")
                subtitle: qsTr("Flashcards from what you're learning, timed so each one returns just before you'd forget it.")
            }
            ColumnLayout {
                visible: page.total > 0
                spacing: 6
                Text { Layout.alignment: Qt.AlignRight; text: qsTr("%1 of %2").arg(Math.min(page.reviewed + 1, page.total)).arg(page.total); color: theme.textStrong; font.pixelSize: 13; font.weight: Font.DemiBold }
                Rectangle {
                    Layout.preferredWidth: 180
                    height: 4; radius: 2; color: Qt.alpha(theme.text, 0.1)
                    Rectangle { width: parent.width * page.reviewed / Math.max(1, page.total); height: 4; radius: 2; color: theme.accent; Behavior on width { NumberAnimation { duration: 200 } } }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // ---- the card ----
            ColumnLayout {
                visible: !!page.card
                anchors.centerIn: parent
                width: Math.min(parent.width, 680)
                spacing: 18

                Panel {
                    id: cardPanel
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(300, cardCol.implicitHeight + 64)
                    readonly property color tint: page.card ? Style.tint(theme, page.card.domain || "Other") : theme.accent
                    radius: Math.max(12, theme.radius)
                    border.color: Qt.alpha(cardPanel.tint, 0.4)
                    ColumnLayout {
                        id: cardCol
                        x: 36; y: 34
                        width: parent.width - 72
                        spacing: 18
                        RowLayout {
                            spacing: 8
                            Icon { glyph: page.card ? Style.glyph(page.card.domain || "Other") : ""; color: cardPanel.tint; size: 12 }
                            Text { text: page.card ? page.card.subject : ""; color: theme.textMuted; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            text: page.card ? page.card.front : ""
                            color: theme.textStrong
                            font.pixelSize: 24
                            font.weight: Font.Bold
                            lineHeight: 1.2
                            Layout.topMargin: 20
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 10
                            height: 1
                            color: Qt.alpha(theme.border, 0.7)
                            opacity: page.revealed ? 1 : 0
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            text: page.card ? page.card.back : ""
                            color: theme.text
                            font.pixelSize: 17
                            lineHeight: 1.35
                            opacity: page.revealed ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                        }
                        Item { Layout.preferredHeight: 10 }
                    }
                }

                // Before the answer: one big button.
                FlatButton {
                    visible: !page.revealed
                    Layout.alignment: Qt.AlignHCenter
                    kind: "primary"
                    glyph: ""
                    text: qsTr("Show answer")
                    shortcutHint: "Space"
                    onClicked: page.reveal()
                }
                // After: four ratings, each with when the card comes back.
                RowLayout {
                    visible: page.revealed
                    Layout.fillWidth: true
                    spacing: 10
                    Repeater {
                        model: [[1, qsTr("Again"), theme.red], [2, qsTr("Hard"), theme.orange], [3, qsTr("Good"), theme.green], [4, qsTr("Easy"), theme.cyan]]
                        AbstractButton {
                            id: rateButton
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 62
                            hoverEnabled: true
                            focusPolicy: Qt.TabFocus
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData[1] + ", " + page.when(page.intervals[String(modelData[0])])
                            onClicked: page.rate(modelData[0])
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            background: Rectangle {
                                radius: Math.max(8, theme.radius)
                                color: rateButton.down ? Style.wash(theme, modelData[2], 0.25) : rateButton.hovered ? Style.wash(theme, modelData[2], 0.16) : Style.wash(theme, modelData[2], 0.08)
                                border.width: modelData[0] === 3 || rateButton.visualFocus ? 1 : 0
                                border.color: Qt.alpha(modelData[2], 0.55)
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }
                            contentItem: ColumnLayout {
                                spacing: 2
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 6
                                    Text { text: modelData[1]; color: modelData[2]; font.pixelSize: 14; font.weight: Font.Bold }
                                    Text { text: String(modelData[0]); color: theme.textMuted; font.pixelSize: 10; font.family: theme.monoFont }
                                }
                                Text { Layout.alignment: Qt.AlignHCenter; text: page.when(page.intervals[String(modelData[0])]); color: theme.textMuted; font.pixelSize: 11 }
                            }
                        }
                    }
                }
            }

            // ---- nothing due ----
            ColumnLayout {
                visible: !page.card
                anchors.centerIn: parent
                spacing: 12
                IconWell { Layout.alignment: Qt.AlignHCenter; glyph: ""; tint: theme.green; size: 72 }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: page.reviewed > 0 ? qsTr("All done for now: %n cards reviewed.", "", page.reviewed) : qsTr("You're all caught up")
                    color: theme.textStrong
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("New cards arrive as you accept subjects and pass tiers.")
                    color: theme.textMuted
                    font.pixelSize: 13
                }
            }
        }
    }
}
