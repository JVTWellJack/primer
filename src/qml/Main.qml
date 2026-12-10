import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: root
    width: 1320
    height: 860
    minimumWidth: 900
    minimumHeight: 600
    visible: true
    title: "Primer"
    color: theme.background

    Material.theme: theme.dark ? Material.Dark : Material.Light
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.text
    Material.roundedScale: theme.radius

    // today, inbox, subjects, subject, review, record
    property string currentPage: "today"
    property int currentSubject: 0
    property int currentTier: 1
    property string pageArg: ""     // the last argument to show(), for pages that read it

    function show(page, arg) {
        pageArg = arg === undefined ? "" : String(arg)
        if (page === "subject") {
            currentSubject = Number(arg)
            const s = backend.subject(currentSubject)
            currentTier = Math.min(5, s.tier || 1)
        }
        currentPage = page
        if (page === "settings") { currentPage = "today"; settings.open() }
        if (page === "help") { currentPage = "today"; help.open() }
        // For screenshots: a test submitted with the first choice everywhere.
        if (page === "testresult") {
            show("test", arg)
            testSheet.responses = testSheet.questions.map(q => q.kind === "choice" ? q.options[0] : "")
            testSheet.submit()
            return
        }
        if (page === "test") {
            currentSubject = Number(arg)
            currentTier = Math.min(5, backend.subject(currentSubject).tier || 1)
            currentPage = "subject"
            testSheet.begin(currentSubject, currentTier)
        }
    }
    function toast(message, isError) { toasts.show(message, isError) }
    // Single-key shortcuts stay quiet while the user is typing.
    readonly property bool typing: activeFocusItem !== null && activeFocusItem.hasOwnProperty("cursorPosition")
    readonly property bool sheetOpen: capture.opened || settings.opened || help.opened || testSheet.opened || quitSheet.opened

    Connections {
        target: backend
        function onToast(message, error) { root.toast(message, error) }
    }

    Shortcut { sequence: "C"; enabled: !root.typing && !root.sheetOpen; context: Qt.ApplicationShortcut; onActivated: capture.open() }
    Shortcut { sequence: "Ctrl+N"; context: Qt.ApplicationShortcut; onActivated: capture.open() }
    Shortcut { sequence: "Ctrl+1"; context: Qt.ApplicationShortcut; onActivated: root.show("today") }
    Shortcut { sequence: "Ctrl+2"; context: Qt.ApplicationShortcut; onActivated: root.show("inbox") }
    Shortcut { sequence: "Ctrl+3"; context: Qt.ApplicationShortcut; onActivated: root.show("subjects") }
    Shortcut { sequence: "Ctrl+4"; context: Qt.ApplicationShortcut; onActivated: root.show("review") }
    Shortcut { sequence: "Ctrl+5"; context: Qt.ApplicationShortcut; onActivated: root.show("record") }
    Shortcut { sequence: "Ctrl+,"; context: Qt.ApplicationShortcut; onActivated: settings.open() }
    Shortcut { sequence: "?"; enabled: !root.typing; context: Qt.ApplicationShortcut; onActivated: help.open() }
    Shortcut { sequence: "F1"; context: Qt.ApplicationShortcut; onActivated: help.open() }
    Shortcut { sequence: "Space"; enabled: !root.typing && !root.sheetOpen && root.currentPage !== "review"; context: Qt.ApplicationShortcut; onActivated: timer.toggle() }
    Shortcut { sequence: "Q"; enabled: !root.typing && !root.sheetOpen; context: Qt.ApplicationShortcut; onActivated: root.requestQuit() }
    Shortcut { sequence: "Ctrl+Q"; context: Qt.ApplicationShortcut; onActivated: root.requestQuit() }

    function requestQuit() {
        if (timer.running || timer.elapsedSeconds > 60) quitSheet.open()
        else Qt.quit()
    }
    onClosing: (close) => {
        if (timer.running || timer.elapsedSeconds > 60) { close.accepted = false; quitSheet.open() }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ---- sidebar ----
        Rectangle {
            z: 2
            Layout.fillHeight: true
            Layout.preferredWidth: 248
            color: theme.surface
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.alpha(theme.border, 0.6) }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.topMargin: 8
                    Layout.bottomMargin: 18
                    spacing: 11
                    Logo { size: 32 }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        Text { text: "Primer"; color: theme.textStrong; font.pixelSize: 17; font.weight: Font.Bold }
                        Text { text: qsTr("Learning centre"); color: theme.textMuted; font.pixelSize: 11 }
                    }
                }

                // The main action, with its key on the right.
                AbstractButton {
                    id: captureButton
                    Layout.fillWidth: true
                    Layout.bottomMargin: 14
                    implicitHeight: 38
                    hoverEnabled: true
                    focusPolicy: Qt.TabFocus
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Capture a term")
                    onClicked: capture.open()
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    background: Rectangle {
                        radius: Math.max(6, theme.radius)
                        color: captureButton.down ? Qt.darker(theme.accent, 1.15) : captureButton.hovered ? Qt.lighter(theme.accent, 1.08) : theme.accent
                        border.width: captureButton.visualFocus ? 2 : 0
                        border.color: theme.textStrong
                    }
                    contentItem: Item {
                        Icon { id: plus; glyph: "\uf067"; size: 12; color: theme.accentForeground; anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: qsTr("Capture a term"); color: theme.accentForeground; font.pixelSize: 13; font.weight: Font.DemiBold; anchors.left: plus.right; anchors.leftMargin: 9; anchors.verticalCenter: parent.verticalCenter }
                        Rectangle {
                            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            width: 20; height: 20; radius: 4
                            color: Qt.alpha(theme.accentForeground, 0.14)
                            Text { anchors.centerIn: parent; text: "C"; color: theme.accentForeground; font.pixelSize: 11; font.weight: Font.Bold; font.family: theme.monoFont }
                        }
                    }
                }

                Caption { text: qsTr("Learn"); Layout.leftMargin: 12; Layout.bottomMargin: 2 }
                NavButton { Layout.fillWidth: true; glyph: "\uf185"; text: qsTr("Today"); current: root.currentPage === "today"; hint: "Ctrl+1"; onClicked: root.show("today") }
                NavButton {
                    Layout.fillWidth: true; glyph: "\uf01c"; text: qsTr("Inbox"); hint: "Ctrl+2"
                    current: root.currentPage === "inbox"
                    badge: { backend.revision; const n = backend.inboxCount(); return n > 0 ? String(n) : "" }
                    badgeStrong: true
                    onClicked: root.show("inbox")
                }
                NavButton {
                    Layout.fillWidth: true; glyph: "\uf5fd"; text: qsTr("Subjects"); hint: "Ctrl+3"
                    current: root.currentPage === "subjects" || root.currentPage === "subject"
                    badge: { backend.revision; const n = backend.subjects("active").length; return n > 0 ? String(n) : "" }
                    onClicked: root.show("subjects")
                }
                NavButton {
                    Layout.fillWidth: true; glyph: "\uf24d"; text: qsTr("Review"); hint: "Ctrl+4"
                    current: root.currentPage === "review"
                    badge: { backend.revision; const n = backend.dueCount(); return n > 0 ? String(n) : "" }
                    badgeStrong: true
                    onClicked: root.show("review")
                }
                Caption { text: qsTr("Track"); Layout.leftMargin: 12; Layout.topMargin: 14; Layout.bottomMargin: 2 }
                NavButton { Layout.fillWidth: true; glyph: "\uf46d"; text: qsTr("Learning record"); current: root.currentPage === "record"; hint: "Ctrl+5"; onClicked: root.show("record") }

                Item { Layout.fillHeight: true }

                FocusTimer { id: timer; Layout.fillWidth: true }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 2
                    FlatButton { kind: "ghost"; compact: true; glyph: ""; ToolTip.text: qsTr("Settings (Ctrl+,)"); onClicked: settings.open() }
                    FlatButton { kind: "ghost"; compact: true; glyph: ""; ToolTip.text: qsTr("Keyboard shortcuts (?)"); onClicked: help.open() }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: ai.busy > 0
                        width: 7; height: 7; radius: 4
                        color: theme.accent
                        SequentialAnimation on opacity {
                            running: ai.busy > 0; loops: Animation.Infinite
                            NumberAnimation { to: 0.25; duration: 600 }
                            NumberAnimation { to: 1; duration: 600 }
                        }
                    }
                    Text {
                        text: ai.busy > 0 ? qsTr("Building %n", "", ai.busy) : "v" + appVersion
                        color: theme.textMuted
                        font.pixelSize: 11
                        Layout.rightMargin: 4
                    }
                }
            }
        }

        // ---- page ----
        Loader {
            id: pageLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            // Each page fades and settles in.
            onLoaded: { item.opacity = 0; item.y = 8; pageIn.restart() }
            ParallelAnimation {
                id: pageIn
                NumberAnimation { target: pageLoader.item; property: "opacity"; to: 1; duration: 170; easing.type: Easing.OutCubic }
                NumberAnimation { target: pageLoader.item; property: "y"; to: 0; duration: 220; easing.type: Easing.OutCubic }
            }
            sourceComponent: root.currentPage === "inbox" ? inboxPage
                           : root.currentPage === "subjects" ? subjectsPage
                           : root.currentPage === "subject" ? subjectPage
                           : root.currentPage === "review" ? reviewPage
                           : root.currentPage === "record" ? recordPage
                           : todayPage
        }
    }

    Component { id: todayPage; TodayPage {} }
    Component { id: inboxPage; InboxPage {} }
    Component { id: subjectsPage; SubjectsPage {} }
    Component { id: subjectPage; SubjectPage { subjectId: root.currentSubject } }
    Component { id: reviewPage; ReviewPage {} }
    Component { id: recordPage; RecordPage {} }

    CaptureSheet { id: capture }
    SettingsSheet { id: settings }
    HelpOverlay { id: help }
    TestSheet { id: testSheet }
    Sheet {
        id: quitSheet
        title: qsTr("Quit Primer?")
        subtitle: qsTr("A focus session is in progress. Log the time so far, or quit without logging it.")
        preferredWidth: 480
        footer: [
            FlatButton { kind: "ghost"; text: qsTr("Cancel"); onClicked: quitSheet.close() },
            Item { Layout.fillWidth: true },
            FlatButton { kind: "danger"; text: qsTr("Quit without logging"); onClicked: Qt.quit() },
            FlatButton { kind: "primary"; text: qsTr("Log and quit"); onClicked: { timer.stopAndLog(""); Qt.quit() } }
        ]
    }

    Toasts {
        id: toasts
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 18
        z: 100
    }
}
