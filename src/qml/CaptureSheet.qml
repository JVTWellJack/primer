import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Capture a term from inside the app. Enter saves; context and the
// sensitive flag are optional.
Sheet {
    id: sheet
    title: qsTr("Capture a term")
    subtitle: ai.ready && backend.autoBuild ? qsTr("%1 builds it into a draft subject in your inbox.").arg(ai.name) : qsTr("It goes to your inbox.")
    preferredWidth: 600
    onOpened: { term.text = ""; context.text = ""; sensitive.on = false; term.input.forceActiveFocus() }

    function save() {
        if (!term.text.trim()) return
        backend.capture(term.text, context.text, sensitive.on)
        root.toast(sensitive.on ? qsTr("Captured. It's sensitive, so it won't be sent to the AI model.") : qsTr("Captured \"%1\".").arg(term.text.trim()), false)
        close()
    }

    InputBox { id: term; Layout.fillWidth: true; implicitHeight: 40; placeholder: qsTr("The term, e.g. SSO, webhook, Jira, EDR"); onAccepted: sheet.save() }
    InputBox { id: context; Layout.fillWidth: true; placeholder: qsTr("Where you heard it (optional), e.g. vendor meeting about onboarding"); onAccepted: sheet.save() }
    Toggle {
        id: sensitive
        Layout.fillWidth: true
        text: qsTr("Sensitive")
        description: qsTr("Mentions work systems, clients or findings. Never sent to the AI model; you write it up yourself.")
        onFlipped: (v) => on = v
    }

    footer: [
        Text { text: qsTr("Enter to save · Esc to close"); color: theme.textMuted; font.pixelSize: 11 },
        Item { Layout.fillWidth: true },
        FlatButton { kind: "primary"; glyph: ""; text: qsTr("Capture"); enabled: term.text.trim() !== ""; onClicked: sheet.save() }
    ]
}
