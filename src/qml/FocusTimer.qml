import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The focus timer: 25-minute sessions (set in Settings) with 5-minute breaks
// and a longer break after every fourth. A finished session is logged to the
// learning record against the subject that was open when it started.
Rectangle {
    id: timer
    implicitHeight: col.implicitHeight + 24
    radius: Math.max(6, theme.radius)
    color: Qt.tint(theme.surface, Qt.alpha(theme.text, 0.04))
    border.width: 1
    border.color: running ? Qt.alpha(ringColor, 0.6) : Qt.alpha(theme.border, 0.7)

    property bool running: false
    property string phase: "focus"          // focus or break
    property int elapsedSeconds: 0
    property int completed: 0               // focus sessions finished since the app opened
    property int subjectId: 0
    property int tier: 0
    property string subjectTitle: ""
    readonly property int lengthSeconds: phase === "focus" ? backend.focusMinutes * 60 : (completed % 4 === 0 ? 15 : 5) * 60
    readonly property int remaining: Math.max(0, lengthSeconds - elapsedSeconds)

    function clock(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    function toggle() {
        if (!running && elapsedSeconds === 0 && phase === "focus") {
            // Study time counts towards whatever subject is open.
            subjectId = root.currentPage === "subject" ? root.currentSubject : 0
            tier = root.currentPage === "subject" ? root.currentTier : 0
            subjectTitle = subjectId ? (backend.subject(subjectId).title || "") : ""
        }
        running = !running
    }
    function stopAndLog(reflection) {
        const minutes = Math.floor(elapsedSeconds / 60)
        if (phase === "focus" && minutes > 0)
            backend.logSession(subjectId, tier, minutes, reflection)
        running = false
        elapsedSeconds = 0
        phase = "focus"
    }

    Timer {
        interval: 1000
        repeat: true
        running: timer.running
        onTriggered: {
            timer.elapsedSeconds += 1
            if (timer.remaining > 0) return
            if (timer.phase === "focus") {
                timer.running = false
                timer.completed += 1
                reflect.minutes = Math.floor(timer.elapsedSeconds / 60)
                reflect.open()
            } else {
                timer.phase = "focus"
                timer.elapsedSeconds = 0
                timer.running = false
                root.toast(qsTr("Break's over. Press Space to start the next session."), false)
            }
        }
    }

    readonly property color ringColor: phase === "focus" ? theme.accent : theme.green
    readonly property var today: { backend.revision; return backend.today() }
    onElapsedSecondsChanged: ring.requestPaint()
    onRingColorChanged: ring.requestPaint()

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // Progress ring: the session so far, with the clock inside.
            Canvas {
                id: ring
                width: 64; height: 64
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const c = width / 2, r = c - 4
                    ctx.lineWidth = 5
                    ctx.lineCap = "round"
                    ctx.strokeStyle = Qt.alpha(theme.text, 0.1)
                    ctx.beginPath(); ctx.arc(c, c, r, 0, 2 * Math.PI); ctx.stroke()
                    const f = Math.min(1, timer.elapsedSeconds / Math.max(1, timer.lengthSeconds))
                    if (f > 0) {
                        ctx.strokeStyle = timer.ringColor
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + f * 2 * Math.PI); ctx.stroke()
                    }
                }
                Icon {
                    anchors.centerIn: parent
                    glyph: timer.phase === "break" ? "\uf0f4" : timer.running ? "\uf04c" : "\uf04b"
                    color: timer.ringColor
                    size: 15
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: timer.toggle()
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Caption { text: timer.phase === "focus" ? qsTr("Focus") : qsTr("Break") }
                Text {
                    text: timer.clock(timer.remaining)
                    color: timer.phase === "focus" ? theme.textStrong : theme.green
                    font.pixelSize: 24
                    font.family: theme.monoFont
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: theme.textMuted
                    font.pixelSize: 11
                    text: timer.subjectTitle !== "" && (timer.running || timer.elapsedSeconds > 0) ? qsTr("On %1").arg(timer.subjectTitle)
                        : timer.running ? "" : qsTr("Space to start")
                }
            }
        }

        // Today's minutes against the daily goal.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            RowLayout {
                Layout.fillWidth: true
                Text { text: qsTr("Today"); color: theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                Text { text: qsTr("%1 / %2 min").arg(timer.today.minutes).arg(timer.today.goal); color: theme.text; font.pixelSize: 11; font.family: theme.monoFont }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 4
                radius: 2
                color: Qt.alpha(theme.text, 0.1)
                Rectangle {
                    width: parent.width * Math.min(1, timer.today.minutes / Math.max(1, timer.today.goal))
                    height: parent.height
                    radius: 2
                    color: timer.today.minutes >= timer.today.goal ? theme.green : theme.accent
                }
            }
        }
        RowLayout {
            visible: timer.elapsedSeconds > 0
            spacing: 6
            FlatButton {
                kind: timer.running ? "secondary" : "primary"
                compact: true
                text: timer.running ? qsTr("Pause") : qsTr("Resume")
                shortcutHint: "Space"
                onClicked: timer.toggle()
            }
            FlatButton {
                compact: true
                kind: "ghost"
                glyph: "\uf04d"
                text: timer.phase === "focus" ? qsTr("Stop") : qsTr("Skip")
                ToolTip.text: timer.phase === "focus" ? qsTr("Stop and log the minutes so far") : qsTr("Skip the break")
                onClicked: timer.stopAndLog("")
            }
        }
    }

    Sheet {
        id: reflect
        property int minutes: 0
        title: qsTr("Session done: %1 minutes").arg(minutes)
        subtitle: qsTr("One line on what you learned goes into your learning record. Optional.")
        preferredWidth: 520
        onOpened: line.input.forceActiveFocus()
        function save() {
            backend.logSession(timer.subjectId, timer.tier, minutes, line.text)
            line.text = ""
            timer.elapsedSeconds = 0
            timer.phase = "break"
            timer.running = true
            close()
        }
        InputBox { id: line; Layout.fillWidth: true; placeholder: qsTr("What did you learn?"); onAccepted: reflect.save() }
        footer: [
            Item { Layout.fillWidth: true },
            FlatButton { kind: "primary"; text: qsTr("Save and take a break"); onClicked: reflect.save() }
        ]
        // Closing with Esc still logs the time; only the reflection is skipped.
        onClosed: if (timer.phase === "focus" && timer.elapsedSeconds > 0) {
            backend.logSession(timer.subjectId, timer.tier, minutes, "")
            timer.elapsedSeconds = 0
            timer.phase = "break"
            timer.running = true
        }
    }
}
