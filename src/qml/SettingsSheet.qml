import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// The API key, study goals, reminders and your data, in grouped cards.
Sheet {
    id: sheet
    title: qsTr("Settings")
    preferredWidth: 680
    readonly property var usage: { backend.revision; return opened ? backend.aiUsage() : ({}) }
    onOpened: keyField.text = ""

    component Section: Panel {
        id: section
        property string heading
        property string glyph
        property color tint: theme.accent
        default property alias content: inner.data
        Layout.fillWidth: true
        Layout.preferredHeight: sectionCol.implicitHeight + 40
        ColumnLayout {
            id: sectionCol
            x: 20; y: 20
            width: parent.width - 40
            spacing: 14
            RowLayout {
                spacing: 10
                IconWell { glyph: section.glyph; tint: section.tint; size: 28 }
                Text { text: section.heading; color: theme.textStrong; font.pixelSize: 15; font.weight: Font.DemiBold }
            }
            ColumnLayout { id: inner; Layout.fillWidth: true; spacing: 12 }
        }
    }

    component Field: RowLayout {
        property string label
        property string hint
        default property alias control: holder.data
        Layout.fillWidth: true
        spacing: 12
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text { text: parent.parent.label; color: theme.textStrong; font.pixelSize: 13 }
            Text { visible: text !== ""; text: parent.parent.hint; color: theme.textMuted; font.pixelSize: 12; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
        RowLayout { id: holder; spacing: 6 }
    }

    // ---- Claude ----
    Section {
        heading: qsTr("Claude")
        glyph: ""
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle { width: 8; height: 8; radius: 4; color: ai.keyStored ? theme.green : theme.orange }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: theme.text
                font.pixelSize: 13
                text: ai.keyStored ? qsTr("Connected. The key is in your desktop keyring, for Primer only.") : qsTr("Not connected yet.")
            }
            FlatButton { visible: ai.keyStored; kind: "danger"; compact: true; text: qsTr("Remove key"); onClicked: { ai.removeKey(); root.toast(qsTr("Key removed."), false) } }
        }
        Text {
            visible: !ai.keyStored
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: theme.textMuted
            font.pixelSize: 12
            lineHeight: 1.3
            text: qsTr("Create a key just for Primer at console.anthropic.com (Settings → API keys), ideally in its own workspace with a monthly spend limit. Primer never reads ANTHROPIC_API_KEY or any other tool's key.")
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            InputBox {
                id: keyField
                Layout.fillWidth: true
                mono: true
                placeholder: ai.keyStored ? qsTr("Paste a new key to replace it") : qsTr("sk-ant-…")
                input.echoMode: TextInput.Password
                onAccepted: saveKey.clicked()
            }
            FlatButton {
                id: saveKey
                kind: "primary"
                text: qsTr("Save key")
                enabled: keyField.text.trim() !== ""
                onClicked: {
                    if (ai.saveKey(keyField.text)) { keyField.text = ""; root.toast(qsTr("Key saved to the keyring."), false) }
                    else root.toast(qsTr("That doesn't look like an Anthropic key (sk-ant-…), or the keyring refused it."), true)
                }
            }
        }
        // This month's use.
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [
                    [qsTr("Requests"), String(sheet.usage.requests || 0)],
                    [qsTr("Web searches"), String(sheet.usage.searches || 0)],
                    [qsTr("Est. cost (US$)"), (sheet.usage.cost || 0).toFixed(2)]
                ]
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 58
                    radius: Math.max(6, theme.radius)
                    color: Qt.alpha(theme.text, 0.04)
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 2
                        Text { text: modelData[0]; color: theme.textMuted; font.pixelSize: 11 }
                        Text { text: modelData[1]; color: theme.textStrong; font.pixelSize: 17; font.weight: Font.Bold }
                    }
                }
            }
        }
        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.textMuted; font.pixelSize: 11; text: qsTr("This month, at Opus 5.5 list prices. The Anthropic Console shows the real bill.") }
        Toggle {
            Layout.fillWidth: true
            text: qsTr("Build captures automatically")
            description: qsTr("Off: captures wait in the inbox until you press Build.")
            on: backend.autoBuild
            onFlipped: (v) => backend.autoBuild = v
        }
    }

    // ---- Study ----
    Section {
        heading: qsTr("Study")
        glyph: ""
        tint: theme.green
        Field {
            label: qsTr("Daily goal")
            hint: qsTr("Minutes of focused study a day")
            SpinBox { from: 5; to: 480; stepSize: 5; value: backend.dailyGoal; editable: true; onValueModified: backend.dailyGoal = value }
        }
        Field {
            label: qsTr("Focus session")
            hint: qsTr("Length of each timed session, in minutes")
            SpinBox { from: 5; to: 90; stepSize: 5; value: backend.focusMinutes; editable: true; onValueModified: backend.focusMinutes = value }
        }
        Field {
            label: qsTr("Morning reminder")
            hint: qsTr("Cards due, your inbox and yesterday's minutes")
            SpinBox {
                from: -1; to: 23; value: backend.remindHour
                textFromValue: (v) => v < 0 ? qsTr("Off") : String(v).padStart(2, "0") + ":00"
                valueFromText: (t) => t === qsTr("Off") ? -1 : parseInt(t)
                onValueModified: backend.remindHour = value
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: remindHint.implicitHeight + 20
            radius: Math.max(6, theme.radius)
            color: Qt.alpha(theme.text, 0.04)
            Text {
                id: remindHint
                x: 12; y: 10
                width: parent.width - 24
                wrapMode: Text.Wrap
                color: theme.textMuted
                font.pixelSize: 12
                lineHeight: 1.3
                textFormat: Text.StyledText
                text: qsTr("To get the reminder when Primer is closed, run once in a terminal:<br><tt>systemctl --user enable --now primer-remind.timer</tt>")
            }
        }
    }

    // ---- Data ----
    Section {
        heading: qsTr("Your data")
        glyph: ""
        tint: theme.cyan
        Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: theme.text
            font.pixelSize: 13
            lineHeight: 1.3
            text: qsTr("Everything is stored on this computer. Only non-sensitive terms, their context and your written test answers are sent to Claude.")
        }
        Text { Layout.fillWidth: true; elide: Text.ElideMiddle; color: theme.textMuted; font.pixelSize: 12; font.family: theme.monoFont; text: backend.dataDirectory }
    }

    footer: [
        Text { text: qsTr("Primer %1").arg(appVersion); color: theme.textMuted; font.pixelSize: 11 },
        Item { Layout.fillWidth: true },
        FlatButton { kind: "primary"; text: qsTr("Done"); onClicked: sheet.close() }
    ]
}
