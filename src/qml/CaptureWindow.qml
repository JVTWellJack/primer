import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// `primer capture` with no text: a small window to bind to a key, so a term
// goes into the inbox from anywhere on the desktop. Enter saves and closes;
// Esc closes. Primer's main window builds it.
ApplicationWindow {
    id: win
    width: 620
    height: layout.implicitHeight
    minimumWidth: 420
    visible: true
    title: qsTr("Primer capture")
    color: theme.background
    flags: Qt.Dialog

    Material.theme: theme.dark ? Material.Dark : Material.Light
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.text

    property bool sensitive: false

    function save() {
        if (!box.text.trim()) return
        if (backend.capture(box.text, context.text, sensitive)) Qt.quit()
    }

    Shortcut { sequence: "Esc"; onActivated: Qt.quit() }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.sensitive = !win.sensitive }

    ColumnLayout {
        id: layout
        width: parent.width
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 16
            Layout.bottomMargin: 0
            spacing: 12
            Logo { size: 28 }
            InputBox {
                id: box
                Layout.fillWidth: true
                implicitHeight: 40
                placeholder: qsTr("A term you just heard, e.g. SSO, webhook, Jira")
                Accessible.name: qsTr("Term to learn")
                Component.onCompleted: input.forceActiveFocus()
                onAccepted: win.save()
            }
        }
        InputBox {
            id: context
            Layout.fillWidth: true
            Layout.leftMargin: 56
            Layout.rightMargin: 16
            placeholder: qsTr("Where you heard it (optional)")
            onAccepted: win.save()
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 56
            Layout.rightMargin: 16
            Layout.bottomMargin: 14
            spacing: 6
            FlatButton {
                compact: true
                kind: win.sensitive ? "secondary" : "ghost"
                glyph: win.sensitive ? "" : ""
                text: win.sensitive ? qsTr("Sensitive: stays on this computer") : qsTr("Sensitive")
                shortcutHint: "Ctrl+S"
                focusPolicy: Qt.NoFocus
                onClicked: { win.sensitive = !win.sensitive; box.input.forceActiveFocus() }
            }
            Item { Layout.fillWidth: true }
            Text { text: qsTr("Enter to save · Esc to close"); color: theme.textMuted; font.pixelSize: 11 }
        }
    }
}
