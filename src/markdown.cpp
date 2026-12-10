#include "markdown.h"

#include <QRegularExpression>
#include <QStringList>
#include <QVariantMap>

namespace Markdown {
namespace {

int indentOf(const QString &line) {
    int n = 0;
    for (const QChar c : line) {
        if (c == ' ')
            ++n;
        else if (c == '\t')
            n += 4;
        else
            break;
    }
    return n;
}

const QRegularExpression kHeading(QStringLiteral("^(#{1,6})\\s+(.*?)\\s*#*\\s*$"));
const QRegularExpression kFence(QStringLiteral("^\\s*(```|~~~)\\s*([\\w+#.-]*)"));
const QRegularExpression kRule(QStringLiteral("^\\s*([-*_])(\\s*\\1){2,}\\s*$"));
const QRegularExpression kBullet(QStringLiteral("^(\\s*)[-*+]\\s+(.*)$"));
const QRegularExpression kNumbered(QStringLiteral("^(\\s*)(\\d{1,3})[.)]\\s+(.*)$"));
const QRegularExpression kTableSeparator(QStringLiteral("^\\s*\\|?\\s*:?-{2,}:?\\s*(\\|\\s*:?-{2,}:?\\s*)*\\|?\\s*$"));

QStringList cells(QString line) {
    line = line.trimmed();
    if (line.startsWith('|'))
        line.remove(0, 1);
    if (line.endsWith('|'))
        line.chop(1);
    QStringList out;
    for (const QString &c : line.split('|'))
        out << c.trimmed();
    return out;
}

bool startsBlock(const QString &line) {
    return kHeading.match(line).hasMatch() || kFence.match(line).hasMatch() || kRule.match(line).hasMatch()
           || kBullet.match(line).hasMatch() || kNumbered.match(line).hasMatch() || line.trimmed().startsWith('>');
}

} // namespace

QVariantList blocks(const QString &markdown) {
    const QStringList lines = QString(markdown).replace("\r\n", "\n").split('\n');
    QVariantList out;
    int i = 0;
    while (i < lines.size()) {
        const QString line = lines.at(i);
        if (line.trimmed().isEmpty()) {
            ++i;
            continue;
        }
        // Fenced code: everything to the closing fence, verbatim.
        if (const auto m = kFence.match(line); m.hasMatch()) {
            const QString fence = m.captured(1);
            QStringList code;
            ++i;
            while (i < lines.size() && !lines.at(i).trimmed().startsWith(fence))
                code << lines.at(i++);
            ++i;   // the closing fence
            out << QVariantMap{{"type", "code"}, {"lang", m.captured(2).toLower()}, {"text", code.join('\n')}};
            continue;
        }
        if (const auto m = kHeading.match(line); m.hasMatch()) {
            out << QVariantMap{{"type", "heading"}, {"level", m.captured(1).size()}, {"text", m.captured(2)}};
            ++i;
            continue;
        }
        if (kRule.match(line).hasMatch()) {
            out << QVariantMap{{"type", "rule"}};
            ++i;
            continue;
        }
        // Blockquote, with GitHub-style or bold-label callouts.
        if (line.trimmed().startsWith('>')) {
            QStringList parts;
            while (i < lines.size() && lines.at(i).trimmed().startsWith('>'))
                parts << lines.at(i++).trimmed().mid(1).trimmed();
            QString text = parts.join(' ').trimmed();
            QString kind;
            static const QRegularExpression alert(QStringLiteral("^\\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\\]\\s*"),
                                                  QRegularExpression::CaseInsensitiveOption);
            static const QRegularExpression label(QStringLiteral("^\\*\\*(Note|Tip|Warning|Caution|Important|Safety)[:.]?\\*\\*[:.]?\\s*"),
                                                  QRegularExpression::CaseInsensitiveOption);
            if (const auto a = alert.match(text); a.hasMatch()) {
                kind = a.captured(1).toLower();
                text = text.mid(a.capturedLength());
            } else if (const auto b = label.match(text); b.hasMatch()) {
                kind = b.captured(1).toLower();
                text = text.mid(b.capturedLength());
            }
            if (kind == "caution" || kind == "safety")
                kind = "warning";
            if (kind == "important")
                kind = "note";
            out << QVariantMap{{"type", "quote"}, {"kind", kind}, {"text", text}};
            continue;
        }
        // Table: a header row followed by a separator row.
        if (line.contains('|') && i + 1 < lines.size() && kTableSeparator.match(lines.at(i + 1)).hasMatch()) {
            const QStringList header = cells(line);
            QVariantList rows;
            i += 2;
            while (i < lines.size() && lines.at(i).contains('|') && !lines.at(i).trimmed().isEmpty()) {
                QStringList row = cells(lines.at(i++));
                while (row.size() < header.size())
                    row << QString();
                rows << QVariant(row.mid(0, header.size()));
            }
            out << QVariantMap{{"type", "table"}, {"header", header}, {"rows", rows}};
            continue;
        }
        // Lists: consecutive items, with indented lines continuing an item.
        const auto bullet = kBullet.match(line);
        const auto numbered = kNumbered.match(line);
        if (bullet.hasMatch() || numbered.hasMatch()) {
            const bool ordered = numbered.hasMatch();
            const int baseIndent = indentOf(line);
            QVariantList items;
            int start = ordered ? numbered.captured(2).toInt() : 1;
            while (i < lines.size()) {
                const QString l = lines.at(i);
                const auto b = kBullet.match(l);
                const auto n = kNumbered.match(l);
                if (b.hasMatch() || n.hasMatch()) {
                    const int level = std::min(3, std::max(0, (indentOf(l) - baseIndent) / 2));
                    items << QVariantMap{{"text", b.hasMatch() ? b.captured(2) : n.captured(3)}, {"level", level},
                                         {"ordered", n.hasMatch()}};
                    ++i;
                } else if (!l.trimmed().isEmpty() && indentOf(l) > baseIndent && !items.isEmpty() && !kFence.match(l).hasMatch()) {
                    QVariantMap last = items.takeLast().toMap();
                    last.insert("text", last.value("text").toString() + ' ' + l.trimmed());
                    items << last;
                    ++i;
                } else if (l.trimmed().isEmpty() && i + 1 < lines.size()
                           && (kBullet.match(lines.at(i + 1)).hasMatch() || kNumbered.match(lines.at(i + 1)).hasMatch())) {
                    ++i;   // a blank line between items keeps the list going
                } else {
                    break;
                }
            }
            out << QVariantMap{{"type", "list"}, {"ordered", ordered}, {"start", start}, {"items", items}};
            continue;
        }
        // Paragraph: lines until a blank line or the start of another block.
        QStringList para{line.trimmed()};
        ++i;
        while (i < lines.size() && !lines.at(i).trimmed().isEmpty() && !startsBlock(lines.at(i))
               && !(lines.at(i).contains('|') && i + 1 < lines.size() && kTableSeparator.match(lines.at(i + 1)).hasMatch()))
            para << lines.at(i++).trimmed();
        out << QVariantMap{{"type", "paragraph"}, {"text", para.join(' ')}};
    }
    return out;
}

QString inlineHtml(const QString &text, const QString &codeBackground, const QString &codeColor, const QString &monoFont) {
    // Pull code spans out first, so nothing inside them is formatted.
    QStringList spans;
    QString s;
    static const QRegularExpression code(QStringLiteral("`([^`]+)`"));
    qsizetype last = 0;
    for (auto it = code.globalMatch(text); it.hasNext();) {
        const auto m = it.next();
        s += text.mid(last, m.capturedStart() - last);
        s += QStringLiteral("\u0001%1\u0002").arg(spans.size());
        spans << m.captured(1);
        last = m.capturedEnd();
    }
    s += text.mid(last);
    s = s.toHtmlEscaped();

    static const QRegularExpression link(QStringLiteral("\\[([^\\]]+)\\]\\(([^)\\s]+)\\)"));
    QString linked;
    last = 0;
    for (auto it = link.globalMatch(s); it.hasNext();) {
        const auto m = it.next();
        linked += s.mid(last, m.capturedStart() - last);
        const QString url = m.captured(2);
        if (url.startsWith("https://") || url.startsWith("http://") || url.startsWith("mailto:"))
            linked += QStringLiteral("<a href=\"%1\">%2</a>").arg(url, m.captured(1));
        else
            linked += m.captured(1);
        last = m.capturedEnd();
    }
    s = linked + s.mid(last);

    static const QRegularExpression bold(QStringLiteral("(\\*\\*|__)(?=\\S)(.+?)(?<=\\S)\\1"));
    s.replace(bold, QStringLiteral("<b>\\2</b>"));
    static const QRegularExpression italic(QStringLiteral("(?<![\\w*])([*_])(?=\\S)(.+?)(?<=\\S)\\1(?![\\w*])"));
    s.replace(italic, QStringLiteral("<i>\\2</i>"));

    for (int n = 0; n < spans.size(); ++n)
        s.replace(QStringLiteral("\u0001%1\u0002").arg(n),
                  QStringLiteral("<span style=\"font-family:'%1'; background-color:%2; color:%3;\">&#8239;%4&#8239;</span>")
                      .arg(monoFont, codeBackground, codeColor, spans.at(n).toHtmlEscaped()));
    return s;
}

} // namespace Markdown
