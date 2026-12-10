import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Style.js" as Style

// Study material, drawn block by block: comfortable reading type, real code
// blocks with a copy button (labs are run from these), callouts for tips and
// warnings, and tables.
ColumnLayout {
    id: notes
    property string markdown: ""
    readonly property var blocks: backend.markdownBlocks(markdown)
    readonly property color codeBackground: Qt.tint(theme.background, Qt.alpha(theme.text, 0.09))
    spacing: 14

    function html(text) {
        return backend.inlineHtml(text, notes.codeBackground, theme.textStrong, theme.monoFont)
    }
    function openLink(link) {
        if (/^(https?:\/\/|mailto:)/.test(link)) Qt.openUrlExternally(link)
    }

    Repeater {
        model: notes.blocks
        Loader {
            Layout.fillWidth: true
            Layout.topMargin: modelData.type === "heading" && index > 0 ? (modelData.level <= 2 ? 12 : 6) : 0
            readonly property var block: modelData
            sourceComponent: modelData.type === "heading" ? heading
                           : modelData.type === "list" ? list
                           : modelData.type === "code" ? code
                           : modelData.type === "quote" ? quote
                           : modelData.type === "table" ? table
                           : modelData.type === "rule" ? rule
                           : paragraph
        }
    }

    Component {
        id: heading
        Text {
            text: notes.html(block.text)
            textFormat: Text.RichText
            color: theme.textStrong
            font.pixelSize: block.level <= 1 ? 22 : block.level === 2 ? 18 : 15
            font.weight: block.level <= 2 ? Font.Bold : Font.DemiBold
            wrapMode: Text.Wrap
            Accessible.role: Accessible.Heading
        }
    }

    Component {
        id: paragraph
        Text {
            text: notes.html(block.text)
            textFormat: Text.RichText
            color: theme.text
            linkColor: theme.accent
            font.pixelSize: 15
            lineHeight: 1.45
            wrapMode: Text.Wrap
            onLinkActivated: (link) => notes.openLink(link)
            HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
        }
    }

    Component {
        id: list
        Column {
            spacing: 7
            Repeater {
                model: block.items
                Row {
                    width: parent.width
                    spacing: 10
                    leftPadding: modelData.level * 22
                    Item {
                        width: block.ordered ? 24 : 14
                        height: 22
                        Rectangle {
                            visible: !block.ordered
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 0
                            width: modelData.level > 0 ? 5 : 6
                            height: width
                            radius: width / 2
                            color: modelData.level > 0 ? "transparent" : theme.accent
                            border.width: modelData.level > 0 ? 1.5 : 0
                            border.color: theme.accent
                        }
                        Rectangle {
                            visible: block.ordered
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 22; radius: 11
                            color: Style.wash(theme, theme.accent, 0.16)
                            Text {
                                anchors.centerIn: parent
                                text: String(block.start + index)
                                color: theme.accent
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                        }
                    }
                    Text {
                        width: parent.width - parent.leftPadding - (block.ordered ? 24 : 14) - 10
                        text: notes.html(modelData.text)
                        textFormat: Text.RichText
                        color: theme.text
                        linkColor: theme.accent
                        font.pixelSize: 15
                        lineHeight: 1.4
                        wrapMode: Text.Wrap
                        onLinkActivated: (link) => notes.openLink(link)
                    }
                }
            }
        }
    }

    Component {
        id: code
        Rectangle {
            id: codeBox
            implicitHeight: codeHeader.height + codeScroll.implicitHeight + 2
            radius: Math.max(6, theme.radius)
            color: Qt.tint(theme.surface, Qt.alpha(theme.text, 0.03))
            border.width: 1
            border.color: Qt.alpha(theme.border, 0.8)
            property bool copied: false
            readonly property bool shell: ["bash", "sh", "shell", "console", "zsh", "fish", "terminal"].indexOf(block.lang) >= 0

            Rectangle {
                id: codeHeader
                width: parent.width
                height: 36
                color: "transparent"
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(theme.border, 0.6) }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 6
                    spacing: 8
                    Icon { glyph: codeBox.shell ? "" : ""; size: 11; color: theme.textMuted }
                    Text {
                        text: codeBox.shell ? qsTr("Terminal") : block.lang !== "" ? block.lang.toUpperCase() : qsTr("Snippet")
                        color: theme.textMuted
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                        Layout.fillWidth: true
                    }
                    FlatButton {
                        kind: "ghost"
                        compact: true
                        glyph: codeBox.copied ? "" : ""
                        text: codeBox.copied ? qsTr("Copied") : qsTr("Copy")
                        onClicked: {
                            backend.copyText(block.text)
                            codeBox.copied = true
                            copiedTimer.restart()
                        }
                        Timer { id: copiedTimer; interval: 1600; onTriggered: codeBox.copied = false }
                    }
                }
            }
            // Long commands scroll sideways rather than wrapping, so what you
            // copy is exactly what you see.
            Flickable {
                id: codeScroll
                anchors.top: codeHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                implicitHeight: codeText.implicitHeight + 28
                height: implicitHeight
                contentWidth: codeText.implicitWidth + 32
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                ScrollBar.horizontal: ScrollBar { policy: codeScroll.contentWidth > codeScroll.width ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
                TextEdit {
                    id: codeText
                    x: 16
                    y: 14
                    text: block.text
                    readOnly: true
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    color: theme.textStrong
                    selectionColor: theme.selection
                    font.family: theme.monoFont
                    font.pixelSize: 13
                }
            }
        }
    }

    Component {
        id: quote
        Rectangle {
            readonly property color tint: block.kind === "warning" ? theme.orange : block.kind === "tip" ? theme.green
                                        : block.kind === "note" ? theme.accent : theme.textMuted
            implicitHeight: quoteRow.implicitHeight + 26
            radius: Math.max(6, theme.radius)
            color: Style.wash(theme, tint, block.kind === "" ? 0.06 : 0.1)
            Rectangle { width: 3; height: parent.height; radius: 2; color: parent.tint }
            RowLayout {
                id: quoteRow
                anchors.fill: parent
                anchors.margins: 13
                anchors.leftMargin: 18
                spacing: 12
                Icon {
                    visible: block.kind !== ""
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 2
                    glyph: block.kind === "warning" ? "" : block.kind === "tip" ? "" : ""
                    color: parent.parent.tint
                    size: 14
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        visible: block.kind !== ""
                        text: block.kind === "warning" ? qsTr("Careful") : block.kind === "tip" ? qsTr("Tip") : qsTr("Note")
                        color: parent.parent.parent.tint
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: notes.html(block.text)
                        textFormat: Text.RichText
                        color: theme.text
                        linkColor: theme.accent
                        font.pixelSize: 14
                        font.italic: block.kind === ""
                        lineHeight: 1.4
                        wrapMode: Text.Wrap
                        onLinkActivated: (link) => notes.openLink(link)
                    }
                }
            }
        }
    }

    Component {
        id: table
        Rectangle {
            id: tableBox
            implicitHeight: tableCol.implicitHeight
            radius: Math.max(6, theme.radius)
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(theme.border, 0.8)
            clip: true
            readonly property real cellWidth: width / Math.max(1, block.header.length)
            Column {
                id: tableCol
                width: parent.width
                Repeater {
                    model: [block.header].concat(block.rows)
                    Rectangle {
                        readonly property bool head: index === 0
                        width: tableCol.width
                        height: rowCells.implicitHeight + 18
                        color: head ? Qt.tint(theme.background, Qt.alpha(theme.text, 0.06)) : index % 2 ? "transparent" : Qt.alpha(theme.text, 0.02)
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(theme.border, 0.6); visible: index < block.rows.length }
                        Row {
                            id: rowCells
                            anchors.verticalCenter: parent.verticalCenter
                            Repeater {
                                model: modelData
                                Text {
                                    width: tableBox.cellWidth
                                    leftPadding: 12
                                    rightPadding: 12
                                    text: notes.html(modelData)
                                    textFormat: Text.RichText
                                    color: parent.parent.head ? theme.textStrong : theme.text
                                    font.pixelSize: 13
                                    font.weight: parent.parent.head ? Font.DemiBold : Font.Normal
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: rule
        Rectangle { implicitHeight: 1; color: Qt.alpha(theme.border, 0.7) }
    }
}
