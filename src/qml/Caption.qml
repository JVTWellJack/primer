import QtQuick

// A small uppercase caption for section labels.
Text {
    textFormat: Text.PlainText
    font.pixelSize: 11
    font.weight: Font.DemiBold
    font.letterSpacing: 0.6
    font.capitalization: Font.AllUppercase
    color: theme.textMuted
    elide: Text.ElideRight
}
