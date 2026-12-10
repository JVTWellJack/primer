import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// The AI model, study goals, reminders and your data, in grouped cards.
Sheet {
    id: sheet
    title: qsTr("Settings")
    preferredWidth: 680
    readonly property var usage: { backend.revision; return opened ? backend.aiUsage() : ({}) }
    onOpened: aiSection.load()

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

    // ---- AI model ----
    Section {
        id: aiSection
        heading: qsTr("AI model")
        glyph: ""
        property var listedModels: []
        readonly property bool needsKey: ai.provider !== "claude-code"
        readonly property var presets: [
            ["Ollama", "http://localhost:11434/v1"], ["LM Studio", "http://localhost:1234/v1"],
            ["llama.cpp", "http://localhost:8080/v1"], ["OpenAI", "https://api.openai.com/v1"],
            ["Gemini", "https://generativelanguage.googleapis.com/v1beta/openai"],
            ["OpenRouter", "https://openrouter.ai/api/v1"], ["Groq", "https://api.groq.com/openai/v1"]
        ]
        function load() { modelField.text = ai.model; urlField.text = ai.baseUrl; keyField.text = ""; listedModels = [] }
        function apply() { ai.configure(ai.provider, modelField.text, ai.provider === "openai" ? urlField.text : ai.baseUrl) }
        Component.onCompleted: load()
        Connections {
            target: ai
            function onConfigChanged() { aiSection.load() }
            function onConnectionTested(ok, message) { testButton.busy = false; root.toast(message, !ok) }
            function onModelsListed(models, error) {
                aiSection.listedModels = models
                if (error !== "") root.toast(error, true)
            }
        }

        // Which kind of provider.
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["anthropic", qsTr("Claude API key")], ["claude-code", qsTr("Claude plan, via Claude Code")],
                        ["openai", qsTr("OpenAI-compatible or local")]]
                FlatButton {
                    compact: true
                    kind: ai.provider === modelData[0] ? "primary" : "secondary"
                    text: modelData[1]
                    onClicked: ai.setProvider(modelData[0])
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle { width: 8; height: 8; radius: 4; color: ai.ready ? theme.green : theme.orange }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: theme.text
                font.pixelSize: 13
                text: ai.provider === "claude-code"
                      ? (ai.claudeCodeFound ? qsTr("Uses the Claude plan you're signed in to in Claude Code. Requests count toward its usage limits.")
                                            : qsTr("Claude Code isn't installed, or Primer can't find it."))
                      : ai.provider === "openai"
                        ? (ai.ready ? qsTr("Using %1.").arg(ai.model) : qsTr("Set the server address and model, then save."))
                        : (ai.keyStored ? qsTr("Connected. The key is in your system keychain, for Primer only.") : qsTr("Not connected yet."))
            }
            FlatButton { visible: aiSection.needsKey && ai.keyStored; kind: "danger"; compact: true; text: qsTr("Remove key"); onClicked: { ai.removeKey(); root.toast(qsTr("Key removed."), false) } }
        }
        Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: theme.textMuted
            font.pixelSize: 12
            lineHeight: 1.3
            text: ai.provider === "anthropic"
                  ? qsTr("Create a key just for Primer at console.anthropic.com (Settings → API keys), ideally in its own workspace with a monthly spend limit. Primer never reads ANTHROPIC_API_KEY or any other tool's key.")
                  : ai.provider === "claude-code"
                    ? qsTr("Install Claude Code from claude.com/claude-code and run `claude` once in a terminal to sign in with your Pro or Max plan. Primer runs it with web search only, so it can't change anything on this computer.")
                    : qsTr("Any server with an OpenAI-style API: a local model in Ollama, LM Studio or llama.cpp, or a hosted one. Local models can't search the web, so they suggest well-known links and Primer checks each one. Small local models may struggle with the long subject format; one of 14B or more works best.")
        }

        // Server, for OpenAI-compatible providers.
        Flow {
            visible: ai.provider === "openai"
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: aiSection.presets
                FlatButton { compact: true; kind: urlField.text === modelData[1] ? "primary" : "ghost"; text: modelData[0]; onClicked: urlField.text = modelData[1] }
            }
        }
        InputBox {
            id: urlField
            visible: ai.provider === "openai"
            Layout.fillWidth: true
            mono: true
            placeholder: qsTr("Server address, e.g. http://localhost:11434/v1")
            onAccepted: aiSection.apply()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            InputBox {
                id: modelField
                Layout.fillWidth: true
                mono: true
                placeholder: ai.provider === "claude-code" ? qsTr("Model: blank for Claude Code's default, or opus, sonnet, haiku")
                           : ai.provider === "openai" ? qsTr("Model, e.g. qwen3:14b or gpt-5") : qsTr("Model, e.g. claude-opus-5-5")
                onAccepted: aiSection.apply()
            }
            FlatButton {
                visible: ai.provider === "openai"
                text: qsTr("List models")
                enabled: urlField.text.trim() !== ""
                onClicked: { aiSection.apply(); ai.listModels() }
            }
            FlatButton {
                kind: "primary"
                text: qsTr("Save")
                enabled: modelField.text.trim() !== ai.model || (ai.provider === "openai" && urlField.text.trim() !== ai.baseUrl)
                onClicked: { aiSection.apply(); root.toast(qsTr("Saved."), false) }
            }
        }
        Flow {
            visible: aiSection.listedModels.length > 0
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: aiSection.listedModels.slice(0, 40)
                FlatButton { compact: true; kind: ai.model === modelData ? "primary" : "ghost"; text: modelData; onClicked: { modelField.text = modelData; aiSection.apply() } }
            }
        }

        // The key, for Claude's API and hosted OpenAI-compatible servers.
        RowLayout {
            visible: aiSection.needsKey
            Layout.fillWidth: true
            spacing: 6
            InputBox {
                id: keyField
                Layout.fillWidth: true
                mono: true
                placeholder: ai.provider === "anthropic" ? (ai.keyStored ? qsTr("Paste a new key to replace it") : qsTr("sk-ant-…"))
                                                         : qsTr("API key, if the server needs one (local ones don't)")
                input.echoMode: TextInput.Password
                onAccepted: saveKey.clicked()
            }
            FlatButton {
                id: saveKey
                text: qsTr("Save key")
                enabled: keyField.text.trim() !== ""
                onClicked: {
                    if (ai.provider === "openai") aiSection.apply()   // the key is kept per server
                    if (ai.saveKey(keyField.text)) { keyField.text = ""; root.toast(qsTr("Key saved to the keychain."), false) }
                    else root.toast(ai.provider === "anthropic" ? qsTr("That doesn't look like an Anthropic key (sk-ant-…), or the keychain refused it.")
                                                                : qsTr("Set a valid server address first, or the keychain refused the key."), true)
                }
            }
        }
        FlatButton {
            id: testButton
            property bool busy: false
            text: busy ? qsTr("Testing…") : qsTr("Test connection")
            enabled: ai.ready && !busy
            onClicked: { busy = true; ai.testConnection() }
        }

        // This month's use.
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [
                    [qsTr("Requests"), String(sheet.usage.requests || 0)],
                    [qsTr("Web searches"), String(sheet.usage.searches || 0)],
                    [qsTr("Est. API cost (US$)"), (sheet.usage.cost || 0).toFixed(2)]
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
        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: theme.textMuted; font.pixelSize: 11; text: qsTr("This month. The cost counts Claude API use only, at Opus 5.5 list prices; the Anthropic Console shows the real bill. Plans and local models aren't costed.") }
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
            text: qsTr("Everything is stored on this computer. Only non-sensitive terms, their context and your written test answers are sent to the AI model you choose. With a local model, they never leave this computer.")
        }
        Text { Layout.fillWidth: true; elide: Text.ElideMiddle; color: theme.textMuted; font.pixelSize: 12; font.family: theme.monoFont; text: backend.dataDirectory }
    }

    footer: [
        Text { text: qsTr("Primer %1").arg(appVersion); color: theme.textMuted; font.pixelSize: 11 },
        Item { Layout.fillWidth: true },
        FlatButton { kind: "primary"; text: qsTr("Done"); onClicked: sheet.close() }
    ]
}
