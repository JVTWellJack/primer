import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// Every subject, grouped by area, with a filter.
ScrollView {
    id: page
    contentWidth: availableWidth
    clip: true
    property string status: "active"
    property string filter: ""
    readonly property var all: { backend.revision; return backend.subjects(status) }
    readonly property var shown: {
        const f = filter.trim().toLowerCase()
        if (!f) return all
        return all.filter(s => (s.title + " " + (s.aka || []).join(" ") + " " + s.domain + " " + s.one_liner).toLowerCase().indexOf(f) >= 0)
    }
    readonly property var groups: {
        const out = []
        const seen = {}
        for (const s of shown) {
            const d = s.domain || qsTr("Other")
            if (!(d in seen)) { seen[d] = out.length; out.push({ domain: d, items: [] }) }
            out[seen[d]].items.push(s)
        }
        return out
    }

    Shortcut { sequence: "/"; enabled: !root.typing; onActivated: search.input.forceActiveFocus() }

    ColumnLayout {
        width: Math.min(page.availableWidth - 80, 1080)
        x: Math.max(40, (page.availableWidth - width) / 2)
        y: 36
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            PageHeader {
                title: qsTr("Subjects")
                subtitle: qsTr("%n subjects", "", page.all.length)
            }
            InputBox { id: search; Layout.preferredWidth: 240; placeholder: qsTr("Filter  ( / )"); onTextChanged: page.filter = text }
            FlatButton {
                kind: "ghost"
                glyph: page.status === "active" ? "" : ""
                text: page.status === "active" ? qsTr("Archived") : qsTr("Active")
                onClicked: page.status = page.status === "active" ? "archived" : "active"
            }
        }

        Text {
            visible: page.all.length === 0
            Layout.topMargin: 30
            Layout.alignment: Qt.AlignHCenter
            color: theme.textMuted
            font.pixelSize: 14
            text: page.status === "active" ? qsTr("No subjects yet. Capture a term, then accept it from the inbox.") : qsTr("Nothing archived.")
        }

        Repeater {
            model: page.groups
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                RowLayout {
                    Layout.topMargin: index ? 12 : 4
                    spacing: 9
                    IconWell { glyph: Style.glyph(modelData.domain); tint: Style.tint(theme, modelData.domain); size: 24 }
                    Text { text: modelData.domain; color: theme.textStrong; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { text: String(modelData.items.length); color: theme.textMuted; font.pixelSize: 12 }
                }
                Flow {
                    id: grid
                    Layout.fillWidth: true
                    spacing: 14
                    readonly property int columns: page.availableWidth > 1000 ? 3 : 2
                    Repeater {
                        model: modelData.items
                        SubjectCard { width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns; subject: modelData }
                    }
                }
            }
        }
        Item { Layout.preferredHeight: 24 }
    }
}
