#pragma once

#include <QString>
#include <QVariantList>

// Study material arrives as Markdown. Qt's own Markdown rendering gives no
// control over spacing, code blocks or callouts, so Primer splits the text
// into blocks here and QML draws each kind itself (see NotesView.qml).
namespace Markdown {

// Blocks, each a map with a "type":
//   heading   {level, text}
//   paragraph {text}
//   list      {ordered, start, items: [{text, level}]}
//   code      {lang, text}
//   quote     {kind: note|tip|warning|"" , text}
//   table     {header: [..], rows: [[..]]}
//   rule      {}
// Text fields are still inline Markdown; pass them through inlineHtml.
QVariantList blocks(const QString &markdown);

// Inline Markdown (bold, italic, `code`, [links](https://…)) as the small
// HTML subset Qt Quick's rich text understands. Everything else is escaped,
// so model output can't inject markup. Only http(s) and mailto links are
// kept as links.
QString inlineHtml(const QString &text, const QString &codeBackground, const QString &codeColor, const QString &monoFont);

} // namespace Markdown
