import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// The home page: today's progress, what's waiting, and where to pick up.
ScrollView {
    id: page
    contentWidth: availableWidth
    clip: true
    readonly property var t: { backend.revision; return backend.today() }
    readonly property var cont: page.t["continue"] || null

    ColumnLayout {
        width: Math.min(page.availableWidth - 80, 1000)
        x: Math.max(40, (page.availableWidth - width) / 2)
        y: 36
        spacing: 24

        PageHeader {
            title: {
                const h = new Date().getHours()
                return h < 12 ? qsTr("Good morning") : h < 18 ? qsTr("Good afternoon") : qsTr("Good evening")
            }
            subtitle: {
                const left = page.t.goal - page.t.minutes
                const date = Qt.formatDate(new Date(), "dddd d MMMM")
                return left > 0 ? qsTr("%1 · %2 minutes to today's goal").arg(date).arg(left) : qsTr("%1 · today's goal reached").arg(date)
            }
        }

        // ---- the day at a glance ----
        GridLayout {
            Layout.fillWidth: true
            columns: page.availableWidth > 900 ? 4 : 2
            columnSpacing: 14
            rowSpacing: 14
            Repeater {
                model: [
                    { label: qsTr("Studied today"), value: String(page.t.minutes), unit: qsTr("of %1 min").arg(page.t.goal), glyph: "", tint: theme.accent, action: "", progress: Math.min(1, page.t.minutes / Math.max(1, page.t.goal)) },
                    { label: qsTr("Streak"), value: String(page.t.streak), unit: page.t.streak === 1 ? qsTr("day") : qsTr("days"), glyph: "", tint: theme.orange, action: "record", progress: -1 },
                    { label: qsTr("Cards to review"), value: String(page.t.due), unit: "", glyph: "", tint: theme.cyan, action: "review", progress: -1 },
                    { label: qsTr("In your inbox"), value: String(page.t.inbox), unit: "", glyph: "", tint: theme.magenta, action: "inbox", progress: -1 }
                ]
                Panel {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 108
                    hovered: tileArea.containsMouse && modelData.action !== ""
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: modelData.label; color: theme.textMuted; font.pixelSize: 12; Layout.fillWidth: true }
                            IconWell { glyph: modelData.glyph; tint: modelData.tint; size: 28 }
                        }
                        RowLayout {
                            spacing: 6
                            Text { text: modelData.value; color: theme.textStrong; font.pixelSize: 28; font.weight: Font.Bold }
                            Text { text: modelData.unit; color: theme.textMuted; font.pixelSize: 12; Layout.alignment: Qt.AlignBaseline }
                        }
                        Rectangle {
                            visible: modelData.progress >= 0
                            Layout.fillWidth: true
                            height: 4; radius: 2; color: Qt.alpha(theme.text, 0.1)
                            Rectangle { width: parent.width * Math.max(0, modelData.progress); height: 4; radius: 2; color: modelData.progress >= 1 ? theme.green : theme.accent }
                        }
                        Item { Layout.fillHeight: true }
                    }
                    MouseArea {
                        id: tileArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: modelData.action !== ""
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.show(modelData.action)
                    }
                }
            }
        }

        // ---- pick up where you left off ----
        Panel {
            visible: !!page.cont
            Layout.fillWidth: true
            Layout.preferredHeight: contRow.implicitHeight + 44
            readonly property color tint: page.cont ? Style.tint(theme, page.cont.domain) : theme.accent
            border.color: Qt.alpha(tint, 0.45)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Style.wash(theme, page.cont ? Style.tint(theme, page.cont.domain) : theme.accent, 0.12) }
                GradientStop { position: 0.7; color: Qt.tint(theme.background, Qt.alpha(theme.text, 0.035)) }
            }
            RowLayout {
                id: contRow
                anchors.fill: parent
                anchors.margins: 22
                spacing: 18
                IconWell { glyph: page.cont ? Style.glyph(page.cont.domain) : ""; tint: parent.parent.tint; size: 52 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Caption { text: qsTr("Continue where you left off") }
                    Text { text: page.cont ? page.cont.title : ""; color: theme.textStrong; font.pixelSize: 20; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                    Text { text: page.cont ? page.cont.one_liner : ""; color: theme.text; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
                    RowLayout {
                        Layout.topMargin: 4
                        spacing: 10
                        TierBar { tier: page.cont ? page.cont.tier : 1; segmentWidth: 26; segmentHeight: 7 }
                        Text { text: page.cont ? qsTr("Working on %1").arg(page.cont.tierName) : ""; color: theme.text; font.pixelSize: 12 }
                    }
                }
                FlatButton {
                    kind: "primary"
                    glyph: ""
                    text: qsTr("Open")
                    onClicked: root.show("subject", page.cont.id)
                }
            }
        }

        // ---- the last two weeks (once there's something to show) ----
        Panel {
            visible: (page.t.history || []).some(d => d.minutes > 0)
            Layout.fillWidth: true
            Layout.preferredHeight: 168
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Caption { text: qsTr("Last 14 days"); Layout.fillWidth: true }
                    Rectangle { width: 14; height: 2; color: Qt.alpha(theme.green, 0.7) }
                    Text { text: qsTr("goal"); color: theme.textMuted; font.pixelSize: 11 }
                }
                Item {
                    id: chart
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property int barArea: height - 18
                    readonly property real peak: Math.max(page.t.goal * 1.25, ...(page.t.history || []).map(d => d.minutes))
                    // The daily goal as a line across the bars.
                    Rectangle {
                        width: parent.width
                        height: 1
                        y: chart.barArea - chart.barArea * page.t.goal / Math.max(1, chart.peak)
                        color: Qt.alpha(theme.green, 0.55)
                        z: 2
                    }
                    Row {
                        anchors.fill: parent
                        spacing: 8
                        Repeater {
                            model: page.t.history
                            Item {
                                width: (chart.width - 13 * 8) / 14
                                height: chart.height
                                readonly property bool isToday: index === 13
                                Rectangle {
                                    anchors.bottom: dayLabel.top
                                    anchors.bottomMargin: 6
                                    width: parent.width
                                    height: Math.max(3, chart.barArea * modelData.minutes / Math.max(1, chart.peak))
                                    radius: Math.min(4, Math.max(2, theme.radius))
                                    color: modelData.minutes >= page.t.goal ? theme.green
                                         : modelData.minutes > 0 ? (parent.isToday ? theme.accent : Qt.alpha(theme.accent, 0.65))
                                         : Qt.alpha(theme.text, 0.08)
                                    ToolTip.visible: barArea.containsMouse
                                    ToolTip.text: qsTr("%1: %2 min").arg(Qt.formatDate(new Date(modelData.date + "T12:00:00"), "ddd d MMM")).arg(modelData.minutes)
                                    MouseArea { id: barArea; anchors.fill: parent; hoverEnabled: true }
                                }
                                Text {
                                    id: dayLabel
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: parent.isToday ? qsTr("Today") : Qt.formatDate(new Date(modelData.date + "T12:00:00"), "ddd").charAt(0)
                                    color: parent.isToday ? theme.textStrong : theme.textMuted
                                    font.pixelSize: 10
                                    font.weight: parent.isToday ? Font.DemiBold : Font.Normal
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- also in progress ----
        Caption { text: qsTr("Also in progress"); visible: (page.t.next || []).length > 0 }
        Flow {
            id: nextGrid
            visible: (page.t.next || []).length > 0
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: page.t.next || []
                SubjectCard { width: (nextGrid.width - nextGrid.spacing) / 2; subject: modelData }
            }
        }

        // ---- first run ----
        Panel {
            visible: !page.cont
            Layout.fillWidth: true
            Layout.preferredHeight: welcome.implicitHeight + 48
            RowLayout {
                id: welcome
                anchors.fill: parent
                anchors.margins: 24
                spacing: 20
                Logo { size: 56; Layout.alignment: Qt.AlignTop }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: qsTr("Start with a term you heard today"); color: theme.textStrong; font.pixelSize: 18; font.weight: Font.Bold }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        lineHeight: 1.2
                        color: theme.text
                        font.pixelSize: 13
                        text: qsTr("Press C and type something like \"SSO\", \"webhook\" or \"Jira\". The AI model turns it into a subject with five tiers (Aware, Understand, Apply, Evaluate, Advise), study notes, videos and docs for each tier, a test per tier and flashcards. Pass a tier's test (80%) to move up.")
                    }
                    RowLayout {
                        Layout.topMargin: 4
                        spacing: 8
                        FlatButton { kind: "primary"; glyph: ""; text: qsTr("Capture a term"); onClicked: capture.open() }
                        FlatButton { visible: !ai.ready; glyph: ""; text: qsTr("Choose an AI model"); onClicked: settings.open() }
                    }
                }
            }
        }
        Item { Layout.preferredHeight: 24 }
    }
}
