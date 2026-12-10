import QtQuick

// A Font Awesome glyph that takes any colour, so icons follow the theme.
Text {
    textFormat: Text.PlainText
    property string glyph
    property int size: 14

    text: glyph
    font.family: theme.iconFont
    font.styleName: "Solid"
    font.weight: Font.Black
    font.pixelSize: size
    color: theme.text
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
}
