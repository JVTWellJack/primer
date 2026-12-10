import QtQuick
import QtQuick.Layouts

// Five segments, one per tier: filled when passed, outlined on the tier
// being worked on.
Row {
    id: bar
    property int tier: 1          // the tier being worked on; 6 means all passed
    property int segmentWidth: 18
    property int segmentHeight: 6
    spacing: 3
    Accessible.role: Accessible.ProgressBar
    Accessible.name: tier > 5 ? qsTr("All five tiers passed") : qsTr("Tier %1 of 5").arg(tier)

    Repeater {
        model: 5
        Rectangle {
            width: bar.segmentWidth
            height: bar.segmentHeight
            radius: Math.min(2, theme.radius)
            color: index + 1 < bar.tier ? theme.accent : "transparent"
            border.width: index + 1 < bar.tier ? 0 : 1
            border.color: index + 1 === bar.tier ? theme.accent : theme.border
        }
    }
}
