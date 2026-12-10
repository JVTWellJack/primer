import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// A tier test, one question at a time. 80% passes the tier and moves the
// subject up. Multiple choice is marked on this computer; written answers
// are marked by the AI model, or by you against the model answer when the subject
// is sensitive or there's no API key.
Sheet {
    id: sheet
    preferredWidth: 760
    property int subjectId: 0
    property int tier: 1
    property string subjectTitle: ""
    property var questions: []
    property var responses: []
    property int current: 0
    property string token: ""
    property string stage: "answering"     // answering, marking, selfmark, result
    property var result: ({})
    property var selfScores: ({})
    readonly property var q: questions[current] || ({})
    readonly property int answered: responses.filter(r => String(r).trim() !== "").length
    readonly property bool last: current === questions.length - 1

    title: qsTr("%1 test").arg(backend.tierNames()[tier - 1] || "")
    subtitle: subjectTitle
    closePolicy: stage === "marking" ? Popup.NoAutoClose : Popup.CloseOnEscape

    function begin(id, t) {
        subjectId = id
        tier = t
        subjectTitle = backend.subject(id).title || ""
        questions = backend.startTest(id, t)
        responses = questions.map(() => "")
        current = 0
        result = ({})
        selfScores = ({})
        stage = "answering"
        open()
    }
    // The written-answer box keeps its own text once typed in, so moving
    // between questions loads each answer by hand.
    onCurrentChanged: {
        written.text = q.kind === "short" ? (responses[current] || "") : ""
        if (q.kind === "short") written.edit.forceActiveFocus()
    }

    function setResponse(value) {
        const r = responses.slice()
        r[current] = value
        responses = r
    }
    function next() {
        if (stage !== "answering") return
        if (!last) current += 1
        else submit()
    }
    function submit() {
        stage = "marking"
        token = backend.submitTest(subjectId, tier, responses)
    }

    // Keys while answering: 1-4 pick a choice, Enter moves on.
    Shortcut { sequences: ["1", "A"]; enabled: sheet.opened && sheet.stage === "answering" && sheet.q.kind === "choice" && !root.typing; onActivated: sheet.setResponse(sheet.q.options[0]) }
    Shortcut { sequences: ["2", "B"]; enabled: sheet.opened && sheet.stage === "answering" && sheet.q.kind === "choice" && !root.typing; onActivated: sheet.setResponse(sheet.q.options[1]) }
    Shortcut { sequences: ["3", "C"]; enabled: sheet.opened && sheet.stage === "answering" && sheet.q.kind === "choice" && !root.typing; onActivated: sheet.setResponse(sheet.q.options[2]) }
    Shortcut { sequences: ["4", "D"]; enabled: sheet.opened && sheet.stage === "answering" && sheet.q.kind === "choice" && !root.typing; onActivated: sheet.setResponse(sheet.q.options[3]) }
    Shortcut { sequences: ["Return", "Enter"]; enabled: sheet.opened && sheet.stage === "answering" && sheet.q.kind === "choice"; onActivated: sheet.next() }
    Shortcut { sequence: "Ctrl+Return"; enabled: sheet.opened && sheet.stage === "answering"; onActivated: sheet.next() }

    Connections {
        target: backend
        function onTestMarked(token, r) {
            if (token !== sheet.token) return
            sheet.result = r
            sheet.stage = r.selfMark ? "selfmark" : "result"
            if (r.error) root.toast(r.error, true)
        }
    }

    // ---------------------------------------------------------- answering
    ColumnLayout {
        visible: sheet.stage === "answering" && sheet.questions.length > 0
        Layout.fillWidth: true
        spacing: 18

        // Progress: one segment per question.
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: sheet.questions.length
                Rectangle {
                    Layout.fillWidth: true
                    height: 4
                    radius: 2
                    color: index === sheet.current ? theme.accent
                         : String(sheet.responses[index]).trim() !== "" ? Qt.alpha(theme.accent, 0.45) : Qt.alpha(theme.text, 0.12)
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: sheet.current = index }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: qsTr("Question %1 of %2").arg(sheet.current + 1).arg(sheet.questions.length)
                color: theme.textMuted
                font.pixelSize: 12
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            Tag { text: sheet.q.kind === "short" ? qsTr("Written answer") : qsTr("Multiple choice"); tint: sheet.q.kind === "short" ? theme.magenta : theme.cyan }
        }
        Text {
            Layout.fillWidth: true
            text: sheet.q.prompt || ""
            color: theme.textStrong
            font.pixelSize: 19
            font.weight: Font.DemiBold
            lineHeight: 1.3
            wrapMode: Text.Wrap
        }

        // Choices as cards with letter keys.
        ColumnLayout {
            visible: sheet.q.kind === "choice"
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: sheet.q.kind === "choice" ? sheet.q.options : []
                AbstractButton {
                    id: option
                    readonly property bool chosen: sheet.responses[sheet.current] === modelData
                    Layout.fillWidth: true
                    implicitHeight: Math.max(52, optText.implicitHeight + 26)
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    Accessible.role: Accessible.RadioButton
                    Accessible.checkable: true
                    Accessible.checked: chosen
                    Accessible.name: modelData
                    onClicked: sheet.setResponse(modelData)
                    Keys.onSpacePressed: sheet.setResponse(modelData)
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    background: Rectangle {
                        radius: Math.max(8, theme.radius)
                        color: option.chosen ? Style.wash(theme, theme.accent, 0.14) : option.hovered ? Qt.alpha(theme.text, 0.05) : Qt.alpha(theme.text, 0.02)
                        border.width: option.chosen || option.visualFocus ? 2 : 1
                        border.color: option.chosen || option.visualFocus ? theme.accent : Qt.alpha(theme.border, 0.9)
                        Behavior on color { ColorAnimation { duration: 100 } }
                    }
                    contentItem: RowLayout {
                        spacing: 14
                        Rectangle {
                            Layout.leftMargin: 14
                            width: 26; height: 26
                            radius: Math.min(6, Math.max(4, theme.radius))
                            color: option.chosen ? theme.accent : Qt.alpha(theme.text, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: "ABCD".charAt(index)
                                color: option.chosen ? theme.accentForeground : theme.textMuted
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                        }
                        Text {
                            id: optText
                            Layout.fillWidth: true
                            Layout.rightMargin: 14
                            text: modelData
                            color: option.chosen ? theme.textStrong : theme.text
                            font.pixelSize: 14
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }

        // Written answer.
        ColumnLayout {
            visible: sheet.q.kind === "short"
            Layout.fillWidth: true
            spacing: 6
            TextBox {
                id: written
                Layout.fillWidth: true
                minimumHeight: 150
                placeholder: qsTr("Answer in your own words. A few sentences is plenty.")
                onEdited: sheet.setResponse(text)
            }
            Text { text: qsTr("Ctrl+Enter for the next question"); color: theme.textMuted; font.pixelSize: 11 }
        }
    }

    // ------------------------------------------------------------ marking
    ColumnLayout {
        visible: sheet.stage === "marking"
        Layout.fillWidth: true
        Layout.topMargin: 30
        Layout.bottomMargin: 30
        spacing: 14
        BusyIndicator { Layout.alignment: Qt.AlignHCenter; running: sheet.stage === "marking" }
        Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("Marking your answers…"); color: theme.textStrong; font.pixelSize: 16; font.weight: Font.DemiBold }
        Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("%1 is reading your written answers. This can take a little while.").arg(ai.name); color: theme.textMuted; font.pixelSize: 13 }
    }

    // ---------------------------------------------------------- self-mark
    Text {
        visible: sheet.stage === "selfmark"
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: theme.text
        font.pixelSize: 13
        text: qsTr("Compare each written answer with the model answer and be honest: tick the ones that cover the key points.")
    }
    Repeater {
        model: sheet.stage === "selfmark" ? (sheet.result.items || []).filter(i => i.kind === "short" && i.score === undefined) : []
        Panel {
            Layout.fillWidth: true
            Layout.preferredHeight: selfCol.implicitHeight + 36
            ColumnLayout {
                id: selfCol
                x: 18; y: 18
                width: parent.width - 36
                spacing: 8
                Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.textStrong; font.pixelSize: 14; font.weight: Font.DemiBold; text: modelData.prompt }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 14
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
                        spacing: 4
                        Caption { text: qsTr("Your answer") }
                        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.text; font.pixelSize: 13; lineHeight: 1.3; text: modelData.response || qsTr("(blank)") }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
                        spacing: 4
                        Caption { text: qsTr("Model answer") }
                        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.text; font.pixelSize: 13; lineHeight: 1.3; text: modelData.answer }
                    }
                }
                Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.textMuted; font.pixelSize: 12; text: qsTr("Look for: %1").arg(modelData.marking) }
                Toggle {
                    Layout.fillWidth: true
                    text: qsTr("My answer covers these points")
                    on: !!sheet.selfScores[modelData.index]
                    onFlipped: (v) => { const s = Object.assign({}, sheet.selfScores); s[modelData.index] = v ? 1 : 0; sheet.selfScores = s }
                }
            }
        }
    }

    // ------------------------------------------------------------- result
    ColumnLayout {
        visible: sheet.stage === "result"
        Layout.fillWidth: true
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 22
            ScoreRing {
                score: sheet.result.score || 0
                passed: !!sheet.result.passed
                size: 108
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: sheet.result.passed ? ((sheet.result.newTier || 0) > 5 && sheet.result.movedUp ? qsTr("All five tiers passed")
                                                 : sheet.result.movedUp ? qsTr("Tier passed") : qsTr("Passed"))
                                              : qsTr("Not quite yet")
                    color: theme.textStrong
                    font.pixelSize: 22
                    font.weight: Font.Bold
                }
                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: theme.text
                    font.pixelSize: 14
                    lineHeight: 1.3
                    text: !sheet.result.passed ? qsTr("You need 80% to pass. Go through the feedback below, revisit the notes, and try again when you're ready.")
                        : sheet.result.movedUp && (sheet.result.newTier || 0) <= 5 ? qsTr("You've unlocked %1. New flashcards for this subject join your reviews as you go.").arg(backend.tierNames()[(sheet.result.newTier || 1) - 1])
                        : sheet.result.movedUp ? qsTr("You can explain it, test it and advise on it. That's the whole ladder.")
                        : qsTr("Good practice. Retakes don't change your progress.")
                }
            }
        }

        Caption { text: qsTr("Your answers") }
        Repeater {
            model: sheet.stage === "result" ? (sheet.result.items || []) : []
            Rectangle {
                readonly property real score: modelData.score || 0
                readonly property color tint: score >= 0.99 ? theme.green : score > 0 ? theme.orange : theme.red
                Layout.fillWidth: true
                implicitHeight: fb.implicitHeight + 28
                radius: Math.max(6, theme.radius)
                color: Style.wash(theme, tint, 0.07)
                Rectangle { width: 3; height: parent.height; radius: 2; color: parent.tint }
                ColumnLayout {
                    id: fb
                    x: 18; y: 14
                    width: parent.width - 32
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Icon { glyph: parent.parent.parent.score >= 0.99 ? "" : parent.parent.parent.score > 0 ? "" : ""; size: 12; color: parent.parent.parent.tint; Layout.alignment: Qt.AlignTop; Layout.topMargin: 2 }
                        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.textStrong; font.pixelSize: 14; font.weight: Font.DemiBold; text: (index + 1) + ".  " + modelData.prompt }
                        Text { visible: modelData.kind === "short"; text: Math.round(parent.parent.parent.score * 100) + "%"; color: parent.parent.parent.tint; font.pixelSize: 12; font.weight: Font.Bold }
                    }
                    Text { Layout.fillWidth: true; Layout.leftMargin: 22; wrapMode: Text.Wrap; color: theme.textMuted; font.pixelSize: 13; text: qsTr("You answered: %1").arg(modelData.response || qsTr("(blank)")) }
                    Text { visible: modelData.kind === "choice" && parent.parent.score < 1; Layout.fillWidth: true; Layout.leftMargin: 22; wrapMode: Text.Wrap; color: theme.text; font.pixelSize: 13; text: qsTr("Correct answer: %1").arg(modelData.answer) }
                    Text { visible: (modelData.feedback || "") !== ""; Layout.fillWidth: true; Layout.leftMargin: 22; wrapMode: Text.Wrap; color: theme.text; font.pixelSize: 13; lineHeight: 1.3; text: modelData.feedback || "" }
                }
            }
        }
    }

    // ------------------------------------------------------------- footer
    footer: [
        FlatButton {
            visible: sheet.stage !== "marking"
            kind: "ghost"
            text: sheet.stage === "result" ? qsTr("Close") : qsTr("Cancel")
            onClicked: sheet.close()
        },
        Item { Layout.fillWidth: true },
        Text {
            visible: sheet.stage === "answering"
            text: qsTr("%1 of %2 answered").arg(sheet.answered).arg(sheet.questions.length)
            color: theme.textMuted
            font.pixelSize: 12
            Layout.rightMargin: 6
        },
        FlatButton {
            visible: sheet.stage === "answering" && sheet.current > 0
            glyph: ""
            text: qsTr("Back")
            onClicked: sheet.current -= 1
        },
        FlatButton {
            visible: sheet.stage === "answering"
            kind: "primary"
            glyph: sheet.last ? "" : ""
            text: sheet.last ? qsTr("Submit") : qsTr("Next")
            shortcutHint: sheet.q.kind === "short" ? "Ctrl+Enter" : "Enter"
            enabled: sheet.questions.length > 0
            onClicked: sheet.next()
        },
        FlatButton {
            visible: sheet.stage === "selfmark"
            kind: "primary"
            text: qsTr("See my score")
            onClicked: backend.finishSelfMarked(sheet.token, sheet.selfScores)
        },
        FlatButton {
            visible: sheet.stage === "result" && !sheet.result.passed
            kind: "primary"
            glyph: ""
            text: qsTr("Try again")
            onClicked: sheet.begin(sheet.subjectId, sheet.tier)
        },
        FlatButton {
            visible: sheet.stage === "result" && !!sheet.result.movedUp && (sheet.result.newTier || 0) <= 5
            kind: "primary"
            glyph: ""
            text: qsTr("Start %1").arg(backend.tierNames()[(sheet.result.newTier || 1) - 1] || "")
            onClicked: { root.currentTier = sheet.result.newTier; sheet.close() }
        }
    ]
}
