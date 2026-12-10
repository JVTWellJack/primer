import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One video, document or link: opens in the browser on click.
Rectangle {
    id: row
    property var resource: ({})
    readonly property string kind: resource.kind || "article"
    readonly property color tint: kind === "video" ? theme.red : kind === "docs" ? theme.accent
                                : kind === "course" ? theme.magenta : kind === "file" ? theme.yellow
                                : kind === "guide" ? theme.green : theme.cyan
    implicitHeight: Math.max(54, info.implicitHeight + 18)
    radius: Math.max(6, theme.radius)
    color: area.containsMouse ? Qt.alpha(theme.text, 0.05) : "transparent"
    Behavior on color { ColorAnimation { duration: 110 } }
    Accessible.role: Accessible.Link
    Accessible.name: resource.title || ""

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 4
        spacing: 12
        IconWell {
            glyph: row.kind === "video" ? "" : row.kind === "docs" ? "" : row.kind === "course" ? ""
                 : row.kind === "file" ? "" : row.kind === "guide" ? "" : ""
            tint: row.tint
            size: 34
        }
        ColumnLayout {
            id: info
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: row.resource.title || row.resource.url || ""
                color: theme.textStrong
                font.pixelSize: 13
                font.weight: Font.Medium
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            RowLayout {
                spacing: 6
                Text {
                    text: [row.kind === "video" ? qsTr("Video") : row.kind === "docs" ? qsTr("Docs") : row.kind === "course" ? qsTr("Course")
                           : row.kind === "file" ? qsTr("File") : row.kind === "guide" ? qsTr("Guide") : qsTr("Article"),
                           row.resource.site, row.resource.duration].filter(x => x).join("  ·  ")
                    color: theme.textMuted
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    Layout.maximumWidth: info.width - 24
                }
                Icon {
                    visible: row.resource.check_status === "unverified"
                    glyph: ""
                    size: 9
                    color: theme.orange
                    ToolTip.visible: warnArea.containsMouse
                    ToolTip.text: qsTr("The site blocked an automatic check, so this link couldn't be verified.")
                    MouseArea { id: warnArea; anchors.fill: parent; hoverEnabled: true }
                }
            }
        }
        FlatButton {
            opacity: area.containsMouse || hovered ? 1 : 0
            kind: "ghost"
            compact: true
            glyph: ""
            ToolTip.text: qsTr("Remove")
            onClicked: backend.removeResource(row.resource.id)
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.rightMargin: 40
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Qt.openUrlExternally(row.resource.url)
    }
}
