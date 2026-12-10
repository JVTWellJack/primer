import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// The five tiers as a connected stepper: passed tiers are ticked in green,
// the tier in progress is ringed in the accent, later ones are muted. Each
// step is clickable; the selected one sits on a raised card.
Item {
    id: stepper
    property int reached: 1      // the tier being worked on (6 = all passed)
    property int selected: 1
    signal picked(int tier)
    implicitHeight: 88

    readonly property real stepWidth: width / 5

    // The track behind the circles: green up to the tier in progress.
    Rectangle {
        x: stepper.stepWidth / 2
        y: 30
        width: stepper.width - stepper.stepWidth
        height: 2
        color: Qt.alpha(theme.text, 0.12)
        Rectangle {
            height: parent.height
            width: parent.width * Math.min(1, (stepper.reached - 1) / 4)
            color: theme.green
        }
    }

    Repeater {
        model: backend.tierNames()
        AbstractButton {
            id: step
            readonly property int number: index + 1
            readonly property bool passed: number < stepper.reached
            readonly property bool current: number === stepper.reached
            readonly property bool chosen: number === stepper.selected
            x: index * stepper.stepWidth
            width: stepper.stepWidth
            height: stepper.height
            hoverEnabled: true
            focusPolicy: Qt.TabFocus
            Accessible.role: Accessible.PageTab
            Accessible.name: qsTr("Tier %1, %2").arg(number).arg(modelData) + (passed ? ", " + qsTr("passed") : current ? ", " + qsTr("in progress") : "")
            Accessible.selected: chosen
            onClicked: stepper.picked(number)
            HoverHandler { cursorShape: Qt.PointingHandCursor }

            background: Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Math.max(8, theme.radius)
                color: step.chosen ? Qt.tint(theme.background, Qt.alpha(theme.text, 0.06)) : step.hovered ? Qt.alpha(theme.text, 0.03) : "transparent"
                border.width: step.chosen || step.visualFocus ? 1 : 0
                border.color: step.visualFocus ? theme.accent : Qt.alpha(theme.border, 0.9)
                Behavior on color { ColorAnimation { duration: 120 } }
            }
            contentItem: Item {
                Rectangle {
                    id: dot
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 15
                    width: 32; height: 32; radius: 16
                    color: step.passed ? theme.green : step.current ? theme.background : theme.surface
                    border.width: step.passed ? 0 : 2
                    border.color: step.current ? theme.accent : Qt.alpha(theme.text, 0.18)
                    // A soft halo on the tier in progress.
                    Rectangle {
                        visible: step.current
                        anchors.centerIn: parent
                        width: 42; height: 42; radius: 21
                        color: "transparent"
                        border.width: 4
                        border.color: Qt.alpha(theme.accent, 0.18)
                    }
                    Icon {
                        visible: step.passed
                        anchors.centerIn: parent
                        glyph: ""
                        size: 13
                        color: theme.background
                    }
                    Text {
                        visible: !step.passed
                        anchors.centerIn: parent
                        text: String(step.number)
                        color: step.current ? theme.accent : theme.textMuted
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: dot.bottom
                    anchors.topMargin: 9
                    text: modelData
                    color: step.chosen ? theme.textStrong : step.passed || step.current ? theme.text : theme.textMuted
                    font.pixelSize: 13
                    font.weight: step.chosen ? Font.Bold : Font.Medium
                }
            }
        }
    }
}
