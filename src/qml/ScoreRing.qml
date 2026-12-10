import QtQuick

// A test score as a ring that fills to the percentage, green for a pass.
Item {
    id: ring
    property real score: 0         // 0 to 1
    property bool passed: false
    property int size: 100
    width: size
    height: size
    property real shown: 0
    onScoreChanged: shown = score
    Behavior on shown { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    onShownChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const c = width / 2, r = c - 7
            ctx.lineWidth = 9
            ctx.lineCap = "round"
            ctx.strokeStyle = Qt.alpha(theme.text, 0.1)
            ctx.beginPath(); ctx.arc(c, c, r, 0, 2 * Math.PI); ctx.stroke()
            if (ring.shown > 0) {
                ctx.strokeStyle = ring.passed ? theme.green : theme.orange
                ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + ring.shown * 2 * Math.PI); ctx.stroke()
            }
        }
    }
    Column {
        anchors.centerIn: parent
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.round(ring.shown * 100) + "%"
            color: theme.textStrong
            font.pixelSize: ring.size * 0.24
            font.weight: Font.Bold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ring.passed ? qsTr("Passed") : qsTr("80% to pass")
            color: ring.passed ? theme.green : theme.textMuted
            font.pixelSize: 10
            font.weight: Font.DemiBold
        }
    }
}
