import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// One subject: a header, the five tiers as a stepper, then the selected
// tier's material in a reading column beside a rail with the tier test,
// resources and flashcards.
ScrollView {
    id: page
    property int subjectId: 0
    contentWidth: availableWidth
    clip: true
    readonly property var s: { backend.revision; return backend.subject(subjectId) }
    readonly property var tier: (s.tiers || [])[root.currentTier - 1] || ({})
    readonly property int reached: Math.min(6, s.tier || 1)          // the tier being worked on
    readonly property bool isDraft: s.status === "draft"
    readonly property bool tierPassed: root.currentTier < reached
    readonly property bool tierCurrent: root.currentTier === reached
    readonly property bool tierLocked: root.currentTier > reached
    readonly property bool canTest: !s.blank && !tierLocked && (tier.questions || 0) > 0 && !isDraft
    readonly property color areaTint: Style.tint(theme, s.domain || "Other")
    readonly property bool wide: availableWidth > 980

    Shortcut { sequence: "Left"; enabled: !root.typing && !root.sheetOpen; onActivated: root.currentTier = Math.max(1, root.currentTier - 1) }
    Shortcut { sequence: "Right"; enabled: !root.typing && !root.sheetOpen; onActivated: root.currentTier = Math.min(5, root.currentTier + 1) }
    Shortcut { sequence: "T"; enabled: !root.typing && !root.sheetOpen && page.canTest; onActivated: testSheet.begin(page.subjectId, root.currentTier) }
    Shortcut { sequence: "Esc"; enabled: !root.sheetOpen; onActivated: root.show(page.isDraft ? "inbox" : "subjects") }

    ColumnLayout {
        width: Math.min(page.availableWidth - 80, 1180)
        x: Math.max(40, (page.availableWidth - width) / 2)
        y: 28
        spacing: 20

        // ---- breadcrumb and actions ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            FlatButton { kind: "ghost"; compact: true; glyph: ""; text: page.isDraft ? qsTr("Inbox") : qsTr("Subjects"); onClicked: root.show(page.isDraft ? "inbox" : "subjects") }
            Icon { glyph: ""; size: 9; color: theme.textMuted }
            Text { text: page.s.domain || ""; color: theme.textMuted; font.pixelSize: 12; Layout.leftMargin: 6 }
            Item { Layout.fillWidth: true }
            FlatButton {
                kind: "ghost"; compact: true
                glyph: page.s.sensitive ? "" : ""
                text: page.s.sensitive ? qsTr("Sensitive") : qsTr("Mark sensitive")
                ToolTip.text: page.s.sensitive ? qsTr("Never sent to the AI model. Click to unmark.") : qsTr("Nothing from a sensitive subject is sent to the AI model")
                onClicked: backend.setSensitive(page.subjectId, !page.s.sensitive)
            }
            FlatButton {
                visible: !page.isDraft
                kind: "ghost"; compact: true
                glyph: page.s.status === "archived" ? "" : ""
                text: page.s.status === "archived" ? qsTr("Restore") : qsTr("Archive")
                ToolTip.text: page.s.status === "archived" ? "" : qsTr("Hides it; its history stays in your record")
                onClicked: page.s.status === "archived" ? backend.restore(page.subjectId) : (backend.archive(page.subjectId), root.show("subjects"))
            }
        }

        // ---- draft banner ----
        Panel {
            visible: page.isDraft
            Layout.fillWidth: true
            Layout.preferredHeight: draftRow.implicitHeight + 28
            color: Style.wash(theme, theme.accent, 0.1)
            border.color: Qt.alpha(theme.accent, 0.5)
            RowLayout {
                id: draftRow
                anchors.fill: parent
                anchors.margins: 14
                anchors.leftMargin: 18
                spacing: 14
                IconWell { glyph: ""; size: 32 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { text: qsTr("Draft preview"); color: theme.textStrong; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.text; font.pixelSize: 13; text: qsTr("%1 built this from your capture. Look it over, then start learning, or discard it from the inbox.").arg(ai.name) }
                }
                FlatButton { kind: "primary"; glyph: ""; text: qsTr("Start learning"); onClicked: backend.acceptDraft(page.s.capture_id) }
            }
        }

        // ---- header ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 20
            IconWell { Layout.alignment: Qt.AlignTop; glyph: Style.glyph(page.s.domain || "Other"); tint: page.areaTint; size: 64 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { text: page.s.title || ""; color: theme.textStrong; font.pixelSize: 30; font.weight: Font.Bold; wrapMode: Text.Wrap; Layout.fillWidth: true }
                Text { visible: text !== ""; text: page.s.one_liner || ""; color: theme.text; font.pixelSize: 15; lineHeight: 1.3; wrapMode: Text.Wrap; Layout.fillWidth: true; Layout.maximumWidth: 820 }
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 6
                    Tag { visible: (page.s.domain || "") !== ""; text: page.s.domain || ""; tint: page.areaTint; glyph: Style.glyph(page.s.domain || "Other") }
                    Repeater { model: page.s.aka || []; Tag { text: modelData; tint: theme.textMuted; filled: false } }
                    Tag { visible: !!page.s.sensitive; text: qsTr("Sensitive"); tint: theme.orange; glyph: "" }
                    Tag { visible: (page.s.prerequisites || []).length > 0; text: qsTr("Builds on %1").arg((page.s.prerequisites || []).join(", ")); tint: theme.textMuted; filled: false; glyph: "" }
                }
            }
            // Overall progress at a glance.
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 4
                Text {
                    Layout.alignment: Qt.AlignRight
                    text: page.s.complete ? qsTr("Complete") : qsTr("%1 of 5 passed").arg(page.reached - 1)
                    color: page.s.complete ? theme.green : theme.textStrong
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Text { Layout.alignment: Qt.AlignRight; text: qsTr("%1 min studied").arg(page.s.minutes || 0); color: theme.textMuted; font.pixelSize: 12 }
            }
        }

        // ---- the five tiers ----
        TierStepper {
            Layout.fillWidth: true
            reached: page.reached
            selected: root.currentTier
            onPicked: (n) => root.currentTier = n
        }

        // ---- reading column and rail ----
        GridLayout {
            Layout.fillWidth: true
            columns: page.wide ? 2 : 1
            columnSpacing: 24
            rowSpacing: 20

            // Reading column.
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 20

                Panel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: reading.implicitHeight + 64
                    ColumnLayout {
                        id: reading
                        x: 32
                        y: 30
                        width: parent.width - 64
                        spacing: 18

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: qsTr("Tier %1 · %2").arg(root.currentTier).arg(backend.tierNames()[root.currentTier - 1]).toUpperCase()
                                color: page.tierPassed ? theme.green : theme.accent
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.letterSpacing: 0.8
                            }
                            Text {
                                Layout.fillWidth: true
                                text: page.tier.goal || qsTr("Write your own notes for this tier.")
                                color: theme.textStrong
                                font.pixelSize: 19
                                font.weight: Font.DemiBold
                                lineHeight: 1.25
                                wrapMode: Text.Wrap
                            }
                            Text {
                                visible: page.tierLocked && !page.s.blank
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                text: qsTr("Reading ahead. The test opens once you pass %1.").arg(backend.tierNames()[Math.min(4, page.reached - 1)])
                                color: theme.textMuted
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(theme.border, 0.6); visible: (page.tier.material || "") !== "" }
                        NotesView {
                            visible: (page.tier.material || "") !== ""
                            Layout.fillWidth: true
                            Layout.maximumWidth: 760
                            markdown: page.tier.material || ""
                        }
                    }
                }

                // Your own notes.
                Panel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: notesCol.implicitHeight + 40
                    ColumnLayout {
                        id: notesCol
                        x: 20; y: 20
                        width: parent.width - 40
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            IconWell { glyph: ""; size: 26 }
                            Text { text: qsTr("Your notes"); color: theme.textStrong; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true; Layout.leftMargin: 4 }
                            Text { id: savedLabel; text: qsTr("Saved"); color: theme.textMuted; font.pixelSize: 11; opacity: 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
                        }
                        TextBox {
                            id: notes
                            property int forTier: 0
                            Component.onCompleted: forTier = root.currentTier
                            Layout.fillWidth: true
                            minimumHeight: 120
                            placeholder: qsTr("Explain it in your own words. Writing it down is the best test of understanding. Saved as you type.")
                            text: page.tier.notes || ""
                            onEdited: saveNotes.restart()
                            Timer {
                                id: saveNotes
                                interval: 800
                                onTriggered: { backend.saveNotes(page.subjectId, notes.forTier, notes.text); savedLabel.opacity = 1; hideSaved.restart() }
                            }
                            Timer { id: hideSaved; interval: 1500; onTriggered: savedLabel.opacity = 0 }
                            // Typing breaks the text binding, so a tier switch loads the
                            // new tier's notes by hand, saving any edit still pending first.
                            Connections {
                                target: root
                                function onCurrentTierChanged() {
                                    if (saveNotes.running) { saveNotes.stop(); backend.saveNotes(page.subjectId, notes.forTier, notes.text) }
                                    notes.forTier = root.currentTier
                                    notes.text = page.tier.notes || ""
                                }
                            }
                            Component.onDestruction: if (saveNotes.running) backend.saveNotes(page.subjectId, notes.forTier, notes.text)
                        }
                    }
                }
            }

            // Rail.
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: page.wide ? 320 : -1
                Layout.maximumWidth: page.wide ? 320 : 100000
                Layout.fillWidth: !page.wide
                spacing: 16

                // The tier test.
                Panel {
                    id: testCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: testCol.implicitHeight + 40
                    border.color: page.tierCurrent && page.canTest ? Qt.alpha(theme.accent, 0.55) : Qt.alpha(theme.border, 0.7)
                    readonly property var attempts: page.tier.attempts || []
                    readonly property real best: attempts.reduce((m, a) => Math.max(m, a.score), 0)
                    ColumnLayout {
                        id: testCol
                        x: 20; y: 20
                        width: parent.width - 40
                        spacing: 12
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            IconWell {
                                glyph: page.tierPassed ? "" : page.tierLocked ? "" : ""
                                tint: page.tierPassed ? theme.green : page.tierLocked ? theme.textMuted : theme.accent
                                size: 38
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text { text: page.s.blank ? qsTr("Tier check-off") : qsTr("Tier test"); color: theme.textStrong; font.pixelSize: 15; font.weight: Font.DemiBold }
                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    color: page.tierPassed ? theme.green : theme.textMuted
                                    font.pixelSize: 12
                                    text: page.tierPassed ? qsTr("Passed") + (testCard.best > 0 && !page.s.blank ? qsTr(" · best %1%").arg(Math.round(testCard.best)) : "")
                                        : page.tierLocked ? qsTr("Opens after %1").arg(backend.tierNames()[Math.min(4, page.reached - 1)])
                                        : page.s.blank ? qsTr("Mark it done when you're confident")
                                        : qsTr("%n questions · 80% to pass", "", page.tier.questions || 0)
                                }
                            }
                        }
                        FlatButton {
                            visible: page.canTest
                            Layout.fillWidth: true
                            kind: page.tierCurrent ? "primary" : "secondary"
                            glyph: page.tierCurrent ? "" : ""
                            text: page.tierCurrent ? (testCard.attempts.length ? qsTr("Try again") : qsTr("Take the test")) : qsTr("Retake for practice")
                            shortcutHint: "T"
                            onClicked: testSheet.begin(page.subjectId, root.currentTier)
                        }
                        FlatButton {
                            visible: !!page.s.blank && page.tierCurrent && !page.s.complete
                            Layout.fillWidth: true
                            kind: "primary"
                            glyph: ""
                            text: qsTr("Mark tier done")
                            onClicked: backend.completeTierByHand(page.subjectId)
                        }
                        // Recent attempts as small score chips.
                        Flow {
                            visible: testCard.attempts.length > 0 && !page.s.blank
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: testCard.attempts.slice(0, 5)
                                Tag {
                                    text: Math.round(modelData.score) + "%  ·  " + Qt.formatDate(new Date(modelData.taken), "d MMM")
                                    tint: modelData.passed ? theme.green : theme.orange
                                }
                            }
                        }
                    }
                }

                // Resources.
                Panel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: resCol.implicitHeight + 40
                    ColumnLayout {
                        id: resCol
                        x: 20; y: 20
                        width: parent.width - 40
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: qsTr("Watch and read"); color: theme.textStrong; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Text { text: String((page.tier.resources || []).length); color: theme.textMuted; font.pixelSize: 12 }
                        }
                        Repeater {
                            model: page.tier.resources || []
                            ResourceRow { Layout.fillWidth: true; resource: modelData }
                        }
                        Text {
                            visible: (page.tier.resources || []).length === 0
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: qsTr("Nothing for this tier yet. Add a video, article or document you found useful.")
                            color: theme.textMuted
                            font.pixelSize: 12
                        }
                        FlatButton {
                            id: addToggle
                            visible: !addForm.visible
                            kind: "ghost"
                            compact: true
                            glyph: ""
                            text: qsTr("Add a link")
                            onClicked: { addForm.visible = true; resUrl.input.forceActiveFocus() }
                        }
                        ColumnLayout {
                            id: addForm
                            visible: false
                            Layout.fillWidth: true
                            spacing: 6
                            InputBox { id: resUrl; Layout.fillWidth: true; placeholder: qsTr("https://… or a file path"); onAccepted: addRes.clicked() }
                            InputBox { id: resTitle; Layout.fillWidth: true; placeholder: qsTr("Title (optional)"); onAccepted: addRes.clicked() }
                            RowLayout {
                                Layout.fillWidth: true
                                Item { Layout.fillWidth: true }
                                FlatButton { kind: "ghost"; compact: true; text: qsTr("Cancel"); onClicked: { addForm.visible = false; resUrl.text = ""; resTitle.text = "" } }
                                FlatButton {
                                    id: addRes
                                    kind: "primary"
                                    compact: true
                                    text: qsTr("Add")
                                    enabled: resUrl.text.trim() !== ""
                                    onClicked: {
                                        if (backend.addResource(page.subjectId, root.currentTier, resTitle.text, resUrl.text)) { resTitle.text = ""; resUrl.text = ""; addForm.visible = false }
                                        else root.toast(qsTr("That doesn't look like a link."), true)
                                    }
                                }
                            }
                        }
                    }
                }

                // Flashcards.
                Panel {
                    visible: !page.isDraft
                    Layout.fillWidth: true
                    Layout.preferredHeight: cardCol.implicitHeight + 40
                    ColumnLayout {
                        id: cardCol
                        x: 20; y: 20
                        width: parent.width - 40
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: qsTr("Make a flashcard"); color: theme.textStrong; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                            Text { text: qsTr("%n cards", "", page.s.cards || 0); color: theme.textMuted; font.pixelSize: 12; visible: (page.s.cards || 0) > 0 }
                        }
                        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.textMuted; font.pixelSize: 12; text: qsTr("Turn anything you want to remember into a card for your daily review.") }
                        InputBox { id: front; Layout.fillWidth: true; placeholder: qsTr("Question or term") }
                        InputBox { id: back; Layout.fillWidth: true; placeholder: qsTr("Answer"); onAccepted: addCard.clicked() }
                        FlatButton {
                            id: addCard
                            Layout.alignment: Qt.AlignRight
                            compact: true
                            glyph: ""
                            text: qsTr("Add card")
                            enabled: front.text.trim() !== "" && back.text.trim() !== ""
                            onClicked: { backend.addCard(page.subjectId, front.text, back.text); front.text = ""; back.text = ""; root.toast(qsTr("Card added to your reviews."), false) }
                        }
                    }
                }
            }
        }
        Item { Layout.preferredHeight: 30 }
    }
}
